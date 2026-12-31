import Foundation
import Testing
@testable import SweetWalkCore

/// Real answers from the services the app asks. `Tests/Fixtures/README.md` says where each came from.
func fixture(_ path: String) -> Data { try! Data(contentsOf: repo.appending(path: "ios/SweetWalkKit/Tests/Fixtures/\(path)")) }

/// Real squares: Grant Park and the Loop in Chicago as sent, and lighter copies of the south half of Central Park, the one west of it, and downtown Naperville, Illinois. Nothing is out on the open ocean.
enum Real {
    static let grantPark = Square(x: 4204, y: 6089)!, centralPark = Square(x: 4825, y: 6156)!, west = Square(x: 4824, y: 6156)!, naperville = Square(x: 4180, y: 6095)!, pacific = Square(x: 2000, y: 8000)!
    static let bytes = [grantPark: "grant-park", centralPark: "central-park", west: "central-park-west", naperville: "naperville", pacific: "pacific"].reduce(into: [Square: Data]()) { $0[$1.key] = fixture("squares/\($1.value)-\($1.key.key).pbf") }
    static let grounds = bytes.reduce(into: [Square: Ground]()) { $0[$1.key] = try! Ground($1.value, on: $1.key) }
    static func ground(_ square: Square) -> Ground { grounds[square]! }
}

/// A square drawn by hand, so a test can say exactly what's on it. Distances are in 4096ths.
struct Sketch {
    struct Feature { var shape: UInt64, said: [String: String], parts: [[(Int, Int)]] }
    var layers: [(name: String, features: [Feature])] = []
    var extent: UInt64 = 4096, version: UInt64 = 2

    static func number(_ n: UInt64) -> [UInt8] { var n = n, out: [UInt8] = []; while n > 127 { out.append(UInt8(n & 127) | 128); n >>= 7 }; return out + [UInt8(n)] }
    static func field(_ n: UInt64, _ bytes: [UInt8]) -> [UInt8] { number(n << 3 | 2) + number(UInt64(bytes.count)) + bytes }
    static func field(_ n: UInt64, _ value: UInt64) -> [UInt8] { number(n << 3) + number(value) }
    static func zigzag(_ n: Int) -> UInt64 { UInt64(bitPattern: Int64((n << 1) ^ (n >> 63))) & 0xffff_ffff }

    static func shape(_ feature: Feature) -> [UInt8] {
        var out: [UInt8] = [], x = 0, y = 0
        for part in feature.parts {
            for (i, p) in part.enumerated() {
                if i == 0 { out += number(1 << 3 | 1) }
                if i == 1 { out += number(UInt64(part.count - 1) << 3 | 2) }
                out += number(zigzag(p.0 - x)) + number(zigzag(p.1 - y)); (x, y) = p
            }
            if feature.shape == 3 { out += number(1 << 3 | 7) }
        }
        return out
    }
    var data: Data {
        Data(layers.flatMap { name, features in
            var keys: [String] = [], values: [String] = [], body: [UInt8] = []
            func index(_ word: String, _ words: inout [String]) -> UInt64 { if let i = words.firstIndex(of: word) { return UInt64(i) }; words.append(word); return UInt64(words.count - 1) }
            for f in features {
                let tags = f.said.sorted { $0.key < $1.key }.flatMap { Self.number(index($0.key, &keys)) + Self.number(index($0.value, &values)) }
                body += Self.field(2, Self.field(2, tags) + Self.field(3, f.shape) + Self.field(4, Self.shape(f)))
            }
            let words = keys.flatMap { Self.field(3, Array($0.utf8)) } + values.flatMap { v in Self.field(4, UInt64(v).map { Self.field(5, $0) } ?? Self.field(1, Array(v.utf8))) }
            return Self.field(3, Self.field(15, version) + Self.field(1, Array(name.utf8)) + body + words + Self.field(5, extent))
        })
    }

    static func area(_ said: [String: String], _ rings: [(Int, Int)]...) -> Feature { Feature(shape: 3, said: said, parts: rings) }
    static func box(_ said: [String: String], _ x: ClosedRange<Int>, _ y: ClosedRange<Int>) -> Feature { area(said, [(x.lowerBound, y.lowerBound), (x.upperBound, y.lowerBound), (x.upperBound, y.upperBound), (x.lowerBound, y.upperBound)]) }
    static func thing(_ said: [String: String], _ x: Int, _ y: Int) -> Feature { Feature(shape: 1, said: said, parts: [[(x, y)]]) }
}

