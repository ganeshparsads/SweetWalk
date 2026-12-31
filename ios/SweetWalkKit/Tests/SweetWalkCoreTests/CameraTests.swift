import Foundation
import Testing
@testable import SweetWalkCore

private extension Camera {
    /// In points from the north west corner.
    func onScreen(_ dot: Dot) -> (x: Double, y: Double) { let p = Flat(dot); return ((p.x - corner.x) / scale, (p.y - corner.y) / scale) }
}

/// Where a map looks. Apple draws the streets, but what's on them is worked out here, so this needs neither a map nor a net.
struct CameraTests {
    /// The room on every map in the app, as wide as a small phone, a tall phone, an iPad and the largest one lying down have it: small on their page, on the other side of a board, on the page about a place, and the one that can be moved.
    static let rooms: [(width: Double, height: Double, margin: Double, foot: Double)] = [271, 338, 722, 1264].flatMap { wide in [(wide, 154, 22, 45), (wide, 224, 28, 50), (wide, 264, 28, 50), (wide, 304, 40, 50), (wide, 404, 40, 50)] }
    private static let home = Dot(45.51893, -122.67924)
    /// So many meters north and east of there.
    private static func near(_ north: Double, _ east: Double) -> Dot { Dot(home.latitude + north / 111_320, home.longitude + east / 111_320 / cos(home.latitude * .pi / 180)) }
    private static func place(_ name: String, _ at: Dot?, _ trail: [Dot] = []) -> Place { Place(id: name, name: name, at: at, site: nil, trail: Trail(trail), known: .met, usual: "dumplings", visits: [], spotted: []) }

    /// Nothing is cut off at the sides, and nothing lies where Apple's logo and link are.
    @Test(arguments: rooms.indices) func everythingHasRoom(_ i: Int) throws {
        let (width, height, margin, foot) = Self.rooms[i]; var r = SplitMix(UInt64(i))
        for _ in 0..<200 {
            let far = Double.random(in: 50...6000, using: &r), dots = (0..<Int.random(in: 1...12, using: &r)).map { _ in Self.near(.random(in: -far...far, using: &r), .random(in: -far...far, using: &r)) }
            let camera = try #require(Camera(fitting: dots, width: width, height: height, margin: margin, foot: foot)), all = dots.map(camera.onScreen)
            for p in all { #expect((margin - 0.01...width - margin + 0.01).contains(p.x) && (margin - 0.01...height - foot + 0.01).contains(p.y), "\(p) in \(width) by \(height)") }
            // It's as near as that allows, or as near as it ever gets, and then it's in the middle.
            let (xs, ys) = (all.map(\.x), all.map(\.y)), wide = xs.max()! - xs.min()!, high = ys.max()! - ys.min()!
            #expect(abs(wide - (width - margin * 2)) < 0.01 || abs(high - (height - margin - foot)) < 0.01 || camera.scale == Square.side / 1100)
            #expect(abs(xs.max()! + xs.min()! - width) < 0.01 && abs(ys.max()! + ys.min()! - (margin + height - foot)) < 0.01)
        }
    }
    /// A place round the corner doesn't fill the map with one crossing.
    @Test func neverTooNear() throws {
        for dots in [[Self.home], [Self.home, Self.near(20, 10)]] {
            let camera = try #require(Camera(fitting: dots, width: 338, height: 224, margin: 28, foot: 50)), across = 338 * camera.meters
            #expect((500...560).contains(across), "\(across) m from side to side")
        }
    }
    @Test func aPointIsAsManyMetersAsItSays() throws {
        for home in [Self.home, Dot(0, 0), Dot(-54.8, -68.3), Dot(64.1, -21.9)] {
            let camera = try #require(Camera(fitting: [home, Dot(home.latitude, home.longitude + 0.01)], width: 338, height: 224, margin: 28, foot: 50)), a = camera.onScreen(home), b = camera.onScreen(Dot(home.latitude, home.longitude + 0.01))
            #expect(abs((b.x - a.x) * camera.meters - home.meters(to: Dot(home.latitude, home.longitude + 0.01))) < 0.5)
        }
    }

    /// Their places and the ways there. Somewhere on a trip is in the list under the map, and doesn't make home a speck.
    @Test func everywhereIsTheTownTheyWereInLast() throws {
        let way = [Self.near(0, 0), Self.near(-900, 0), Self.near(-900, 700)], here = [Self.place("Lucky Fold", Self.near(400, 300)), Self.place("Kite Hill", Self.near(-900, 700), way), Self.place("Corner Market", Self.near(5000, 0))], away = Self.place("The Cellar", Self.near(90_000, 20_000), [Self.near(90_000, 20_000), Self.near(90_500, 20_000)])
        for room in Self.rooms {
            let camera = try #require(Camera(everywhere: here + [away, Self.place("Two Scoops", nil)], width: room.width, height: room.height, margin: room.margin, foot: room.foot))
            func isOn(_ dot: Dot) -> Bool { let p = camera.onScreen(dot); return (room.margin - 0.01...room.width - room.margin + 0.01).contains(p.x) && (room.margin - 0.01...room.height - room.foot + 0.01).contains(p.y) }
            for dot in here.compactMap(\.at) + way { #expect(isOn(dot)) }; #expect(!isOn(away.at!))
            #expect(camera == Camera(everywhere: here, width: room.width, height: room.height, margin: room.margin, foot: room.foot), "as if it had never been there")
        }
        let trip = try #require(Camera(everywhere: [away] + here, width: 338, height: 304, margin: 40, foot: 50)).onScreen(away.at!); #expect((40...298).contains(trip.x) && (40...254).contains(trip.y), "the last one is always on it")
    }
    @Test func nowhereToLookOrNoRoomForIt() {
        #expect(Camera(fitting: [], width: 338, height: 224, margin: 28, foot: 50) == nil && Camera(everywhere: [Self.place("Two Scoops", nil)], width: 338, height: 224, margin: 28, foot: 50) == nil)
        for (width, height) in [(0.0, 0.0), (-16, -16), (56, 224), (338, 78)] { #expect(Camera(fitting: [Self.home], width: width, height: height, margin: 28, foot: 50) == nil, "\(width) by \(height)") }
    }
}
