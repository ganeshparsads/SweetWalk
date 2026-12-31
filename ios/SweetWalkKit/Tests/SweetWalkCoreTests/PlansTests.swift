import Foundation
import Testing
@testable import SweetWalkCore

/// More than one walk is planned at a time. Each keeps everything that's its own.
struct PlansTests {
    static let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), site = "https://luckyfold.example/"

    /// Dumplings at Lucky Fold, as a suggestion that's up. At another time it's the same place, the same thing and the same price, so nothing but the walk itself tells two of them apart.
    static func suggest(_ s: inout Stall, _ leave: Date, _ words: String = "dumplings", at place: String = "Lucky Fold", site: String? = PlansTests.site, now: Date = at(9)) {
        var r = SplitMix(1), o = Outing(want: words == "dumplings" ? dumplings : want(words), spot: spot(place, 14, site: site), leave: leave, hour: clear().hours[12]); o.outlook = .init(asked: now, mayOrder: true)
        s.look(for: .want(o.want), now: now, calendar: cal); s.found(.success([o]), now: now, calendar: cal, using: &r); s.sendRunner()
    }
    /// The helper answers whatever is said to it next, about the walk that was asked about.
    @discardableResult static func tell(_ s: inout Stall, _ order: RunnerNews.Order.State = .none, cents: Int = 950, now: Date = at(9), booking: RunnerNews.Booking? = nil) -> RunnerAsk? {
        guard let ask = s.toSay else { return nil }
        s.hear(RunnerNews(trip: ask.about!, state: .back, order: .init(state: order, items: ["dumplings"], cents: cents), booking: booking), to: ask, now: now, calendar: cal); return ask
    }
    /// A plan with an order that goes in when they set off.
    static func order(_ s: inout Stall, _ leave: Date, now: Date = at(9)) -> Outing.ID {
        suggest(&s, leave, now: now); tell(&s, now: now); s.yes(now: now, calendar: cal); s.haveItReady(now: now); tell(&s, .waiting, now: now); return s.plan!.id
    }
    /// Lunch and dinner, ordered at the same shop for the same price.
    static func two() -> (s: Stall, lunch: Outing.ID, dinner: Outing.ID) { var s = offered(); let lunch = order(&s, at(12, 30)), dinner = order(&s, at(17, 30)); return (s, lunch, dinner) }

    // MARK: Whose order it is

    /// A yes to an order belongs to one walk and to one price. Whatever is said about one of the two, the other's order is what it was.
    @Test func aYesBelongsToOneWalkAndOnePrice() throws {
        let (s, lunch, dinner) = Self.two(); #expect(lunch != dinner && s.plans.map(\.id) == [lunch, dinner] && s.toSay == nil)
        let first = try #require(s.run(for: lunch)), second = try #require(s.run(for: dinner)), yeses = [first, second].compactMap(\.yes)
        #expect(yeses.map { $0.deal?.trip } == [lunch, dinner] && yeses[0] != yeses[1] && yeses.allSatisfy { $0.deal?.cents == 950 } && first.isSet && second.isSet)
        // The shop wants more for one of them. The yes to the other is still for what it was, and only the one that's asked about gets a new one.
        for (changed, other) in [(lunch, dinner), (dinner, lunch)] {
            var t = s; t.show(changed, now: at(9)); let was = t.run(for: other)
            t.hear(RunnerNews(trip: changed, state: .back, order: .init(state: .changed, items: ["dumplings"], cents: 1200)), to: .go(.init(t.plan!)), now: at(9), calendar: cal)
            #expect(t.run(for: changed)?.hasNewPrice == true && t.run(for: other) == was && t.deal?.trip == changed && t.deal?.cents == 1200)
            // What stands on the board is about that walk. With the other one up a tap on it signs nothing.
            let shown = try #require(t.deal); var turned = t; turned.show(other, now: at(9)); let before = turned; turned.haveItReady(shown, pens: FakePens(), now: at(9)); #expect(turned == before)
            t.haveItReady(); #expect(t.run(for: changed)?.yes?.deal == shown && t.run(for: other) == was)
            guard case .go(let trip)? = t.toSay else { Issue.record("\(String(describing: t.toSay))"); return }; #expect(trip.trip == changed && trip.yes?.deal?.trip == changed && trip.yes?.deal?.cents == 1200)
        }
    }
    /// Two walks to the same shop, for the same thing at the same price, and no yes to either so far. A yes that was meant for one of them signs nothing for the other.
    @Test func aYesMeantForOneSignsNothingForTheOther() throws {
        var s = offered(); Self.suggest(&s, at(12, 30)); Self.tell(&s); s.yes(now: at(9), calendar: cal); let lunch = s.plan!.id, forLunch = try #require(s.deal)
        Self.suggest(&s, at(17, 30)); Self.tell(&s); s.yes(now: at(9), calendar: cal); let dinner = s.plan!.id, forDinner = try #require(s.deal)
        #expect(forLunch.trip == lunch && forDinner.trip == dinner && forLunch.cents == forDinner.cents && forLunch.shop == forDinner.shop)
        let was = s; s.haveItReady(forLunch, pens: FakePens(), now: at(9)); #expect(s == was && s.toSay == nil)
        s.haveItReady(forDinner, pens: FakePens(), now: at(9)); #expect(s.run(for: dinner)?.yes?.deal == forDinner && s.run(for: lunch) == was.run(for: lunch) && s.run(for: lunch)?.isWanted == false)
        s.show(lunch, now: at(9)); let up = s; s.haveItReady(forDinner, pens: FakePens(), now: at(9)); #expect(s == up && s.deal == forLunch)
    }
    /// Nothing goes in for a walk nobody has set off on, and calling one off stops that one alone.
    @Test func onlyTheWalkTheyreOnIsOrdered() throws {
        let (s, lunch, dinner) = Self.two()
        for (one, other) in [(lunch, dinner), (dinner, lunch)] {
            var t = s; t.show(one, now: at(12)); #expect(t.plan?.id == one); let was = t.run(for: other)
            t.setOff(now: at(12, 30)); #expect(t.toSay == .off(one)); Self.tell(&t, .placed); #expect(t.toSay == nil && t.run(for: other) == was, "the other one waits for its own way out")
            var off = s; off.show(one, now: at(12)); off.changeOfPlan(now: at(12)); #expect(off.toSay == .stop(one)); Self.tell(&off, .cancelled); #expect(off.toSay == nil && off.run(for: other) == was && off.plans.map(\.id) == [other])
        }
    }
    /// The phone and the helper can be apart for a while, and answers come late. Each one gets to the walk it's about.
    @Test func anAnswerGetsToTheWalkItsAbout() throws {
        var s = offered(); let lunch = Self.order(&s, at(12, 30)); Self.suggest(&s, at(17, 30)); let asked = try #require(s.toSay), was = s.run(for: lunch)
        s.yes(now: at(9), calendar: cal); let dinner = s.plan!.id; s.show(lunch, now: at(9))
        s.hear(RunnerNews(trip: dinner, state: .back, order: .init(state: .none, items: ["dumplings"], cents: 950)), to: asked, now: at(9), calendar: cal)
        #expect(s.plan?.id == lunch && s.run(for: lunch) == was && s.run(for: dinner)?.canBeReady == true)
        // Nobody can pay for one by looking at the other, either.
        s.show(dinner, now: at(9)); s.haveItReady(); s.show(lunch, now: at(9)); #expect(s.toSay?.about == dinner, "what was asked for is said, whichever of them is up"); Self.tell(&s, .waiting); #expect(s.run(for: dinner)?.isSet == true && s.toSay == nil)
        s.hear(RunnerPay(trip: dinner, state: .unpaid, cents: 950, until: at(13), link: "https://squareup.example/pay")); #expect(s.run(for: lunch) == was && s.run(for: dinner)?.pay != nil)
        // One that's about none of them changes nothing.
        let all = s; s.hear(RunnerNews(trip: UUID(), state: .back, order: .init(state: .placed, items: ["dumplings"], cents: 950)), to: asked, now: at(9), calendar: cal); #expect(s == all)
    }

    // MARK: Each with its own

    /// Everything a walk can have: an order, a table, a friend who's in, and an event in their calendar.
    private static func withEverything() async -> (s: Stall, diary: Jotter, lunch: Outing.ID, dinner: Outing.ID) {
        var s = offered(); let diary = Jotter([:]), lunch = order(&s, at(12, 30)); s.ask(maya, now: at(9), calendar: cal); await note(&s, in: diary)
        suggest(&s, at(17, 30), at: "Corner Market", site: "https://cornermarket.example/"); tell(&s, cents: 0, booking: .init(state: .none, times: [at(17, 45)])); s.yes(now: at(9), calendar: cal)
        s.hold(s.openings(now: at(9))!.deal(at: at(17, 45), for: 2), pens: FakePens(), now: at(9)); for _ in 0..<2 { tell(&s, cents: 0, booking: .init(state: .booked, starts: at(17, 45), party: 2, number: "T7")) }; s.ask(jo, now: at(9), calendar: cal); await note(&s, in: diary)
        return (s, diary, lunch, s.plan!.id)
    }
    private static let maya = Friend(id: "a1", name: "Maya", picture: 2), jo = Friend(id: "c3", name: "Jo", picture: 4)
    /// What the app does after every change: one step after another until the calendar says what the plans say.
    private static func note(_ s: inout Stall, in diary: Jotter, now: Date = at(9)) async {
        for _ in 0..<9 { guard let jot = s.toNote(words, isOpen: true, now: now) else { return }; s.note(await diary.take(jot), for: jot) }
        Issue.record("it never settles")
    }
    /// What there is about one of them, wherever it's kept.
    private struct Own: Equatable { var o: Outing?, run: Run?, former: Run?, noted: Noted?, mate: Together?, storm: Storm? }
    private static func own(_ s: Stall, _ id: Outing.ID) -> Own { let it = s.about(id); return Own(o: it?.plan, run: it?.run, former: it?.former, noted: it?.noted, mate: s.together.last { $0.plan == id }, storm: it?.storm) }

    @Test func aSecondWalkIsPlannedBesideTheFirst() async throws {
        let (s, diary, lunch, dinner) = await Self.withEverything()
        #expect(s.plans.map(\.id) == [lunch, dinner] && s.plan?.id == dinner, "the board stays on the one they've just said yes to")
        #expect(diary.all.values.map(\.from).sorted() == [at(12, 30), at(17, 45)] && s.toSay == nil, "a table goes in with its own time"); let one = Self.own(s, lunch), two = Self.own(s, dinner)
        #expect(one.run?.isSet == true && one.run?.seat == nil && one.mate?.friend == "a1" && one.noted?.entry.from == at(12, 30) && one.o?.company == "Maya")
        #expect(two.run?.booking == .booked && two.run?.yes == nil && two.mate?.friend == "c3" && two.noted?.entry.place.contains("Corner Market") == true && two.o?.company == "Jo")
        // Quit, and open it again.
        let again = try s.reopened(); #expect(again == s && Self.own(again, lunch) == one && Self.own(again, dinner) == two)
        // Whichever of them is up, and whatever else they look at, none of that changes.
        var t = again; for id in [lunch, dinner, lunch] { t.show(id, now: at(9)); #expect(t.plan?.id == id && Self.own(t, lunch) == one && Self.own(t, dinner) == two) }
        Self.suggest(&t, at(15), "bread", at: "Two Scoops", site: nil); #expect(t.plans.map(\.id) == [lunch, dinner] && t.current?.spot.name == "Two Scoops"); t.no(nil, now: at(9), calendar: cal)
        #expect(Self.own(t, lunch) == one && Self.own(t, dinner) == two && t.toSay == nil && t.toNote(Self.words, isOpen: true, now: at(9)) == nil && t.loose(now: at(9), calendar: cal).isEmpty, "nobody hears anything of it")
    }
    /// While they look for something else the plan is put aside, and when they go back it's up again. That's no yes, and neither is going after all. What they've typed goes by this.
    @Test func aPlanThatComesBackIsNoYes() {
        var s = offered(); s.yes(now: at(9), calendar: cal); let first = s.plan!.id; var agreed = PlansSoFar(s); #expect(s.agreed == [first])
        func isNew(_ s: Stall) -> Bool { agreed.hasNew(in: s) }
        s.look(for: .want(bread), now: at(9), calendar: cal); #expect(s.plan == nil && !isNew(s)); Self.suggest(&s, at(17, 30), "bread", at: "Two Scoops", site: nil); #expect(s.plan == nil && !isNew(s))
        s.leave(now: at(9)); #expect(s.plan?.id == first && !isNew(s), "two steps back, and it's the old one")
        s.changeOfPlan(now: at(9)); #expect(s.agreed.isEmpty && !isNew(s)); s.back(now: at(9)); #expect(s.plan?.id == first && !isNew(s), "after all")
        // A yes to something new is one, once. Going back and forth between the two isn't, and neither is setting off.
        Self.suggest(&s, at(17, 30), "bread", at: "Two Scoops", site: nil); s.yes(now: at(9), calendar: cal); let second = s.plan!.id; #expect(isNew(s) && !isNew(s) && s.agreed == [first, second])
        for id in [first, second, first] { s.show(id, now: at(9)); #expect(!isNew(s)) }; s.setOff(now: at(12, 30)); #expect(s.agreed == [first, second] && !isNew(s))
        // "Let's go" is a yes as well, though there's never a plan to see.
        var out = Stall(now: at(9), secret: 1); out.add(dumplings); var none = PlansSoFar(out); Self.suggest(&out, at(9), site: nil); out.yes(now: at(9), calendar: cal); out.setOff(now: at(9)); #expect(out.plan == nil && none.hasNew(in: out))
    }
    /// One is off. The other one keeps everything, and what the first one had is given back: the order, the event, and the friend who'd be waiting.
    @Test func callingOneOffTouchesNothingOfTheOther() async {
        let (s, _, lunch, dinner) = await Self.withEverything()
        for (gone, left) in [(lunch, dinner), (dinner, lunch)] {
            var t = s, diary = Jotter([:]); for one in s.allNoted { if let name = one.name { diary = Jotter(diary.all.merging([name: one.entry]) { $1 }) } }
            let was = Self.own(s, left), mate = Self.own(s, gone).mate?.id; t.drop(gone, now: at(9)); #expect(t.plans.map(\.id) == [left] && Self.own(t, left) == was)
            #expect(t.toSay == .stop(gone)); Self.tell(&t, .cancelled, booking: .init(state: .cancelled)); #expect(t.toSay == nil && Self.own(t, left).run == was.run)
            await Self.note(&t, in: diary); #expect(diary.all.values.map(\.from) == [was.noted!.entry.from] && Self.own(t, left).noted == was.noted)
            #expect(t.loose(now: at(9), calendar: cal).map(\.id) == [mate], "and only that friend goes by something that's off")
        }
    }
    /// With the helper out of reach more than one order can be waiting to be called off. Each of them is, once it's back.
    @Test func everyOrderThatsOffIsCalledOff() throws {
        var (s, lunch, dinner) = Self.two(); let third = Self.order(&s, at(15)); s.drop(lunch, now: at(9)); s.drop(dinner, now: at(9)); s.drop(third, now: at(9)); s = try s.reopened()
        var told: [UUID] = []; while case .stop(let id)? = s.toSay, told.count < 9 { told.append(id); Self.tell(&s, .cancelled) }
        #expect(Set(told) == [lunch, dinner, third] && told.count == 3 && s.toSay == nil && s.plans.isEmpty)
    }
    /// A step for one that waits is that one's own step. What's up doesn't notice, not even in passing.
    @Test func aStepForOneThatWaitsLeavesWhatsUp() async {
        let (s, _, lunch, dinner) = await Self.withEverything(); var states: [Stall] = [s]
        var one = s; one.show(lunch, now: at(12, 30)); one.setOff(now: at(12, 30)); states.append(one); one.arrive(now: at(12, 44), calendar: cal); states.append(one)
        one = s; one.look(for: .minutes(25, .soon), now: at(9), calendar: cal); states.append(one); one = s; Self.suggest(&one, at(15), site: nil); states.append(one); one.no(.tooFar, now: at(9), calendar: cal); states.append(one)
        for s in states { for id in [lunch, dinner] where s.planned(id) != nil { var t = s; let its = t.on(id) { $0.plan?.id }; #expect(its == id && t == s) } }
        #expect(states.allSatisfy { !$0.upcoming.isEmpty }); var none = s; #expect(none.on(UUID()) { _ in true } == nil && none == s)
    }
    /// What came out with the last build is on people's phones, with a plan in it. It opens with that plan up, and there's room for a second one beside it.
    @Test func aFileFromBeforeOpensAsItWas() throws {
        let data = try Data(contentsOf: repo.appending(path: "ios/SweetWalkKit/Tests/Fixtures/stall-202612271442.json")), all = try JSONDecoder().decode(KeepTests.Left.self, from: data).stalls.filter { $0.plan != nil }
        #expect(all.contains { $0.run?.isWanted == true } && all.contains { $0.noted != nil })
        for was in all {
            #expect(was.upcoming.isEmpty && was.missed.isEmpty && was.plans == [was.plan!]); let plan = was.plan!, one = Self.own(was, plan.id), later = plan.home + 3600
            var s = was; Self.suggest(&s, later, now: plan.leave - 7200); if let ask = s.toSay, ask.about == s.current?.id { Self.tell(&s, now: plan.leave - 7200) }; s.yes(now: plan.leave - 7200, calendar: cal)
            #expect(s.plans.map(\.id) == [plan.id, s.plan!.id] && Self.own(s, plan.id) == one)
        }
    }

    // MARK: Which one leads

    /// The walk that's next leads. When it's over, called off or its time has gone, it's the one after that, without a tap.
    @Test func theOneAfterThatTakesItsPlace() async {
        let (s, _, lunch, dinner) = await Self.withEverything(), two = Self.own(s, dinner)
        var t = s; t.wake(now: at(9, 5), calendar: cal); #expect(t.plan?.id == dinner, "whoever comes right back finds what they had"); t.wake(now: at(9, 15), calendar: cal); #expect(t.plan?.id == lunch, "and later it's the one that's next")
        var over = t; over.setOff(now: at(12, 30)); over.arrive(now: at(12, 44), calendar: cal); #expect(over.plans.map(\.id) == [dinner]); over.say(.sweet, now: at(12, 50), calendar: cal)
        #expect(over.plan?.id == dinner && Self.own(over, dinner) == two && over.crate.last?.id == lunch); over.tookItsPlace(true, now: at(12, 51))
        var off = t; off.changeOfPlan(now: at(10)); #expect(off.phase == .closed(.declined(nil)) && off.canGoBack && off.plans.map(\.id) == [dinner], "there's a moment to take it back")
        var undone = off; undone.back(now: at(10)); #expect(undone.plan?.leave == at(12, 30) && undone.plans.count == 2 && Self.own(undone, dinner) == two && undone.plan.flatMap { undone.run(for: $0.id) }?.yes == nil, "it's back, and an order for it takes another yes"); off.leave(now: at(10)); #expect(off.plan?.id == dinner && Self.own(off, dinner) == two)
        var gone = t; gone.wake(now: at(14), calendar: cal); #expect(gone.plan?.id == dinner && Self.own(gone, dinner).run == two.run && gone.missed.map(\.id) == [lunch])
        gone.wake(now: at(9, day: 13), calendar: cal); #expect(gone.plans.isEmpty && gone.missed.map(\.id) == [lunch, dinner] && gone.phase == .looking, "with nothing planned it's a day like any other")
        // Something they only looked at gives way when it's nearly time to leave, and not before that.
        var other = t; Self.suggest(&other, at(15), "bread", at: "Two Scoops", site: nil, now: at(11)); other.wake(now: at(11, 30), calendar: cal); #expect(other.current?.spot.name == "Two Scoops"); other.wake(now: at(12, 5), calendar: cal); #expect(other.plan?.id == lunch)
        // Out on one of them, that's what's up.
        var out = t; out.setOff(now: at(12, 30)); #expect(!out.show(dinner, now: at(12, 31)) && out.isOut); out.wake(now: at(12, 50), calendar: cal); #expect(out.isOut)
    }
    /// The one that waits can be called off by the weather, too. It's looked at the same way, and what's up doesn't change.
    @Test func theWeatherIsLookedAtForEach() throws {
        let (s, lunch, dinner) = Self.two(); var t = s, r = SplitMix(1); let wet = clear(hours: 48) { $0.rainPct = $0.start > at(16) ? 95 : 0 }
        t.show(lunch, now: at(9)); let up = t; for id in [lunch, dinner] { t.on(id) { $0.check(wet, asked: at(9), busy: [], at: home, now: at(9), calendar: cal, using: &r) } }
        #expect(t.phase.outing?.id == lunch && t.storm == nil && t.run == up.run); let turned = try #require(t.about(dinner)); #expect(turned.hasTurned && turned.reasonToStay != nil && turned.plan?.id == dinner && t.plans.map(\.id) == [lunch, dinner])
        t = try t.reopened(); t.show(dinner, now: at(9)); #expect(t.hasTurned && t.reasonToStay == turned.reasonToStay && t.goodDays == turned.goodDays)
    }
    /// Ten minutes before each of them there's a word about it, and a tap on that puts that one up. With the weather in the way of one there's none about leaving for it, and the others keep theirs.
    @Test func eachRingsBeforeItsOwnTime() {
        var (s, lunch, dinner) = Self.two(), r = SplitMix(1); let all = Self.words.reminders(s, atMost: 4, now: at(9)); #expect(all.map { $0.nudge?.at } == [at(12, 20), at(17, 20)] && all.map { $0.nudge?.note.about } == [lunch, dinner] && s.plan?.id == dinner)
        s.on(dinner) { $0.check(clear(hours: 48) { $0.rainPct = $0.start > at(16) ? 95 : 0 }, asked: at(9), busy: [], at: home, now: at(9), calendar: cal, using: &r) }
        let wet = Self.words.reminders(s, atMost: 4, now: at(9)); #expect(wet.map { $0.nudge?.at } == [at(12, 20), nil]); #expect(Self.words.reminders(s, atMost: 1, now: at(9)).count == 1)
    }

    // MARK: Two at the same time

    /// Door to door, from the minute they leave until they're back. Back at the minute the next one starts is no clash, and neither is anything on another day.
    @Test func onlyWalksAtTheSameTimeClash() {
        var s = offered(); let lunch = Self.order(&s, at(12, 30)), o = s.plan!; #expect(o.home == at(13, 18))
        func other(_ leave: Date) -> Outing { outing(leave: leave) }
        for (leave, isOne) in [(at(11, 42), false), (at(11, 43), true), (at(12, 30), true), (at(13, 17), true), (at(13, 18), false), (at(12, 30, day: 13), false)] { #expect(s.clashes(with: other(leave), now: at(9)).map(\.id) == (isOne ? [lunch] : []), "\(leave)") }
        #expect(s.clashes(with: o, now: at(9)).isEmpty, "never with itself")
    }
    /// Then a yes only counts when it names every walk it's instead of. Those are off, orders and all, and the rest stays.
    @Test func aYesAtTheSameTimeSaysWhatItsInsteadOf() {
        let (two, lunch, dinner) = Self.two(); var s = two; Self.suggest(&s, at(12, 50), "bread", at: "Corner Market", site: nil); let up = s.current!.id
        var mute = s; mute.yes(now: at(9), calendar: cal); #expect(mute == s, "nothing happens without a word about it"); mute.yes(insteadOf: [dinner], now: at(9), calendar: cal); #expect(mute == s, "nor when it's about another one")
        s.yes(insteadOf: [lunch], now: at(9), calendar: cal); #expect(s.plans.map(\.id) == [up, dinner] && s.toSay == .stop(lunch) && s.run(for: dinner)?.isSet == true)
        // Named, but not at the same time: that one has nothing to do with it.
        var free = two; Self.suggest(&free, at(15), "bread", at: "Corner Market", site: nil); free.yes(insteadOf: [lunch, dinner], now: at(9), calendar: cal); #expect(free.plans.count == 3 && free.toSay == nil)
        // Right now, too, and for the one found by itself.
        var now = two; now.look(for: .want(bread, .now), lifting: Lift(calendar: true), now: at(12, 20), calendar: cal); var o = outing("bread", minutes: 9, leave: at(12, 20)).toAnOpenDoor; o.isNow = true; now.putUp(o, now: at(12, 20)); var gone = now
        now.goNow(nil, busy: [], now: at(12, 20), calendar: cal); #expect(!now.isOut && now.plans.map(\.id) == [lunch, dinner]); gone.goNow(nil, insteadOf: [lunch], busy: [], now: at(12, 20), calendar: cal); #expect(gone.isOut && gone.plans.map(\.id) == [dinner])
        var kept = two; kept.show(lunch, now: at(9)); kept.changeOfPlan(now: at(9)); kept.keep(Next(outing: outing("bread", leave: at(17, 40)), others: []), now: at(9), calendar: cal); #expect(kept.plans.map(\.id) == [dinner], "it's only up")
        kept.yes(insteadOf: [dinner], now: at(9), calendar: cal); #expect(kept.plans.count == 1 && kept.plan?.want.words == "bread")
    }

    // MARK: Looking for another one

    /// The walks they've planned are times when they're out, like whatever else they have on. So nothing comes up that they'd have to give one up for.
    @Test func nothingComesUpAtTheTimeOfAnother() async throws {
        var s = offered(); let lunch = Self.order(&s, at(12, 30)); s.rules.earliestHour = 12; s.rules.latestHour = 15; let out = s.plan!
        let there = Around(town: Town([(Lookup.rules(for: bread).query, "Corner Market", 9), (Lookup.rules(for: bread).query, "Crumb & Sons", 12)]))
        func found(_ s: Stall) async -> [Outing] {
            var s = s, r = SplitMix(5); s.look(for: .want(bread, .laterToday), now: at(9), calendar: cal); var look = Look(s, at: home, now: at(9), calendar: cal, using: &r); look.time = .seconds(600); look.thinks = look.time; look.glance = look.time; look.patience = look.time
            if case .up(let all, _) = await look.run(there) { return all } else { return [] }
        }
        let all = await found(s); #expect(!all.isEmpty && all.allSatisfy { s.clashes(with: $0, now: at(9)).isEmpty } && all.contains { $0.leave >= out.home }, "\(all.map(\.leave))")
        // Without the plan the same time is as good as any.
        var free = s; free.drop(lunch, now: at(9)); let more = await found(free); #expect(more.contains { !s.clashes(with: $0, now: at(9)).isEmpty })
        // The times to pick from say so, and picking one all the same is their word over it.
        let now = try #require(s.choices(now: at(12, 20), calendar: cal).first); #expect(now.busy == .busy(at(12, 30)) && now.isFull); #expect(free.choices(now: at(12, 20), calendar: cal).first?.busy == nil)
        // Another time for a table keeps clear of it as well.
        Self.suggest(&s, at(17), at: "Corner Market", site: "https://cornermarket.example/"); Self.tell(&s, cents: 0, booking: .init(state: .none, times: [at(12, 45), at(17, 15)])); s.yes(now: at(9), calendar: cal); #expect(s.openings(now: at(9))?.times == [at(17, 15)])
    }

    // MARK: Whatever they tap

    /// Somebody who makes plans, looks at them, changes their mind and quits, with a helper that answers now and then. No plan is ever lost but by a word of theirs or because its time has gone, and an order is only ever on for a walk that's on.
    @Test func noPlanIsLostAndNoOrderIsOnForNothing() throws {
        var most = 0, dropped = 0, instead = 0, late = 0, ordered = 0
        for seed in 0..<300 {
            var r = SplitMix(UInt64(seed)), s = offered(), now = at(9), shop: [UUID: (state: RunnerNews.Order.State, yes: Yes)] = [:]
            func hears(_ ask: RunnerAsk) -> RunnerNews {
                let id = ask.about!
                switch ask {
                case .go(let t): if let yes = t.yes, shop[id] == nil { #expect(yes.deal?.trip == id && yes.deal?.cents == 950 && !shop.values.contains { $0.yes == yes }, "seed \(seed)"); shop[id] = (.waiting, yes) }
                case .off: #expect({ if case .walking(let o, _) = s.phase { o.id == id } else { false } }(), "seed \(seed): it's in for a walk nobody's on"); if shop[id]?.state == .waiting { shop[id]!.state = .placed }
                case .stop: if shop[id] != nil { shop[id]!.state = .cancelled }
                default: break
                }
                return RunnerNews(trip: id, state: .back, order: .init(state: shop[id]?.state ?? .none, items: ["dumplings"], cents: 950))
            }
            for step in 0..<50 {
                now += Double(Int.random(in: 1...12, using: &r)) * 60; let was = s.plans; var given: Set<Outing.ID> = []
                switch Int.random(in: 0..<14, using: &r) {
                case 0, 1, 2: if case .walking = s.phase { break }; if case .paid = s.phase { break }; Self.suggest(&s, now + Double(Int.random(in: 1...40, using: &r)) * 900, now: now)
                case 3, 4: s.yes(now: now, calendar: cal)
                case 5: if case .offer(let o) = s.phase { given = Set(s.clashes(with: o, now: now).map(\.id)); instead += given.count; s.yes(insteadOf: given, now: now, calendar: cal) }
                case 6: if let one = was.randomElement(using: &r) { s.show(one.id, now: now) }
                case 7: if let one = was.randomElement(using: &r) { given = [one.id]; dropped += 1; s.drop(one.id, now: now) }
                case 8: if let plan = s.plan { given = [plan.id]; s.changeOfPlan(now: now) }
                case 9: s.back(now: now)
                case 10: if s.deal != nil { ordered += 1; s.haveItReady(now: now) }
                case 11: switch s.phase { case .going(let o): if o.leave < now + 3600 { given = [o.id]; s.setOff(now: now) }; case .walking: s.arrive(now: now, calendar: cal); case .paid: s.say(.sweet, now: now, calendar: cal); case .asking: s.answerJoys(now: now); default: s.leave(now: now) }
                case 12: now += Double(Int.random(in: 0...3, using: &r)) * 3600; s.wake(now: now, calendar: cal); given = Set(was.filter { $0.home <= now }.map(\.id)); late += given.count
                default: s = try s.reopened()
                }
                let here = "seed \(seed), step \(step)", ids = s.plans.map(\.id); most = max(most, ids.count)
                #expect(Set(ids).count == ids.count && was.allSatisfy { ids.contains($0.id) || given.contains($0.id) || $0.home <= now }, "\(here): a plan is gone")
                #expect(s.plans == s.plans.sorted { $0.leave < $1.leave } && s.overlap(now: at(0)) == nil, "\(here): two at once")
                for id in ids { if let run = s.run(for: id), let yes = run.yes { #expect(yes.deal?.trip == id && run.id == id, "\(here): another one's yes") } }
                for _ in 0..<Int.random(in: 0..<4, using: &r) { if let ask = s.toSay { let said = hears(ask); if Int.random(in: 0..<5, using: &r) > 0 { s.hear(said, to: ask, now: now, calendar: cal) } } }
            }
            var said = 0; while let ask = s.toSay, said < 40 { s.hear(hears(ask), to: ask, now: now, calendar: cal); said += 1 }
            #expect(said < 40, "seed \(seed): it stops talking"); let on = Set(shop.filter { $0.value.state == .waiting }.map(\.key)), planned = Set(s.plans.map(\.id) + [s.current?.id].compactMap(\.self))
            #expect(on.isSubset(of: planned), "seed \(seed): an order for nothing"); for id in on where s.run(for: id)?.isOff == false { #expect(s.run(for: id)?.yes == shop[id]?.yes, "seed \(seed)") }
        }
        #expect(most > 2 && dropped > 100 && instead > 20 && late > 20 && ordered > 100, "\(most) \(dropped) \(instead) \(late) \(ordered): it has to happen to be worth something")
    }
}
private extension Stall { var isOut: Bool { if case .walking = phase { true } else { false } } }
extension Stall {
    /// Quit, and opened again.
    func reopened() throws -> Stall { try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(self)) }
}
