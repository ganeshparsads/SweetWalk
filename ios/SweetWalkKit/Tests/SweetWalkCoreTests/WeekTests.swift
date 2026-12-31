import Foundation
import Testing
@testable import SweetWalkCore

/// Ordering ahead is theirs to turn on, with a limit for a week that's theirs to set, and past fifty dollars they're told what the week comes to. Swytchcode holds every order to all of that. This is what the app says and sends for it.
struct WeekTests {
    static let words = AheadTests.words
    private func reopened(_ s: Stall) throws -> Stall { try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) }
    private static func rules(_ json: String) throws -> Rules { try JSONDecoder().decode(Rules.self, from: Data(json.utf8)) }
    /// Somebody new, with a plan for dumplings that the helper could have ready.
    private static func new(cents: Int = 950, links: [News.Link] = []) -> Stall { var s = AheadTests.plan(cents: cents, links: links); s.rules.ordersAhead = nil; return s }
    /// Somebody who lets it spend that much, and has ordered for these sums already, each on a walk of its own.
    private static func spent(_ sums: [Int], cents: Int = 750, week: Int = 20_000, at when: Date = at(8)) -> Stall {
        var s = AheadTests.plan(cents: cents); s.rules.week = week; _ = try? s.pen(from: FakePens(), now: at(9)); for sum in sums { s.spend(cents: sum, at: when) }; return s
    }
    /// What goes out next.
    private static func sent(_ s: inout Stall) -> RunnerAsk.Trip? { if let ask = s.toSay, case .go(let trip) = s.withPurse(ask, now: at(9)) { trip } else { nil } }

    /// The helper hears exactly what the phone would say, and answers.
    private static func answer(_ s: inout Stall, _ order: RunnerNews.Order, errands: [Errand] = [], now: Date = at(10), file: SourceLocation = #_sourceLocation) {
        guard let next = s.toSay, let trip = s.run?.id else { Issue.record("nothing was said", sourceLocation: file); return }
        s.hear(RunnerNews(trip: trip, state: .back, errands: errands, order: order), to: s.withPurse(next, now: now), now: now, calendar: cal)
    }

    // MARK: It's off until they turn it on

    @Test func nothingIsOrderedBeforeTheyHaveTurnedItOn() throws {
        var s = Self.new(); #expect(s.rules.week == 0 && s.deal == nil && s.run?.canBeReady == false)
        // Even something that isn't on the board can't be said yes to.
        var on = s; on.rules.week = 1500; let deal = try #require(on.deal); s.haveItReady(deal, pens: FakePens(), now: at(9)); #expect(s.run?.isWanted == false && s.run?.yes == nil && s.toSay == nil && s.purse == nil)
        #expect(s.ahead(now: at(9)) == .turnOn(or: nil))
    }
    /// One sentence with the limit in it, and one tap. Then the order is a question of its own, with everything in it and what it costs.
    @Test func theFirstOneThatCouldBeOrderedOffersToTurnItOn() throws {
        var s = Self.new(links: [AheadTests.order]); let page = Page(AheadTests.order, for: s.plan!.spot), offer = try #require(s.ahead(now: at(9))), says = Self.words.proposal(offer, for: s.plan!, s.run)
        #expect(offer == .turnOn(or: page), "their own page is still the second choice")
        #expect(says.text == "Your helper can order ahead for you once you say how much it may spend in a week. It asks you before every order." && says.button == "Set a weekly limit" && says.heading == "It could be waiting for you")
        s.rules.week = 1500; #expect(s.toSay == nil && s.run?.isWanted == false && s.run?.yes == nil, "that alone asks nobody for anything")
        let deal = try #require(s.deal); #expect(s.ahead(now: at(9)) == .ready(deal, or: page)); let order = Self.words.proposal(.ready(deal, or: page), for: s.plan!, s.run)
        #expect(order.text.hasPrefix("Dumplings, $9.50.") && order.button == "Have it ready, $9.50")
        s.haveItReady(); let trip = try #require(Self.sent(&s)); #expect(trip.items == ["dumplings"] && trip.week == 1500 && trip.yes?.deal == deal)
        Tongue.$pretend.withValue(.spanish) { #expect(Words(calendar: cal, locale: Locale(identifier: "es_US")).proposal(offer, for: s.plan!, s.run).button == "Fijar un límite semanal") }
    }
    /// Whoever has said no to it isn't asked again, and the rest goes on.
    @Test func whoeverTurnedItOffIsLeftAlone() throws {
        var s = Self.new(links: [AheadTests.order]); s.rules.ordersAhead = false; let page = try #require(Page(AheadTests.order, for: s.plan!.spot))
        #expect(s.deal == nil && s.ahead(now: at(9)) == .page(page) && s.run?.news?.order.cents == 950, "it still looks places up")
        var fresh = offered(site: "https://luckyfold.example/"); fresh.rules.ordersAhead = false; fresh.sendRunner(); #expect(fresh.toSay != nil, "and it's still sent there")
    }
    @Test func itOnlyOffersWhatItCouldReallyOrder() {
        #expect(Self.new(cents: 20_001).ahead(now: at(9)).map { if case .turnOn = $0 { true } else { false } } != true, "that's more than it could ever spend")
        #expect(Self.new(cents: 0).ahead(now: at(9)).map { if case .turnOn = $0 { true } else { false } } != true, "and here there's nothing to order")
        // A yes wouldn't last until then, so there's nothing to turn it on for yet.
        guard case .early? = Self.new().ahead(now: at(20, day: 11)) else { Issue.record("too early for that"); return }
    }
    /// Turned off while something waits to go in, the helper hears that they let it spend nothing any more.
    @Test func turnedOffWhileSomethingWaitsItGoesNoFurther() {
        var s = AheadTests.plan(cents: 950); s.haveItReady(); Self.answer(&s, .init(state: .waiting, items: ["dumplings"], cents: 950)); #expect(s.toSay == nil)
        s.rules.ordersAhead = false; #expect(Self.sent(&s)?.week == 0); s.rules.ordersAhead = true; #expect(s.toSay == nil && s.rules.week == 1500, "back on, it's what it was")
        s.rules.ordersAhead = false; Self.answer(&s, .init(state: .refused, items: ["dumplings"], cents: 950), errands: [Errand(at: at(10), did: "Order dumplings for $9.50", ok: false, rule: "r3-own-week", why: "More than you let it spend in a week")])
        #expect(s.run?.snag(isSilent: false) == .refused && s.run?.mayNotOrder == true); let board = Self.words.trouble(.refused, s.run!); #expect(board.lines == ["NOTHING", "ORDERED"] && board.text == "Ordering ahead is off, so nothing was ordered.")
    }

    // MARK: What older copies saved

    @Test func whoeverPickedAnAmountStaysOnWithIt() throws {
        for cents in [1500, 2500, 4000] { let old = try Self.rules(#"{"longestWalk":30,"spend":\#(cents)}"#); #expect(old.ordersAhead == true && old.week == cents) }
        let nothing = try Self.rules(#"{"longestWalk":30,"spend":0}"#); #expect(nothing.ordersAhead == false && nothing.week == 0 && nothing.most == 0, "\"Nothing\" is off now, and it can be turned on")
        let new = try Self.rules(#"{"longestWalk":30}"#); #expect(new.ordersAhead == nil && new.week == 0)
        // Nobody can have picked any of these, so nothing is ordered on the strength of them.
        for odd in [-1500, 1, 499, 1550, 20_100, 2_000_000] { let read = try Self.rules(#"{"longestWalk":30,"spend":\#(odd),"ordersAhead":true}"#); #expect(read.ordersAhead == false && read.week == 0 && read.most == 0, "\(odd)") }
        for (isOn, most) in [(true, 6000), (false, 6000)] { var now = Rules(); now.week = most; now.ordersAhead = isOn; let again = try JSONDecoder().decode(Rules.self, from: JSONEncoder().encode(now)); #expect(again == now && again.most == most && again.week == (isOn ? most : 0)) }
    }
    @Test func whoeverHasOrderedStaysOnToo() throws {
        func woken(_ s: Stall) throws -> Bool? { var s = try reopened(s); s.rules.ordersAhead = nil; s.wake(now: at(9, 30), calendar: cal); return s.rules.ordersAhead }
        #expect(try woken(OrderTests.ordered()) == true, "something is waiting to go in"); #expect(try woken(Self.new()) == nil, "and somebody new is still asked")
        var before = Self.new(); before.errands = [Errand(at: at(8), did: "Order dumplings for $9.50", ok: true)]; #expect(try woken(before) == true)
        before.errands = [Errand(at: at(8), did: "Order a candle for $18.00", ok: false, rule: "r2-on-the-sign"), Errand(at: at(8), did: "Read luckyfold.example", ok: true)]; #expect(try woken(before) == nil, "what was stopped was nobody's order")
        // What an older app had found is still only an offer to turn it on, however it had been judged there.
        var old = AheadTests.plan(cents: 950); old.rules.ordersAhead = nil; old.run!.most = 1500; #expect(old.deal == nil && old.ahead(now: at(9)) == .turnOn(or: nil))
    }

    // MARK: The slider

    @Test func aFingerStopsAtEveryAmountAndNowhereElse() {
        let scale = Rules.spending, all = [0] + Rules.weeks; #expect(all[1] == 500 && all.last == 20_000 && all.count == 26)
        for (i, cents) in all.enumerated() {
            let share = Double(i) / Double(all.count - 1); #expect(abs(scale.share(of: cents) - share) < 1e-9 && scale.value(at: share) == cents)
            #expect(scale.next(to: cents, isUp: true) == all[min(i + 1, all.count - 1)] && scale.next(to: cents, isUp: false) == all[max(i - 1, 0)])
        }
        for n in 0...400 { #expect(all.contains(scale.value(at: Double(n) / 400))) }; #expect(scale.value(at: -1) == 0 && scale.value(at: 2) == 20_000)
        #expect(scale.share(of: 5500) > scale.share(of: 5000) && scale.share(of: 5500) < scale.share(of: 6000))
    }
    /// It never lets the helper spend more than what they typed.
    @Test func whatTheyTypeNeverComesToMore() {
        for (typed, cents) in [("60", 6000), ("$60", 6000), ("60 dollars", 6000), ("200", 20_000), ("5", 500), ("47", 4500), ("55", 5000), ("59.99", 5000), ("199", 19_000), ("201", 20_000), ("99999999999999999999999", 20_000), ("4", 0), ("0", 0), ("-20", 2000)] { #expect(Rules.dollars(in: typed) == cents, "\(typed)") }
        for none in ["", "$", "lots"] { #expect(Rules.dollars(in: none) == nil) }
        for n in 5...400 { let cents = Rules.dollars(in: "\(n)")!; #expect(cents <= n * 100 && Rules.weeks.contains(cents)) }
    }
    @Test func pastFiftyThePageSaysThatTheyWillBeTold() {
        var rules = Rules(); for cents in Rules.weeks { rules.week = cents; #expect((Self.words.tellsPast(rules) != nil) == (cents > 5000), "\(cents)") }
        #expect(Self.words.tellsPast(rules) == "That's more than $50 a week. Before an order takes you past that, it tells you what your week comes to."); rules.ordersAhead = false; #expect(Self.words.tellsPast(rules) == nil)
    }

    // MARK: Past fifty dollars

    @Test func anOrderPastFiftySaysWhatTheWeekComesTo() throws {
        var s = Self.spent([2500, 2500]); let deal = try #require(s.deal); #expect(deal.told == 5750 && deal.cents == 750)
        let says = Self.words.offer(deal); #expect(says.text == "Dumplings, $7.50. That makes $57.50 this week. Your helper orders it when you set off, and you pay there." && says.button == "Have it ready, $7.50")
        #expect(says.parts.last == "Dumplings, $7.50. That makes $57.50 this week. You pay there.", "it stands with the price, right above the button")
        for one in [Self.words.offer(deal, atSquare: true), Self.words.offer(deal, theirs: "Lucky Fold")] { #expect(one.text.contains("$7.50. That makes $57.50 this week.")) }
        // What they were told is part of what they signed, and one tap is enough for both.
        s.haveItReady(); let trip = try #require(Self.sent(&s)); #expect(trip.yes?.say.contains(#""told":5750,"#) == true && trip.yes?.deal == deal && trip.week == 20_000)
        Tongue.$pretend.withValue(.spanish) { #expect(Words(calendar: cal, locale: Locale(identifier: "es_US")).offer(deal).text.contains("Con eso llevas $57.50 esta semana.")) }
    }
    @Test func upToFiftyNothingIsSaidAndNothingIsSigned() throws {
        for sums in [[], [2500], [2500, 1750]] { var s = Self.spent(sums); let deal = try #require(s.deal); #expect(deal.told == nil && !Self.words.offer(deal).text.contains("this week"), "\(sums)"); s.haveItReady(); #expect(try #require(Self.sent(&s)?.yes).say.contains("told") == false, "a yes reads as it always did, so a helper from before this can read it too") }
        #expect(Self.spent([2500, 1751]).deal?.told == 5001, "and one cent more is said")
    }
    /// One order made into two is two orders, and they're added up.
    @Test func splittingOneInTwoChangesNothing() throws {
        var s = Self.spent([2500, 1500], cents: 900); #expect(s.deal?.told == nil); s.haveItReady(); Self.answer(&s, .init(state: .waiting, items: ["dumplings"], cents: 900)); s.setOff(now: at(12, 30)); Self.answer(&s, .init(state: .placed, items: ["dumplings"], cents: 900), now: at(12, 30))
        #expect(s.purse?.spent?.map(\.cents) == [2500, 1500, 900])
        var next = Self.spent([], cents: 150); next.purse = s.purse; #expect(next.deal?.told == 5050)
    }
    @Test func onlyWhatWentInTheLastSevenDaysCounts() {
        #expect(Self.spent([2500, 2500], at: at(12, 31, day: 5)).deal?.told == 5750, "they leave at half past twelve on the twelfth"); #expect(Self.spent([2500, 2500], at: at(12, 29, day: 5)).deal?.told == nil)
    }
    /// What costs more than they let it spend in a week isn't offered. When it's what they've ordered already, the rules say no, and the board says why and leads to the limit.
    @Test func theirOwnLimitComesFirst() {
        #expect(Self.spent([], week: 500).deal == nil && Self.spent([], week: 1000).deal?.cents == 750 && Self.spent([], cents: 2500, week: 2000).deal == nil)
        var full = Self.spent([950], week: 1500); #expect(full.deal != nil); full.haveItReady(); Self.answer(&full, .init(state: .refused, items: ["dumplings"], cents: 750), errands: [Errand(at: at(10), did: "Order dumplings for $7.50", ok: false, rule: "r3-own-week", why: "More than you let it spend in a week")])
        #expect(full.run?.isOverWeek == true && Self.words.trouble(.refused, full.run!).text == "That's more than you let your helper spend this week." && full.purse?.spent?.map(\.cents) == [950], "and that one doesn't count")
    }
    /// Whoever calls it off before they set off and goes after all has spent nothing, so the same order is still theirs to have. One that was called off on the way had gone in, and the order book counts it too.
    @Test func whatNeverWentInDoesntCount() throws {
        for isOut in [false, true] {
            var s = Self.spent([], cents: 950, week: 1500); s.haveItReady(); Self.answer(&s, .init(state: .waiting, items: ["dumplings"], cents: 950))
            if isOut { s.setOff(now: at(12, 30)); Self.answer(&s, .init(state: .placed, items: ["dumplings"], cents: 950), now: at(12, 30)) }
            s.changeOfPlan(now: at(12, 31)); Self.answer(&s, .init(state: .cancelled, items: ["dumplings"], cents: 950), now: at(12, 31)); #expect(s.purse?.spent?.map(\.cents) == (isOut ? [950] : nil))
            if !isOut { s.back(now: at(12, 32)); AheadTests.hear(&s, order: .init(state: .none, items: ["dumplings"], cents: 950)); let deal = try #require(s.deal); #expect(s.left(before: deal) == 1500 && !s.isTooMuch(deal)) }
        }
    }
    /// It's kept with the key that signs, so both are gone together, and a new key starts at nothing. So does the order book.
    @Test func whatWentInIsKeptAsLongAsItsKey() throws {
        var s = AheadTests.plan(cents: 950); s.haveItReady(); Self.answer(&s, .init(state: .waiting, items: ["dumplings"], cents: 950)); #expect(s.purse?.spent == nil, "it hasn't gone in yet")
        s.setOff(now: at(12, 30)); Self.answer(&s, .init(state: .placed, items: ["dumplings"], cents: 950), now: at(12, 30)); #expect(s.purse?.spent?.map(\.cents) == [950]); s = try reopened(s); #expect(s.purse?.spent?.map(\.cents) == [950]); s.wake(now: at(12, day: 21), calendar: cal); #expect(s.purse == nil)
    }
    /// Another device of theirs has ordered as well. The order book knows, and nothing was ordered: they read what it really comes to, and the same tap says yes to that.
    @Test func whatThisPhoneDidntKnowIsSaidBeforeTheNextYes() throws {
        var s = Self.spent([]); s.haveItReady(); #expect(Self.sent(&s)?.yes?.deal?.told == nil)
        AheadTests.hear(&s, order: .init(state: .changed, items: ["dumplings"], cents: 750, week: 5750)); let deal = try #require(s.deal); #expect(deal.told == 5750 && deal.cents == 750 && s.run?.snag(isSilent: false) == .changed)
        let board = Self.words.trouble(.changed, s.run!, deal); #expect(board.lines == ["PAST $50", "THIS WEEK"] && board.spoken == "Past $50 this week")
        #expect(board.text == "This phone didn't know about everything you've ordered this week, so nothing was ordered." && board.note == "Dumplings, $7.50. That makes $57.50 this week. You'd still pay there.")
        s.haveItReady(); #expect(Self.sent(&s)?.yes?.deal == deal)
        // And a price that changed says both.
        var dear = Self.spent([2500, 2500]); dear.haveItReady(); AheadTests.hear(&dear, order: .init(state: .changed, items: ["dumplings"], cents: 850)); let new = try #require(dear.deal); #expect(new.told == 5850)
        let changed = Self.words.trouble(.changed, dear.run!, new); #expect(changed.lines == ["THE PRICE", "CHANGED"] && changed.note == "Dumplings, now $8.50. That makes $58.50 this week. You'd still pay there.")
    }
    /// The live helper may be older than the app. It knows three amounts and nobody who was told anything, so it says no, and they read that.
    @Test func anOlderHelperGivesAClearAnswer() throws {
        let caps = try RunnerJSON.decoder.decode(RunnerRules.Caps.self, from: Data(#"{"order":2500,"week":4000}"#.utf8)); #expect(caps == .init(order: 2500, week: 4000) && caps.told == nil)
        for (rule, why, text) in [("r3-own-week", "More than you let it spend in a week", "That's more than you let your helper spend this week."), ("r9-your-yes", "That yes isn't from this phone", "That yes isn't from this phone.")] {
            var s = Self.spent([2500, 2500]); s.haveItReady(); AheadTests.hear(&s, order: .init(state: .refused, items: ["dumplings"], cents: 750), errands: [Errand(at: at(10), did: "Order dumplings for $7.50", ok: false, rule: rule, why: why)])
            #expect(s.run?.snag(isSilent: false) == .refused); let board = Self.words.trouble(.refused, s.run!); #expect(board.lines == ["NOTHING", "ORDERED"] && board.text == text && board.note == "You can still go and buy it there.")
        }
    }
    /// And the app that's out now reads what the new helper says. It knows nothing of a week in there, so it's a price like any other.
    @Test func whatANewHelperSaysIsWrittenTheOneWay() throws {
        let said = RunnerNews.Order(state: .changed, items: ["dumplings"], cents: 950, week: 5750), text = String(decoding: try RunnerJSON.encoder.encode(said), as: UTF8.self)
        #expect(text == #"{"cents":950,"items":["dumplings"],"state":"changed","week":5750}"#); #expect(try RunnerJSON.decoder.decode(RunnerNews.Order.self, from: Data(text.utf8)) == said)
        #expect(!String(decoding: try RunnerJSON.encoder.encode(RunnerNews.Order(state: .changed, items: ["dumplings"], cents: 950)), as: UTF8.self).contains("week"))
    }
}
