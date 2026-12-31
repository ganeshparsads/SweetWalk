import Foundation
import Testing
@testable import SweetWalkCore

private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))

/// Made-up weeks, and what the next walk is in each of them. It's Tuesday, and the sun goes down a little after eight.
struct NextTests {
    let dumplings = want("dumplings"), sweet = want("ice cream"), books = want("a bookshop", .place), park = want("a park", .place)
    private let town = Town([("dumplings", "Lucky Fold", 14), (query(for: "a bookshop"), "Second Chapter", 16), (query(for: "a park"), "Heron Park", 9), ("ice cream", "Two Scoops", 16)])
    /// Dumplings instead of ordering in, which starts around six.
    private func person(_ wants: [Want]? = nil, _ swap: Swap = Swap(Swap.orderingIn), goals: [Goal] = [], _ change: (inout Stall) -> Void = { _ in }) -> Stall {
        somebody(wants ?? [dumplings]) { $0.trade([swap], calendar: cal); $0.aim(for: goals, calendar: cal); change(&$0) }
    }
    private func next(_ s: Stall, _ sky: Sky? = clear(from: at(0), hours: 156), busy: [DateInterval] = [], town: Town? = nil, now: Date = at(20, 30), seed: UInt64 = 5) async -> Next? {
        var r = SplitMix(seed), look = Look(s.lookingAhead, at: home, now: now, calendar: cal, using: &r); look.time = .seconds(600); look.thinks = look.time; look.glance = look.time
        let answer = await look.run(Around(town: town ?? self.town, sky: sky, busy: busy, now: now)) { false }
        return s.next(from: answer, now: now, calendar: cal, using: &r)
    }
    private func said(_ next: Next?, _ s: Stall, now: Date = at(20, 30)) -> String? { next.map { words.next($0.outing, s.habits, now: now) } }

    /// They've been there, a while ago. They asked for it, so it says nothing about what's next.
    private func go(_ s: inout Stall, for want: Want, to shop: Int) {
        let there = town.shops[shop], dot = town.at(there), then = at(12, day: 1); var o = Outing(want: want, spot: Spot(name: there.name, latitude: dot.latitude, longitude: dot.longitude, minutes: there.minutes), leave: then, hour: nil); o.trail = nil
        s.look(for: .want(want), now: then, calendar: cal); s.putUp(o, now: then); s.yes(now: then, calendar: cal); s.setOff(now: then); s.arrive(now: o.arrive, calendar: cal); s.say(.soggy, now: o.home, calendar: cal); s.answerJoys(now: o.home)
    }

