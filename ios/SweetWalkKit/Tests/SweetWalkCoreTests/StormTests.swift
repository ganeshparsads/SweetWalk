import Foundation
import Testing
@testable import SweetWalkCore

private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
private func alert(_ event: String, _ severity: String? = "Moderate", from: Date? = nil, until: Date? = nil, _ headline: String? = nil) -> Sky.Alert { Sky.Alert(event: event, severity: severity, from: from, until: until, headline: headline) }
private let slick = "SLICK SPOTS DEVELOPING LATE TONIGHT INTO TOMORROW MORNING", windy = "WIND ADVISORY REMAINS IN EFFECT UNTIL 6 PM THIS EVENING"
private let calmSlick = "Slick spots developing late tonight into tomorrow morning", calmWindy = "Wind advisory remains in effect until 6 PM this evening"
/// What the boards make of those: a few words of ours, and behind them the service's own in normal letters.
private func said(_ headline: String, _ source: String = "US weather service") -> Words.Weather { .init(sign: headline == slick ? "Weather news" : "Weather warning", text: headline == slick ? calmSlick : calmWindy, source: source) }
/// Dumplings at 14 minutes and a park at 9, under any sky.
private func under(_ alerts: [Sky.Alert], now: Date = at(9), change: (inout Sky.Hour) -> Void = { _ in }) -> Around {
    Around(town: Town([("dumplings", "Lucky Fold", 14), ("park", "Heron Park", 9)]), sky: clear(from: at(0), hours: 156, change: change, alerts: alerts), now: now)
}

private extension Stall { var isPlanUp: Bool { if case .going = phase { true } else { false } } }

struct StormTests {
    let dumplings = want("dumplings")

    // MARK: What the runner may order

    /// Somebody who doesn't mind rain is sent out in it. The runner's own rule minds, so nothing is offered that it would refuse.
    @Test func rainIsFineIsNoPromiseOfAnOrder() async throws {
        for (rain, isFine, goes, mayOrder) in [(60.0, true, true, false), (30, true, true, true), (60, false, false, false)] {
            var s = somebody { $0.rules.comfort.rainIsFine = isFine }; await s.ask(.want(dumplings), under([]) { $0.rainPct = rain })
            #expect((s.current != nil) == goes && s.current?.outlook?.mayOrder ?? false == mayOrder, "\(rain)%")
        }
        // The same goes for the cold they've set themselves: that's about them, and not about the runner.
        var warm = somebody { $0.rules.comfort.coldest = 45 }; await warm.ask(.want(dumplings), under([]) { $0.tempF = 40 })
        warm.goAnyway(now: at(9), calendar: cal); await warm.finish(under([]) { $0.tempF = 40 })
        #expect(warm.current?.outlook?.despite.map(\.words) == ["It's colder than you like"] && warm.current?.outlook?.mayOrder == false, "never after going anyway")
    }

    // MARK: News

