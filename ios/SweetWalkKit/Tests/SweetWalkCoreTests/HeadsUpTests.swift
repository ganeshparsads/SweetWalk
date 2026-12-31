import Foundation
import Testing
@testable import SweetWalkCore

private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
private func from(_ start: Date, _ end: Date) -> DateInterval { DateInterval(start: start, end: end) }

extension Stall {
    /// What the app does whenever it's awake, whoever woke it: it looks ahead, and then it sets what there is to say.
    @discardableResult mutating func lookByItself(_ around: Around, from here: Dot = home, isRough: Bool = false) async -> [HeadsUp] {
        if !isWaiting(now: around.now, calendar: cal) {
            let look = await lookAhead(from: here, free: around.busy, around, cards: around.cards, within: .seconds(600), now: around.now, calendar: cal)
            found(next(from: look, free: around.busy, now: around.now, calendar: cal), by: look, isRough: isRough, now: around.now, calendar: cal)
        }
        let all = headsUps(busy: around.busy, now: around.now, calendar: cal); willRing(all, now: around.now); return all
    }
}

/// The word nobody asked for: what it says, when it comes, and when there's none.
struct HeadsUpTests {
    private static let books = want("a bookshop", .place), park = want("a park", .place)
    private static let shops = [("dumplings", "Lucky Fold", 14), (query(for: "a bookshop"), "Second Chapter", 16), (query(for: "a park"), "Heron Park", 9)]
    /// Busy until noon, and again from two. It's half past nine.
    private static let day = [from(at(9), at(12)), from(at(14), at(15))]
    private static func around(_ now: Date = at(9, 30), _ busy: [DateInterval] = day, _ sky: Sky? = clear(from: at(0), hours: 156), hours: String? = "11-21", shops: [(String, String, Int)] = shops) -> Around {
        let c = cal.dateComponents([.month, .day], from: now), day = String(format: "2026-%02d-%02d", c.month!, c.day!)
        return Around(town: Town(shops), sky: sky, busy: busy, now: now, helper: Helper(hours.map { hours in Dictionary(uniqueKeysWithValues: shops.map { ($0.1, open(hours, from: day)) }) } ?? [:], theRestIsOpen: false))
    }
    /// Somebody who has asked to hear about the next walk.
    private func somebody(_ wants: [Want] = [dumplings], now: Date = at(9), _ change: (inout Stall) -> Void = { _ in }) -> Stall { SweetWalkCoreTests.somebody(wants, now: now) { $0.tellsMe = true; change(&$0) } }
    private func says(_ up: HeadsUp?) -> String? { up.map { let note = words.note($0); return "\(words.time($0.at)) \(note.title) \(note.body)" } }

    // MARK: What it says

