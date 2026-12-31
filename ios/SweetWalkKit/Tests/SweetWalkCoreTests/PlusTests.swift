import Foundation
import Testing
@testable import SweetWalkCore

private let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US"))
private let month = Cost("$4.99", each: Term(1, .month))

/// The paid plan: who has it, what's said about it, and what never depends on it. Nothing here goes to Apple, and nothing is ever charged.
struct PlusTests {
    // MARK: Every state (S7)

    @Test func whileItsFree() {
        let plus = Plus(.on, until: at(9, 0, day: 15), isTrial: true, heard: at(9), price: month); #expect(plus.isIn(now: at(9)) && plus.isIn(now: at(8, 59, day: 15)) && plus.standing(now: at(9)) == .free(at(9, 0, day: 15)))
        #expect(words.stands(plus.standing(now: at(9)), month) == "Free until May 15. Then $4.99 a month, until you cancel.")
    }
    @Test func whileItsPaid() {
        let plus = Plus(.on, until: at(9, 0, day: 12, month: 6), heard: at(9), price: month); #expect(plus.isIn(now: at(9, 0, day: 30)) && plus.standing(now: at(9)) == .paid(at(9, 0, day: 12, month: 6)) && words.stands(plus.standing(now: at(9)), month) == "$4.99 a month. The next charge is on June 12.")
    }
    /// They've canceled, and it's theirs until the last day and not a minute longer.
    @Test func whenItsCanceledAndStillOn() {
        let plus = Plus(.on, until: at(9, 0, day: 15), renews: false, heard: at(9)); #expect(plus.isIn(now: at(8, 59, day: 15)) && !plus.isIn(now: at(9, 0, day: 15)) && plus.standing(now: at(9)) == .ending(at(9, 0, day: 15), isTrial: false) && plus.standing(now: at(10, 0, day: 15)) == .over)
        #expect(words.stands(.ending(at(9, 0, day: 15), isTrial: false), month) == "Canceled. It stays on until May 15." && words.stands(.ending(at(9, 0, day: 15), isTrial: true), month) == "Canceled. Free until May 15, and nothing is charged.")
    }
    /// A card was declined. While Apple lets them have it so do we, and after that the board says what's wrong.
    @Test func whenTheCardIsDeclined() {
        let grace = Plus(.grace, until: at(9, 0, day: 18), heard: at(9)); #expect(grace.isIn(now: at(9, 0, day: 17)) && grace.standing(now: at(9)) == .grace(at(9, 0, day: 18)) && !grace.isIn(now: at(9, 0, day: 18)) && grace.standing(now: at(9, 0, day: 18)) == .declined)
        let declined = Plus(.declined, until: at(9), heard: at(9)); #expect(!declined.isIn(now: at(9)) && declined.standing(now: at(9)) == .declined && words.stands(.declined, month)?.contains("couldn't charge your card") == true)
    }
    @Test func whenItsOver() { let plus = Plus(.over, until: at(8), renews: false, heard: at(9)); #expect(!plus.isIn(now: at(9)) && plus.standing(now: at(9)) == .over && words.stands(.over, month) == "Your plan has ended, so no new walks are planned. Asking for one is free.") }
    /// The money is back, so it ends at once, however long it was paid for.
    @Test func whenItsRefunded() { let plus = Plus(.refunded, until: at(9, 0, day: 30), heard: at(9)); #expect(!plus.isIn(now: at(9)) && plus.standing(now: at(9)) == .refunded) }
    @Test func whenTheFamilyShares() {
        let plus = Plus(.on, until: at(9, 0, day: 30), isShared: true, heard: at(9)); #expect(plus.isIn(now: at(9)) && plus.standing(now: at(9)) == .shared(at(9, 0, day: 30)))
        // Somebody else pays, so there's no word about a charge.
        var s = offered(); s.sells = true; s.plus = Plus(.on, until: at(9, 0, day: 20), isTrial: true, isShared: true, heard: at(9), price: month); #expect(s.costsSoon(now: at(9), calendar: cal) == nil)
    }
    /// Without a connection the last word counts, and three days longer when Apple was going to charge again. Then it takes a new one.
    @Test func withoutAConnectionTheLastWordCountsForAWhile() {
        let plus = Plus(.on, until: at(9, 0, day: 15), heard: at(9)); #expect(plus.isIn(now: at(10, 0, day: 15)) && plus.isIn(now: at(8, 59, day: 18)) && !plus.isIn(now: at(9, 0, day: 18)))
        var s = offered(); s.hears(.plus(plus)); s.hears(nil); #expect(s.plus == plus, "no answer changes nothing"); s.hears(.nothing); #expect(s.plus == nil)
    }
    /// A clock that's been set back gives nobody more days, and one that's ahead takes nothing away while Apple says yes.
    @Test func aWrongClockChangesNothing() {
        var s = offered(); s.sells = true; s.hears(.plus(Plus(.on, until: at(9, 0, day: 15), renews: false, heard: at(9)))); s.isSeen(now: at(9, 0, day: 14)); #expect(s.hasPlus(now: at(9, 0, day: 14)))
        s.isSeen(now: at(9, 0, day: 16)); #expect(!s.hasPlus(now: at(9, 0, day: 16)) && !s.hasPlus(now: at(9, 0, day: 13)), "it's later than that already"); s.isSeen(now: at(9, 0, day: 13)); #expect(!s.hasPlus(now: at(9, 0, day: 13)))
        for state in [Plus.State.over, .refunded, .declined] { #expect(!Plus(state, until: at(9, 0, day: 15), heard: at(9, 0, day: 16)).isIn(now: at(9, 0, day: 1)), "\(state)") }
        let ahead = Plus(.on, until: at(9, 0, day: 15), heard: at(9, 0, day: 25)); #expect(ahead.isIn(now: at(9, 0, day: 25)), "Apple has just said yes")
    }

    // MARK: Where there's nothing for sale (S8)

    @Test func aCopyThatSellsNothingHasEverythingAndSaysNothing() {
        var s = offered(); #expect(s.hasPlus(now: at(9)) && s.costsSoon(now: at(9), calendar: cal) == nil); s.sells = true; #expect(!s.hasPlus(now: at(9))); s.sells = false; #expect(s.hasPlus(now: at(9)))
    }

    // MARK: What the board says (S3)

    /// Whatever Apple says it is, in whatever money and for however long. Nothing of it is typed in here.
    @Test func theBoardSaysWhatAppleSays() {
        let ours = Kiosk.month; #expect(words.costs(ours, now: at(9)) == "Free until May 15. Then $4.99 a month, until you cancel." && words.start(ours) == "Start 3 days free" && words.priceSign(ours) == ["$4.99", "A MONTH"])
        let used = PlusOffer(month, free: nil); #expect(words.costs(used, now: at(9)) == "$4.99 a month from today, until you cancel." && words.start(used) == "Start for $4.99 a month"); #expect(!(words.costs(used, now: at(9)) + words.start(used)).localizedCaseInsensitiveContains("free"), "no days are promised to somebody who's had theirs")
        let year = PlusOffer(Cost("39,99 €", each: Term(1, .year)), free: Term(1, .month)); #expect(words.costs(year, now: at(9)) == "Free until June 12. Then 39,99 € a year, until you cancel." && words.start(year) == "Start 1 month free" && words.priceSign(year) == ["39,99 €", "A YEAR"])
        let quarter = PlusOffer(Cost("¥1,500", each: Term(3, .month)), free: Term(2, .week)); #expect(words.costs(quarter, now: at(9)) == "Free until May 26. Then ¥1,500 every 3 months, until you cancel." && words.start(quarter) == "Start 2 weeks free")
        Tongue.$pretend.withValue(.spanish) { #expect(spanish.costs(ours, now: at(9)) == "Gratis hasta el 15 de mayo. Después, $4.99 al mes, hasta que canceles." && spanish.start(ours) == "Empezar 3 días gratis" && spanish.priceSign(ours) == ["$4.99", "AL MES"] && spanish.start(used) == "Empezar por $4.99 al mes") }
        #expect(words.howToCancel == "Cancel any time: open the Settings app, tap your name, then Subscriptions.")
    }

    // MARK: The day before (S4)

    @Test func theWordComesTheDayBeforeAndInTimeToEndIt() throws {
        var s = offered(); s.sells = true; s.rules.earliestHour = 8; s.rules.latestHour = 21; s.plus = Plus(.on, until: at(14, 0, day: 15), isTrial: true, heard: at(14), price: month)
        let then = try #require(s.costsSoon(now: at(14), calendar: cal)); #expect(then == at(12, 0, day: 14)); let note = try #require(words.costsSoon(s.plus!)); #expect(note.title == "Your free days end on May 15" && note.body == "Then it's $4.99 a month. To pay nothing, cancel by \(words.moment(at(14, 0, day: 14))): Settings app, your name, Subscriptions." && note.body.contains("May 14"), "\(note.body)")
        // Never in the middle of the night, and never so late that ending it would cost something.
        for hour in 0..<24 { s.plus!.until = at(hour, 15, day: 15); let at = try #require(s.costsSoon(now: SweetWalkCoreTests.at(9), calendar: cal)); #expect(s.plus!.until.timeIntervalSince(at) >= 26 * 3600 && (8...21).contains(cal.component(.hour, from: at)), "\(at)") }
        // It comes once, and not when nothing will be charged.
        s.plus!.until = at(14, 0, day: 15); #expect(s.costsSoon(now: at(12, 0, day: 14), calendar: cal) == nil)
        for change in [{ $0.renews = false }, { $0.isTrial = false }, { $0.state = .over }, { $0.price = nil }] as [(inout Plus) -> Void] { var t = s; change(&t.plus!); #expect(t.costsSoon(now: at(14), calendar: cal) == nil) }
    }

    // MARK: When it comes up (S2, S4)

    @Test func notBeforeTheFirstSuggestionWasUp() {
        var s = Stall(now: at(9), secret: secret); s.getHelp(true); s.answerJoys(now: at(9)); s.add(dumplings); #expect(!s.maySeePlus); s.look(for: .want(dumplings), now: at(9), calendar: cal); #expect(!s.maySeePlus, "still looking")
        s.putUp(outing(), now: at(9)); #expect(s.maySeePlus); s.no(.tooFar, now: at(9), calendar: cal); s.look(now: at(9), calendar: cal); #expect(s.maySeePlus, "and it stays that way"); s.isPractice = true; #expect(!s.maySeePlus)
    }
    /// It comes up by itself after a walk that was worth it, never after the first one, never beside another question, and never again after a no.
    @Test func itComesUpAfterSomethingGoodAndNotAgainAfterANo() {
        func went(_ s: Stall, _ hour: Int, worthIt: Bool = true) -> Stall { var s = s, o = outing(leave: at(hour)); o.id = UUID(); s.phase = .going(o); s.setOff(now: at(hour)); s.arrive(now: at(hour, 14), calendar: cal); s.rate(worthIt, now: at(hour, 15), calendar: cal); return s }
        func asks(_ s: Stall, health: Bool = false) -> AfterAWalk? { s.asksAfterAWalk(hasHealth: health, maySignIn: false, hasPlans: true) }
        var yes = offered(); yes.getHelp(true); let one = went(yes, 12), two = went(one, 15); #expect(asks(one) == nil && asks(two) == .plus && asks(went(one, 15, worthIt: false)) == nil && two.asksAfterAWalk(hasHealth: false, maySignIn: false) == nil)
        var both = one; both.cameUp(.health); #expect(asks(went(both, 15), health: true) == .plus && asks(went(one, 15), health: true) == .health)
        var no = two; no.passPlus(); #expect(asks(no) == nil && asks(went(no, 18)) == nil && no.maySeePlus, "it's still in Settings"); var has = two; has.setRhythm(Rhythm(), now: at(16), calendar: cal); #expect(asks(has) == nil)
    }

    // MARK: What never depends on it (S5)

    /// It ends in the middle of each of these, and every one of them goes on as if nothing had happened.
    @Test func nothingTheyHaveIsLocked() async throws {
        func ended(_ s: Stall) -> Stall { var s = s; s.sells = true; s.plus = Plus(.over, until: at(8), renews: false, heard: at(8, 30)); return s }
        func same(_ s: Stall, _ step: (inout Stall) -> Void) { var a = s, b = ended(s); step(&a); step(&b); b.sells = a.sells; b.plus = a.plus; #expect(a == b) }
        var plan = offered(); plan.yes(now: at(9), calendar: cal); var out = plan; out.setOff(now: at(12, 30)); let there = KeepTests.walked(), river = want("the river", .place)
        same(plan) { $0.setOff(now: at(12, 30)); $0.arrive(now: at(12, 45), calendar: cal); $0.say(Shout.allCases[0], now: at(12, 46), calendar: cal) }
        same(out) { $0.arrive(now: at(12, 45), calendar: cal) }; same(plan) { $0.changeOfPlan(now: at(10)); $0.back(now: at(10)) }; same(there) { $0.forgetEverything() }; same(there) { $0.rules.longestWalk = 20; $0.add(river) }
        // An order that's in, and what a friend answers.
        let (two, lunch, _) = PlansTests.two(); same(two) { $0.setOff(now: at(12, 30)); PlansTests.tell(&$0, .placed) }; #expect(ended(two).run(for: lunch)?.isSet == true)
        for one in KeepTests.withFriends() { same(one) { s in var all = Friends(); all.people = [Friend(id: "a1", name: "Maya", picture: 2)]; s.hear(all, now: at(10), calendar: cal) } }
        // Asking for a walk is free.
        var asks = ended(somebody()); await asks.ask(.want(dumplings), Around(town: Town([("dumplings", "Lucky Fold", 14)]))); #expect(asks.current?.spot.name == "Lucky Fold")
    }
}
