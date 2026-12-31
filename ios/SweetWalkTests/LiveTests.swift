import SweetWalkCore
import Foundation
import Testing
@testable import SweetWalk

/// The app's own requests, answered by the real map, the real sightings and the real encyclopedia. It needs the internet and says what came back,
/// so it only runs when asked: TEST_RUNNER_SWEETWALK_LIVE=1 npm run test:app -- LiveTests
/// The map stops answering after about fifty questions a minute. This asks about forty, so leave a minute between two runs.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SWEETWALK_LIVE"] != nil))
@MainActor struct LiveTests {
    static let landmarks: [(name: String, here: Here)] = [
        ("Pioneer Courthouse Square", .init(latitude: 45.5189, longitude: -122.6793)), ("Millennium Park", .init(latitude: 41.8826, longitude: -87.6226)), ("Bethesda Terrace", .init(latitude: 40.7738, longitude: -73.9708)),
    ]
    private let outside = Outside { _ in }
    private func say(_ line: String) { print("LIVE \(line)") }
    private func list(_ spots: [Spot]) -> String { spots.isEmpty ? "nothing" : spots.map { "\($0.name), \($0.minutes) min" }.joined(separator: " · ") }

    @Test func placesAreWhatWasAskedFor() async throws {
        for (name, here) in Self.landmarks { for asked in ["dog park", "used bookstore"] {
            let spots = try await outside.spots(for: Lookup(query: asked), near: here, rules: Rules())
            say("\(name), \(asked): \(list(spots))"); #expect(spots.allSatisfy { (1...60).contains($0.minutes) && $0.way == .foot })
        } }
    }
    @Test func groceriesComeFromAShop() async throws {
        for (name, here) in Self.landmarks {
            let spots = try await outside.spots(for: Lookup.rules(for: Want("lemons", .food)!), near: here, rules: Rules())
            say("\(name), lemons: \(list(spots))"); #expect(!spots.isEmpty)
        }
    }
    /// If the map stops knowing bikes, this is where it shows.
    @Test func aRideGoesAsFastAsABike() async throws {
        var rules = Rules(), paces: [Double] = []; rules.pay = .bike
        for (name, here) in Self.landmarks {
            let rides = try await outside.spots(for: Lookup(query: "park"), near: here, rules: rules); say("\(name), a park by bike: \(list(rides))")
            #expect(rides.allSatisfy { $0.way == .bike }); paces += rides.map { Dot(here.latitude, here.longitude).meters(to: $0.at) / Double($0.minutes) }
            let ride = try #require(rides.first), trail = try #require(await outside.trail(from: here, to: ride)); #expect(trail.dots.count > 2)
        }
        // In a straight line people walk about 64 meters a minute. One ride up a hill can be that slow, but not most of them.
        let usual = paces.sorted()[paces.count / 2]; say("rides cover \(Int(usual)) meters a minute"); #expect((100...400).contains(usual))
    }
    @Test func aTypedJoyOpensIntoWhatsThere() async {
        for (name, here) in Self.landmarks { for joy in ["pottery", "chess", "trains"] {
            say("\(name), \(joy): \(await outside.nearby(Joy.rules(for: joy), of: here, rules: Rules()).map(\.words).joined(separator: " · "))")
        } }
    }
    /// What the back of a sign for each of them would say today. Somebody who knows the place can check it.
    @Test func whatsWorthItAtALandmark() async {
        for (name, here) in Self.landmarks {
            let spot = Spot(name: name, latitude: here.latitude, longitude: here.longitude, minutes: 12)
            async let things = outside.things(around: spot), alive = outside.alive(around: spot), stories = outside.stories(around: spot)
            let all = await things + alive + stories; #expect(!all.isEmpty)
            for tip in all { say("\(name): [\(tip.kind)] \(tip.line) (\(tip.source.name))"); #expect(tip.line.count <= Tip.longestLine && tip.until > .now) }
            say("\(name), on the sign: \(Tip.best(all, now: .now, arrive: .now + 1800).map(\.line).joined(separator: " | "))")
        }
    }
}
