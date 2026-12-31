import Foundation
import Testing
@testable import SweetWalkCore

/// A mood is where most looks go wrong: no map knows "weird". Here nobody helps, and then somebody does.
struct MoodTests {
    static let english = ["something weird", "something cozy", "somewhere quiet", "somewhere magical", "fun", "beautiful", "something romantic", "adventurous", "somewhere spooky", "peaceful", "playful", "nostalgic", "something liminal", "whimsical", "serene", "somewhere lively", "vibey", "something melancholic", "inspiring",
                          "hygge", "fancy", "somewhere dreamy", "chill", "unexpected", "something wholesome", "somewhere bookish", "eerie", "cheap thrills", "something delightful", "mindful", "cute", "somewhere inspiring", "refreshing"]
    static let spanish = ["algo raro", "algo acogedor", "un sitio tranquilo", "algo romántico", "divertido", "bonito", "un lugar mágico", "aventurero", "algo nostálgico", "relajante", "elegante", "algo inspirador", "misterioso", "alegre", "algo delicioso", "un sitio animado"]
    /// Everything a phone may type into a map without anybody's help, but for what they typed.
    private static let safe = Set(Venue.allCases.map(\.search) + Kind.allCases.compactMap { $0.standIn?.lookup.query })

    /// No answer, no signal, no yes and no model on the phone. Whatever they typed it as, the map hears a kind of place, and there's somewhere to go.
    @Test(arguments: Tongue.allCases) func aMoodNeverGoesOnTheMap(_ tongue: Tongue) async throws {
        let moods = tongue == .spanish ? Self.spanish + Self.english.prefix(4) : Self.english; #expect(Self.english.count + Self.spanish.count >= 45)
        try await Tongue.$pretend.withValue(tongue) {
            for mood in moods { for typed in [Typed.toDo, .place, .food] {
                var s = somebody([]); let new: Want
                if typed == .toDo { let joy = Joy(mood.capitalizedFirst, Joy.rules(for: mood))!; s.enjoy(joy, joy.leads); new = try #require(s.wants.first) } else { new = want(mood, typed.kind); s.add(new) }
                let town = Town([("park", "Heron Park", 9), ("cafe", "The Kettle", 11), ("restaurant", "Slow Pour", 12)]); await s.ask(.want(new), Around(town: town))
                let asked = Set(town.lines.compactMap { if case .search(let lookup, _) = $0 { lookup.query } else { nil } }), own = Gist.words(mood).filter { !Gist.small.contains($0) && !["something", "somewhere", "algo", "sitio", "lugar"].contains($0) }
                #expect(!asked.isEmpty && !asked.contains { search in own.contains { Gist.words(search).contains($0) } }, "\(mood) as \(typed): \(asked.sorted())")
                if typed != .food { #expect(asked.isSubset(of: Self.safe), "\(mood) as \(typed): \(asked.sorted())") }
                guard let o = s.current else { Issue.record("nowhere to go for \(mood) as \(typed): \(s.phase)"); continue }
                // And the sign says what it is. Nobody has checked whether it's weird.
                #expect(!own.contains { Gist.words(o.want.words).contains($0) }, "\(mood) as \(typed): the sign says \(o.want.words)")
            } }
        }
    }
    /// One or two words nobody knows used to count as certain, and went on the map as they were.
    @Test func whatNobodyKnowsIsntCertain() {
        for words in ["liminal", "something liminal", "vibey", "very odd", "somewhere bookish"] { for kind in [Want.Kind.food, .place] { #expect(Lookup.known(for: want(words, kind)) == nil, "\(words)") } }
        // Things are still things, and names are still names.
        for (words, kind, query) in [("dumplings", Want.Kind.food, "dumplings"), ("weird tacos", .food, "tacos"), ("Thai food", .food, "thai food"), ("the zoo", .place, "zoo"), ("a climbing wall", .place, "climbing wall"), ("the Grotto", .place, "Grotto"), ("a bookshop", .place, "bookstore"), ("the lake", .place, "lake")] {
            #expect(Lookup.known(for: want(words, kind))?.query.lowercased() == query.lowercased(), "\(words)")
        }
        #expect(Lookup.known(for: want("somewhere I've never been", .place)) == Lookup(query: "park", newOnly: true), "that's something the phone can keep")
    }

    // MARK: One thing after another

    /// Something weird, which somebody took to mean three kinds of place.
    private func weird(_ places: [Venue] = [.antiqueShop, .arcade, .bookshop]) throws -> Stall { var s = somebody([want("something weird", .place)]); s.read(try #require(s.unread().first), as: Meaning(places: places)); return s }
    private func searches(_ town: Town) -> [String] { town.lines.compactMap { if case .search(let lookup, .foot) = $0 { lookup.query } else { nil } } }

    /// That's how it goes when the rest of their list is what else there is. What they've just typed is looked for all at once, and `DraftsTests` has that.
    @Test func theNextOneIsForWhenTheresNoneOfTheFirst() async throws {
        for (shops, ends, asked) in [([("antique shop", "Second Chapter", 9), ("arcade", "Two Scoops", 7)], "Second Chapter", ["antique shop"]), ([("arcade", "Two Scoops", 7)], "Two Scoops", ["antique shop", "arcade"]),
                                     ([("bookstore", "Crumb & Sons", 7)], "Crumb & Sons", ["antique shop", "arcade", "bookstore"]), ([("antique shop", "Second Chapter", 38), ("arcade", "Two Scoops", 7)], "Two Scoops", ["antique shop", "arcade"])] as [([(String, String, Int)], String, [String])] {
            var s = try weird(); let town = Town(shops), questions = await s.ask(nil, Around(town: town)), ours = Set(["antique shop", "arcade", "bookstore"])
            #expect(s.current?.spot.name == ends && s.others.allSatisfy { $0.minutes <= 40 }, "\(s.phase)"); #expect(searches(town).filter(ours.contains) == asked, "\(searches(town))"); #expect(questions <= Look.most)
        }
    }
    /// The first kind is there, and every one of them says it's shut. Then there may be one of the next that's open.
    @Test func theNextOneIsForWhenTheFirstIsShutToo() async throws {
        let shops = [("antique shop", "Second Chapter", 9), ("arcade", "Two Scoops", 12)]
        for (isOpen, ends) in [(false, "Two Scoops"), (true, "Second Chapter")] {
            var s = try weird(); let helper = Helper(["Second Chapter": isOpen ? open("9-21") : open("9-21", on: 1..<8), "Two Scoops": open("9-21")])
            let questions = await s.ask(.minutes(25, .now), Around(town: Town(shops), now: at(13), helper: helper)); #expect(s.current?.spot.name == ends && questions <= Look.most, "\(isOpen): \(s.phase)")
        }
    }
    /// However long their list is and however little there is around, a look never asks more than it may.
    @Test func theLimitsStay() async throws {
        for n in 1...8 {
            var s = somebody(MoodTests.english.prefix(n).map { want($0, .place) }); for one in s.unread() { s.read(one, as: Meaning(places: [.antiqueShop, .arcade, .comicShop])) }
            for ask in [nil, Ask.minutes(25, .soon), .minutes(40, .now), .want(s.wants[0])] { let town = Town([("comic shop", "Two Scoops", 12)]), n = await s.ask(ask, Around(town: town)); #expect(n <= Look.most && town.questions.count <= Look.most, "\(n) questions") }
        }
    }

    // MARK: What it says

    /// The sign says what kind of place it is. What they typed is on it only if that's what was looked for.
    @Test func aSignClaimsNothingNobodyChecked() async throws {
        let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
        for (typed, kind, places, food, shops, says) in [
            ("something weird", Want.Kind.place, [Venue.arcade], [], [("arcade", "Two Scoops", 9)], "an arcade"), ("something cozy", .food, [], ["ramen"], [("ramen", "Slow Pour", 9)], "noodles"), ("something cozy", .food, [], ["oxtail"], [("oxtail", "Slow Pour", 9)], "something to eat"),
            ("something cozy", .food, [.teaHouse], [], [("tea house", "The Kettle", 9)], "a tea house"), ("mum's lasagna", .food, [.restaurant], ["lasagna"], [("lasagna", "Lucky Fold", 9)], "lasagna"), ("somewhere quiet", .place, [], [], [("park", "Heron Park", 9)], "a park"),
        ] as [(String, Want.Kind, [Venue], [String], [(String, String, Int)], String)] {
            var s = somebody([want(typed, kind)]); if let one = s.unread().first { s.read(one, as: Meaning(places: places, food: food)) }
            await s.ask(.want(s.wants[0]), Around(town: Town(shops))); let o = try #require(s.current, "\(typed)"); #expect(o.want.words == says && o.spot.name == shops[0].1, "\(typed): \(o.want.words)")
            #expect(words.above(o)?.about == nil, "it's what they meant: \(words.above(o)?.about ?? "")"); #expect(s.wants[0].words == typed, "their list keeps their words")
        }
        // And when there's none of it, nobody says there's nothing weird.
        var s = try weird(); await s.ask(.want(s.wants[0]), Around(town: Town([("coffee", "The Kettle", 9)]))); #expect(s.current?.spot.name == "The Kettle" && line(s) == "Nothing like that within 25 minutes. This is close by.", "\(line(s) ?? "nothing")")
    }
}
