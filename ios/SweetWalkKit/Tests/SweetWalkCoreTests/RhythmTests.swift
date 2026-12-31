import Foundation
import Testing
@testable import SweetWalkCore

private let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US"))
private func from(_ start: Date, _ end: Date) -> DateInterval { DateInterval(start: start, end: end) }
private func day(_ o: Outing) -> Int { cal.component(.day, from: o.leave) }
private func hour(_ o: Outing) -> Int { cal.component(.hour, from: o.leave) }

extension Stall {
    /// What the app does for whoever has their walks planned: the look that goes by itself, and then the days that are open.
    @discardableResult mutating func plansAhead(_ around: Around, from here: Dot = home) async -> [Outing] {
        let look = await lookAhead(from: here, free: around.busy, around, cards: around.cards, within: .seconds(600), now: around.now, calendar: cal)
        hear(look.closed, now: around.now); return fillDays(from: look, now: around.now, calendar: cal)
    }
}

/// Walks that are planned for them, every day or so many times a week. All of these days are made up, and it's Tuesday 12 May.
struct RhythmTests {
    private static let books = want("a bookshop", .place), park = want("a park", .place), bread = want("bread")
    private static let list = [dumplings, bread, books, park]
    private static let shops = [("dumplings", "Lucky Fold", 14), ("bread", "Corner Market", 8), (query(for: "a bookshop"), "Second Chapter", 16), (query(for: "a park"), "Heron Park", 9), (query(for: "a park"), "The Green", 12)]
    static func around(_ now: Date = at(9), busy: [DateInterval] = [], sky: Sky? = clear(from: at(0), hours: 168), shops: [(String, String, Int)] = shops) -> Around { Around(town: Town(shops), sky: sky, busy: busy, now: now) }
    /// Somebody who has asked for that, and has said yes to better picks.
    static func planned(_ rhythm: Rhythm? = Rhythm(times: 3), _ wants: [Want] = list, change: (inout Stall) -> Void = { _ in }) -> Stall {
        somebody(wants) { $0.getHelp(true); if let rhythm { $0.setRhythm(rhythm, now: at(9), calendar: cal) }; change(&$0) }
    }
    private static func week(_ s: Stall) -> [Int] { s.plans.map(day) }
    /// Rain on some days of the month, all day long.
    private static func rain(on days: Set<Int>, from hour: Int = 0) -> Sky { clear(from: at(0), hours: 168) { if days.contains(cal.component(.day, from: $0.start)), cal.component(.hour, from: $0.start) >= hour { $0.rainPct = 90 } } }

    // MARK: How often (S12)

