import Foundation
import Testing
@testable import SweetWalkCore

private func shared<T: Decodable>(_ file: String, _ type: T.Type) throws -> T { try JSONDecoder().decode(type, from: Data(contentsOf: repo.appending(path: "shared/\(file).json"))) }

struct TipTests {
    struct Cases: Decodable {
        struct Case: Decodable, CustomTestStringConvertible { var name, place, text, quote, thing, line: String; var when, no: String?; var testDescription: String { name } }
        var cases: [Case]
    }
    @Test(arguments: try! shared("backed-cases", Cases.self).cases) func aSentenceRestsOnItsSource(_ c: Cases.Case) {
        #expect(Backed.objection(line: c.line, thing: c.thing, quote: c.quote, when: c.when ?? "", in: c.text, about: c.place) == c.no)
    }

    private func tip(_ kind: Tip.Kind, _ thing: String, asOf: Date = at(9), until: Date = at(23)) -> Tip { Tip(kind, thing, "\(thing.capitalizedFirst) is there.", from: .map, asOf: asOf, until: until) }

    @Test func whatWontWaitComesFirst() {
        let all = [tip(.story, "an old mill"), tip(.art, "a bronze"), tip(.alive, "a heron"), tip(.on, "a street fair")]
        #expect(Tip.best(all, now: at(10), arrive: at(12)).map(\.thing) == ["a street fair", "a heron", "a bronze"])
    }
    @Test func whatYouLikeComesBeforeThat() {
        let all = [tip(.on, "a street fair"), tip(.alive, "a heron"), tip(.play, "a climbing wall")]
        #expect(Tip.best(all, liked: { $0.thing.contains("climbing") }, now: at(10), arrive: at(12)).first?.thing == "a climbing wall")
    }
    @Test func noTwoOfAKindAndNeverMoreThanThree() {
        let all = [tip(.alive, "a heron"), tip(.alive, "an owl"), tip(.on, "a fair"), tip(.art, "a bronze"), tip(.view, "the pond")], best = Tip.best(all, now: at(10), arrive: at(12))
        #expect(best.count == 3); #expect(Set(best.map(\.kind)).count == 3)
    }
    @Test func nothingThatWillBeOverWhenYouGetThere() {
        #expect(Tip.best([tip(.on, "a market", until: at(11, 30))], now: at(10), arrive: at(12)).isEmpty)
        #expect(Tip.best([tip(.on, "a market", asOf: at(9, 0, day: 14))], now: at(10), arrive: at(12)).isEmpty, "something from the future is a mistake, not a tip")
    }
    @Test func newerSightingsWinATie() {
        let old = tip(.alive, "an owl", asOf: at(9, 0, day: 1)), new = tip(.alive, "a heron", asOf: at(8))
        #expect(Tip.best([old, new], now: at(10), arrive: at(12)).map(\.thing) == ["a heron"])
    }
}

struct RunnerTests {
    private func every<T: Codable & Equatable>(_ type: T.Type, _ messages: [Any]) throws {
        #expect(!messages.isEmpty)
        for message in messages {
            let sent = try JSONSerialization.data(withJSONObject: message, options: [.sortedKeys, .withoutEscapingSlashes])
            #expect(String(decoding: try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(T.self, from: sent)), as: UTF8.self) == String(decoding: sent, as: UTF8.self))
        }
    }
    private let file = try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "shared/runner.json"))) as! [String: Any]

    @Test func bothSidesWriteTheSameMessages() throws {
        // These are from before an app could pay at Square. This one can, and says so wherever that counts. `PayTests` goes through the ones that say it.
        for old in (file["asks"] as! [[String: Any]]).filter({ $0["do"] as? String != "open" }) {
            var now = old; if ["go", "off"].contains(old["do"] as? String) { now["pays"] = true }
            #expect(String(decoding: try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(RunnerAsk.self, from: PayFile.bytes(old))), as: UTF8.self) == String(decoding: PayFile.bytes(now), as: UTF8.self))
        }
        try every(RunnerNews.self, file["news"] as! [[String: Any]])
        try every(RunnerRules.self, [file["rules"]!])
        #expect(file["weeks"] as? [Int] == Rules.weeks, "the amounts to choose from are the ones there's a rule for")
    }
    @Test func anythingElseIsRefused() throws {
        // The phone writes asks and never reads one, so anything extra beside a yes is the helper's to notice.
        for case let bad as [String: Any] in file["refused"] as! [Any] where bad["why"] as? String != "a yes with something extra beside it" {
            let sent = try JSONSerialization.data(withJSONObject: bad["ask"]!)
            #expect(throws: (any Error).self, "\(bad["why"]!)") { try RunnerJSON.decoder.decode(RunnerAsk.self, from: sent) }
        }
    }
    /// The whole of what a runner learns. Adding a field to `Trip` has to be a decision, so it has to be made here too.
    @Test func theRunnerLearnsNothingElse() throws {
        let go = RunnerAsk.go(.init(trip: UUID(), want: "dumplings", items: ["dumplings"], place: .init(name: "Lucky Fold", site: "https://luckyfold.example/", area: "45.52,-122.68"), leave: at(12, 30), minutes: 14))
        let sent = try #require(JSONSerialization.jsonObject(with: RunnerJSON.encoder.encode(go)) as? [String: Any]), place = try #require(sent["place"] as? [String: Any])
        #expect(Set(sent.keys) == ["v", "do", "trip", "want", "items", "place", "leave", "minutes", "pays"])
        #expect(Set(place.keys) == ["name", "site", "area"])
    }
}