    @Test func oneWordAndItsWorthSomething() async throws {
        var s = somebody(); let first = try #require(await s.lookByItself(Self.around()).first), note = words.note(first)
        #expect(first.at == at(12) && note.title == "Dumplings at 12:10?" && note.body == "You're free until 2. Lucky Fold is 14 minutes away, and it stays dry.")
        #expect(note.answers.map(\.words) == ["I'm in", "Another time", "Not today"] && note.answers.map(\.reply) == [.yes, .anotherTime, .notToday] && note.answers.map(\.opens) == [false, true, false] && note.about == first.walk?.id)
        Tongue.$pretend.withValue(.spanish) {
            let es = words.note(first); #expect(es.title == "¿Dumplings a las 12:10?" && es.body == "Estás libre hasta las 2. Lucky Fold queda a 14 minutos, y no va a llover." && es.answers.map(\.words) == ["Me apunto", "A otra hora", "Hoy no"], "\(es)")
        }
        // Nothing before it and nothing after it.
        var free = somebody(); #expect(says(await free.lookByItself(Self.around(at(9, 30), [])).first) == "11:30 Dumplings at 12:00? Nothing else is on today. Lucky Fold is 14 minutes away, and it stays dry.")
        // From about where they were it's about that far.
        var rough = somebody(); rough.looked(from: home, now: at(8)); #expect(says(await rough.lookByItself(Self.around(), isRough: true).first) == "12:00 Dumplings at 12:10? You're free until 2. Lucky Fold is about 15 minutes away, and it stays dry.")
        // A park has no door that could be shut, so nobody has to say when it opens.
        var walk = somebody([Self.park]); #expect(says(await walk.lookByItself(Self.around(hours: nil)).first)?.contains("Heron Park is 9 minutes away, and it stays dry.") == true)
        // It only says it stays dry when that's likely all the way home.
        var maybe = somebody(); let said = says(await maybe.lookByItself(Self.around(at(9, 30), Self.day, clear(from: at(0), hours: 156) { $0.rainPct = $0.start < at(12) ? 5 : 40 })).first)
        #expect(said == "12:00 Dumplings at 12:10? You're free until 2. Lucky Fold is 14 minutes away. Mostly dry and 61°.")
    }
    /// The place, the minutes and the weather are only in it when all three were looked up in the last three hours, and when somebody has said that they're open.
    @Test func itDoesntSayWhatItDoesntKnow() async throws {
        let less = "You're free from 12 to 2. Open me and I'll find something.", now = at(9, 30)
        func first(_ around: Around, isRough: Bool = false, _ change: (inout Stall) -> Void = { _ in }) async -> String? { var s = somebody(now: around.now, change); return says(await s.lookByItself(around, isRough: isRough).first) }
        #expect(await first(Self.around(at(9))) == "12:00 Dumplings at 12:10? You're free until 2. Lucky Fold is 14 minutes away, and it stays dry.")
        #expect(await first(Self.around(at(8, 59))) == "12:00 Dumplings? \(less)", "a minute more than three hours")
        #expect(await first(Self.around(now, Self.day, nil)) == "12:00 Want to get out today? \(less)", "nobody knows the weather")
        let park = "12:00 A park at 12:10? You're free until 2. Heron Park is 9 minutes away, and it stays dry."; #expect(await first(Self.around(hours: nil)) == park, "nobody knows when they're open, and a park has no door")
        var silent = Self.around(); silent.town = Town(Self.shops.map { Town.Shop(search: $0.0, name: $0.1, minutes: $0.2) }, isDown: true); #expect(await first(silent) == "12:00 Want to get out today? \(less)", "the map didn't answer")
        // On a holiday what's usually true is only usually true, so it's no door then either.
        let off = [from(at(9, day: 25, month: 12), at(12, day: 25, month: 12)), from(at(14, day: 25, month: 12), at(15, day: 25, month: 12))], christmas = await first(Self.around(at(9, 30, day: 25, month: 12), off, clear(from: at(0, day: 25, month: 12), hours: 156)))
        #expect(christmas == park, "Christmas Day")
        // They could be somewhere else after two days without a word.
        #expect(await first(Self.around(), isRough: true) { $0.looked(from: home, now: at(9, day: 10)) } == "12:00 Dumplings? \(less)")
        #expect(await first(Self.around(), isRough: true) { $0.looked(from: home, now: at(10, day: 10)) } == "12:00 Dumplings at 12:10? You're free until 2. Lucky Fold is about 15 minutes away, and it stays dry.")
        // What was found stays known for as long as it takes, whatever has been asked since then.
        var s = somebody(); await s.lookByItself(Self.around()); let was = s.foundAhead(now: at(10)); await s.lookByItself(Self.around(at(10), Self.day, nil)); #expect(s.foundAhead(now: at(10)) == was && was != nil)
        #expect(says(s.headsUps(busy: Self.day, now: at(10), calendar: cal).first) == "12:00 Dumplings at 12:10? You're free until 2. Lucky Fold is 14 minutes away, and it stays dry.")
    }
    /// Their day changes. A walk that would get them home less than ten minutes before the new thing has lost its gap, the same as one right across it.
    @Test func aGapThatsGone() async throws {
        var s = somebody(); #expect(!s.hasLostItsGap(in: Self.day, now: at(9, 30)), "nothing was found yet"); await s.lookByItself(Self.around()); let o = try #require(s.foundAhead(now: at(9, 30))?.outing)
        func isLost(_ start: Date, _ end: Date, now: Date = at(9, 30)) -> Bool { s.hasLostItsGap(in: Self.day + [from(start, end)], now: now) }
        #expect(!s.hasLostItsGap(in: Self.day, now: at(9, 30)) && isLost(o.leave, o.home) && isLost(o.home + 599, o.home + 3600) && !isLost(o.home + 600, o.home + 3600) && !isLost(at(8), o.leave))
        #expect(!isLost(o.leave, o.home, now: o.leave + 600), "it has left without them anyway")
    }
    /// Where everything's shut there's nothing to go to, so nothing is said that day. Where it rains all day there isn't either.
    @Test func neverAboutAPlaceThatsShut() async {
        var s = somebody(); let all = await s.lookByItself(Self.around(hours: "17-21")), found = s.foundAhead(now: at(9, 30))?.outing; #expect(found.map { $0.arrive >= at(17) } == true && all.first!.at >= at(16), "\(all.map(\.at))")
        // That's seven hours from now, so it doesn't name a place yet.
        #expect(all.first?.walk == nil && says(all.first)?.contains("Open me") == true)
        let sky = clear(from: at(0), hours: 156), shut = Around(town: Town([Self.shops[0]]), sky: sky, busy: Self.day, now: at(9, 30), helper: Helper(["Lucky Fold": open("11-21", on: 2..<8)])); var later = somebody()
        let then = await later.lookByItself(shut); #expect(!then.isEmpty && then.allSatisfy { $0.at >= at(0, day: 14) }, "shut today and tomorrow: \(then.map { says($0) ?? "" })")
        var wet = somebody(); let dry = await wet.lookByItself(Self.around(at(9, 30), Self.day, clear(from: at(0), hours: 156) { $0.rainPct = $0.start < at(0, day: 13) ? 90 : 0 }))
        #expect(!dry.isEmpty && dry.allSatisfy { $0.at >= at(0, day: 13) } && wet.foundAhead(now: at(9, 30)).map { cal.isDate($0.outing.leave, inSameDayAs: at(9, day: 13)) } == true, "tomorrow is the day")
    }

