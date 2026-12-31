import Foundation
import Testing
@testable import SweetWalkCore

/// Hardly any movie theater says anywhere when it's open, and most don't say what plays either. Whoever asks for movies is sent to one all the same, and hears that nobody knows.
struct MoviesTests {
    private static let english = Words(calendar: cal, locale: Locale(identifier: "en_US")), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US"))
    private static let stage = ShowsTests.stages[1], unknown = "We don't know what's playing or when.", movies = want("movies", .place), site = "https://thelantern.example/"
    private typealias Says = [String: [String: Any]]
    /// Theaters, by how far they are. What nobody says anything about says nothing here, and a park and a record shop are always there.
    private static func town(_ theaters: [(String, Int)], _ says: Says = [:], now: Date = at(14), sky: Sky? = nil, answers: Bool = true, also: [(String, String, Int)] = [("park", "Heron Park", 9), ("record store", "Corner Market", 7)], streets: Double = 1) -> Around {
        let shops = theaters.map { Town.Shop(search: stage.search, name: $0.0, minutes: $0.1, site: $0.0 == "The Lantern" ? site : nil) } + also.map { Town.Shop(search: $0.0, name: $0.1, minutes: $0.2) }
        return Around(town: Town(shops, streets: streets), sky: sky ?? clear(from: cal.startOfDay(for: now), hours: 168), now: now, helper: Helper(["Corner Market": open("0-23:59", from: PlaceCard.Day(of: now, cal.timeZone).text)].merging(says) { $1 }, answers: answers, theRestIsOpen: false))
    }
    /// Home by eleven, and after dark is fine, unless a test says otherwise.
    private static func ask(_ when: Ask.When, _ there: Around, seed: UInt64 = 5, within most: Int? = nil, list: [Want] = [], _ change: (inout Stall) -> Void = { _ in }, advice: ((Note) -> Advice)? = nil) async -> Stall {
        var s = somebody(list, now: there.now) { $0.rules.afterDark = true; $0.rules.latestHour = 23; change(&$0) }; await s.ask(stage.ask(when, within: most), there, seed: seed, advice: advice); return s
    }
    private static func up(_ s: Stall) -> [Outing] { [s.current].compactMap(\.self) + s.others }
    private static func names(_ s: Stall) -> [String] { up(s).map(\.spot.name) }
    private static func film(_ starts: String, _ name: String = "The Paper Moth", _ more: [String: Any] = [:]) -> [String: Any] { ["name": name, "starts": starts].merging(more) { $1 } }
    private static func both(_ some: [String: Any]...) -> [String: Any] { some.reduce([:]) { $0.merging($1) { $1 } } }

    // MARK: M1: it comes up

    /// Alone and beside other places, whether it was asked and said nothing or nobody could ask. It's between noon and eleven, when films run, and not at any hour.
    @Test(arguments: [Ask.When.now, .soon, .laterToday, .tonight, .tomorrow, .tomorrowAfternoon, .todayFrom(16 * 60), .tomorrowFrom(13 * 60)]) func aTheaterNobodyKnowsTheHoursOfComesUp(_ when: Ask.When) async throws {
        for answers in [true, false] { for also in [[], [("park", "Heron Park", 9), ("record store", "Corner Market", 7)]] {
            let s = await Self.ask(when, Self.town([("The Lantern", 12)], answers: answers, also: also)), o = try #require(s.current, "\(s.phase)")
            #expect(o.spot.name == "The Lantern" && o.miss == nil && o.showing == nil && line(s, now: at(14)) == nil, "\(when): \(Self.names(s)), \(line(s, now: at(14)) ?? "nothing")")
            #expect((12..<23).contains(cal.component(.hour, from: o.arrive)) && cal.isDate(o.leave, inSameDayAs: at(12, day: when.isTomorrow ? 13 : 12)), "\(when): there at \(o.arrive)")
        } }
    }
    @Test func beforeNoonItsTheFirstHourThereIs() async throws {
        for (now, day, why) in [(at(8, 30), 12, "Before 12 is early"), (at(23, 20), 13, "After 11 is late")] {
            let s = await Self.ask(.now, Self.town([("The Lantern", 12)], now: now, also: [])) { $0.rules.earliestHour = 8 }, o = try #require(s.current, "\(s.phase)")
            #expect(o.spot.name == "The Lantern" && o.arrive >= at(12, day: day) && cal.isDate(o.arrive, inSameDayAs: at(12, day: day)) && o.miss != nil, "asked at \(now), there at \(o.arrive)")
            #expect(line(s, now: now) == "\(why) for movies, so this is the next good time.", "\(line(s, now: now) ?? "nothing")")
        }
    }

