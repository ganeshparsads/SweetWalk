import Foundation
import Testing
@testable import SweetWalkCore

/// A place from the wish list that's open and in reach comes before anything else, and the board says where it's from.
struct ListedFirstTests {
    static let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), said = "It's on your Want to go list."
    /// Dumplings and bread on the list, both close by. The names on the wish list are somewhere of their own, and no search ever finds those.
    static let near = [("dumplings", "Lucky Fold", 6), ("bakery", "Crumb & Sons", 9)]
    static func town(_ also: [(String, String, Int)] = []) -> Town { Town(near + also) }
    /// The same place as the town has it, on the wish list.
    static func saved(_ name: String, _ minutes: Int, site: Bool = true) -> SavedPlace {
        let at = town().at(Town.Shop(search: "", name: name, minutes: minutes)); return SavedPlace(Spot(name: name, latitude: at.latitude, longitude: at.longitude, minutes: minutes, site: site ? "https://\(name.lowercased().filter(\.isLetter)).example" : nil), added: SweetWalkCoreTests.at(9))
    }
    /// What led, for each of twelve throws of the dice, and what the board said about it.
    static func leads(_ wishes: [SavedPlace], _ ask: Ask? = .minutes(25, .soon), says: [String: [String: Any]] = [:], also: [(String, String, Int)] = [], now: Date = at(12), _ change: (inout Stall) -> Void = { _ in }) async -> Set<String> {
        var all: Set<String> = []
        for seed in 0..<12 as Range<UInt64> {
            var s = somebody([dumplings, bread], now: now) { s in for wish in wishes { s.save(wish) }; change(&s) }
            await s.ask(ask, Around(town: town(also), sky: clear(hours: 156), now: now, helper: Helper(says)), seed: seed)
            all.insert((s.current?.spot.name ?? "nowhere") + (line(s)?.contains(said) == true ? ", listed" : ""))
        }
        return all
    }

    @Test func itComesFirstAndSaysSo() async {
        for ask in [nil, .minutes(25, .soon), .minutes(25, .now), .minutes(25, .tonight), .minutes(25, .tomorrow)] as [Ask?] {
            #expect(await Self.leads([Self.saved("The Kettle", 14)], ask, says: ["The Kettle": open("8-22")]) == ["The Kettle, listed"], "\(ask.map { "\($0)" } ?? "the daily sign")")
        }
        #expect(!(await Self.leads([])).contains { $0.contains("listed") }, "nothing is from a list that's empty")
        Tongue.$pretend.withValue(.spanish) { var o = outing(); o.isListed = true; #expect(Words(calendar: cal, locale: Locale(identifier: "es_US")).above(o)?.about == "Está en tu lista Quiero ir."); #expect(Self.words.above(o, isPlan: true) == nil, "on a plan it's no news") }
    }
    /// There are others beside it, so it's still a choice.
    @Test func theRestIsBesideIt() async {
        var s = somebody([dumplings, bread], now: at(12)) { $0.save(Self.saved("The Kettle", 14)) }
        await s.ask(.minutes(25, .soon), Around(town: Self.town(), sky: clear(hours: 156), now: at(12), helper: Helper(["The Kettle": open("8-22")])))
        #expect(s.current?.spot.name == "The Kettle" && Set((s.alternatives ?? []).map(\.spot.name)) == ["Lucky Fold", "Crumb & Sons"] && s.alternatives?.contains { $0.isListed == true } == false)
    }
    @Test func aDoorThatsShutDoesntAndNeitherDoesOneThatsTooFar() async {
        let shut = ["The Kettle": open("18-22")], both = [Self.saved("The Kettle", 10), Self.saved("Second Chapter", 16)]
        #expect(!(await Self.leads([both[0]], says: shut)).contains("The Kettle, listed"))
        #expect(await Self.leads(both, says: shut.merging(["Second Chapter": open("10-19")]) { $1 }) == ["Second Chapter, listed"], "then it's the next one on the list")
        #expect(!(await Self.leads([Self.saved("The Kettle", 27)], says: ["The Kettle": open("8-22")])).contains { $0.contains("listed") })
        #expect(!(await Self.leads([Self.saved("The Kettle", 14)], .minutes(10, .soon), says: ["The Kettle": open("8-22")])).contains { $0.contains("listed") }, "ten minutes are ten minutes")
    }
    /// One that has closed for good leads nowhere, whoever says so. The next one on the list does, and nobody asks the way to the closed one again.
    @Test func oneThatHasClosedForGoodNeverLeads() async {
        let gone: [String: Any] = ["hours": ["by": "site", "open": [[String]]()] as [String: Any], "still": ["is": "gone", "by": "site"]], both = [Self.saved("The Kettle", 10), Self.saved("Second Chapter", 16)], says = ["The Kettle": gone, "Second Chapter": open("8-22")]
        #expect(await Self.leads([both[0]], says: says).isSubset(of: ["Lucky Fold", "Crumb & Sons"])); #expect(await Self.leads(both, says: says) == ["Second Chapter, listed"])
        // With nothing else around, one that's open is still something to say, and one that has closed isn't.
        for (wishes, name) in [(both, "Second Chapter"), ([both[0]], nil)] as [([SavedPlace], String?)] {
            let town = Town([(String, String, Int)]()), around = Around(town: town, sky: clear(hours: 156), now: at(12), helper: Helper(says)); var s = somebody([dumplings], now: at(12)) { s in for wish in wishes { s.save(wish) } }
            await s.ask(.minutes(25, .soon), around); #expect(s.current?.spot.name == name && s.closed.map(\.name) == ["The Kettle"], "\(s.phase)"); #expect(s.wishesToLookFor(from: home).map(\.name) == [name].compactMap(\.self))
        }
        // They stood in front of it themselves, and the map has it a few doors along.
        var moved = both[0]; moved.latitude += 0.0005; let key = both[0].key; #expect(moved.isThere(key: key) && !both[1].isThere(key: key))
        #expect(await Self.leads([moved], says: ["The Kettle": open("8-22")]) { $0.isClosed(key, now: at(9)) }.isSubset(of: ["Lucky Fold", "Crumb & Sons"]))
    }
    /// With a walk there planned already, another one is for the next places on the list. That one doesn't take up a question about the way either, because there are only two of those.
    @Test func whereTheyreGoingAnywayDoesntLeadAgain() async {
        func going(to place: SavedPlace) -> Stall.Phase { var o = outing(leave: at(17)); o.spot = Spot(name: place.name, latitude: place.latitude, longitude: place.longitude, minutes: 10, site: place.site); return .going(o) }
        let all = [Self.saved("The Kettle", 10), Self.saved("Second Chapter", 16), Self.saved("Slow Pour", 20)], says = Dictionary(uniqueKeysWithValues: (all.map(\.name) + ["Lucky Fold"]).map { ($0, open("8-22")) })
        #expect(await Self.leads(all, says: says) == ["The Kettle, listed", "Second Chapter, listed"], "the two that are nearest")
        #expect(await Self.leads(all, says: says) { $0.phase = going(to: all[0]) } == ["Second Chapter, listed", "Slow Pour, listed"])
        // One that any search finds as well is only something like the rest, for as long as they're going there.
        let fold = Self.saved("Lucky Fold", 6); #expect(await Self.leads([fold, all[1]], says: says).contains("Lucky Fold, listed")); #expect(await Self.leads([fold, all[1]], says: says) { $0.phase = going(to: fold) } == ["Second Chapter, listed"])
    }
    /// Whoever goes farther than most gets asked the way that far too.
    @Test func farIsAsFarAsTheyGo() async {
        let far = Self.saved("The Kettle", 60), says = ["The Kettle": open("8-22")]
        #expect(await Self.leads([far], .minutes(85, .soon), says: says) { $0.rules.longestWalk = 85 } == ["The Kettle, listed"]); #expect(!(await Self.leads([far], says: says)).contains { $0.contains("listed") })
    }
    /// Without a website nobody can say. Then it's the hours such a place usually has.
    @Test func whereNobodyKnowsTheHoursItsTheUsualOnes() async {
        let quiet = Self.saved("The Kettle", 10, site: false), bakery = Self.saved("Elm Bakery", 10, site: false)
        #expect(await Self.leads([quiet]) == ["The Kettle, listed"]); #expect(!(await Self.leads([quiet], now: at(19)) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }).contains { $0.contains("listed") })
        #expect(await Self.leads([bakery], now: at(9)) == ["Elm Bakery, listed"]); #expect(!(await Self.leads([bakery], now: at(16))).contains { $0.contains("listed") }, "a bakery has sold out by then")
    }
    /// The name isn't a time of day.
    @Test func aSunsetDinerIsOpenForLunch() async {
        #expect(await Self.leads([Self.saved("Sunset Diner", 10)], says: ["Sunset Diner": open("8-22")]) == ["Sunset Diner, listed"]); #expect(want("the sunset", .place).isSunset && !Self.saved("Sunset Diner", 10).want!.isSunset)
    }
    /// Somebody who asks for something gets that. What's on the wish list comes first when it's one of those.
    @Test func whoeverAsksForSomethingGetsThat() async {
        let far = Self.saved("Second Fold", 20), says = ["Second Fold": open("8-22"), "The Kettle": open("8-22")]
        #expect(await Self.leads([Self.saved("The Kettle", 5)], .want(dumplings, .soon), says: says) == ["Lucky Fold"])
        // The search finds three nearer ones, and it's asked about all the same.
        let more = [("dumplings", "Slow Pour", 11), ("dumplings", "Corner Market", 13), ("dumplings", "Second Fold", 20), ("dumplings", "Two Scoops", 23)]
        #expect(await Self.leads([far], .want(dumplings, .soon), says: says, also: more) == ["Second Fold, listed"])
        #expect(await Self.leads([Self.saved("Elm Dumplings", 12)], .want(dumplings, .soon)) == ["Elm Dumplings, listed"], "its name says what it is")
        #expect(await Self.leads([Self.saved("Elm Dumplings", 12)], .want(want("Maya", .person), .soon)).contains { $0.contains("listed") } == false)
    }
    @Test func whereTheresNothingElseItIsWhatThereIs() async {
        var s = somebody([dumplings], now: at(12)) { $0.save(Self.saved("The Kettle", 14)) }
        await s.ask(.minutes(25, .soon), Around(town: Town([(String, String, Int)]()), sky: clear(hours: 156), now: at(12), helper: Helper(["The Kettle": open("8-22")])))
        #expect(s.current?.spot.name == "The Kettle" && line(s) == Self.said)
        var none = somebody([dumplings], now: at(12)) { $0.save(Self.saved("The Kettle", 14)) }
        await none.ask(.minutes(25, .soon), Around(town: Town([(String, String, Int)]()), sky: clear(hours: 156), now: at(12), helper: Helper(["The Kettle": open("18-22")]))); #expect(none.current == nil)
    }
    @Test func onceTheyveBeenThereItsTickedOffAndTakesItsTurn() async {
        let kettle = Self.saved("The Kettle", 14), around = Around(town: Self.town(), sky: clear(hours: 156), now: at(12), helper: Helper(["The Kettle": open("8-22")]))
        var s = somebody([dumplings, bread], now: at(12)) { $0.save(kettle) }; await s.ask(.minutes(25, .soon), around); let o = s.current!
        s.yes(now: at(12), calendar: cal); s.setOff(now: o.leave); s.arrive(now: o.arrive, calendar: cal); s.say(.sweet, now: o.arrive, calendar: cal); s.rate(true, now: o.arrive, calendar: cal)
        #expect(s.wishesDone == [kettle] && s.wishesToGo.isEmpty); await s.ask(.minutes(25, .soon), around); #expect(s.current != nil && s.current?.isListed != true)
        // The map can have the same door a few meters along the next time.
        var moved = kettle; moved.latitude += 0.0009; #expect(s.hasBeen(to: moved)); moved.latitude += 0.002; #expect(!s.hasBeen(to: moved))
    }
    @Test func aNoIsANo() async {
        let around = Around(town: Self.town(), sky: clear(hours: 156), now: at(12), helper: Helper(["The Kettle": open("8-22")]))
        let places = ["a museum", "a pond", "a library", "a garden"], names = ["Elm Museum", "Heron Pond", "Elm Library", "Rose Garden"], rich = Around(town: Self.town(zip(places, names).enumerated().map { (query(for: $1.0), $1.1, 8 + $0) }), sky: clear(hours: 156), now: at(12), helper: Helper(["The Kettle": open("8-22")]))
        for seed in 0..<12 as Range<UInt64> {
            var s = somebody([dumplings, bread] + places.map { want($0, .place) }, now: at(12)) { $0.save(Self.saved("The Kettle", 14)) }
            await s.ask(.minutes(25, .soon), rich, seed: seed); #expect(s.current?.spot.name == "The Kettle"); s.better(.notInTheMood, now: at(12), calendar: cal); await s.finish(rich, seed: seed); #expect(s.current != nil && s.current?.spot.name != "The Kettle", "they wanted something else")
            // Where there's nothing else, the same board comes back, the way it does for any place, and says so.
            var poor = somebody([dumplings, bread], now: at(12)) { $0.save(Self.saved("The Kettle", 14)) }
            await poor.ask(.minutes(25, .soon), around, seed: seed); poor.better(.notInTheMood, now: at(12), calendar: cal); await poor.finish(around, seed: seed); #expect(poor.current?.miss == .again(.notInTheMood) && line(poor)?.hasPrefix(Self.said) == true && Set((poor.alternatives ?? []).map(\.spot.name)) == ["Lucky Fold", "Crumb & Sons"])
        }
        // After a few of those it's on the list and nothing more, and nowhere they never want to go is ever up.
        let id = Self.saved("The Kettle", 14).want!; var tired = somebody([dumplings, bread], now: at(12)) { s in var it = Self.saved("The Kettle", 14); it.id = id.id; s.save(it) }
        tired.refuse(id); await tired.ask(.minutes(25, .soon), around); #expect(tired.current?.spot.name != "The Kettle")
        #expect(!(await Self.leads([Self.saved("The Kettle", 14)], says: ["The Kettle": open("8-22")]) { $0.avoid(Self.saved("The Kettle", 14).key, true) }).contains("The Kettle, listed"))
    }
    /// The next sign was promised for something, and that promise is older.
    @Test func aPromiseIsKept() async {
        #expect(await Self.leads([Self.saved("The Kettle", 14)], nil, says: ["The Kettle": open("8-22")]) { $0.teased = bread.id } == ["Crumb & Sons"])
    }
    /// The list stays here. Whoever helps with choosing hears nothing of what's on it, and still can't put anything before it.
    @Test func theLargeModelHearsNothingOfIt() async {
        var s = somebody([dumplings, bread], now: at(12)) { $0.save(Self.saved("Elm Museum", 14)); $0.getHelp(true) }, heard: [Note] = []
        await s.ask(.minutes(25, .soon), Around(town: Self.town(), sky: clear(hours: 156), now: at(12), helper: Helper(["Elm Museum": open("8-22")]))) { heard.append($0); return Advice(order: Array(1...$0.places.count)) }
        #expect(heard.count == 1 && !heard[0].places.isEmpty && heard[0].places.allSatisfy { $0.kind != .museum }); #expect(s.current?.spot.name == "Elm Museum")
    }
    /// Asking the way to it takes nothing from what a look may ask, second tries and all. For the days ahead it isn't asked at all.
    @Test func itTakesNoMoreQuestions() async {
        let wishes = (0..<6).map { Self.saved("Place \($0)", 10 + $0) }
        for pay in Pay.allCases {
            let town = Self.town(), around = Around(town: town, sky: clear(hours: 156), now: at(12)); var s = somebody([dumplings, bread, want("a pond", .place), want("live music", .place)], now: at(12)) { s in for wish in wishes { s.save(wish) }; s.rules.pay = pay }
            await s.ask(.minutes(25, .soon), around); #expect(town.questions.count <= Look.most - Look.forecast - Look.streets && town.lines.filter { if case .way = $0 { true } else { false } }.count == Stall.mostWishes, "\(pay)")
        }
        let quiet = Self.town(), s = somebody([dumplings], now: at(12)) { $0.save(wishes[0]) }; _ = await s.lookAhead(from: home, free: nil, Around(town: quiet, sky: clear(hours: 156), now: at(12)), within: .seconds(600), now: at(12), calendar: cal)
        #expect(!quiet.lines.isEmpty && quiet.lines.allSatisfy { if case .way = $0 { false } else { true } })
    }
    /// What the weather is in the way of stays what it is, whatever's on a list.
    @Test func theWeatherComesBeforeAnyList() async {
        var s = somebody([dumplings, bread], now: at(12)) { $0.save(Self.saved("The Kettle", 14)) }
        await s.ask(.minutes(25, .soon), Around(town: Self.town(), sky: clear(hours: 156, change: { $0.rainPct = 95 }), now: at(12), helper: Helper(["The Kettle": open("8-22")]))); #expect(s.current == nil)
    }
}
