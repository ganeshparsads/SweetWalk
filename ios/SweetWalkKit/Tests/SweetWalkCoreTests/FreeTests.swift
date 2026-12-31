import Foundation
import Testing
@testable import SweetWalkCore

private func from(_ start: Date, _ end: Date) -> DateInterval { DateInterval(start: start, end: end) }

/// When somebody's busy, what's free around that, and what the board that asks when makes of it.
struct FreeTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))

    // MARK: What counts

    @Test func busyMeansBusy() {
        let lunch = Event(from: at(12), to: at(13)); #expect(lunch.takes == from(at(12), at(13)))
        for (what, one) in [("all day", Event(from: at(12), to: at(13), isAllDay: true)), ("marked as free", Event(from: at(12), to: at(13), isFree: true)), ("called off", Event(from: at(12), to: at(13), isCalledOff: true)), ("declined", Event(from: at(12), to: at(13), isDeclined: true)),
                            ("over before it begins", Event(from: at(13), to: at(12))), ("no time at all", Event(from: at(12), to: at(12)))] { #expect(one.takes == nil, "\(what)") }
        // Across midnight, and over three days.
        #expect(Event(from: at(22), to: at(1, day: 13)).takes == from(at(22), at(1, day: 13)) && Event(from: at(15), to: at(11, day: 15)).takes?.duration == 68 * 3600)
    }
    /// A call at nine in the morning in Berlin is one at three at night in New York, whatever either of them calls the day.
    @Test func anHourSomewhereElseIsAnHourHere() {
        let berlin = calendar("Europe/Berlin"), call = Event(from: berlin.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 21))!, to: berlin.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 22))!)
        #expect(call.takes == from(at(15), at(16)))
        let s = somebody(), tonight = s.everyTime(at: home, busy: [call.takes!], now: at(9), calendar: cal)[1]
        #expect(tonight.gaps == [at(9, 45)...at(14, 15), at(16)...at(19, 30)], "\(tonight.gaps)")
    }
    /// They're back ten minutes before the next thing begins, and that's a rule of the planner, so every board has it.
    @Test func backTenMinutesBefore() {
        func possible(_ busy: [DateInterval]) -> [Date] {
            Planner.chances([(0, .all)], [dumplings], [dumplings.id: [spot("Lucky Fold", 14)]], Planner.Around(sky: nil, busy: busy, at: home, rules: Rules(), now: at(9), calendar: cal, cards: deck([(spot(), card(open("11-21")))]))).joined().map(\.outing.leave)
        }
        // Dumplings take forty-eight minutes, all in all.
        #expect(possible([from(at(12, 58), at(13, 30))]).contains(at(12)), "ten minutes are left"); #expect(!possible([from(at(12, 57), at(13, 30))]).contains(at(12)), "nine aren't enough")
        // What's over may be over right before, and there's a time ten minutes after it as well.
        let after = possible([from(at(9), at(12, 3))]); #expect(after.first == at(12, 15) && after.contains(at(12, 30)), "\(after)")
        #expect(possible([from(at(9), at(12, 30))]).starts(with: [at(12, 30), at(12, 40), at(13)]))
    }
    @Test func whatIsFreeAroundAMoment() {
        let day = [from(at(9), at(10)), from(at(10), at(12)), from(at(14), at(15)), from(at(23), at(1, day: 13)), from(at(9, day: 13), at(10, day: 13))]
        #expect(day.gap(around: at(12, 10), cal) == Gap(from: at(12), to: at(14)) && day.gap(around: at(15), cal) == Gap(from: at(15), to: at(23)) && day.gap(around: at(8), cal) == Gap(to: at(9)))
        #expect(day.gap(around: at(8, day: 13), cal) == Gap(from: at(1, day: 13), to: at(9, day: 13)) && day.gap(around: at(20, day: 13), cal) == Gap(from: at(10, day: 13)) && [DateInterval]().gap(around: at(12), cal) == Gap())
        #expect(day.free(from: at(9, 30)) == at(12) && day.free(from: at(13)) == at(13), "one thing right after another is one long one")
    }

    // MARK: On the board that asks when

    private func says(_ now: Date, _ busy: [DateInterval], _ sky: Sky? = nil, _ change: (inout Stall) -> Void = { _ in }) -> [String] {
        let s = somebody(now: now, change); return s.everyTime(at: home, busy: busy, now: now, calendar: cal).map { words.meaning($0, sky, s.rules.comfort, longest: 25, now: now).spoken }
    }
    @Test func theTimesAreTheOnesTheyHave() {
        let nothing = says(at(9), []); #expect(nothing == ["Right now. Leave in a minute.", "Later today. Leave between 9:45 and 7:30.", "Tomorrow. Leave between 8 and 7:30."])
        // One thing in the middle of the day, on both days.
        #expect(says(at(9), [from(at(12), at(14)), from(at(12, day: 13), at(14, day: 13))]) == ["Right now. Leave in a minute.", "Later today. Leave between 9:45 and 11:15, or between 2 and 7:30.", "Tomorrow. Leave between 8 and 11:15, or between 2 and 7:30."])
        // One right after another until five. What only makes a day begin later is said the way that always is.
        #expect(says(at(9), [from(at(9), at(12)), from(at(12), at(17)), from(at(7, day: 13), at(13, 30, day: 13))]) == ["Right now. You're busy until 5:00.", "Later today. Leave between 5 and 7:30.", "Tomorrow. Leave between 1:30 and 7:30."])
        // Three gaps are too many to read.
        #expect(says(at(9), [from(at(11), at(12)), from(at(13), at(15)), from(at(17), at(18))])[1] == "Later today. Leave between 9:45 and 10:15, between 12 and 12:15 or later.")
        // One time and no more.
        #expect(says(at(9), [from(at(9, 20), at(16)), from(at(17), at(23))]) == ["Right now. You're busy at 9:20.", "Later today. Leave between 4 and 4:15.", "Tomorrow. Leave between 8 and 7:30."])
        #expect(says(at(9), [from(at(9, 20), at(12)), from(at(12, 58), at(16)), from(at(17), at(18))])[1] == "Later today. Leave between 12 and 12:15, between 4 and 4:15 or later.")
        // All day, every day.
        let full = says(at(9), [from(at(0), at(0, day: 14))]); #expect(full == ["Right now. You're busy until 12:00.", "Later today. No gap in your calendar.", "Tomorrow. No gap in your calendar."])
        #expect(says(at(15, 20, month: 12), [from(at(17, month: 12), at(18, month: 12))])[1] == "Later today. Leave between 6 and 7:30. After dark.")
        Tongue.$pretend.withValue(.spanish) {
            #expect(says(at(9), [from(at(12), at(14)), from(at(0, day: 13), at(0, day: 14))]) == ["Ahora mismo. Sal en un minuto.", "Más tarde hoy. Sal entre las 9:45 y las 11:15, o entre las 2 y las 7:30.", "Mañana. No hay hueco en tu calendario."])
            #expect(says(at(9), [from(at(9), at(13, 30))])[0] == "Ahora mismo. Tienes algo hasta la 1:30.")
        }
    }
    /// Rain while they're busy is nobody's rain.
    @Test func onlyTheWeatherOfTheGaps() {
        let sky = clear(from: at(0), hours: 48) { $0.rainPct = (12..<17).contains(cal.component(.hour, from: $0.start)) ? 90 : 0 }
        #expect(says(at(9), [], sky)[1].hasSuffix("Rain from 12.") && says(at(9), [from(at(12), at(17))], sky)[1].hasSuffix("or between 5 and 7:30. Dry, up to 61°."), "\(says(at(9), [from(at(12), at(17))], sky)[1])")
    }
    /// Made-up days with anything from nothing to nine things in them. What a card says is worked out here a second time, minute by minute, and then it's picked.
    @Test(arguments: 0..<6) func everyDayThereCouldBe(_ part: UInt64) async {
        var r = SplitMix(part &* 7919 &+ 5), full = 0, split = 0, busyNow = 0, picked = 0
        let grotto = Want("the Grotto", .place)!, town = Town([Town.Shop(search: Lookup.rules(for: grotto).query, name: "The Grotto", minutes: 9)])
        for day in 0..<70 {
            let now = at(Int.random(in: 6..<20, using: &r), Int.random(in: 0..<60, using: &r)), things = [0, 1, 2, 4, 6, 9].randomElement(using: &r)!
            let busy = (0..<things).map { _ in DateInterval(start: at(0) + Double(Int.random(in: 0..<2880, using: &r)) * 60, duration: Double([15, 30, 60, 90, 240, 900].randomElement(using: &r)!) * 60) }
            var s = somebody([grotto], now: now) { $0.rules.afterDark = true; $0.rules.latestHour = [18, 20, 23].randomElement(using: &r)! }; let last = s.rules.latestHour
            func isFree(_ leave: Date, _ minutes: Double) -> Bool { !busy.contains { $0.start < leave + minutes * 60 + 600 && $0.end > leave } }
            for choice in s.choices(at: home, busy: busy, from: Int.random(in: 0..<4, using: &r) == 0 ? nil : Int.random(in: 0..<1440, using: &r), now: now, calendar: cal) {
                let context = "seed \(part), day \(day), \(choice.when) at \(now) with \(busy)"
                if choice.when == .now { #expect((choice.busy == nil) == isFree(now, 26) && (choice.lift?.calendar == true) == (choice.busy != nil), "\(context)"); if choice.busy != nil { busyNow += 1 }; continue }
                let gaps = choice.gaps.isEmpty ? choice.leave.map { [$0] } ?? [] : choice.gaps, midnight = choice.when.isTomorrow ? at(0, day: 13) : at(0)
                let first: Double = switch choice.when { case .tonight: 17; case .tomorrowFrom(let said): max(8, Double(said) / 60); default: 8 }, open = max(midnight + first * 3600, now + (choice.id == .laterToday ? 45 : 15) * 60), close = midnight + Double(last) * 3600
                // Every time on the half hour with room for ten minutes there and back.
                let good = (0..<48).map { midnight + Double($0) * 1800 }.filter { $0 >= open && $0 + 2400 <= close && isFree($0, 40) }
                if choice.isFull { full += 1; #expect(good.isEmpty, "\(context): \(good)"); continue }
                if gaps.count > 1 { split += 1 }
                for then in good { #expect(gaps.contains { $0.contains(then) }, "\(context): \(then) isn't in \(gaps)") }
                for gap in gaps {
                    for then in stride(from: gap.lowerBound, through: gap.upperBound, by: 300) { #expect(isFree(then, 26) && then >= open && then + 1560 <= close, "\(context): \(then) is no time to go") }
                    #expect(isFree(gap.lowerBound, 40), "\(context): \(gap)")
                }
                // And it keeps its word: with something that's always there, that's what comes up, in one of the gaps.
                s.look(for: .want(grotto, choice.when), lifting: choice.lift, now: now, calendar: cal); await s.finish(Around(town: town, sky: clear(from: at(0), hours: 156), busy: busy, now: now)); picked += 1
                #expect(s.current.map { o in o.over == nil && isFree(o.leave, 38) && gaps.contains { $0.contains(o.leave) } } == true, "\(context): \(s.phase)")
            }
        }
        #expect(full > 5 && split > 10 && busyNow > 5 && picked > 60, "\(full), \(split), \(busyNow), \(picked)")
    }
    /// Their word is over their calendar. What they've picked knowingly isn't news afterwards, and the next look keeps to the calendar again.
    @Test func aFullDayCanBePicked() async throws {
        let all = [from(at(0), at(0, day: 13))], there = Around(town: Town([("dumplings", "Lucky Fold", 14)]), busy: all, now: at(9)); var s = somebody()
        await s.ask(.want(dumplings, .laterToday), there); #expect(s.current.map { !cal.isDate($0.leave, inSameDayAs: at(9)) } == true, "nobody said that it's fine")
        for when in [Ask.When.now, .laterToday] {
            let choice = try #require(s.everyTime(at: home, busy: all, now: at(12), calendar: cal).first { $0.when == when }), noon = Around(town: there.town, busy: all, now: at(12)); #expect(choice.isFull)
            s.look(for: .want(dumplings, when), lifting: choice.lift, now: at(12), calendar: cal); await s.finish(noon)
            let o = try #require(s.current); #expect(cal.isDate(o.leave, inSameDayAs: at(9)) && o.over == all && o.miss == nil, "\(s.phase)"); s.yes(now: at(12), calendar: cal); #expect(s.clash(in: all) == nil)
        }
        await s.ask(.want(dumplings, .laterToday), there); #expect(s.current.map { !cal.isDate($0.leave, inSameDayAs: at(9)) && $0.over == nil } == true)
        // Files from before that know of two limits.
        #expect(try JSONDecoder().decode(Lift.self, from: Data(#"{"dark":true,"hours":false}"#.utf8)) == Lift(dark: true))
    }
}