    // MARK: When it comes

    @Test func theRightMoment() {
        let s = somebody { $0.rules.latestHour = 21 }; func moment(_ leave: Date, _ busy: [DateInterval] = [], now: Date = at(7), _ s: Stall? = nil) -> Date? { (s ?? somebody()).moment(before: leave, busy: busy, now: now, calendar: cal) }
        #expect(moment(at(12)) == at(11, 30), "half an hour before"); #expect(moment(at(12, 10), Self.day) == at(12), "once what's before it is over")
        #expect(moment(at(12, 5), Self.day) == nil, "five minutes are too short"); #expect(moment(at(8, 15)) == at(8), "not before their first hour"); #expect(moment(at(8, 5)) == nil)
        #expect(moment(at(12), now: at(11, 45)) == at(11, 45) + 5 && moment(at(12), now: at(11, 51)) == nil)
        #expect(moment(at(21, 45), [], now: at(7), s) == nil, "after their last hour there's quiet, whatever it's for")
        var open = somebody(); open.isHeard(now: at(11, 40)); #expect(moment(at(12), now: at(11, 41), open) == nil && moment(at(12, 30), now: at(11, 41), open) == at(12, 10), "they've just had it open")
    }
    /// Nobody can count on being woken, so every day is set as soon as the first one is. What nobody can know yet isn't said.
    @Test func everyDayIsSetAhead() async {
        var s = somebody(); let busy = (12...18).flatMap { [from(at(9, day: $0), at(12, day: $0)), from(at(14, day: $0), at(17, day: $0))] }, all = await s.lookByItself(Self.around(at(9, 30), busy))
        #expect(all.map(\.at) == [at(12), at(12, day: 13), at(12, day: 14), at(12, day: 15)], "\(all.map(\.at))")
        #expect(says(all[1]) == "12:00 Want to get out today? You're free from 12 to 2. Open me and I'll find something." && says(all[2]) == "12:00 Want to get out today? Open me and I'll find something." && says(all[3]) == says(all[2]))
        #expect(all.allSatisfy { words.note($0).answers.last?.reply == .notToday } && all.dropFirst().allSatisfy { words.note($0).answers.count == 1 })
        // A day that's full has nothing to say.
        var full = busy; full.append(from(at(8, day: 13), at(20, day: 13))); var other = somebody(); #expect(await other.lookByItself(Self.around(at(9, 30), full)).map(\.at) == [at(12), at(12, day: 14), at(12, day: 15), at(12, day: 16)])
    }
    /// It's the gap closest to the hour of the habit the walk would take the place of. Around noon is as good, for something to eat.
    @Test func whichGap() async {
        func leaves(_ wants: [Want], _ swap: Swap?, _ busy: [DateInterval]) async -> Date? { var s = somebody(wants) { if let swap { $0.trade([swap], calendar: cal) } }; await s.lookByItself(Self.around(at(8, 30), busy)); return s.foundAhead(now: at(8, 30))?.outing.leave }
        let morning = from(at(9), at(15)), noon = from(at(11), at(16)), evening = from(at(16), at(20))
        let dinner = await leaves([dumplings], Swap(Swap.orderingIn), [morning]), lunch = await leaves([dumplings], Swap(Swap.orderingIn), [evening]); #expect(dinner == at(17, 30) && lunch == at(12), "before ordering in, or at noon")
        let late = await leaves([dumplings], nil, [noon]), read = await leaves([Self.books], Swap("scrolling", around: 19), [morning]), free = await leaves([Self.books], nil, []); #expect(late == at(16, 10) && read == at(18, 30) && free == at(12), "the closest to noon there is, or to the habit")
    }

    // MARK: When it's quiet

