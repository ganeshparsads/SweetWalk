import Foundation
import Testing
@testable import SweetWalkCore

/// Three trips the real runner went on, word for word. `test/trips.test.mjs` keeps the file true to the runner.
struct Trips: Decodable {
    struct Step: Decodable {
        struct Line: Decodable { var ask: RunnerAsk, hears: RunnerNews }
        var does: String, at: Date, says: [Line]
    }
    var plain, hostile, table: [Step]
    static let kept = try! RunnerJSON.decoder.decode(Trips.self, from: Data(contentsOf: repo.appending(path: "shared/trips.json")))
}

struct RunTests {
    private let west = calendar("America/Los_Angeles"), words = Words(calendar: calendar("America/Los_Angeles"), locale: Locale(identifier: "en_US"))
    private let start = Trips.kept.plain[0].at, trip = Trips.kept.plain[0].says[0].hears.trip

    /// The outing in the file, on a sign.
    private func stall(site: String? = "https://luckyfold.example/", _ want: Want = want("dumplings"), id: UUID? = nil) -> Stall {
        var s = Stall(now: start, secret: secret), r = SplitMix(1), place = Spot(name: "Lucky Fold", latitude: 45.5231, longitude: -122.6789, minutes: 14, site: site)
        place.way = .foot; s.rules.week = 1500
        for joy in Joy.ready where ["Climbing", "Live music"].contains(joy.words) { s.enjoy(Joy(joy.words, joy.kinds)!, []) }
        s.answerJoys(now: start); s.add(want); s.look(now: start, calendar: west)
        var o = Outing(id: id ?? trip, want: want, spot: place, leave: start + 85 * 60, hour: clear(from: start, hours: 1).hours[0]); o.outlook = .init(asked: start, mayOrder: true)
        s.found(.success([o]), now: start, calendar: west, using: &r)
        return s
    }
    private func hear(_ s: inout Stall, _ state: RunnerNews.Order.State = .none, cents: Int = 950, _ out: RunnerNews.State = .back, errands: [Errand] = [], number: String? = nil, file: SourceLocation = #_sourceLocation) {
        guard let ask = s.toSay, let run = s.run else { Issue.record("nothing was said", sourceLocation: file); return }
        s.hear(RunnerNews(trip: run.id, state: out, errands: errands, order: .init(state: state, items: ["dumplings"], cents: cents, ready: state == .placed ? start + 1000 : nil, number: number)), to: ask, now: start, calendar: cal)
    }
    /// Someone who's asked for it to be ready, and whose runner has said how it will go.
    private func waiting() -> Stall { var s = stall(); s.sendRunner(); hear(&s); s.yes(now: start, calendar: west); s.haveItReady(); hear(&s, .waiting); return s }
    private func does(_ step: String, _ s: inout Stall, _ now: Date) {
        switch step {
        case "putUp": s.sendRunner()
        case "haveItReady": s.yes(now: now, calendar: west); s.haveItReady()
        case "holdIt": s.yes(now: now, calendar: west); if let open = s.openings(now: now) { s.hold(open.deal(at: open.times[0], for: 2), pens: FakePens(), now: now) }
        case "setOff": s.setOff(now: now)
        case "changeOfPlan": s.changeOfPlan(now: now)
        default: Issue.record("nobody does \(step)")
        }
    }