    @Test func aStatementIsNews() async throws {
        let statement = alert("Special Weather Statement", "Moderate", from: at(0), until: at(0, day: 15), slick)
        let around = under([statement]); var s = somebody(); await s.ask(.want(dumplings), around)
        let lead = try #require(s.current)
        #expect(words.above(lead) == .init(about: nil, weather: said(slick)))
        #expect(!Planner.staysIn(sky: around.sky!, latitude: 40.7, longitude: -74, rules: Rules(), now: at(9), calendar: cal), "and such a day isn't free")
        #expect(lead.outlook?.mayOrder == false, "the runner's rule is as strict as ever")
        // Minor ones are news too, whatever they're called. A statement that's graded severe isn't.
        for (event, severity, goes) in [("Dense Fog Advisory", "Minor", true), ("Special Weather Statement", "Unknown", true), ("Special Weather Statement", nil, true), ("Special Weather Statement", "Severe", false), ("Special Weather Statement", "Extreme", false), ("Wind Advisory", "Moderate", false), ("Wind Advisory", nil, false)] as [(String, String?, Bool)] {
            var s = somebody(); await s.ask(.want(dumplings), under([alert(event, severity)]))
            #expect((s.current?.outlook?.news?.event == event) == goes && (s.phase == .closed(.weather(event))) == !goes, "\(event), \(severity ?? "ungraded")")
        }
        // What's only about water that nobody walks on is silent.
        for event in ["Small Craft Advisory", "Frost Advisory"] { var quiet = somebody(); await quiet.ask(.want(dumplings), under([alert(event)])); #expect(quiet.current.map { words.above($0) } == .some(nil)) }
    }
    /// Only what's in force while they're out is said, one line of it, and the gravest.
    @Test func oneLineOfNewsAndTheGravest() async throws {
        let later = alert("Special Weather Statement", "Moderate", from: at(22), until: at(23), "LATER"), minor = alert("Dense Fog Advisory", "Minor", nil), worse = alert("Special Weather Statement", "Moderate", slick)
        var s = somebody(); await s.ask(.want(dumplings), under([minor, later, worse])); #expect(s.current.flatMap { words.above($0)?.weather } == said(slick))
        await s.ask(.want(dumplings), under([later])); #expect(s.current.map { words.above($0) } == .some(nil))
        // Why it isn't quite what they asked for goes first.
        var around = under([worse]); around.town = Town([("dumplings", "Lucky Fold", 38), ("noodles", "Elm Street Noodles", 14)])
        await s.ask(.want(dumplings), around)
        #expect(s.current.flatMap { words.above($0) } == .init(about: "No dumplings within 25 minutes. This is close by.", weather: said(slick)))
        #expect(s.current.flatMap { words.above($0, isPlan: true) } == .init(about: nil, weather: said(slick)), "on a plan only the weather matters")
    }

    // MARK: A reason to stay in

    @Test func afterTheReasonComeTheNextGoodDays() async throws {
        let around = under([alert("Wind Advisory", "Moderate", from: at(0), until: at(6, day: 14), windy)]); var s = somebody(); await s.ask(.want(dumplings), around)
        #expect(s.phase == .closed(.weather(calmWindy)) && s.mayGoAnyway)
        let reason = try #require(s.reasonToStay); #expect(words.stay(reason) == (calmWindy, "US weather service"))
        let days = s.goodDays; #expect(days.count == 2 && days.allSatisfy { $0.leave >= at(6, day: 14) && $0.outlook?.news == nil })
        let first = try #require(days.first), second = try #require(days.last)
        #expect(!cal.isDate(first.leave, inSameDayAs: second.leave) || first.want.id != second.want.id, "another day or another thing")
        #expect(words.goodDay(first, now: at(9)) == "Thursday \(words.at(first.leave)), dry and 61°")
        #expect(around.town.questions.count == 2, "the map isn't asked again for them")
        // One goes up, with the other beside it.
        s.take(second, now: at(9)); #expect(s.current == second && s.others.map(\.id) == [first.id] && s.taste == Taste())
        // It isn't after that for as long as the forecast knows.
        await s.ask(.want(dumplings), under([alert("Wind Advisory", "Moderate")])); #expect(s.phase == .closed(.weather("Wind Advisory")) && s.goodDays.isEmpty && s.mayGoAnyway)
    }
    @Test func rainThatStopsLaterTodayIsGoodAfterThat() async throws {
        let around = under([]) { $0.rainPct = $0.start < at(13) ? 80 : 0 }; var s = somebody(); await s.ask(.minutes(25, .soon), around)
        #expect(s.phase == .closed(.weather("Rain is likely")) && s.reasonToStay.map { words.stay($0).source } == .some(nil))
        #expect(s.goodDays.first.map { words.goodDay($0, now: at(9)) }?.hasPrefix("At ") == true && s.goodDays.allSatisfy { $0.leave >= at(13) })
    }

    /// With days in between they're told what keeps them in until then, and it's only the weather if it's that on every one of those days.
    @Test func aLongWaitSaysWhy() async throws {
        let dry = at(0, day: 14), wet = under([]) { $0.rainPct = $0.start < dry ? 90 : 0 }
        for ask in [nil, Ask.want(dumplings), .want(dumplings, .tomorrow), .want(dumplings, .tomorrowAfternoon), .want(dumplings, .tomorrowFrom(600))] {
            var s = somebody([dumplings]); await s.ask(ask, wet); #expect(s.phase == .closed(.weather("Rain is likely")) && s.goodDays.first.map { cal.isDate($0.leave, inSameDayAs: dry) } == true, "\(s.phase)")
            #expect(words.wait(s, now: at(9)) == "The bad weather stays until Thursday."); #expect(try words.wait(s.reopened(), now: at(9)) == words.wait(s, now: at(9)), "it's in the file")
            #expect(words.wait(s, now: at(23, day: 13)) == nil, "by then it's hours")
        }
        // It's dry on the day between, and they have something on from morning to night.
        var busy = under([]) { $0.rainPct = $0.start < at(0, day: 13) ? 90 : 0 }; busy.busy = [DateInterval(start: at(0, day: 13), end: dry)]
        var s = somebody([dumplings]); await s.ask(.want(dumplings), busy); #expect(words.wait(s, now: at(9)) == "Until Thursday it's bad weather or bad timing.")
        Tongue.$pretend.withValue(.spanish) { #expect(Words(calendar: cal, locale: Locale(identifier: "es_US")).wait(s, now: at(9)) == "Hasta el jueves hay mal tiempo o no cuadran las horas.") }
        // More than a day, and still only tomorrow.
        s = somebody([dumplings], now: at(9)); await s.ask(.want(dumplings, .laterToday), under([]) { $0.rainPct = $0.start < at(13, day: 13) ? 90 : 0 }); #expect(words.wait(s, now: at(9)) == "The bad weather stays until tomorrow.")
        // Less than that needs no reason, and neither does nothing at all.
        s = somebody(); await s.ask(.minutes(25, .soon), under([]) { $0.rainPct = $0.start < at(13) ? 90 : 0 }); #expect(!s.goodDays.isEmpty && words.wait(s, now: at(9)) == nil)
        s = somebody([dumplings]); await s.ask(.want(dumplings), under([]) { $0.rainPct = 90 }); #expect(s.goodDays.isEmpty && words.wait(s, now: at(9)) == nil)
    }

    // MARK: Go anyway

    @Test func theyGoAnyway() async throws {
        let around = under([alert("Wind Advisory", "Moderate", from: at(0), until: at(18), windy), alert("Winter Weather Advisory", "Moderate", from: at(12), until: at(18, day: 14))]) { if $0.start >= at(0, day: 13) { $0.rainPct = 90 } }
        var s = somebody(); await s.ask(.want(dumplings), around); #expect(s.phase == .closed(.weather(calmWindy)))
        let (rules, taste) = (s.rules, s.taste)
        s.goAnyway(now: at(9), calendar: cal)
        #expect(s.phase == .looking && s.ask == .want(s.wants[0]), "the same ask")
        // Closing the app doesn't lose it.
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); s.wake(now: at(9, 5), calendar: cal)
        await s.finish(around)
        let lead = try #require(s.current), above = try #require(words.above(lead))
        #expect(cal.isDate(lead.leave, inSameDayAs: at(9)) && above.weather?.source == "You said go anyway" && lead.want.id == s.wants[0].id)
        #expect(s.rules == rules && s.taste == taste, "it changes no limit and teaches nothing")
        // The next thing they ask for isn't held up by the same reasons.
        await s.ask(.minutes(25, .soon), around); #expect(s.current != nil)
        // Rain tomorrow is another reason, so that's asked about.
        await s.ask(.minutes(25, .tomorrow), around); #expect(s.phase == .closed(.weather("Winter Weather Advisory")))
        // If they go, it's a walk like any other.
        await s.ask(.want(dumplings), around); s.yes(now: at(9), calendar: cal); s.setOff(now: at(12)); s.stayIn(on: at(9), calendar: cal); s.arrive(now: at(12, 20), calendar: cal)
        #expect(s.streak(now: at(13), calendar: cal).days[Stall.key(at(9), cal)] == .out)
    }
    @Test func anotherReasonOrAWorseOneAsksAgain() async {
        func after(_ first: [Sky.Alert], _ then: [Sky.Alert], now: Date = at(9, 30), rain: Double = 0) async -> Stall {
            var s = somebody(); await s.ask(.want(dumplings), under(first)); s.goAnyway(now: at(9), calendar: cal); await s.finish(under(first)); #expect(s.current != nil)
            s.wake(now: now, calendar: cal); await s.ask(.want(dumplings), under(then, now: now) { $0.rainPct = rain }); return s
        }
        let wind = alert("Wind Advisory", "Moderate")
        #expect(await after([wind], [wind]).current != nil)
        #expect(await after([wind], [alert("Wind Advisory", "Minor")]).current != nil)
        #expect(await after([wind], [alert("Wind Advisory", "Moderate", windy)]).current != nil, "the same one, said another way")
        #expect(await after([wind], [alert("Wind Advisory", "Severe")]).phase == .closed(.weather("Wind Advisory")), "worse")
        #expect(await after([wind], [wind, alert("Winter Storm Warning", "Severe")]).phase == .closed(.weather("Winter Storm Warning")), "another")
        #expect(await after([wind], [wind, alert("Flood Advisory", "Moderate")]).phase == .closed(.weather("Flood Advisory")), "and one that's no worse")
        #expect(await after([wind], [wind], rain: 90).phase == .closed(.weather("Rain is likely")), "nobody asked about the rain, so that's what it says")
        #expect(await after([wind], [wind], now: at(9, day: 13)).phase == .closed(.weather("Wind Advisory")), "a new day")
        // It's good until the end that was known then.
        let short = alert("Wind Advisory", "Moderate", until: at(11)); #expect(await after([alert("Wind Advisory", "Moderate", until: at(0, day: 15))], [wind]).current != nil)
        #expect(await after([wind, short], [wind]).current != nil)
        var soon = somebody(); await soon.ask(.minutes(25, .soon), under([short])); soon.goAnyway(now: at(9), calendar: cal); await soon.ask(.minutes(25, .soon), under([wind], now: at(9, 30)))
        #expect(soon.current.map { $0.leave < at(11) } == true)
        await soon.ask(.minutes(25, .soon), under([wind], now: at(11, 10))); #expect(soon.phase == .closed(.weather("Wind Advisory")), "it was to be over by eleven")
        // One for tonight and a worse one for this morning go by the same name, and each has its own end. A yes to the second doesn't take back the first.
        var both = under([alert("Wind Advisory", "Severe", until: at(11)), alert("Wind Advisory", "Moderate", from: at(17), until: at(23))]), twice = somebody(); both.busy = [DateInterval(start: at(11), end: at(17))]
        for when in [Ask.When.tonight, .soon] { await twice.ask(.minutes(25, when), both); #expect(twice.phase == .closed(.weather("Wind Advisory")), "\(when)"); twice.goAnyway(now: at(9), calendar: cal) }
        for when in [Ask.When.tonight, .soon] { await twice.ask(.minutes(25, when), both); #expect(twice.current != nil, "\(when)") }
        // And rain for as long as that day.
        var wet = somebody(); await wet.ask(.minutes(25, .soon), under([]) { $0.rainPct = 80 }); wet.goAnyway(now: at(9), calendar: cal); await wet.finish(under([]) { $0.rainPct = 80 }); #expect(wet.current != nil)
        await wet.ask(.minutes(25, .laterToday), under([]) { $0.rainPct = 80 }); #expect(wet.current != nil)
        await wet.ask(.minutes(25, .tomorrow), under([]) { $0.rainPct = 80 }); #expect(wet.phase == .closed(.weather("Rain is likely")), "tomorrow's is another")
        // Said about tomorrow first, it's still good after they've said it about today.
        var later = somebody(); for when in [Ask.When.tomorrow, .laterToday] { later.look(for: .minutes(25, when), now: at(9), calendar: cal); var r = SplitMix(4); later.stay([.limit(.rain, isTheirs: false)], for: at(12, day: when == .tomorrow ? 13 : 12), after: [], now: at(9), cal, using: &r); later.goAnyway(now: at(9), calendar: cal) }
        await later.ask(.minutes(25, .tomorrow), under([]) { $0.rainPct = 80 }); #expect(later.current != nil)
        // A limit of their own set aside says nothing about the standard one.
        var s = somebody { $0.rules.comfort.coldest = 45 }; await s.ask(.want(dumplings), under([]) { $0.tempF = 40 }); #expect(s.phase == .closed(.weather("It's colder than you like")))
        s.goAnyway(now: at(9), calendar: cal); await s.finish(under([]) { $0.tempF = 40 }); #expect(s.current.flatMap { words.above($0) } == .init(about: nil, weather: .init(sign: "It's colder than you like", text: "It's colder than you like", source: "You said go anyway")))
        await s.ask(.want(dumplings), under([]) { $0.tempF = 12 }); #expect(s.phase == .closed(.weather("It's too cold")))
        // "Erase everything" forgets it.
        s.goAnyway(now: at(9), calendar: cal); s.forgetEverything(); #expect(s.asides.isEmpty)
    }
    /// A tornado, or a hurricane at the door: it says stay in, and means it.
    @Test func whatTheServiceCallsExtremeIsntTheirsToJudge() async {
        let tornado = alert("Tornado Warning", "Extreme", from: at(0), until: at(23)), wind = alert("Wind Advisory", "Moderate", from: at(0), until: at(23))
        for alerts in [[tornado], [wind, tornado]] {
            var s = somebody(); await s.ask(.want(dumplings), under(alerts + [alert("Flood Watch", "Severe", from: at(0, day: 13), until: at(0, day: 14))]))
            #expect(s.phase == .closed(.weather("Tornado Warning")) && !s.mayGoAnyway)
            let was = s; s.goAnyway(now: at(9), calendar: cal); #expect(s == was)
        }
        // Whatever they've set aside before.
        var s = somebody(); await s.ask(.want(dumplings), under([alert("Tornado Warning", "Severe")])); s.goAnyway(now: at(9), calendar: cal)
        await s.finish(under([alert("Tornado Warning", "Extreme")])); #expect(s.phase == .closed(.weather("Tornado Warning")) && !s.mayGoAnyway)
    }

    // MARK: Nobody knows

    @Test func theyLookOutside() async throws {
        var around = under([]); around.sky = nil; var s = somebody(); await s.ask(.want(dumplings), around)
        #expect(s.phase == .closed(.noForecast) && words.nobodyKnows(s) == "The weather service isn't answering. How is it out there?")
        // Going back to the app leaves them at the window. It isn't a no, and it isn't lost.
        s.wake(now: at(9, 5), calendar: cal); #expect(s.phase == .closed(.noForecast) && s.ask != nil)
        s.looksFine(now: at(9, 5)); around.now = at(9, 5); await s.finish(around)
        let o = try #require(s.current)
        #expect(o.leave < at(11, 5) && o.hour == nil && o.outlook == nil && words.above(o) == nil)
        let facts = words.facts(o, now: at(9)); #expect(facts.count == 2 && facts[0].hasPrefix("Open until ") && facts[1] == "Stay 20 minutes, home by \(words.time(o.home)).", "nothing about the weather")
        // It's saved and opened again, gone on, and nothing's learned about the weather.
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(s.current == o)
        s.yes(now: at(9, 5), calendar: cal); #expect(!s.isStale(now: at(10, 30)), "there's a window for that"); s.setOff(now: at(9, 30)); s.arrive(now: at(9, 45), calendar: cal)
        #expect(s.crate.last?.tempF == nil)
        // Good for two hours, and then it's asked about again.
        await s.ask(.want(dumplings), around); #expect(s.current != nil)
        around.now = at(11, 10); await s.ask(.want(dumplings), around); #expect(s.phase == .closed(.noForecast))
        // A forecast that comes after all is what counts.
        around.now = at(9, 10); around.sky = under([alert("Wind Advisory", "Moderate")]).sky; await s.ask(.want(dumplings), around); #expect(s.phase == .closed(.weather("Wind Advisory")))
    }
    @Test func whereTheServiceDoesntReach() async throws {
        var around = under([]); around.isCovered = false; var s = somebody(); await s.ask(.minutes(25, .tomorrow), around)
        #expect(s.phase == .closed(.noForecast) && words.nobodyKnows(s) == "There's no forecast for where you are. How is it out there?")
        s.looksFine(now: at(9)); await s.finish(around)
        #expect(s.current.flatMap { words.above($0)?.about } == "No forecast for tomorrow. This one is for now.")
        // In the light, unless after dark is fine with them.
        around.now = at(20, 30); await s.ask(.want(dumplings), around); s.looksFine(now: at(20, 30)); await s.finish(around); #expect(s.phase == .closed(.time))
        // With no map either there's no signal, and with nothing near there's nothing near.
        for (town, why) in [(Town([], isDown: true), .offline), (Town([] as [Town.Shop]), .nearby)] as [(Town, Stall.Closed)] { around.town = town; around.lately = Lately(); await s.ask(.want(dumplings), around); #expect(s.phase == .closed(why)) }
    }
    /// An hour with a number missing is judged by what's known. Without a single temperature it's no forecast.
    @Test func aMissingNumberIsntAReason() async {
        var s = somebody(); await s.ask(.want(dumplings), under([]) { $0.rainPct = nil; $0.windMph = nil })
        #expect(s.current?.outlook?.mayOrder == false && s.current.map { words.facts($0, now: at(9)).count } == 2)
        await s.ask(.want(dumplings), under([]) { $0.rainPct = nil; $0.windMph = 40 }); #expect(s.phase == .closed(.weather("It's too windy")))
        await s.ask(.want(dumplings), under([]) { $0.tempF = nil }); #expect(s.phase == .closed(.noForecast))
    }
    /// The note for "Better picks" says what the sky is like. Without a forecast there's nothing to say, so the phone chooses by itself.
    @Test func noNoteWithoutASky() {
        var s = somebody([dumplings, want("a park", .place)]), r = SplitMix(1); s.getsHelp = true; s.look(now: at(9), calendar: cal)
        func found(_ hour: Sky.Hour?) -> Result<[Outing], Planner.NothingError> { .success(s.wants.map { Outing(want: $0, spot: spot(), leave: at(10), hour: hour) }) }
        #expect(s.askForHelp(found(nil), now: at(9), calendar: cal, using: &r) == nil && s.nextNote(now: at(9), calendar: cal) == nil)
        #expect(s.askForHelp(found(clear().hours[10]), now: at(9), calendar: cal, using: &r) != nil)
    }

    // MARK: A plan is only as good as its forecast

    private func planned(_ leave: Date = at(15, 30), now: Date = at(9), order: Bool = false) -> Stall {
        var s = somebody(now: now); s.look(for: .want(dumplings), now: now, calendar: cal); var o = Outing(want: s.wants[0], spot: spot(site: "https://luckyfold.example"), leave: leave, hour: clear().hours[15]).toAnOpenDoor; o.outlook = .init(asked: now, mayOrder: true)
        s.putUp(o, now: now); s.sendRunner(); s.yes(now: now, calendar: cal)
        if order {
            s.rules.week = 1500
            s.hear(RunnerNews(trip: o.id, state: .back, order: .init(state: .none, items: ["wontons"], cents: 900)), to: s.toSay!, now: now, calendar: cal); s.haveItReady()
            s.hear(RunnerNews(trip: o.id, state: .back, order: .init(state: .waiting, items: ["wontons"], cents: 900)), to: s.toSay!, now: now, calendar: cal)
        }
        return s
    }
    private func check(_ s: inout Stall, _ sky: Sky, now: Date, leaving: Date? = nil) { var r = SplitMix(4); s.check(sky, asked: now, leaving: leaving, busy: [], at: home, now: now, calendar: cal, using: &r) }

    /// A plan from before the forecast was kept with it says it too.
    @Test func goingAnywayIsWrittenOnAnyPlan() throws {
        var s = planned(); guard case .going(var o) = s.phase else { Issue.record("no plan"); return }
        o.outlook = nil; s.phase = .going(o); check(&s, clear(from: at(0), hours: 156, alerts: [alert("Wind Advisory", "Moderate", from: at(12), until: at(18), windy)]), now: at(11)); s.goAnyway(now: at(11), calendar: cal)
        #expect(s.isPlanUp && s.current.flatMap { words.above($0, isPlan: true) } == .init(about: nil, weather: said(windy, "You said go anyway")) && s.current?.outlook?.mayOrder == false)
    }
    @Test func aPlanIsLookedAtAgain() throws {
        var s = planned(order: true); let o = try #require(s.plan), taste = s.taste; #expect(s.run?.isWanted == true && s.run?.order == .waiting)
        #expect(!s.isStale(now: at(9, 59)) && s.isStale(now: at(10)))
        // Fair weather and news change nothing but the line.
        check(&s, clear(from: at(0), hours: 156, alerts: [alert("Special Weather Statement", "Minor", slick)]), now: at(10))
        #expect(s.plan?.id == o.id && s.current.flatMap { words.above($0, isPlan: true)?.weather } == said(slick) && !s.isStale(now: at(10, 30)) && s.run?.isOff == false)
        // It turns, and it turns back.
        let storm = clear(from: at(0), hours: 156, alerts: [alert("Wind Advisory", "Moderate", from: at(12), until: at(18), windy)])
        check(&s, storm, now: at(11)); #expect(s.phase == .closed(.weather(calmWindy)) && s.plan?.id == o.id && !s.wasLeaving && s.goodDays.count == 2 && s.goodDays.allSatisfy { $0.leave >= at(18) && $0.id != o.id })
        s.wake(now: at(11, 30), calendar: cal); s.leave(now: at(11, 30)); #expect(s.plan?.id == o.id, "it's still there underneath")
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))
        check(&s, clear(from: at(0), hours: 156), now: at(12)); #expect(s.isPlanUp && s.plan?.id == o.id && s.run?.isOff == false && s.run?.isWanted == true)
        // They go anyway: the plan stays as it was, with its line, and the order is called off.
        check(&s, storm, now: at(13)); s.goAnyway(now: at(13), calendar: cal)
        #expect(s.isPlanUp && s.plan?.leave == o.leave && s.current.flatMap { words.above($0, isPlan: true) } == .init(about: nil, weather: said(windy, "You said go anyway")))
        #expect(s.run?.isOff == true && words.order(s) == "The shop won't make it ready in this weather. Get it there.")
        check(&s, storm, now: at(14, 30)); #expect(s.isPlanUp, "nobody asks twice")
        check(&s, clear(from: at(0), hours: 156, alerts: storm.alerts + [alert("Flood Advisory", "Moderate")]), now: at(14, 40)); #expect(s.phase == .closed(.weather("Flood Advisory")), "that's the one they haven't answered")
        #expect(s.taste == taste, "and nothing's learned from any of it")
    }
    @Test func anotherDayTakesThePlansPlace() throws {
        var s = planned(order: true); let o = s.plan!, taste = s.taste
        check(&s, clear(from: at(0), hours: 156, alerts: [alert("Wind Advisory", "Moderate", from: at(12), until: at(0, day: 13))]), now: at(11))
        let row = try #require(s.goodDays.first); s.take(row, now: at(11))
        #expect(s.phase == .offer(row) && s.plan == nil && s.run?.isOff == true && s.taste == taste && row.spot == o.spot)
    }
    /// The day itself: what was fine on Tuesday can be a storm on Saturday.
    @Test func aPlanForAnotherDayIsLookedAtOnThatDay() {
        var s = planned(at(12, 30, day: 16)); s.wake(now: at(8, day: 16), calendar: cal); #expect(s.isStale(now: at(8, day: 16)))
        check(&s, clear(from: at(0, day: 16), hours: 156) { $0.rainPct = $0.start < at(0, day: 17) ? 90 : 0 }, now: at(8, day: 16))
        #expect(s.phase == .closed(.weather("Rain is likely")) && s.plan?.leave == at(12, 30, day: 16) && s.goodDays.first.map { cal.isDate($0.leave, inSameDayAs: at(9, day: 17)) } == true)
        // What they said yes to on another day is asked about again.
        s.goAnyway(now: at(8, day: 16), calendar: cal); #expect(s.isPlanUp && s.asides.count == 1)
        s.wake(now: at(8, day: 17), calendar: cal); #expect(s.asides.isEmpty)
    }
    /// A warning until three, and a plan for half past. Off at one, they hear about it, and the plan itself is the first good time after that.
    @Test func leavingEarlyAsksAboutNow() throws {
        let storm = clear(from: at(0), hours: 156, alerts: [alert("Wind Advisory", "Moderate", from: at(12), until: at(15), windy)])
        var s = planned(); let o = s.plan!
        check(&s, storm, now: at(13), leaving: at(13))
        #expect(s.phase == .closed(.weather(calmWindy)) && s.wasLeaving && s.goodDays.first?.id == o.id && s.goodDays.count == 2)
        s.take(o, now: at(13)); #expect(s.phase == .going(o), "it's still the plan")
        check(&s, storm, now: at(13), leaving: at(13)); s.goAnyway(now: at(13), calendar: cal); #expect(s.isPlanUp && s.plan?.id == o.id)
        check(&s, storm, now: at(13, 5), leaving: at(13, 5)); #expect(s.isPlanUp, "and it isn't asked about again")
        // Nobody knows: nothing changes, and they have a window.
        let was = s; check(&s, clear(from: at(0, day: 14)), now: at(13, 5), leaving: at(13, 5)); #expect(s == was)
        check(&s, clear(from: at(0)) { $0.tempF = nil }, now: at(13, 5)); #expect(s == was)
    }
    /// Off early into rain that they don't mind. The shop does, so nothing waits to be ordered there.
    @Test func leavingEarlyIntoRainCallsTheOrderOff() {
        var s = planned(order: true); s.rules.comfort.rainIsFine = true
        let rain = clear(from: at(0), hours: 156) { $0.rainPct = $0.start < at(15) ? 70 : 0 }
        #expect(!s.isInTheWay(rain, of: s.plan!, leaving: at(12)) && s.isInTheWay(clear(from: at(0), hours: 156, alerts: [alert("Wind Advisory")]), of: s.plan!, leaving: at(12)))
        var fair = s; fair.leaves(in: clear(from: at(0), hours: 156), now: at(12)); #expect(fair == s)
        s.leaves(in: rain, now: at(12)); #expect(s.run?.isOff == true && s.plan?.outlook?.mayOrder == false && s.isPlanUp)
    }
    private func rain(from: Date = at(12), until: Date) -> Sky { clear(from: at(0), hours: 156) { $0.rainPct = $0.start >= from && $0.start < until ? 80 : 0 } }
    /// The plan with others beside it: the park this evening, and something at the same time that's just as wet.
    private func chosen() -> Stall {
        func up(_ words: String, _ leave: Date) -> Outing { Outing(want: want(words, .place), spot: spot(words), leave: leave, hour: clear().hours[15]) }
        var s = somebody(), r = SplitMix(2); s.look(for: .want(dumplings), now: at(9), calendar: cal)
        var o = Outing(want: s.wants[0], spot: spot(site: "https://luckyfold.example"), leave: at(15, 30), hour: clear().hours[15]).toAnOpenDoor; o.outlook = .init(asked: at(9), mayOrder: true)
        let pick = s.pick(.up([o], beside: [[up("a park", at(18, 30))], [up("a mural", at(15))]]), now: at(9), calendar: cal, using: &r); s.putUp(pick!, now: at(9)); s.yes(now: at(9), calendar: cal); return s
    }
    /// An hour is good enough in the morning. Shortly before they leave it's ten minutes.
    @Test func aPlansForecastGetsOldFasterBeforeTheyLeave() {
        var s = planned(); func asked(_ then: Date) { guard case .going(var o) = s.phase else { return }; o.outlook?.asked = then; s.phase = .going(o) }
        #expect(!s.isStale(now: at(9, 59)) && s.isStale(now: at(10))); asked(at(14, 15)); #expect(!s.isStale(now: at(14, 29)), "an hour and a minute before"); #expect(s.isStale(now: at(14, 30)), "an hour before")
        asked(at(14, 40)); #expect(!s.isStale(now: at(14, 49)) && s.isStale(now: at(14, 50)))
    }
    /// It was fine when they said yes. There's another time for the same thing, and what else was up and is still dry.
    @Test func whatsLeftWhenItTurns() throws {
        var s = chosen(); let o = s.plan!; #expect(s.others.map(\.want.words) == ["a park", "a mural"] && !s.hasTurned && words.turned(s) == nil)
        check(&s, rain(until: at(17)), now: at(11)); let turned = try #require(words.turned(s))
        #expect(turned == .init(sign: ["RAIN'S", "COMING"], spoken: "Rain's coming", text: "Rain is likely when you'd leave. It's dry again at 5:00.", source: nil, means: nil) && s.mayGoAnyway)
        let later = try #require(s.later); #expect(later.want.id == o.want.id && later.spot.key == o.spot.key && later.leave == at(17) && s.otherPlans(now: at(11)).map(\.want.words) == ["a park"])
        // Looked at again, saved and opened, they're all still there. What's gone by isn't.
        check(&s, rain(until: at(17)), now: at(11, 10)); s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(s.otherPlans(now: at(11, 10)).map(\.want.words) == ["a park"] && s.later?.leave == at(17) && s.otherPlans(now: at(18, 31)).isEmpty)
        var other = s; other.seeOthers(now: at(11, 10)); #expect(other.current?.want.words == "a park" && other.others.isEmpty && other.plan == nil); other.seeOthers(now: at(11, 10)); #expect(other.current?.want.words == "a park", "there's no storm any more")
        var late = s; late.seeOthers(now: at(18, 31)); #expect(late == s, "that one's time has gone")
        var again = s; again.take(s.later!, now: at(11, 10)); #expect(again.plan?.id == o.id && again.plan?.leave == at(17) && !again.hasTurned && again.others.map(\.want.words) == ["a park"], "one tap moves the plan")
        // It turns back, or they go anyway: the plan is what it was, and so is what was beside it.
        var back = s; check(&back, clear(from: at(0), hours: 156), now: at(11, 20)); #expect(back.plan?.id == o.id && back.isPlanUp && !back.hasTurned && back.others.map(\.want.words) == ["a park"])
        s.goAnyway(now: at(11, 10), calendar: cal); #expect(s.isPlanUp && s.plan?.leave == o.leave && s.others.map(\.want.words) == ["a park"])
        check(&s, clear(from: at(0), hours: 156, alerts: [alert("Wind Advisory", from: at(12), until: at(17), windy)]), now: at(11, 30))
        #expect(words.turned(s) == .init(sign: ["WINDY", "OUT"], spoken: "Windy out", text: "Strong wind is likely until 5:00. It should be calm by 5.", source: "US weather service: \"\(calmWindy)\"", means: nil) && s.otherPlans(now: at(11, 30)).count == 1)
        // An hour that's taken by now can't be offered again. And neither can one that nobody knows the weather for.
        s = chosen(); var r = SplitMix(4); s.check(rain(until: at(17)), asked: at(11), busy: [DateInterval(start: at(18), duration: 7200)], at: home, now: at(11), calendar: cal, using: &r); #expect(s.otherPlans(now: at(11)).isEmpty)
        s = chosen(); check(&s, clear(from: at(0), hours: 17) { $0.rainPct = 80 }, now: at(11)); #expect(s.hasTurned && s.otherPlans(now: at(11)).isEmpty && s.later == nil)
    }
    /// Nobody goes out in a tornado. There's still another time.
    @Test func anExtremeOneTurnsAPlanForEverybody() {
        var s = chosen(); check(&s, clear(from: at(0), hours: 156, alerts: [alert("Tornado Warning", "Extreme", from: at(12), until: at(17))]), now: at(11)); let was = s
        #expect(!s.mayGoAnyway && s.later != nil && words.turned(s)?.sign == ["WEATHER", "WARNING"] && words.turned(s)?.source == "US weather service: \"Tornado Warning\""); s.goAnyway(now: at(11), calendar: cal); #expect(s == was)
    }
    /// What the weather means for what's been arranged. Nobody says that something was ordered or cancelled when it wasn't.
    @Test func whatItMeansForAnOrder() {
        let sky = rain(until: at(17)); var s = planned(order: true); check(&s, sky, now: at(11))
        #expect(words.turned(s)?.means == "Nothing is ordered yet. The shop won't make it ready in this weather, so you'd get it there." && s.run?.isOff == false && s.later != nil)
        s.goAnyway(now: at(11), calendar: cal); #expect(s.run?.isOff == true && words.order(s) == "The shop won't make it ready in this weather. Get it there.")
        // On the shop's own page only the shop can do something about it.
        s = AheadTests.plan(links: [AheadTests.order]); let page = Page(AheadTests.order, for: s.plan!.spot)!; s.opens(page); s.tells(.order, true); check(&s, sky, now: at(11))
        #expect(words.turned(s)?.means == "You've already ordered, so ask Lucky Fold if they can hold it." && s.later != nil)
        // A table has a time of its own, whoever got it.
        s = AheadTests.plan(links: [AheadTests.resy]); let table = Page(AheadTests.resy, for: s.plan!.spot)!; s.opens(table); s.tells(.table, true); check(&s, sky, now: at(11))
        #expect(words.turned(s)?.means == "What you arranged on their site stays on until you cancel it there." && s.later == nil && s.goodDays.isEmpty && s.mayGoAnyway)
        s = AheadTests.plan(times: [at(13)]); let open = s.openings(now: at(9))!; s.hold(open.deal(at: at(13), for: 2), pens: FakePens(), now: at(9)); AheadTests.hear(&s, booking: .init(state: .booked, starts: at(13), party: 2)); check(&s, sky, now: at(11))
        #expect(words.turned(s)?.means == "Your table at Lucky Fold is still held." && s.later == nil); s.goAnyway(now: at(11), calendar: cal); #expect(s.run?.isOff == false && s.run?.mayHaveSeat == true, "going anyway keeps it")
    }
    /// Off early, the later time is the one they had.
    @Test func offEarlyTheresTheirOwnTime() {
        var s = chosen(); let o = s.plan!; check(&s, rain(from: at(11), until: at(13)), now: at(11), leaving: at(11)); #expect(s.hasTurned && s.later?.id == o.id)
        s.take(o, now: at(11)); #expect(s.phase == .going(o) && s.others.count == 2)
    }
    /// The app is closed, so it can only say what it knew. One quiet word, an hour before.
    @Test func oneQuietWordAnHourBefore() throws {
        var s = planned(); #expect(words.warning(s, now: at(9)) == nil, "it was fine")
        func told(_ s: Stall, _ now: Date) -> String? { words.warning(s, now: now).map { $0.at == at(14, 30) && $0.note.title == "Dumplings at 3:30?" ? $0.note.body : "\($0)" } }
        check(&s, clear(from: at(0), hours: 156) { $0.rainPct = 40 }, now: at(10)); #expect(told(s, at(10)) == "It might rain. Open me and I'll look again." && told(s, at(13, 31)) == nil, "that's not hours away")
        var fine = s; fine.rules.comfort.rainIsFine = true; #expect(told(fine, at(10)) == nil)
        check(&s, rain(until: at(17)), now: at(11)); #expect(told(s, at(11)) == "It looked like rain. Open me and I'll look again."); s.goAnyway(now: at(11), calendar: cal); #expect(told(s, at(11)) == nil, "they know")
        check(&s, clear(from: at(0), hours: 156, alerts: [alert("Wind Advisory", until: at(17), windy)]), now: at(11)); #expect(told(s, at(11)) == "The weather didn't look good. Open me and I'll look again."); s.take(s.later!, now: at(11)); #expect(told(s, at(11)) == nil, "the plan has a better time by now")
    }
    /// The weather, the signal and the settings change, so the app looks again by itself, for whatever was asked.
    @Test func itLooksAgainByItself() {
        for why in [.weather("Wind Advisory"), .offline, .location, .lost] as [Stall.Closed] {
            var s = somebody(); s.look(for: .want(dumplings), now: at(9), calendar: cal); s.couldNotLook(why, now: at(9))
            s.wake(now: at(9, 1), calendar: cal); #expect(s.phase == .looking && s.ask == .want(s.wants[0]), "\(why)")
            s.couldNotLook(why, now: at(9)); s.wake(now: at(9, day: 13), calendar: cal); #expect(s.phase == .empty, "tomorrow it's another question")
        }
        // Whoever has just been to the window gets a moment to say what's there.
        var s = somebody(); s.look(for: .want(dumplings), now: at(9), calendar: cal); s.couldNotLook(.noForecast, now: at(9))
        s.wake(now: at(9, 10), calendar: cal); #expect(s.phase == .closed(.noForecast)); s.wake(now: at(9, 20), calendar: cal); #expect(s.phase == .looking)
        // Something better is still something better.
        s = offered(); s.better(.tooFar, now: at(9), calendar: cal); s.couldNotLook(.offline, now: at(9)); s.wake(now: at(9, 1), calendar: cal)
        #expect(s.phase == .looking && s.wish == .tooFar && s.limits.longestWalk == 13 && s.canGoBack)
    }

    // MARK: Their words

    /// One warning the way the service sends it.
    private func parsed(_ headline: String) throws -> Sky.Alert? {
        let alerts = """
        {"features":[{"properties":{"event":"Special Weather Statement","severity":"Moderate","onset":"2026-05-12T03:00:00-04:00","ends":"2026-05-13T03:00:00-04:00"\(headline)}}]}
        """, hourly = """
        {"properties":{"periods":[{"startTime":"2026-05-12T09:00:00-04:00","endTime":"2026-05-12T10:00:00-04:00","temperature":61,"temperatureUnit":"F","windSpeed":"5 mph","probabilityOfPrecipitation":{"value":0}},
        {"startTime":"2026-05-12T10:00:00-04:00","endTime":"2026-05-12T11:00:00-04:00","temperature":null,"temperatureUnit":"F","windSpeed":null,"probabilityOfPrecipitation":null}]}}
        """
        let sky = try Sky.parse(alerts: Data(alerts.utf8), hourly: Data(hourly.utf8)); #expect(sky.hours.count == 2 && sky.hours[0].tempF == 61 && sky.hours[1].tempF == nil, "one hour without numbers doesn't lose the others")
        return sky.alerts.first
    }
    /// It writes in capitals, and nobody reads them that way: not what comes in now, not what an older version has saved, and not where it only has a name for it. That goes for every line that speaks of a warning, in both languages.
    @Test func noWarningIsInCapitalsHoweverItComesIn() throws {
        let loud = "COASTAL FLOOD WARNING REMAINS IN EFFECT FROM 6 AM TO NOON PST TUESDAY", calm = "Coastal flood warning remains in effect from 6 AM to noon PST Tuesday"
        let now = try #require(try parsed(",\"parameters\":{\"NWSheadline\":[\"\(loud)\"]}")), saved = try JSONDecoder().decode(Sky.Alert.self, from: Data(#"{"event":"Coastal Flood Warning","severity":"Severe","headline":"\#(loud)"}"#.utf8))
        for (alert, text) in [(now, calm), (saved, calm), (Sky.Alert(event: "COASTAL FLOOD WARNING", severity: "Severe"), "Coastal flood warning")] {
            #expect(alert.words == text && Sky.Reason.warning(alert).words == text)
            // Here it's in the way all the time.
            var alert = alert; alert.severity = "Severe"; alert.from = nil; alert.until = nil; let reason = Sky.Reason.warning(alert), sky = clear(from: at(0), hours: 96, alerts: [alert])
            for (tongue, locale) in [(Tongue.english, "en_US"), (.spanish, "es_US")] { Tongue.$pretend.withValue(tongue) {
                let words = Words(calendar: cal, locale: Locale(identifier: locale))
                func over(_ change: (inout Outing) -> Void) -> [String?] { var o = outing(); change(&o); let above = words.above(o, now: at(9)); return [above?.about, above?.weather?.sign, above?.weather?.text] }
                var plan = planned(); check(&plan, sky, now: at(11)); let turned = words.turned(plan, now: at(11)), when = plan.choices(at: home, now: at(11), calendar: cal).map { words.meaning($0, sky, Comfort(), longest: 25, now: at(11)) }
                var all = over { $0.outlook = .init(asked: at(9), news: alert) }; all += over { $0.outlook = .init(asked: at(9), despite: [reason]) }; all += over { $0.miss = .warned([reason], at(9), nil) }
                all += [words.stay(reason).why, words.warning(reason)?.text, turned?.text, turned?.source]; for one in when { all += [one.warning, one.spoken] }
                all.append(words.timed(Timed(leave: at(9), home: at(10), weather: [reason]), now: at(9)).against)
                #expect(all.compactMap(\.self).count > 14 && when.allSatisfy { $0.warning != nil } && turned != nil, "\(all)")
                for line in all.compactMap(\.self) { #expect(line.split(whereSeparator: { !$0.isLetter }).allSatisfy { $0.count < 4 || $0.contains(where: \.isLowercase) }, "\(line)") }
            } }
        }
    }
    @Test func theHeadlineIsTheServicesOwn() throws {
        func said(_ headline: String) throws -> String? { try parsed(",\"parameters\":{\"NWSheadline\":[\"\(headline)\",\"ANOTHER\"]}")?.words }
        #expect(try said(slick) == calmSlick && said("Rain\\n  and\\tWIND  ") == "Rain and WIND")
        #expect(try said("Rain \\u202eDNIW\\u200b\\u0007 and WIND") == "Rain DNIW and WIND", "no letters that nobody sees")
        let name = "Special Weather Statement"
        for headline in [String(repeating: "A", count: 91), "", " ", "...", "SEE WEATHER.GOV/PGH FOR MORE", "CALL 412-555-0100", "HTTP://WEATHER.GOV"] { #expect(try said(headline) == name, "\(headline)") }
        #expect(try said(String(repeating: "A", count: 90)).map(\.count) == 90)
        for none in ["", ",\"parameters\":{}", ",\"parameters\":null", ",\"parameters\":{\"NWSheadline\":\"X\"}", ",\"parameters\":{\"NWSheadline\":[]}"] { #expect(try parsed(none)?.words == name) }
    }
    @Test func theReasonsAreInTheirLanguage() {
        Tongue.$pretend.withValue(.spanish) {
            let words = Words(calendar: cal, locale: Locale(identifier: "es_US"))
            for limit in [Sky.Reason.limit(.rain, isTheirs: false), .limit(.wind, isTheirs: false), .limit(.cold, isTheirs: true), .limit(.cold, isTheirs: false), .limit(.heat, isTheirs: true), .limit(.heat, isTheirs: false)] { #expect(words.stay(limit).why != limit.words && words.stay(limit).source == nil) }
            let warning = Sky.Reason.warning(alert("Wind Advisory", "Moderate", windy)); #expect(words.stay(warning) == (calmWindy, "Servicio meteorológico de EE. UU."), "\(words.stay(warning))")
        }
    }
}