/// Where a point is on its square: 0...1 from the north west corner.
private func inside(_ p: Flat, _ square: Square) -> (x: Double, y: Double) { ((p.x - square.corner.x) / Square.side, (p.y - square.corner.y) / Square.side) }

struct SquareTests {
    @Test func thereAndBackToTheSameSpot() {
        var r = SplitMix(1)
        for _ in 0..<2000 {
            let dot = Dot(.random(in: -85...85, using: &r), .random(in: -180..<180, using: &r)), back = Flat(dot).dot
            #expect(abs(back.latitude - dot.latitude) < 1e-7 && abs(back.longitude - dot.longitude) < 1e-7)
        }
    }
    /// Worked out by another program, from the formula as it's usually written.
    @Test(arguments: [
        (Dot(40.7743, -73.9709), 0.294525277778, 0.375755316895, "14-4825-6156"), (Dot(-33.8568, 151.2153), 0.920042500000, 0.600052108916, "14-15073-9831"), (Dot(0, 0), 0.5, 0.5, "14-8192-8192"),
        (Dot(-54.8019, -68.3030), 0.310269444444, 0.682745113620, "14-5083-11186"), (Dot(78.2232, 15.6267), 0.543407500000, 0.138445605997, "14-8903-2268"),
    ]) func itsTheSameMapAsEveryoneElses(_ dot: Dot, _ x: Double, _ y: Double, _ key: String) {
        #expect(abs(Flat(dot).x - x) < 1e-11); #expect(abs(Flat(dot).y - y) < 1e-11)
        #expect(Square(containing: dot).key == key)
        let square = Square(containing: dot), at = inside(Flat(dot), square)
        #expect((0..<1).contains(at.x) && (0..<1).contains(at.y))
    }
    @Test func aSquareIsAlwaysInTheWorld() throws {
        for (x, y) in [(-1, 0), (0, -1), (16384, 0), (0, 16384), (.max, .min)] {
            #expect(Square(x: x, y: y) == nil)
            #expect(throws: DecodingError.self) { try JSONDecoder().decode(Square.self, from: Data(#"{"x":\#(x),"y":\#(y)}"#.utf8)) }
        }
        #expect(try JSONDecoder().decode(Square.self, from: JSONEncoder().encode(Real.grantPark)) == Real.grantPark)
        for dot in [Dot(.nan, .nan), Dot(.infinity, -.infinity), Dot(90, 180), Dot(-90, -180), Dot(1e300, -1e300)] {
            let flat = Flat(dot)
            #expect((0...1).contains(flat.x) && (0...1).contains(flat.y))
            #expect(Square(containing: dot).key.count > 5)
        }
    }

