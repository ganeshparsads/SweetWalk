import Foundation
import Testing
@testable import SweetWalkCore

/// The counts from Apple's map.
struct Counted: Decodable {
    var cities: [String], found: [String: Int]
    static let shared = try! JSONDecoder().decode(Counted.self, from: Data(contentsOf: repo.appending(path: "docs/joys.json")))
    /// Whether the map finds a real one in at least four of five cities.
    static func isFound(_ search: String) -> Bool { shared.found[search] ?? 0 >= 4 }
}

struct PastimeTests {
    @Test func everyLineLeadsToOneToThreePlacesOnTheList() {
        #expect(Pastime.lines.count > 100 && Pastime.names.count > 1000)
        for line in Pastime.lines { #expect((1...Venue.most).contains(line.at.count) && Set(line.at).count == line.at.count, "\(line.names)") }
    }
    @Test func nothingIsThereTwice() {
        var seen: [String: String] = [:]
        for line in Pastime.lines.map({ ($0.names, $0.spanish) }) + Pastime.named.map({ ($0.names, $0.spanish) }) {
            // The same word in both languages, like "salsa", is one name.
            for key in Set([line.0, line.1].flatMap { $0.split(separator: ",") }.map { Gist($0.trimmingCharacters(in: .whitespaces)).whole }) {
                #expect(seen[key] == nil, "\(key) is in \(seen[key] ?? "") and in \(line.0)"); seen[key] = line.0
            }
        }
        // Shorter forms of the names don't get in each other's way either.
        for (name, at) in Pastime.names { #expect(Pastime.at(name) == at, "\(name)") }
        for (name, at) in Pastime.ownNames { #expect(Pastime.itsOwn(name)?.search == at.search, "\(name)") }
        #expect(Gist.vague.allSatisfy { Pastime.exactly($0) != nil }, "a word that means little next to another still means something by itself")
    }

    @Test(arguments: [
        ("birding", [.park, .trail]), ("bird watching", [.park, .trail]), ("Birdwatching", [.park, .trail]), ("watching birds", [.park, .trail]), ("Watching the birds", [.park, .trail]), ("birds", [.park, .trail]), ("drawing birds", [.park, .trail]),
        ("Knit", [.cafe, .library, .communityCenter]), ("knitting", [.cafe, .library, .communityCenter]), ("knitting with my sister", [.cafe, .library, .communityCenter]), ("knitting club", [.cafe, .library, .communityCenter]),
        ("crossword", [.cafe, .library, .park]), ("Crosswords", [.cafe, .library, .park]), ("doing crossword puzzles", [.cafe, .library, .park]), ("sailing", [.marina]), ("Boats", [.marina]), ("the ocean", [.marina, .park]),
        ("a run", [.trail, .park]), ("running", [.trail, .park]), ("swim lessons", [.pool]), ("a concert", [.musicVenue, .recordShop]), ("movie night", [.cinema]), ("a movie", [.cinema]), ("baking brownies", [.bakery, .groceryStore, .farmersMarket]),
        ("street photography", [.landmark, .park, .gallery]), ("stamp collecting", [.postOffice, .cafe]), ("collecting stamps", [.postOffice, .cafe]), ("rock music", [.musicVenue, .recordShop]), ("D&D", [.comicShop, .cafe]), ("the library", [.library]),
        // What people say when they mean something else than the words do.
        ("hidden gems", [.trail, .park, .landmark]), ("game day", [.sportsBar, .stadium]), ("a movie marathon", [.cinema]), ("beer gardens", [.brewery, .pub]), ("playing pool", [.pub, .sportsBar]), ("the pool", [.pool]),
        ("walking tours", [.landmark, .museum, .statue]), ("running errands", [.groceryStore, .postOffice, .market]), ("a good view", [.park, .landmark]), ("hanging out with Sam", [.cafe, .pub, .park]), ("rocks", [.museum]), ("praying", [.park, .church]),
        ("a show", [.theater]), ("somewhere cozy", [.cafe, .library, .pub]), ("surprise me", [.landmark, .park, .museum]), ("idk", [.landmark, .park, .museum]), ("a boxing class", [.martialArts, .gym]),
        // Nobody lists everything there is to learn, and there's a place for learning.
        ("learning Japanese", [.library, .campus, .cafe]), ("practicing my French", [.library, .campus, .cafe]), ("a Japanese class", [.communityCenter, .library, .campus]),
    ] as [(String, [Venue])]) func whateverPeopleTypeFindsIt(_ words: String, _ places: [Venue]) { #expect(Joy.known(words) == places.map(\.kind)) }

    @Test(arguments: [
        ("observar aves", [.park, .trail]), ("Ver pájaros", [.park, .trail]), ("pajaros", [.park, .trail]), ("tejer", [.cafe, .library, .communityCenter]), ("crucigramas", [.cafe, .library, .park]), ("ajedrez", [.cafe, .park, .library]), ("jugar ajedrez", [.cafe, .park, .library]),
        ("hornear pan", [.bakery, .groceryStore, .farmersMarket]), ("correr", [.trail, .park]), ("clases de guitarra", [.musicShop, .musicVenue]), ("una película", [.cinema]), ("bailar salsa", [.danceStudio, .musicVenue]), ("pescar", [.marina]), ("la biblioteca", [.library]), ("clases de japonés", [.communityCenter, .library, .campus]), ("aprender japonés", [.library, .campus, .cafe]), ("sorpréndeme", [.landmark, .park, .museum]),
    ] as [(String, [Venue])]) func soDoesSpanish(_ words: String, _ places: [Venue]) {
        Tongue.$pretend.withValue(.spanish) { #expect(Joy.known(words) == places.map(\.kind) && places.allSatisfy { !$0.there.hasPrefix("at ") }) }
    }

    /// Words that look like others. Each of these went somewhere silly at some point.
    @Test func whatItSoundsLikeIsntWhatItIs() {
        #expect(Joy.known("coffee table books") == [Venue.library, .bookshop, .cafe].map(\.kind), "not a café's menu")
        #expect(Joy.known("rock painting") == [Venue.artShop, .gallery, .park].map(\.kind), "not a loud room")
        #expect(Joy.known("water polo") == [Venue.pool.kind] && Joy.known("water skiing") == nil, "water is a marina only by itself")
        for words in ["model trains", "classic cars", "glass blowing", "sports cars", "a hammock", "hang gliding", "painted rocks", "drag shows", "rain boots"] { #expect(Joy.known(words) == nil, "\(words): nobody thought of that, and a guess would be a wrong one") }
    }
    /// What has a kind of place all its own goes there or nowhere. A bowler isn't sent to an arcade.
    @Test func whatHasAPlaceOfItsOwnGoesThere() {
        #expect(Joy.known("Bowling with Maya") == [.init("at a bowling alley", "bowling alley")] && ["the zoo", "elephants"].allSatisfy { Joy.known($0) == [.init("at a zoo", "zoo")] } && Joy.known("a haircut") == [.init("at a hair salon", "hair salon")])
        #expect(Lookup.rules(for: want("the beach", .place)).query == "beach" && Lookup.rules(for: want("a day at the beach", .place)).query == "beach")
        for line in Pastime.named { #expect(Venue(search: line.search) == nil && !Counted.isFound(line.search), "\(line.search) is on the list, so it belongs in the table") }
        #expect(Joy.known("skydiving") == nil, "no walk leads there")
        for (words, search) in [("Mosques", "mosque"), ("Islam", "mosque"), ("the synagogue", "synagogue"), ("Hindu temples", "temple"), ("Buddhism", "temple")] { #expect(Joy.known(words)?.map(\.search) == [search], "\(words): not a church") }
        Tongue.$pretend.withValue(.spanish) { #expect(Lookup.rules(for: want("una mezquita", .place)).query == "mosque" && Joy.known("templos")?.map(\.words) == ["en un templo"]) }
    }
}

struct VenueTests {
    /// Four of five cities, or it's not on the list.
    @Test func everyPlaceOnTheListIsReal() {
        #expect((55...70).contains(Venue.allCases.count) && Counted.shared.cities.count == 5)
        for venue in Venue.allCases { #expect(Counted.isFound(venue.search), "\(venue.search): \(Counted.shared.found[venue.search] ?? 0) of five") }
        #expect(Set(Venue.allCases.map(\.name)).count == Venue.allCases.count && Set(Venue.allCases.map(\.search)).count == Venue.allCases.count && Set(Venue.allThere).count == Venue.allCases.count)
    }
    @Test func eachIsSaidTwoWays() {
        for venue in Venue.allCases {
            #expect(venue.name.hasPrefix("a ") || venue.name.hasPrefix("an "))
            #expect(["at", "in", "on", "by"].contains(venue.there.prefix { $0 != " " }) && venue.there.hasSuffix(venue.name), "\(venue.there)")
            Tongue.$pretend.withValue(.spanish) { #expect(venue.words != venue.name && venue.there.hasSuffix(venue.words) && venue.kind.search == venue.search, "\(venue.there)") }
        }
    }
    /// The sign says bird watching whatever a model answers, and it goes to a park or nowhere.
    @Test func aModelCanOnlyPickFromTheList() {
        #expect(Venue.picked(from: ["a park", "a trail"]) == [.park, .trail])
        #expect(Venue.picked(from: ["a shaded area and a glance", "forest or glade", "riverbank or path", "Park", "park"]) == [], "names that aren't on it")
        #expect(Venue.picked(from: ["You could try a park, or a trail along the river."]) == [], "a sentence")
        #expect(Venue.picked(from: []) == [] && Venue.picked(from: ["", "\n"]) == [], "nothing at all")
        #expect(Venue.picked(from: ["a park", " a park\n", "a trail", "a hide", "a pub", "a marina"]) == [.park, .trail, .pub], "once each, and three at most")
        #expect(Joy.onTheList([.init("a shaded area and a glance", "forest or glade"), .init("a leafy glade", "park"), .init("the woods", "park")]) == [.init("at a park", "park")], "in the list's words, whatever came with it")
        for venue in Venue.allCases { #expect(Venue.picked(from: [venue.name]) == [venue]) }
    }
    @Test func aKindOfPlaceSaysWhatItIs() {
        // Whoever helps choosing is told only the kind, and these are the ones it has no word for.
        let vague = Venue.allCases.filter { Kind.of(Want("falconry", .place, joy: UUID(), search: $0.search)!) == .somewhere }
        #expect(Set(vague) == [.landmark, .statue, .campus, .church, .communityCenter, .gym, .martialArts, .spa], "\(vague)")
        for venue in Venue.allCases where venue.isFood { #expect(Kind.of(Want("falconry", .place, joy: UUID(), search: venue.search)!).isFood, "\(venue)") }
    }
}

/// Where the map is sent for a wish that isn't something to do.
struct LookupTests {
    @Test(arguments: [
        ("the water", .place, "marina"), ("the library", .place, "public library"), ("a quiet library", .place, "public library"), ("a bookshop", .place, "bookstore"), ("the sea", .place, "beach"), ("bird watching", .place, "park"), ("yoga in the park", .place, "yoga studio"), ("somewhere quiet", .place, "park"),
        ("a lake", .place, "lake"), ("the river", .place, "river"), ("the view at sunset", .place, "park"), ("a bench by the river", .place, "park"), ("a café near the library", .place, "cafe"),
        ("the kids", .person, "playground"), ("Maya", .person, "park"), ("a friend", .person, "cafe"),
        ("coffee with Maya", .food, "coffee"), ("the best burger in town", .food, "burger"), ("a glass of wine", .food, "wine"), ("a pizza place", .food, "pizza"), ("eating tacos", .food, "tacos"), ("pasta with Maya", .food, "pasta"), ("pasta", .food, "grocery store"),
    ] as [(String, Want.Kind, String)]) func theMapIsAskedForWhatItKnows(_ words: String, _ kind: Want.Kind, _ query: String) { #expect(Lookup.rules(for: want(words, kind)).query == query) }

    /// Only then does a model get to pick, and only from the list. A name is never something to pick for.
    @Test func itKnowsWhenItDoesntKnow() {
        for (words, kind) in [("the Grotto", .place), ("Forest Park", .place), ("dumplings", .food), ("Maya", .person), ("my cousin from out of town", .person), ("a lake", .place), ("a park I've never seen", .place)] as [(String, Want.Kind)] { #expect(Lookup.known(for: want(words, kind)) != nil, "\(words)") }
        for (words, kind) in [("whatever the locals line up for", .food), ("wherever old men argue about politics", .place)] as [(String, Want.Kind)] { #expect(Lookup.known(for: want(words, kind)) == nil, "\(words)") }
        #expect(Venue.allCases.filter(\.isFood).allSatisfy(Venue.withFood.contains) && !Venue.withFood.contains(.park) && !Venue.withFood.contains(.musicVenue), "something to eat isn't looked for in a park")
    }
}

/// Something typed, from the list to the sign and to what it was for. Their words all the way, and places a map knows underneath.
struct TypedJoyTests {
    let birds = Joy("Bird watching", Joy.known("bird watching")!)!
    /// The first morning of somebody who typed it at setup.
    private func morning(_ joy: Joy? = nil) -> Stall {
        var s = Stall(now: at(9), secret: secret); s.answerJoys(now: at(9)); s.add(dumplings); let joy = joy ?? birds; s.enjoy(joy, joy.kinds)
        s.trade([Swap("scrolling")], calendar: cal); s.look(now: at(9), calendar: cal); return s
    }
    private func signs(_ s: Stall, day: Int = 12) -> [Outing] { s.wants.map { Outing(want: $0, spot: $0.search == "park" ? spot("Heron Park", 22) : $0.search == "trail" ? spot("Heron Pond", 14) : spot(), leave: at(12, 30, day: day), hour: clear(hours: 96).hours[12]) } }

    @Test func theSignThePlanThePairAndTheEndAllSayTheirWords() throws {
        var s = morning(), r = SplitMix(2); let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
        #expect(s.wants.map(\.words) == ["dumplings", "bird watching", "bird watching"] && s.wants.map(\.search) == [nil, "park", "trail"])
        s.found(.success(signs(s).filter { $0.want.joy != nil }), now: at(9), calendar: cal, using: &r)
        let o = try #require(s.current)
        #expect(words.sign(o) == ["BIRD WATCHING"] && words.spoken(o) == "Bird watching, \(o.minutes) minutes on foot" && words.facts(o, now: at(9)).count == 1)
        s.yes(now: at(9), calendar: cal)
        #expect(words.nudge(o, now: at(9)).title == "Bird watching" && words.arrival(o).title == "Bird watching" && words.invitation(o, now: at(9)).hasPrefix("Bird watching? "))
        s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal); s.say(.sweet, now: at(12, 46), calendar: cal); s.tookItsPlace(true, now: at(12, 46))
        #expect(s.crate[0].words == "bird watching" && s.crate[0].insteadOf == "scrolling" && words.earned(s.crate[0]) == "\(o.minutes) minutes for bird watching")
        #expect(s.place(at: o.spot, calendar: cal)?.usual == "bird watching")
    }
    /// "Somewhere for it" is only for a list that has the kinds in it by name.
    @Test func whateverIsPickedReadyKeepsItsOwnNames() {
        let music = Joy("live music", Joy.known("live music")!)!, s = morning(music)
        #expect(music.isReady && s.wants.map(\.words) == ["dumplings", "a small stage", "a loud room", "a record shop"] && s.listed == s.wants)
    }
    @Test func theyCanTakeAPlaceOffAndPutItBack() {
        var s = morning(); let park = s.wants[1].id
        s.enjoy(birds, [birds.kinds[0]]); #expect(s.taken(birds) == [.init("at a park", "park")] && s.wants.map(\.id) == [dumplings.id, park], "what's left keeps what was learned about it")
        s.enjoy(birds, birds.kinds); #expect(s.taken(birds) == birds.kinds && s.wants[1].id == park)
        s.enjoy(birds, []); #expect(s.wants == [dumplings] && s.joys == [birds])
        s.drop(birds); #expect(s.joys.isEmpty)
    }
    /// The phone's own model takes a moment. Until then it's on the list by its words, and nothing is lost when the app is closed.
    @Test func itsOnTheListBeforeItsPlacesAreKnown() throws {
        let falconry = Joy("Falconry", Joy.known("falconry") ?? [])!; var s = morning(falconry); let waiting = s.wants[1]
        #expect(waiting.words == "falconry" && waiting.search == nil && s.joys == [falconry] && Lookup.known(for: waiting) == nil && Lookup.rules(for: waiting).query == "park", "without a model it's where most people like to go")
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))
        var opened = falconry; opened.kinds = [Venue.park, .trail].map(\.kind); s.enjoy(opened, opened.kinds)
        #expect(s.wants.map(\.search) == [nil, "park", "trail"] && s.wants[1].id == waiting.id && Set(s.wants.dropFirst().map(\.words)) == ["falconry"], "the one that was there got the first place")
        // Put down as a place first and corrected afterwards, it's still one thing.
        var corrected = Stall(now: at(9), secret: secret); corrected.add(want("bird watching", .place)); let was = corrected.wants[0].id
        corrected.enjoy(birds, birds.kinds); #expect(corrected.wants.map(\.search) == ["park", "trail"] && corrected.wants[0].id == was)
    }
    /// So typing it twice finds the one that's there, and a chip knows it's picked in either language.
    @Test func itGoesByItsNameHoweverItsTyped() {
        let climbing = Joy("Climbing", Joy.known("climbing")!)!
        for words in ["bird watching", " BIRD  watching! "] { #expect(birds.isCalled(words)) }; for words in ["birds", "", " "] { #expect(!birds.isCalled(words)) }
        for words in Tongue.names(of: "Climbing") + ["climbing "] { #expect(climbing.isCalled(words)) }; #expect(Tongue.names(of: "Climbing").count == 2 && !climbing.isCalled("Yoga"))
    }
    @Test func aListShowsItOnce() {
        let s = morning(); #expect(s.listed.map(\.words) == ["dumplings", "bird watching"] && s.wants.count == 3)
    }
    /// Asked for by name, it's looked for everywhere it could happen.
    @Test func askingForItLooksInEveryPlace() {
        var s = morning(), r = SplitMix(5); s.look(for: .want(s.wants[1]), now: at(9), calendar: cal)
        #expect(Set(s.toLookFor(atMost: 4, using: &r).map(\.search)) == ["park", "trail"])
        s.look(for: .want(dumplings), now: at(9), calendar: cal); #expect(s.toLookFor(atMost: 4, using: &r) == [dumplings])
    }
    /// The same sign twice running is the same sign, even if the second one leads somewhere else.
    @Test func notTheSameWordsTwoDaysRunning() throws {
        for seed in 0..<30 as Range<UInt64> {
            var s = morning(), r = SplitMix(seed)
            s.found(.success(signs(s).filter { $0.want.search == "park" }), now: at(9), calendar: cal, using: &r); #expect(s.current?.want.words == "bird watching")
            s.yes(now: at(9), calendar: cal); s.changeOfPlan(now: at(10))
            // The trail hasn't been up yet. It still waits a day: in what's promised for tomorrow, in what's looked for first, and on the sign.
            #expect(s.tease(now: at(20), calendar: cal, using: &r)?.want == dumplings)
            s.look(now: at(9, 0, day: 13), calendar: cal); #expect(s.toLookFor(atMost: 4, using: &r).first == dumplings)
            s.found(.success(signs(s, day: 13)), now: at(9, 0, day: 13), calendar: cal, using: &r); #expect(s.current?.want == dumplings)
        }
    }
    @Test func whatTheMapCantFindOfItIsScarce() {
        var s = morning(); s.searched(Dictionary(uniqueKeysWithValues: s.wants.dropFirst().map { ($0.id, false) })); #expect(s.scarce == [birds.id])
        s.searched([s.wants[1].id: true]); #expect(s.scarce.isEmpty)
    }
    /// It can go down well in one place and not in another, so what it thinks says which.
    @Test func whatItThinksSaysWhere() {
        var s = morning(); let trail = s.wants[2]
        for day in 13...20 { s.look(now: at(9, 0, day: day), calendar: cal); s.putUp(Outing(want: trail, spot: spot("Heron Pond"), leave: at(12, 30, day: day), hour: clear().hours[12]), now: at(9, 0, day: day)); s.yes(now: at(9, 0, day: day), calendar: cal); s.changeOfPlan(now: at(9, 1, day: day)) }
        #expect(s.hunches.map(\.words).contains("You'll go out for bird watching on a trail."), "\(s.hunches.map(\.words))")
    }
}