    @Test func tomorrowBeforeOrderingIn() async throws {
        let s = person(), found = try #require(await next(s))
        #expect(said(found, s) == "Tomorrow at 5:30, before ordering in: dumplings at Lucky Fold." && words.nextInShort(found.outing, now: at(20, 30)) == "14 minutes on foot." && found.outing.miss == nil)
        // The hour they gave the habit is the one that counts.
        let late = person(nil, Swap(Swap.orderingIn, around: 20)); let then = await said(next(late), late); #expect(then == "Tomorrow at 7:00, before ordering in: dumplings at Lucky Fold.", "and home by eight")
    }
    /// They're busy when it would suit them, or all of tomorrow, or all week.
    @Test func aFullCalendar() async {
        let s = person(); func busy(_ from: Date, _ to: Date) -> DateInterval { DateInterval(start: from, end: to) }
        #expect(await said(next(s, busy: [busy(at(17, day: 13), at(18, 30, day: 13))]), s) == "Tomorrow at 4:00, before ordering in: dumplings at Lucky Fold.")
        #expect(await said(next(s, busy: [busy(at(0, day: 13), at(16, 40, day: 14))]), s) == "Thursday at 5:30, before ordering in: dumplings at Lucky Fold.")
        #expect(await next(s, busy: [busy(at(0, day: 13), at(0, day: 25))]) == nil)
    }
    @Test func aWeekOfRain() async {
        let s = person(), wet = clear(from: at(0), hours: 156) { $0.rainPct = 90 }; #expect(await next(s, wet) == nil)
        // One dry day in it is the one, however far off it is.
        let dry = clear(from: at(0), hours: 156) { $0.rainPct = cal.isDate($0.start, inSameDayAs: at(12, day: 15)) ? 0 : 90 }; #expect(await said(next(s, dry), s) == "Friday at 5:30, before ordering in: dumplings at Lucky Fold.")
        // Of several it's the first. And a dry morning today is no next walk when the rest of the week is wet.
        #expect(await said(next(s, clear(from: at(0), hours: 156) { $0.rainPct = $0.start < at(0, day: 15) ? 90 : 0 }), s) == "Friday at 5:30, before ordering in: dumplings at Lucky Fold.")
        #expect(await next(s, clear(from: at(0), hours: 156) { $0.rainPct = $0.start < at(0, day: 13) ? 0 : 90 }, now: at(9)) == nil)
        // "Go anyway" was about today. And what nobody knows is no promise.
        var brave = s; await brave.ask(.want(dumplings), Around(town: town, sky: clear(from: at(0), hours: 24) { $0.rainPct = 90 })); brave.goAnyway(now: at(9), calendar: cal); #expect(!brave.asides.isEmpty); #expect(await next(brave, wet, now: at(9)) == nil)
        var looked = s; await looked.ask(.want(dumplings), Around(town: town, sky: nil)); looked.looksFine(now: at(9)); #expect(looked.saysFine(at(9))); #expect(await next(looked, nil, now: at(9)) == nil)
        #expect(await next(s, nil) == nil); #expect(await next(s, clear(from: at(0), hours: 24)) == nil)
    }
    /// The TV's on at nine, and after dark isn't fine. It's as late as it can be, and nobody says it's right before.
    @Test func aHabitAtNight() async throws {
        let s = person([sweet], Swap("TV", around: 21)) { $0.rules.latestHour = 23 }, found = try #require(await next(s))
        #expect(found.outing.home <= at(20, 15, day: 13) && found.outing.dark != true && found.outing.leave >= at(18, day: 13)); let early = person([sweet], Swap("TV", around: 23)) { $0.rules.latestHour = 23 }
        #expect(await said(next(early), early)?.contains("before") == false, "that's hours before it")
        // Once it's fine with them, it's right before.
        let night = person([dumplings], Swap("TV", around: 21)) { $0.rules.latestHour = 23; $0.rules.afterDark = true }; let then = await said(next(night), night); #expect(then == "Tomorrow at 8:00, before TV: dumplings at Lucky Fold.", "half past is too late for a kitchen")
    }
    /// What a goal still needs comes first, and the one that's nearly there before the others. Past their limit there's nothing for a goal either.
    @Test func aGoalNearlyReached() async {
        func only(_ goals: [Goal], _ change: (inout Stall) -> Void = { _ in }) async -> Set<String> {
            var names = Set<String>(); let s = person([dumplings, books, park], goals: goals) { go(&$0, for: dumplings, to: 0); go(&$0, for: park, to: 2); change(&$0) }
            for seed in 1...40 { if let place = await next(s, seed: UInt64(seed))?.outing.spot.name { names.insert(place) } }; return names
        }
        #expect(await only([]).count == 3, "without one it can be any of them"); #expect(await only([.somewhereNew]) == ["Second Chapter"]); #expect(await only([.orderLess]) == ["Lucky Fold"])
        // Whatever tomorrow's sign was going to be for.
        for seed in 1...6 { #expect(await only([.somewhereNew]) { var r = SplitMix(UInt64(seed)); _ = $0.tease(now: at(9), calendar: cal, using: &r) } == ["Second Chapter"]) }
        // One of each is left: somewhere new needs one more, and ordering in less needs two.
        #expect(await only([.orderLess, .somewhereNew]) == ["Second Chapter"])
        #expect(await only([.somewhereNew]) { $0.rules.longestWalk = 15 } == ["Lucky Fold", "Heron Park"], "the bookshop is a minute too far")
    }
    @Test func nothingLeft() async {
        let s = person(); #expect(await next(s, town: Town([] as [Town.Shop])) == nil); #expect(await next(s, town: Town([], isDown: true)) == nil)
        var away = s; away.avoid(Spot(name: "Lucky Fold", latitude: town.at(town.shops[0]).latitude, longitude: town.at(town.shops[0]).longitude, minutes: 14).key, true); #expect(await next(away, town: Town([("dumplings", "Lucky Fold", 14)])) == nil)
        // Today isn't the next day, however early it is.
        #expect(await next(s, now: at(9)).map { cal.isDate($0.outing.leave, inSameDayAs: at(9, day: 13)) } == true)
    }
    /// Nothing's kept without a tap. With one it's the plan, and the sign and the word about it are for the same thing.
    @Test func itsNothingUntilTheySaySo() async throws {
        var s = person([dumplings, books, park]); await s.ask(nil, Around(town: town)); let up = s.current?.want.id; s.no(nil, now: at(9), calendar: cal); var r = SplitMix(3); _ = s.tease(now: at(9), calendar: cal, using: &r); let was = s
        let found = try #require(await next(s, now: at(9))); #expect(s == was && s.plan == nil && found.others.count == 1 && Set(([found.outing] + found.others).map(\.want.id) + [up]).count == 3, "what they've just seen isn't the next one")
        let isOnList = s.promise(found, calendar: cal); #expect(isOnList && s.next?.id == found.outing.want.id); var kept = s; kept.keep(found, now: at(9), calendar: cal)
        #expect(kept.plan?.id == found.outing.id && !kept.mayLeave(now: at(9), calendar: cal) && kept.next == nil)
        var all = s; all.seeAll(found, now: at(9)); #expect(all.phase == .offer(found.outing) && all.others == found.others && all.plan == nil && words.title(of: all) == "Up to 25 minutes")
        // Something that isn't on their list isn't what tomorrow's sign is for. And with a plan there's nothing to keep.
        var bare = Stall(now: at(9), secret: secret); let isOnTheirs = bare.promise(found, calendar: cal); #expect(!isOnTheirs); let had = kept; kept.keep(found, now: at(9), calendar: cal); kept.seeAll(found, now: at(9)); #expect(kept == had); bare.keep(found, now: at(9), calendar: cal); #expect(bare.plan == nil)
    }
    @Test func inWords() {
        var o = outing("Heron Park", minutes: 9, leave: at(17, 30, day: 13), kind: .place); o.spot.name = "Heron Park"; let habits = [Swap(Swap.orderingIn)]
        #expect(words.next(o, habits, now: at(9)) == "Tomorrow at 5:30, before ordering in: Heron Park.")
        o.leave = at(11, day: 16); #expect(words.next(o, habits, now: at(9)) == "Saturday at 11:00: Heron Park."); o = outing(leave: at(18, 30, day: 13)); #expect(words.next(o, habits, now: at(9)) == "Tomorrow at 6:30: dumplings at Lucky Fold.", "that isn't before")
        // The desk and the phone aren't something that starts.
        #expect(words.next(outing(leave: at(11, 30, day: 13)), [Swap("staying at my desk")], now: at(9)) == "Tomorrow at 11:30: dumplings at Lucky Fold.")
        Tongue.$pretend.withValue(.spanish) { let es = Words(calendar: cal, locale: Locale(identifier: "es_US")).next(outing(leave: at(17, 30, day: 13)), habits, now: at(9)); #expect(es.contains("antes de pedir a domicilio: ") && es.hasSuffix("dumplings en Lucky Fold."), "\(es)") }
    }
}
