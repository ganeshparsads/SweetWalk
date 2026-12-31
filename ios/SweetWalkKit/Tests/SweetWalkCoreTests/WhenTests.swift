import Foundation
import Synchronization
import Testing
@testable import SweetWalkCore

/// "When?" is a step of its own: which times there are to pick from, what each of them says it means, and what comes of picking one.
struct WhenTests {
    let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), park = want("a park", .place), music = want("live music", .place)
    static let near = [("dumplings", "Lucky Fold", 14), ("bakery", "Crumb & Sons", 9), (query(for: "a park"), "Heron Park", 11), (query(for: "live music"), "The Cellar", 13), ("coffee", "Slow Pour", 8)]
    private func around(_ now: Date, sky: Sky? = nil, busy: [DateInterval] = [], _ near: [(String, String, Int)] = near) -> Around {
        Around(town: Town(near), sky: sky ?? clear(from: cal.startOfDay(for: now), hours: 156), busy: busy, now: now)
    }
    /// December, when it gets dark at 4:28.
    private func winter(_ h: Int, _ m: Int = 0, busy: [DateInterval] = [], _ near: [(String, String, Int)] = near) -> Around { around(at(h, m, month: 12), busy: busy, near) }
    private func about(_ s: Stall) -> String { line(s) ?? "nothing" }

    // MARK: The evening on the phone

    /// 20:17, dark since half past four, home by eight, a park and dumplings on the list. The board said "Nothing fits right now. This is the next one.", and neither why nor what to do about it.
    @Test func seventeenPastEight() async throws {
        let there = winter(20, 17); var s = somebody([park, dumplings], now: there.now), rules = s.rules
        #expect(!rules.afterDark && rules.latestHour == 20, "that's how everybody starts")
        for ask in [Ask.minutes(25, .now), .want(dumplings, .now)] {
            await s.ask(ask, there); let next = try #require(s.current); #expect(!next.goesNow && next.lift == Lift(dark: true, hours: true))
            #expect(about(s) == (ask.want == nil ? "It's dark out and you'd be home after 8, so nothing fits right now." : "It's dark out and you'd be home after 8, so this is the next good time for dumplings."))
            #expect(words.fine(next.miss) == "After dark and after 8 is fine")
            // One tap for both, and then it's now. Nobody's sent to a park in the dark for it.
            s.lift(next.lift!, now: there.now, calendar: cal); #expect(s.phase == .looking && s.ask == ask); await s.finish(there)
            let o = try #require(s.current); #expect(o.goesNow && o.leave == there.now && o.dark == true && line(s) == nil && ([o] + s.others).allSatisfy { $0.want.words != "a park" }, "\(o.want.words), \(about(s))")
            #expect(s.rules == rules, "it's for this walk, and My kind of walk stays as it was")
            s.goNow(there.sky, busy: [], now: at(20, 18, month: 12), calendar: cal); #expect({ if case .walking = s.phase { true } else { false } }(), "and Let's go goes: \(s.phase)")
            s.changeOfPlan(now: at(20, 19, month: 12))
            // The next question starts from their own limits again.
            await s.ask(ask, there); #expect(s.current?.goesNow == false && s.current?.lift == Lift(dark: true, hours: true))
        }
        rules.afterDark = true
    }
    /// Every pair of their limits at three hours of the day. The board blames what's in the way and nothing else, and one tap is enough.
    @Test(arguments: [(20, 17), (21, 30), (6, 30)]) func everyPairOfLimits(_ h: Int, _ m: Int) async throws {
        let grotto = Want("the Grotto", .place)!, all = [(query(for: "the Grotto"), "The Grotto", 10)] + Self.near
        for month in [5, 12] {
            for (afterDark, first, last) in [(false, 8, 20), (true, 8, 20), (false, 6, 23), (true, 6, 23), (false, 6, 20), (true, 6, 20), (false, 8, 23), (true, 8, 23)] {
                let there = around(at(h, m, month: month), all), light = Daylight.on(there.now, latitude: home.latitude, longitude: home.longitude, calendar: cal)!
                var s = somebody([grotto, dumplings], now: there.now) { $0.rules.afterDark = afterDark; $0.rules.earliestHour = first; $0.rules.latestHour = last }
                await s.ask(.want(grotto, .now), there)
                let o = try #require(s.current), back = there.now + 40 * 60
                let isDark = !afterDark && (there.now < light.start || back > light.end), isEarly = h < first, isLate = back > cal.date(bySettingHour: last, minute: 0, second: 0, of: there.now)!
                let own = Lift(dark: isDark, hours: isEarly || isLate), context = "\(h):\(m) in month \(month), after dark \(afterDark), \(first) to \(last): \(about(s))"
                if own == Lift() { #expect(o.goesNow && line(s) == nil && o.lift == nil, "\(context)"); continue }
                #expect(!o.goesNow && o.lift == own, "\(context)")
                #expect(about(s).contains("dark") == isDark && about(s).contains("after \(last > 12 ? last - 12 : last)") == isLate && about(s).contains("It isn't 8 yet") == (isEarly && !isDark), "\(context)")
                #expect(about(s).hasSuffix(", so this is the next good time for that."), "\(context)")
                s.lift(own, now: there.now, calendar: cal); await s.finish(there); #expect(s.current?.goesNow == true && line(s) == nil, "\(context)")
            }
        }
    }
    /// The dark and the late hour are theirs. The weather, their calendar and an hour nobody serves dumplings at are not, and no button makes them go away.
    @Test func onlyTheirOwnLimitsAreLifted() async throws {
        // Something in their calendar.
        let full = winter(20, 17, busy: [DateInterval(start: at(20, 30, month: 12), end: at(23, month: 12))]); var s = somebody([dumplings], now: full.now); await s.ask(.want(dumplings, .now), full)
        #expect(s.current?.lift == nil && about(s) == "You're busy at 8:30, so this is the next good time for dumplings.")
        // Too late for it, whatever they think of the dark. Every door is shut by then, and says so.
        let late = winter(21, 30); s = somebody([dumplings], now: late.now); await s.ask(.want(dumplings, .now), late)
        #expect(s.current?.lift == nil && about(s) == "For dumplings, everything near you is shut right now. This is the next good time.")
        #expect(s.current.map { !$0.goesNow && $0.want == dumplings && $0.leave > late.now } == true)
        let early = around(at(9)); s = somebody([dumplings], now: early.now); await s.ask(.want(dumplings, .now), early)
        #expect(s.current?.lift == nil && about(s).hasPrefix("For dumplings, everything near you is shut right now."))
        // The bar is open all day, and it's no hour for a band. They named it and there's an hour for it, so nobody asks about anything else.
        let music = want("live music", .place), noon = Around(town: Town([(music.lookup.query, "The Cellar", 9), ("park", "Heron Park", 9)]), now: at(12), helper: Helper(["The Cellar": open("9-23")])); s = somebody([music], now: at(12)) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }; await s.ask(.want(music, .now), noon)
        #expect(about(s) == "Before 4 is early for live music, so this is the next good time." && s.current.map { $0.arrive >= at(16) } == true); #expect(noon.town.questions.allSatisfy { $0.first?.isLetter != true || $0.hasPrefix(music.lookup.query) }, "\(noon.town.questions)")
        // Nothing to see there in the dark.
        let dark = winter(18); s = somebody([park], now: dark.now) { $0.rules.afterDark = true }; await s.ask(.want(park, .now), dark)
        #expect(s.current?.lift == nil && about(s) == "It's too dark out, so this is the next good time for a park.")
        // There's no button to say it, so the front does.
        #expect(s.current.flatMap(words.inShort) == "It's too dark out." && Tongue.$pretend.withValue(.spanish) { s.current.flatMap(Words(calendar: cal, locale: Locale(identifier: "es_US")).inShort) } == "Ya está muy oscuro.")
        // Rain has the last word over a lifted evening, too.
        let wet = around(at(20, 17, month: 12), sky: clear(from: at(0, month: 12), hours: 156) { $0.rainPct = 90 }); s = somebody([dumplings], now: wet.now); await s.ask(.want(dumplings, .now), wet)
        #expect(s.reasonToStay?.isRain == true && s.current == nil, "\(s.phase)")
        let dry = winter(20, 17); await s.ask(.want(dumplings, .now), dry); s.lift(try #require(s.current?.lift), now: dry.now, calendar: cal); await s.finish(wet)
        #expect(s.reasonToStay?.isRain == true && s.current == nil, "it was dry when they lifted them: \(s.phase)")
    }
    /// Six in the evening in December, dark and wet, and the noodle place is open until ten to nine. The board said "The next good time." for tomorrow at ten, and neither why nor how to go all the same.
    @Test func theDarkAndTheWeatherTogether() async throws {
        let noodles = want("noodles"), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US"))
        func wet(_ h: Int, _ m: Int = 0, for hours: Double = 14, shuts: String = "20:50", busy: [DateInterval] = [], alerts: [Sky.Alert] = []) -> Around {
            let now = at(h, m, month: 12), sky = clear(from: at(0, month: 12), hours: 156, change: { if $0.start < at(18, month: 12) + hours * 3600 { $0.rainPct = 90 } }, alerts: alerts)
            return Around(town: Town([("noodles", "Lucky Fold", 14), (query(for: "a park"), "Heron Park", 11)]), sky: sky, busy: busy, now: now, helper: Helper(["Lucky Fold": open("10-\(shuts)", from: "2026-12-12")]))
        }
        // Until tomorrow morning, and all week. What's in the way is the dark, their hours or both, and it's said with the rain.
        for (h, m, hours, afterDark, says, dice) in [(18, 0, 14, false, "It's dark out.", "Ya es de noche."), (18, 0, 150, false, "It's dark out.", "Ya es de noche."), (16, 0, 16, false, "It gets dark at 4:28.", "Oscurece a las 4:28."),
                                                     (20, 5, 14, true, "You'd be home after 8.", "Llegarías a casa después de las 8."), (20, 5, 14, false, "It's dark out and you'd be home after 8.", "Ya es de noche y llegarías a casa después de las 8.")] as [(Int, Int, Double, Bool, String, String)] {
            let there = wet(h, m, for: hours); var s = somebody([noodles, park], now: there.now) { $0.rules.afterDark = afterDark }; let rules = s.rules; await s.ask(.want(noodles, .now), there)
            #expect(s.reasonToStay?.isRain == true && words.besidesTheWeather(s)?.plain == says && s.mayGoAnyway, "\(says) \(s.phase)"); #expect(Tongue.$pretend.withValue(.spanish) { spanish.besidesTheWeather(s)?.plain } == dice)
            #expect(s.goodDays.isEmpty == (hours == 150) && s.goodDays.allSatisfy { $0.leave >= at(10, day: 13, month: 12) && (afterDark || $0.dark == false) && $0.miss == nil }, "tomorrow is still the better time: \(s.goodDays.map(\.leave))")
            // One tap for all of it, also after the app was closed.
            s = try s.reopened(); s.goAnyway(now: there.now, calendar: cal); await s.finish(there)
            let o = try #require(s.current, "\(s.phase)"); #expect(o.goesNow && o.want == noodles && o.miss == nil && words.above(o)?.weather == .init(sign: "Rain is likely", text: "Rain is likely", source: "You said go anyway"), "\(says) \(o.leave)")
            s.goNow(there.sky, busy: [], now: there.now + 60, calendar: cal); #expect({ if case .walking = s.phase { true } else { false } }() && s.rules == rules, "and it's for this walk: \(s.phase)")
            // The rain is answered for today, as always, and the next question starts from their own limits again. Where it's wet all week that's still both, and one tap.
            s.changeOfPlan(now: there.now + 120); await s.ask(.want(noodles, .now), there); #expect(s.current?.goesNow != true && (s.current?.lift != nil) == (hours != 150) && (words.besidesTheWeather(s) == says) == (hours == 150), "\(says) \(s.phase)")
            if hours == 150 { s.goAnyway(now: there.now, calendar: cal); await s.finish(there); #expect(s.current?.goesNow == true, "\(s.phase)") }
        }
        // For tonight as well, and for whoever leaves it to the app what for.
        for (ask, says) in [(Ask.want(noodles, .tonight), "You'd be home after dark."), (.minutes(25, .now), "It's dark out.")] {
            let there = wet(18); var s = somebody([noodles], now: there.now); await s.ask(ask, there); #expect(words.besidesTheWeather(s) == says && s.mayGoAnyway, "\(s.phase)")
            s.goAnyway(now: there.now, calendar: cal); await s.finish(there); #expect(s.current.map { cal.isDate($0.leave, inSameDayAs: there.now) && $0.dark == true } == true, "\(s.phase)")
        }
        // What the service calls extreme isn't theirs to judge, in the dark either.
        let storm = wet(18, alerts: [Sky.Alert(event: "Tornado Warning", severity: "Extreme", until: at(23, month: 12), headline: nil)]); var s = somebody([noodles], now: storm.now); await s.ask(.want(noodles, .now), storm); #expect(s.reasonToStay?.isFinal == true && !s.mayGoAnyway)
        // Shut, busy, too dark for a park, or nothing they've asked for: that's what it says, and there's nothing to go over.
        for (there, ask, says) in [(wet(18, shuts: "15"), Ask.want(noodles, .now), "For noodles, everything near you is shut right now. This is the next good time."), (wet(18, busy: [DateInterval(start: at(17, month: 12), end: at(20, month: 12))]), .want(noodles, .now), "You're busy until 8:00, so this is the next good time for noodles."),
                                   (wet(18), .want(park, .now), "It's too dark out, so this is the next good time for a park."), (wet(18), nil, nil)] as [(Around, Ask?, String?)] {
            s = somebody([noodles, park], now: there.now); await s.ask(ask, there); let o = try #require(s.current, "\(s.phase)"); #expect(line(s)?.plain == says && o.lift == nil && !o.mayGoAnyway && !s.mayGoAnyway && o.dark == false && !o.goesNow, "\(line(s) ?? "nothing")")
        }
    }
    /// The same from the sliders. What's said there is the earliest they'd leave, and that holds under STAY IN and after "Go anyway" too, today as well as tomorrow.
    @Test(arguments: [(false, nil, "You'd be home after dark."), (false, 17 * 60, nil), (true, 15 * 60 + 45, "You'd be home after dark."), (true, 17 * 60, nil)] as [(Bool, Int?, String?)]) func theDarkAndTheWeatherFromTheSliders(_ isTomorrow: Bool, _ first: Int?, _ says: String?) async throws {
        // Light until 4:28, and rain for two days. From a quarter to four a short walk is home by then, and one for these noodles isn't.
        let noodles = want("noodles"), now = at(14, 50, month: 12), sky = clear(from: at(0, month: 12), hours: 156, change: { if $0.start < at(0, day: 14, month: 12) { $0.rainPct = 90 } })
        let there = Around(town: Town([("noodles", "Lucky Fold", 22)]), sky: sky, now: now, helper: Helper(["Lucky Fold": open("10-20:50", from: "2026-12-12")])); var s = somebody([noodles], now: now)
        let choice = try #require(s.choices(at: home, from: first, today: first, now: now, calendar: cal).first { $0.when != .now && $0.when.isTomorrow == isTomorrow }), said = try #require(choice.when.earliest)
        #expect(said == first ?? 15 * 60 + 45 && (choice.lift == Lift(dark: true)) == (says == nil), "what's after dark says so before it's picked: \(choice)")
        let from = try #require(cal.date(bySettingHour: said / 60, minute: said % 60, second: 0, of: isTomorrow ? at(0, day: 13, month: 12) : at(0, month: 12)))
        s.look(for: .want(noodles, choice.when), lifting: choice.lift, now: now, calendar: cal); await s.finish(there)
        #expect(s.reasonToStay?.isRain == true && words.besidesTheWeather(s)?.plain == says && s.mayGoAnyway && s.goodDays.allSatisfy { $0.leave >= from }, "\(s.phase)")
        s = try s.reopened(); s.goAnyway(now: now, calendar: cal); await s.finish(there)
        #expect(s.current.map { $0.leave >= from && cal.isDate($0.leave, inSameDayAs: from) && $0.dark == true && $0.miss == nil } == true && s.others.allSatisfy { $0.leave >= from }, "\(from): \(s.phase)")
    }
    /// Before sunrise it's the other end of the day that's in the way, and nobody calls that after dark. In Anchorage a morning in January is dark until ten.
    @Test func beforeSunriseIsntAfterDark() async throws {
        let grotto = Want("the Grotto", .place)!, shops = [(query(for: "the Grotto"), "The Grotto", 10)], early: (inout Stall) -> Void = { $0.rules.earliestHour = 6 }
        let now = winter(6, 30, shops); var s = somebody([grotto], now: now.now, early); await s.ask(.want(grotto, .now), now)
        #expect(about(s) == "It's still dark out, so this is the next good time for that." && words.fine(s.current?.miss) == "In the dark is fine" && s.current?.lift == Lift(dark: true))
        Tongue.$pretend.withValue(.spanish) { #expect(Words(calendar: cal, locale: Locale(identifier: "es_US")).above(s.current!)?.about?.hasPrefix("Todavía es de noche, ") == true) }
        s.lift(Lift(dark: true), now: now.now, calendar: cal); await s.finish(now); #expect(s.current.map { $0.goesNow && $0.isBeforeSunrise == true && $0.dark == false } == true)
        // Tomorrow morning they're free until half past seven, and the sun comes up at a quarter past.
        let busy = [DateInterval(start: at(7, 30, day: 13, month: 12), end: at(13, day: 13, month: 12))], morning = winter(18, busy: busy, shops); s = somebody([grotto], now: morning.now, early); await s.ask(.want(grotto, .tomorrowMorning), morning)
        #expect(about(s) == "You'd be out in the dark. This is the next one." && words.fine(s.current?.miss) == "In the dark is fine", "\(s.phase)")
        s.lift(Lift(dark: true), now: morning.now, calendar: cal); await s.finish(morning); #expect(s.current.map { $0.leave < at(7, 15, day: 13, month: 12) && $0.isBeforeSunrise == true && line(s) == nil } == true)
        // With the whole day free but for the light, it's the evening that's in the way.
        let day = winter(18, busy: [DateInterval(start: at(7, 30, day: 13, month: 12), end: at(17, day: 13, month: 12))], shops); s = somebody([grotto], now: day.now, early); await s.ask(.want(grotto, .tomorrow), day); #expect(about(s) == "You'd be home after dark. This is the next one.")
    }
    /// The one they get for tonight keeps to the hours they're out, and says when that's all that was in the way.
    @Test func tonightIsTheirWordToo() async throws {
        let there = winter(17, 10); var s = somebody([dumplings], now: there.now); await s.ask(.want(dumplings, .tonight), there)
        #expect(s.current?.lift == Lift(dark: true) && about(s) == "You'd be home after dark. This is the next one." && words.fine(s.current?.miss) == "After dark is fine")
        s.lift(Lift(dark: true), now: there.now, calendar: cal); await s.finish(there); #expect(s.current.map { $0.leave >= at(17, 25, month: 12) && $0.home <= at(20, month: 12) } == true && line(s) == nil)
        // Dumplings twenty minutes away: with their hours it's too late for them from 7 on.
        let far = winter(19, 5, [("dumplings", "Lucky Fold", 22)]); s = somebody([dumplings], now: far.now); await s.ask(.want(dumplings, .tonight), far)
        #expect(s.current?.lift == Lift(dark: true, hours: true) && about(s) == "You'd be home after dark and after 8. This is the next one.")
        s.lift(Lift(dark: true, hours: true), now: far.now, calendar: cal); await s.finish(far); #expect(s.current.map { (at(19, 30, month: 12)..<at(20, month: 12)).contains($0.leave) && $0.home > at(20, month: 12) } == true, "\(about(s))")
        // Whoever picks what says "After dark" has said it's fine.
        let choice = try #require(s.choices(at: home, now: there.now, calendar: cal).first { $0.id == .laterToday }); #expect(choice.lift == Lift(dark: true))
        s.look(for: .want(dumplings, .tonight), lifting: choice.lift, now: there.now, calendar: cal); await s.finish(there); #expect(s.current?.dark == true && line(s) == nil)
    }
    /// With their hours there's never a time for it at all, so there's nothing to put up. The board still says which of them it is, and lifts both at once.
    @Test func nothingFitsAndWhy() async throws {
        let there = winter(21, 17, [(query(for: "live music"), "Small Hours", 12)]); var s = somebody([music], now: there.now)
        await s.ask(.want(music, .now), there); #expect(s.phase == .closed(.time) && s.nothingFits?.lifts == Lift(dark: true, hours: true), "\(s.phase), \(String(describing: s.nothingFits))")
        #expect(words.nothingFits(s) == "It's dark out and you'd be home after 8, so nothing fits right now." && words.fine(s.nothingFits) == "After dark and after 8 is fine")
        Tongue.$pretend.withValue(.spanish) { #expect(words.nothingFits(s) == "Ya es de noche y llegarías a casa después de las 8, así que ahora mismo no encaja nada.") }
        var kept = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(kept.nothingFits == s.nothingFits, "and still does when the app is opened again")
        kept.lift(Lift(dark: true, hours: true), now: there.now, calendar: cal); await kept.finish(there); #expect(kept.current?.goesNow == true && kept.nothingFits == nil)
        // The evening is still ahead, so for tonight it's only the dark.
        let five = winter(17, 10, [(query(for: "live music"), "Small Hours", 12)]); await s.ask(.want(music, .tonight), five); #expect(s.nothingFits?.lifts == Lift(dark: true) && words.nothingFits(s) == "You'd be home after dark, so nothing fits tonight.", "\(s.phase)")
        // Nobody says it's their limits when it's their calendar.
        let full = Around(town: there.town, sky: there.sky, busy: [DateInterval(start: at(0, month: 12), end: at(0, day: 25, month: 12))], now: there.now); await s.ask(.want(music, .now), full)
        #expect(s.phase == .closed(.time) && s.nothingFits == nil && words.nothingFits(s) == "Nothing fits right now and gets you home before dark.")
    }
    /// What the app puts up by itself never blames their hours: nobody asked it for that.
    @Test func whatComesByItselfKeepsToTheirHours() async throws {
        let there = winter(20, 17); var s = somebody([dumplings], now: there.now); await s.ask(nil, there); #expect(s.current.map { $0.lift?.hours != true && !$0.goesNow } == true)
        // And a lift doesn't stay for it either.
        await s.ask(.want(dumplings, .now), there); s.lift(Lift(dark: true, hours: true), now: there.now, calendar: cal); await s.finish(there); #expect(s.current?.goesNow == true)
        s.leave(now: there.now); await s.ask(nil, there); #expect(s.current.map { !$0.goesNow && $0.dark == false } == true)
    }

    // MARK: What there is to pick from

    /// Twenty-four hours, every last hour there is, with and without the dark, on foot and by bike. Nothing's offered that the clock alone makes impossible, and nothing's missing that it doesn't.
    @Test func everyHourOfTheDay() async throws {
        let grotto = Want("the Grotto", .place)!, shops: [Town.Shop] = [.init(search: query(for: "the Grotto"), name: "The Grotto", minutes: 9), .init(search: query(for: "the Grotto"), name: "The Grotto by bike", minutes: 9, way: .bike)]
        var tried = 0
        for month in [5, 12] { for hour in 0..<24 { for minute in [0, 40] { for last in [18, 20, 23] { for afterDark in [false, true] { for pay in [Pay.foot, .bike] {
            let now = at(hour, minute, month: month); var s = somebody([grotto], now: now) { $0.rules.latestHour = last; $0.rules.afterDark = afterDark; $0.rules.pay = pay }
            let choices = s.choices(at: home, now: now, calendar: cal), context = "\(hour):\(minute) in month \(month), home by \(last), after dark \(afterDark), \(pay)"
            #expect(choices.first?.when == .now && choices.last?.when == .tomorrowFrom(480) && choices.count <= 3 && s.choices(now: now, calendar: cal).map(\.when) == choices.map(\.when), "\(context)")
            // By the clock: a quarter of an hour to get ready, from when it starts, on the quarter, and home from ten minutes away.
            let open = max(at(8, month: month), now + 45 * 60)
            let first = (0..<96).map { at(0, month: month) + Double($0) * 900 }.first { $0 >= open }, fits = first.map { $0 + 2400 <= at(last, month: month) } ?? false
            #expect((choices.count == 3 ? choices[1].when : nil) == (fits ? first.map { .todayFrom(cal.minutes(of: $0)) } : nil), "\(context): \(choices.map(\.when))")
            guard choices.count == 3, minute == 40, last != 18 else { continue }
            // And it isn't a no: with something that's always there, that's what comes up, at one of the times it said.
            tried += 1; let choice = choices[1], there = Around(town: Town(shops), sky: clear(from: at(0, month: month), hours: 156), now: now)
            s.look(for: .want(grotto, choice.when), lifting: choice.lift, now: now, calendar: cal); await s.finish(there)
            #expect(s.current.map { choice.leave!.contains($0.leave) } == true && line(s) == nil, "\(context): \(about(s))")
        } } } } } }
        #expect(tried > 40)
    }
    /// One place says which there are and what they're called, in both languages.
    @Test func whatTheyAreCalled() {
        let s = somebody()
        for (tongue, names) in [(Tongue.english, ["Right now", "Later today", "Tomorrow", "Right now", "Later today", "Tomorrow", "Right now", "Tomorrow"]), (.spanish, ["Ahora mismo", "Más tarde hoy", "Mañana", "Ahora mismo", "Más tarde hoy", "Mañana", "Ahora mismo", "Mañana"])] {
            Tongue.$pretend.withValue(tongue) { #expect([at(14, 59), at(15), at(19, 31)].flatMap { s.choices(at: home, now: $0, calendar: cal).map { words.name($0.id) } } == names) }
        }
    }

    // MARK: Tomorrow, and the earliest

    private func tomorrow(_ busy: [DateInterval] = [], from earliest: Int? = nil, month: Int = 5, at place: Dot? = home, _ change: (inout Stall) -> Void = { _ in }) -> Choice {
        let all = somebody(now: at(15, 20, month: month), change).choices(at: place, busy: busy, from: earliest, now: at(15, 20, month: month), calendar: cal).filter(\.when.isTomorrow); #expect(all.count == 1, "\(all.map(\.when))"); return all[0]
    }
    private func taken(_ h: Int, _ until: Int, month: Int = 5) -> [DateInterval] { [DateInterval(start: at(h, day: 13, month: month), end: at(until, day: 13, month: month))] }
    /// It's one time to pick from. It begins where their day does, or at the first gap in it, and goes on until the last short walk that gets them home, a quarter of an hour at a time.
    @Test func tomorrowBeginsWhereTheirDayDoes() {
        func begins(_ busy: [DateInterval] = [], _ change: (inout Stall) -> Void = { _ in }) -> [Int] { let it = tomorrow(busy, change); return [it.when.earliest ?? -1, it.earliest?.lowerBound ?? -1, it.earliest?.upperBound ?? -1] }
        #expect(begins() == [480, 480, 1155], "home by eight, so forty minutes there and back begin at a quarter past seven")
        #expect(begins(taken(7, 10)) == [600, 600, 1155] && begins(taken(13, 18)) == [480, 480, 1155] && begins(taken(7, 9) + taken(9, 14)) == [840, 840, 1155], "their calendar is busy until then")
        for afterDark in [false, true] { #expect(begins { $0.rules.afterDark = afterDark; $0.rules.out = 6 * 60 + 45...22 * 60 } == [405, 405, 1275]) }
        #expect(begins { $0.rules.parts = [.evening] } == [1020, 1020, 1155] && begins { $0.rules.parts = [.morning] } == [480, 480, 705])
        // With nothing to move there's nothing to move it with.
        #expect(tomorrow { $0.rules.out = 8 * 60...8 * 60 + 45 }.earliest == nil && tomorrow { $0.rules.out = 8 * 60...8 * 60 + 45 }.when == .tomorrowFrom(480))
        // A day without a gap begins as if it were free, and says that it isn't.
        let full = tomorrow(taken(0, 24)); #expect(full.isFull && full.when == .tomorrowFrom(480) && full.earliest == 480...1155)
    }
    /// "Another time" goes on to what's left of today, and that's tonight from three on. An evening that's over isn't one of them.
    @Test func whatsLeftOfTodayIsTonightFromThreeOn() {
        let s = somebody(); #expect([at(14, 59), at(15), at(19, 31)].map { s.restOfToday(at: home, now: $0, calendar: cal)?.when } == [.laterToday, .tonight, nil])
    }
    /// They read for half an hour, and by then today begins later than the time they pick. It's still that one, with what it said about the dark.
    @Test func theClockGoesOnWhileTheyRead() throws {
        let s = somebody(now: at(15, 20, month: 12)); func later(_ now: Date) throws -> Choice { try #require(s.choices(at: home, today: 16 * 60 + 30, now: now, calendar: cal).first { $0.isPicked(by: .todayFrom(16 * 60 + 30)) }) }
        let read = try later(at(15, 20, month: 12)), looked = try later(at(15, 50, month: 12)); #expect(read.when == .todayFrom(16 * 60 + 30) && looked.when == .todayFrom(16 * 60 + 45) && read.lift == Lift(dark: true) && looked.lift == read.lift, "\(read), \(looked)")
        #expect(!looked.isPicked(by: nil) && !looked.isPicked(by: .now) && !looked.isPicked(by: .tomorrowFrom(16 * 60 + 45)))
    }
    /// Back finds the slider they went looking with, and only that one is open.
    @Test func whatTheyWentLookingWithIsOpenAgain() {
        var it = Earliest(); #expect(it.open == nil && it.today == nil && it.tomorrow == nil)
        it.takes(.todayFrom(840)); #expect(it.open == .laterToday && it.today == 840 && it.tomorrow == nil)
        it.takes(.tomorrowFrom(600)); #expect(it.open == .tomorrow && it.today == 840 && it.tomorrow == 600)
        it.takes(.laterToday); #expect(it.open == .laterToday && it.today == 840); it.takes(.tomorrow); #expect(it.open == .tomorrow && it.tomorrow == 600); it.takes(.now); #expect(it.open == nil && it.tomorrow == 600)
        it.moves(.todayFrom(0), to: 900); #expect(it.today == 900 && it.tomorrow == 600); it.moves(.tomorrowFrom(0), to: 495); #expect(it.today == 900 && it.tomorrow == 495 && it.open == nil)
    }
    /// What they've said is what it's for, and never outside of what there is. What it means follows.
    @Test func whatItMeansFollowsTheSlider() {
        func says(_ choice: Choice) -> String { words.meaning(choice, nil, Comfort(), longest: 25, now: at(15, 20)).spoken }
        #expect(tomorrow(from: 14 * 60).when == .tomorrowFrom(840) && tomorrow(from: 60).when == .tomorrowFrom(480) && tomorrow(from: 1439).when == .tomorrowFrom(1155) && tomorrow(from: 14 * 60).earliest == 480...1155)
        #expect(says(tomorrow()) == "Tomorrow. Leave between 8 and 7:30." && says(tomorrow(from: 14 * 60)) == "Tomorrow. Leave between 2 and 7:30." && says(tomorrow(from: 1155)) == "Tomorrow. Leave between 7:15 and 7:30.")
        #expect(says(tomorrow(taken(12, 14))) == "Tomorrow. Leave between 8 and 11:15, or between 2 and 7:30." && says(tomorrow(taken(12, 14), from: 11 * 60)) == "Tomorrow. Leave between 11 and 11:15, or between 2 and 7:30." && says(tomorrow(taken(12, 14), from: 12 * 60)) == "Tomorrow. Leave between 2 and 7:30.")
        #expect(says(tomorrow(taken(17, 20), from: 17 * 60)) == "Tomorrow. No gap in your calendar." && tomorrow(taken(17, 20), from: 17 * 60).isFull)
        // In December it's dark by half past four. It begins in the light, and goes on after that for whoever moves it there.
        let day = tomorrow(month: 12), late = tomorrow(from: 17 * 60, month: 12); #expect(day.when == .tomorrowFrom(480) && day.lift == nil && day.earliest == 480...1155 && says(day) == "Tomorrow. Leave between 8 and 4."); #expect(late.lift == Lift(dark: true) && says(late) == "Tomorrow. Leave between 5 and 7:30. After dark.")
        #expect(tomorrow(taken(7, 16, month: 12), month: 12).when == .tomorrowFrom(960) && tomorrow(taken(7, 16, month: 12), month: 12).lift == Lift(dark: true), "all there is left is after dark"); #expect(tomorrow(from: 17 * 60, month: 12, at: nil).lift == nil)
        // The sky is the one from then on.
        let sky = clear(from: at(0), hours: 48) { h in h.tempF = 46; if h.start < at(12, day: 13) { h.rainPct = 90 } }
        #expect([480, 720].map { words.meaning(tomorrow(from: $0), sky, Comfort(), longest: 25, now: at(15, 20)).sky } == ["Rain until 12", "Dry, up to 46°"])
    }
    /// Not before their time: not the first ones, not the others, nor anything else they ask for after that. Whatever's in their calendar, whatever the weather does, and on whichever day it ends up.
    @Test func nothingLeavesBeforeTheirTime() async throws {
        var seen = 0, later = 0
        for first in [480, 600, 14 * 60, 16 * 60 + 30, 1140] { for what in [Ask.What.minutes(25), .want(dumplings), .want(park), .want(music), .want(want("coffee"), within: 10)] { for (i, busy) in [[], taken(9, 15), taken(0, 24), taken(15, 24)].enumerated() { for wet in [false, true] {
            let when = Ask.When.tomorrowFrom(first), then = at(first / 60, first % 60, day: 13), day = at(0, day: 13), rain = clear(from: at(0), hours: 156) { if wet, cal.isDate($0.start, inSameDayAs: day) { $0.rainPct = 90 } }
            let there = around(at(9), sky: rain, busy: busy); var s = somebody([dumplings, park, bread, music], now: there.now) { $0.rules.afterDark = first > 1000 }
            func check(_ step: String) { let up = [s.current].compactMap(\.self) + s.others + s.goodDays; seen += up.count; later += up.count { !cal.isDate($0.leave, inSameDayAs: day) }; #expect(up.allSatisfy { $0.leave >= then && !$0.goesNow }, "\(first), \(what), busy \(i), wet \(wet), \(step): \(up.map(\.leave))") }
            await s.ask(what.at(when), there, seed: UInt64(first + i)); check("first"); #expect(s.ask == what.at(when))
            s.look(for: s.ask, again: true, now: there.now, calendar: cal); await s.finish(there, seed: 7); check("again")
            for reason in [Taste.Reason.notInTheMood, .tooFar, .badTime, .badTime, .gone, .notInTheMood] where s.current != nil { s.better(reason, now: there.now, calendar: cal); #expect(s.ask?.when == when, "\(reason)"); await s.finish(there, seed: 3); check("\(reason)") }
        } } } }
        #expect(seen > 400 && later > 40, "\(seen), \(later)")
    }
    /// With nothing left after their time it's the next day that has something, and it says so. Something earlier takes a tap.
    @Test func whenNothingFitsAfterIt() async throws {
        let there = around(at(9), busy: taken(16, 24)); var s = somebody([dumplings, bread], now: there.now); await s.ask(.minutes(25, .tomorrowFrom(990)), there); let o = try #require(s.current)
        #expect(o.leave >= at(8, day: 14) && about(s) == "Nothing fits tomorrow from 4:30. This is the next one." && words.inShort(o) == "The next good time." && words.title(of: s) == "Up to 25 minutes, tomorrow from 4:30", "\(o.leave): \(about(s))")
        #expect(s.earlier(at: home, busy: there.busy, now: there.now, calendar: cal) == .minutes(25, .tomorrowFrom(480)) && words.earlier == "Earlier tomorrow")
        await s.ask(.minutes(25, .tomorrowFrom(480)), there); #expect(s.current.map { cal.isDate($0.leave, inSameDayAs: at(9, day: 13)) } == true && line(s) == nil && s.earlier(at: home, busy: there.busy, now: there.now, calendar: cal) == nil, "that's the first there is")
        await s.ask(.minutes(25, .laterToday), there); #expect(s.earlier(at: home, now: there.now, calendar: cal) == nil)
        // And with nothing on any day it's a board that says so.
        let full = around(at(9), busy: [DateInterval(start: at(0), end: at(0, day: 25))]); await s.ask(.want(dumplings, .tomorrowFrom(13 * 60)), full); #expect(s.phase == .closed(.time) && words.nothingFits(s) == "Nothing fits tomorrow from 1:00 and gets you home before dark." && s.earlier(at: home, now: at(9), calendar: cal)?.when == .tomorrowFrom(480), "\(s.phase)")
        let maya = want("Maya", .person); s = somebody([dumplings, maya], now: there.now); await s.ask(.want(maya, .tomorrowFrom(990)), there); #expect(about(s) == "No good time to see Maya tomorrow from 4:30. This is the next one.")
    }
    /// "It looks fine" is about the next two hours. Whoever has said when tomorrow isn't sent out now instead.
    @Test func withoutAForecastItIsNotNow() async throws {
        for uncovered in [false, true] {
            var there = around(at(9)); there.sky = nil; there.isCovered = !uncovered; var s = somebody([dumplings, bread], now: there.now); await s.ask(.want(dumplings, .now), there); #expect(s.phase == .closed(.noForecast)); s.looksFine(now: at(9)); await s.finish(there); #expect(s.current?.goesNow == true)
            await s.ask(.want(dumplings, .tomorrowFrom(600)), there); #expect(s.phase == .closed(.noForecast) && s.current == nil, "what they said a moment ago was about now: \(s.phase)")
            #expect(words.nobodyKnows(s) == "There's no forecast for tomorrow from 10:00."); s.looksFine(now: at(9)); #expect(s.phase == .closed(.noForecast))
        }
    }
    /// The day after, what they've asked for tomorrow is for today, and still not before their time. Once that's past it's the next there is.
    @Test func aDayLaterItIsToday() async throws {
        let there = around(at(9)); var s = somebody([dumplings, bread], now: there.now); await s.ask(.minutes(25, .tomorrowFrom(14 * 60)), there); let o = try #require(s.current); #expect(cal.isDate(o.leave, inSameDayAs: at(9, day: 13)))
        #expect(s.instead(.want(bread), now: at(9, day: 13), calendar: cal) == .want(bread, .todayFrom(840)) && s.instead(.want(bread), now: at(20), calendar: cal) == .want(bread, .tomorrowFrom(840)))
        #expect(s.instead(.want(bread), now: at(14, 5, day: 13), calendar: cal)?.when.map { [.laterToday, .now].contains($0) } == true)
        let next = around(at(9, day: 13)); s.better(.notInTheMood, now: next.now, calendar: cal); #expect(s.ask?.when == .todayFrom(840)); await s.finish(next)
        #expect(s.current.map { $0.leave >= at(14, day: 13) } == true && words.title(of: s) == "Something different", "\(s.phase)"); s.look(for: .want(bread, .todayFrom(840)), now: next.now, calendar: cal); #expect(words.title(of: s).hasSuffix(", today from 2:00"))
        await s.finish(next); s.better(.badTime, now: next.now, calendar: cal); #expect(s.ask?.when == .tomorrow, "another time than today's is tomorrow's")
    }
    /// How the time stands in a sentence, on every clock and in both languages.
    @Test func theTimeInASentence() {
        let there = Words(calendar: cal, locale: Locale(identifier: "en_GB")), es = Words(calendar: cal, locale: Locale(identifier: "es_US"))
        #expect([540, 13 * 60, 855].map { words.inWords(.tomorrowFrom($0)) } == ["tomorrow from 9:00", "tomorrow from 1:00", "tomorrow from 2:15"] && there.inWords(.tomorrowFrom(855)) == "tomorrow from 14:15" && words.inWords(.todayFrom(855)) == "today from 2:15")
        #expect(words.earliest(540).time.plain == "9 AM" && words.earliest(855).time.plain == "2:15 PM" && there.earliest(855) == ("14:15", "at the earliest"))
        Tongue.$pretend.withValue(.spanish) { #expect([540, 13 * 60, 795].map { es.inWords(.tomorrowFrom($0)) } == ["mañana desde las 9:00", "mañana desde la 1:00", "mañana desde la 1:15"] && es.inWords(.todayFrom(13 * 60)) == "hoy desde la 1:00" && es.earliest(540).means == "o más tarde") }
    }

    // MARK: The two halves, from before

    private static let halves = [Ask.When.tomorrowMorning, .tomorrowAfternoon]
    /// Whatever they've picked, all that's put up for it is in that half, the others beside it too. And the title says which.
    @Test func aSuggestionStaysInItsHalf() async throws {
        for seed in 0..<12 as Range<UInt64> { for (when, hours) in zip(Self.halves, [8..<12, 12..<20]) { for what in [Ask.What.minutes(25), .want(dumplings), .want(park), .want(want("coffee"))] {
            let there = around(at(9)); var s = somebody([dumplings, park, bread], now: there.now); await s.ask(what.at(when), there, seed: seed); let o = try #require(s.current, "\(what), \(when)")
            #expect(([o] + s.others).allSatisfy { cal.isDate($0.leave, inSameDayAs: at(9, day: 13)) && hours.contains(cal.component(.hour, from: $0.leave)) } && line(s) == nil, "\(what), \(when): \(([o] + s.others).map(\.leave))")
            #expect(words.title(of: s).hasSuffix(", \(words.inWords(when))"), "\(words.title(of: s)) at \(o.leave)")
        } } }
        // That half goes on into the evening, and the title still says what they picked. The yes has the hour.
        let there = around(at(9)); var s = somebody([music], now: there.now) { $0.rules.afterDark = true; $0.rules.latestHour = 23; $0.rules.parts = [.morning, .evening] }; await s.ask(.want(music, .tomorrowAfternoon), there)
        let late = try #require(s.current); #expect(cal.component(.hour, from: late.leave) >= 17 && words.title(of: s) == "Live music, tomorrow afternoon" && words.yes(late, in: s, now: there.now) == "I'll go at \(words.time(late.leave))"); Tongue.$pretend.withValue(.spanish) { #expect(words.title(of: s).hasSuffix(", mañana por la tarde")) }
    }
    /// Whatever they pick is what stands over the cards, at every hour a suggestion can leave, and whichever of them is in front.
    @Test func theTitleSaysWhatTheyPicked() {
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) { for when in [Ask.When.now, .laterToday, .tonight, .tomorrow, .tomorrowMorning, .tomorrowAfternoon, .tomorrowFrom(9 * 60), .todayFrom(9 * 60)] { for hour in 7...21 {
            var s = somebody([dumplings, bread], now: at(9)); s.look(for: .want(dumplings, when), now: at(9), calendar: cal); s.putUp(outing(leave: at(hour, 30, day: when.isTomorrow ? 13 : 12)), now: at(9))
            #expect(words.title(of: s).hasSuffix(", \(when.earliest == nil ? words.name(when).lowercasedFirst : words.inWords(when))"), "\(tongue), \(hour):30: \(words.title(of: s))")
        } } } }
    }
    /// Something came up in the half they've picked. It says so, and the other half of that day comes before any other day.
    @Test func theOtherHalfIsClosest() async throws {
        for (when, busy, hours, said) in [(Ask.When.tomorrowMorning, 7..<12, 12..<20, "Nothing fits tomorrow morning. This is the closest time."), (.tomorrowAfternoon, 12..<21, 8..<12, "Nothing fits tomorrow afternoon. This is the closest time.")] {
            let there = around(at(9), busy: [DateInterval(start: at(busy.lowerBound, day: 13), end: at(busy.upperBound, day: 13))]); var s = somebody([dumplings, bread], now: there.now); await s.ask(.minutes(25, when), there); let o = try #require(s.current)
            #expect(cal.isDate(o.leave, inSameDayAs: at(9, day: 13)) && hours.contains(cal.component(.hour, from: o.leave)) && about(s) == said, "\(o.leave): \(about(s))")
            // With a friend it's about the two of them.
            let maya = want("Maya", .person); s = somebody([dumplings, maya], now: there.now); await s.ask(.want(maya, when), there); #expect(about(s) == "No good time to see Maya \(words.inWords(when)). This is the closest time.")
        }
    }
    /// It's dry tomorrow morning, and wet from noon on when they wanted to go. What's offered then is after that, and never the morning before it. Neither is today to whoever said tomorrow.
    @Test func whatIsBetterComesAfterWhatTheyAskedFor() async throws {
        for (when, wet, from) in [(Ask.When.tomorrowAfternoon, at(12, day: 13)..<at(0, day: 14), at(12, day: 13)), (.tomorrow, at(0, day: 13)..<at(0, day: 14), at(0, day: 13)), (.tonight, at(17)..<at(0, day: 13), at(17))] { for what in [Ask.What.want(dumplings), .minutes(25)] { for seed in 0..<6 as Range<UInt64> {
            var there = around(at(9)); there.sky = clear(from: at(0), hours: 156) { if wet.contains($0.start) { $0.rainPct = 90 } }
            var s = somebody([dumplings, park, bread], now: there.now); await s.ask(what.at(when), there, seed: seed)
            #expect(s.phase == .closed(.weather("Rain is likely")) && !s.goodDays.isEmpty && s.goodDays.allSatisfy { $0.leave > from }, "\(what), \(when): \(s.phase), \(s.goodDays.map(\.leave))")
        } } }
    }
    /// "Another time" after the morning is the afternoon, and after that it's another part of it. It never goes back to what they've just said no to.
    @Test func afterTheMorningComesTheAfternoon() async throws {
        for what in [Ask.What.minutes(25), .want(dumplings)] {
            let there = around(at(9)); var s = somebody([dumplings, bread], now: there.now); await s.ask(what.at(.tomorrowMorning), there); let first = try #require(s.current)
            s.better(.badTime, now: there.now, calendar: cal); #expect(s.ask == what.at(.tomorrowAfternoon)); await s.finish(there); let then = try #require(s.current)
            #expect(cal.isDate(then.leave, inSameDayAs: at(9, day: 13)) && cal.component(.hour, from: then.leave) >= 12 && Note.Part(then.leave, cal) != Note.Part(first.leave, cal) && words.title(of: s).contains(", tomorrow "), "\(what): \(first.leave), then \(then.leave)")
            s.better(.badTime, now: there.now, calendar: cal); #expect(s.ask == what.at(.tomorrowAfternoon)); await s.finish(there); #expect(s.current.map { Note.Part($0.leave, cal) != Note.Part(then.leave, cal) } == true)
        }
        // With nothing left that day but the hours they've just said no to it's another day, and another part of it.
        let there = around(at(9), busy: [DateInterval(start: at(10, 50, day: 13), end: at(23, day: 13))]); var s = somebody([dumplings, bread], now: there.now); await s.ask(.minutes(25, .tomorrowMorning), there); #expect(s.current.map { Note.Part($0.leave, cal) } == .morning)
        s.better(.badTime, now: there.now, calendar: cal); await s.finish(there); #expect(s.current.map { !cal.isDate($0.leave, inSameDayAs: at(9, day: 13)) && Note.Part($0.leave, cal) != .morning } == true && about(s) == "No other time fits tomorrow afternoon. This is the closest time.", "\(s.phase)")
        // Whoever comes to tomorrow by "Another time" hasn't said which half, so it's all of it.
        s = somebody([dumplings, bread], now: at(19, 40)); let late = around(at(19, 40)); await s.ask(.minutes(25, .now), late); s.better(.badTime, now: at(19, 40), calendar: cal); #expect(s.ask == .minutes(25, .tomorrow))
    }
    /// A file from before says "tomorrow", and that's still all of it. The words in a file never change, or it couldn't be opened.
    @Test func filesFromBeforeStillOpen() async throws {
        let all: [Ask.When] = [.soon, .laterToday, .tomorrow, .now, .tonight, .tomorrowMorning, .tomorrowAfternoon, .tomorrowFrom(540), .todayFrom(0)], saved = #"["soon","laterToday","tomorrow","now","tonight","tomorrowMorning","tomorrowAfternoon","tomorrowFrom 540","todayFrom 0"]"#
        #expect(try String(decoding: JSONEncoder().encode(all), as: UTF8.self) == saved && JSONDecoder().decode([Ask.When].self, from: Data(saved.utf8)) == all)
        for wrong in ["", "never", "tomorrowFrom", "tomorrowFrom 1440", "tomorrowFrom -5", "tomorrowFrom nine", "tomorrow 540"] { #expect(throws: DecodingError.self) { try JSONDecoder().decode([Ask.When].self, from: JSONEncoder().encode([wrong])) } }
        let there = around(at(9)); var s = somebody([dumplings, bread], now: there.now); await s.ask(.minutes(25, .tomorrow), there); let file = try JSONEncoder().encode(s), kept = try JSONDecoder().decode(Stall.self, from: file)
        #expect(String(decoding: file, as: UTF8.self).contains(#""tomorrow""#) && kept == s && kept.ask == .minutes(25, .tomorrow) && words.title(of: kept) == "Up to 25 minutes, tomorrow")
        s.look(for: .want(dumplings, .tomorrowAfternoon), now: at(9), calendar: cal); #expect(try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)).ask == .want(dumplings, .tomorrowAfternoon))
        s.look(for: .want(dumplings, .tomorrowFrom(870), within: 20), now: at(9), calendar: cal); #expect(try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) == s && s.ask?.when?.earliest == 870)
    }
    /// Which half it is stays on the phone. A note to the helper has the day and the part of it in the words it has always had, so one that's a few weeks old understands it.
    @Test func theHelperHearsNoNewWords() throws {
        let known = Set(["morning", "midday", "afternoon", "evening"])
        for (when, hour) in zip(Self.halves + [.tomorrowFrom(15 * 60)], [10, 15, 15]) {
            var s = somebody([dumplings, bread], now: at(9)), r = SplitMix(3); s.getHelp(true); s.look(for: .minutes(25, when), now: at(9), calendar: cal)
            let note = try #require(s.askForHelp(.success([(dumplings, 14), (bread, 9)].map { Outing(want: $0, spot: spot("Place \($1)", $1), leave: at(hour, day: 13), hour: clear().hours[hour]) }), now: at(9), calendar: cal, using: &r)), json = String(decoding: try JSONEncoder().encode(note), as: UTF8.self)
            #expect(!json.localizedCaseInsensitiveContains("tomorrow") && known.contains(note.about.part.rawValue), "\(json)")
        }
    }

    // MARK: What each of them says

    private func says(_ now: Date, _ sky: Sky? = nil, at place: Dot? = home, longest: Int = 25, _ change: (inout Stall) -> Void = { _ in }) -> [String] {
        let s = somebody(now: now, change); return s.choices(at: place, now: now, calendar: cal).map { words.meaning($0, sky, s.rules.comfort, longest: longest, now: now).spoken }
    }
    @Test func whatTheyMean() {
        // A day in May, light until past eight.
        #expect(says(at(15, 20)) == ["Right now. Leave in a minute.", "Later today. Leave between 4:15 and 7:30.", "Tomorrow. Leave between 8 and 7:30."])
        #expect(says(at(11, 5)) == ["Right now. Leave in a minute.", "Later today. Leave between 12 and 7:30.", "Tomorrow. Leave between 8 and 7:30."])
        #expect(says(at(18, 10))[1] == "Later today. Leave between 7 and 7:30." && says(at(18, 50)).count == 2, "a quarter to eight is too late for even ten minutes there and back")
        #expect(says(at(18, 50)) { $0.rules.latestHour = 21; $0.rules.afterDark = true }[1] == "Later today. Leave between 7:45 and 8:30.")
        // They only like evenings, so that's when tomorrow starts.
        #expect(says(at(15, 20)) { $0.rules.parts = [.evening] }.last == "Tomorrow. Leave between 5 and 7:30.")
        #expect(says(at(15, 20)) { $0.rules.parts = [.afternoon] }.last == "Tomorrow. Leave between 12 and 4:45.")
        // In December the evening is dark. Nobody's told so before the phone knows where that is.
        #expect(says(at(15, 20, month: 12))[1] == "Later today. Leave between 4:15 and 7:30. After dark." && says(at(15, 20, month: 12), at: nil)[1] == "Later today. Leave between 4:15 and 7:30.")
        #expect(says(at(15, 20, month: 12)) { $0.rules.afterDark = true }[1] == "Later today. Leave between 4:15 and 7:30.")
        Tongue.$pretend.withValue(.spanish) {
            #expect(says(at(15, 20, month: 12)) == ["Ahora mismo. Sal en un minuto.", "Más tarde hoy. Sal entre las 4:15 y las 7:30. A oscuras.", "Mañana. Sal entre las 8 y las 4."])
            #expect(says(at(12, 5))[1] == "Más tarde hoy. Sal entre la 1 y las 7:30.")
        }
        // A phone that counts to 24 says it that way.
        let far = Words(calendar: cal, locale: Locale(identifier: "en_GB")), s = somebody(now: at(15, 20))
        #expect(s.choices(at: home, now: at(15, 20), calendar: cal).map { far.meaning($0, nil, s.rules.comfort, longest: 25, now: at(15, 20)).leave } == ["Leave in a minute", "Leave between 16:15 and 19:30", "Leave between 08:00 and 19:30"])
    }
    /// What the sky does then, as far as anybody has said. An evening of rain says so before it's picked.
    @Test func whatTheSkyDoesThen() {
        func sky(_ month: Int = 5, _ change: @escaping (Date, inout Sky.Hour) -> Void) -> Sky { clear(from: at(0, month: month), hours: 48) { h in h.tempF = 46; change(h.start, &h) } }
        func tonight(_ sky: Sky, _ change: (inout Stall) -> Void = { _ in }) -> String { let all = says(at(15, 20), sky, change)[1]; return String(all.dropFirst("Later today. Leave between 4:15 and 7:30. ".count)) }
        #expect(tonight(sky { _, _ in }) == "Dry, 46°.")
        #expect(tonight(sky { t, h in if t >= at(18) { h.rainPct = 80 } }) == "Rain from 6.")
        #expect(tonight(sky { t, h in if t < at(18) { h.rainPct = 80 } }) == "Rain until 6.")
        #expect(tonight(sky { _, h in h.rainPct = 80 }) == "Rain, 46°.")
        #expect(tonight(sky { t, h in if t == at(18) { h.rainPct = 35 } }) == "Mostly dry, 46°.")
        #expect(tonight(sky { _, h in h.rainPct = nil }) == "46°.", "nobody knows about the rain, so nobody says it's dry")
        #expect(tonight(sky { _, h in h.windMph = 40 }) == "It's too windy.")
        #expect(tonight(sky { _, h in h.tempF = 30 }) { $0.rules.comfort.coldest = 40 } == "It's colder than you like.")
        // Rain after they'd be home isn't tonight's, and tomorrow has the whole day to say something about.
        #expect(tonight(sky { t, h in if t >= at(20) { h.rainPct = 80 } }) == "Dry, 46°.")
        #expect(says(at(15, 20), sky { t, h in if t >= at(13, day: 13) { h.tempF = 58 } }).last == "Tomorrow. Leave between 8 and 7:30. Dry, up to 58°.")
        #expect(says(at(15, 20), sky { t, h in if t >= at(13, day: 13) { h.tempF = 58 } }) { $0.rules.parts = [.morning] }.last == "Tomorrow. Leave between 8 and 11:45. Dry, 46°.")
        #expect(says(at(15, 20), sky { _, _ in })[0] == "Right now. Leave in a minute. Dry, 46°.")
        // A forecast that doesn't reach that far says nothing about it.
        let short = Sky(hours: Array(sky { _, _ in }.hours.prefix(18)), alerts: []); #expect(says(at(15, 20), short) == ["Right now. Leave in a minute. Dry, 46°.", "Later today. Leave between 4:15 and 7:30.", "Tomorrow. Leave between 8 and 7:30."])
        #expect(says(at(15, 20, month: 12), sky(12) { t, h in if t >= at(18, month: 12) { h.rainPct = 80 } })[1] == "Later today. Leave between 4:15 and 7:30. After dark. Rain from 6.")
        Tongue.$pretend.withValue(.spanish) {
            #expect(says(at(15, 20), sky { t, h in if t >= at(18) { h.rainPct = 80 } })[1] == "Más tarde hoy. Sal entre las 4:15 y las 7:30. Lluvia desde las 6.")
            #expect(["8 °C", "46°"].contains { says(at(15, 20), sky { _, _ in }).last == "Mañana. Sal entre las 8 y las 7:30. Seco, hasta \($0)." })
        }
    }

    /// "Mostly dry" on the way in and "Rain is likely" a tap later can't both be right. Whatever the walk's length and whenever the rain comes, the first of the times says what they'd hear next.
    @Test func rightNowLastsUntilTheyAreHome() {
        let now = at(9, 20)
        for minutes in [5, 10, 15, 25, 40, 70] { for hour in 9...13 {
            let sky = clear(from: at(0), hours: 48) { h in h.tempF = 46; h.rainPct = h.start >= at(hour) ? 80 : 40 }, home = now + Double(minutes) * 120 + Outing.stay
            let said = says(now, sky, longest: minutes)[0], staysIn = sky.judge(from: now, to: home, comfort: Comfort())?.reasons.contains { $0.isRain } == true
            #expect(said.contains("Rain") == staysIn, "\(minutes) minutes, rain from \(hour): \(said)")
        } }
        let ten = clear(from: at(0), hours: 48) { h in h.tempF = 45; h.rainPct = h.start >= at(10) ? 80 : 40 }
        #expect(says(now, ten, longest: 25)[0] == "Right now. Leave in a minute. Rain from 10." && says(now, ten, longest: 10)[0] == "Right now. Leave in a minute. Mostly dry, 45°.")
        // Something they've named can be as far as they go, and no further.
        let s = somebody([dumplings]); #expect(s.longest(.minutes(10)) == 10 && s.longest(.want(dumplings)) == s.rules.longestWalk && s.longest(.want(dumplings, within: 60)) == 60)
    }

    // MARK: Dumplings, when they say

    @Test func somethingNamedHasATimeToo() async throws {
        let there = around(at(15, 10)); var s = somebody([bread, dumplings], now: there.now)
        for (when, title, window) in [(Ask.When.now, "Dumplings, right now", at(15, 10)...at(15, 10)), (.tonight, "Dumplings, tonight", at(17)...at(20)), (.tomorrow, "Dumplings, tomorrow", at(8, day: 13)...at(20, day: 13)), (.tomorrowMorning, "Dumplings, tomorrow morning", at(8, day: 13)...at(11, 59, day: 13)), (.tomorrowAfternoon, "Dumplings, tomorrow afternoon", at(12, day: 13)...at(16, 59, day: 13)), (.tomorrowFrom(15 * 60), "Dumplings, tomorrow from 3:00", at(15, day: 13)...at(20, day: 13))] {
            await s.ask(.want(dumplings, when), there); let o = try #require(s.current)
            #expect(o.want == dumplings && window.contains(o.leave) && o.goesNow == (when == .now) && line(s) == nil && words.title(of: s) == title, "\(when): \(o.leave), \(words.title(of: s))")
            #expect(s.others.allSatisfy { $0.want.isSameThing(as: dumplings) })
        }
        // One without a time, from a file of before, is for whenever it's best.
        await s.ask(.want(dumplings), there); #expect(s.current?.want == dumplings && words.title(of: s) == "Dumplings")
        #expect(words.title(of: { var s = s; s.look(for: .minutes(25, .tonight), now: at(15), calendar: cal); return s }()) == "Up to 25 minutes, tonight")
        // Whoever they name comes along right now. They've asked for them.
        let maya = want("Maya", .person); s = somebody([dumplings, maya], now: there.now); await s.ask(.want(maya, .now), there); #expect(s.current.map { $0.goesNow && $0.friend == "Maya" } == true, "\(s.phase)")
        // And along to the bakery, when there's nowhere they'd usually meet.
        let only = around(at(10), [("bakery", "Crumb & Sons", 9)]); await s.ask(.want(maya, .now), only); #expect(s.current.map { $0.goesNow && $0.company == "Maya" && $0.spot.name == "Crumb & Sons" } == true, "\(s.phase)")
    }
    /// Right now for something named keeps the promises Go now had: the weather and the calendar are asked, a table of hours is kept, and it leads with another place the next time.
    @Test func namedAndNow() async throws {
        let two = around(at(12), [("dumplings", "Lucky Fold", 14), ("dumplings", "Elm Street", 11)]); var s = somebody([dumplings], now: two.now), led: [String] = []
        for seed in 0..<12 as Range<UInt64> { await s.ask(.want(dumplings, .now), two, seed: seed); led.append(try #require(s.current?.spot.name)); #expect(s.current?.goesNow == true && s.others.allSatisfy(\.goesNow)) }
        #expect(zip(led, led.dropFirst()).allSatisfy { $0 != $1 }, "\(led)")
        #expect(two.forecasts > 0 && !two.spans.isEmpty)
        // A habit of theirs doesn't turn dumplings into something else.
        let six = around(at(18)); s = somebody([dumplings, bread], now: six.now) { $0.rules.afterDark = true; $0.trade([Swap(Swap.orderingIn)], calendar: cal) }
        await s.ask(.want(dumplings, .now), six); #expect(s.current?.want == dumplings && s.current?.goesNow == true)
    }
    /// "Another time" goes on to the next one there was to pick from, for dumplings as for 25 minutes.
    @Test func anotherTimeIsTheNextOne() async throws {
        for what in [Ask.What.minutes(25), .want(dumplings)] {
            for (now, was, next) in [(at(12), Ask.When.now, Ask.When.laterToday), (at(16), .now, .tonight), (at(19, 40), .now, .tomorrow), (at(12), .laterToday, .tomorrow), (at(16), .tonight, .tomorrow)] {
                var s = somebody([dumplings], now: now) { $0.rules.latestHour = 20 }; let there = around(now); await s.ask(what.at(was), there)
                guard s.current != nil else { Issue.record("\(now): \(s.phase)"); continue }
                s.better(.badTime, now: now, calendar: cal); #expect(s.ask == what.at(next), "\(what), \(was)"); await s.finish(there); #expect(s.current != nil && words.title(of: s).hasSuffix(", \(words.inWords(next))"))
            }
            // After tomorrow it's another part of that day.
            var s = somebody([dumplings, bread], now: at(9)); let there = around(at(9)); await s.ask(what.at(.tomorrow), there); let first = try #require(s.current)
            s.better(.badTime, now: at(9), calendar: cal); #expect(s.ask == what.at(.tomorrow)); await s.finish(there); #expect(s.current.map { Note.Part($0.leave, cal) != Note.Part(first.leave, cal) } == true)
        }
        // Something else is for the same time, and still for what they've typed.
        var s = somebody([dumplings, bread], now: at(12)); await s.ask(.want(dumplings, .now), around(at(12))); s.better(.notInTheMood, now: at(12), calendar: cal); #expect(s.ask == .want(dumplings, .now))
    }

    // MARK: Looking while they say when

    /// Whatever they've picked and whichever time they pick then: with the first questions out early it finds the same, asks not one question more, and none twice.
    @Test func earlyAsksWhatTheLookWouldHave() async throws {
        let maya = want("Maya", .person), lots = [dumplings, bread, park, music, want("ramen"), maya], shops: [Town.Shop] = Self.near.map { .init(search: $0.0, name: $0.1, minutes: $0.2) } + [.init(search: "ramen", name: "Noodle Bar", minutes: 38), .init(search: "ramen", name: "Noodle Bar by bike", minutes: 12, way: .bike)]
        var saved = 0, whole = 0
        for pay in [Pay.foot, .bike, .either] { for list in [[], [dumplings], lots] { for what in [Ask.What.minutes(25), .minutes(10), .want(dumplings), .want(want("ramen")), .want(want("somewhere to sit", .place)), .want(maya)] { for (seed, when) in zip(1..., [Ask.When.now, .laterToday, .tomorrowAfternoon]) {
            let s = somebody(list, now: at(12)) { $0.rules.pay = pay }, context = "\(what), \(when), \(list.count) on the list, \(pay)"
            func look(_ there: Around, _ early: Int?) async -> (up: [String], asked: Int) {
                var s = s, r = SplitMix(UInt64(seed)); s.look(for: what.at(when), now: there.now, calendar: cal)
                var look = Look(s, at: home, early: early.map { ($0, .zero) }, now: there.now, calendar: cal, using: &r); look.time = .seconds(600); look.thinks = look.time
                if case .up(let found, let beside) = await look.run(there) { return ((found + beside.joined()).map { "\($0.want.words) \($0.spot.name) \($0.leave)" }, look.questions) }
                return ([], look.questions)
            }
            let one = Around(town: Town(shops), now: at(12)), two = Around(town: Town(shops), now: at(12)), without = await look(one, nil)
            let whens = s.choices(at: home, now: at(12), calendar: cal).map(\.when); var early = Look.early(for: what, at: whens, s, from: home, now: at(12), calendar: cal, seed: UInt64(seed)), first = 0
            if early != nil { early!.time = .seconds(600); early!.thinks = .seconds(600); first = await early!.askEarly(two) { false } }
            #expect(two.town.questions.count == first && first > 0, "\(context): \(first)")
            let with = await look(two, first)
            #expect(Set(two.town.questions).count == two.town.questions.count, "\(context) asked twice: \(two.town.questions)")
            #expect(two.town.questions.count <= max(one.town.questions.count, Look.most) && with.asked <= Look.most && with.asked == two.town.questions.count, "\(context): \(one.town.questions.count), then \(two.town.questions.count)")
            if pay != .either { #expect(two.town.questions.sorted() == one.town.questions.sorted() && with.up == without.up, "\(context)") }
            saved += first; whole += two.town.questions.count
        } } } }
        #expect(Double(saved) > 0.6 * Double(whole), "most of it's out before they've said when: \(saved) of \(whole)")
    }
    /// They've gone back while the map was still thinking about the first question. What it says is kept, and it isn't asked anything else.
    @Test func goingBackStopsIt() async throws {
        final class Slow: Map {
            let town = WhenTests.town, isOver = Mutex(false)
            func search(_ lookup: Lookup, within meters: Double, _ way: Way) async throws -> [Somewhere] { let said = try await town.search(lookup, within: meters, way); isOver.withLock { $0 = true }; return said }
            func minutes(to place: Dot, _ way: Way, asWalk: Bool) async throws -> Int? { try await town.minutes(to: place, way, asWalk: asWalk) }
            func write(_ asked: Asked) async {}
        }
        let slow = Slow(), lately = Lately(), search = Lookup(query: "dumplings")
        func find(_ isOver: @escaping @Sendable () -> Bool) async -> Found { var bounds = Bounds(most: 9, until: .now + .seconds(600)); bounds.isOver = isOver; return await Finder(map: slow, lately: lately, from: home, now: at(12), bounds).find([search], Rules()) }
        let there = await find { slow.isOver.withLock { $0 } }; #expect(slow.town.questions == ["dumplings, foot"] && there.asked == 1)
        // Whoever comes to the same thing a moment later has that answer already.
        _ = await find { false }; #expect(slow.town.questions.count { $0 == "dumplings, foot" } == 1 && slow.town.questions.count == 2)
        // And after they've gone back nothing's begun.
        let none = Around(town: Self.town, now: at(12)); var early = try #require(Look.early(for: .want(dumplings), at: [.now, .tomorrow], somebody(), from: home, now: at(12), calendar: cal, seed: 1)); #expect(await early.askEarly(none) { true } == 0 && none.town.questions.isEmpty)
    }
    private static var town: Town { Town(near) }

    // MARK: Kept

    /// A lift is there after the app was closed, and a file from before has none.
    @Test func whatIsLiftedIsKept() async throws {
        let there = winter(18); var s = somebody([dumplings], now: there.now); await s.ask(.want(dumplings, .now), there); s.lift(Lift(dark: true), now: there.now, calendar: cal)
        var kept = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(kept == s); await kept.finish(there); #expect(kept.current?.goesNow == true)
    }
    /// Whoever likes the afternoons and evenings asks at a quarter to seven for later today, and there's only breakfast. A quarter past eight is later today, so nothing says that nothing fits.
    @Test func laterTodayIsLaterTodayInTheMorningToo() async throws {
        let now = at(6, 43); var s = somebody([want("breakfast")], now: now) { $0.rules.parts = [.afternoon, .evening] }
        await s.ask(.minutes(25, .laterToday), Around(town: Town([(query(for: "breakfast"), "Crumb & Sons", 9)]), now: now, helper: Helper(["Crumb & Sons": open("7-11")])))
        let o = try #require(s.current, "\(s.phase)"); #expect(o.spot.name == "Crumb & Sons" && cal.isDate(o.leave, inSameDayAs: now) && o.leave >= now + 45 * 60 && o.miss == nil, "\(o.leave): \(o.miss.map { "\($0)" } ?? "nothing")")
    }
}
