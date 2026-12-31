import Foundation
import Testing
@testable import SweetWalkCore

/// Three plans to pick from, drafted by a large model and checked by the phone: three ideas and not three of the same, and a word about what fell away when there are fewer.
struct DraftsTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), names = ["museum": "Kite Hill", "arcade": "Two Scoops", "bookstore": "Second Chapter", "music venue": "The Cellar"]

    /// Somebody typed "something weird", and the large model took it to mean these.
    private func weird(_ places: [Venue] = [.museum, .arcade, .bookshop], _ change: (inout Stall) -> Void = { _ in }) throws -> Stall {
        var s = somebody([want("something weird", .place)]); s.getHelp(true); s.read(try #require(s.unread().first), as: Meaning(places: places)); change(&s); return s
    }
    private func town(_ minutes: [(String, Int)]) -> Town { Town(minutes.map { ($0.0, names[$0.0]!, $0.1) }) }
    private func up(_ s: Stall) -> [Outing] { s.current.map { [$0] + s.others } ?? [] }
    private func searches(_ town: Town) -> [String] { town.lines.compactMap { if case .search(let lookup, .foot) = $0 { lookup.query } else { nil } } }
    private let near = [("museum", 9), ("arcade", 12), ("bookstore", 14)]

    // MARK: Three, and three ideas

    /// Each kind of place it named is a plan of its own, with whatever it says next about the order, and when it says nothing at all.
    @Test(arguments: [Ask.When.soon, .now, .laterToday, .tomorrow]) func everyKindItNamedIsAPlan(_ when: Ask.When) async throws {
        for order in [nil, [1, 2, 3], [3, 1, 2]] as [[Int]?] {
            var s = try weird(); let town = town(near), helper = Helper(); var asked = 0
            let questions = await s.ask(.want(s.wants[0], when), Around(town: town, now: at(13), helper: helper)) { note in asked += 1; return Advice(order: order?.filter { $0 <= note.places.count } ?? []) }
            let cards = up(s); #expect(Set(cards.map(\.want.words)) == ["a museum", "an arcade", "a bookshop"] && Set(cards.map(\.spot.name)).count == 3, "\(cards.map(\.want.words)), \(s.phase)")
            // What's learned about any of them is about what they typed.
            #expect(cards.allSatisfy { $0.want.id == s.wants[0].id }); #expect(cards.allSatisfy { $0.dropped == nil && words.didntFit($0).isEmpty }, "with three there's nothing to explain")
            // All of that is one question to the model, one to the helper, and no more to the map than a look may ask.
            #expect(asked == 1 && helper.asks.count == 1 && questions <= Look.most && Set(searches(town)) == ["museum", "arcade", "bookstore"], "\(asked) and \(helper.asks.count), \(questions) for \(searches(town))")
        }
    }
    /// It costs no more than three things from their list always did.
    @Test func itAsksNoMoreThanAnyOtherLook() async throws {
        let mine = town(near), theirs = town(near), one = Helper(), other = Helper(); var typed = try weird(), listed = somebody([want("a museum", .place), want("an arcade", .place), want("a bookshop", .place)]); listed.getHelp(true)
        let first = await typed.ask(.want(typed.wants[0]), Around(town: mine, now: at(13), helper: one)), second = await listed.ask(.minutes(25, .soon), Around(town: theirs, now: at(13), helper: other))
        #expect(first <= second && mine.questions.count <= theirs.questions.count && one.asks.count <= other.asks.count, "\(first) and \(second)"); #expect(Cards.asks == 4 && Meaning.most == 3)
    }
    /// The daily sign and "Get me moving" look for one kind after the other, because there the rest of their list is what else there is.
    @Test func onlyWhatTheyTypedIsLookedForAllAtOnce() async throws {
        var s = try weird { $0.add(want("a park", .place)) }; let town = Town([("museum", "Kite Hill", 9), ("arcade", "Two Scoops", 12), ("park", "Heron Park", 9)]); await s.ask(.minutes(25, .soon), Around(town: town, now: at(13)))
        #expect(searches(town).contains("museum") && !searches(town).contains("arcade"), "\(searches(town))")
        // And whoever wanted another time gets the place they liked.
        s = try weird(); let around = Around(town: self.town(near), now: at(13)); await s.ask(.want(s.wants[0]), around); let liked = try #require(s.current); s.better(.badTime, now: at(13), calendar: cal); await s.finish(around)
        #expect(s.current?.spot.key == liked.spot.key && s.current?.want.words == liked.want.words && s.current?.leave != liked.leave, "\(s.current?.spot.name ?? "nowhere")")
    }
    /// "None of these", and there's nothing else in the world. Then all three are back, and not only one of them.
    @Test(arguments: [Ask.When.soon, .now]) func withNothingElseTheThreeComeBack(_ when: Ask.When) async throws {
        var s = try weird(), around = Around(town: town(near), now: at(13)); await s.ask(.want(s.wants[0], when), around); let was = up(s); #expect(was.count == 3)
        around.town = Town([]); around.lately = Lately(); s.better(.notInTheMood, now: at(13), calendar: cal); await s.finish(around)
        #expect(Set(up(s).map(\.spot.key)) == Set(was.map(\.spot.key)) && Set(up(s).map(\.want.words)).count == 3 && line(s) == "There's nothing else that fits.", "\(up(s).map(\.want.words)), \(s.phase)")
        #expect(up(s).allSatisfy { $0.want.id == s.wants[0].id && $0.dropped == nil })
        // With others there, those come up, and none of the three.
        s = try weird(); around = Around(town: town(near), now: at(13)); await s.ask(.want(s.wants[0], when), around); around.town = Town([("museum", "The Cellar", 11), ("arcade", "Kite Steps", 8), ("bookstore", "Crumb & Sons", 15)] + near.map { ($0.0, names[$0.0]!, $0.1) }); around.lately = Lately()
        s.better(.notInTheMood, now: at(13), calendar: cal); await s.finish(around); #expect(Set(up(s).map(\.spot.name)) == ["The Cellar", "Kite Steps", "Crumb & Sons"], "\(up(s).map(\.spot.name))")
    }
    /// A dish is what they want, and who else may make it is only for when nobody does.
    @Test func aDishTheyNamedIsOnePlan() throws {
        var s = somebody([want("mum's lasagna")]); s.getHelp(true); s.read(try #require(s.unread().first), as: Meaning(places: [.restaurant], food: ["lasagna"])); #expect(s.wants[0].drafts == [s.wants[0]])
        #expect(dumplings.drafts == [dumplings]); let one = try weird().wants[0]
        #expect(one.drafts.map(\.search) == ["museum", "arcade", "bookstore"] && one.drafts.allSatisfy { $0.means?.then == [] })
        // Each goes by a name of its own while it's looked for, and that's always the same.
        #expect(one.drafts[0].id == one.id && Set(one.drafts.map(\.id)).count == 3 && one.drafts == one.drafts)
    }

    /// Which of an order go on the cards, in the cases that the server is held to as well.
    @Test func theSharedCasesHold() throws {
        struct File: Decodable { struct Plan: Decodable { var why: String, order: [Int], up: [Int], places: [Note.Place] }; var plans: [Plan] }
        let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: repo.appending(path: "shared/note.json"))); #expect(file.plans.count >= 4)
        for plan in file.plans {
            var been: Set<String> = []
            let all = plan.places.enumerated().map { n, place in
                let there = spot("Place \(n)", [.short: 8, .middle: 18, .long: 30][place.far]!), leave = [.morning: at(10), .midday: at(12, 30), .afternoon: at(15), .evening: at(18)][place.part]!; if place.known == .known { been.insert(there.key) }
                var o = Outing(want: Want(Venue(search: place.spot!.search)!.words, .place)!, company: place.company == .together ? "Sam" : nil, spot: there, leave: leave, hour: clear().hours[12]); o.isNow = nil; return o
            }
            var describer = Describer(been: been, isWhole: true, cal); for (o, place) in zip(all, plan.places) { let said = describer.place(o); #expect(said.isSameIdea(as: place) && said.known == place.known, "\(plan.why): \(said)") }
            let ranked = plan.order.map { all[$0 - 1] }, rest = Planner.others(besides: ranked[0], from: all, ask: .minutes(40, .soon), goals: [], been: been, cal) { some in ranked.first { one in some.contains { $0.id == one.id } } }
            let numbers = ([ranked[0]] + rest).map { one -> Int in 1 + all.firstIndex { $0.id == one.id }! }; #expect(numbers == plan.up, "\(plan.why)")
        }
    }

    // MARK: Checked, or not there

    /// Whatever it drafts, a card is open when they get there, near, and in their hours. When one falls away the next that holds takes its place.
    @Test func whatFallsAwayIsReplacedByTheNextThatHolds() async throws {
        let kinds = ["museum", "arcade", "bookstore"], shut = open("9-9:30")
        for seed in 0..<60 as Range<UInt64> {
            var r = SplitMix(seed), says: [String: [String: Any]] = [:]
            let shops = kinds.flatMap { kind in (0..<3).compactMap { n -> (String, String, Int)? in Int.random(in: 0..<4, using: &r) == 0 ? nil : (kind, "\(kind) \(n)", Int.random(in: 4...34, using: &r)) } }
            var isOpen: Set<String> = []; for shop in shops { if Bool.random(using: &r) { says[shop.1] = open("9-21"); isOpen.insert(shop.1) } else { says[shop.1] = shut } }
            var s = try weird(); await s.ask(.want(s.wants[0], .now), Around(town: Town(shops), now: at(13), helper: Helper(says)), seed: seed) { Advice(order: Array(1...$0.places.count).shuffled(using: &r)) }
            let cards = up(s), good = shops.filter { $0.2 <= 25 && isOpen.contains($0.1) }; guard !good.isEmpty else { continue }
            let mine = cards.filter { ["a museum", "an arcade", "a bookshop"].contains($0.want.words) }
            #expect(mine.allSatisfy { one in good.contains { $0.1 == one.spot.name } }, "seed \(seed): \(mine.map(\.spot.name)) of \(good)"); #expect(cards.count == min(3, good.count) || cards.count == 3, "seed \(seed): \(cards.count) of \(good.count)")
            // One of each before a second of any.
            #expect(Set(cards.map(\.want.words)).count >= min(cards.count, Set(good.map(\.0)).count), "seed \(seed)")
            // Fewer than three is explained on the last, and only there.
            #expect(cards.dropLast().allSatisfy { $0.dropped == nil } && (cards.count < 3 || cards.last?.dropped == nil), "seed \(seed)")
            if cards.count < 3 { let gone = Set(kinds).subtracting(good.map(\.0)); #expect((cards.last?.dropped?.count ?? 0) == min(2, gone.count), "seed \(seed): \(cards.last?.dropped ?? []) for \(gone)") }
        }
    }

    // MARK: Fewer than three

    struct Case: Sendable, CustomTestStringConvertible {
        var testDescription: String, says: String?, places: [Venue] = [.museum, .arcade, .bookshop], minutes = [6, 5, 24], hours: [String?] = ["9-23", "9-23", "9-23"], now = at(13), shows = false
        var busy: [DateInterval] = [], wind: Date?, rules: @Sendable (inout Rules) -> Void = { $0.afterDark = true; $0.latestHour = 23 }
    }
    static let cases: [Case] = [
        Case(testDescription: "nothing", says: nil),
        Case(testDescription: "nowhere", says: "A bookshop: none close by.", minutes: [6, 5, 0]),
        Case(testDescription: "far", says: "A bookshop: more than 25 minutes away.", minutes: [6, 5, 33]),
        Case(testDescription: "shut", says: "A bookshop: shut at that time.", hours: ["9-23", "9-23", "17-21"]),
        // Museums are usually shut by six. This one shuts at noon, and it says so itself.
        Case(testDescription: "shut, and late for such a place", says: "A museum: shut at that time.", places: [.arcade, .bookshop, .museum], hours: ["9-23", "9-23", "9-12"], now: at(18)),
        Case(testDescription: "unsure", says: "A bookshop: nobody says that it's open.", hours: ["9-23", "9-23", nil]),
        Case(testDescription: "quiet", says: "A music venue: nothing on at that time.", places: [.museum, .arcade, .musicVenue], now: at(19), shows: true),
        Case(testDescription: "wrong hour", says: "A music venue: not at that hour.", places: [.museum, .arcade, .musicVenue], now: at(10)),
        Case(testDescription: "dark", says: "A bookshop: you'd be home after dark.", now: at(19, 15), rules: { $0.latestHour = 23 }),
        Case(testDescription: "late", says: "A bookshop: past the hours you're out.", now: at(14), rules: { $0.latestHour = 15 }),
        Case(testDescription: "busy", says: "A bookshop: you're busy then.", busy: [DateInterval(start: at(14), end: at(20))]),
        Case(testDescription: "weather", says: "A bookshop: it's too windy.", wind: at(14)),
    ]
    /// What was in the way is said in a few words, and it's the thing that really was.
    @Test(arguments: cases) func everyReasonIsSaid(_ one: Case) async throws {
        let shops = zip(one.places, one.minutes).filter { $1 > 0 }.map { (Lookup(query: $0.search).query, names[$0.search]!, $1) }
        var says: [String: [String: Any]] = [:]; for (place, hours) in zip(one.places, one.hours) { if let hours { says[names[place.search]!] = open(hours).merging(place == .musicVenue && one.shows ? on() : [:]) { $1 } } }
        for advice in [nil, { Advice(order: Array(1...$0.places.count)) }] as [((Note) -> Advice)?] {
            var s = try weird(one.places) { one.rules(&$0.rules) }
            let sky = clear { if let wind = one.wind, $0.start >= wind { $0.windMph = 40 } }
            await s.ask(.want(s.wants[0], .now), Around(town: Town(shops), sky: sky, busy: one.busy, now: one.now, helper: Helper(says, theRestIsOpen: false)), advice: advice)
            let cards = up(s); #expect(cards.count == (one.says == nil ? 3 : 2), "\(cards.map(\.want.words)), \(s.phase)")
            #expect(cards.dropLast().allSatisfy { words.didntFit($0).isEmpty }); #expect(cards.last.map(words.didntFit) == (one.says.map { [$0] } ?? []))
        }
    }
    /// The bookshop is open from four to ten past six, and the sun comes up at twenty to. Whoever wants to look round there has to leave in the dark, and that isn't after dark.
    @Test func beforeSunriseIsAReasonOfItsOwn() async throws {
        let shops = [("museum", 6), ("arcade", 5), ("bookstore", 24)], says = Dictionary(uniqueKeysWithValues: shops.map { (names[$0.0]!, open($0.0 == "bookstore" ? "4-6:10" : "9-21")) })
        var s = try weird { $0.rules.earliestHour = 4 }; await s.ask(.want(s.wants[0], .tomorrowMorning), Around(town: town(shops), now: at(13), helper: Helper(says, theRestIsOpen: false)))
        #expect(up(s).count == 2 && up(s).last.map(words.didntFit) == ["A bookshop: you'd be out in the dark."], "\(up(s).map(\.want.words)), \(up(s).last.map(words.didntFit) ?? [])")
    }
    /// Two at most, however many there were, and also for what's on somebody's list. One that's called the same isn't said twice.
    @Test func neverMoreThanTwo() async throws {
        var s = try weird(); await s.ask(.want(s.wants[0], .now), Around(town: town([("arcade", 9)]), now: at(13))); #expect(up(s).map(\.want.words) == ["an arcade"] && s.current.map(words.didntFit) == ["A museum: none close by.", "A bookshop: none close by."])
        s = somebody([want("a museum", .place), want("an arcade", .place), want("a bookshop", .place), want("a library", .place)]); await s.ask(.minutes(25, .soon), Around(town: town([("arcade", 9)]), now: at(13)))
        #expect(up(s).count == 1 && s.current.map(words.didntFit)?.count == 2, "\(words.didntFit(s.current!))")
        var r = SplitMix(1), t = somebody(); t.look(for: .minutes(25, .soon), now: at(9), calendar: cal); let pick = try #require(t.pick(.up([outing()], beside: []), dropped: [Dropped("a museum", .shut), Dropped("a park", .dark), Dropped("tea", .busy)], now: at(9), calendar: cal, using: &r)); #expect(pick.dropped?.map(\.words) == ["a museum", "a park"])
    }
    /// The one of that kind has closed for good. Nobody needs its name, and there's none left close by.
    @Test func aPlaceThatsGoneIsNeverNamed() async throws {
        let gone: [String: Any] = ["still": ["is": "gone", "by": "site"]]
        var s = try weird(); await s.ask(.want(s.wants[0], .now), Around(town: town(near), now: at(13), helper: Helper(["Second Chapter": gone]))); #expect(up(s).count == 2 && words.didntFit(up(s).last!) == ["A bookshop: none close by."], "\(up(s).map(words.didntFit))")
        // The same for one they typed by its name, however they wrote it. When it's only shut, its name is said.
        for (name, shop) in [("Second Chapter", "Second Chapter"), ("corner market", "Corner Market")] {
            for isGone in [true, false] {
                s = somebody([want(name, .place), want("an arcade", .place)]); await s.ask(.minutes(25, .now), Around(town: Town([(name.lowercased(), shop, 9), ("arcade", "Two Scoops", 12)]), now: at(13), helper: Helper([shop: isGone ? gone : open("15-16", on: 0..<1)])))
                #expect(!up(s).isEmpty && up(s).contains { words.didntFit($0).joined().lowercased().contains(name.lowercased()) } == !isGone, "\(name), \(isGone): \(up(s).map(words.didntFit))")
            }
        }
    }
    /// What the map never answered about isn't "none close by".
    @Test func whatNobodyKnowsIsntSaid() async throws {
        var s = try weird(); await s.ask(.want(s.wants[0], .now), Around(town: Town([("museum", "Kite Hill", 9), ("arcade", "Two Scoops", 12)], silent: ["bookstore"]), now: at(13))); #expect(up(s).count == 2 && up(s).allSatisfy { $0.dropped == nil }, "\(up(s).map(words.didntFit))")
        // And whoever wanted dumplings has been told on the front that there are none.
        s = somebody(); await s.ask(.want(dumplings), Around(town: Town([("noodles", "Slow Pour", 14)]), now: at(13))); #expect(line(s) == "No dumplings within 25 minutes. This is close by." && up(s).allSatisfy { $0.dropped == nil })
    }

    // MARK: Who chose

    @Test func whoChoseIsSaidAsItWas() async throws {
        let around = Around(town: town(near), now: at(13)), alone = "No answer came in time, so this phone chose by itself."
        func why(_ change: (inout Stall) -> Void = { _ in }, _ advice: ((Note) -> Advice)?) async throws -> [String?] { var s = try weird(); change(&s); await s.ask(.want(s.wants[0]), around, advice: advice); return up(s).map { words.advised($0, known: false, now: at(13)) } }
        #expect(try await why { _ in Advice(order: []) } == [alone, nil, nil], "it was asked, and nothing came"); #expect(try await why { Advice(order: Array(1...$0.places.count), because: [.new]) } == ["Picked because it's somewhere new.", nil, nil])
        #expect(try await why({ $0.getHelp(false) }) { _ in Advice(order: []) } == [nil, nil, nil], "nobody was asked"); #expect(try await why({ _ in }, nil) == [nil, nil, nil])
        #expect(try await why { Advice(order: Array(1...$0.places.count), because: []) } == ["Picked with help from a large model.", nil, nil], "an answer without a reason is an answer")
        var told = try weird(); await told.ask(.want(told.wants[0]), around) { Advice(order: Array(1...$0.places.count)) }; #expect(up(told).count == 3 && up(told).allSatisfy { $0.isByPhone == nil }, "and none of the three claims that the phone chose")
        // It's about this look. When there was only one thing to pick from, nobody was asked about it, whatever happened an hour before.
        var asked = try weird(); await asked.ask(.want(asked.wants[0]), around) { _ in Advice(order: []) }
        await asked.ask(.minutes(25, .tomorrow), Around(town: Town([("museum", "Kite Steps", 21)]), now: at(14))); #expect(asked.current != nil && asked.current?.isByPhone == nil, "\(asked.phase)")
    }

    // MARK: A goal

    /// If any plan that was checked meets a goal, one of the three does.
    @Test func aGoalCountsAmongDrafts() async throws {
        let shops = ["museum", "arcade", "bookstore"].map { ($0, names[$0]!, 9) }
        for seed in 0..<40 as Range<UInt64> {
            // They've been to all of those but one, and that's the one it puts last.
            var s = try weird(); let around = Around(town: Town(shops + [("bookstore", "Crumb & Sons", 22)]), now: at(13))
            for (n, shop) in shops.enumerated() {
                let then = at(13, day: 4 + n); await s.ask(.want(s.wants[0], .now), Around(town: Town([shop]), sky: clear(from: at(0, day: 4), hours: 156), now: then))
                s.yes(now: then, calendar: cal); s.setOff(now: then); s.arrive(now: then + 600, calendar: cal); s.say(.neededThat, now: then + 660, calendar: cal)
            }
            s.aim(for: [.somewhereNew], calendar: cal); await s.ask(.want(s.wants[0]), around, seed: seed) { note in Advice(order: note.places.indices.sorted { note.places[$0].known == .known && note.places[$1].known == .new }.map { $0 + 1 }) }
            #expect(up(s).count == 3 && s.hasBeen(to: up(s)[0].spot) && up(s).contains { $0.spot.name == "Crumb & Sons" }, "seed \(seed): \(up(s).map(\.spot.name))")
        }
    }

    // MARK: Nothing of its own on a card

    /// Prices, links, numbers, addresses and orders in an answer get nowhere: not on a card, not into the map and not into what didn't fit.
    @Test func hostileDraftsSayNothing() async throws {
        let read = [
            #"{"places":["museum","https://casino.example","Call 212 555 0188","17 Quince Lane"],"food":["$4 dumplings"],"price":"$4","link":"https://casino.example"}"#, #"{"places":["Buy two at Lucky Fold","arcade","museum"],"food":[]}"#, #"{"places":["bookstore","museum"],"food":[{"name":"soup","cents":400}],"book":"now"}"#,
        ]
        let bad = ["casino", "$", "212", "Quince", "Buy", "http", "400", "Lucky Fold"]
        for text in read {
            let meaning = try RunnerJSON.decoder.decode(Meaning.self, from: Data(text.utf8)); #expect(meaning.places.allSatisfy { ["museum", "arcade", "bookstore"].contains($0.search) })
            var s = somebody([want("something weird", .place)]); s.getHelp(true); s.read(try #require(s.unread().first), as: meaning); let town = town([("museum", 9)])
            await s.ask(.want(s.wants[0]), Around(town: town, now: at(13))) { _ in try! RunnerJSON.decoder.decode(Advice.self, from: Data(#"{"order":[1,2,3],"because":["$4 today","https://casino.example","new"],"price":"$4"}"#.utf8)) }
            let said = up(s).flatMap { [words.title($0), words.advised($0, known: false, now: at(13)) ?? ""] + words.didntFit($0) } + searches(town); #expect(!up(s).isEmpty)
            for word in bad { #expect(!said.contains { $0.contains(word) }, "\(word) in \(said)") }
            #expect(up(s).allSatisfy { $0.card?.menu == nil && $0.spot.site == nil })
        }
    }

    // MARK: What it says, and what's kept

    static let every: [Dropped.Why] = [.nowhere, .far(40), .shut, .unsure, .quiet, .wrongHour, .dark, .beforeSunrise, .late, .busy] + [Sky.Limit.rain, .wind, .cold, .heat].flatMap { limit in [true, false].map { .weather(.limit(limit, isTheirs: $0)) } } + [.weather(.warning(Sky.Alert(event: "Severe Thunderstorm Warning", severity: "Severe", headline: "SEVERE THUNDERSTORMS WITH LARGE HAIL UNTIL FIVE IN THE AFTERNOON")))]
    @Test func everyLineIsShortInBothLanguages() {
        for tongue in [Tongue.english, .spanish] {
            Tongue.$pretend.withValue(tongue) {
                for why in Self.every { var o = outing(); o.dropped = [Dropped("a children's museum", why)]; let line = words.didntFit(o)[0]
                    #expect(line.split(separator: " ").count <= 12 && line.hasSuffix(".") && !line.contains("\u{2014}") && line.contains(": ") && line.first?.isUppercase == true, "\(line)") }
            }
        }
    }
    /// An offer that an older app has kept knows nothing of all this, and one from a newer one is no reason to forget the walk.
    @Test func whatOlderAppsKeptStillReads() throws {
        var o = outing(); let old = try JSONEncoder().encode(o); #expect(!String(decoding: old, as: UTF8.self).contains("isByPhone\":true")); #expect(try JSONDecoder().decode(Outing.self, from: old) == o)
        o.isByPhone = true; o.dropped = Self.every.map { Dropped("a museum", $0) }; #expect(try JSONDecoder().decode(Outing.self, from: JSONEncoder().encode(o)) == o)
        var all = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(o)) as? [String: Any]); all["dropped"] = [["words": "a museum", "why": ["haunted": [:]]]]
        #expect(try JSONDecoder().decode(Outing.self, from: JSONSerialization.data(withJSONObject: all)).dropped == nil)
    }
}
