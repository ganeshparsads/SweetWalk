import Foundation
import Testing
@testable import SweetWalkCore

/// Somebody asks for something that's on at certain hours, and at the time they've picked nobody plays. Then they hear about the next time somebody does, before anything that would do instead.
struct ShowsTests {
    private static let english = Words(calendar: cal, locale: Locale(identifier: "en_US")), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US"))
    /// The three kinds that are on at certain hours, by what somebody types for them.
    struct Stage: Sendable, CustomTestStringConvertible {
        let typed: String, search: String, espanol: String
        var testDescription: String { typed }
        /// The way the app makes a question of what's typed, for somebody who doesn't have it on their list.
        func ask(_ when: Ask.When, within most: Int? = nil) -> Ask {
            let joy = Joy(typed.capitalizedFirst, Joy.known(typed) ?? [])!; return Ask.What.typed(typed, for: joy.want(for: joy.kinds.first)!, within: most).at(when)
        }
    }
    static let stages = [Stage(typed: "live music", search: "live music venue", espanol: "música en vivo"), Stage(typed: "movies", search: "movie theater", espanol: "cine"), Stage(typed: "theater", search: "theater", espanol: "teatro")]
    /// The two where a door without a show is a locked one. A movie theater comes up without a film as well, and MoviesTests has what's different there.
    static let live = [stages[0], stages[2]]
    private static let music = stages[0], jo = "Jo & the Slow Dogs"

    // MARK: A town with a stage in it

    /// What a stage says about itself: a bar that's open from five on, and who plays when, by the clock on its wall.
    private static func says(_ shows: [String: Any]..., whole: Bool = true, by: String = "site", from day: String = "2026-05-12") -> [String: Any] {
        open("17-2", from: day).merging(["on": (whole ? ["whole": true] : [:]).merging(["by": by, "all": shows] as [String: Any]) { $1 }]) { $1 }
    }
    private static func show(_ starts: String, _ name: String = jo, _ more: [String: Any] = [:]) -> [String: Any] { ["name": name, "starts": starts].merging(more) { $1 } }
    /// The stage, and a park and a record shop that would do instead.
    private static func around(_ stage: Stage, _ card: [String: Any]?, minutes: Int = 12, now: Date = at(14), sky: Sky? = nil, busy: [DateInterval] = [], also: [(String, String, Int)] = [], _ more: [String: [String: Any]] = [:]) -> Around {
        let town = Town([(stage.search, "The Cellar", minutes)] + also + [("park", "Heron Park", 9), ("record store", "Corner Market", 7)])
        return Around(town: town, sky: sky ?? clear(from: cal.startOfDay(for: now), hours: 156), busy: busy, now: now, helper: Helper(more.merging(card.map { ["The Cellar": $0] } ?? [:]) { $1 }))
    }
    private static func someone(_ now: Date = at(14), _ change: (inout Stall) -> Void = { _ in }) -> Stall { somebody([], now: now, change) }
    private static func up(_ s: Stall) -> [Outing] { [s.current].compactMap(\.self) + s.others }
    /// Home by eleven, and after dark is fine.
    private static func late(_ s: inout Stall) { s.rules.afterDark = true; s.rules.latestHour = 23 }

    // MARK: W1, W3: the next one comes first

