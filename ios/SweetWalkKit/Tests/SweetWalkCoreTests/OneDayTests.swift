import Foundation
import Testing
@testable import SweetWalkCore

private func from(_ start: Date, _ end: Date) -> DateInterval { DateInterval(start: start, end: end) }

/// A day to look at and to tap: what's on it, what's free, and what a tap on a gap comes to.
struct OneDayTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private let meetings = [from(at(11), at(13)), from(at(15), at(16, 30))]
    private func day(_ s: Stall = somebody(), _ day: Date = at(9), _ busy: [DateInterval], now: Date = at(9)) -> OneDay { s.look(of: day, at: home, busy: busy, now: now, calendar: cal) }

    private func day(_ s: Stall, _ busy: [DateInterval], now: Date = at(9)) -> OneDay { day(s, at(9), busy, now: now) }

    // MARK: What there is to see

    /// Their hours from top to bottom, with what's on in the order it comes. Of something else they have on there's only when it is.
    @Test func theirHoursFromTopToBottom() {
        let it = day(somebody(), meetings)
        #expect(it.hours == at(8)...at(20) && it.now == at(9) && it.lines.map(\.time) == meetings && it.lines.allSatisfy(\.isTheirs))
        // Every hour is as long as the next one.
        #expect(it.place(of: at(8)) == 0 && it.place(of: at(14)) == 0.5 && it.place(of: at(20)) == 1 && it.place(of: at(5)) == 0 && it.place(of: at(23)) == 1)
        #expect(it.marks(every: 4, cal) == [at(8), at(12), at(16), at(20)] && it.marks(every: 1, cal).count == 13)
        #expect(day(somebody(), at(9, day: 13), []).now == nil && day(somebody(), at(21), [], now: at(21)).now == nil, "only today has one, and only between their hours")
        // On the night the clocks go forward the day is an hour shorter, and nothing is counted twice.
        let short = somebody { $0.rules.out = 60...600 }.look(of: at(12, day: 8, month: 3), busy: [], now: at(9, day: 8, month: 3), calendar: cal); #expect(short.marks(every: 1, cal).map { cal.component(.hour, from: $0) } == [1, 3, 4, 5, 6, 7, 8, 9, 10])
    }
    /// What's outside their hours keeps them from nothing, so it isn't there. A walk of theirs always is, and the day goes on as far as that.
    @Test func aWalkOfTheirsIsAlwaysOnIt() throws {
        let night = [from(at(6), at(7)), from(at(7, 30), at(8, 30)), from(at(21), at(23))]; #expect(day(somebody(), night).lines.map(\.time) == [night[1]] && day(somebody(), night).hours == at(8)...at(20))
        var s = offered(); s.yes(now: at(9), calendar: cal); let walk = try #require(s.plan), it = day(s, meetings); #expect(it.lines.map(\.time) == [meetings[0], from(walk.leave, walk.home), meetings[1]] && !it.lines[1].isTheirs && it.lines[1].time.duration == 48 * 60)
        s.rules.out = 14 * 60...20 * 60; #expect(day(s, meetings).hours == at(12)...at(20) && day(s, meetings).lines.count == 3)
        // One they've been on is where it was, and it's kept by when they got there.
        s.setOff(now: at(12, 30)); s.arrive(now: at(12, 44), calendar: cal); s.say(.sweet, now: at(12, 50), calendar: cal); #expect(day(s, [], now: at(16)).lines.map(\.time) == [from(at(12, 30), at(13, 18))])
        #expect(!day(s, at(9, day: 11), []).lines.contains { !$0.isTheirs } && day(s, at(9, day: 11), []).open.isEmpty, "yesterday has no gap to go in")
    }
    /// Two things at once keep them as one does. One right after the other are two.
    @Test func whatOverlapsIsOneStretch() {
        #expect(day(somebody(), [from(at(12), at(14)), from(at(11), at(13)), from(at(14), at(15)), from(at(11, 30), at(11, 45))]).lines.map(\.time) == [from(at(11), at(14)), from(at(14), at(15))])
    }

    // MARK: Its gaps

    /// There's one idea of a gap in here, and it's the planner's. Whatever they have on, in May and in December, wherever they are with their hours: every gap that's shown is one the planner says there is, and every walk it can find is in one that's shown.
    @Test func theGapsAreThePlanners() {
        var dice = SplitMix(11), seen = 0, dark = 0
        for month in [5, 12] { for hour in [7, 9, 12, 15, 18] { for afterDark in [true, false] { for _ in 0..<6 {
            let now = at(hour, 5, month: month), s = somebody(now: now) { $0.rules.afterDark = afterDark; $0.rules.out = [480, 600].randomElement(using: &dice)!...[1200, 1320].randomElement(using: &dice)! }
            let busy = (0..<Int.random(in: 0...5, using: &dice)).map { _ in let start = at(8, month: month) + Double(Int.random(in: 0..<150, using: &dice)) * 900; return DateInterval(start: start, duration: Double(Int.random(in: 1...10, using: &dice)) * 900) }
            for ahead in 0...1 {
                let then = cal.date(byAdding: .day, value: ahead, to: now)!, it = day(s, then, busy, now: now), context = "\(now), after dark \(afterDark), busy \(busy)"
                for (rules, isDark) in [(s.rules, false), (Lift(dark: true).off(s.rules), true)] {
                    let around = Planner.Around(sky: nil, busy: busy, at: home, rules: rules, now: now, calendar: cal, mayGuess: true), gaps = Planner.windows((ahead, .all), around)
                    if isDark { #expect(it.open.allSatisfy { open in gaps.contains { $0.lowerBound <= open.leave.lowerBound && $0.upperBound >= open.leave.upperBound } }, "\(context)") } else { #expect(it.open.filter { $0.lift == nil }.map(\.leave) == gaps, "\(context)") }
                    // As short as a walk gets, so nothing that's far away hides a gap.
                    let walks = Planner.chances([(ahead, .all)], [dumplings], [dumplings.id: [spot("Lucky Fold", 3)]], around, atAnyHour: true).joined().map(\.outing.leave)
                    let shown = isDark ? it.open : it.open.filter { $0.lift == nil }; #expect(shown.allSatisfy { open in walks.contains { open.leave.contains($0) } }, "\(context)"); if !shown.isEmpty { #expect(walks.contains { leave in shown.contains { $0.leave.contains(leave) } }) }
                }
                #expect(it.open.allSatisfy { open in !busy.contains { $0.start < open.end && $0.end > open.leave.lowerBound } }, "none is on top of something: \(context)")
                #expect(zip(it.open, it.open.dropFirst()).allSatisfy { $0.leave.upperBound < $1.leave.lowerBound }, "\(context)")
                // And the times to pick from have no gap that isn't on the day.
                for choice in s.everyTime(at: home, busy: busy, now: now, calendar: cal) where choice.when != .now && choice.when.isTomorrow == (ahead == 1) && !choice.isFull {
                    for gap in choice.gaps.isEmpty ? [choice.leave].compactMap(\.self) : choice.gaps { #expect(it.open.contains { $0.leave.overlaps(gap) || abs($0.leave.upperBound.timeIntervalSince(gap.lowerBound)) <= 1800 }, "\(choice): \(context)") }
                }
                seen += it.open.count; dark += it.open.count { $0.lift?.dark == true }
            }
        } } } }
        #expect(seen > 200 && dark > 20)
    }
    /// In December it's dark by half past four. What's left of the day after that is a gap of its own, and says so.
    @Test func afterDarkSaysSo() {
        let now = at(12, 5, month: 12), it = somebody(now: now).look(of: now, at: home, busy: [], now: now, calendar: cal)
        #expect(it.open.map(\.lift) == [nil, Lift(dark: true)] && it.open[0].leave == at(12, 30, month: 12)...at(16, month: 12) && it.open[1].leave == at(16, 30, month: 12)...at(19, 30, month: 12), "\(it.open)")
        #expect(it.open.map(words.room) == ["Room for a walk", "After dark"]); let any = somebody(now: now) { $0.rules.afterDark = true }.look(of: now, at: home, busy: [], now: now, calendar: cal); #expect(any.open.map(\.lift) == [nil])
        // Until the phone knows where they are, nothing is said about the dark.
        #expect(somebody(now: now).look(of: now, busy: [], now: now, calendar: cal).open.map(\.lift) == [nil])
    }
    /// Each gap belongs to one of the times to pick from, and that's what a tap on it says. On the days after tomorrow nothing can be looked for yet.
    @Test func everyGapIsAnAnswerToWhen() {
        func whens(_ busy: [DateInterval], _ then: Date = at(9), now: Date = at(9)) -> [Ask.When?] { day(somebody(), then, busy, now: now).open.map(\.when) }
        #expect(whens(meetings) == [.laterToday, .laterToday, .laterToday] && whens([]) == [.laterToday] && whens([from(at(11), at(17))]) == [.laterToday, .tonight]); #expect(whens([from(at(10, 30), at(20))]) == [.soon], "half past nine is too soon for later")
        let split = [from(at(11, day: 13), at(13, day: 13))]; #expect(whens(split, at(9, day: 13)) == [.tomorrowFrom(480), .tomorrowFrom(780)] && whens([], at(9, day: 13)) == [.tomorrowFrom(480)]); #expect(whens([], at(9, day: 14)) == [nil] && whens([], at(9, day: 25)).isEmpty)
        let it = day(somebody(), meetings); #expect(it.open[1].ask(for: .minutes(20)) == .minutes(20, .laterToday) && day(somebody(), at(9, day: 14), []).open[0].ask(for: .minutes(20)) == nil)
    }

    // MARK: Fingers

    /// Half an hour is a sliver on a day that's as small as this, and a finger still finds it: each gets room for one, in the same order and never on top of another. What's long enough stays where it is.
    @Test func aFingerFindsTheShortestGap() {
        #expect(OneDay.fingers([100...112], within: 300) == [84...128] && OneDay.fingers([0...10, 290...300], within: 300) == [0...44, 256...300] && OneDay.fingers([50...150], within: 300) == [50...150] && OneDay.fingers([], within: 300).isEmpty)
        #expect(OneDay.fingers([0...10, 20...30, 40...100], within: 100) == [nil, 0...44, 50...100] || OneDay.fingers([0...10, 20...30, 40...100], within: 100).compactMap(\.self).count == 2, "two are all there's room for")
        var dice = SplitMix(3)
        for _ in 0..<500 {
            let height = Double.random(in: 120...700, using: &dice), cuts = (0..<2 * Int.random(in: 1...6, using: &dice)).map { _ in Double.random(in: 0...height, using: &dice) }.sorted(), spans = stride(from: 0, to: cuts.count, by: 2).map { cuts[$0]...cuts[$0 + 1] }
            let found = OneDay.fingers(spans, within: height), all = found.compactMap(\.self)
            #expect(all.count == min(spans.count, Int(height / 44)) && all.allSatisfy { $0.upperBound - $0.lowerBound > 43.99 && $0.lowerBound > -0.01 && $0.upperBound < height + 0.01 } && zip(all, all.dropFirst()).allSatisfy { $0.upperBound <= $1.lowerBound + 0.01 }, "\(spans) of \(height): \(found)")
            // The one with no room is never longer than one that has some.
            let without = zip(spans, found).filter { $1 == nil }.map { $0.0.upperBound - $0.0.lowerBound }.max() ?? 0; #expect(zip(spans, found).allSatisfy { $1 == nil || $0.upperBound - $0.lowerBound >= without })
        }
    }

    // MARK: A tap on one

    /// Whoever taps from one to two leaves between one and two, whatever else there'd be that day.
    @Test func aTapOnAGapIsForThatGap() async throws {
        let there = Around(town: Town([("dumplings", "Lucky Fold", 9), ("bakery", "Crumb & Sons", 7), ("coffee", "Slow Pour", 8)]), busy: meetings)
        for seed in 1...12 { for (i, want) in [(1, Ask.What.want(dumplings)), (2, .want(dumplings)), (1, .minutes(20)), (2, .minutes(20))] {
            var s = somebody([dumplings, bread]); let open = day(s, meetings).open[i]
            s.look(for: open.ask(for: want), lifting: open.lift, in: open.leave, now: at(9), calendar: cal); await s.finish(there, seed: UInt64(seed))
            let up = try #require(s.current); #expect(([up] + s.others).allSatisfy { open.leave.contains($0.leave) && $0.miss == nil }, "\(seed), gap \(i): \(([up] + s.others).map(\.leave))")
            // Once more, or something closer, is still for the same gap. The next question isn't.
            s.look(for: s.ask, again: true, now: at(9), calendar: cal); await s.finish(there, seed: UInt64(seed)); #expect(s.current.map { open.leave.contains($0.leave) } == true); s.better(.notInTheMood, now: at(9), calendar: cal); #expect(s.gap == open.leave)
            s.look(for: .minutes(20, .laterToday), now: at(9), calendar: cal); #expect(s.gap == nil)
        } }
    }
    /// With nothing in that gap it's the closest there is, and the board says which gap it isn't in.
    @Test func withNothingInItItSaysSo() async throws {
        // They only open at five.
        let there = Around(town: Town([("dumplings", "Lucky Fold", 9)]), busy: meetings, helper: Helper(["Lucky Fold": open("17-22")])); var s = somebody(); let gap = day(s, meetings).open[1]
        s.look(for: gap.ask(for: .want(dumplings)), in: gap.leave, now: at(9), calendar: cal); await s.finish(there); let up = try #require(s.current)
        #expect(up.leave >= at(16, 40) && up.leave < at(17, 40) && up.miss == .gap(gap.leave), "\(up.leave), \(String(describing: up.miss))"); #expect(line(s) == "Nothing fits between 1 and 2. This is the closest time." && words.inShort(up) == "The closest good time.")
        #expect(Tongue.$pretend.withValue(.spanish) { Words(calendar: cal, locale: Locale(identifier: "es_US")).above(up)?.about } == "Nada encaja entre la 1 y las 2. Esta es la hora más cercana.")
        let kept = try JSONDecoder().decode(Outing.self, from: JSONEncoder().encode(up)); #expect(kept.miss == up.miss)
    }
    /// "Another time", and then a tap on their day: the walk they liked is for that gap now, and what they said no to is one step back.
    @Test func anotherTimeIsTheOneTheyTap() async throws {
        let there = Around(town: Town([("dumplings", "Lucky Fold", 9), ("bakery", "Crumb & Sons", 7)]), busy: meetings)
        for ask in [Ask.want(dumplings, .laterToday), nil] {
            var s = somebody([dumplings, bread]); await s.ask(ask, there); let first = try #require(s.current); s.look(in: day(s, meetings).open[2], now: at(9), calendar: cal); #expect(s.current == first, "nobody has said that it's a bad time")
            s.better(.badTime, now: at(9), calendar: cal); await s.finish(there); let evening = try #require(day(s, meetings).open.last)
            s.look(in: evening, now: at(9), calendar: cal); #expect(s.phase == .looking && s.wish == .badTime && s.gap == evening.leave && s.ask?.when == evening.when); await s.finish(there)
            let up = try #require(s.current); #expect(evening.leave.contains(up.leave) && (ask == nil || up.want == dumplings), "\(up.leave)")
            s.back(now: at(9)); #expect(s.current?.id == first.id && s.gap == nil && s.ask == ask)
        }
    }

    // MARK: In words

    @Test func whatStandsOnIt() {
        let it = day(somebody(), meetings), gap = it.open[1]
        #expect(it.lines.map { words.hours($0.time) } == ["11 to 1", "3 to 4:30"] && words.leave(gap) == "Leave between 1 and 2" && words.spoken(gap) == "Room for a walk. Leave between 1 and 2." && words.hint(gap) == "Looks for a walk later today")
        #expect(words.spoken(it, now: at(9)) == "Today. Leave between 9:30 and 10. Leave between 1 and 2. Leave between 4:30 and 7:30."); #expect(words.spoken(day(somebody(), at(9, day: 13), [from(at(7, day: 13), at(22, day: 13))]), now: at(9)) == "Tomorrow. No room for a walk.")
        #expect(words.name(of: at(20), now: at(9)) == "Today" && words.name(of: at(1, day: 13), now: at(9)) == "Tomorrow" && !["Today", "Tomorrow"].contains(words.name(of: at(9, day: 11), now: at(9))))
        Tongue.$pretend.withValue(.spanish) {
            let words = Words(calendar: cal, locale: Locale(identifier: "es_US")); #expect(it.lines.map { words.hours($0.time) } == ["11 a 1", "3 a 4:30"] && words.spoken(gap) == "Cabe un paseo. Sal entre la 1 y las 2." && words.hint(gap) == "Busca un paseo más tarde hoy" && words.mark(at(13)) == "1")
        }
        #expect(day(somebody(), at(9, day: 13), [from(at(11, day: 13), at(13, day: 13))]).open.map(words.hint) == ["Looks for a walk tomorrow from 8:00", "Looks for a walk tomorrow from 1:00"])
        let day = Words(calendar: cal, locale: Locale(identifier: "en_GB")); #expect(day.hours(it.lines[0].time) == "11:00 to 13:00" && day.mark(at(9)) == "09:00")
    }
}