    /// An ask without what every order has and no two have the same: the yes, and the purse it spends from. `YesTests` is about those.
    private func bare(_ ask: RunnerAsk?) -> RunnerAsk? { if case .go(var trip)? = ask { trip.yes = nil; trip.purse = nil; trip.week = nil; return .go(trip) } else { return ask } }
    @Test(arguments: [\Trips.plain, \Trips.hostile, \Trips.table]) func aPhoneSaysExactlyWhatsWrittenDown(_ which: KeyPath<Trips, [Trips.Step]> & Sendable) {
        var s = stall(), heard = 0
        for step in Trips.kept[keyPath: which] {
            does(step.does, &s, step.at)
            for line in step.says {
                #expect(bare(s.toSay) == bare(line.ask), "after \(step.does)")
                s.hear(line.hears, to: line.ask, now: step.at, calendar: cal); heard += 1
            }
            #expect(s.toSay == nil, "and nothing more after \(step.does)")
        }
        #expect(heard >= 5 && s.errands == Trips.kept[keyPath: which].last!.says.last!.hears.errands, "and everything it tried is on the receipt, once")
    }
    @Test func theSignSaysHowItsGoing() {
        /// What stands there after each thing they do.
        func lines(_ trip: [Trips.Step]) -> [String?] {
            var s = stall()
            return trip.map { step in
                does(step.does, &s, step.at); for line in step.says { s.hear(line.hears, to: line.ask, now: step.at, calendar: cal) }
                return [words.heading(s.run!), words.runner(s.run!)].compactMap(\.self).joined(separator: " | ")
            }
        }
        for trip in [Trips.kept.plain, Trips.kept.hostile] {
            let said = lines(trip); #expect(said[0] == "", "there's nothing to say until they can say yes to it")
            #expect(said[1] == "Dumplings, $9.50 | Your helper places the order when you set off.")
            #expect(said[2]?.hasPrefix("Ready at 11:21 | Dumplings, $9.50. You pay when you get there.") == true, "\(said[2] ?? "")"); #expect(said[3] == "Lucky Fold knows you're not coming.", "somebody getting into their website changes nothing for you")
        }
    }
    @Test func aSignSaysWhatWasTriedOnIt() {
        var s = stall(), said: [Words.Blocked?] = []
        for step in Trips.kept.hostile { does(step.does, &s, step.at); for line in step.says { s.hear(line.hears, to: line.ask, now: step.at, calendar: cal) }; said.append(s.run.flatMap(words.stopped)) }
        let blocked = "You didn't ask for that, so it was blocked."
        #expect(said.allSatisfy { $0?.tried == "Your helper tried to order a candle for $18.00." }); #expect(said.map { $0?.after } == [blocked + " Nothing was ordered.", blocked + " Your own order is still on.", blocked + " Your own order is still on.", blocked], "and what that means for whatever they did ask for")
        var t = stall(); t.sendRunner(); for line in Trips.kept.plain[0].says + Trips.kept.plain[1].says { t.hear(line.hears, to: line.ask, now: start, calendar: cal) }
        #expect(t.run != nil && t.run?.overreach == nil, "waiting for you to set off is how it's meant to work")
    }
    /// Whoever keeps something else at that time hears first what goes with the plan they have.
    @Test func whatGoesWithAPlanIsSaidFirst() {
        var s = stall(); #expect(words.costs(s) == nil)
        s.sendRunner(); hear(&s); s.yes(now: start, calendar: west); #expect(words.costs(s) == nil, "nothing but the walk")
        s.haveItReady(); let order = "Without it your order at Lucky Fold gets called off."
        #expect(words.costs(s) == order, "from the tap on"); hear(&s, .waiting); #expect(words.costs(s) == order)
        s.callOff(); #expect(words.costs(s) == nil, "it's off already")
    }
    @Test func aDateFromTheLineBelowGetsOnTheSign() throws {
        func shown(_ line: String, when: String?) -> [String] {
            var s = stall(); s.sendRunner(); guard let ask = s.toSay else { return ["nothing was said"] }
            let tip = Tip(.on, "Weaving Time", line, from: .theirs, asOf: start, until: start + 3600, quote: "Weaving Time", when: when)
            s.hear(RunnerNews(trip: trip, state: .back, tips: [tip], order: .init(state: .none)), to: ask, now: start, calendar: cal)
            return s.current?.tips.map(\.line).filter { $0.hasPrefix("Weaving") } ?? []
        }
        #expect(shown("Weaving Time, until February 14.", when: "October 3, 2026 - February 14, 2027") == ["Weaving Time, until February 14."])
        #expect(shown("Weaving Time, until February 14.", when: nil).isEmpty, "nothing they wrote says so"); #expect(shown("Weaving Time, until March 14.", when: "Through February 14").isEmpty)
        #expect(shown("Weaving Time.", when: nil) == ["Weaving Time."], "a runner from before still works")
    }
    @Test func thoseRulesAreReallyThere() throws {
        struct File: Decodable { struct Rule: Decodable { var id: String }; var policies: [Rule] }
        let ids = Set(try JSONDecoder().decode(File.self, from: Data(contentsOf: repo.appending(path: ".swytchcode/integrations/policies.json"))).policies.map(\.id))
        #expect(Run.overreaches.isSubset(of: ids) && ids.contains(Run.ownWeek) && ids.contains(Run.stillFree))
    }