    /// Four that nobody answered are enough. Opening the app or any answer starts it again.
    @Test func fourInARow() async {
        var s = somebody(); let busy = (12...30).map { from(at(9, day: $0), at(12, day: $0)) }; #expect(await s.lookByItself(Self.around(at(9, 30), busy)).count == 4)
        for n in 1...4 {
            let now = at(12, 1, day: 11 + n); #expect(s.unanswered(now) == n); let all = await s.lookByItself(Self.around(now, busy, clear(from: at(0, day: 11 + n), hours: 156)))
            #expect(all.count == 4 - n && all.allSatisfy { $0.at >= at(0, day: 12 + n) }, "\(n): \(all.map(\.at))")
        }
        let now = at(9, day: 29), sky = clear(from: at(0, day: 29), hours: 156), all = await s.lookByItself(Self.around(now, busy, sky)); #expect(all.isEmpty && s.unanswered(now) == 4 && s.wakes(busy: busy, now: now, calendar: cal) == nil, "two weeks later it still isn't, and it isn't even woken for it")
        var opened = s; opened.isHeard(now: now); #expect(await opened.lookByItself(Self.around(now, busy, sky)).count == 4)
        var said = s; _ = said.answer(.notToday, about: nil, now: now, calendar: cal); #expect(await said.lookByItself(Self.around(now, busy, sky)).map(\.at).first == at(12, day: 30))
    }
    @Test func notToday() async {
        var s = somebody(); let busy = Self.day + [from(at(9, day: 13), at(12, day: 13))], up = await s.lookByItself(Self.around(at(9, 30), busy)).first!
        let taste = s.taste; #expect(s.answer(.notToday, about: up.walk?.id, now: at(12, 3), calendar: cal) == .done && s.foundAhead(now: at(12, 3)) == nil && s.taste == taste && s.plan == nil)
        let next = await s.lookByItself(Self.around(at(12, 3), busy)); #expect(next.first?.at == at(12, day: 13) && next.allSatisfy { $0.at >= at(0, day: 13) })
        // A word from the day before, answered in the morning: it's this day they've said no to, and it hasn't had a word yet.
        var late = somebody(); let days = (12...16).map { from(at(9, day: $0), at(12, day: $0)) }, evening = await late.lookByItself(Self.around(at(9, 30), days)).first!; late.willRing([evening], now: at(9, 30))
        #expect(late.headsUps(busy: days, now: at(8, day: 13), calendar: cal).first?.at == at(12, day: 13)); #expect(late.answer(.notToday, about: evening.walk?.id, now: at(8, day: 13), calendar: cal) == .done)
        #expect(late.headsUps(busy: days, now: at(8, 1, day: 13), calendar: cal).first?.at == at(12, day: 14))
        // Whoever opens the app that day is asked for nothing, and the sign isn't put up by itself.
        s.wake(now: at(15), calendar: cal); #expect(s.current == nil)
        // It's remembered for as long as it's any use.
        for day in 13...30 { s.rest(on: at(9, day: day), calendar: cal) }; #expect(s.unasked!.rests.count <= 7 && s.unasked!.rests.contains("2026-05-30"))
    }
    /// Nobody hears about the next walk who hasn't asked for that, with a calendar or without one, whatever else they've let it do. What's set for a plan isn't touched by it.
    @Test func nothingComesUntilTheyAskForIt() async {
        var s = SweetWalkCoreTests.somebody { $0.trade([Swap(Swap.orderingIn)], calendar: cal) }, r = SplitMix(1); _ = s.tease(now: at(9), calendar: cal, using: &r); s.looked(from: home, now: at(9)); #expect(!s.tellsMe && !s.mayLookAhead(now: at(9, 30), calendar: cal))
        #expect(s.headsUps(busy: nil, now: at(9), calendar: cal).isEmpty && s.headsUps(busy: Self.day, now: at(9), calendar: cal).isEmpty && s.wakes(busy: Self.day, now: at(9), calendar: cal) == nil); #expect(await s.lookByItself(Self.around()).isEmpty)
        var plan = s; plan.phase = .going(outing(leave: at(17))); #expect(plan.wakes(busy: Self.day, now: at(9), calendar: cal) == at(11) && plan.looksUnseen, "something can still land on that")
        s.tellsMe = true; #expect(s.headsUps(busy: nil, now: at(9), calendar: cal).count == 1 && s.wakes(busy: Self.day, now: at(9), calendar: cal) != nil)
    }
    /// One switch, and then there's nothing: no word, and nothing that would need the app to be woken.
    @Test func turnedOff() async {
        var s = somebody(); #expect(s.tellsMe); s.tellsMe = false; #expect(await s.lookByItself(Self.around()).isEmpty && s.wakes(busy: Self.day, now: at(9, 30), calendar: cal) == nil && s.headsUps(busy: nil, now: at(9, 30), calendar: cal).isEmpty)
        s.forgetEverything(); #expect(!s.tellsMe, "that's a choice of theirs, and nothing it learned"); s.tellsMe = true; #expect(await s.lookByItself(Self.around()).count == 4)
    }
    /// No word on the day of a walk, before one that's planned, or while they're out.
    @Test func aDayWithAWalk() async throws {
        let busy = (12...18).map { from(at(9, day: $0), at(12, day: $0)) }; var s = somebody(); let up = try #require(await s.lookByItself(Self.around(at(9, 30), busy)).first?.walk)
        #expect(s.answer(.yes, about: up.id, now: at(12, 2), calendar: cal) == .done && s.plan?.id == up.id); #expect(s.headsUps(busy: busy, now: at(12, 2), calendar: cal).first?.at == at(12, day: 13))
        s.setOff(now: at(12, 10)); #expect(s.headsUps(busy: busy, now: at(12, 11), calendar: cal).allSatisfy { $0.at >= at(0, day: 13) })
        s.arrive(now: at(12, 24), calendar: cal); s.say(.soggy, now: at(12, 50), calendar: cal); #expect(await s.lookByItself(Self.around(at(13), busy)).first?.at == at(12, day: 13))
        // They went by themselves, before any word came. That day has had its walk all the same.
        var early = somebody(); #expect(early.headsUps(busy: busy, now: at(8), calendar: cal).first?.at == at(12)); early.phase = .going(outing(leave: at(8))); early.setOff(now: at(8)); early.arrive(now: at(8, 14), calendar: cal); early.say(.soggy, now: at(8, 40), calendar: cal)
        #expect(early.plan == nil && early.headsUps(busy: busy, now: at(10), calendar: cal).first?.at == at(12, day: 13))
        // With a plan for Thursday, Wednesday is quiet too: it's what they're looking forward to.
        var ahead = somebody(); ahead.phase = .going(outing(leave: at(17, day: 14))); #expect(ahead.headsUps(busy: busy, now: at(9), calendar: cal).first?.at == at(12, day: 15))
    }