    @Test func coversEverythingNearbyAndNothingElse() {
        var r = SplitMix(2)
        for _ in 0..<300 {
            let dots = (0..<Int.random(in: 1...4, using: &r)).map { _ in Dot(.random(in: 25...49, using: &r), .random(in: -124 ... -67, using: &r)) }, margin = Double.random(in: 1...2500, using: &r)
            let squares = Square.covering(dots, margin: margin, atMost: 200)
            for dot in dots {
                for _ in 0..<20 {
                    let turn = Double.random(in: 0..<2 * .pi, using: &r), out = margin * 0.995 * Double.random(in: 0...1, using: &r).squareRoot()
                    let near = Dot(dot.latitude + cos(turn) * out / 111_320, dot.longitude + sin(turn) * out / 111_320 / cos(dot.latitude * .pi / 180))
                    #expect(squares.contains(Square(containing: near)), "\(near) is \(dot.meters(to: near)) m away, within \(margin)")
                }
            }
            for square in squares {
                // The nearest part of the square to some dot is within the margin.
                let nearest = dots.map { dot -> Double in
                    let at = Flat(dot), x = min(max(at.x, square.corner.x), square.corner.x + Square.side), y = min(max(at.y, square.corner.y), square.corner.y + Square.side)
                    return dot.meters(to: Flat(x: x, y: y).dot)
                }.min()!
                #expect(nearest <= margin * 1.005, "\(square.key) is \(nearest) m away, and only \(margin) was asked for")
            }
        }
    }
    /// The circle around a place can miss the square on the corner. Then the map service never hears about it.
    @Test func theCornerOnlyIfItMatters() {
        let corner = Flat(x: Real.centralPark.corner.x, y: Real.centralPark.corner.y), away = Flat(x: 0, y: Real.centralPark.corner.y + Square.side / 2).around
        func from(_ meters: Double) -> Dot { Flat(x: corner.x + meters / away, y: corner.y + meters / away).dot }
        #expect(Square.covering([from(300)], margin: 400).count == 3)
        #expect(Square.covering([from(300)], margin: 450).count == 4)
        #expect(Square.covering([from(800)], margin: 300) == [Real.centralPark])
    }
    @Test func theMostUsefulComeFirstAndThenItStops() {
        let park = Dot(40.7743, -73.9709), brooklyn = Dot(40.6616, -73.9690)
        let squares = Square.covering([brooklyn, park, Dot(40.7750, -73.9700)], margin: 1500, atMost: 5)
        #expect(squares.count == 5); #expect(squares.first == Square(containing: park)); #expect(squares.contains(Square(containing: brooklyn)))
        #expect(squares == Square.covering([Dot(40.7750, -73.9700), brooklyn, park], margin: 1500, atMost: 5), "the order they're given in doesn't matter")
    }
    @Test func nothingYouAskForIsTooMuch() {
        let far = (0..<200).map { Dot(Double($0) * 0.4 - 40, Double($0) - 100) }
        for margin in [0, -5, .nan, .infinity, 1e12] {
            #expect(Square.covering(far, margin: margin).count <= 9)
            #expect(Square.covering([Dot(84.9, 179.999)], margin: margin, atMost: .max).count < 60_000)
        }
        #expect(Square.covering(far, margin: 500, atMost: 0).isEmpty); #expect(Square.covering(far, margin: 500, atMost: -3).isEmpty); #expect(Square.covering([], margin: 500).isEmpty)
        #expect(Square.covering([Dot(.nan, 0), Dot(0, .infinity), Dot(89.9, 0)], margin: 500).isEmpty, "a dot that's nowhere isn't on a square")
        #expect(Set(Square.covering([Dot(52, 179.9999)], margin: 500).map(\.x)) == [16383, 0], "around the back of the world")
    }
}

struct GroundTests {
    /// Every number in the layers that are used, against a second reader written in another language from the same specification.
    @Test func readsWhatAnotherProgramReads() throws {
        struct Tally: Decodable, Equatable { var features = 0, parts = 0, points = 0, x = 0, y = 0; var classes: [String: Int] = [:] }
        let read = try JSONDecoder().decode([String: [String: Tally]].self, from: fixture("squares/read-by-another-program.json"))
        #expect(read.count == 6)
        for (file, theirs) in read {
            var ours: [String: Tally] = [:]
            try Tile.read(fixture("squares/\(file).pbf"), layers: ["transportation", "water", "landcover", "landuse", "poi", "water_name"]) { layer, feature in
                let parts = try feature.parts(), points = parts.joined()
                ours[layer, default: .init()].features += 1; ours[layer]!.parts += parts.count; ours[layer]!.points += points.count
                for p in points { ours[layer]!.x += Int((p.x * 4096).rounded()); ours[layer]!.y += Int((p.y * 4096).rounded()) }
                if let kind = feature.said["class"] { ours[layer]!.classes[kind, default: 0] += 1 }
            }
            #expect(ours == theirs, "\(file)")
        }
    }
    /// Where Wikipedia says these are.
    @Test(arguments: [
        (Real.grantPark, "Cloud Gate", Dot(41.8827, -87.62333)), (Real.grantPark, "Crown Fountain", Dot(41.88148333, -87.62373333)), (Real.centralPark, "Cherry Hill Fountain", Dot(40.77469444, -73.97269444)), (Real.centralPark, "The Falconer", Dot(40.77411111, -73.97380556)),
    ]) func landmarksAreWhereTheyAre(_ square: Square, _ name: String, _ at: Dot) throws {
        let thing = try #require(Real.ground(square).things.first { $0.name == name })
        #expect(thing.at.meters(to: at) < 40, "\(thing.at.meters(to: at)) m apart")
    }

