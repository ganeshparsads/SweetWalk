import Foundation
import Testing
@testable import SweetWalkCore

/// Somebody asked for dumplings next to a Chinatown, and heard that there were none within 25 minutes. A map goes by names, and most places that make them don't have the word in theirs.
struct KitchenTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US"))
    private static var pork: [String: Any] { ["menu": ["all": [["name": "Pork dumplings", "cents": 950]]]] }
    private static var rice: [String: Any] { ["menu": ["whole": true, "all": [["name": "Fried rice", "cents": 1100]]]] }
    private static func both(_ some: [String: Any]...) -> [String: Any] { some.reduce([:]) { $0.merging($1) { $1 } } }
    /// Nobody says it near enough, somebody says it 45 minutes away, and there's a kitchen for it round the corner, and a park.
    private static func town(_ search: String, _ kitchen: String) -> Town { Town([(search, "Corner Market", 45), (kitchen, "Lucky Fold", 9), ("park", "Heron Park", 8)]) }
    private func above(_ o: Outing?, now: Date) -> String? { o.flatMap { words.above($0, now: now)?.about } }

    /// The kitchen comes up at every time they can pick, and the board says no more than anybody knows.
    @Test(arguments: [("dumplings", "dumplings", "chinese restaurant", "a Chinese restaurant"), ("steamed dumplings", "steamed dumplings", "polish restaurant", "a Polish restaurant"), ("ramen", "ramen", "japanese restaurant", "a Japanese restaurant"),
        ("tacos", "tacos", "mexican restaurant", "a Mexican restaurant"), ("bagels", "bagels", "bakery", "a bakery")])
    func whoeverMakesItIsAFairAnswer(_ typed: String, _ search: String, _ kitchen: String, _ called: String) async throws {
        for when in [Ask.When.now, .laterToday, .tomorrowMorning, .tomorrowAfternoon, .tomorrowFrom(600)] {
            let asked = want(typed), town = Self.town(search, kitchen), around = Around(town: town, now: at(11), helper: Helper(["Lucky Fold": open("9-21")]))
            var s = somebody([], now: at(11)); await s.ask(.want(asked, when), around); let o = try #require(s.current, "\(typed), \(when)")
            #expect(o.spot.name == "Lucky Fold" && o.want.words == called && o.want.id == asked.id && words.title(of: s).hasPrefix(typed.capitalizedFirst), "\(typed), \(when): \(o.want.words) at \(o.spot.name)")
            #expect(words.inShort(o) == "They may have \(typed)." && above(o, now: at(11)) == "They may have \(typed). Places like this often do.", "\(typed), \(when): \(above(o, now: at(11)) ?? "nothing")")
            #expect(town.questions.first == "\(search), foot", "what they typed is still asked first")
        }
    }
    /// They're busy at one, and the kitchen that has it is open. It went on to one that only may have it, and said that nothing fits.
    @Test func aFullCalendarIsntTheKitchensFault() async throws {
        func look(_ hours: String) async throws -> (Outing, [String]) {
            let town = Town([("dumplings", "Corner Market", 14), ("chinese restaurant", "Lucky Fold", 9)]); var around = Around(town: town, now: at(12, 20), helper: Helper(["Corner Market": open(hours), "Lucky Fold": open("9-21")])); around.busy = [DateInterval(start: at(13), end: at(14))]
            var s = somebody(now: at(12, 20)); await s.ask(.minutes(25, .now), around); return (try #require(s.current), town.questions)
        }
        let (free, asked) = try await look("9-21"); #expect(free.spot.name == "Corner Market" && free.want.words == "dumplings" && !asked.contains { $0.hasPrefix("chinese") }, "\(free.spot.name): \(asked)")
        let (other, more) = try await look("17-21"); #expect(more.contains { $0.hasPrefix("chinese") }, "with that one shut, a kitchen is worth asking for: \(other.spot.name)")
    }
    /// They have dumplings on their list and want to go right now. The only place for those is shut, or there's none, and a park and a bookshop are open. Another kitchen that's open comes before both.
    @Test(arguments: ["17-21", nil]) func anotherKitchenComesBeforeABookshop(_ hours: String?) async throws {
        let rest = [("dim sum", "The Cellar", 8), ("chinese restaurant", "Lucky Fold", 9), ("park", "Heron Park", 7), (query(for: "a bookshop"), "Second Chapter", 6), ("coffee", "Slow Pour", 5)], shops = (hours == nil ? [] : [("dumplings", "Corner Market", 14)]) + rest
        func look(_ says: [String: String], seed: UInt64) async throws -> (s: Stall, asked: [String]) {
            let town = Town(shops), helper = Helper(says.mapValues { open($0) }.merging(hours.map { ["Corner Market": open($0)] } ?? [:]) { a, _ in a }); var s = somebody(now: at(12, 20))
            let n = await s.ask(.minutes(25, .now), Around(town: town, now: at(12, 20), helper: helper), seed: seed); #expect(n <= Look.atFirst + 3 && n == town.questions.count); return (s, town.questions.filter { $0.hasSuffix(", foot") })
        }
        for seed in 0..<12 as Range<UInt64> {
            // The likeliest is open, and nobody asks for a second.
            let (first, one) = try await look(["The Cellar": "9-21", "Lucky Fold": "9-21"], seed: seed), o = try #require(first.current)
            #expect(o.spot.name == "The Cellar" && o.goesNow && words.inShort(o) == "They may have dumplings." && first.others.count == 2 && first.others.allSatisfy(\.goesNow), "\(o.spot.name), with \(first.others.map(\.spot.name))"); #expect(!one.contains("chinese restaurant, foot"))
            // The likeliest is shut too, so the next one is asked for.
            let (next, two) = try await look(["The Cellar": "17-21", "Lucky Fold": "9-21"], seed: seed); #expect(next.current?.spot.name == "Lucky Fold" && next.current?.goesNow == true && next.current?.want.id == dumplings.id, "\(two): \(next.current?.spot.name ?? "nothing")")
            // Both are shut. Then it's something else after all, and no third one is asked for. Dumplings are still dumplings to whoever hears why there are none.
            let (none, all) = try await look(["The Cellar": "17-21", "Lucky Fold": "17-21"], seed: seed), other = try #require(none.current)
            #expect(other.goesNow && ["Heron Park", "Second Chapter", "Slow Pour"].contains(other.spot.name) && all.filter { $0.contains("restaurant") || $0.contains("dim sum") } == ["dim sum, foot", "chinese restaurant, foot"], "\(other.spot.name): \(all)")
        }
    }
    /// Something of theirs that's open now is what they hear of, and nobody asks for a kitchen.
    @Test func aKitchenIsOnlyForWhoeverHasNothingOfTheirs() async throws {
        let town = Town([("dumplings", "Corner Market", 14), ("dim sum", "Lucky Fold", 9), ("bakery", "Crumb & Sons", 8)]); var s = somebody([dumplings, bread], now: at(12, 20))
        await s.ask(.minutes(25, .now), Around(town: town, now: at(12, 20), helper: Helper(["Corner Market": open("17-21"), "Crumb & Sons": open("9-21")]))); #expect(s.current?.spot.name == "Crumb & Sons" && !town.questions.contains("dim sum, foot"), "\(town.questions)")
    }
    /// Of two things in turn the first is looked for, and the card says what became of the other.
    @Test func theSecondThingIsSaid() async throws {
        func card(_ typed: String, _ kind: Want.Kind = .place) async throws -> Outing {
            var s = somebody([], now: at(11)); await s.ask(.want(try #require(Want.typed(typed, kind)), .now), Around(town: Town([("park", "Heron Park", 8), ("tacos", "Lucky Fold", 9)]), now: at(11), helper: Helper(["Lucky Fold": open("9-21")])))
            return try #require(s.current, "\(typed)")
        }
        let park = try await card("a park and then an ice cream"); #expect(park.spot.name == "Heron Park" && park.want.words == "a park" && words.inShort(park) == "Then an ice cream." && above(park, now: at(11)) == "An ice cream comes after this. Ask for it then.")
        let long = try await card("tacos and then a walk along the river", .food); #expect(long.spot.name == "Lucky Fold" && words.inShort(long) == "The first of two." && above(long, now: at(11))?.hasPrefix("A walk along the river comes after this.") == true)
        #expect(words.inShort(try await card("a park")) == nil)
        try await Tongue.$pretend.withValue(.spanish) { let o = try await card("un parque y luego un helado"); #expect(spanish.inShort(o) == "Luego, un helado." && spanish.above(o, now: at(11))?.about == "Un helado viene después. Pídelo entonces.") }
    }
    /// Nobody has said that a festival is on. It was offered for tomorrow, at a market.
    @Test(arguments: ["a festival", "street fairs", "a food festival", "Christmas markets", "fireworks"]) func aFestivalIsOnlyAMarket(_ typed: String) async throws {
        let town = Town([("market", "Corner Market", 8), ("park", "Heron Park", 9)]), joy = try #require(Joy(typed, Joy.known(typed) ?? []))
        for want in [Want.typed(typed, .place), joy.want(for: joy.kinds.first)].compactMap(\.self) {
            var s = somebody([], now: at(11)); await s.ask(.want(want, .now), Around(town: town, now: at(11), helper: Helper(["Corner Market": open("9-21")]))); let o = try #require(s.current, "\(want)")
            #expect(["a market", "a park"].contains(o.want.words) && !words.title(o).lowercased().contains("fest"), "\(typed): \(o.want.words)")
        }
    }
    /// With one near that says so, nobody asks for anything else.
    @Test func theThingItselfComesFirst() async throws {
        let town = Town([("dumplings", "Corner Market", 14), ("dim sum", "Lucky Fold", 9), ("chinese restaurant", "Slow Pour", 7)]); var s = somebody(); await s.ask(.want(dumplings, .now), Around(town: town, now: at(12)))
        #expect(s.current?.spot.name == "Corner Market" && line(s) == nil && !town.questions.contains("dim sum, foot"))
        // In front there's only so much room, and all of it is behind.
        var long = somebody([]); await long.ask(.want(want("steamed pork dumplings"), .now), Around(town: Self.town("steamed pork dumplings", "dim sum"), now: at(12))); let o = try #require(long.current)
        #expect(o.spot.name == "Lucky Fold" && words.inShort(o) == "They may have it." && line(long) == "They may have steamed pork dumplings. Places like this often do.", "\(line(long) ?? "nothing")")
        // The likeliest kitchen is asked for before the next.
        let other = Town([("dim sum", "Lucky Fold", 19), ("chinese restaurant", "Slow Pour", 7)]); s = somebody(); await s.ask(.want(dumplings, .now), Around(town: other, now: at(12)))
        #expect(s.current?.spot.name == "Lucky Fold" && s.current?.want.words == "dim sum" && line(s)?.hasPrefix("They may have dumplings.") == true && !other.questions.contains("chinese restaurant, foot"))
    }
    /// Once a menu has it, that's what the board says. One without it says that too, and then nobody hopes for it any more.
    @Test func aMenuKnowsBetter() async throws {
        func up(_ says: [String: Any]) async throws -> Outing { var s = somebody(); await s.ask(.want(dumplings, .now), Around(town: Self.town("dumplings", "chinese restaurant"), now: at(12), helper: Helper(["Lucky Fold": Self.both(open("11-21"), says)]))); return try #require(s.current) }
        let has = try await up(Self.pork); #expect(has.spot.name == "Lucky Fold" && words.above(has) == nil && words.inShort(has) == nil && words.sayings(has, now: at(12)).contains { $0.text == "Pork dumplings, $9.50, from their menu." })
        let not = try await up(Self.rice); #expect(not.spot.name != "Lucky Fold" || words.above(not) == nil && words.sayings(not, now: at(12)).contains { $0.text == "Their menu doesn't have dumplings." })
        // The helper is sent for dumplings, and not for a restaurant.
        #expect(RunnerAsk.Trip(has).want == "dumplings" && RunnerAsk.Trip(has).place.name == "Lucky Fold")
    }
    /// Doors that are shut then are there all the same. The board says that, says when the first one opens, and has that time beside it.
    @Test(arguments: ["dumplings", "ramen", "tacos", "bagels"]) func whatsShutThenIsNotMissing(_ typed: String) async throws {
        let shops = [(typed, "Lucky Fold", 9), (typed, "Corner Market", 13), ("park", "Heron Park", 8), ("dim sum", "The Cellar", 6)], says = ["Lucky Fold": open("17-21"), "Corner Market": open("18-21"), "The Cellar": open("9-21")]
        func look(_ when: Ask.When) async -> Stall { var s = somebody([], now: at(10)); await s.ask(.want(want(typed), when), Around(town: Town(shops), now: at(10), helper: Helper(says))); return s }
        let s = await look(.tomorrowMorning), o = try #require(s.current), first = try #require(s.others.first)
        #expect(o.spot.name == "Heron Park" && words.inShort(o) == "Something else nearby."); #expect(above(o, now: at(10)) == "For \(typed), everything near you is shut tomorrow morning. This is close by. The first one opens tomorrow at 5:00.")
        #expect(first.spot.name == "Lucky Fold" && (at(17, day: 13)...at(17, 30, day: 13)).contains(first.arrive), "\(first.spot.name) at \(first.arrive)"); #expect(above(first, now: at(10)) == "For \(typed), everything near you is shut tomorrow morning. This is the next good time.")
        // Nobody who wants to go right now is shown five o'clock beside it. They hear it.
        let now = await look(.now); #expect(above(now.current, now: at(10)) == "For \(typed), everything near you is shut right now. This is close by. The first one opens at 5:00." && now.others.allSatisfy(\.goesNow))
    }
    /// The café is shut by then, and there's a park two minutes away. That's no walk to put up, and it fits in the light. The board said that they'd be home after dark, and with that lifted it said the same.
    @Test func theDarkIsntBlamedForWhatFitsInTheLight() async throws {
        let coffee = want("good coffee"), park = want("a park", .place), there = Around(town: Town([(coffee.lookup.query, "The Cellar", 9), ("park", "Heron Park", 2)]), now: at(10), helper: Helper(["The Cellar": open("9-15")]))
        for when in [Ask.When.tonight, .tomorrowFrom(990)] {
            var s = somebody([coffee, park], now: at(10)); await s.ask(.minutes(25, when), there); let o = try #require(s.current, "\(when): \(s.phase)")
            #expect(o.spot.name == "The Cellar" && o.miss == .time(when) && o.lift == nil, "\(when): \(o.spot.name) at \(o.leave), \(o.miss.map { "\($0)" } ?? "nothing"), \(o.card?.today.map { "\($0)" } ?? "no hours")")
        }
    }
    private static func saysShut(_ s: Stall) -> Bool { switch s.nothingFits?.inside { case .shut?, .quiet?: true; default: false } }
    /// They leave from half past three on, never in the evening, and it opens at five. Then it isn't shut from half past three on. It's their part of the day that has no time for it.
    @Test func whatOpensOnceTheirPartOfTheDayIsOverIsntShut() async throws {
        for when in [Ask.When.tomorrowFrom(930), .tomorrowAfternoon] {
            var s = somebody([], now: at(10)) { $0.rules.parts = [.afternoon] }; await s.ask(.want(dumplings, when), Around(town: Town([("dumplings", "Lucky Fold", 9)]), now: at(10), helper: Helper(["Lucky Fold": open("18-21")])))
            #expect(s.phase == .closed(.time) && !Self.saysShut(s), "\(when): \(s.phase), \(s.nothingFits.map { "\($0)" } ?? "nothing")")
        }
    }
    /// The likeliest kitchen is shut then, and the next one has closed for good. So the first one counts again, with what it says, and there's still a park.
    @Test func oneThatsGoneForGoodIsNoReasonToForgetTheOneBefore() async throws {
        let town = Town([("dim sum", "The Cellar", 8), ("chinese restaurant", "Lucky Fold", 9), ("park", "Heron Park", 7)]), helper = Helper(["The Cellar": open("17-21"), "Lucky Fold": ["still": ["is": "gone", "by": "site"]]])
        var s = somebody([], now: at(12, 20)); await s.ask(.want(dumplings, .now), Around(town: town, now: at(12, 20), helper: helper)); #expect(town.questions.contains("chinese restaurant, foot"), "\(town.questions)")
        let o = try #require(s.current, "\(s.phase)"); #expect(o.spot.name == "Heron Park" && o.goesNow && above(o, now: at(12, 20))?.hasSuffix("The first one opens at 5:00.") == true, "\(o.spot.name): \(above(o, now: at(12, 20)) ?? "nothing")")
    }
    /// Where nobody makes it at all, looking for kitchens takes nothing away from what would do instead: all of that is still looked for, and nobody guesses how far it is.
    @Test func hopingLeavesEnoughQuestions() async throws {
        for pay in [Pay.foot, .either] {
            let shops = [("noodles", "Elm Street Noodles", 38), ("soup", "The Kettle", 37), ("sushi", "Slow Pour", 36), ("park", "Heron Park", 39)], town = Town(shops.map { Town.Shop(search: $0.0, name: $0.1, minutes: $0.2, way: pay.ways.last!) }); var s = somebody { $0.rules.pay = pay }; await s.ask(.want(dumplings, .now), Around(town: town, now: at(12)))
            let kitchens = town.questions.filter { $0.contains("restaurant") || $0.contains("dim sum") }; #expect((1...4).contains(kitchens.count) && Set(kitchens).count == kitchens.count, "\(pay): \(kitchens)")
            #expect(Kind.mostLiked.allSatisfy { kind in town.questions.contains { $0.hasPrefix("\(kind.standIn!.lookup.query), ") } }, "\(pay): \(town.questions)")
        }
    }
    /// They liked the kitchen and want it later, so it's that one again. By then the map has a likelier one that's near, and that changes nothing.
    @Test func anotherTimeIsForTheSameKitchen() async throws {
        var around = Around(town: Town([("chinese restaurant", "Lucky Fold", 9), ("dim sum", "Corner Market", 38)]), now: at(12)), s = somebody(now: at(12)); await s.ask(.want(dumplings, .now), around); let first = try #require(s.current); #expect(first.spot.name == "Lucky Fold")
        around.town = Town([("chinese restaurant", "Lucky Fold", 9), ("dim sum", "Corner Market", 8)]); around.lately = Lately(); s.better(.badTime, now: at(12), calendar: cal); await s.finish(around); let later = try #require(s.current)
        #expect(later.spot == first.spot && later.leave > first.leave && later.want.words == "a Chinese restaurant" && words.inShort(later) == "They may have dumplings.")
    }
    /// What was saved before anybody hoped for anything still opens, and a wish somebody had to read promises nothing it didn't promise before.
    @Test func onlyWhatWeKnowIsHopedFor() throws {
        #expect(try JSONDecoder().decode(Want.Means.self, from: Data(#"{"then":["museum"]}"#.utf8)) == .init(then: ["museum"]))
        var read = want("something warm"); read.search = "ramen"; read.means = .init(then: ["japanese restaurant"], wish: Wish("something warm", .food)); #expect(read.placed(by: Lookup(query: "japanese restaurant", foodOnly: true, isGuess: true)).means?.hoped == nil)
        for want in Kind.standIns { #expect(want.lookup.then.isEmpty, "\(want.words) is ours, and there are others of those") }
        #expect(Lookup.rules(for: want("a really good croissant")).query == "bakery" && Lookup.rules(for: want("bread")).query == "bakery" && Lookup.rules(for: want("a fresh bagel")).query == "bagels")
    }
    @Test func alsoInSpanish() async throws {
        try await Tongue.$pretend.withValue(.spanish) {
            var s = somebody([]); await s.ask(.want(want("tacos"), .now), Around(town: Self.town("tacos", "mexican restaurant"), now: at(12))); let o = try #require(s.current)
            #expect(o.want.words == "un restaurante mexicano" && spanish.inShort(o) == "Quizá tengan tacos." && spanish.above(o)?.about == "Quizá tengan tacos. En sitios así suele haber.", "\(o.want.words), \(spanish.above(o)?.about ?? "nothing")")
        }
    }
}
