import Foundation

/// Reads protocol buffers. It only ever moves forward, checks every length before using it, and goes no deeper than it's asked to,
/// so the worst a bad file can do is fail.
struct Bytes {
    enum Value { case number(UInt64), piece(Range<Int>) }
    let all: [UInt8]
    private(set) var at: Int
    private let end: Int
    init(_ data: Data) { all = [UInt8](data); at = 0; end = all.count }
    private init(all: [UInt8], _ piece: Range<Int>) { self.all = all; at = piece.lowerBound; end = piece.upperBound }
    func reading(_ piece: Range<Int>) -> Bytes { Bytes(all: all, piece) }
    var left: Int { end - at }

    mutating func number() throws -> UInt64 {
        var value: UInt64 = 0, shift: UInt64 = 0
        while at < end, shift < 70 {
            let byte = all[at]
            at += 1
            value |= UInt64(byte & 0x7f) << shift
            if byte < 0x80 { return value }
            shift += 7
        }
        throw Ground.Damaged()
    }
    /// The next field's number and what's in it, or nil at the end.
    mutating func field() throws -> (Int, Value)? {
        guard left > 0 else { return nil }
        let key = try number(), field = Int(key >> 3), size: UInt64
        switch key & 7 {
        case 0: return (field, .number(try number()))
        case 1: size = 8
        case 2: size = try number()
        case 5: size = 4
        default: throw Ground.Damaged()
        }
        guard size <= UInt64(left) else { throw Ground.Damaged() }
        at += Int(size)
        return (field, .piece(at - Int(size)..<at))
    }
    func text(_ piece: Range<Int>) -> String { String(decoding: all[piece], as: UTF8.self) }
}

/// One square of map data as it's sent: a Mapbox Vector Tile, version 2, with the layers and words of OpenMapTiles.
enum Tile {
    enum Shape: UInt64 { case point = 1, line, area }
    struct Feature {
        /// What the map says about it: `said["class"]`. Numbers are written out.
        var said: [String: String] = [:]
        var shape: Shape?
        fileprivate var numbers: Bytes?
        fileprivate var extent = 0.0

        /// Its points, lines or rings, as parts of the square: 0...1 is inside it. Worked out only for what's wanted.
        func parts() throws -> [[Flat]] {
            guard var numbers else { return [] }
            var parts: [[Flat]] = [], x = 0, y = 0
            func move(_ by: UInt64) -> Int { Int(Int32(truncatingIfNeeded: by >> 1) ^ -Int32(truncatingIfNeeded: by & 1)) }
            while numbers.left > 0 {
                let command = try numbers.number(), count = command >> 3, starts = command & 7 == 1
                if command & 7 == 7 { continue } // The end of a ring, which every ring has.
                guard starts || command & 7 == 2 && !parts.isEmpty, count <= UInt64(numbers.left / 2) else { throw Ground.Damaged() }
                for _ in 0..<count {
                    x += move(try numbers.number()); y += move(try numbers.number())
                    let point = Flat(x: Double(x) / extent, y: Double(y) / extent)
                    if starts { parts.append([point]) } else { parts[parts.count - 1].append(point) }
                }
            }
            return parts
        }
    }

    /// The heaviest square found in seven downtowns was 730 KB, and the one with the most in it had 9,452 features, with the streets and the water that nobody reads here any more.
    static let heaviest = 4 << 20, most = 50_000
    /// The only words that decide anything here. The rest, such as a name in forty languages, is never even looked at.
    private static let words: Set<String> = ["class", "subclass", "name", "indoor", "level"]

    /// Hands over every feature in the layers that are wanted.
    static func read(_ data: Data, layers wanted: Set<String>, each: (_ layer: String, _ feature: Feature) throws -> Void) throws {
        guard !data.isEmpty, data.count <= heaviest else { throw Ground.Damaged() }
        var file = Bytes(data), total = 0
        while let (field, value) = try file.field() {
            guard field == 3, case .piece(let piece) = value else { continue }
            var layer = file.reading(piece), name = "", features: [Range<Int>] = [], keys: [Range<Int>] = [], values: [Range<Int>] = [], extent: UInt64 = 4096, version: UInt64 = 0
            while let (field, value) = try layer.field() {
                switch (field, value) {
                case (1, .piece(let piece)): name = piece.count < 40 ? file.text(piece) : ""
                case (2, .piece(let piece)): features.append(piece)
                case (3, .piece(let piece)): keys.append(piece)
                case (4, .piece(let piece)): values.append(piece)
                case (5, .number(let number)): extent = number
                case (15, .number(let number)): version = number
                default: break
                }
            }
            guard version == 2, extent > 0, extent < 1 << 31 else { throw Ground.Damaged() }
            guard wanted.contains(name) else { continue }
            total += features.count
            guard total <= most else { throw Ground.Damaged() }
            let known = keys.map { key in key.count < 20 ? file.text(key) : "" }.map { words.contains($0) ? $0 : nil }, said = try values.map { try word(file.reading($0)) }
            for piece in features {
                var fields = file.reading(piece), feature = Feature(extent: Double(extent)), tags = file.reading(piece.lowerBound..<piece.lowerBound)
                while let (field, value) = try fields.field() {
                    switch (field, value) {
                    case (2, .piece(let piece)): tags = file.reading(piece)
                    case (3, .number(let number)): feature.shape = Shape(rawValue: number)
                    case (4, .piece(let piece)): feature.numbers = file.reading(piece)
                    default: break
                    }
                }
                while tags.left > 0 {
                    let key = try tags.number(), value = try tags.number()
                    guard key < known.count, value < said.count else { throw Ground.Damaged() }
                    if let key = known[Int(key)], let word = said[Int(value)] { feature.said[key] = word }
                }
                try each(name, feature)
            }
        }
    }

    /// A word or a whole number. Anything longer than a name could be is left out, so nothing can be made to carry it around.
    private static func word(_ bytes: Bytes) throws -> String? {
        var bytes = bytes, word: String?
        while let (field, value) = try bytes.field() {
            switch (field, value) {
            case (1, .piece(let piece)): word = piece.count <= 120 ? bytes.text(piece) : nil
            case (4, .number(let n)), (5, .number(let n)), (7, .number(let n)): word = String(Int64(bitPattern: n))
            case (6, .number(let n)): word = String(Int64(bitPattern: n >> 1) ^ -Int64(bitPattern: n & 1))
            default: break
            }
        }
        return word
    }
}
