import Foundation
import Testing
@testable import SweetWalkCore

/// "Change of plan": another walk takes the place of one, and until there's a yes to it the old one is as planned as ever.
@Suite struct ReplaceTests {
    static let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), maya = Friend(id: "a1", name: "Maya", picture: 2), jo = Friend(id: "c3", name: "Jo", picture: 4)
    /// Lunch is ordered, and they're looking for something in its place. It's at the same time.
    private static func looking() -> (s: Stall, old: Outing.ID) {
        var s = offered(); let old = PlansTests.order(&s, at(12, 30)); s.replacesPlan(); PlansTests.suggest(&s, at(12, 40), "bread", at: "Good Bread"); return (s, old)
    }

    @Test func theOldOneStaysUntilThereIsAYesToTheNew() throws {
        var (s, old) = Self.looking(); #expect(s.isReplacing && s.plans.map(\.id) == [old] && s.run(for: old)?.isSet == true, "nothing has been called off")
        #expect(Self.words.title(of: s) == "Pick a new walk")
        // Whatever takes its place may be at the same time, and nobody asks which of the two it is.
        guard case .offer(let new) = s.phase else { Issue.record("\(s.phase)"); return }; #expect(s.clashes(with: new, now: at(9)).isEmpty && s.outFor().isEmpty)
        s.yes(now: at(9), calendar: cal); #expect(s.plans.map(\.id) == [new.id] && !s.isReplacing && s.replacing == nil)
        // The order for the old one is called off, and nothing else is.
        var heard: [RunnerAsk] = []; while let ask = s.toSay, heard.count < 5 { heard.append(ask); PlansTests.tell(&s, .cancelled) }; #expect(heard.contains(.stop(old)))
    }
    @Test func goingBackLosesNothing() {
        var (s, old) = Self.looking(); let run = s.run(for: old); s.keepsPlan(); #expect(s.show(old, now: at(9)) && s.plan?.id == old && s.run(for: old) == run && !s.isReplacing && s.plans.count == 1)
        // Home is as good a way out as any. After that a yes to something else is one more walk, and at the same time it's asked about.
        (s, old) = Self.looking(); s.keepsPlan(); guard case .offer(let new) = s.phase else { Issue.record("\(s.phase)"); return }; #expect(s.clashes(with: new, now: at(9)).map(\.id) == [old]); let was = s; s.yes(now: at(9), calendar: cal); #expect(s == was)
        (s, old) = Self.looking(); s.leave(now: at(9)); #expect(s.plan?.id == old && s.replacing == nil)
    }
    /// One at another time gives way as well, and the walks they've planned besides that one stay.
    @Test func onlyThatOneGivesWay() {
        var (s, lunch, dinner) = PlansTests.two(); s.show(lunch, now: at(9)); s.replacesPlan(); PlansTests.suggest(&s, at(15), "bread", at: "Good Bread"); let other = s.run(for: dinner)
        s.yes(now: at(9), calendar: cal); #expect(s.plans.count == 2 && s.plans.last?.id == dinner && s.plans.first?.id != lunch && s.run(for: dinner) == other)
        // A step for one that waits doesn't end it.
        (s, lunch, dinner) = PlansTests.two(); s.show(lunch, now: at(9)); s.replacesPlan(); PlansTests.suggest(&s, at(15), "bread", at: "Good Bread"); s.each { _ in }; #expect(s.replaced == lunch)
    }
    /// She hears that it's off with the yes to the new one, and not a moment sooner.
    @Test func aFriendIsToldOnceItIsReallyOff() {
        var friends = Friends(); friends.people = [Self.maya, Self.jo]; var s = offered(); s.phase = .offer(outing(company: "Maya")); s.yes(now: at(9), calendar: cal); s.ask(Self.maya, now: at(9), calendar: cal)
        friends.asks = [Invite(friend: Self.maya.id, along: s.plan!.along(s.together[0].id, cal), isIn: true, hasRung: true)]; s.hear(friends, now: at(9), calendar: cal)
        #expect(Self.words.coming(s.counts(on: s.plan!, now: at(9)))?.lines == ["MAYA", "IS COMING"] && Self.words.coming(s.counts(on: s.plan!, now: at(9)))?.text == "Maya said yes to this walk. We'll let Maya know it's off.")
        s.replacesPlan(); #expect(s.toTell(friends, now: at(9)).isEmpty); PlansTests.suggest(&s, at(12, 40), "bread", at: "Good Bread"); #expect(s.isReplacing && s.toTell(friends, now: at(9)).isEmpty)
        s.yes(now: at(9), calendar: cal); #expect(!s.toTell(friends, now: at(9)).isEmpty && s.plans.count == 1)
    }
    @Test func whatTheQuestionsSay() throws {
        var s = offered(); s.yes(now: at(9), calendar: cal); let o = try #require(s.plan)
        #expect(Self.words.changing(o, of: 1, now: at(9)).text == "\(o.spot.name), at 12:30."); #expect(Self.words.changing(o, of: 2, now: at(9)).text.hasSuffix(". Your other walks stay as they are."))
        // Somebody who hasn't said anything yet isn't coming.
        s.ask(Self.maya, now: at(9), calendar: cal); #expect(Self.words.coming(s.counts(on: o, now: at(9))) == nil && Self.words.coming([]) == nil)
        Tongue.$pretend.withValue(.spanish) { #expect(Self.words.untilThen == "Nada cambia hasta que elijas otro paseo.") }
    }
}