    // MARK: M2: it doesn't

    /// Shut then, gone for good, moved away, or sold out all day. The park does instead.
    @Test(arguments: [Ask.When.now, .tomorrowAfternoon]) func oneThatIsKnownToBeNoGoodStaysOut(_ when: Ask.When) async throws {
        let day = when == .now ? "2026-05-12" : "2026-05-13", sold = [Self.film("\(day)T14:20", "The Paper Moth", ["state": "sold"]), Self.film("\(day)T18:00", "Side B", ["state": "off"])]
        let away: [String: Any] = ["still": ["is": "gone", "by": "Overture", "at": [{ let at = Self.town([("The Lantern", 12)]).town, dot = at.at(at.shops[0]); return String(format: "%.4f,%.4f", dot.latitude, dot.longitude) }()]] as [String: Any]]
        let shut = when == .now ? open("18:30-23") : open("11-23", on: [0] + Array(2..<8)), gone: [String: Any] = ["still": ["is": "gone", "by": "site"]], soldOut: [String: Any] = ["on": ["by": "site", "all": sold] as [String: Any]]
        for says in [shut, gone, away, soldOut] {
            let s = await Self.ask(when, Self.town([("The Lantern", 12)], ["The Lantern": says])); #expect(!Self.up(s).contains { $0.spot.name == "The Lantern" && $0.miss == nil }, "\(when), \(says): \(Self.names(s))")
        }
        // The one beside it is still there for them.
        let s = await Self.ask(when, Self.town([("The Lantern", 12), ("The Kettle", 15)], ["The Lantern": shut])); #expect(s.current?.spot.name == "The Kettle", "\(Self.names(s))")
    }
    /// On Christmas Day most doors are shut and most movie theaters aren't. It says to check, as it does for any other door, whatever they've said about an ordinary week.
    @Test func onAHolidayItSaysToCheck() async throws {
        let now = at(14, day: 25, month: 12)
        for says in [[:], open("11-23", from: "2026-12-25")] as [[String: Any]] {
            let s = await Self.ask(.now, Self.town([("The Lantern", 12)], ["The Lantern": says], now: now, also: [])), o = try #require(s.current, "\(s.phase)")
            #expect(Self.english.facts(o, now: now) == [Self.unknown, "It's Christmas Day, so check that they're open."], "\(Self.english.facts(o, now: now))"); #expect(Self.english.hours(o, now: now)?.text == "\(Self.unknown) It's Christmas Day, so check that they're open.")
        }
        #expect(await Self.ask(.now, Self.town([("The Lantern", 12)], ["The Lantern": open("18:30-23", from: "2026-12-25")], now: now, also: [])).current?.goesNow != true, "they say themselves that they're shut at two")
    }

    // MARK: M3: what the card says

