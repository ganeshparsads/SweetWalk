import Foundation
import Testing
@testable import SweetWalkCore

/// "Every place we recommend is proven open." Whatever road a suggestion comes by, a door is only on it when somebody says that it's open for as long as they'd be there.
/// So this walks all of them, in a town where some places say when they're open, some are shut, and some say nothing.
struct ProvenTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    /// How many of each road ended on a board with something on it, and whatever was up there without a word about when it's open.
    private struct Seen { var boards: [String: Int] = [:], wrong: [String] = [], doors = 0 }
    private static let kinds = ["park", "coffee", "bakery", "bookshop", "dumplings", "noodles", "ice cream", "museum", "library", "bar", "asian restaurant", "live music venue", "antique store", "garden", "cafe"]

    /// Three of each, near and less near. Every third says nothing, every third is only open for some hours, and the rest is open at the usual ones.
    private static func town(_ seed: UInt64) -> (shops: [(String, String, Int)], says: [String: [String: Any]]) {
        var r = SplitMix(seed &* 31 &+ 7), shops: [(String, String, Int)] = [], says: [String: [String: Any]] = [:]
        for (i, search) in Self.kinds.enumerated() { for n in 0..<3 {
            let name = "\(search.capitalized) \(n + 1)"; shops.append((search, name, Int.random(in: 3...24, using: &r)))
            switch (i + n + Int(seed)) % 3 {
            case 0: break
            case 1: says[name] = open(["7-11", "11-15", "17-23", "12-20"].randomElement(using: &r)!)
            default: says[name] = usualHours(Kind.named(in: search) ?? .somewhere, from: PlaceCard.Day(of: at(9), cal.timeZone))
            }
        } }
        return (shops, says)
    }
    /// In this town only the parks have none.
    private static func hasDoor(_ o: Outing) -> Bool { !o.spot.name.hasPrefix("Park ") }
    /// Worked out again from what the place itself said, and by nothing the look has made of it.
    private static func isProven(_ o: Outing, _ says: [String: [String: Any]]) -> Bool {
        guard hasDoor(o) else { return true }
        guard let open = (says[o.spot.name]?["hours"] as? [String: Any])?["open"] as? [[String]] else { return false }
        let form = DateFormatter(); form.locale = Locale(identifier: "en_US_POSIX"); form.timeZone = cal.timeZone; form.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return open.contains { form.date(from: $0[0])! <= o.arrive && o.arrive + 20 * 60 <= form.date(from: $0[1])! }
    }
    private func look(at s: Stall, by road: String, _ says: [String: [String: Any]], _ seen: inout Seen, now: Date) {
        check(([s.current].compactMap(\.self) + s.others), by: road, says, &seen, now: now)
    }
    private func check(_ all: [Outing], by road: String, _ says: [String: [String: Any]], _ seen: inout Seen, now: Date) {
        if !all.isEmpty { seen.boards[road, default: 0] += 1 }
        for o in all {
            let facts = words.facts(o, now: now); if Self.hasDoor(o) { seen.doors += 1 }
            if !Self.isProven(o, says) { seen.wrong.append("\(road): \(o.spot.name) at \(words.time(o.arrive))") }
            if facts.contains(where: { $0.contains("hours") }) || Self.hasDoor(o) && facts.first?.hasPrefix("Open ") != true { seen.wrong.append("\(road): \(o.spot.name) says \(facts)") }
        }
    }

    @Test(arguments: 0..<6 as Range<UInt64>) func whateverRoadItComesBy(_ seed: UInt64) async throws {
        let (shops, says) = Self.town(seed); var seen = Seen()
        func around(_ now: Date, _ sky: Sky? = clear(from: at(0), hours: 156)) -> Around { Around(town: Town(shops), sky: sky, now: now, helper: Helper(says, theRestIsOpen: false)) }
        func person(_ now: Date, _ change: (inout Stall) -> Void = { _ in }) -> Stall { somebody([dumplings, want("a bookshop", .place), want("a park", .place)], now: now) { $0.rules.afterDark = true; $0.rules.latestHour = 23; change(&$0) } }
        for now in [at(9), at(13, 30), at(18)] {
            // Minutes, for each time there is to pick, and what's on their list.
            for when in [Ask.When.now, .soon, .laterToday, .tonight, .tomorrow] { var s = person(now); await s.ask(.minutes(25, when), around(now), seed: seed); look(at: s, by: "minutes", says, &seen, now: now) }
            var list = person(now); await list.ask(nil, around(now), seed: seed); look(at: list, by: "the list", says, &seen, now: now)
            // A mood, and what they've typed.
            for mood in ["something weird", "somewhere cozy"] { var s = person(now); await s.ask(.want(want(mood, .place), .now), around(now), seed: seed); look(at: s, by: "a mood", says, &seen, now: now) }
            for typed in ["dumplings", "ice cream", "live music"] { for when in [Ask.When.now, .tomorrow] {
                var s = person(now); await s.ask(.want(want(typed), when), around(now), seed: seed); look(at: s, by: "typed words", says, &seen, now: now)
                // "None of these", with each reason there is, twice in a row.
                for (reason, road) in [(Taste.Reason.notInTheMood, "something different"), (.tooFar, "closer"), (.badTime, "another time"), (.gone, "closed for good")] {
                    var no = s; for turn in 1...2 { guard no.current != nil else { break }; no.better(reason, now: now, calendar: cal); await no.finish(around(now), seed: seed + UInt64(turn)); look(at: no, by: road, says, &seen, now: now) }
                }
            } }
            // "A friend" is met at a café, and that has a door too.
            for when in [Ask.When.now, .tomorrow] { let friend = want("a friend", .person); var s = person(now) { $0.add(friend) }; await s.ask(.want(friend, when), around(now), seed: seed); look(at: s, by: "a friend", says, &seen, now: now) }
            // With a friend.
            var two = person(now) { $0.go(withFriend: true) }; await two.ask(.minutes(25, .soon), around(now), seed: seed); look(at: two, by: "with a friend", says, &seen, now: now)
            // "Let's go" an hour later. What was open then may have shut, and then it's looked for again.
            var go = person(now); await go.ask(.minutes(25, .now), around(now), seed: seed)
            if go.current?.goesNow == true {
                let later = now + 3600; go.goNow(clear(from: at(0), hours: 156), busy: [], now: later, calendar: cal)
                if case .walking(let o, _) = go.phase { #expect(Self.isProven(o, says), "\(o.spot.name) at \(later)"); seen.boards["let's go", default: 0] += 1 } else { await go.finish(around(later), seed: seed); look(at: go, by: "let's go", says, &seen, now: later) }
            }
            // The next walk of the day, and the look nobody asked for.
            let s = person(now) { $0.tellsMe = true }, ahead = await s.lookAhead(from: home, free: nil, around(now), within: .seconds(600), now: now, calendar: cal)
            if let next = s.next(from: ahead, free: nil, now: now, calendar: cal) { check([next.outing] + next.others, by: "the next walk", says, &seen, now: now) }
            var quiet = s; await quiet.lookByItself(around(now)); if let next = quiet.foundAhead(now: now) { check([next.outing] + next.others, by: "the look nobody asked for", says, &seen, now: now) }
            // The weather turns on a plan, and there's another day for it, and what else was up.
            var plan = person(now); await plan.ask(.minutes(25, .soon), around(now), seed: seed); plan.yes(now: now, calendar: cal)
            if plan.plan != nil {
                var r = SplitMix(seed); plan.check(clear(from: at(0), hours: 156) { $0.rainPct = $0.start < at(0, day: 13) ? 95 : 0 }, asked: now, busy: [], at: home, now: now, calendar: cal, using: &r)
                check(plan.goodDays, by: "another day for a plan", says, &seen, now: now); if plan.hasTurned { plan.seeOthers(now: now); look(at: plan, by: "what else was up", says, &seen, now: now) }
            }
        }
        #expect(seen.wrong.isEmpty, "\(seen.wrong.count) wrong, such as\n\(seen.wrong.prefix(12).joined(separator: "\n"))"); #expect(seen.doors > 100, "\(seen.doors)")
        for road in ["minutes", "the list", "a mood", "typed words", "something different", "closer", "another time", "closed for good", "a friend", "with a friend", "let's go", "the next walk", "the look nobody asked for", "another day for a plan"] { #expect(seen.boards[road, default: 0] > 0, "never: \(road), only \(seen.boards)") }
    }

    // MARK: When nothing is

    /// Nobody in town says when they're open. There's a park, and it says honestly why it's that.
    @Test func whereNobodySaysAnythingTheresAlwaysSomethingOutdoors() async {
        let shops = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 14), ("coffee", "Slow Pour", 5), ("park", "Heron Park", 9)]
        for ask in [Ask.want(dumplings), .want(dumplings, .now), .want(dumplings, .laterToday), .want(dumplings, .tomorrow), .minutes(25, .now), .minutes(25, .soon)] { for seed in 0..<8 as Range<UInt64> {
            var s = somebody(now: at(12)); await s.ask(ask, Around(town: Town(shops), now: at(12), helper: Helper(theRestIsOpen: false)), seed: seed); #expect(s.current?.spot.name == "Heron Park" && s.others.allSatisfy { $0.spot.name == "Heron Park" }, "\(ask): \(s.current?.spot.name ?? "nothing")")
            if let o = s.current, words.above(o) != nil || ask.want != nil { let above = words.above(o)?.about ?? ""; #expect(above.contains("open") && !above.contains("shut"), "\(ask): \(above)"); #expect(words.inShort(o) == "Something else nearby.") }
        } }
    }
    /// Everybody's looks at websites are counted together, and one day they're used up. What the helper answers then is in shared/cards.json: only what a map file has. So on a street where nothing was read before, a kitchen that the map has hours for still goes up, otherwise it's something outdoors, and nothing is called shut.
    @Test(arguments: [Ask.want(dumplings, .now), .want(dumplings, .laterToday), .minutes(25, .now), .minutes(25, .soon), .minutes(25, .laterToday)]) func whenTheDaysAsksAreUsedUp(_ ask: Ask) async throws {
        let file = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../shared/cards.json"))) as! [String: Any]
        let answer = try #require((file["answers"] as! [[String: Any]]).first { ($0["about"] as! String).contains("used up") }?["answer"] as? [String: Any]), cards = answer["cards"] as! [Any]; #expect(answer["more"] == nil && cards.count { $0 is NSNull } == cards.count - 1)
        // The same answer, with hours for the days of this test.
        let map = open("11-21", by: "map"), street = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 14), ("noodles", "Elm Street Noodles", 8), ("coffee", "Slow Pour", 5)], park = [("park", "Heron Park", 9)]
        for (shops, says, only) in [(street + park, ["Corner Market": map], Set(["Corner Market", "Heron Park"])), (street + park, [:], ["Heron Park"]), (street, [:], [])] as [([(String, String, Int)], [String: [String: Any]], Set<String>)] { for seed in 0..<6 as Range<UInt64> {
            let helper = Helper(says, theRestIsOpen: false), around = Around(town: Town(shops), now: at(12), helper: helper); var s = somebody(now: at(12)); await s.ask(ask, around, seed: seed); let up = [s.current].compactMap(\.self) + s.others
            #expect(Set(up.map(\.spot.name)).isSubset(of: only) && up.isEmpty == only.isEmpty, "\(ask): \(up.map(\.spot.name)), \(s.phase)"); if ask.want != nil, !says.isEmpty { #expect(s.current?.spot.name == "Corner Market") }
            for o in up { let said = ([words.above(o, now: at(12))?.about, words.inShort(o)].compactMap(\.self) + words.facts(o, now: at(12)).map(\.plain)).joined(separator: " "); #expect(!said.lowercased().contains("shut") && !said.contains("closed"), "\(ask): \(said)") }
            if s.phase == .closed(.time) { let said = words.nothingFits(s, now: at(12)); #expect(said.hasPrefix("We know of nothing") && !said.contains("shut"), "\(ask): \(said)") }
        } }
    }
    /// Something close to it is round the corner and says nothing either. Then it's the rest of what most people like that's looked for, and a park isn't all there is to that.
    @Test func theRestOfWhatPeopleLikeIsLookedForAsWell() async {
        for when in [Ask.When.now, .laterToday] {
            var s = somebody(now: at(12)); await s.ask(.want(dumplings, when), Around(town: Town([("dumplings", "Lucky Fold", 6), ("noodles", "Elm Street Noodles", 8), ("coffee", "Slow Pour", 7)]), now: at(12), helper: Helper(["Slow Pour": open("8-18")], theRestIsOpen: false)))
            #expect(s.current?.spot.name == "Slow Pour" && s.others.allSatisfy { $0.spot.name == "Slow Pour" }, "\(when): \(s.current?.spot.name ?? "\(s.phase)")")
        }
    }
    /// What's open right now of another kind comes before a door that opens tomorrow, and with nothing at all it's the next time one opens.
    @Test func anOpenKitchenOfAnotherKindOrTheNextTime() async throws {
        let two = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 14)], morning = open("11-21", on: 1..<8)
        var s = somebody(now: at(12)); await s.ask(.want(dumplings, .now), Around(town: Town(two + [("noodles", "Elm Street Noodles", 8)]), now: at(12), helper: Helper(["Lucky Fold": morning, "Elm Street Noodles": open("8-22")], theRestIsOpen: false))); #expect(s.current?.spot.name == "Elm Street Noodles")
        s = somebody(now: at(12)); await s.ask(.want(dumplings, .laterToday), Around(town: Town(two), now: at(12), helper: Helper(["Lucky Fold": morning], theRestIsOpen: false))); let o = try #require(s.current); #expect(o.spot.name == "Lucky Fold" && o.arrive >= at(11, day: 13)); #expect(words.inShort(o) == "The next good time." && words.facts(o, now: at(12)).first?.plain == "Open until 9 PM.")
    }
    /// Whoever only said how long they have named nothing, so nothing is "like that".
    @Test func whoeverNamedNothingIsntToldLikeThat() async throws {
        let town = Town([("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 14)]), helper = Helper(["Lucky Fold": open("11-21", on: 1..<8)], theRestIsOpen: false)
        for (ask, start) in [(Ask.minutes(25, .laterToday), "We know of nothing near you that's open"), (.want(dumplings, .laterToday), "We know of nothing like that open")] {
            var s = somebody(now: at(12)); await s.ask(ask, Around(town: town, now: at(12), helper: helper)); let above = s.current.flatMap { words.above($0, now: at(12))?.about }
            #expect(above?.hasPrefix(start) == true, "\(ask): \(above ?? "nothing"), \(s.phase)")
        }
    }
    /// The map has had enough and says nothing about how far it is. By the estimate Slow Pour and Heron Park are 21 minutes away, and it's really 15. So nobody says that everything's shut within 15 minutes, and with a park in there nobody says that there's nothing.
    @Test func whatTheMapNeverMeasuredMayBeNear() async throws {
        for (other, start) in [(nil, "Everything near you is shut right now."), (Town.Shop(search: "coffee", name: "Slow Pour", minutes: 15), "We know of nothing near you that's open right now."), (Town.Shop(search: query(for: "a park"), name: "Heron Park", minutes: 15), nil)] as [(Town.Shop?, String?)] {
            let town = Town([Town.Shop(search: "dumplings", name: "Lucky Fold", minutes: 6)] + [other].compactMap(\.self), most: 0), helper = Helper(["Lucky Fold": open("11-21", on: 1..<8)], theRestIsOpen: false)
            var s = somebody(now: at(12)); await s.ask(.minutes(15, .now), Around(town: town, now: at(12), helper: helper)); let above = try #require(s.current.map { words.above($0, now: at(12))?.about ?? "" }, "\(s.phase)")
            if let start { #expect(above.hasPrefix(start), "\(above)") } else { #expect(!above.contains("near you"), "\(above)") }
        }
    }
    /// What people chose themselves still goes up, and says that nobody knows.
    @Test func whatTheyNamedIsTheirs() async throws {
        let grotto = want("the Grotto", .place); var s = somebody([grotto], now: at(12)); await s.ask(.want(grotto, .laterToday), Around(town: Town([(grotto.lookup.query, "The Grotto", 9)]), now: at(12), helper: Helper(theRestIsOpen: false)))
        let o = try #require(s.current); #expect(o.spot.name == "The Grotto" && words.facts(o, now: at(12)).last == "We couldn't find their hours." && words.nobodySays(o, now: at(12)))
    }

    /// A kitchen they typed the name of, in whatever letters. One word that's a kind of thing is no name, so that place has to say when it's open.
    @Test func aNameIsANameInSmallLetters() async throws {
        for (typed, kind) in [("lucky fold", Want.Kind.food), ("Lucky Fold", .food), ("lucky fold with Maya", .food), ("Lucky Fold", .place)] {
            let fold = want(typed, kind); var s = somebody([fold], now: at(12)); await s.ask(.want(fold, .laterToday), Around(town: Town([(fold.lookup.query, "Lucky Fold", 9)]), now: at(12), helper: Helper(theRestIsOpen: false)))
            let o = try #require(s.current, "\(typed): \(s.phase)"); #expect(o.spot.name == "Lucky Fold" && words.facts(o, now: at(12)).last == "We couldn't find their hours.", "\(typed), \(kind): \(words.facts(o, now: at(12)))")
        }
        #expect(want("lucky's").names(Spot(name: "Lucky's Corner", latitude: 0, longitude: 0, minutes: 9))); let corner = Spot(name: "Coffee Corner", latitude: 0, longitude: 0, minutes: 9); for typed in ["coffee", "corner", "lucky"] { #expect(!want(typed).names(corner), "\(typed)") }
        let crumb = Spot(name: "Crumb & Sons", latitude: 0, longitude: 0, minutes: 9); #expect(!want("crumb").names(crumb) && want("crumb sons").names(crumb))
        let tacos = want("tacos", .food); var s = somebody([tacos], now: at(12)); await s.ask(.want(tacos, .laterToday), Around(town: Town([("tacos", "Tacos", 9), ("park", "Heron Park", 9)]), now: at(12), helper: Helper(theRestIsOpen: false))); #expect(s.current?.spot.name == "Heron Park")
    }
    /// A park needs nobody to open it, and in the dark there's nothing to see there. So late in the evening the only one around is for tomorrow, also for somebody who doesn't mind the dark.
    @Test(arguments: [Ask.minutes(25, .now), .minutes(25, .tonight), .minutes(25, .soon), .want(want("a park", .place), .soon)]) func whatHasNoDoorIsForDaylight(_ ask: Ask) async {
        let shops = [("park", "Heron Park", 9), ("dumplings", "Lucky Fold", 8)], light = { (o: Outing) in Daylight.on(o.arrive, latitude: home.latitude, longitude: home.longitude, calendar: cal)! }; var seen = 0
        for (now, isLight) in [(at(12), true), (at(21, 30), false)] { for seed in 0..<6 as Range<UInt64> {
            var s = somebody([dumplings, want("a park", .place)], now: now) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }; await s.ask(ask, Around(town: Town(shops), now: now, helper: Helper(theRestIsOpen: false)), seed: seed)
            for o in [s.current].compactMap(\.self) + s.others { seen += 1; #expect(o.spot.name == "Heron Park" && o.arrive >= light(o).start && o.arrive + Outing.stay <= light(o).end, "\(ask) at \(words.time(now)): \(o.spot.name) at \(words.time(o.arrive))") }
            #expect(!isLight || ask.when == .tonight || s.current != nil)
        } }
        #expect(seen > 5)
    }

    // MARK: Going through more of them

    /// Twenty places for dumplings, a minute apart. The first eight are asked about in one go, whether anybody asked the way to them or not.
    private static func street(_ open: Set<String>) -> (town: Town, helper: Helper) {
        (Town((1...20).map { ("dumplings", "Dumplings \($0)", $0 + 3) }), Helper(Dictionary(uniqueKeysWithValues: open.map { ($0, SweetWalkCoreTests.open("8-22")) }), theRestIsOpen: false))
    }
    private func names(_ s: Stall) -> Set<String> { Set(([s.current].compactMap(\.self) + s.others).map(\.spot.name)) }
    private func looks(_ open: Set<String>) async -> (s: Stall, helper: Helper) {
        let (town, helper) = Self.street(open); var s = somebody([dumplings], now: at(12)); await s.ask(.want(dumplings, .now), Around(town: town, now: at(12), helper: helper)); return (s, helper)
    }
    @Test func moreOfThemAreReadThanTheNearestThree() async throws {
        // With none of them open it goes through sixteen, and nobody's asked about twice. The first three are the ones the map was asked the way to.
        let all = await looks([]), order = all.helper.asks.flatMap(\.places).map(\.name); #expect(all.helper.asks.map(\.places.count) == [8, 8] && all.s.current == nil); try #require(Set(order).count == 16)
        // Three of the first eight are open, and that's enough. None of those is one that the map would have been asked about. It was by then, so their minutes are no guess.
        let three = Set(order[4...6]); var (s, helper) = await looks(three); #expect(helper.asks.map(\.places.count) == [8]); #expect(!names(s).isEmpty && names(s).isSubset(of: three), "\(names(s))")
        #expect(([s.current].compactMap(\.self) + s.others).allSatisfy { o in Int(o.spot.name.split(separator: " ")[1]).map { $0 + 3 } == o.minutes }, "\(s.others.map { "\($0.spot.name): \($0.minutes)" })")
        // With two, the next eight are asked about.
        let two = Set([order[3], order[4], order[10]]); (s, helper) = await looks(two); #expect(helper.asks.map(\.places.count) == [8, 8]); #expect(!names(s).isEmpty && names(s).isSubset(of: two), "\(names(s))")
        // Only one far down the street is.
        (s, helper) = await looks([order[13]]); #expect(names(s) == [order[13]], "\(s.phase)")
    }
    /// The helper answers the first question right away, or after `first`, and any other only after a while.
    private struct Late: Scout {
        let real: Around, helper: Helper, then: Duration; var first = Duration.zero
        func lookup(for want: Want) async -> Lookup { await real.lookup(for: want) }
        func find(_ searches: [Lookup], _ rules: Rules, _ bounds: Bounds) async -> Found { await real.find(searches, rules, bounds) }
        func way(to place: Somewhere, _ rules: Rules) async -> Spot? { await real.way(to: place, rules) }
        func sky() async throws -> Sky { try await real.sky() }
        func busy(_ span: DateInterval) async -> [DateInterval] { await real.busy(span) }
        func cards(_ ask: CardAsk) async -> CardNews? { let isFirst = helper.asks.isEmpty, news = await helper.answer(ask, in: real.town); try? await Task.sleep(for: isFirst ? first : then); return news }
    }
    /// Going through more of them keeps nobody waiting who has something already: once the patience is over, it's what's known by then, also when that was before the first answer. The one about the next eight takes an hour here, and the look has seven minutes. Whoever waited for all of them would take that long, and even a busy Mac needs less than five.
    @Test(.timeLimit(.minutes(10)), arguments: [Duration.zero, .seconds(1)]) func moreOfThemTakeNoLonger(_ patience: Duration) async throws {
        let (town, all) = Self.street(["Dumplings 2"]), slow = Late(real: Around(town: town, now: at(12)), helper: all, then: .seconds(3600))
        var s = somebody([dumplings], now: at(12)), r = SplitMix(1); s.look(for: .want(dumplings, .now), now: at(12), calendar: cal)
        var look = Look(s, at: home, now: at(12), calendar: cal, using: &r); look.patience = patience; look.time = .seconds(420); let start = ContinuousClock.now, answer = await look.run(slow)
        guard case .up(let found, _) = answer else { Issue.record("\(answer)"); return }; #expect(Set(found.map(\.spot.name)) == ["Dumplings 2"] && (1...2).contains(all.asks.count) && ContinuousClock.now - start < .seconds(300), "\(all.asks.map { $0.places.map(\.name) }), \(ContinuousClock.now - start)")
    }

    /// Whoever only wants to get out is shown the first good one as soon as it's sure, and doesn't wait for the slow answers. All that would have been asked still is: the next eight, and the seven the helper hadn't finished with. Whoever wants to see others gets what came out of that, and nobody is asked again.
    /// One that opens at five is no good one at noon, and neither is a park when it's dumplings they like. As long as nobody has answered for the others, one of them can be open, so then it's worth the wait.
    @Test(.timeLimit(.minutes(5)), arguments: [true, false]) func theFirstGoodOneWaitsForNobody(_ isOpen: Bool) async throws {
        let order = await { var s = somebody([dumplings], now: at(12)); let (town, helper) = Self.street([]); await s.ask(.minutes(25, .now), Around(town: town, now: at(12), helper: helper)); return helper.asks.flatMap(\.places).map(\.name) }(); try #require(order.count >= 16)
        let first = order[1], next = order[10], helper = Helper([first: open(isOpen ? "8-22" : "17-22"), next: open("8-22")], unread: [order[2]], theRestIsOpen: false), town = Town((1...20).map { ("dumplings", "Dumplings \($0)", $0 + 3) } + [("park", "Heron Park", 9)]), slow = Late(real: Around(town: town, now: at(12)), helper: helper, then: .seconds(6)), cards = Cards()
        // A little more than the app has, for a busy Mac: after two seconds the first good one is enough, and without one it's eight.
        func look(_ time: Duration) async -> Set<String> {
            var s = somebody([dumplings], now: at(12)), r = SplitMix(1); s.look(for: .minutes(25, .now), now: at(12), calendar: cal)
            var look = Look(s, at: home, cards: cards, now: at(12), calendar: cal, using: &r); look.time = time; look.thinks = .seconds(600); look.patience = time / 2; look.glimpse = .seconds(600)
            guard case .up(let found, _) = await look.run(slow) else { return [] }; return Set(found.filter { $0.miss == nil }.map(\.spot.name))
        }
        let start = ContinuousClock.now, up = await look(.seconds(16)), took = ContinuousClock.now - start
        #expect(up.subtracting(["Heron Park"]) == [isOpen ? first : next] && (took < .seconds(5)) == isOpen, "\(up), \(took)")
        _ = await within(.seconds(60)) { while helper.asks.count < 3 { try? await Task.sleep(for: .milliseconds(20)) } }; #expect(helper.asks.map(\.places.count) == [8, 8, 7])
        let later = await look(.seconds(600)), asked = helper.asks.flatMap(\.places).map(\.name); #expect(later.contains(next) || isOpen && later.contains(first), "\(later)"); #expect(asked.count == Set(asked).count + 7, "and nobody else was asked again")
    }

    /// The answer about the nearest eight takes an hour here, and the one about the next eight is there at once. Those are asked about meanwhile, and what's open there goes up.
    @Test(.timeLimit(.minutes(5))) func oneSlowAnswerHoldsNobodyUp() async throws {
        let (town, helper) = Self.street(Set((1...20).map { "Dumplings \($0)" })), slow = Late(real: Around(town: town, now: at(12)), helper: helper, then: .zero, first: .seconds(3600))
        var s = somebody([dumplings], now: at(12)), r = SplitMix(1); s.look(for: .want(dumplings, .now), now: at(12), calendar: cal)
        var look = Look(s, at: home, now: at(12), calendar: cal, using: &r); look.time = .seconds(60); look.thinks = .seconds(600); look.glimpse = .seconds(600); let start = ContinuousClock.now, answer = await look.run(slow), took = ContinuousClock.now - start
        guard case .up(let found, _) = answer else { Issue.record("\(answer)"); return }; let next = try #require(helper.asks.dropFirst().first).places.map(\.name)
        #expect(helper.asks.count == 2 && Set(found.map(\.spot.name)).isSubset(of: next) && took < .seconds(40), "\(found.map(\.spot.name)) of \(next), \(took)")
    }

    /// Everybody's looks at websites come out of one number a day. An ask takes one of them when there's a place in it that nobody has read before, whoever that was. The second look is somebody else's in the same streets, with another wish. How many it was goes into the output, and none may take more than four.
    @Test func howManyOfTheDaysAsksALookTakes() async {
        let wishes: [(Ask, Ask)] = [(.minutes(25, .soon), .want(dumplings, .now)), (.want(dumplings, .now), .minutes(25, .laterToday)), (.want(want("ice cream"), .laterToday), .want(want("a bookshop", .place), .now))]; var taken: [[Int]] = [[], []]
        for seed in 0..<16 as Range<UInt64> { for (first, second) in wishes {
            let (shops, says) = Self.town(seed); var read = Set<String>()
            for (i, ask) in [first, second].enumerated() {
                let helper = Helper(says, theRestIsOpen: false); var s = somebody([dumplings, want("a bookshop", .place), want("a park", .place)], now: at(13, 30)), n = 0
                await s.ask(ask, Around(town: Town(shops), now: at(13, 30), helper: helper), seed: seed &+ UInt64(i))
                for names in helper.asks.map({ Set($0.places.map(\.name)) }) { if !names.isSubset(of: read) { n += 1 }; read.formUnion(names) }
                taken[i].append(n)
            }
        } }
        let mean = taken.map { Double($0.reduce(0, +)) / Double($0.count) }; print("asks of the day: first \(mean[0]), second \(mean[1]), \(taken.map { all in (0...Cards.asks).map { n in all.count { $0 == n } } })")
        #expect(taken.allSatisfy { $0.max()! <= Cards.asks }, "\(taken)")
    }

    // MARK: What the front says

    /// "They're all shut then" was about other places, and next to a name it read as if that one were. Whatever is said in front is about the place on the card.
    @Test func theFrontIsOnlyAboutThisPlace() {
        let about: Set = ["The next good time.", "The closest good time.", "The next best thing.", "Something else nearby.", "Not on your list.", "This is the closest.", "This one again.", "This one's for now.", "All the map found."]
        let whens: [Ask.When?] = [nil, .now, .soon, .laterToday, .tonight, .tomorrow, .tomorrowMorning, .tomorrowAfternoon, .tomorrowFrom(540)], sought: [Miss.Sought] = [.it("dumplings"), .all, .list, .open, .openNear]
        var all: [Miss] = [.never(nil), .never("dumplings", isOther: true), .near("dumplings", within: 25), .other(nil), .list(within: 25), .unlisted, .far(within: 25), .far(within: 25, isOther: true), .unfit(within: 25), .unknown(.tonight), .unsure, .now(.busy(at(13))), .next("dumplings", .tooLate(at(9)))]
        for isOther in [false, true] { for when in whens { all.append(.time(when, isOther: isOther)); for what in sought { all += [.shut(what, when, next: nil, isOther: isOther), .quiet(what, when, next: at(11, day: 13), isOther: isOther)] } } }
        all += Taste.Reason.allCases.map { .again($0) }; all += all.flatMap { [.dark($0), .beforeSunrise($0), .late(at(22), $0), .early(at(7), $0)] }
        var said: Set<String> = []
        for miss in all {
            var o = outing(); o.miss = miss; guard let line = words.inShort(o) else { continue }; said.insert(line); #expect(about.contains(line), "\(miss): \(line)"); #expect(line.split(separator: " ").count <= 4)
            Tongue.$pretend.withValue(.spanish) { let es = Words(calendar: cal, locale: Locale(identifier: "es_US")).inShort(o); #expect(es != nil && es != line && es!.split(separator: " ").count <= 4, "\(line): \(es ?? "nothing")") }
        }
        #expect(said.count >= 8, "\(said)")
    }
}