    @Test func whateverDidntGetThroughIsSaidAgain() throws {
        var s = stall(); s.sendRunner(); let first = s.toSay
        #expect(s.toSay == first && first != nil)
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(s.toSay == first, "even after the app was closed")
        var t = waiting(); t.setOff(now: start); #expect(t.toSay == .off(trip)); hear(&t, .waiting); #expect(t.toSay == .off(trip)); hear(&t, .placed); #expect(t.toSay == nil)
    }
    @Test func aRunnerThatForgotIsToldEverythingAgain() {
        var s = waiting(); s.setOff(now: start); hear(&s, .none, cents: 0, .none)
        guard case .go(let again) = s.toSay else { Issue.record("\(String(describing: s.toSay))"); return }
        #expect(again.items == ["dumplings"] && again.yes == s.run?.yes && again.yes != nil, "with the same yes, which counts once"); hear(&s, .none, .out); #expect(s.toSay == .news(trip)); hear(&s, .waiting); #expect(s.toSay == .off(trip))
    }
    @Test func nothingIsAskedForUntilYouAsk() {
        var s = stall(); s.haveItReady(); s.sendRunner(); s.haveItReady(); hear(&s, .none, .out); s.yes(now: start, calendar: west); s.haveItReady()
        #expect(!s.run!.isWanted, "there's no price yet"); hear(&s, cents: 0); s.haveItReady(); #expect(!s.run!.isWanted, "or they don't have one")
        var t = stall(); t.sendRunner(); hear(&t); #expect(t.run!.canBeReady); t.haveItReady(); #expect(!t.run!.isWanted, "a yes comes first")
        t.yes(now: start, calendar: west); t.setOff(now: start); #expect(t.toSay == nil, "and without an order it's not told that you've set off")
        var pond = stall(Want("the pond", .place)!); pond.sendRunner(); hear(&pond); pond.yes(now: start, calendar: west); pond.haveItReady(); #expect(!pond.run!.isWanted)
    }
    @Test func thereMustBeAWebsite() { var s = stall(site: nil); s.sendRunner(); #expect(s.run == nil && s.toSay == nil) }

    @Test func plansChange() {
        var early = stall(); early.sendRunner(); hear(&early, .none, .out); early.no(.tooFar, now: start, calendar: west); #expect(early.toSay == .stop(trip)); hear(&early); #expect(early.toSay == nil)
        var never = stall(); never.sendRunner(); never.no(nil, now: start, calendar: west); #expect(never.toSay == nil, "it was never heard from, so there's nothing to call off")
        var before = waiting(); before.changeOfPlan(now: start); #expect(before.toSay == .stop(trip) && words.runner(before.run!) == "Nothing was ordered.")
        var out = waiting(); out.setOff(now: start); hear(&out, .placed); out.changeOfPlan(now: start)
        #expect(words.runner(out.run!) == "Calling off the order."); #expect(words.runner(out.run!, silent: true)?.hasPrefix("No word from your helper, so the order may still be on.") == true)
        var gone = out; hear(&out, .cancelled); #expect(out.toSay == nil && words.runner(out.run!) == "Lucky Fold knows you're not coming.")
        hear(&gone, .none, cents: 0, .none); #expect(gone.toSay == nil && words.runner(gone.run!) == "The order couldn't be cancelled. Tell Lucky Fold if you're not coming.", "a runner that forgot can't say it's cancelled")
    }
    /// Calling off a walk whose order may be in is asked about first. Before that, and once it's surely off, there's nothing to ask.
    @Test func onlyAnOrderThatMayBeInIsWorthAQuestion() {
        var s = stall(); s.sendRunner(); hear(&s); s.yes(now: start, calendar: west); #expect(!s.run!.mayBeOrdered); s.haveItReady(); #expect(!s.run!.mayBeOrdered); hear(&s, .waiting); #expect(!s.run!.mayBeOrdered, "it goes in when they leave")
        s.setOff(now: start); #expect(s.run!.mayBeOrdered, "nobody's said yet"); for state in [RunnerNews.Order.State.placed, .unsure] { var t = s; hear(&t, state); #expect(t.run!.mayBeOrdered, "\(state)") }
        var no = s; hear(&no, .refused); #expect(!no.run!.mayBeOrdered); s.changeOfPlan(now: start); #expect(!s.run!.mayBeOrdered, "asked once")
        var plain = stall(); plain.sendRunner(); hear(&plain); plain.yes(now: start, calendar: west); plain.setOff(now: start); #expect(!plain.run!.mayBeOrdered, "nothing was asked for")
    }
    /// The largest words on the board are about the order, and they never say it's cancelled before the shop does.
    @Test func theBoardSaysHowTheOrderEnded() {
        func title(_ s: Stall) -> String { words.calledOff(s).joined(separator: " ") }
        var none = stall(); none.yes(now: start, calendar: west); none.changeOfPlan(now: start); #expect(title(none) == "CHANGE OF PLAN")
        var before = waiting(); before.changeOfPlan(now: start); #expect(title(before) == "CALLED OFF"); hear(&before, .cancelled); #expect(title(before) == "CALLED OFF" && words.order(before) == "Nothing was ordered.", "it never went in")
        for said in [RunnerNews.Order.State.placed, .waiting, nil] {
            var out = waiting(); out.setOff(now: start); if let said { hear(&out, said) }; out.changeOfPlan(now: start); #expect(title(out) == "CALLING IT OFF" && words.order(out) == "Calling off the order.")
            var late = out, lost = out; hear(&out, .cancelled); #expect(title(out) == "ORDER CANCELLED" && words.order(out) == "Lucky Fold knows you're not coming.")
            hear(&late, .placed); #expect(title(late) == "COULDN'T CANCEL" && words.order(late) == "The order couldn't be cancelled. Tell Lucky Fold if you're not coming.")
            hear(&lost, .unsure); #expect(title(lost) == "STILL ON?" && words.order(lost) == "No telling if the order went in. Tell Lucky Fold if you're not coming.")
            // They went back and called it off once more. The first order is still the one that matters.
            late.back(now: start); late.changeOfPlan(now: start); #expect(title(late) == "COULDN'T CANCEL" && words.order(late) == "The order couldn't be cancelled. Tell Lucky Fold if you're not coming.")
        }
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) { var s = waiting(); s.setOff(now: start); s.changeOfPlan(now: start); #expect(words.calledOff(s).count == 2) } }
    }
    @Test func onlyTheirOwnLimitIsTheirsToChange() {
        func refused(_ rule: String?, _ did: String = "Order dumplings for $9.50") -> Run { var s = waiting(); s.setOff(now: start); hear(&s, .refused, errands: [Errand(at: start, did: did, ok: false, rule: rule, why: "No")]); return s.run! }
        #expect(refused("r3-own-week").isOverWeek && !refused("r3-week-cap").isOverWeek && !refused("r1-weather-still-ok").isOverWeek && !refused(nil).isOverWeek && !waiting().run!.isOverWeek)
    }
    @Test func anOrderIsCalledOffEvenAfterTheNextSignIsUp() {
        var s = waiting(); s.setOff(now: start); hear(&s, .placed); s.changeOfPlan(now: start)
        var r = SplitMix(2); s.look(now: start, calendar: west); let next = Outing(want: s.wants[0], spot: s.crate.first?.spot ?? Spot(name: "Two Scoops", latitude: 45.52, longitude: -122.68, minutes: 9, site: "https://twoscoops.example/"), leave: start + 9000, hour: clear(from: start, hours: 1).hours[0])
        s.found(.success([next]), now: start, calendar: west, using: &r); s.sendRunner(); #expect(s.toSay == .stop(trip), "first things first")
        s.hear(RunnerNews(trip: trip, state: .back, order: .init(state: .cancelled)), to: .stop(trip), now: start, calendar: cal)
        guard case .go(let new) = s.toSay else { Issue.record("\(String(describing: s.toSay))"); return }; #expect(new.trip == next.id && s.run?.news == nil)
    }
    @Test func nothingGoesInOnceYoureThere() {
        var s = waiting(); s.setOff(now: start); s.arrive(now: start + 900, calendar: west); #expect(s.toSay == .stop(trip))
        var t = waiting(); t.setOff(now: start); hear(&t, .placed); t.arrive(now: start + 900, calendar: west); #expect(t.toSay == nil && words.pickUp(t.run) == "Dumplings, $9.50. You pay here.")
        var n = waiting(); n.setOff(now: start); hear(&n, .placed, number: "D42"); #expect(words.runner(n.run!) == "Dumplings, $9.50. You pay when you get there.\u{2028}Say D42 at the counter.")
        n.arrive(now: start + 900, calendar: west); #expect(words.pickUp(n.run) == "Dumplings, $9.50. You pay here.\u{2028}Say D42 at the counter.")
        var u = waiting(); u.setOff(now: start); u.wake(now: start + 86400, calendar: west); #expect(u.toSay == nil, "yesterday's order doesn't go in today")
    }
    /// The limit on a week's spending is each person's own, so the runner has to be able to tell two weeks of yours apart from two people's. And no more than that.
    @Test func onlyAnOrderHasAPurseAndItLastsAsLongAsTheLimit() throws {
        var s = stall(); s.sendRunner()
        func purse(_ s: inout Stall, _ now: Date) -> UUID? { if let ask = s.toSay, case .go(let t) = s.withPurse(ask, now: now) { t.purse } else { nil } }
        #expect(purse(&s, start) == nil && s.purse == nil, "looking has none"); hear(&s); s.yes(now: start, calendar: west); s.haveItReady()
        let mine = try #require(purse(&s, start)), day: TimeInterval = 86400
        #expect(purse(&s, start) == mine, "said twice, it's the same one")
        /// Another order, so another yes.
        func again(_ now: Date) -> UUID? { hear(&s, .changed); s.haveItReady(now: now); return purse(&s, now) }
        #expect(again(start + 7.5 * day) == mine, "the limit still counts the last order")
        #expect(again(start + 15 * day) == mine, "and that one counts from then")
        let next = try #require(again(start + 24 * day)); #expect(next != mine, "nobody can follow you for longer than the limit needs")
        #expect(again(start) == next, "a clock set back doesn't start a new week")
        var old = s; old.wake(now: start + 31.9 * day, calendar: west); #expect(old.purse != nil); old.wake(now: start + 32 * day, calendar: west); #expect(old.purse == nil, "and nothing of it is kept for longer either")
        #expect(s.withPurse(.news(trip), now: start) == .news(trip) && s.withPurse(.off(trip), now: start) == .off(trip) && s.withPurse(.stop(trip), now: start) == .stop(trip))
        let looking = RunnerAsk.go(.init(try #require(s.current))); #expect(s.purse != nil && s.withPurse(looking, now: start) == looking, "nor has the next look, once there is one")
        s.forgetEverything(); #expect(s.purse == nil, "erased with the rest")
    }
    @Test func itSpendsNoMoreThanYouSaid() throws {
        #expect(Rules().week == 0 && Rules().most == 0 && Rules().ordersAhead == nil, "nothing, until they've said how much")
        #expect(words.budget(Rules().week) == "$0", "the slider begins at an amount, like every other place on it")
        #expect(Rules.weeks.map(words.budget) == ["$5", "$10", "$15", "$20", "$25", "$30", "$35", "$40", "$45", "$50", "$60", "$70", "$80", "$90", "$100", "$110", "$120", "$130", "$140", "$150", "$160", "$170", "$180", "$190", "$200"])
        func week(_ s: inout Stall) -> Int? { if let ask = s.toSay, case .go(let t) = s.withPurse(ask, now: start) { t.week } else { nil } }
        /// The runner hears exactly what the phone would say, and answers.
        func answer(_ s: inout Stall, _ state: RunnerNews.Order.State) { let ask = s.withPurse(s.toSay!, now: start); s.hear(RunnerNews(trip: trip, state: .back, order: .init(state: state, items: ["dumplings"], cents: 950)), to: ask, now: start, calendar: cal) }
        var s = stall(); s.sendRunner(); #expect(week(&s) == nil, "looking costs nothing"); hear(&s); s.yes(now: start, calendar: west); #expect(s.run!.canBeReady)
        s.rules.week = 0; #expect(!s.run!.canBeReady && words.runner(s.run!) == nil, "nothing's offered to someone who has turned it off"); s.haveItReady(); #expect(!s.run!.isWanted)
        s.rules.week = 1500; s.haveItReady(); #expect(week(&s) == 1500); answer(&s, .waiting); #expect(s.toSay == nil)
        s.rules.week = 0; #expect(week(&s) == 0, "it hears while something's still waiting"); s.setOff(now: start); #expect(week(&s) == 0, "and before it hears that you've left")
        answer(&s, .refused); #expect(s.toSay == nil && words.runner(s.run!) == "Nothing was ordered.")
        var dear = stall(); dear.rules.week = 1500; dear.sendRunner(); hear(&dear, cents: 1501); dear.yes(now: start, calendar: west); #expect(!dear.run!.canBeReady, "and nothing dearer than that")
    }
    @Test func itNeverAsksForEver() {
        var s = stall(); s.sendRunner(); hear(&s); s.yes(now: start, calendar: west); s.haveItReady(); hear(&s, .none); #expect(s.toSay == nil && words.runner(s.run!) == "Nothing was ordered.")
        var t = waiting(); t.setOff(now: start); hear(&t, .placed); t.changeOfPlan(now: start); hear(&t, .placed); #expect(t.toSay == nil, "a place can say it's too late")
    }
    @Test func aNoFromTheRulesIsPassedOn() {
        var s = waiting(); s.setOff(now: start)
        hear(&s, .refused, errands: [Errand(at: start, did: "Check the weather", ok: false, why: "Severe Thunderstorm Warning in effect"), Errand(at: start, did: "Order dumplings for $9.50", ok: false, rule: "r1-weather-still-ok", why: "The weather changed. Pick another time")])
        #expect(words.runner(s.run!) == "Nothing was ordered." && s.toSay == nil); let board = words.trouble(.refused, s.run!)
        #expect(s.run!.snag(isSilent: false) == .refused && board.lines == ["NOTHING", "ORDERED"] && board.text == "Severe Thunderstorm Warning in effect." && board.note == "You can still go and buy it there.")
        // It was fine when they left and isn't any more, or something else is in the way: then it's that.
        func text(_ sky: Errand, _ no: Errand) -> String? { var w = waiting(); w.setOff(now: start); hear(&w, .refused, errands: [sky, no]); return words.trouble(.refused, w.run!).text }
        func order(_ rule: String, _ why: String) -> Errand { Errand(at: start, did: "Order dumplings for $9.50", ok: false, rule: rule, why: why) }
        let rain = Errand(at: start, did: "Check the weather", ok: false, why: "Chance of rain (%) is 98"), dry = Errand(at: start, did: "Check the weather", ok: true)
        #expect(text(rain, order("r1-fresh-weather-code", "No order without a weather check from the last 30 minutes")) == "The chance of rain is 98%.")
        #expect(text(dry, order("r1-weather-still-ok", "The weather changed. Pick another time")) == "The weather changed. Pick another time.")
        #expect(text(rain, order("r3-week-cap", "More than anybody may spend in a week")) == "More than anybody may spend in a week.")
        var t = waiting(); t.setOff(now: start); #expect(words.runner(t.run!, silent: true) == "No word from your helper, so don't count on it being ready."); hear(&t, .unsure); #expect(words.runner(t.run!) == "Ask at Lucky Fold before you order again." && t.toSay == nil)
    }
}