    // MARK: Its own look

    /// Whoever looks comes to the same walk: the app while it's open, or iOS early in the morning. And what they were told in the morning is still it at noon.
    @Test(arguments: 1..<13) func theSameWalkEitherWay(_ seed: UInt64) async throws {
        var s = Stall(now: at(6), secret: seed); s.answerJoys(now: at(6)); s.welcome(); s.tellsMe = true; for want in [dumplings, Self.books, Self.park, want("good bread"), want("live music", .place)] { s.add(want) }
        let shops = Self.shops + [("dumplings", "Corner Market", 21), (query(for: "a park"), "Kite Hill", 19)], early = Self.around(at(7), hours: "8-22", shops: shops)
        var behind = s, front = s; behind.looked(from: home, now: at(20, day: 11)); await behind.lookByItself(early, from: try #require(behind.area(now: at(7))), isRough: true); await front.lookByItself(early)
        let found = try #require(behind.foundAhead(now: at(7))), same = try #require(front.foundAhead(now: at(7)))
        #expect(found.outing.spot.name == same.outing.spot.name && found.outing.leave == same.outing.leave && found.outing.want == same.outing.want && found.others.map(\.spot.name) == same.others.map(\.spot.name))
        for now in [at(9, 30), at(11)] { await behind.lookByItself(Self.around(now, hours: "8-22", shops: shops)); #expect(behind.foundAhead(now: now)?.outing.id == found.outing.id, "\(now)") }
        // Until they could still say yes to it, nothing else is looked for.
        let leave = found.outing.leave; #expect(behind.isWaiting(now: leave - 600, calendar: cal) && behind.isWaiting(now: leave + 599, calendar: cal) && !behind.isWaiting(now: leave + 600, calendar: cal))
    }
    /// It's when the word could say more, or when their day begins.
    @Test func whenToWake() async {
        func next(_ s: Stall, _ now: Date, _ busy: [DateInterval]? = Self.day) -> Date? { s.wakes(busy: busy, now: now, calendar: cal) }
        var s = somebody(); s.looked(from: home, now: at(20, day: 11)); #expect(next(s, at(20, day: 11)) == at(7) && next(s, at(20, day: 11), nil) == nil, "never without their calendar")
        await s.lookByItself(Self.around(at(7)), isRough: true); #expect(next(s, at(7)) == at(10), "two hours before the word")
        #expect(next(s, at(10)) == at(10, 15), "nobody had an answer, so once more in a while"); await s.lookByItself(Self.around(at(10, 15)), isRough: true); #expect(next(s, at(10, 15)) == at(7, day: 13), "now it's all in there")
        // The word's in an hour, and there was nothing to find.
        var late = somebody(); late.looked(from: home, now: at(9)); await late.lookByItself(Self.around(at(11), Self.day, nil)); #expect(next(late, at(11)) == at(11, 15))
        // Something can land on a plan, so that's every two hours until an hour before it.
        var plan = somebody(); plan.phase = .going(outing(leave: at(17))); #expect(next(plan, at(9)) == at(11) && next(plan, at(15)) == at(16) && next(plan, at(16, 30)) == at(7, day: 13))
        plan.phase = .going(outing(leave: at(17, day: 15))); #expect(next(plan, at(9)) == at(7, day: 13))
        // Nobody knows where they are, so there's nothing to look for beyond the calendar itself.
        #expect(next(somebody(), at(9)) == at(7, day: 13))
    }
    /// About a kilometer, for a week, and gone with everything else.
    @Test func whereItLooksFrom() throws {
        var s = somebody(); #expect(s.area(now: at(9)) == nil); s.looked(from: Dot(40.712_776, -74.005_974), now: at(9)); #expect(s.area(now: at(9)) == Dot(40.71, -74.01))
        #expect(!String(decoding: try JSONEncoder().encode(s), as: UTF8.self).contains("40.7127")); #expect(s.area(now: at(9, day: 19)) != nil && s.area(now: at(9, 1, day: 19)) == nil)
        func isIn(_ s: Stall) throws -> Bool { String(decoding: try JSONEncoder().encode(s), as: UTF8.self).contains("40.71") }
        s.willRing([], now: at(9, day: 19)); #expect(try isIn(s)); s.willRing([], now: at(9, 1, day: 19)); #expect(try !isIn(s), "after a week it isn't kept either")
        s.forgetEverything(); #expect(s.area(now: at(9)) == nil && s.unasked == nil)
    }
    /// Keeping their calendar to themselves changes nothing about how it was before: one word about the next sign, and no times.
    @Test func withoutTheirCalendar() {
        var s = somebody { $0.trade([Swap(Swap.orderingIn)], calendar: cal) }, r = SplitMix(1); #expect(s.headsUps(busy: nil, now: at(9), calendar: cal).isEmpty, "nothing's been promised"); let tease = s.tease(now: at(9), calendar: cal, using: &r)!
        let all = s.headsUps(busy: nil, now: at(9), calendar: cal); #expect(all == [HeadsUp(at: at(17, day: 13), about: .want(tease.want))] && words.note(all[0]).body == words.teaser(tease.want).body, "an hour before ordering in")
        var plain = somebody(); _ = plain.tease(now: at(9), calendar: cal, using: &r); #expect(plain.headsUps(busy: nil, now: at(9), calendar: cal).map(\.at) == [at(9, day: 13)]); plain.rules.earliestHour = 11; #expect(plain.headsUps(busy: nil, now: at(9), calendar: cal).map(\.at) == [at(11, day: 13)], "and never outside their hours")
    }
    /// It's on the phone after the app was closed, and a file from before knows none of it.
    @Test func itIsKept() async throws {
        var s = somebody(); s.looked(from: home, now: at(9)); await s.lookByItself(Self.around()); s.rest(on: at(9, day: 14), calendar: cal); s.lookedByItself(isCut: true, now: at(9, 30)); s.passedCalendar = true
        let back = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(back == s && back.foundAhead(now: at(10)) != nil && back.lastLook?.isCut == true && back.passedCalendar == true)
        let old = try Data(contentsOf: repo.appending(path: "ios/SweetWalkKit/Tests/Fixtures/stall-0.1.0-declined.json")), was = try JSONDecoder().decode(Stall.self, from: old); #expect(was.unasked == nil && !was.tellsMe && was.passedCalendar != true && was.lastLook == nil)
        // What was found goes with what it was found for.
        var changed = s; changed.rules.longestWalk = 10; #expect(changed.foundAhead(now: at(10)) == nil); changed = s; changed.remove(dumplings.id); #expect(changed.foundAhead(now: at(10)) == nil)
        changed = s; changed.avoid(try #require(s.foundAhead(now: at(10))).outing.spot.key, true); #expect(changed.foundAhead(now: at(10)) == nil)
    }
}

// MARK: - Weeks of it

/// Four weeks of somebody's life: a calendar that fills up, weather, shops with hours of their own, an iOS that wakes the app when it feels like it, and somebody who looks at their phone now and then.
private struct Life {
    struct Habits { var opens: Double, answers: Double, wakes: Double, isBusy: Double }
    let seed: UInt64, habits: Habits, days: Int, sky: [Sky.Hour], town: Town, hours: [String: (from: Int, to: Int, shutOn: Set<Int>)]
    var s: Stall, r: SplitMix, now: Date
    /// Everything in their calendar, and since when it's in there.
    private var all: [(event: DateInterval, since: Date)] = []
    /// What the app has read of it, and when. Then what's set, when iOS wants to wake it, and what they're about to answer.
    private var read: [DateInterval] = [], readAt = Date.distantPast, set: [HeadsUp] = [], wakes: Date?, reply: (at: Date, reply: Reply, about: Outing.ID?)?, lookedAt = Date.distantPast
    private(set) var came: [HeadsUp] = [], wrong: [String] = [], looks = 0, walks: [Date] = []
    private var rests: [Date] = [], inARow = 0

    init(_ seed: UInt64, _ habits: Habits, days: Int = 28) {
        var r = SplitMix(seed &* 7919 &+ 23); func any<T>(_ some: [T]) -> T { some.randomElement(using: &r)! }
        self.seed = seed; self.habits = habits; self.days = days; now = at(6)
        let bad = any([0.05, 0.2, 0.5]), blocks = (0..<(days + 8) * 4).map { _ in Double.random(in: 0..<1, using: &r) < bad ? any([30.0, 60, 90]) : any([0, 0, 10]) }
        sky = (0..<(days + 8) * 24).map { i in Sky.Hour(start: at(0) + Double(i) * 3600, end: at(0) + Double(i + 1) * 3600, tempF: 61, windMph: 5, rainPct: blocks[i / 6]) }
        let some = [("dumplings", "Lucky Fold", 14), ("dumplings", "Corner Market", 23), (query(for: "a bookshop"), "Second Chapter", 16), (query(for: "a park"), "Heron Park", 9), (query(for: "a park"), "Kite Hill", 18), ("good bread", "Crumb & Sons", 7)]
        town = Town(some.filter { _ in Double.random(in: 0..<1, using: &r) < 0.8 })
        hours = Dictionary(uniqueKeysWithValues: some.map { ($0.1, (any([7, 9, 11, 17]), any([15, 18, 21, 23]), Set((1...7).filter { _ in Double.random(in: 0..<1, using: &r) < 0.2 }))) }.map { ($0.0, ($0.1.0, max($0.1.0 + 2, $0.1.1), $0.1.2)) })
        s = Stall(now: now, secret: seed); s.answerJoys(now: now); s.welcome(); s.tellsMe = true; for want in [dumplings, want("a bookshop", .place), want("a park", .place), want("good bread")] where Double.random(in: 0..<1, using: &r) < 0.7 { s.add(want) }
        s.rules.earliestHour = any([6, 8, 8, 10]); s.rules.latestHour = any([18, 20, 22]); s.rules.afterDark = any([true, false]); if any([true, false]) { s.trade([any([Swap(Swap.orderingIn), Swap("TV", around: 20), Swap("staying at my desk")])], calendar: cal) }
        self.r = r; for day in 0..<days { fill(day, since: .distantPast) }
        self.looksIn(isOpen: true)
    }
    private mutating func odds(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &r) < p }
    private mutating func fill(_ day: Int, since: Date) {
        for _ in 0..<4 where odds(habits.isBusy) { all.append((DateInterval(start: at(0) + Double(day) * 86400 + Double(Int.random(in: 14..<44, using: &r)) * 1800, duration: Double([30, 60, 60, 120, 240].randomElement(using: &r)!) * 60), since)) }
    }
    private mutating func must(_ isTrue: Bool, _ what: @autoclosure () -> String) { if !isTrue { wrong.append("seed \(seed), \(now): \(what())") } }
    private func isOpen(_ name: String, _ then: Date) -> Bool { hours[name].map { h in !h.shutOn.contains(cal.component(.weekday, from: then)) && (h.from..<h.to).contains(cal.component(.hour, from: then)) } ?? false }

    /// The calendar is read, and the days ahead are looked at.
    private var isDue = false, isFront = false
    private mutating func looksIn(isOpen: Bool) { isDue = true; isFront = isOpen }
    private mutating func look() async {
        read = all.filter { $0.since <= now }.map(\.event); readAt = now; looks += 1
        let from = Int(now.timeIntervalSince(at(0)) / 3600), day = cal.dateComponents([.month, .day], from: now), text = String(format: "2026-%02d-%02d", day.month!, day.day!)
        let says = hours.mapValues { h in open("\(h.from)-\(h.to)", on: (0..<8).filter { !h.shutOn.contains(cal.component(.weekday, from: cal.date(byAdding: .day, value: $0, to: now)!)) }, from: text) }
        let around = Around(town: town, sky: Sky(hours: Array(sky[from..<min(from + 156, sky.count)]), alerts: []), busy: read, now: now, helper: Helper(says)), wasWaiting = s.isWaiting(now: now, calendar: cal)
        if isFront { s.isHeard(now: now); inARow = 0; s.wake(now: now, calendar: cal); s.looked(from: home, now: now) }
        guard isFront || s.area(now: now) != nil else { set = s.headsUps(busy: read, now: now, calendar: cal); s.willRing(set, now: now); wakes = s.wakes(busy: read, now: now, calendar: cal); return }
        set = await s.lookByItself(around, isRough: !isFront); if !wasWaiting { lookedAt = now }
        wakes = s.wakes(busy: read, now: now, calendar: cal)
    }
    /// What has to hold for every word that comes, worked out here a second time.
    private mutating func ring(_ up: HeadsUp) {
        let hour = cal.component(.hour, from: up.at), note = words.note(up), looked = lookedAt, had = readAt; now = up.at
        must(!came.contains { cal.isDate($0.at, inSameDayAs: up.at) }, "the second one that day")
        must(hour >= s.rules.earliestHour && hour < s.rules.latestHour, "outside their hours")
        must(!read.contains { $0.start <= up.at && $0.end > up.at }, "while they're busy")
        must(!walks.contains { cal.isDate($0, inSameDayAs: up.at) }, "on a day with a walk"); must(!rests.contains { cal.isDate($0, inSameDayAs: up.at) }, "after a not today")
        must(inARow < 4, "the fifth in a row"); inARow += 1; came.append(up)
        must(!note.title.isEmpty && !note.body.isEmpty && (1...4).contains(note.answers.count), "\(note)")
        switch up.about {
        case .walk(let o, let gap, let isDry):
            must(up.at.timeIntervalSince(lookedAt) <= 3 * 3600, "it was looked up at \(looked)")
            must(o.hasDoor == false || isOpen(o.spot.name, o.arrive), "\(o.spot.name) is shut at \(o.arrive)")
            must(o.leave >= up.at + 600 && o.leave <= up.at + 1800, "it leaves at \(o.leave)"); must(!read.contains { $0.start < o.home + 600 && $0.end > o.leave }, "there's no room for it")
            must(gap.to.map { $0 >= o.home + 600 } ?? true, "free until \(gap.to!), and home at \(o.home)")
            must(!isDry || sky.filter { $0.start < o.home && $0.end > o.leave }.allSatisfy { $0.rainPct! <= 20 }, "it doesn't stay dry")
        case .free(let gap, _):
            must(up.at.timeIntervalSince(readAt) <= 36 * 3600, "the calendar was read at \(had)")
            let (from, to) = (gap.from ?? cal.startOfDay(for: up.at), gap.to ?? cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: up.at))!); must(!read.contains { $0.start < to && $0.end > from }, "not free from \(from) to \(to)")
            must(!note.body.contains("minutes") && !hours.keys.contains(where: note.body.contains), "it names what it doesn't know")
        case .want, .day: must(!note.body.contains("free") && !note.body.contains("minutes"), "it says when, and nobody has looked for a day and a half")
        }
        // And what they do about it.
        guard odds(habits.answers) else { return }
        reply = (up.at + Double(Int.random(in: 1..<90, using: &r)) * 60, up.walk == nil ? [.notToday, .anotherTime].randomElement(using: &r)! : [.yes, .yes, .notToday, .anotherTime].randomElement(using: &r)!, up.walk?.id)
    }
    mutating func live() async {
        let end = cal.date(byAdding: .day, value: days, to: at(0))!; await look(); isDue = false
        while now < end {
            let then = now + 300; for up in set where up.at > now && up.at <= then { ring(up) }
            set.removeAll { $0.at <= then }; now = then
            if let (at, answer, about) = reply, at <= now {
                // Whoever starts the app for an answer has it read their calendar first.
                reply = nil; inARow = 0; let was = s.plan; read = all.filter { $0.since <= now }.map(\.event); readAt = now
                switch s.answer(answer, about: about, now: now, calendar: cal) {
                case .done where answer == .yes: must(s.plan?.id == about, "their yes wasn't heard"); walks.append(s.plan?.leave ?? now)
                case .done: rests.append(now)
                case .tooLate(let left): must(answer == .yes && (left.map { $0 < now + 600 } ?? true) && s.plan == was, "too late, and it leaves at \(String(describing: left))")
                case .asksWhen: looksIn(isOpen: true)
                case .opens: must(false, "\(answer) had to be opened")
                }
                // The next words are set right after any answer.
                if !isDue { set = s.headsUps(busy: read, now: now, calendar: cal); s.willRing(set, now: now); wakes = s.wakes(busy: read, now: now, calendar: cal) }
            }
            // They're home from it, and most of them say how it was.
            if case .going(let o) = s.phase, now >= o.home, odds(0.02) { s.setOff(now: o.leave); s.arrive(now: o.arrive, calendar: cal); if odds(0.7) { s.say(.soggy, now: now, calendar: cal) }; looksIn(isOpen: true) }
            if odds(habits.opens / 200), (7..<23).contains(cal.component(.hour, from: now)) { looksIn(isOpen: true) }
            if !isDue, let due = wakes, due <= now, odds(habits.wakes / 12) { looksIn(isOpen: false); if habits.wakes == 0 { isDue = false } }
            if odds(0.002) { fill(min(days - 1, Int(now.timeIntervalSince(at(0)) / 86400) + Int.random(in: 0..<3, using: &r)), since: now) }
            if isDue { await look(); isDue = false }
        }
    }
    var summary: String {
        let kinds = came.reduce(into: (walk: 0, free: 0, less: 0)) { switch $1.about { case .walk: $0.walk += 1; case .free: $0.free += 1; case .want, .day: $0.less += 1 } }
        let hours = Dictionary(grouping: came) { cal.component(.hour, from: $0.at) }.sorted { $0.key < $1.key }.map { "\($0.key):00 \($0.value.count)" }.joined(separator: ", ")
        return "seed \(seed), \(days) days: \(came.count) words, \(kinds.walk) with a walk, \(kinds.free) with only when, \(kinds.less) with neither, \(walks.count) walks, \(looks) looks. They came at \(hours)"
    }
}