    @Test func nothingSticksOut() {
        for (square, ground) in Real.grounds {
            let things = ground.things.map { Flat($0.at) }; #expect(things.isEmpty == (square == Real.pacific), "\(square.key)")
            #expect(things.allSatisfy { let at = inside($0, square); return (-1e-9...1 + 1e-9).contains(at.x) && (-1e-9...1 + 1e-9).contains(at.y) }, "\(square.key)")
        }
    }
    @Test func aThingBelongsToTheSquareItsIn() throws {
        func things(_ said: [String: String], _ x: Int, _ y: Int) throws -> [Ground.Thing] { try Ground(Sketch(layers: [("poi", [Sketch.thing(said, x, y)])]).data, on: Real.centralPark).things }
        let art = ["class": "art_gallery", "subclass": "artwork", "name": "Triad"]
        #expect(try things(art, 10, 10).map(\.name) == ["Triad"]); #expect(try things(art, 0, 0).count == 1)
        for (x, y) in [(-1, 10), (10, -1), (4096, 10), (10, 4096)] { #expect(try things(art, x, y).isEmpty, "the neighbor has it") }
        #expect(try things(art.merging(["indoor": "1"]) { $1 }, 10, 10).isEmpty); #expect(try things(art.merging(["level": "3"]) { $1 }, 10, 10).isEmpty)
        for kind in ["bench", "waste_basket", "parking", "bus_stop", "restaurant", "swimming_pool"] { #expect(try things(["class": kind, "subclass": kind], 10, 10).isEmpty, "\(kind)") }
    }
    /// The map doesn't say who a court is for. One in a public park is for everyone.
    @Test func courtsOnlyCountInAPublicPark() throws {
        func things(_ around: Sketch.Feature?, in layer: String = "landcover") throws -> [String] {
            let court = Sketch.thing(["class": "pitch", "subclass": "football;tennis"], 1000, 1000)
            return try Ground(Sketch(layers: [("poi", [court]), (layer, around.map { [$0] } ?? [])]).data, on: Real.centralPark).things.map(\.kind)
        }
        #expect(try things(nil).isEmpty); #expect(try things(Sketch.box(["class": "grass", "subclass": "golf_course"], 500...1500, 500...1500)).isEmpty)
        #expect(try things(Sketch.box(["class": "grass", "subclass": "park"], 500...1500, 500...1500)) == ["tennis"])
        #expect(try things(Sketch.box(["class": "grass", "subclass": "park"], 1500...2500, 500...1500)).isEmpty, "next to a park isn't in it")
        #expect(try things(Sketch.box(["class": "playground"], 990...1010, 990...1010), in: "landuse") == ["tennis"])
    }

    @Test func theAddressIsOnlyFollowedToTheService() throws {
        let real = try Ground.address(from: fixture("squares/planet.json")), square = Real.centralPark
        #expect(Ground.url(real, square)?.absoluteString == "https://tiles.openfreemap.org/planet/20261220_080001_pt/14/4825/6156.pbf")
        for bad in ["http://tiles.openfreemap.org/{z}/{x}/{y}.pbf", "https://tiles.openfreemap.org.example.com/{z}/{x}/{y}.pbf", "https://example.com/{z}/{x}/{y}.pbf", "https://tiles.openfreemap.org@example.com/{z}/{x}/{y}.pbf",
                    "https://me:pw@tiles.openfreemap.org/{z}/{x}/{y}.pbf", "https://tiles.openfreemap.org:8443/{z}/{x}/{y}.pbf", "https://tiles.openfreemap.org/{z}/{x}/{y}.pbf?who=you", "https://tiles.openfreemap.org/{z}/{x}/{y}.pbf#you",
                    "https://tiles.openfreemap.org/{z}/{x}/{y}/{who}.pbf", "https://tiles.openfreemap.org/planet.pbf", "https://tiles.openfreemap.org/{z}/{x}.pbf", "file:///{z}/{x}/{y}", "{z}{x}{y}", ""] {
            #expect(Ground.url(bad, square) == nil, "\(bad)")
            #expect(throws: (any Error).self) { try Ground.address(from: JSONEncoder().encode(["tiles": [bad]])) }
        }
        for nonsense in ["", "{}", "[]", #"{"tiles":[]}"#, #"{"tiles":"x"}"#] { #expect(throws: (any Error).self) { try Ground.address(from: Data(nonsense.utf8)) } }
    }
}
