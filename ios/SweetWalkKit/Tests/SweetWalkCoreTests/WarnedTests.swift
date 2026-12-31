import Foundation
import Testing
@testable import SweetWalkCore

/// "When?" has three answers, and what the weather service warns of is never silent: not on them, and not on a suggestion that comes later because of it.
struct WarnedTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), park = want("a park", .place)
    /// The night it was silent: a warning for the coast from six until noon, and somebody up at nine minutes to three.
    private static let night = at(2, 51, day: 29, month: 12), six = at(6, day: 29, month: 12), noon = at(12, day: 29, month: 12)
    private static func flood(_ from: Date? = six, _ until: Date? = noon, _ severity: String = "Severe") -> Sky.Alert { Sky.Alert(event: "Coastal Flood Warning", severity: severity, from: from, until: until, headline: "COASTAL FLOOD WARNING IN EFFECT FROM 6 AM TO NOON") }
    private static let near = [("dumplings", "Lucky Fold", 14), ("bakery", "Crumb & Sons", 9), ("coffee", "Slow Pour", 8), (query(for: "a park"), "Heron Park", 11)]
    private func around(_ alerts: [Sky.Alert], now: Date, busy: [DateInterval] = [], _ near: [(String, String, Int)] = near, change: (inout Sky.Hour) -> Void = { _ in }) -> Around {
        Around(town: Town(near), sky: clear(from: cal.startOfDay(for: now), hours: 156, change: change, alerts: alerts), busy: busy, now: now)
    }
    private func about(_ s: Stall, now: Date) -> String? { line(s, now: now)?.plain }

    // MARK: Three answers

    /// Whatever the hour is, whatever they have on and wherever they are: right now, and tomorrow. Between them is later today, for as long as there's a walk in what's left of it.
    @Test func thereAreThreeAnswersAndNoOther() {
        var rest: Set<Ask.When?> = []
        for month in [5, 12] { for hour in 0..<24 { for busy in [[], [DateInterval(start: at(0, month: month), end: at(20, month: month))], [DateInterval(start: at(0, month: month), end: at(0, day: 25, month: month))]] { for place in [nil, home] {
            let now = at(hour, 20, month: month), s = somebody(now: now), all = s.choices(at: place, busy: busy, now: now, calendar: cal), names = all.map { words.name($0.id) }
            #expect((names == ["Right now", "Tomorrow"] || names == ["Right now", "Later today", "Tomorrow"]) && all.last?.when == .tomorrowFrom(480) && all.last?.earliest != nil, "\(now): \(all.map(\.when))")
            rest.insert(s.restOfToday(at: place, busy: busy, now: now, calendar: cal)?.when)
        } } } }
        #expect(rest == [.laterToday, .tonight, nil])
    }
    /// What isn't on the page is still there for "Another time", and in what older versions saved.
    @Test func todayIsStillThereWhereItWas() async throws {
        let there = around([], now: at(9)); var s = somebody([dumplings, bread], now: there.now); await s.ask(.minutes(25, .now), there)
        s.better(.badTime, now: there.now, calendar: cal); #expect(s.ask == .minutes(25, .laterToday)); await s.finish(there); let o = try #require(s.current)
        #expect(cal.isDate(o.leave, inSameDayAs: there.now) && !o.goesNow && words.title(of: s) == "Up to 25 minutes, later today")
        for when in [Ask.When.laterToday, .tonight] { s.look(for: .minutes(25, when), now: there.now, calendar: cal); #expect(try s.reopened().ask == .minutes(25, when)) }
    }

    // MARK: On the answers

    private func cards(_ alerts: [Sky.Alert], now: Date, from earliest: Int? = nil, busy: [DateInterval] = [], change: (inout Sky.Hour) -> Void = { _ in }) -> [Words.Meaning] {
        let s = somebody(now: now), sky = clear(from: cal.startOfDay(for: now), hours: 96, change: change, alerts: alerts)
        return s.everyTime(at: home, busy: busy, from: earliest, now: now, calendar: cal).filter { $0.when == .now || $0.when.isTomorrow }.map { words.meaning($0, sky, s.rules.comfort, longest: 25, now: now) }
    }
    /// Over the first half of that time, over the second and over all of it. It only spoke of one that's there all the time, so most of them were silent.
    @Test func aWarningIsOnTheAnswerItTouches() {
        let now = at(10), first = Self.flood(at(6, day: 13), at(12, day: 13)), second = Self.flood(at(14, day: 13), at(18, day: 13)), all = Self.flood(at(20), at(6, day: 14)), night = Self.flood(at(20, day: 13), at(23, day: 13))
        func says(_ alert: Sky.Alert) -> [String?] { cards([alert], now: now).map { $0.warning?.plain } }
        #expect(says(first) == [nil, "Coastal flood warning until 12 PM"] && says(second) == [nil, "Coastal flood warning from 2 PM"], "\(says(first)), \(says(second))")
        #expect(says(all) == [nil, "Coastal flood warning until Thursday at 6 AM"] && says(night) == [nil, nil] && says(Self.flood(nil, nil)) == Array(repeating: "Coastal flood warning in effect", count: 2), "\(says(all)), \(says(night)), \(says(Self.flood(nil, nil)))")
        // Today's is on "Right now", for as long as the longest walk they may get, and not on tomorrow.
        #expect(says(Self.flood(at(6), at(12))) == ["Coastal flood warning until 12 PM", nil] && says(Self.flood(at(11), at(15))) == ["Coastal flood warning from 11 AM", nil] && says(Self.flood(at(11, 30), at(15))) == [nil, nil])
        #expect(says(Self.flood(at(6), at(0, day: 13))) == ["Coastal flood warning until midnight", nil] && says(Self.flood(at(6), at(9, day: 13))) == ["Coastal flood warning until tomorrow at 9 AM", "Coastal flood warning until 9 AM"])
        // What the service calls minor is news, and no reason to wait.
        #expect(cards([Self.flood(at(6), at(12), "Minor")], now: now).allSatisfy { $0.warning == nil })
    }
    /// It comes before when they'd leave and before the rain, for whoever sees it and for whoever hears it.
    @Test func theWarningComesFirst() throws {
        let wet = cards([Self.flood(at(6), at(12, day: 13))], now: at(10)) { if $0.start >= at(15, day: 13) || $0.start < at(11) { $0.rainPct = 90 } }
        #expect(wet[0].spoken.plain == "Right now. Coastal flood warning until tomorrow at 12 PM. Leave in a minute. Rain until 11." && wet[1].spoken.plain == "Tomorrow. Coastal flood warning until 12 PM. Leave between 8 and 7:30. Rain from 3.", "\(wet.map(\.spoken))")
        #expect(words.spoken(wet[1], from: 9 * 60).plain == "Tomorrow. 9 AM at the earliest. Coastal flood warning until 12 PM. Leave between 8 and 7:30. Rain from 3.")
        let spanish = Tongue.$pretend.withValue(.spanish) { Words(calendar: cal, locale: Locale(identifier: "es_US")).meaning(somebody(now: at(10)).choices(at: home, now: at(10), calendar: cal).last!, clear(hours: 96, alerts: [Self.flood(at(6), at(12, day: 13))]), Comfort(), longest: 25, now: at(10)) }
        #expect(spanish.warning?.plain == "Alerta oficial: Coastal Flood Warning, hasta las 12 p.m." && spanish.spoken.hasPrefix("Mañana. Alerta oficial: "), "\(spanish.spoken)")
        // Hours that go up to 24 need no half of the day.
        let far = Words(calendar: cal, locale: Locale(identifier: "en_GB")), s = somebody(now: at(10))
        #expect(far.meaning(s.choices(at: home, now: at(10), calendar: cal).last!, clear(hours: 96, alerts: [Self.flood(at(6), at(12, day: 13))]), Comfort(), longest: 25, now: at(10)).warning == "Coastal flood warning until 12:00")
    }
    /// Later today has it too, for the hours that are left of it.
    @Test func laterTodayHasItToo() throws {
        let s = somebody(now: at(10)); func says(_ today: Int?) throws -> String? { words.meaning(try #require(s.choices(at: home, today: today, now: at(10), calendar: cal).first { $0.when != .now && !$0.when.isTomorrow }), clear(hours: 96, alerts: [Self.flood(at(6), at(14))]), s.rules.comfort, longest: 25, now: at(10)).warning?.plain }
        #expect(try says(nil) == "Coastal flood warning until 2 PM" && says(15 * 60) == nil)
    }
    /// The slider takes it along. Past the end of it nothing's said any more, and while they're busy it can warn of what it likes.
    @Test func itFollowsTheSlider() {
        let flood = Self.flood(at(6, day: 13), at(12, day: 13)), morning = [DateInterval(start: at(0, day: 13), end: at(12, day: 13))]
        func says(_ earliest: Int?, _ busy: [DateInterval] = []) -> String? { cards([flood], now: at(10), from: earliest, busy: busy)[1].warning?.plain }
        #expect(says(nil) == "Coastal flood warning until 12 PM" && says(11 * 60 + 45) == "Coastal flood warning until 12 PM" && says(12 * 60) == nil && says(nil, morning) == nil)
        // One that comes after they could set off says from when.
        #expect(cards([Self.flood(at(9, day: 13), at(12, day: 13))], now: at(10))[1].warning?.plain == "Coastal flood warning from 9 AM" && cards([Self.flood(at(9, day: 13), at(12, day: 13))], now: at(10), from: 10 * 60)[1].warning?.plain == "Coastal flood warning until 12 PM")
    }
    /// With two of them it's the gravest, and with a yes to one it's still there: that's what is out there, and not a question.
    @Test func theGravestAndAlsoAfterAYes() async {
        let wind = Sky.Alert(event: "Wind Advisory", severity: "Moderate", from: at(6), until: at(18), headline: nil), both = around([wind, Self.flood(at(6), at(12))], now: at(9)); var s = somebody([dumplings], now: at(9))
        #expect(cards([wind, Self.flood(at(6), at(12))], now: at(9))[0].warning?.plain == "Coastal flood warning until 12 PM")
        await s.ask(.want(dumplings, .now), around([wind], now: at(9), [("dumplings", "Lucky Fold", 14)])); s.goAnyway(now: at(9), calendar: cal)
        #expect(words.meaning(s.choices(at: home, now: at(9), calendar: cal)[0], both.sky, s.rules.comfort, longest: 25, now: at(9)).warning?.plain == "Coastal flood warning until 12 PM")
    }

    // MARK: On a suggestion

    /// That night it said "We know of nothing like that open right now. This is the next good time." for noon, and the places open at seven.
    @Test func whatMovesItSaysSo() async throws {
        let there = around([Self.flood()], now: Self.night); var s = somebody([dumplings, bread, want("coffee")], now: there.now); await s.ask(.minutes(25, .now), there)
        let o = try #require(s.current); #expect(o.leave == Self.noon && s.others.allSatisfy { $0.leave >= Self.noon }, "\(o.leave)")
        #expect(about(s, now: there.now) == "Coastal flood warning until 12 PM. This is the next good time." && words.inShort(o) == "The next good time.", "\(about(s, now: there.now) ?? "nothing")")
        let sign = try #require(words.above(o, now: there.now)?.weather); #expect(sign.sign.plain == "Coastal flood warning until 12 PM" && sign.text == "Coastal flood warning in effect from 6 AM to noon" && sign.source == "US weather service" && !sign.isGrave, "\(sign)")
        // It's in what's saved, and the next look without the warning says nothing of it.
        #expect(try s.reopened().current == o)
        await s.ask(.minutes(25, .now), around([], now: there.now)); #expect(s.current!.leave < Self.noon && about(s, now: there.now)?.contains("warning") == false, "\(about(s, now: there.now) ?? "nothing")")
        let spanish = Tongue.$pretend.withValue(.spanish) { Words(calendar: cal, locale: Locale(identifier: "es_US")).above(o, now: there.now)?.about }
        #expect(spanish?.plain == "Alerta oficial: Coastal Flood Warning, hasta las 12 p.m. Esta es la próxima buena hora.", "\(spanish ?? "nothing")")
    }
    /// A walk for the evening that a warning until five has moved, and they look at it again after midnight. By then five is today, and the day has no name. It said "until at 5 AM".
    @Test func afterMidnightTheHourIsEnough() {
        let wind = Sky.Alert(event: "Wind Advisory", severity: "Moderate", from: at(18), until: at(5, day: 13), headline: nil), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US"))
        #expect(words.warns(of: wind, from: at(21), now: at(20)).plain == "Wind advisory until tomorrow at 5 AM" && words.warns(of: wind, from: at(21), now: at(0, 30, day: 13)).plain == "Wind advisory until 5 AM")
        #expect(Tongue.$pretend.withValue(.spanish) { spanish.warns(of: wind, from: at(21), now: at(0, 30, day: 13)) }.plain.contains("hasta las 5"))
    }
    /// Tomorrow from eleven, home by one, with a warning until noon, is noon, and says why. Nobody hears of one that has nothing to do with it.
    @Test func atATimeTheyveSaid() async throws {
        let first = Self.flood(at(6, day: 13), at(12, day: 13)), second = Self.flood(at(14, day: 13), at(18, day: 13)), all = Self.flood(at(20), at(0, day: 14)), ask = Ask.want(dumplings, .tomorrowFrom(11 * 60))
        for (alert, latest, leave, says) in [(first, 13, at(12, day: 13), "Coastal flood warning until 12 PM. This is the next good time."), (second, nil, nil, nil), (all, nil, nil, nil), (Self.flood(at(6), at(12)), nil, nil, nil)] as [(Sky.Alert, Int?, Date?, String?)] {
            let there = around([alert], now: at(9)); var s = somebody([dumplings], now: there.now) { if let latest { $0.rules.latestHour = latest } }; await s.ask(ask, there)
            if alert == all { #expect(s.phase == .closed(.weather(alert.words)) && s.mayGoAnyway && s.goodDays.allSatisfy { $0.leave >= at(0, day: 14) }, "\(s.phase)"); continue }
            let o = try #require(s.current, "\(s.phase)"); #expect(about(s, now: there.now) == says && (leave == nil || o.leave == leave) && o.mayGoAnyway == (says != nil), "\(o.leave): \(about(s, now: there.now) ?? "nothing")")
            #expect(alert != second || o.home <= at(14, day: 13) || o.leave >= at(18, day: 13), "\(o.leave)")
        }
        // Nobody has said when for the one that goes up by itself, so nothing has kept them waiting.
        let there = around([Self.flood(at(6), at(12))], now: at(9)); var s = somebody([dumplings, bread], now: there.now); await s.ask(nil, there); #expect(s.current.map { $0.leave >= at(12) } == true && about(s, now: there.now) == nil)
    }
    /// What's true besides is still said: their hours, or that it's something else. Then their own limit is what one tap lifts, because that's closer to what they asked for.
    @Test func besidesWhatIsTrueAnyway() async throws {
        let there = around([Self.flood(at(8, day: 13), at(12, day: 13))], now: at(20, 17), [("dumplings", "Lucky Fold", 14)]); var s = somebody([dumplings], now: there.now); await s.ask(.want(dumplings, .now), there); let o = try #require(s.current)
        #expect(o.leave == at(12, day: 13) && o.lift == Lift(dark: true, hours: true) && !o.mayGoAnyway, "\(o.leave), \(o.lift.map { "\($0)" } ?? "no limit")")
        #expect(about(s, now: there.now)?.hasPrefix("Coastal flood warning until tomorrow at 12 PM. ") == true || about(s, now: there.now)?.hasPrefix("Coastal flood warning until 12 PM. ") == true, "\(about(s, now: there.now) ?? "nothing")")
        #expect(about(s, now: there.now)?.contains("home after 8") == true, "\(about(s, now: there.now) ?? "nothing")")
        s.lift(o.lift!, now: there.now, calendar: cal); await s.finish(there); #expect(s.current?.goesNow == true && line(s, now: there.now) == nil)
    }

    // MARK: Go anyway

    /// One tap goes over it: the same place, at the time they'd have left without the warning, and it says that they said so.
    @Test func theyGoAnywayAndItIsSooner() async throws {
        let there = around([Self.flood()], now: Self.night); var s = somebody([dumplings, bread, want("coffee")], now: there.now); await s.ask(.minutes(25, .now), there)
        let o = try #require(s.current), taste = s.taste, rules = s.rules; #expect(o.mayGoAnyway)
        s.goAnyway(with: o, now: there.now, calendar: cal); #expect(s.phase == .looking && s.ask == .minutes(25, .now)); s = try s.reopened(); s.wake(now: there.now, calendar: cal)
        await s.finish(there); let sooner = try #require(s.current)
        #expect(sooner.leave < Self.noon && sooner.leave >= Self.six && sooner.outlook?.despite.map(\.words) == [Self.flood().words] && !sooner.mayGoAnyway && words.above(sooner, now: there.now)?.weather?.source == "You said go anyway", "\(sooner.leave)")
        #expect(s.taste == taste && s.rules == rules && sooner.outlook?.mayOrder == false, "it teaches nothing, and nothing's ordered in it")
    }
    @Test func theOneTheyWereLookingAtLeads() async throws {
        // They're home by one, and all of it is as far, so noon is what the warning has left them.
        let there = around([Self.flood(at(6, day: 13), at(12, day: 13))], now: at(9), Self.near.map { ($0.0, $0.1, 14) })
        for want in [dumplings, bread, park] {
            var s = somebody([dumplings, bread, park], now: there.now) { $0.rules.latestHour = 13 }; await s.ask(.want(want, .tomorrowFrom(11 * 60)), there); let o = try #require(s.current); #expect(o.leave >= at(12, day: 13) && o.mayGoAnyway, "\(want.words): \(o.leave)")
            s.goAnyway(with: o, now: there.now, calendar: cal); await s.finish(there)
            #expect(s.current.map { $0.spot.key == o.spot.key && (at(11, day: 13)..<at(12, day: 13)).contains($0.leave) } == true && ([s.current!] + s.others).allSatisfy { $0.leave >= at(11, day: 13) }, "\(want.words): \(s.current?.spot.name ?? "nothing") at \(s.current?.leave ?? at(0))")
        }
    }
    /// What the service calls extreme isn't theirs to judge, on a suggestion as on the board that says stay in.
    @Test func anExtremeOneHasNoGoAnyway() async throws {
        let there = around([Self.flood(Self.six, Self.noon, "Extreme")], now: Self.night); var s = somebody([dumplings, bread], now: there.now); await s.ask(.minutes(25, .now), there); let o = try #require(s.current)
        #expect(o.leave == Self.noon && !o.mayGoAnyway && words.above(o, now: there.now)?.weather?.isGrave == true)
        let was = s; s.goAnyway(with: o, now: there.now, calendar: cal); #expect(s == was)
        // Nor is one that no warning has moved.
        await s.ask(.want(dumplings, .tomorrow), around([], now: there.now)); let other = try #require(s.current), then = s; s.goAnyway(with: other, now: there.now, calendar: cal); #expect(s == then)
    }
}
