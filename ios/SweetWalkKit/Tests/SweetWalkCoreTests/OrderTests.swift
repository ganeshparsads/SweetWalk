import Foundation
import Testing
@testable import SweetWalkCore

/// Back and the shop. Calling off a plan calls off its order. Back brings the plan back, but never the order.
struct OrderTests {
    static let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    /// A plan with an order that goes in when they set off.
    static func ordered() -> Stall {
        var s = offered(site: "https://luckyfold.example/"); s.sendRunner(); tell(&s); s.yes(now: at(9), calendar: cal); s.haveItReady(); tell(&s, .waiting); return s
    }
    static func back() -> Stall { var s = ordered(); s.changeOfPlan(now: at(10)); s.back(now: at(10, 1)); return s }
    /// The runner answers whatever is said to it next.
    static func tell(_ s: inout Stall, _ order: RunnerNews.Order.State = .none, _ state: RunnerNews.State = .back, file: SourceLocation = #_sourceLocation) {
        guard let ask = s.toSay else { Issue.record("nothing was said", sourceLocation: file); return }
        let trip: UUID? = switch ask { case .go(let trip): trip.trip; case .news(let id), .off(let id), .stop(let id): id; default: nil }
        s.hear(RunnerNews(trip: trip!, state: state, order: .init(state: order, items: ["dumplings"], cents: 950, ready: order == .placed ? at(12, 44) : nil)), to: ask, now: at(10), calendar: cal)
    }