/// A year of days, in weeks of four. The seed of whatever goes wrong is in what it says.
struct WeeksTests {
    private static let everybody: [Life.Habits] = [.init(opens: 1, answers: 0.5, wakes: 1, isBusy: 0.4), .init(opens: 0.2, answers: 0.3, wakes: 0.5, isBusy: 0.7), .init(opens: 0.1, answers: 0.8, wakes: 1, isBusy: 0.2), .init(opens: 0.3, answers: 0.5, wakes: 0, isBusy: 0.5)]
    @Test(arguments: 1..<14) func aYearOfDays(_ seed: UInt64) async {
        var life = Life(seed, Self.everybody[Int(seed) % 4]); await life.live(); print(life.summary)
        #expect(life.wrong.isEmpty, "\(life.wrong.count) wrong, such as\n\(life.wrong.prefix(8).joined(separator: "\n"))")
        #expect((1...28).contains(life.came.count), "\(life.summary)")
    }
    /// All of it comes up in those weeks, so none of it holds only because it never happens. And somebody who's busy on most days still hears of something on some.
    @Test func allOfItComesUp() async {
        var walk = 0, free = 0, less = 0, walks = 0, days = 0
        for seed in 1..<5 as Range<UInt64> { var life = Life(seed, Self.everybody[Int(seed) % 4]); await life.live(); days += 28; walks += life.walks.count; for up in life.came { switch up.about { case .walk: walk += 1; case .free: free += 1; case .want, .day: less += 1 } } }
        #expect(walk > 5 && free > 5 && less > 0 && walks > 2 && walk + free + less < days, "\(walk), \(free), \(less), \(walks) walks in \(days) days")
    }
    /// Nobody ever answers, and nobody opens the app: four words, and then it's quiet for the rest of the four weeks.
    @Test(arguments: 20..<26) func nobodysThere(_ seed: UInt64) async { var life = Life(seed, .init(opens: 0, answers: 0, wakes: 1, isBusy: 0.3)); await life.live(); #expect(life.wrong.isEmpty && life.came.count == 4, "\(life.wrong) \(life.summary)") }
}
