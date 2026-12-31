import Foundation
import Testing
@testable import SweetWalkCore

/// "With a friend", on or off: one switch at the top of the start board, and every board after it goes by that (S20, S21, S54).
struct WithFriendTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private let maya = want("Maya", .person), sam = want("Sam", .person), pond = want("the pond", .place), park = want("a park", .place)
    private static let near = [("dumplings", "Lucky Fold", 14), ("bakery", "Crumb & Sons", 9), (query(for: "the pond"), "Heron Pond", 12), (query(for: "a park"), "Heron Park", 11), ("coffee", "Small Hours", 8)]
    private func around(_ now: Date = at(10)) -> Around { Around(town: Town(Self.near), now: now) }
    /// Everything that's up: the one in front and the ones beside it.
    private func up(_ s: Stall) -> [Outing] { [s.current].compactMap(\.self) + s.others }
    /// Whoever a board would name or bring up.
    private func isForTwo(_ o: Outing) -> Bool { o.friend != nil || o.want.kind == .person || Together.named(in: o.want.words) != nil }

    @Test func itsJustThemUntilTheySayOtherwise() throws {
        for goals in [[], [Goal.withAFriend]] {
            var s = somebody([dumplings, maya]); s.aim(for: goals, calendar: cal); #expect(!s.isWithFriend, "whatever they said at setup")
            s.go(withFriend: true); #expect(s.isWithFriend); let kept = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(kept.isWithFriend, "it stays until they change it")
            s.go(withFriend: false); #expect(try !s.isWithFriend && !JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)).isWithFriend)
        }
    }
    /// What gets somebody out is no answer to who's coming today. Whoever picks a friend at setup isn't shown only walks for two from then on: the switch is where they say so, each time they look.
    @Test func picksAtSetupNeverTurnItOn() {
        func setUp(_ picks: [Want]) -> Stall { var s = Stall(now: at(9), secret: secret); s.meet(); for want in picks { s.add(want) }; s.welcome(); return s }
        let friend = want("a friend", .person)
        for picks in [[], [friend], [maya], [friend, maya], [dumplings], [friend, dumplings], [pond, maya]] { #expect(!setUp(picks).isWithFriend, "\(picks.map(\.words))") }
        var s = setUp([friend]); s.go(withFriend: true); s.welcome(); #expect(s.isWithFriend, "said before the end of it")
    }
    /// Nobody they haven't named themselves is in any suggestion, whatever is on their list and whenever they go. Nobody is offered to be asked either.
    @Test(arguments: [[want("dumplings"), want("Maya", .person)], [want("Maya", .person)], [want("Maya", .person), want("Sam", .person), want("a park", .place)], []]) func withJustThemNobodyElseComesUp(_ list: [Want]) async throws {
        for goals in [[], [Goal.withAFriend]] { for ask in [nil, Ask.minutes(25, .soon), .minutes(25, .now), .minutes(40, .laterToday), .want(want("dumplings"), .soon), .want(want("a park", .place), .tomorrow)] { for seed in 0..<4 as Range<UInt64> {
            var s = somebody(list) { $0.aim(for: goals, calendar: cal) }; await s.ask(ask, around(), seed: seed)
            for o in up(s) { #expect(!isForTwo(o) && !s.offersToAsk(on: o), "\(o.want.words) with \(o.friend ?? "nobody"), from \(list.map(\.words))") }
            #expect(ask == nil || s.current != nil, "a list with only Maya on it still leads somewhere"); if let next = s.next { #expect(next.kind != .person) }
        } } }
    }
    /// With a friend every one of them is for two, right now as well, and asking is offered on each. Nobody needs a name on their list or a friend in the app for that.
    @Test(arguments: [[want("dumplings"), want("a park", .place), want("Maya", .person)], [want("dumplings"), want("a park", .place)]]) func withAFriendEachOfThemIsForTwo(_ list: [Want]) async throws {
        for ask in [Ask.minutes(25, .soon), .minutes(25, .now), .want(want("dumplings"), .soon), .want(want("a park", .place), .laterToday)] { for seed in 0..<4 as Range<UInt64> {
            var s = somebody(list); s.go(withFriend: true); await s.ask(ask, around(), seed: seed); let all = up(s); #expect(!all.isEmpty)
            for o in all { #expect(isForTwo(o) && s.offersToAsk(on: o), "\(o.want.words) at \(o.spot.name) with \(o.friend ?? "nobody")"); #expect(o.friend == (list.contains { $0.kind == .person } ? "Maya" : "a friend"), "\(o.friend ?? "nobody")") }
            #expect(Set(all.map { "\($0.want.words) \($0.spot.key)" }).count == all.count, "and they're still different from each other")
        } }
    }
    /// A name they type themselves always counts. They've said it, so nothing has to be switched on first.
    @Test func aNameTheyTypeAlwaysCounts() async throws {
        for isOn in [false, true] { for ask in [Ask.want(want("Maya", .person), .soon), .want(want("dumplings with Maya"), .soon)] {
            var s = somebody([dumplings]); s.go(withFriend: isOn); await s.ask(ask, around()); let o = try #require(s.current)
            #expect(isForTwo(o) && s.offersToAsk(on: o) && s.isWithFriend == isOn, "\(o.want.words) with \(o.friend ?? "nobody")")
        } }
    }
    /// What was found by itself before they changed it was for the other one, so it isn't the next suggestion any more.
    @Test func whatWasFoundBeforeIsForgotten() async throws {
        var s = somebody([dumplings, maya]), r = SplitMix(3); _ = s.tease(now: at(9), calendar: cal, using: &r); #expect(s.next?.kind == .food)
        for seed in 0..<12 as Range<UInt64> { var r = SplitMix(seed), only = somebody([maya, sam]); _ = only.tease(now: at(9), calendar: cal, using: &r); #expect(only.next == nil, "nothing about Maya on the board while it's just them") }
        s.go(withFriend: true); #expect(s.isWithFriend); let was = s; s.go(withFriend: true); #expect(s == was, "saying it twice changes nothing")
    }
    @Test func theSwitchIsInBothLanguages() { #expect(say("With a friend") == "With a friend"); #expect(Tongue.$pretend.withValue(.spanish) { say("With a friend") } == "Con un amigo") }
}