    @Test func backBringsThePlanBackAndNotTheOrder() throws {
        var s = Self.back(); let was = try #require(s.former?.id)
        guard case .going(let plan) = s.phase else { Issue.record("no plan"); return }
        #expect(s.run?.isWanted == false && s.former?.isOff == true && s.deal == nil)
        #expect(Self.words.order(s) == "It isn't ordered any more.")
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))   // Quit, and come back.
        #expect(s.toSay == .stop(was), "the shop comes first"); Self.tell(&s, .cancelled)
        guard case .go(let again)? = s.toSay else { Issue.record("\(String(describing: s.toSay))"); return }
        #expect(again.items.isEmpty && again.trip == plan.id && again.trip != was, "sent out afresh, to look and not to order")
        Self.tell(&s); #expect(Self.words.order(s) == "It isn't ordered any more.")
        #expect(s.deal.map { Self.words.offer($0).button } == "Have it ready, $9.50"); s.haveItReady()
        guard case .go(let order)? = s.toSay else { Issue.record("\(String(describing: s.toSay))"); return }
        #expect(order.items == ["dumplings"] && order.trip == plan.id && s.former == nil); #expect(Self.words.order(s) == "Asking for it.")
        Self.tell(&s, .waiting); #expect(Self.words.order(s) == "Your helper places the order when you set off." && Self.words.heading(s.run!) == "Dumplings, $9.50")
        s.setOff(now: at(12, 30)); #expect(s.toSay == .off(plan.id))
    }
    /// Nothing was ever ordered, so there's nothing to say about it.
    @Test func backWithoutAnOrderSaysNothing() {
        var s = offered(site: "https://luckyfold.example/"); s.sendRunner(); Self.tell(&s); let id = s.current!.id
        s.no(.tooFar, now: at(9), calendar: cal); s.back(now: at(9)); #expect(s.former == nil && s.run?.id == id && s.run?.isOff == false && s.toSay == nil, "it's been, and what it found still stands")
        s.yes(now: at(9), calendar: cal); #expect(Self.words.order(s) == nil && s.deal != nil)
        // Back came while the runner was still being told to stop. It has stopped, so it has to be sent again.
        var out = offered(site: "https://luckyfold.example/"); out.sendRunner(); Self.tell(&out, .none, .out); let first = out.current!.id
        out.no(.tooFar, now: at(9), calendar: cal); let stop = out.toSay; #expect(stop == .stop(first)); out.back(now: at(9))
        out.hear(RunnerNews(trip: first, state: .back, order: .init(state: .none)), to: stop!, now: at(9), calendar: cal)
        guard case .go(let again)? = out.toSay else { Issue.record("\(String(describing: out.toSay))"); return }; #expect(again.trip != first && out.current?.id == again.trip)
    }
    /// The kitchen may have started already. Then nobody claims it's off, and nobody can order it twice.
    @Test func anOrderThatCantBeCalledOffIsntOfferedAgain() throws {
        var s = Self.ordered(); s.setOff(now: at(12, 30)); Self.tell(&s, .placed); s.changeOfPlan(now: at(12, 31)); s.back(now: at(12, 32))
        #expect(Self.words.order(s) == "Calling off the order." && s.deal == nil); guard case .walking = s.phase else { Issue.record("not on the way"); return }
        Self.tell(&s, .placed); #expect(Self.words.order(s) == "The order couldn't be cancelled, so it may still be waiting for you." && s.deal == nil && s.toSay == nil)
        // The same before they've left, should the shop have been quicker than the plan. The runner is back with the same thing and a price, and still nobody offers it.
        for late in [RunnerNews.Order.State.placed, .unsure] {
            var early = Self.back(); Self.tell(&early, late); Self.tell(&early)
            #expect(try #require(early.run).canBeReady && early.deal == nil, "\(late)"); early.haveItReady(); #expect(early.run?.isWanted == false && early.toSay == nil, "\(late)")
        }
    }
    /// They tapped for it, the answer got lost, and then they changed their mind. The runner may well have heard, so it hears that it's off too.
    @Test func anAnswerThatGotLostIsStillCalledOff() {
        var s = offered(site: "https://luckyfold.example/"); s.sendRunner(); Self.tell(&s); s.yes(now: at(9), calendar: cal); s.haveItReady(); let id = s.current!.id
        var early = s; early.changeOfPlan(now: at(10)); #expect(early.toSay == .stop(id) && Self.words.runner(early.run!) == "Nothing was ordered.", "nothing goes in before they set off")
        s.setOff(now: at(12)); s.changeOfPlan(now: at(12)); #expect(s.toSay == .stop(id) && Self.words.runner(s.run!) == "Calling off the order.", "it may have")
    }
    /// The board that says "not today" says what became of the order too.
    @Test func callingOffAPlanSaysWhatBecameOfItsOrder() {
        var s = Self.ordered(); s.changeOfPlan(now: at(10)); #expect(Self.words.order(s) == "Nothing was ordered.")
        var out = Self.ordered(); out.setOff(now: at(12, 30)); Self.tell(&out, .placed); out.changeOfPlan(now: at(12, 31)); #expect(Self.words.order(out) == "Calling off the order.")
        Self.tell(&out, .cancelled); #expect(Self.words.order(out) == "Lucky Fold knows you're not coming.")
        // Called off, brought back, and called off again without another order: there's nothing left to say about the first.
        s.back(now: at(10, 1)); Self.tell(&s, .cancelled); Self.tell(&s); s.changeOfPlan(now: at(10, 2)); #expect(Self.words.order(s) == nil)
        var quiet = offered(); quiet.yes(now: at(9), calendar: cal); quiet.changeOfPlan(now: at(9, 1)); #expect(Self.words.order(quiet) == nil)
    }
    /// The next plan's page is about the next plan.
    @Test func anotherPlanLeavesItBehind() throws {
        var s = Self.back(), r = SplitMix(1); let was = try #require(s.former?.id)
        s.look(now: at(10, 5), calendar: cal); s.found(.success([Outing(want: bread, spot: spot("Corner Market", 9, site: "https://cornermarket.example/"), leave: at(16), hour: clear().hours[16])]), now: at(10, 5), calendar: cal, using: &r)
        s.sendRunner(); s.yes(now: at(10, 6), calendar: cal)
        #expect(s.plan?.want.id == bread.id && s.former == nil && Self.words.order(s) != "It isn't ordered any more."); #expect(s.toSay == .stop(was), "but the shop still hears that it's off")
    }

    /// Looking for something else says nothing about the plan, so its order stays. It's only called off by a yes to something at the same time, and that says so first.
    @Test(arguments: ["https://cornermarket.example/", nil]) func somethingElseLeavesTheOrderAlone(_ site: String?) {
        var s = Self.ordered(), r = SplitMix(1); let was = s.current!.id, run = s.run
        s.look(for: .minutes(25, .soon), now: at(10), calendar: cal); #expect(s.toSay == nil && s.run(for: was) == run)
        s.found(.success([Outing(want: bread, spot: spot("Corner Market", 9, site: site), leave: at(12), hour: clear().hours[12])]), now: at(10), calendar: cal, using: &r)
        s.sendRunner(); #expect(s.toSay != .stop(was) && s.run(for: was) == run); s.yes(insteadOf: [was], now: at(10), calendar: cal)
        #expect(s.toSay == .stop(was)); Self.tell(&s, .cancelled); #expect(s.toSay != .stop(was) && s.former == nil && Self.words.order(s) == nil, "the new plan has nothing to say about it")
    }

    /// A shop and a runner that follow their own rules, and somebody who can't make up their mind. Whatever they tap, and whatever gets lost on the way,
    /// there's never more than one order on for a plan, never one for a plan that's gone, never one at a price they didn't say yes to, and the page never says it isn't ordered while it is.
    @Test func neverTwoOrdersAndNeverOneNobodyWants() throws {
        struct Runner {
            var orders: [UUID: RunnerNews.Order.State] = [:], over: Set<UUID> = [], ordered: Set<UUID> = [], prices: [UUID: Int] = [:], yeses: [UUID: Yes] = [:]
            /// Now and then it costs something else than a moment ago.
            mutating func answer(_ ask: RunnerAsk, _ r: inout SplitMix) -> RunnerNews {
                var id = UUID()
                func turns() -> Bool { Int.random(in: 0..<5, using: &r) == 0 }
                switch ask {
                case .go(let t):
                    id = t.trip; guard !t.items.isEmpty || t.yes != nil else { break }
                    // The same yes said twice is still one order.
                    if yeses[id] == t.yes, t.yes != nil { break }
                    if over.contains(id) || ordered.contains(id) || t.yes?.deal?.items != t.items || t.yes?.deal?.trip != id { orders[id] = .refused; break }
                    if turns() { prices[id, default: 950] += 50 }
                    if t.yes?.deal?.cents == prices[id, default: 950] { orders[id] = .waiting; yeses[id] = t.yes; ordered.insert(id) } else { orders[id] = .changed }
                case .off(let t): id = t
                    if orders[t] == .waiting { if turns() { prices[t, default: 950] += 50; orders[t] = .changed; ordered.remove(t) } else { orders[t] = .placed } }
                case .stop(let t): id = t; over.insert(t); if [.waiting, .placed].contains(orders[t]) { orders[t] = .cancelled }
                case .news(let t): id = t
                default: break
                }
                return RunnerNews(trip: id, state: .back, order: .init(state: orders[id] ?? .none, items: ["dumplings"], cents: prices[id, default: 950]))
            }
            var on: [UUID] { orders.filter { [.waiting, .placed].contains($0.value) }.map(\.key) }
        }
        var again = 0, reordered = 0, replaced = 0, repriced = 0
        for seed in 0..<400 {
            var r = SplitMix(UInt64(seed)), s = offered(site: "https://luckyfold.example/"), runner = Runner(), now = at(9)
            s.sendRunner()
            for _ in 0..<40 {
                now += 30
                switch Int.random(in: 0..<13, using: &r) {
                case 0, 1: if case .offer(let o) = s.phase { s.yes(insteadOf: Set(s.clashes(with: o, now: now).map(\.id)), now: now, calendar: cal) }
                case 2: s.no(Taste.Reason.allCases.randomElement(using: &r), now: now, calendar: cal)
                case 3: s.changeOfPlan(now: now)
                case 4, 5: if s.canGoBack { s.back(now: now); if s.former != nil { again += 1 } }
                case 6, 7, 8, 9: if s.deal != nil { if !runner.ordered.isEmpty { reordered += 1 }; if s.run?.hasNewPrice == true { repriced += 1 }; s.haveItReady() }
                case 10: if s.run?.hasNewPrice == true { s.goWithout() } else { s.setOff(now: now) }
                // Something else, from a place with a website or without one. During a walk there's nothing to ask with.
                case 11: if case .walking = s.phase { break }
                    if runner.on.contains(where: { $0 == s.current?.id }) { replaced += 1 }
                    s.look(for: .minutes(25, .soon), now: now, calendar: cal)
                    var o = Outing(want: dumplings, spot: spot("Lucky Fold", 12, site: Bool.random(using: &r) ? "https://luckyfold.example/" : nil), leave: at(12, 30), hour: clear().hours[12]); o.outlook = .init(asked: now, mayOrder: true)
                    s.found(.success([o]), now: now, calendar: cal, using: &r); s.sendRunner()
                default: s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))
                }
                // Some messages are answered at once, some not until later, and some answers get lost.
                for _ in 0..<Int.random(in: 0..<4, using: &r) { if let ask = s.toSay { let said = runner.answer(ask, &r); if Int.random(in: 0..<5, using: &r) > 0 { s.hear(said, to: ask, now: now, calendar: cal) } } }
            }
            var said = 0; while let ask = s.toSay, said < 20 { s.hear(runner.answer(ask, &r), to: ask, now: now, calendar: cal); said += 1 }
            #expect(said < 20, "it stops talking")
            let isUp = switch s.phase { case .going, .walking: true; default: false }, planned = Set(s.plans.map(\.id) + (isUp ? [s.current!.id] : []))
            #expect(runner.on.count <= planned.count && planned.isSuperset(of: runner.on), "seed \(seed): an order for nothing")
            for id in runner.on { guard let s = s.about(id) else { Issue.record("seed \(seed): nobody knows it"); continue }; #expect(id == s.current?.id && Self.words.order(s)?.contains("isn't ordered") != true, "seed \(seed)"); #expect(runner.yeses[id] == s.run?.yes && s.run?.yes?.deal?.cents == runner.prices[id, default: 950], "seed \(seed): not what they said yes to") }
            if let up = s.current, Self.words.order(s)?.contains("isn't ordered") == true { #expect(!runner.on.contains(up.id), "seed \(seed): it said it wasn't") }
        }
        #expect(again > 50 && reordered > 20 && replaced > 20 && repriced > 20, "\(again) \(reordered) \(replaced) \(repriced): it has to happen to be worth something")
    }
}