    /// There's one show, tomorrow at 7:50 in the evening. Somebody wants to go right now, and somebody tomorrow afternoon. They're usually home by eight, and before it's dark.
    @Test(arguments: live, [Ask.When.now, .soon, .laterToday, .tomorrow, .tomorrowMorning, .tomorrowAfternoon, .tomorrowFrom(540)]) func theNextShowComesFirst(_ stage: Stage, _ when: Ask.When) async throws {
        let isThatDay = [.tomorrow, .tomorrowFrom(540)].contains(when)
        for seed in 0..<6 as Range<UInt64> {
            var s = Self.someone(); await s.ask(stage.ask(when), Self.around(stage, Self.says(Self.show("2026-05-13T19:50"))), seed: seed)
            let o = try #require(s.current, "\(s.phase)"), show = try #require(o.showing, "\(o.spot.name) and \(line(s) ?? "nothing")"); #expect(o.spot.name == "The Cellar" && show.name == Self.jo && show.starts == at(19, 50, day: 13))
            // In time for it, and not an hour before.
            #expect(o.arrive <= show.starts && o.arrive > show.starts - 3600 && o.home > at(20, day: 13), "there at \(o.arrive)")
            guard case .plays(let quiet, true, at(20, day: 13)?, nil)? = o.miss else { Issue.record("\(String(describing: o.miss))"); continue }
            #expect((quiet == nil) == isThatDay, "\(String(describing: quiet))"); #expect(o.lift == nil && !o.goesNow)
            // What would do instead comes after it. None of it is lost, and none of it is in front.
            #expect(s.others.allSatisfy { $0.showing == nil && $0.spot.name != "The Cellar" }, "\(s.others.map(\.spot.name))"); if !isThatDay { #expect(s.others.contains { ["Heron Park", "Corner Market"].contains($0.spot.name) }, "\(when): \(s.others.map(\.spot.name))") }
        }
    }
    /// "Later today, 5:30 PM at the earliest" is on the slider before anybody has moved it. A show they'd have to leave for at a quarter past isn't that.
    @Test func noShowTheyWouldLeaveForSoonerThanTheSliderSays() async throws {
        let now = at(16, 40); for seed in 0..<6 as Range<UInt64> {
            var s = Self.someone(now, Self.late); let later = try #require(s.choices(at: home, now: now, calendar: cal).first { $0.id == .laterToday }); #expect(later.earliest?.lowerBound == 17 * 60 + 30)
            s.look(for: Self.music.ask(later.when), lifting: later.lift, now: now, calendar: cal); await s.finish(Self.around(Self.music, Self.says(Self.show("2026-05-12T17:30"), Self.show("2026-05-13T19:50", "Side B")), now: now), seed: seed)
            #expect(s.current?.showing?.name == "Side B" && Self.up(s).allSatisfy { $0.leave >= at(17, 30) }, "\(Self.up(s).map { "\($0.spot.name) at \($0.leave)" })")
        }
    }
    /// On each of the next seven days, today among them. What's after that isn't promised to anybody.
    @Test(arguments: stages, 0...7) func itIsOneOfTheNextSevenDays(_ stage: Stage, _ ahead: Int) async throws {
        let day = PlaceCard.Day("2026-05-12")!.ahead(ahead).text; var s = Self.someone(); await s.ask(stage.ask(.now), Self.around(stage, Self.says(Self.show("\(day)T19:50"))))
        #expect((s.current?.showing?.starts == at(19, 50, day: 12 + ahead)) == (ahead < 7), "\(s.current?.spot.name ?? "nothing")"); if ahead == 7 { #expect(line(s)?.contains("in the next seven days") == (stage.typed != "movies"), "\(line(s) ?? "nothing")") }
    }
    /// Seven days from two in the afternoon end at two in the afternoon. One that plays that morning is too far off to go up, and nobody says that there's none.
    @Test(arguments: [("2026-05-19T10:15", false), ("2026-05-19", false), ("2026-05-19T15:00", true)]) func sevenDaysEndOnTheEighth(_ starts: String, _ isNone: Bool) async {
        var s = Self.someone(); await s.ask(Self.music.ask(.now), Self.around(Self.music, Self.says(Self.show(starts, Self.jo, starts.contains("T") ? [:] : ["allDay": true])))); #expect(s.current?.showing == nil)
        #expect(line(s, now: at(14))?.contains(isNone ? "near you in the next seven days." : "near you right now.") == true, "\(line(s, now: at(14)) ?? "nothing")")
    }
    /// The soonest of them goes up, whatever the die says, and the one after it at another place stands beside it before any park does.
    @Test func theSoonestLeadsAndTheNextIsBesideIt() async throws {
        for seed in 0..<8 as Range<UInt64> {
            var s = Self.someone(); await s.ask(Self.music.ask(.now), Self.around(Self.music, Self.says(Self.show("2026-05-14T21:00", "Side B"), Self.show("2026-05-13T19:50")), also: [(Self.music.search, "The Kettle", 5)], ["The Kettle": Self.says(Self.show("2026-05-13T20:30", "Priya’s Piano Hour"))]), seed: seed)
            #expect(Self.up(s).prefix(2).map { $0.showing?.name } == [Self.jo, "Priya’s Piano Hour"], "\(Self.up(s).map(\.spot.name))"); #expect(Self.up(s).count == 3 && Self.up(s)[2].showing == nil)
        }
    }
    /// The one they hear about has what they typed as its name, and so does everything that's said about it later.
    @Test(arguments: stages) func theirOwnHoursStayAsTheyWere(_ stage: Stage) async throws {
        var s = Self.someone { $0.tellsMe = true }; let before = s.rules; await s.ask(stage.ask(.now), Self.around(stage, Self.says(Self.show("2026-05-13T19:50")))); let o = try #require(s.current); #expect(o.showing != nil)
        #expect(s.rules == before && !before.afterDark && before.latestHour == 20); s.yes(now: at(14), calendar: cal); #expect(s.rules == before && s.limits == before, "a yes is only about this walk")
        guard case .going(let plan) = s.phase else { Issue.record("\(s.phase)"); return }; #expect(plan.leave == o.leave && plan.showing == o.showing && plan.called == o.called)
        // The word to leave comes ten minutes before, and says what it's for.
        let nudge = try #require(Self.english.reminders(s, atMost: 3, now: at(14)).first?.nudge); #expect(nudge.at == plan.leave - 600 && nudge.note.title.hasPrefix(stage.typed.capitalizedFirst), "\(nudge)")
        // They go, they're there, and the way home starts when it's over.
        let later = plan.leave; #expect(s.mayLeave(now: later, calendar: cal)); s.wake(now: later, calendar: cal); s.setOff(now: later); #expect(s.phase == .walking(plan, since: later), "\(s.phase)"); #expect(plan.turn == at(20, 10, day: 13), "\(plan.turn)"); s.arrive(now: plan.arrive, calendar: cal); #expect(s.rules == before)
        // The one after that is asked about with their own hours again.
        var next = Self.someone { $0.rules = s.rules }; await next.ask(.minutes(25, .tomorrow), Self.around(stage, nil)); #expect(next.current.map { $0.home <= at(20, day: 13) } == true)
    }
    /// It's only what is in the way that's said: the dark, the hour, both, or nothing.
    @Test func onlyWhatIsInTheWayIsSaid() async throws {
        func miss(_ starts: String, _ change: (inout Rules) -> Void) async -> Miss? { var s = Self.someone { change(&$0.rules) }; await s.ask(Self.music.ask(.tomorrow), Self.around(Self.music, Self.says(Self.show(starts), by: "site"))); #expect(s.current?.showing != nil); return s.current?.miss }
        #expect(await miss("2026-05-13T19:50") { $0.afterDark = true } == .plays(nil, after: at(20, day: 13))); #expect(await miss("2026-05-13T19:50") { $0.latestHour = 23 } == .plays(nil, isDark: true))
        #expect(await miss("2026-05-13T18:00") { _ in } == nil); #expect(await miss("2026-05-13T10:15") { $0.earliestHour = 11 } == .plays(nil, before: at(11, day: 13)))
    }

    // MARK: W2: what the card says

    /// Who, where, which day, what time, how far, and when they'd be home.
    @Test(arguments: stages) func theCardHasAllOfIt(_ stage: Stage) async throws {
        var s = Self.someone(); await s.ask(stage.ask(.now), Self.around(stage, Self.says(Self.show("2026-05-13T19:50", Self.jo, ["ends": "2026-05-13T21:30", "cents": 1500])))); var o = try #require(s.current)
        let words = Self.english; #expect(words.sign(o) == words.sign(stage.typed) && words.title(o) == stage.typed && o.spot.name == "The Cellar")
        #expect(words.facts(o, now: at(14)).map(\.plain) == ["Home by 9:42.", "Jo & the Slow Dogs, tomorrow, 7:50\u{2013}9:30 PM, $15."], "\(words.facts(o, now: at(14)))"); #expect(o.minutes == 12)
        #expect(words.inShort(o) == "You'd be home after dark and after 8.")
        #expect(line(s, now: at(14)) == "For \(stage.typed), we know of nothing that's on near you right now. You'd be home after dark and after 8.", "\(line(s, now: at(14)) ?? "nothing")")
        // The day by its name, when it's a few days off.
        o.showing?.starts = at(19, 50, day: 15); o.showing?.ends = nil; o.leave = at(19, 28, day: 15); #expect(words.says(o, now: at(14))?.plain == "Jo & the Slow Dogs, Friday, 7:50 PM, $15.")
        try Tongue.$pretend.withValue(.spanish) {
            var es = Self.someone(); es.speak(.spanish); es = s; let o = try #require(es.current), words = Self.spanish
            #expect(words.facts(o, now: at(14)).map(\.plain).first == "En casa a las 9:42.", "\(words.facts(o, now: at(14)))"); #expect(words.facts(o, now: at(14)).last?.contains("mañana") == true && words.inShort(o) == "Llegarías a casa de noche y después de las 8.", "\(words.inShort(o) ?? "nothing")")
            #expect(words.above(o, now: at(14))?.about == "Para \(stage.typed), no sabemos de nada programado cerca ahora mismo. Llegarías a casa de noche y después de las 8.", "\(words.above(o, now: at(14))?.about ?? "nothing")")
        }
    }

    // MARK: Whoever says it, it's the same card

    /// The places' own pages say it, or Ticketmaster does. This is how the server writes both down: `test/shelf.mjs` holds it to that.
    @Test(arguments: stages, [Ask.When.now, .tomorrowAfternoon]) func bothWaysLeadToTheSameCard(_ stage: Stage, _ when: Ask.When) async throws {
        // What the two said on 27 December, with the shapes from the server's own tests.
        let site: [String: Any] = ["hours": ["by": "map", "open": [["2026-12-28T17:00", "2026-12-29T02:00"]]], "on": ["by": "site", "whole": true, "all": [["name": "Side B", "starts": "2026-12-28T21:00", "cents": 2000, "url": "https://thecellar.example/side-b"]]] as [String: Any]]
        let sold: [String: Any] = ["hours": ["by": "map", "open": [["2026-12-28T17:00", "2026-12-29T02:00"]]], "on": ["by": "Ticketmaster", "all": [["name": "Side B", "starts": "2026-12-28T21:00", "cents": 2000, "url": "https://www.ticketmaster.com/event/EXAMPLE"], ["name": Self.jo, "starts": "2026-12-29T20:00", "url": "https://www.ticketmaster.com/event/EXAMPLE", "state": "off"], ["name": "Priya’s Piano Hour", "starts": "2026-12-30", "url": "https://www.ticketmaster.com/event/EXAMPLE", "allDay": true]]] as [String: Any]]
        let now = at(14, day: 27, month: 12); var cards: [Outing] = []
        for card in [site, sold] { var s = Self.someone(now); await s.ask(stage.ask(when), Self.around(stage, card, now: now)); cards.append(try #require(s.current, "\(s.phase)")) }
        #expect(cards.allSatisfy { $0.showing?.name == "Side B" && $0.showing?.starts == at(21, day: 28, month: 12) && $0.showing?.cents == 2000 }); #expect(cards[0].leave == cards[1].leave && cards[0].miss == cards[1].miss && cards[0].words == cards[1].words)
        #expect(cards.map(\.showing?.by) == [.site, .tickets]); let said = cards.map { Self.english.facts($0, now: now).map(\.plain) }
        #expect(said[0].last == "Side B, tomorrow, 9 PM, $20." && said[1].last == "Side B, tomorrow, 9 PM, $20. Ticketmaster says so." && said[0].dropLast() == said[1].dropLast(), "\(said)")
    }

    // MARK: W4: only what the stage has said

    /// There's a day and no time. So nobody is told when to leave, when they're home or that it's dark then, and the way on is the page that has it.
    @Test(arguments: stages, [Ask.When.now, .tomorrowAfternoon, .tomorrow]) func withoutAnHourThereIsOnlyTheDay(_ stage: Stage, _ when: Ask.When) async throws {
        for (name, words) in [(Tongue.english, Self.english), (.spanish, Self.spanish)] { try await Tongue.$pretend.withValue(name) {
            var s = Self.someone(); let there = Self.around(stage, Self.says(Self.show("2026-05-13", Self.jo, ["allDay": true])))
            await s.ask(stage.ask(when), there); let o = try #require(s.current); #expect(o.showing?.isAllDay == true && o.spot.name == "The Cellar", "\(o.spot.name)")
            // Nor is it said that it's too late for them, because nobody knows.
            if case .plays? = o.miss { Issue.record("\(o.miss!)") }; #expect((o.miss == nil) == (when != .now), "\(String(describing: o.miss))")
            let all = words.facts(o, now: at(14)) + [words.inShort(o), words.above(o, now: at(14))?.about, words.goodDay(o, now: at(14))].compactMap(\.self); #expect(all.allSatisfy { $0 == words.openUntil(o, now: at(14)) || $0.firstMatch(of: /\d/) == nil }, "a time that nobody has said: \(all)")
            let home = name == .english ? "Home" : "En casa"; #expect(!(all + words.plan(o, now: at(14))).contains { $0.contains(home) }, "nobody knows when it's over: \(all)")
            #expect(all.contains { $0.contains(name == .english ? "tomorrow" : "mañana") }, "\(all)"); #expect(all.contains { $0.contains(name == .english ? "The time is on their page." : "hora") }, "\(all)")
        } }
    }
    /// Somebody is home by five, and the stage opens at five. Without an hour that's still no reason to say that they'd be home too late.
    @Test(arguments: stages) func aDayIsNeverTooLate(_ stage: Stage) async throws {
        var s = Self.someone { $0.rules.latestHour = 17 }; await s.ask(stage.ask(.now), Self.around(stage, Self.says(Self.show("2026-05-13", Self.jo, ["allDay": true]))))
        let o = try #require(s.current); #expect(o.showing?.isAllDay == true && o.home > at(17, day: 13), "\(o.spot.name), home at \(o.home)"); if case .plays? = o.miss { Issue.record("\(o.miss!)") }
    }
    /// It's the page of its own on their site, or else the first one there is, or else whoever sells the tickets. With none of those there's nothing to open.
    @Test func theTimeIsOnTheirPage() {
        func page(_ url: String?, site: String?, isAllDay: Bool = true) -> String? { var o = outing(kind: .place); o.spot.site = site; o.showing = Showing(name: Self.jo, starts: at(0, day: 13), ends: nil, isAllDay: isAllDay, cents: nil, by: .site, url: url); return Origin(startOf: o)?.url.absoluteString }
        #expect(page("https://thecellar.example/jo", site: "https://thecellar.example/") == "https://thecellar.example/jo"); #expect(page(nil, site: "http://thecellar.example/shows") == "https://thecellar.example/shows"); #expect(page("https://somewhere.example/jo", site: "https://thecellar.example/") == "https://thecellar.example/")
        #expect(page("https://www.ticketmaster.com/event/EXAMPLE", site: nil) == "https://www.ticketmaster.com/event/EXAMPLE"); #expect(page("https://somewhere.example/jo", site: nil) == nil && page(nil, site: nil) == nil); #expect(page("https://thecellar.example/jo", site: "https://thecellar.example/", isAllDay: false) == nil, "with a time there's nothing to look up")
    }
    /// One with an hour comes before one that has only the day, on the same day. Nor does a walk that comes by itself lead to one without an hour.
    @Test func anHourComesBeforeADay() async throws {
        var s = Self.someone(); let poster = Self.show("2026-05-13", "Poster show", ["allDay": true])
        await s.ask(Self.music.ask(.now), Self.around(Self.music, Self.says(poster), also: [(Self.music.search, "The Kettle", 5)], ["The Kettle": Self.says(Self.show("2026-05-13T20:30"))])); #expect(Self.up(s).prefix(2).map { $0.showing?.name } == [Self.jo, "Poster show"])
        var o = outing(leave: at(12, day: 13)); o.showing = Showing(name: "Poster show", starts: at(0, day: 13), ends: nil, isAllDay: true, cents: nil, by: .site); var r = SplitMix(1), later = outing(leave: at(12, day: 14)); later.showing = nil
        #expect(s.next(from: .up([o, later], beside: []), now: at(14), calendar: cal, using: &r)?.outing.leave == later.leave); #expect(s.next(from: .up([o], beside: []), now: at(14), calendar: cal, using: &r) == nil)
    }

    // MARK: W5: only what they can get to, on the day it is

    /// They're there before it begins, or it isn't for them. It's as far as they go, by the way they go.
    @Test func onlyWhatTheyCanGetTo() async throws {
        func first(_ starts: String..., minutes: Int = 12, now: Date, most: Int? = nil, state: String? = nil) async -> Outing? {
            var s = Self.someone(now); let shows = starts.enumerated().map { i, starts in Self.show(starts, i == 0 ? Self.jo : "Side B", i == 0 && state != nil ? ["state": state!] : [:]) }
            await s.ask(Self.music.ask(.now, within: most), Self.around(Self.music, open("17-2").merging(["on": ["whole": true, "by": "site", "all": shows] as [String: Any]]) { $1 }, minutes: minutes, now: now)); return s.current
        }
        // It's ten to eight, and it begins at eight. Twelve minutes are too many.
        #expect(await first("2026-05-12T20:00", "2026-05-14T20:00", now: at(19, 50))?.showing?.name == "Side B"); #expect(await first("2026-05-12T20:00", "2026-05-14T20:00", now: at(19, 20))?.showing?.name == Self.jo)
        // Called off is off. Sold out is said, and there's another one.
        #expect(await first("2026-05-13T20:00", "2026-05-14T20:00", now: at(14), state: "off")?.showing?.name == "Side B")
        #expect(await first("2026-05-13T19:50", minutes: 24, now: at(14))?.showing != nil); #expect(await first("2026-05-13T19:50", minutes: 24, now: at(14), most: 15)?.showing == nil)
    }
    /// Just before and after midnight and around the end of the year, "tonight" is tonight and "tomorrow" is tomorrow.
    @Test(arguments: stages) func itIsTheRightDayAroundMidnightAndNewYear(_ stage: Stage) async throws {
        func there(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))! }
        for (now, starts, day) in [
            (there(2026, 12, 30, 23, 50), "2026-12-31T19:30", "tomorrow, 7:30 PM"), (there(2026, 12, 31, 0, 10), "2026-12-31T19:30", "today, 7:30 PM"), (there(2026, 12, 31, 14), "2027-01-01T19:30", "tomorrow, 7:30 PM"), (there(2026, 12, 31, 23, 59), "2027-01-01T19:30", "tomorrow, 7:30 PM"),
            (there(2027, 1, 1, 0, 1), "2027-01-01T19:30", "today, 7:30 PM"), (there(2026, 12, 30, 14), "2027-01-02T19:30", "Saturday, 7:30 PM"), (there(2026, 12, 31, 14), "2026-12-31T21:00", "today, 9 PM"),
        ] {
            let today = PlaceCard.Day(of: now, cal.timeZone).text; var s = Self.someone(now); await s.ask(stage.ask(.now), Self.around(stage, Self.says(Self.show(starts), from: today), now: now)); let o = try #require(s.current)
            // Whether they're open on New Year's Day is something else, and stands after it.
            let said = Self.english.says(o, now: now)?.plain ?? "nothing"; #expect(said == "\(Self.jo), \(day)." || o.leave >= there(2027, 1, 1, 0) && o.leave < there(2027, 1, 2, 0) && said.hasPrefix("\(Self.jo), \(day). "), "at \(now): \(said)"); #expect(line(s, now: now)?.contains("tonight") != true); #expect(o.leave > now && o.home > o.leave)
        }
    }

    // MARK: W6: whoever's out in the evening

    /// Home by eleven, and after dark is fine. Then tonight's show is simply tonight's, and tomorrow has an evening.
    @Test(arguments: stages) func whoeverIsOutInTheEveningGetsItRightAway(_ stage: Stage) async throws {
        let ask = stage.ask(.tonight); var s = Self.someone(at(14), Self.late); await s.ask(ask, Self.around(stage, Self.says(Self.show("2026-05-12T19:50"), Self.show("2026-05-13T19:50", "Side B"))))
        #expect(s.current?.showing?.name == Self.jo && s.current?.miss == nil && line(s) == nil, "\(line(s) ?? "nothing")"); #expect(Self.english.says(try #require(s.current), now: at(14))?.plain == "Jo & the Slow Dogs, 7:50 PM.")
        // The slider for tomorrow goes on as long as their day does, so the evening is on it, and it's the evening they get. What plays before that doesn't go up, also when it's all there is.
        func latest(_ s: Stall) -> Int { s.choices(at: home, now: at(14), calendar: cal).last?.earliest?.upperBound ?? 0 }; let evening = Ask.When.tomorrowFrom(17 * 60), early = Self.show("2026-05-13T14:00", "Side B")
        #expect(latest(s) > 19 * 60 && latest(Self.someone { $0.rules.latestHour = 17 }) < 17 * 60); s = Self.someone(at(14), Self.late); await s.ask(stage.ask(evening), Self.around(stage, Self.says(early, Self.show("2026-05-13T19:50")))); #expect(s.current?.showing?.name == Self.jo && s.current?.miss == nil, "\(s.current?.spot.name ?? "nothing")")
        s = Self.someone(at(14), Self.late); await s.ask(stage.ask(evening), Self.around(stage, Self.says(early))); #expect(s.current != nil && Self.up(s).allSatisfy { $0.showing == nil && $0.leave >= at(17, day: 13) }, "\(Self.up(s).map { "\($0.spot.name) at \($0.leave)" })")
    }

    // MARK: W7: with none in seven days

    /// It's said in one sentence, and then comes what comes now. Nobody hears about anything that's "open", because a stage that's open isn't a band.
    @Test(arguments: live) func withNoneInSevenDaysItSaysSo(_ stage: Stage) async throws {
        for (when, card) in [(Ask.When.now, Self.says()), (.tomorrowAfternoon, Self.says()), (.now, Self.says(Self.show("2026-05-13T19:50", Self.jo, ["state": "off"])))] {
            var s = Self.someone(); await s.ask(stage.ask(when), Self.around(stage, card)); let o = try #require(s.current, "\(s.phase)"); #expect(o.showing == nil && ["Heron Park", "Corner Market"].contains(o.spot.name), "\(o.spot.name)")
            #expect(line(s, now: at(14)) == "For \(stage.typed), we know of nothing that's on near you in the next seven days. This is close by.", "\(line(s, now: at(14)) ?? "nothing")")
            #expect(Tongue.$pretend.withValue(.spanish) { Self.spanish.above(o, now: at(14))?.about } == "Para \(stage.typed), no sabemos de nada programado cerca en los próximos siete días. Esto queda cerca.")
        }
        // A place that only says when it's open has answered as well, and there's still none we know of. Half past eight in the morning is too early for any of them.
        var early = Self.someone(at(8, 30)); await early.ask(stage.ask(.now), Self.around(stage, open("17-23"), now: at(8, 30))); #expect(line(early, now: at(8, 30)) == "For \(stage.typed), we know of nothing that's on near you in the next seven days. This is close by.", "\(line(early, now: at(8, 30)) ?? "nothing")")
        // When its doors are open it goes up itself, and it's up to them to find out who plays.
        var s = Self.someone(); await s.ask(stage.ask(.tomorrowAfternoon), Self.around(stage, open("17-23"))); let o = try #require(s.current); #expect(o.spot.name == "The Cellar" && o.showing == nil && line(s, now: at(14)) == nil && Self.english.facts(o, now: at(14)).contains("Check what's on."), "\(o.spot.name): \(Self.english.facts(o, now: at(14)))")
    }
    /// With one of them still to answer, nobody knows about seven days. Then it's only about the time they meant.
    @Test func sevenDaysAreOnlyClaimedWhenAllOfThemHaveAnswered() async {
        for isAll in [true, false] {
            let town = Town([(Self.music.search, "The Cellar", 12), (Self.music.search, "The Kettle", 5), ("park", "Heron Park", 9)]), says = ["The Cellar": Self.says()].merging(isAll ? ["The Kettle": Self.says()] : [:]) { $1 }
            var s = Self.someone(); await s.ask(Self.music.ask(.now), Around(town: town, sky: clear(from: at(0), hours: 156), now: at(14), helper: Helper(says, theRestIsOpen: false)))
            #expect(line(s, now: at(14)) == "For live music, we know of nothing that's on near you \(isAll ? "in the next seven days" : "right now"). This is close by.", "\(line(s, now: at(14)) ?? "nothing")")
        }
    }
    /// The sentence there was about places that are open is only about those.
    @Test func aKitchenIsStillShutAndAStageIsQuiet() async throws {
        var o = outing(); func about(_ miss: Miss) -> String? { o.miss = miss; return Self.english.above(o, now: at(14))?.about }
        #expect(about(.shut(.open, .now, next: nil, isOther: true)) == "We know of nothing like that open right now. This is close by."); #expect(about(.quiet(.known(nil), .now, next: nil, isOther: true)) == "We know of nothing like that on near you right now. This is close by.")
        #expect(about(.quiet(.known(nil, ahead: true), .now, next: nil, isOther: true)) == "We know of nothing like that on near you in the next seven days. This is close by.")
        #expect(about(.plays(nil, before: at(9))) == "You'd leave before 9." && about(.plays(nil, isDark: true)) == "You'd be home after dark." && about(.plays(nil, after: at(20))) == "You'd be home after 8.")
        Tongue.$pretend.withValue(.spanish) { o.miss = .plays(nil, before: at(9)); #expect(Self.spanish.above(o, now: at(14))?.about == "Saldrías antes de las 9."); o.miss = .plays(nil, isDark: true); #expect(Self.spanish.above(o, now: at(14))?.about == "Llegarías a casa de noche.") }
    }

    // MARK: W8: no more asks

    /// The places, the map and the forecast are asked as often as they were before anybody heard about the next show, with one and without one. What the look does with what they've said costs nobody anything.
    /// The numbers were counted on the version before, in the same town: how often the places are asked, how often the map, and the forecast.
    @Test(arguments: stages, [Ask.When.now, .laterToday, .tomorrowAfternoon]) func itAsksNoMoreOften(_ stage: Stage, _ when: Ask.When) async {
        let all = stage.typed == "live music" ? [2, 8, 3] : [1, 7, 3], before = [when == .now ? all : [1, 2, 3], all]
        for (card, before) in zip([open("17-23"), Self.says(Self.show("2026-05-13T19:50"))], before) {
            let there = Self.around(stage, card); var s = Self.someone(); let n = await s.ask(stage.ask(when), there), asked = [there.helper!.asks.count, n, there.forecasts]
            #expect(zip(asked, before).allSatisfy { $0 <= $1 }, "\(asked), and it was \(before)")
        }
    }

    // MARK: Around it

    /// In the rain there's STAY IN, and the first of the better times to go is the next time somebody plays.
    @Test(arguments: stages) func inTheRainItIsTheFirstOfTheBetterTimes(_ stage: Stage) async throws {
        let wet = clear(hours: 156) { h in if h.start < at(23) { h.rainPct = 90 } }
        for seed in 0..<4 as Range<UInt64> {
            var s = Self.someone(); await s.ask(stage.ask(.laterToday), Self.around(stage, Self.says(Self.show("2026-05-14T19:50")), sky: wet), seed: seed); let first = try #require(s.goodDays.first, "\(s.phase)")
            #expect(first.showing?.starts == at(19, 50, day: 14) && first.spot.name == "The Cellar" && first.words == stage.typed, "\(s.goodDays.map(\.spot.name))"); #expect(s.goodDays.dropFirst().allSatisfy { $0.showing == nil })
        }
        // One in the rain isn't offered at all, and neither is one while they have something on.
        var s = Self.someone(); await s.ask(stage.ask(.now), Self.around(stage, Self.says(Self.show("2026-05-13T19:50"), Self.show("2026-05-14T19:50", "Side B")), sky: clear(hours: 156) { h in if h.start >= at(15, day: 13), h.start < at(23, day: 13) { h.rainPct = 90 } })); #expect(s.current?.showing?.name == "Side B")
        s = Self.someone(); await s.ask(stage.ask(.now), Self.around(stage, Self.says(Self.show("2026-05-13T19:50"), Self.show("2026-05-14T19:50", "Side B")), busy: [DateInterval(start: at(19, day: 13), duration: 7200)])); #expect(s.current?.showing?.name == "Side B")
    }
    /// "Another time" is the next one after it, and "Not in the mood" isn't the same one again.
    @Test func anotherTimeIsTheOneAfterIt() async throws {
        let there = Self.around(Self.music, Self.says(Self.show("2026-05-13T19:50"), Self.show("2026-05-15T19:50", "Side B")), also: [(Self.music.search, "The Kettle", 5)], ["The Kettle": Self.says(Self.show("2026-05-14T20:30", "Priya’s Piano Hour"))])
        var s = Self.someone(); await s.ask(Self.music.ask(.now), there); #expect(s.current?.showing?.name == Self.jo); s.better(.badTime, now: at(14), calendar: cal); await s.finish(there); #expect(s.current?.showing?.name == "Side B" && s.current?.spot.name == "The Cellar", "\(s.current?.showing?.name ?? "nothing")")
    }
    /// Somebody who asks for a park, for a record shop or for nothing in particular hears nothing about a band, also when live music is on their list. Dancing is a class, though a band plays at another place for it.
    @Test func whoeverAsksForSomethingElseGetsThat() async throws {
        let music = want("live music", .place), dancing = Stage(typed: "dancing", search: "dance studio", espanol: "baile"), town = Self.around(Self.music, Self.says(Self.show("2026-05-13T19:50")), also: [(music.lookup.query, "The Cellar", 12), ("dance studio", "The Kettle", 8)])
        func someone() -> Stall { somebody([music, want("a park", .place)], now: at(14)) }
        for ask in [Ask.want(want("a park", .place), .now), .minutes(25, .now), .want(want("a record shop", .place), .laterToday), dancing.ask(.now)] {
            var s = someone(); await s.ask(ask, town); #expect(Self.up(s).allSatisfy { $0.showing == nil } && s.current != nil, "\(ask): \(Self.up(s).map(\.spot.name))")
        }
        var s = someone(); await s.ask(.want(music, .now), town); #expect(s.current?.showing?.name == Self.jo, "the band is there for whoever asks for it")
    }

    // MARK: What they asked for keeps its own words

    /// With all of them having said what's on, and with only some of them, it's about what we know of. "No theater near you" stood over the theater that plays tomorrow.
    @Test(arguments: stages) func nobodySaysThatThereIsNoTheater(_ stage: Stage) async throws {
        for whole in [true, false] {
            var s = Self.someone { Self.late(&$0) }; await s.ask(stage.ask(.now), Self.around(stage, Self.says(Self.show("2026-05-13T19:50"), whole: whole))); #expect(s.current?.showing != nil)
            #expect(line(s, now: at(14))?.hasPrefix("For \(stage.typed), we know of nothing that's on near you right now. This is the next ") == true, "\(line(s, now: at(14)) ?? "nothing")")
        }
    }
    /// Nobody has said that it's cozy there, or that a festival is on. The place goes by what it is.
    @Test(arguments: ["somewhere cozy", "a festival"]) func whatNobodyHasSaidIsNoTitle(_ typed: String) async throws {
        let joy = try #require(Joy(typed, [Joy.Kind("a market", "market")])); var s = somebody([], now: at(12)); await s.ask(Ask.What.typed(typed, for: try #require(joy.want(for: joy.kinds.first))).at(.now), Around(town: Town([("market", "Corner Market", 9)]), now: at(12), helper: Helper(["Corner Market": open("0-23:59")])))
        let o = try #require(s.current, "\(s.phase)"); #expect(o.spot.name == "Corner Market" && o.called == nil && !Self.english.title(o).contains(typed.split(separator: " ").last!), "\(Self.english.title(o))")
    }
    /// Whatever somebody can ask for that has places of its own: the card, the title and everything said about it later has their words, and not the name the first of those places has on a list. What's looked for, and what's learned from it, stays the same.
    @Test(arguments: Joy.prepared.map(\.words)) func theCardHasTheirWords(_ typed: String) async throws {
        let joy = try #require(Joy(typed, Joy.known(typed) ?? [])), kind = try #require(joy.kinds.first), want = try #require(joy.want(for: kind)); #expect(want.words != typed.lowercased())
        for isListed in [false, true] {
            var s = somebody([], now: at(12)) { if isListed { $0.enjoy(joy, joy.kinds) } }; let there = Around(town: Town([(kind.search, "The Cellar", 9)] + (joy.kinds.count > 1 && joy.kinds[1].search != kind.search ? [(joy.kinds[1].search, "Side B", 14)] : [])), now: at(12), helper: Helper(["The Cellar": open("0-23:59"), "Side B": open("0-23:59")]))
            await s.ask(Ask.What.typed(typed.lowercased(), for: isListed ? s.wants.first { $0.joy == joy.id }! : want).at(.now), there); let o = try #require(s.current, "\(s.phase)")
            #expect(o.spot.name == "The Cellar" && o.words == typed.lowercased() && Self.english.title(o) == typed.lowercased() && o.want.words == want.words, "\(o.words) at \(o.spot.name)"); #expect(Self.english.title(of: s) == "\(typed), right now", "\(Self.english.title(of: s))")
            #expect(s.others.allSatisfy { $0.words == $0.want.words && $0.words != typed.lowercased() }, "\(s.others.map(\.words))"); s.yes(now: at(12), calendar: cal); #expect(s.current?.words == typed.lowercased())
            // Saved and opened again it's the same. Without anything typed it goes by the name on the list.
            let file = try JSONEncoder().encode(o); #expect(try JSONDecoder().decode(Outing.self, from: file).words == typed.lowercased()); var plain = somebody([], now: at(12)); await plain.ask(.want(want, .now), there); #expect(plain.current?.words == want.words && plain.current?.called == nil)
        }
    }
    /// Another place for the same thing has their words where it's the same kind of place, and its own name where it isn't: a record shop isn't live music.
    @Test func aRecordShopKeepsItsName() throws {
        let joy = try #require(Joy("Live music", Joy.known("live music") ?? [])); var s = Self.someone { $0.enjoy(joy, joy.kinds) }; s.look(for: Ask.What.typed("live music", for: try #require(joy.want(for: joy.kinds.first))).at(.now), now: at(14), calendar: cal)
        for (search, says) in [("live music venue", "live music"), ("concert hall", "live music"), ("record store", "a record shop")] {
            let kind = try #require(joy.kinds.first { $0.search == search }), want = try #require(joy.want(for: kind)); #expect(s.calling(Outing(want: want, spot: spot("Side B", 12), leave: at(15), hour: clear().hours[15])).words == says)
        }
    }
    /// The color goes by what the card says, and a friend who comes along is in the title once.
    @Test func whoComesAlongIsSaidOnce() async throws {
        var s = Self.someone(); await s.ask(Self.music.ask(.now), Self.around(Self.music, Self.says(Self.show("2026-05-13T19:50")))); var o = try #require(s.current); #expect(o.purpose == .activity)
        o.company = "Maya"; o.called = "live music with Maya"; #expect(Self.english.title(o.with("Maya")) == "live music with Maya", "\(Self.english.title(o.with("Maya")))")
    }
}