struct TrailTests {
    /// North for 400 meters, then east for 400, with a wobble too small to matter.
    private let corner = (0...40).map { i -> Dot in
        let wobble = i.isMultiple(of: 2) ? 0.00001 : -0.00001
        return i <= 20 ? Dot(45.5 + Double(i) * 0.00018, -122.6 + wobble) : Dot(45.5036 + wobble, -122.6 + Double(i - 20) * 0.000257)
    }
    @Test func keepsTheCornersAndDropsTheWobble() throws {
        let trail = try #require(Trail(corner))
        #expect(trail.dots.count <= 5); #expect(trail.dots.first == corner.first); #expect(trail.dots.last == corner.last)
        for dot in corner { #expect(zip(trail.dots, trail.dots.dropFirst()).contains { a, b in (0...50).contains { t in Dot(lerp(a.latitude, b.latitude, Double(t) / 50), lerp(a.longitude, b.longitude, Double(t) / 50)).meters(to: dot) < 10 } }) }
    }
    /// In meters.
    private func length(_ dots: [Dot]) -> Double { zip(dots, dots.dropFirst()).reduce(0) { $0 + $1.0.meters(to: $1.1) } }
    @Test func onePieceForEveryMinuteAndTheGapsBetweenThem() throws {
        let trail = try #require(Trail(corner)), all = trail.minutes(15, gap: 12, give: 5), each = trail.meters / 15
        #expect(all.count == 15); for piece in all { #expect(abs(length(piece) - (each - 12)) < 0.5, "\(length(piece)) of \(each)") }
        for (a, b) in zip(all, all.dropFirst()) { #expect(abs(a.last!.meters(to: b.first!) - 12) < 0.5) }
        #expect(all[0][0].meters(to: corner[0]) < 7 && all[14].last!.meters(to: corner.last!) < 7, "from door to door")
        #expect(all.map(\.count) == Array(repeating: 2, count: 7) + [3] + Array(repeating: 2, count: 7), "the eighth goes round the corner, and the corner stays one")
    }
    /// A gap that's right for a short way would eat up a long one on the same small map.
    @Test func aGapNeverTakesMoreThanAThirdOfItsMinute() throws {
        let trail = try #require(Trail(corner)), all = trail.minutes(60, gap: 12, give: 5), each = trail.meters / 60
        #expect(all.count == 60); for piece in all { #expect(abs(length(piece) - each * 0.66) < 0.1) }
        for odd in [-5, 0, .infinity] { #expect(trail.minutes(3, gap: odd, give: 5).allSatisfy { $0.count > 1 && length($0) > 50 }, "\(odd)") }
        #expect(trail.minutes(0, gap: 12, give: 5).isEmpty && trail.minutes(-4, gap: 12, give: 5).isEmpty)
    }
    /// A path in a park that zigzags every few meters. A mark is ten points wide on the map, so along all of that it would fold into a blob.
    @Test func aMinuteRunsAlongTheWayAndNotRoundItsWiggles() throws {
        let dots = (0...200).map { i in Dot(40.77 + Double(i) * 0.00005, -73.97 + (i.isMultiple(of: 2) ? 0.0001 : -0.0001)) }, trail = try #require(Trail(dots)), all = trail.minutes(10, gap: 24, give: 24)
        #expect(trail.dots.count > 150, "it's still a zigzag when it gets here"); #expect(all.map(\.count) == Array(repeating: 2, count: 10), "straight on")
        for piece in all { #expect(piece[0].latitude < piece[1].latitude && abs(piece[0].longitude - piece[1].longitude) < 1e-9) }
        for (a, b) in zip(all, all.dropFirst()) { #expect(a[1].latitude < b[0].latitude, "one after the other") }
    }
    @Test func survivesBeingSavedAndNeverGoesNowhere() throws {
        let trail = try #require(Trail(corner)), saved = try JSONEncoder().encode(trail), back = try JSONDecoder().decode(Trail.self, from: saved)
        #expect(saved.count < 200); #expect(back.dots.count == trail.dots.count)
        for (a, b) in zip(back.dots, trail.dots) { #expect(a.meters(to: b) < 1.2) }
        #expect(Trail([]) == nil); #expect(Trail([Dot(1, 1)]) == nil); #expect(Trail([Dot(1, 1), Dot(1, 1)]) == nil); #expect(Trail([Dot(.nan, 1), Dot(1, 1)]) == nil)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(Trail.self, from: Data("[1,2,3]".utf8)) }
    }
}