    @Test func aWeekIsPlannedAtOnceAndSpreadOut() async throws {
        var s = Self.planned(); let town = Self.around(), new = await s.plansAhead(town)
        #expect(new.count == 3 && Self.week(s) == [12, 15, 18], "\(Self.week(s))"); #expect(s.lined.map(\.id) == s.plans.map(\.id) && Set(new.map(\.id)) == Set(s.plans.map(\.id)))
        // They're plans like any other, so everything that looks after a plan looks after these.
        #expect(words.byDay(s.plans, now: at(9)).count == 3 && words.reminders(s, atMost: 5, now: at(9)).compactMap(\.nudge).map(\.at) == s.plans.map { $0.leave - 600 })
        // One look, however many days: a question for each thing, one to the helper, one forecast.
        #expect(town.town.questions.filter { !$0.hasPrefix("40.") }.count <= 4 && town.forecasts == 3)
        // Different things at different places, and none of the places twice in a row.
        #expect(Set(s.plans.map(\.want.id)).count == 3); for (one, next) in zip(s.plans, s.plans.dropFirst()) { #expect(one.spot.key != next.spot.key) }
        // There's enough, so nobody looks again, not even days later in the same week.
        #expect(!s.mayLookAhead(now: at(9), calendar: cal) && !s.mayLookAhead(now: at(15), calendar: cal)); let late = await s.plansAhead(Self.around(at(15))); #expect(late.isEmpty && Self.week(s) == [12, 15, 18])
    }
    @Test func everyDayPlansTheNextOne() async throws {
        var s = Self.planned(Rhythm(times: nil)); await s.plansAhead(Self.around()); let first = try #require(s.plans.first); #expect(s.plans.count == 1 && day(first) == 12)
        #expect(!s.mayLookAhead(now: at(9), calendar: cal)); let more = await s.plansAhead(Self.around(at(10))); #expect(more.isEmpty)
        // They went, so it's tomorrow's turn. It's somewhere else.
        s.show(first.id, now: first.leave); s.setOff(now: first.leave); s.arrive(now: first.arrive, calendar: cal); s.say(Shout.allCases[0], now: first.arrive, calendar: cal)
        #expect(s.mayLookAhead(now: at(16), calendar: cal)); await s.plansAhead(Self.around(at(16))); let next = try #require(s.plans.first); #expect(s.plans.count == 1 && day(next) == 13 && next.spot.key != first.spot.key)
    }
    /// So many times in any seven days, also from one week into the next.
    @Test(arguments: 1...6) func neverMoreThanTheySaid(_ times: Int) async throws {
        var s = Self.planned(Rhythm(times: times)), days: [Int] = []
        for d in 0..<18 {
            let now = at(7, 0, day: 12 + d), sky = clear(from: at(0, 0, day: 12 + d), hours: 168); await s.plansAhead(Self.around(now, sky: sky))
            if let o = s.plans.first, day(o) == 12 + d { days.append(12 + d); s.show(o.id, now: o.leave); s.setOff(now: o.leave); s.arrive(now: o.arrive, calendar: cal); s.say(Shout.allCases[0], now: o.arrive, calendar: cal) }
        }
        for first in 12...23 { #expect(days.filter { (first...(first + 6)).contains($0) }.count <= times, "\(times) a week: \(days)") }
        #expect(days.count >= 18 * times / 7 - 1, "\(times) a week: \(days)")
        if times == 3 { #expect(zip(days, days.dropFirst()).allSatisfy { $1 - $0 > 1 }, "and never two days running: \(days)") }
    }
    @Test func oneSliderHasAllOfIt() {
        #expect(Rhythm.scale.all == 1...7 && Rhythm().inAWeek == 3 && Rhythm(times: nil).inAWeek == 7)
        #expect([1, 2, 6, 7].map(Rhythm.often) == ["Once a week", "2 times a week", "6 times a week", "Every day"])
        // Every day is what it has always been: the next one, with no number to it. The days that never are stay as they were.
        var r = Rhythm(times: 3, never: [2]); r.inAWeek = 7; #expect(r == Rhythm(times: nil, never: [2])); r.inAWeek = 1; #expect(r == Rhythm(times: 1, never: [2])); for n in 1...7 { r.inAWeek = n; #expect(r.inAWeek == n) }
        #expect(["3", "3 times", "12", ""].map(Rhythm.number(in:)) == [3, 3, 12, nil]); r.inAWeek = 12; #expect(r.times == nil); r.inAWeek = 0; #expect(r.times == 1)
    }
    @Test func daysAndTimesTheySaidNeverStayFree() async throws {
        // Never on a weekend and never on Wednesday, and never in the morning or in the evening.
        var r = Rhythm(times: 5); for d in [1, 7, 4] { r.may(false, on: d) }; r.may(false, at: .morning, of: Rules().parts); r.may(false, at: .evening, of: Rules().parts)
        var s = Self.planned(r); await s.plansAhead(Self.around()); #expect(Self.week(s) == [12, 14, 15, 18] && s.plans.allSatisfy { (12..<17).contains(hour($0)) }, "\(s.plans.map(\.leave))")
        // One day and one part of the day always stay.
        for d in 1...7 { r.may(false, on: d) }; #expect(r.never.count == 6); r.may(false, at: .afternoon, of: Rules().parts); #expect(r.notAt == [.morning, .evening]); r.may(true, on: 1); #expect(!r.never.contains(1))
        #expect(words.rhythm(Rhythm(times: 2, never: [2, 1], notAt: [.evening])) == "2 walks a week. Never: Sunday, Monday and evening.")
        Tongue.$pretend.withValue(.spanish) { #expect(spanish.rhythm(Rhythm(times: nil, never: [1])) == "Un paseo cada día. Nunca: domingo.") }
    }
    /// What fits the new rhythm stays, and the rest goes. Whoever turns it off has nothing planned by us any more, and what they've planned themselves isn't touched either way.
    @Test func anotherRhythmKeepsWhatFits() async throws {
        var s = Self.planned(); await s.plansAhead(Self.around()); let was = s.plans
        var r = Rhythm(times: 2); r.may(false, on: cal.component(.weekday, from: was[0].leave)); s.setRhythm(r, now: at(9), calendar: cal); #expect(s.plans.map(\.id) == [was[1].id])
        var own = s; PlansTests.suggest(&own, at(13, 0, day: 16), now: at(9)); own.yes(now: at(9), calendar: cal); let mine = own.plans.first { $0.isPlanned != true }!; own.stopPlanning(now: at(9))
        #expect(own.plans.map(\.id) == [mine.id] && own.rhythm == nil && own.lineUp == nil && !own.mayPlanAhead(now: at(9), calendar: cal))
    }

    // MARK: Into their life (S13)

    @Test func aFullCalendarIsLeftAlone() async throws {
        // Something is on all of Tuesday, Wednesday and Friday, and every other day from ten to three.
        let busy = [12, 13, 15].map { from(at(0, 0, day: $0), at(23, 59, day: $0)) } + [14, 16, 17, 18].map { from(at(10, 0, day: $0), at(15, 0, day: $0)) }
        var s = Self.planned(Rhythm(times: 6)); await s.plansAhead(Self.around(busy: busy)); #expect(Self.week(s) == [14, 16, 17, 18]); for o in s.plans { #expect(busy.areFree(from: o.leave, to: o.home)) }
        // Without room for anything nothing's planned, and nothing's said.
        var none = Self.planned(); let some = await none.plansAhead(Self.around(busy: [from(at(0), at(0, 0, day: 20))])); #expect(some.isEmpty && none.plans.isEmpty && none.changes(now: at(9), calendar: cal).isEmpty)
    }
    @Test func rainyDaysStayFree() async throws {
        var s = Self.planned(); await s.plansAhead(Self.around(sky: Self.rain(on: [12, 15, 18]))); #expect(Self.week(s).allSatisfy { ![12, 15, 18].contains($0) } && s.plans.count == 3, "\(Self.week(s))")
        // Without a forecast there's no promise.
        var blind = Self.planned(); let guessed = await blind.plansAhead(Self.around(sky: nil)); #expect(guessed.isEmpty && blind.plans.isEmpty)
    }
    /// No farther than they usually go, nothing they've sworn off, and only what gets them out.
    @Test func itsTheirKindOfWalk() async throws {
        var s = Self.planned(Rhythm(times: 6)) { $0.rules.longestWalk = 10; $0.avoid("Corner Market@\(spotKey("Corner Market", 8))", true) }
        await s.plansAhead(Self.around()); #expect(!s.plans.isEmpty && s.plans.allSatisfy { $0.minutes <= 10 && $0.spot.name != "Corner Market" && s.wants.map(\.id).contains($0.want.id) })
    }
    private func spotKey(_ name: String, _ minutes: Int) -> String { let dot = Town([("", name, minutes)]).at(.init(search: "", name: name, minutes: minutes)); return "\((dot.latitude * 1000).rounded() / 1000),\((dot.longitude * 1000).rounded() / 1000)" }
    /// With two places it's never the same one twice in a row. With one, that one is better than nothing.
    @Test func notTheSamePlaceTwiceInARow() async throws {
        var two = Self.planned(Rhythm(times: 6), [Self.park]); await two.plansAhead(Self.around(shops: Array(Self.shops[3...]))); #expect(two.plans.count == 6); for (a, b) in zip(two.plans, two.plans.dropFirst()) { #expect(a.spot.key != b.spot.key) }
        var one = Self.planned(Rhythm(times: 3), [Self.park]); await one.plansAhead(Self.around(shops: [Self.shops[3]])); #expect(one.plans.count == 3)
        // The place they've just been to counts as well.
        var been = Self.planned(Rhythm(times: nil), [Self.park]); let o = Outing(want: Self.park, spot: two.plans[0].spot, leave: at(9), hour: nil); been.phase = .going(o); been.setOff(now: at(9)); been.arrive(now: at(9, 9), calendar: cal); been.say(Shout.allCases[0], now: at(9, 10), calendar: cal)
        await been.plansAhead(Self.around(at(10), shops: Array(Self.shops[3...]))); #expect(been.plans.count == 1 && been.plans[0].spot.key != o.spot.key && day(been.plans[0]) == 13)
    }

    // MARK: One that doesn't fit any more (S13)

    private func check(_ s: inout Stall, _ id: Outing.ID, sky: Sky? = clear(from: at(0), hours: 168), cards: [String: PlaceCard] = [:], busy: [DateInterval] = [], now: Date = at(10)) -> Change? {
        var r = SplitMix(1); s.on(id) { $0.check(sky, asked: now, cards: cards, busy: busy, at: home, now: now, calendar: cal, using: &r) }; return s.replace(id, now: now, calendar: cal)
    }
    @Test func rainInTheWayBringsAnotherTimeOrDay() async throws {
        var s = Self.planned(); await s.plansAhead(Self.around()); let was = try #require(s.plans.dropFirst().first), all = s.plans.map(\.id)
        // Dry again that afternoon: the same walk, later that day, and the board says so.
        let later = Self.rainBetween(was.leave - 3600, was.home); var t = s; let said = check(&t, was.id, sky: later), moved = try #require(said), now = try #require(t.planned(was.id))
        #expect(now.leave != was.leave && cal.isDate(now.leave, inSameDayAs: was.leave) && now.isPlanned == true && moved.now == was.id && t.plans.map(\.id) == all && t.about(was.id)?.hasTurned == false)
        #expect(words.change(moved, for: now, now: at(10)) == "It was \(words.at(was.leave)), but rain is likely then." && t.change(for: was.id, now: at(10), calendar: cal) == moved)
        Tongue.$pretend.withValue(.spanish) { #expect(spanish.change(moved, for: now, now: at(10)).hasPrefix("Era a la") && spanish.change(moved, for: now, now: at(10)).hasSuffix("pero es probable que llueva a esa hora.")) }
        // Wet all day: that one is off, and another day has one instead.
        let wet = Self.rain(on: [day(was)]); let gone = check(&s, was.id, sky: wet), off = try #require(gone); #expect(off.now == nil && s.planned(was.id) == nil && s.plans.count == 2 && s.missed.isEmpty && s.changes(now: at(10), calendar: cal) == [off])
        #expect(words.change(off, for: nil, now: at(10)) == "\(was.want.words.capitalizedFirst) \(words.when(was.leave, now: at(10))): off, because rain is likely then.")
        #expect(s.mayLookAhead(now: at(10), calendar: cal), "it looks at once"); await s.plansAhead(Self.around(at(10), sky: wet)); #expect(s.plans.count == 3 && !Self.week(s).contains(day(was)))
    }
    private static func rainBetween(_ start: Date, _ end: Date) -> Sky { clear(from: at(0), hours: 168) { if $0.start < end, $0.end > start { $0.rainPct = 90 } } }
    @Test func aPlaceThatShutsAndAnEventOfTheirsBringSomethingElse() async throws {
        var s = Self.planned(Rhythm(times: 1), [dumplings, Self.bread, Self.books]); await s.plansAhead(Self.around()); let shop = try #require(s.plans.first)
        var shut = s; let closed = card(open("5-6")), said = check(&shut, shop.id, cards: [shop.spot.key: closed]), gone = try #require(said), next = try #require(shut.planned(gone.now))
        #expect(gone.why == .shut && next.spot.key != shop.spot.key && cal.isDate(next.leave, inSameDayAs: shop.leave) && next.isPlanned == true && shut.plans.count == s.plans.count)
        #expect(words.change(gone, for: next, now: at(10)) == "Instead of \(shop.want.words) at \(shop.spot.name), because it's shut then.")
        // Something of theirs lands on it. Their day goes first, so the walk moves out of its way.
        let landed = [from(shop.leave - 600, shop.home)]; let heard = check(&s, shop.id, busy: landed), moved = try #require(heard), now = try #require(s.planned(moved.now)); #expect(moved.why == .busy && landed.areFree(from: now.leave, to: now.home) && cal.isDate(now.leave, inSameDayAs: shop.leave))
    }
    /// Nothing of that touches a walk they've said yes to, or one where something's ordered or held. Those have a board that asks.
    @Test func whatTheySaidYesToIsNeverChanged() async throws {
        var s = Self.planned(nil); PlansTests.suggest(&s, at(12, 30)); s.yes(now: at(9), calendar: cal); s.setRhythm(Rhythm(times: 3), now: at(9), calendar: cal); let own = try #require(s.plan?.id)
        let rained = check(&s, own, sky: Self.rain(on: [12])); #expect(rained == nil && s.about(own)?.hasTurned == true && s.plans.contains { $0.id == own })
        // A table they have at one that was planned for them.
        var table = Self.planned(); await table.plansAhead(Self.around()); let it = try #require(table.plans.first); table.on(it.id) { one in var o = it; o.told = [.init(page: Page(AheadTests.resy, for: spot(site: AheadTests.site))!, said: true)]; one.phase = .going(o) }
        let turned = check(&table, it.id, sky: Self.rain(on: [day(it)])); #expect(turned == nil && table.about(it.id)?.hasTurned == true); let isOff = table.skip(it.id, now: at(10)), other = table.swap(it.id, now: at(10)); #expect(!isOff && other == nil && table.planned(it.id) != nil)
        table.stopPlanning(now: at(10)); #expect(table.plans.map(\.id) == [it.id], "turning it off keeps the table")
    }

    // MARK: Another one, or none (S15)

    @Test func oneTapSwapsAndOneTapDrops() async throws {
        var s = Self.planned(); await s.plansAhead(Self.around()); let was = try #require(s.plans.dropFirst().first), taste = s.taste, days = Self.week(s)
        for o in s.plans { #expect(!s.swaps(for: o.id, now: at(10)).isEmpty, "nothing to swap \(o.spot.name) for") }
        let swapped = s.swap(was.id, now: at(10)), next = try #require(swapped); #expect(next.want.id != was.want.id && Self.week(s) == days && s.planned(was.id) == nil && s.planned(next.id)?.isPlanned == true)
        // Going on tapping comes round again.
        var seen = [next.id]; while let more = s.swap(seen.last!, now: at(10)), more.id != was.id, seen.count < 6 { seen.append(more.id) }; #expect(s.planned(was.id) != nil && seen.count < 6)
        // Off, and that's all there is to it: nothing takes its place, nobody counts it, nothing is learned.
        let isOff = s.skip(was.id, now: at(10)); #expect(isOff && s.plans.count == 2 && s.missed.isEmpty && s.taste == taste && s.crate.isEmpty && s.changes(now: at(10), calendar: cal).isEmpty && s.toSay == nil)
        #expect(!s.mayLookAhead(now: at(14), calendar: cal)); let again = await s.plansAhead(Self.around(at(14))); #expect(again.isEmpty, "that day stays free")
        #expect(words.reminders(s, atMost: 5, now: at(10)).compactMap(\.nudge).allSatisfy { $0.note.about != was.id })
        // It was the wrong one.
        #expect(s.skipped(now: at(10)).map(\.id) == [was.id]); s.putBack(was.id, now: at(10)); #expect(Self.week(s) == days && s.planned(was.id) != nil && s.skipped(now: at(10)).isEmpty)
    }
    /// The time of one goes by without them. It isn't in "Didn't happen", and the week isn't made fuller for it.
    @Test(arguments: [true, false]) func oneThatWentByIsNoNews(_ isUp: Bool) async throws {
        var s = Self.planned(); await s.plansAhead(Self.around()); let first = try #require(s.plans.first); let shows = isUp ? first.id : s.plans[1].id, isShown = s.show(shows, now: at(9)); #expect(isShown)
        s.wake(now: at(8, 0, day: 13), calendar: cal); #expect(s.missed.isEmpty && s.planned(first.id) == nil && s.plans.count == 2)
        await s.plansAhead(Self.around(at(8, 0, day: 13), sky: clear(from: at(0, 0, day: 13), hours: 168))); #expect(s.plans.count == 2, "\(Self.week(s))")
        // One they had said yes to is there, as it always was.
        var own = somebody(); own.look(now: at(9), calendar: cal); own.putUp(outing(leave: at(12, 30)), now: at(9)); own.yes(now: at(9), calendar: cal); own.wake(now: at(8, 0, day: 13), calendar: cal); #expect(own.missed.count == 1)
    }

    // MARK: Without it, and without the large model (S16)

    /// Somebody who hasn't paid has everything there was before: the look by itself finds the one next walk, and the word about it comes.
    @Test func withoutThePlanTheLookIsWhatItWas() async throws {
        func looks(_ s: Stall) async -> (Next?, [HeadsUp], Int) { var s = s; let around = Self.around(at(9, 30)), ups = await s.lookByItself(around); return (s.foundAhead(now: at(9, 30)), ups, around.town.questions.count) }
        let free = Self.planned(nil) { $0.tellsMe = true }, was = await looks(free); #expect(was.0 != nil && !was.1.isEmpty)
        // They've picked a rhythm, and what they paid for has ended. Nothing new is planned, and what's free is still there.
        for plus in [nil, Plus(.over, until: at(8), heard: at(8, 30))] {
            var s = free; s.sells = true; s.plus = plus; s.setRhythm(Rhythm(times: 3), now: at(9), calendar: cal); #expect(!s.isPlannedFor(now: at(9)) && s.mayLookAhead(now: at(9, 30), calendar: cal))
            let now = await looks(s); #expect(now.0?.outing.spot == was.0?.outing.spot && now.0?.outing.leave == was.0?.outing.leave && now.1.map(\.at) == was.1.map(\.at) && now.2 == was.2); let nothing = await s.plansAhead(Self.around()); #expect(nothing.isEmpty && s.plans.isEmpty)
            // With a yes from Apple it goes on where it was.
            s.plus = Plus(.on, until: at(9, 0, day: 30), heard: at(9)); #expect(s.isPlannedFor(now: at(9))); let three = await s.plansAhead(Self.around()); #expect(three.count == 3)
        }
        // What's planned when it ends stays planned.
        var s = Self.planned { $0.sells = true; $0.plus = Plus(.on, until: at(9, 0, day: 13), renews: false, heard: at(9)) }; await s.plansAhead(Self.around()); s.wake(now: at(10, 0, day: 14), calendar: cal); #expect(!s.isPlannedFor(now: at(10, 0, day: 14)) && s.plans.count == 2)
    }
    /// Whoever has paid gets it with or without that yes, because Apple lets nothing that's paid for depend on one. The phone picks by itself, whether the large model may help makes no difference, and nothing is ever written for it.
    @Test func itPlansWithoutTheLargeModel() async throws {
        func paid(_ s: inout Stall) { s.sells = true; s.plus = Plus(.on, until: at(9, 0, day: 30), heard: at(9)) }
        var weeks: [[String]] = []
        for helps in [nil, false, true] as [Bool?] { var s = Self.planned(change: paid); s.getsHelp = helps; await s.plansAhead(Self.around()); #expect(s.plans.count == 3 && s.help == nil); weeks.append(s.plans.map { "\($0.want.words) \($0.spot.name) \($0.leave)" }) }
        #expect(weeks[0] == weeks[1] && weeks[1] == weeks[2])
        // It's theirs after signing out, too.
        var guest = Self.planned(change: paid); guest.holdBack(); await guest.plansAhead(Self.around()); #expect(guest.isGuest && guest.plans.count == 3)
    }
    /// Nothing is planned with a friend, because nobody has asked one.
    @Test func nobodyElseIsPlannedIn() async throws {
        var s = Self.planned(Rhythm(times: 5), Self.list + [want("Maya", .person)]) { $0.go(withFriend: true) }; await s.plansAhead(Self.around()); #expect(s.plans.count == 5 && s.plans.allSatisfy { $0.friend == nil } && s.isWithFriend)
    }

    // MARK: Many people, many weeks

    /// Two hundred people with days of their own. Whatever is planned is on a day and at a time they allow, when nothing else is on, in good weather, home by their hours, and somewhere else than the one before.
    @Test func whateverIsPlannedFits() async throws {
        var planned = 0
        for seed in 0..<200 {
            var r = SplitMix(UInt64(500_000 + seed)); func any(_ n: Int) -> Int { Int.random(in: 0..<n, using: &r) }
            var rhythm = Rhythm(times: any(4) == 0 ? nil : 1 + any(6)); for d in 1...7 where any(4) == 0 { rhythm.may(false, on: d) }; for part in PartOfDay.allCases where any(4) == 0 { rhythm.may(false, at: part, of: Rules().parts) }
            let busy = (0..<any(14)).map { _ in let start = at(7 + any(12), 0, day: 12 + any(7)); return from(start, start + Double(1 + any(5)) * 3600) }, wet = Set((0..<any(4)).map { _ in 12 + any(7) }), sky = Self.rain(on: wet, from: any(18)), now = at(7 + any(12), any(60))
            var s = Self.planned(rhythm, Array(Self.list.shuffled(using: &r).prefix(1 + any(4)))) { $0.rules.afterDark = seed % 2 == 0; $0.rules.longestWalk = 10 + seed % 3 * 8 }
            await s.plansAhead(Self.around(now, busy: busy, sky: sky)); planned += s.plans.count; let places = Set(s.plans.map(\.spot.key)), said = "person \(seed): \(rhythm), \(s.plans.map { "\($0.spot.name) \($0.leave)" })"
            #expect(s.plans.count <= rhythm.times ?? 1 && Set(Self.week(s)).count == s.plans.count, "\(said)")
            for o in s.plans {
                #expect(rhythm.allows(o.leave, cal) && busy.areFree(from: o.leave, to: o.home) && o.leave > now && o.minutes <= s.rules.longestWalk, "\(said)")
                #expect(sky.judge(from: o.leave, to: o.home, comfort: s.rules.comfort)?.reasons.isEmpty == true && o.home <= s.rules.last(on: o.leave, cal)! && o.leave >= s.rules.first(on: o.leave, cal)!, "\(said)")
            }
            if places.count > 1 { for (a, b) in zip(s.plans, s.plans.dropFirst()) { #expect(a.spot.key != b.spot.key, "\(said)") } }
        }
        #expect(planned > 300, "\(planned)")
    }

    // MARK: One yes for a week (S14)

    /// Three walks, and the helper knows a table at one and an order at another.
    private static func prepared() -> (Stall, order: Outing.ID, table: Outing.ID) {
        var s = offered(); PlansTests.suggest(&s, at(12, 30)); PlansTests.tell(&s); s.yes(now: at(9), calendar: cal); let order = s.plan!.id
        PlansTests.suggest(&s, at(18, 0, day: 14), "noodles", at: "The Cellar", site: "https://cellar.example/"); let ask = s.toSay!
        s.hear(RunnerNews(trip: ask.about!, state: .back, order: .init(state: .none), booking: .init(state: .none, what: RunnerNews.Booking.aTable, times: [at(18, 15, day: 14), at(20, 0, day: 14)])), to: ask, now: at(9), calendar: cal)
        s.yes(now: at(9), calendar: cal); return (s, order, s.plan!.id)
    }
    @Test func oneYesIsAYesToEachOfThemAndToNothingElse() throws {
        var (s, order, table) = Self.prepared(); let board = try #require(s.forTheWeek(now: at(9)))
        #expect(board.items.map(\.id) == [order, table] && board.cents == 950 && words.agree(board) == "Yes to all 2, $9.50"); #expect(words.item(board.items[1], now: at(9)) == "A table for 1, Thursday at 6:15. It costs nothing to hold.")
        #expect(s.run(for: order)?.yes == nil && s.run(for: table)?.seat == nil, "looking at the board signs nothing")
        let done = s.agree(to: board, pens: FakePens(), now: at(9)); #expect(done == board.items)
        // Each has a yes of its own, for just that walk, that thing, that time and that price.
        for item in board.items { let run = try #require(s.run(for: item.id)), yes = try #require(item.deal.items.isEmpty ? run.seat : run.yes); #expect(yes.deal == item.deal && yes.deal?.trip == item.id) }
        #expect(Set(board.items.compactMap { s.run(for: $0.id).flatMap { $0.yes ?? $0.seat }?.say }).count == board.items.count)
    }
    @Test func whatHasChangedSinceIsntSigned() throws {
        var (s, order, _) = Self.prepared(); let board = try #require(s.forTheWeek(now: at(9))), item = try #require(board.items.first { $0.id == order }); #expect(words.item(item, now: at(9)) == "Dumplings, ready when you get there at 12:44. $9.50.")
        s.on(order) { $0.hear(RunnerNews(trip: order, state: .back, order: .init(state: .none, items: ["dumplings"], cents: 1450)), to: .go(.init($0.plan!)), now: at(9), calendar: cal) }
        let done = s.agree(to: board, pens: FakePens(), now: at(9)); #expect(!done.contains { $0.id == order } && s.run(for: order)?.yes == nil && s.run(for: order)?.isWanted == false)
        // Neither is one that was left off, and one whose walk is gone.
        var (t, first, _) = Self.prepared(); var some = try #require(t.forTheWeek(now: at(9))); some.items.removeAll { $0.id == first }; t.agree(to: some, pens: FakePens(), now: at(9)); #expect(t.run(for: first)?.yes == nil)
        let all = try #require(t.forTheWeek(now: at(9))); t.drop(first, now: at(9)); let signed = t.agree(to: all, pens: FakePens(), now: at(9)); #expect(!signed.contains { $0.id == first })
    }
    /// A yes to an order counts for twelve hours. So one for a day that's further off isn't on the board yet, and one for a table is.
    @Test func ordersComeOntoTheBoardOnTheDay() {
        var s = offered(); PlansTests.suggest(&s, at(12, 30, day: 14)); PlansTests.tell(&s); s.yes(now: at(9), calendar: cal); #expect(s.forTheWeek(now: at(9)) == nil && s.forTheWeek(now: at(9, 0, day: 14))?.items.count == 1)
    }

    // MARK: What it keeps

    /// Somewhere they'd rather not be sent again isn't on the board a minute later either.
    @Test func aPlaceTheyveSwornOffIsOut() async throws {
        var s = Self.planned(); await s.plansAhead(Self.around()); let was = s.plans[1]; s.avoid(was.spot.key, true); #expect(s.plans.allSatisfy { $0.spot.key != was.spot.key } && s.mayLookAhead(now: at(10), calendar: cal))
        await s.plansAhead(Self.around(at(10))); #expect(s.plans.count == 3 && s.plans.allSatisfy { $0.spot.key != was.spot.key })
    }
}
