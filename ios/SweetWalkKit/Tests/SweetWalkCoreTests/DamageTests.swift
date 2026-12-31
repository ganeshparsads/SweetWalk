import Foundation
import Testing
@testable import SweetWalkCore

/// Map squares come from outside. Whatever the bytes are, opening one either throws or gives things that are really on that square:
/// it never stops the app, never hangs, and never fills the memory.
struct DamageTests {
    private static let good = [UInt8](fixture("squares/few-14-4825-6156.pbf"))

    /// How many seconds of work reading a long answer may take, unoptimized. Linux reads JSON with code of its own that's three times as slow, and no phone runs that.
    #if canImport(Darwin)
    private static let longestRead = 5.0
    #else
    private static let longestRead = 40.0
    #endif
    /// How long this thread has really worked, in seconds, so a busy computer doesn't count against it.
    static var worked: Double {
        var time = timespec()
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &time)
        return Double(time.tv_sec) + Double(time.tv_nsec) / 1e9
    }
    /// The most this process has ever held at once, in bytes.
    private static var mostHeld: Int {
        #if canImport(Darwin)
        var use = rusage()
        getrusage(RUSAGE_SELF, &use)
        return use.ru_maxrss
        #else
        let line = try? String(contentsOfFile: "/proc/self/status", encoding: .utf8).split(separator: "\n").first { $0.hasPrefix("VmHWM:") }
        return (line?.split(whereSeparator: \.isWhitespace).dropFirst().first.flatMap { Int($0) } ?? 0) * 1024
        #endif
    }

    /// True if it was refused. If it wasn't, everything it gave back is somewhere on the square.
    @discardableResult private func isRefused(_ bytes: [UInt8], _ what: @autoclosure () -> String) -> Bool {
        guard let ground = try? Ground(Data(bytes), on: Real.centralPark) else { return true }
        let square = Real.centralPark, west = square.corner.x - 1e-12, east = square.corner.x + Square.side + 1e-12, north = square.corner.y - 1e-12, south = square.corner.y + Square.side + 1e-12
        let astray = ground.things.map { Flat($0.at) }.filter { p in !(p.x >= west && p.x <= east && p.y >= north && p.y <= south) }.count
        #expect(astray == 0, "\(what()): \(astray) things are somewhere else")
        #expect(ground.things.count <= min(1000, bytes.count), "\(what()): \(ground.things.count) things from \(bytes.count) bytes")
        return false
    }

    /// Cut anywhere but between two layers, it's refused, not half read.
    @Test(.timeLimit(.minutes(5))) func aSquareCutShortIsRefused() throws {
        var file = Bytes(Data(Self.good)), ends: Set<Int> = []
        while try file.field() != nil { ends.insert(file.at) }
        #expect(ends.count == 6)
        let read = (0..<Self.good.count).filter { !ends.contains($0) && !isRefused(Array(Self.good.prefix($0)), "the first \($0) bytes") }
        #expect(read.isEmpty, "\(read.count) lengths were read, from \(read.first ?? 0) bytes")
    }

    /// Real bytes with a few of them flipped, repeated, moved or missing.
    @Test(.timeLimit(.minutes(5))) func aDamagedSquareIsRefusedOrRead() {
        var r = SplitMix(7), refused = 0
        for n in 0..<2000 {
            var b = Self.good
            for _ in 0..<Int.random(in: 1...4, using: &r) {
                let i = Int.random(in: 0..<b.count, using: &r)
                // Half of them keep every length right, or almost nothing would get past the front door.
                switch Int.random(in: 0..<8, using: &r) {
                case 0..<4: b[i] ^= 1 << UInt8.random(in: 0..<8, using: &r)
                case 4: b[i] = [0, 1, 0x7f, 0x80, 0xff].randomElement(using: &r)!
                case 5: b.insert(contentsOf: b[i..<min(b.count, i + 40)], at: Int.random(in: 0...b.count, using: &r))
                case 6: b.removeSubrange(i..<min(b.count, i + Int.random(in: 1...40, using: &r)))
                default: b.insert(contentsOf: Array(repeating: 0xff, count: 9), at: i)
                }
            }
            if isRefused(b, "damaged square \(n)") { refused += 1 }
        }
        #expect((500...1900).contains(refused), "\(refused) of 2000 refused, so both ways out were tried")
    }

    /// Put together correctly, and full of nonsense, so it gets past the reader and has to be survived further in.
    @Test(.timeLimit(.minutes(5))) func nonsenseIsRefusedOrRead() {
        var r = SplitMix(11), refused = 0
        let odd: [UInt64] = [0, 1, 2, 3, 4095, 4096, 8191, 8192, 0x7fff_fffe, 0x7fff_ffff, 0xffff_ffff, 1 << 32, 1 << 62, .max]
        let words = ["class", "subclass", "name", "level", "indoor", "grass", "wood", "park", "playground", "Fountain", "tennis", "artwork", "chess", "fountain", "", ";;;", "0"]
        for n in 0..<2000 {
            func number(_ most: UInt64) -> UInt64 { Int.random(in: 0..<25, using: &r) == 0 ? odd.randomElement(using: &r)! : .random(in: 0...most, using: &r) }
            var file: [UInt8] = []
            for name in ["landcover", "landuse", "poi", "water_name"].shuffled(using: &r).prefix(3) {
                var layer = Sketch.field(1, Array(name.utf8)) + Sketch.field(15, 2)
                for word in words { layer += Sketch.field(3, Array(word.utf8)) + Sketch.field(4, Sketch.field(1, Array(word.utf8))) }
                for _ in 0..<Int.random(in: 1...8, using: &r) {
                    var shape: [UInt8] = [], tags: [UInt8] = []
                    for _ in 0..<Int.random(in: 1...6, using: &r) {
                        let points = Int.random(in: 0...6, using: &r), command = [UInt64(1), 2, 2, 2, 7].randomElement(using: &r)!
                        shape += Sketch.number(number(1) == 0 ? UInt64(points) << 3 | command : number(200) << 3 | command)
                        if command != 7 { for _ in 0..<points * 2 { shape += Sketch.number(number(9000)) } }
                    }
                    for _ in 0..<Int.random(in: 0...3, using: &r) { tags += Sketch.number(number(3)) + Sketch.number(number(16)) }
                    layer += Sketch.field(2, Sketch.field(2, tags) + Sketch.field(3, number(3)) + Sketch.field(4, shape))
                }
                if number(3) == 0 { layer += Sketch.field(5, max(1, number(4096))) }
                file += Sketch.field(3, layer)
            }
            if isRefused(file, "nonsense \(n)") { refused += 1 }
        }
        #expect((500...1900).contains(refused), "\(refused) of 2000 refused, so both ways out were tried")
    }

    /// What somebody would send to stop the app on purpose.
    enum Attack: String, CaseIterable {
        case nothing, aNumberThatNeverEnds, longerThanItIs, longerThanAnything, layersInLayers, aBillionPoints, aBillionTags, tooHeavy, tooManyFeatures, wordsUponWords, oldVersion, noSize
        case aParkOfCorners, courtsAndCorners

        /// Whether it has to be refused, or may be read.
        var isRefused: Bool { ![.layersInLayers, .aParkOfCorners, .courtsAndCorners, .wordsUponWords].contains(self) }
        var bytes: [UInt8] {
            func layer(_ name: String, _ body: [UInt8]) -> [UInt8] { Sketch.field(3, Sketch.field(15, 2) + Sketch.field(1, Array(name.utf8)) + body) }
            switch self {
            case .nothing: return []
            case .aNumberThatNeverEnds: return Array(repeating: 0xff, count: 1 << 20)
            case .longerThanItIs: return [0x1a, 0xff, 0xff, 0x03, 0x78, 0x02]
            case .longerThanAnything: return [0x1a] + Sketch.number(.max)
            case .layersInLayers:
                var backwards: [UInt8] = []
                for _ in 0..<100_000 { backwards += (Sketch.number(3 << 3 | 2) + Sketch.number(UInt64(backwards.count))).reversed() }
                return Sketch.field(3, Sketch.field(15, 2) + backwards.reversed())
            case .aBillionPoints: return DamageTests.park(Sketch.number(1_000_000_000 << 3 | 1) + Array(repeating: 2, count: 1000))
            case .aBillionTags: return layer("poi", Sketch.field(2, [0x12] + Sketch.number(1 << 30) + [0, 0]))
            case .tooHeavy: return layer("poi", Array(repeating: 0, count: Tile.heaviest))
            case .tooManyFeatures: return (0..<9).flatMap { _ in layer("poi", Array(repeating: [0x12, 0] as [UInt8], count: Tile.most / 8).flatMap(\.self)) }
            case .wordsUponWords:
                let long = Sketch.field(3, Array("subclass".utf8)) + Sketch.field(4, Sketch.field(1, Array(String(repeating: "a;", count: 60).utf8)))
                return layer("poi", long + Array(repeating: Sketch.field(2, Sketch.field(2, [0, 0]) + Sketch.field(3, 1) + Sketch.field(4, [9, 2, 2])), count: 5000).flatMap(\.self))
            case .oldVersion: return Sketch(layers: [("poi", [])], version: 1).data.map(\.self)
            case .noSize: return Sketch(layers: [("poi", [])], extent: 0).data.map(\.self)
            case .aParkOfCorners: return DamageTests.corners(100_000)
            case .courtsAndCorners:
                return Sketch(layers: [("poi", (0..<3000).map { Sketch.thing(["class": "pitch", "subclass": "tennis"], $0 % 4000, 100 + $0 / 4000) }),
                                       ("landcover", [Sketch.Feature(shape: 3, said: ["class": "grass", "subclass": "park"], parts: [(0..<9000).map { ($0 % 4096, $0 % 2 * 4000) }])])]).data.map(\.self)
            }
        }
    }
    /// One park, by whatever draws its edge.
    private static func park(_ shape: [UInt8]) -> [UInt8] {
        let words = [("class", "grass"), ("subclass", "park")].map { Sketch.field(3, Array($0.utf8)) + Sketch.field(4, Sketch.field(1, Array($1.utf8))) }.flatMap(\.self)
        return Sketch.field(3, Sketch.field(15, 2) + Sketch.field(1, Array("landcover".utf8)) + words + Sketch.field(2, Sketch.field(2, [0, 0, 1, 1]) + Sketch.field(3, 3) + Sketch.field(4, shape)))
    }
    /// Its edge goes from corner to corner and back, over and over.
    static func corners(_ points: Int) -> [UInt8] {
        let there = Sketch.number(Sketch.zigzag(4220)), back = Sketch.number(Sketch.zigzag(-4220)), start = Sketch.number(Sketch.zigzag(-60))
        let step: [UInt8] = there + there + back + back
        var shape: [UInt8] = [9]; shape += start; shape += start; shape += Sketch.number(UInt64(points) << 3 | 2)
        for _ in 0..<points / 2 { shape += step }
        return park(shape + [15])
    }
    @Test(.timeLimit(.minutes(5)), arguments: Attack.allCases) func attacksDontWork(_ attack: Attack) {
        let bytes = attack.bytes, start = Self.worked, refused = isRefused(bytes, attack.rawValue), took = Self.worked - start
        if attack.isRefused { #expect(refused, "\(attack) was read") }
        #expect(took < 5, "\(attack) took \(took) s, unoptimized")
    }
    /// As much as fits in a file, all of it points. It's opened in a process of its own, or whatever the other tests are doing would count too.
    @Test func openingASquareDoesntFillTheMemory() async {
        #expect(Self.corners(1_000_000).count > Tile.heaviest * 9 / 10)
        await #expect(processExitsWith: .success) {
            let data = Data(DamageTests.corners(1_000_000)), before = DamageTests.mostHeld, ground = try Ground(data, on: Real.centralPark), more = (DamageTests.mostHeld - before) >> 20
            #expect(ground.things.isEmpty); #expect(more < 300, "\(more) MB")
        }
    }

    /// The other two services answer in words. The longest there can be, made to be slow to read, takes a moment, and anything longer is refused.
    @Test(.timeLimit(.minutes(5)), arguments: [
        "0", "{}", "[[[]]]", #"{"title":"Fern Fountain","extract":"\#(String(repeating: "Fern Fountain is a bronze fountain, in Chicago and. ", count: 70))","coordinates":[{"lat":41.88,"lon":-87.62}]}"#,
    ]) func aLongAnswerDoesntHoldUpTheSign(_ record: String) throws {
        let start = Self.worked
        func full(_ size: Int) -> Data { Data(#"{"batchcomplete":true,"query":{"pages":[\#(record)]},"results":[\#(Array(repeating: record, count: size / (record.utf8.count + 1)).joined(separator: ","))]}"#.utf8) }
        func pages(_ size: Int) -> Data { Data(#"{"query":{"pages":[\#(Array(repeating: record, count: size / (record.utf8.count + 1)).joined(separator: ","))]}}"#.utf8) }
        let most = 1 << 20 - 5000
        #expect(try Sights.alive(full(most), now: at(9), calendar: cal).isEmpty); #expect(try Sights.stories(pages(most), near: Dot(41.88, -87.62), named: "", now: at(9)).count <= 20)
        #expect(Self.worked - start < Self.longestRead, "\(Self.worked - start) s, unoptimized")
        #expect(throws: NoAnswer.self) { try Sights.alive(full(1 << 20 + 5000), now: at(9), calendar: cal) }; #expect(throws: NoAnswer.self) { try Sights.stories(pages(1 << 20 + 5000), near: Dot(41.88, -87.62), named: "", now: at(9)) }
    }

    /// Grant Park and the Loop, as sent. The best of several, so that a busy computer doesn't fail it. Optimized, it takes about a hundredth of a second.
    @Test func openingASquareIsQuick() throws {
        let data = Real.bytes[Real.grantPark]!
        let best = try (0..<5).map { _ in
            let start = Self.worked
            _ = try Ground(data, on: Real.grantPark)
            return Self.worked - start
        }.min()!
        #expect(best < 1, "\(best) s, unoptimized")
    }
}