    /// One sentence, in front, on the other side and on the plan, and it stands alone: nothing about hours, about when it's over, or about anything that's on.
    @Test func theCardSaysThatNobodyKnows() async throws {
        for answers in [true, false] {
            let s = await Self.ask(.now, Self.town([("The Lantern", 12)], answers: answers)), o = try #require(s.current), words = Self.english, now = at(14)
            #expect(words.facts(o, now: now) == [Self.unknown] && words.says(o, now: now) == Self.unknown && words.hours(o, now: now)?.text == Self.unknown && words.hours(o, now: now)?.source == nil, "\(words.facts(o, now: now))")
            #expect(words.atAGlance(o, now: now) == "12 minutes on foot. \(Self.unknown)" && words.plan(o, now: now) == ["Time to go."] && words.nobodySays(o, now: now), "\(words.atAGlance(o, now: now))")
            #expect(!words.glance(nil, words.sayings(o, now: now), [], at: o, now: now).highlights.contains("Something's on!"))
            Tongue.$pretend.withValue(.spanish) { #expect(Self.spanish.facts(o, now: now) == ["No sabemos qué hay en cartelera ni a qué hora."] && Self.spanish.atAGlance(o, now: now).hasSuffix("No sabemos qué hay en cartelera ni a qué hora."), "\(Self.spanish.facts(o, now: now))") }
        }
        // One that says when it's open has its hours there, and what's on is still theirs to check.
        let s = await Self.ask(.now, Self.town([("The Lantern", 12)], ["The Lantern": open("11-23")])), o = try #require(s.current), all = Self.english.facts(o, now: at(14))
        #expect(all.first?.plain == "Open until 11 PM." && all.last == "Check what's on." && !all.contains(Self.unknown), "\(all)")
    }

    // MARK: M4: the way to their times

    /// It's the theater's own first page and nobody else's, and only where nobody has told us the times.
    @Test func theirWebsiteHasTheTimes() {
        func page(_ site: String?, _ words: String = "movies", _ change: (inout Outing) -> Void = { _ in }) -> String? { var o = outing(words, leave: at(14), kind: .place); o.spot.site = site; change(&o); return Origin(timesAt: o, cal)?.url.absoluteString }
        #expect(page(Self.site) == Self.site && page("http://thelantern.example/elm-street") == "https://thelantern.example/elm-street" && page(nil) == nil)
        for site in ["https://" + "www.fandango.com/the-lantern", "https://" + "atomtickets.com/x", "https://www.yelp.com/biz/the-lantern", "https://" + "tickets.veezi.com/x", "https://someone@thelantern.example/", "javascript:alert(1)", "https://10.0.0.1/"] { #expect(page(site) == nil, "\(site)") }
        // The page with all of their showtimes comes before the first one, as long as it's theirs.
        func leads(_ shows: String) -> String? { page(Self.site) { $0.card = card(["pages": ["shows": shows]]) } }
        #expect(leads("https://thelantern.example/showtimes") == "https://thelantern.example/showtimes"); for other in ["https://candles.example/showtimes", "http://thelantern.example/showtimes", "javascript:alert(1)"] { #expect(leads(other) == Self.site, "\(other)") }
        // With a film or with hours there's nothing that has to be looked up, and no other place has a program like that.
        #expect(page(Self.site) { $0.showing = Showing(name: "The Paper Moth", starts: at(14, 20), ends: nil, cents: nil, by: .site) } == nil && page(Self.site) { $0.card = card(open("11-23")) } == nil && page(Self.site, "live music") == nil && page(Self.site, "a bookshop") == nil)
    }
    /// Nobody holds a seat there, calls anybody, or asks whether they've got one, because nobody knows for when. With hours it's as it is anywhere else.
    @Test func nothingIsHeldWhereNobodyKnowsWhen() throws {
        let link = RunnerNews.Link(to: .spot, url: "https://www.eventbrite.com/e/the-lantern", by: "Eventbrite"), call = try #require(card(["call": ["by": "site", "number": ["503", "555", "0142"]]]).call)
        func ahead(_ hours: PlaceCard.Hours?) -> Ahead? {
            var s = AheadTests.plan(Self.movies, times: AheadTests.times, what: "A spot"), o = s.plan!; o.card?.hours = hours; o.card?.ways = [link]; o.card?.call = call; s.phase = .going(o); return s.ahead(now: at(9))
        }
        #expect(ahead(nil) == nil); #expect(ahead(card(open("11-23")).hours) != nil)
    }

    // MARK: M5: which one comes first

    /// The one with a film at a known time, then the one that's open, then the one nobody knows about, however near that is and whatever anybody advises.
    @Test func whatIsKnownComesFirst() async throws {
        let there = Self.town([("The Lantern", 4), ("The Kettle", 17), ("Side B", 20)], ["Side B": ["on": ["by": "site", "all": [Self.film("2026-05-12T14:30")]] as [String: Any]], "The Kettle": open("11-23")])
        func nearestFirst(_ note: Note) -> Advice { Advice(order: note.places.indices.sorted { Note.Far.allCases.firstIndex(of: note.places[$0].far)! < Note.Far.allCases.firstIndex(of: note.places[$1].far)! }.map { $0 + 1 }) }
        for seed in 0..<12 as Range<UInt64> { for advice in [nil, nearestFirst] as [((Note) -> Advice)?] {
            let s = await Self.ask(.now, there, seed: seed, { $0.getHelp(advice != nil) }, advice: advice); #expect(Self.names(s) == ["Side B", "The Kettle", "The Lantern"], "\(Self.names(s))"); #expect(s.current?.showing?.name == "The Paper Moth" && s.current?.miss == nil)
        } }
    }
    /// A film tomorrow night is no reason to say that there's nothing today. The theater that's there now leads, and the film goes beside it.
    @Test func aFilmOnAnotherDayGoesBesideIt() async throws {
        let there = Self.town([("The Lantern", 12), ("Side B", 15)], ["Side B": ["on": ["by": "site", "whole": true, "all": [Self.film("2026-05-13T19:50")]] as [String: Any], "hours": ["by": "map", "open": [["2026-05-13T18:00", "2026-05-13T23:30"]]] as [String: Any]]])
        for seed in 0..<6 as Range<UInt64> {
            let s = await Self.ask(.now, there, seed: seed), film = try #require(s.others.first); #expect(s.current?.spot.name == "The Lantern" && s.current?.miss == nil && line(s, now: at(14)) == nil, "\(Self.names(s))")
            #expect(film.showing?.name == "The Paper Moth" && Self.english.says(film, now: at(14))?.plain == "The Paper Moth, tomorrow, 7:50 PM.", "\(Self.english.says(film, now: at(14)) ?? "nothing")")
        }
    }
    /// What the helper hears about one of these is a kind, how far, when, and that nobody has confirmed it. No name, and nothing about them.
    @Test func whoeverHelpsToChooseHearsThatNobodyKnows() async throws {
        var note: Note?; _ = await Self.ask(.now, Self.town([("The Lantern", 4), ("The Kettle", 12)], ["The Kettle": open("11-23")]), { $0.getHelp(true) }, advice: { note = $0; return Advice(order: []) })
        let places = try #require(note).places.filter { $0.kind == .movies }; #expect(Set(places.map(\.sure)) == [.confirmed, .unconfirmed], "\(places)")
        #expect(!String(decoding: try JSONEncoder().encode(try #require(note)), as: UTF8.self).contains(/Lantern|Kettle/))
    }

    // MARK: M6: what a program doesn't say

    /// A theater lists its talks and its parties, and not that films run all day. All of its page was read, and that's still no word about today. One with a day and no time stays, too.
    @Test(arguments: [Ask.When.now, .tomorrow]) func aProgramWithoutFilmsIsNoNo(_ when: Ask.When) async throws {
        let day = when == .now ? "2026-05-12" : "2026-05-13"
        for (says, isKnown) in [(on(), false), (on(Self.film("2026-05-16T19:00", "A talk")), false), (on(Self.film(day, "The Paper Moth", ["allDay": true])), true)] {
            let s = await Self.ask(when, Self.town([("The Lantern", 12)], ["The Lantern": says])), o = try #require(s.current); #expect(o.spot.name == "The Lantern" && (o.showing != nil) == isKnown, "\(when), \(says): \(Self.names(s))")
            if !isKnown { #expect(o.miss == nil && line(s, now: at(14)) == nil && Self.english.facts(o, now: at(14)) == [Self.unknown], "\(line(s, now: at(14)) ?? "nothing")") }
        }
        // With all of them shut then, nobody says that there's nothing for a week.
        let s = await Self.ask(.now, Self.town([("The Lantern", 12)], ["The Lantern": Self.both(on(), open("18:30-23"))])); #expect(line(s, now: at(14))?.contains("seven days") != true, "\(line(s, now: at(14)) ?? "nothing")")
    }

    // MARK: M7: where somebody plays

    /// A stage without a show and without hours is a locked door, and a program that was read whole with nothing on it is a no. Nobody is sent there, as before.
    @Test(arguments: [ShowsTests.stages[0], ShowsTests.stages[2]], [Ask.When.now, .laterToday, .tonight, .tomorrow]) func aStageStaysAsItWas(_ stage: ShowsTests.Stage, _ when: Ask.When) async {
        for says in [[:], on(), Self.both(on(), open("11-23"))] as [[String: Any]] { for answers in [true, false] {
            let town = Town([(stage.search, "The Cellar", 12), ("park", "Heron Park", 9)]), there = Around(town: town, sky: clear(hours: 168), now: at(14), helper: Helper(["The Cellar": says], answers: answers, theRestIsOpen: false))
            var s = somebody([], now: at(14)) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }; await s.ask(stage.ask(when), there); #expect(!Self.names(s).contains("The Cellar"), "\(when), \(says)")
        } }
    }

    // MARK: M10: in the evening

    /// Whoever wants to be home before dark hears that it's dark out, and one tap lifts that, as for anything else that's open.
    @Test func inTheEveningTheDarkIsWhatIsSaid() async throws {
        let now = at(21), there = Self.town([("The Lantern", 12)], now: now, also: []); func late(_ s: inout Stall) { s.rules.afterDark = false }
        var s = await Self.ask(.now, there, late); let o = try #require(s.current); #expect(o.spot.name == "The Lantern" && !o.goesNow && line(s, now: now) == "It's dark out, so this is the next good time for movies." && o.lift?.dark == true, "\(line(s, now: now) ?? "nothing")")
        s.look(for: s.ask, lifting: o.lift, now: now, calendar: cal); await s.finish(there); #expect(s.current?.goesNow == true && s.current?.spot.name == "The Lantern" && s.current?.miss == nil, "\(s.phase)")
    }

    // MARK: M11: farther, and something else

    /// The only ones are past what they said, a bit or a good bit. It leads to the nearest and says how much farther that is.
    @Test(arguments: [18, 24]) func aBitFartherItSaysHowFar(_ minutes: Int) async throws {
        let s = await Self.ask(.now, Self.town([("The Lantern", minutes)]), within: 15), o = try #require(s.current, "\(s.phase)")
        #expect(o.spot.name == "The Lantern" && Self.english.apart(o, limit: 15) != nil, "\(minutes): \(Self.names(s))")
    }
    /// None within forty minutes. The nearest theater leads all the same, up to an hour, and says how much farther it is. What's close by is beside it. Past an hour there's only that.
    @Test(arguments: [Ask.When.now, .tomorrowFrom(17 * 60)]) func theNearestOneLeadsUpToAnHour(_ when: Ask.When) async throws {
        for (minutes, isThere) in [(38, true), (45, true), (58, true), (70, false)] {
            let s = await Self.ask(when, Self.town([("The Lantern", minutes)]), within: 25), all = Self.up(s), theater = all.first { $0.spot.name == "The Lantern" }
            #expect((theater != nil) == isThere, "\(when), \(minutes): \(Self.names(s))"); if let theater { #expect(Self.english.apart(theater, limit: 25) != nil && theater.minutes == minutes && s.current?.spot.name == "The Lantern", "\(when), \(minutes): \(Self.names(s))") }
        }
    }
    /// The streets are longer than the straight line. A theater that looks like 33 minutes and takes 43 is still the one they get, at the time they asked for and not a day later, whether it's the only one or the first of three.
    @Test(arguments: [Ask.When.now, .tomorrowFrom(17 * 60)], [1, 3]) func aLongerWayThanItLooksIsStillAWay(_ when: Ask.When, _ count: Int) async throws {
        let some = Array([("The Lantern", 33), ("The Kettle", 36), ("Side B", 39)].prefix(count)), s = await Self.ask(when, Self.town(some, streets: 1.3), within: 25), o = try #require(s.current, "\(s.phase)")
        #expect(o.spot.name == "The Lantern" && (41...45).contains(o.minutes) && Self.english.apart(o, limit: 25) != nil && o.miss == nil, "\(when): \(Self.names(s)), \(o.minutes) minutes")
        if when.isTomorrow { #expect(o.leave >= at(17, day: 13) && cal.isDate(o.leave, inSameDayAs: at(12, day: 13)), "\(o.leave)") } else { #expect(o.goesNow) }
    }
    @Test func somethingElseIsTheNextOne() async throws {
        let there = Self.town([("The Lantern", 6), ("The Kettle", 9), ("Side B", 14), ("Second Chapter", 17), ("The Small Hours", 21)])
        var s = await Self.ask(.now, there); let first = Self.names(s); #expect(Set(first).count == 3 && !first.contains("Heron Park"), "\(first)")
        s.better(.notInTheMood, now: at(14), calendar: cal); await s.finish(there); #expect(Self.names(s).first.map { !first.contains($0) && $0 != "Heron Park" } == true, "\(first), and then \(Self.names(s))")
    }

    // MARK: M13: only for whoever wants one

    /// Whoever asked for a band, an arcade or a play isn't sent to a theater that nobody knows anything about. With movies on their list they may be.
    @Test func itNeverStandsInForSomethingElse() async {
        for typed in ["live music", "an arcade", "theater"] { for when in [Ask.When.now, .laterToday, .tomorrow] {
            var s = somebody([], now: at(14)) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }; await s.ask(.want(want(typed, .place), when), Self.town([("The Lantern", 5)])); #expect(!Self.names(s).contains("The Lantern") && s.current != nil, "\(typed): \(Self.names(s))")
        } }
        let s = await { var s = somebody([Self.movies], now: at(14)); await s.ask(.minutes(25, .now), Self.town([("The Lantern", 5)], also: [])); return s }(); #expect(s.current?.spot.name == "The Lantern", "\(s.phase)")
    }
    /// Nothing is planned there by itself, neither as the walk for tomorrow nor for the week, and it's never the coach's idea. One that says when it's open is planned like anything else.
    @Test func nobodyPlansItForThem() async throws {
        for says in [[:], open("11-23")] as [[String: Any]] {
            let there = Self.town([("The Lantern", 12)], ["The Lantern": says], now: at(9), also: []), isKnown = !says.isEmpty; var s = RhythmTests.planned(Rhythm(times: 3), [Self.movies]); let new = await s.plansAhead(there); #expect(new.isEmpty != isKnown, "\(new.map(\.spot.name))")
            let one = somebody([Self.movies]), look = await one.lookAhead(from: home, free: [], there, within: .seconds(600), now: at(9), calendar: cal); #expect((one.next(from: look, free: [], now: at(9), calendar: cal) != nil) == isKnown)
            let o = try #require(await Self.ask(.now, Self.town([("The Lantern", 12)], ["The Lantern": says])).current); #expect(o.hasNoTimes(cal) != isKnown)
        }
    }

    // MARK: M8: a film by its name

    private static let films = ["the new Dune", "the new dune", "Dune movie", "The new Dune movie", "dune movie tonight", "see Dune", "See the Paper Moth", "go see Dune with Maya", "watch Dune", "watch the paper moth", "Watching Dune", "a movie about Dune", "see Dune in IMAX", "see The Paper Place"]
    private static let peliculas = ["ver Dune", "la nueva de Dune", "la nueva película de Dune", "película Dune", "la película de Dune", "quiero ver Dune"]
    /// It leads to a movie theater, is told like one, and is never a search for a place by that name. What a board says is the kind of place, because nobody knows whether that film is on there. Over it stands what they typed.
    @Test func aFilmByItsNameLeadsToAMovieTheater() async throws {
        func leads(_ typed: String) async throws {
            #expect([.toDo, nil].contains(Typed.guess(typed)), "\(typed)")
            for one in [Want.typed(typed, .place), Joy(typed, Joy.known(typed) ?? [])?.want(for: nil)] {
                let one = try #require(one), search = Lookup.rules(for: one); #expect(search == Lookup(query: "movie theater", isGuess: true) && Lookup.known(for: one) == nil && Kind.of(one) == .movies && one.nameable == nil, "\(typed): \(search)")
                let bar = Town.Shop(search: Lookup.asTyped(one).query, name: "Bar Dune", minutes: 3), cinema = Town.Shop(search: "movie theater", name: "The Lantern", minutes: 12)
                var s = somebody([], now: at(14)); await s.ask(.want(one, .now), Around(town: Town([bar, cinema]), now: at(14), helper: Helper(theRestIsOpen: false)))
                let o = try #require(s.current, "\(typed): \(s.phase)"), words = Words(calendar: cal, locale: Tongue.current.locale); #expect(o.spot.name == "The Lantern" && o.kind == .movies && o.miss == nil, "\(typed): \(o.spot.name)")
                let said = [o.want.words, words.says(o, now: at(14)), words.atAGlance(o, now: at(14)), line(s, now: at(14))].compactMap(\.self).joined(separator: " ").lowercased(); #expect(!said.contains("dune") && !said.contains("moth") && !said.contains("paper"), "\(typed): \(said)")
            }
            #expect(Joy.rules(for: typed).map(\.search) == ["movie theater"], "\(typed)")
        }
        for typed in Self.films { try await leads(typed) }
        for typed in Self.peliculas { try await Tongue.$pretend.withValue(.spanish) { try await leads(typed) } }
    }
    /// What the app has a word for is that, also behind "the new" and "see". Several of something are out there to look at, and a name by itself could be anything.
    @Test(arguments: ["the new library", "the new ramen bar", "see the old bridge", "the new dog park", "the new Thai place", "the new spot on Elm", "see some art", "watching birds", "see the orcas", "watch the sunset", "watch planes", "see my sister", "watch the game", "see a show", "a new bookshop", "something new", "Dune", "movies", "a movie", "old movies", "movie posters", "Elm Street Movies", "see the lake", "see live music", "the new exhibit", "the new playground"]) func whatIsNoFilmStaysAsItWas(_ typed: String) {
        #expect(!Film.isNamed(in: typed))
    }
    /// "See Maya" could be somebody, so there they're still asked what it is.
    @Test func seeingSomebodyIsAskedAbout() { #expect(Typed.guess("see Maya") == nil && Typed.guess("see Dune") == nil && Typed.guess("see my sister") == .person && Typed.guess("watch Dune") == .toDo && Typed.guess("see the new Dune") == .toDo) }
    /// A large model hears of a new film last, and takes a moth for something in a garden. The phone knows better, for what they've just typed, for what's on their list, and for something to do. What leaves the phone is what always has.
    @Test func whateverAModelMakesOfItItIsAMovieTheater() throws {
        let odd = Meaning(places: [.communityGarden, .museum, .comicShop]), typed = "the new paper moth"
        var s = somebody([want(typed, .place)]); s.enjoy(Joy("watch the paper moth", Joy.rules(for: "watch the paper moth"))!, []); #expect(Set(s.unread().map(\.wish.words)) == [typed, "watch the paper moth"])
        for one in s.unread() { s.read(one, as: odd) }; #expect(s.wants[0].search == "movie theater" && s.wants[0].means?.then == [] && s.joys[0].kinds.map(\.search) == ["movie theater"])
        let now = want("see the paper moth", .place); s.look(for: .want(now), now: at(14), calendar: cal); s.read(try #require(s.unread().first), as: odd); #expect(s.ask?.want?.search == "movie theater")
        // For anything else its word counts, and somebody who said that it's food means food.
        var other = somebody([want("something weird", .place), want("watch the paper moth")]); for one in other.unread() { other.read(one, as: one.goal == .eat ? Meaning(places: [.bakery], food: ["moth cake"]) : odd) }; #expect(other.wants.map(\.search) == ["community garden", "moth cake"])
        #expect(["see Dune", "the new Dune", "see Dune with Maya"].allSatisfy { Wish($0, .place) == nil } && Wish("Dune movie", .place)?.words == "dune movie")
    }

    // MARK: M9: what is no movie theater

    /// The map says what kind of place each of them is, and has the offices of festivals down as movie theaters.
    @Test func onlyWhatIsAMovieTheaterComesUp() throws {
        let fit = try JSONDecoder().decode(Fit.self, from: Data(contentsOf: repo.appending(path: "shared/places.json"))), found: [(name: String, kind: String?)] = [("The Lantern", "MovieTheater"), ("Heron Concert Hall", "MusicVenue"), ("Elm Street Film Festival", "MovieTheater"), ("Lantern Pictures", nil), ("Elm Street 12", "MovieTheater"), ("Museum of Film", "Museum")]
        #expect(fit.keep(Lookup.rules(for: Self.movies), found) == [0, 4]); #expect(fit.keep(Lookup.rules(for: Self.movies), [found[2]]) == [0], "with nothing else there it's better than nothing")
    }
}
