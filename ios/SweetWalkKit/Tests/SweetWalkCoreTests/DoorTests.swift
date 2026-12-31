import Foundation
import Synchronization
import Testing
@testable import SweetWalkCore

/// What a look does with what the places say about themselves: which of them it asks about, how long it waits for that, and what goes up then.
struct DoorTests {
    let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private static var sells: [String: Any] { ["menu": ["whole": true, "all": [["name": "Pork Dumplings", "in": "Small Plates", "cents": 950], ["name": "Fried Rice"]]]] }
    private static var doesnt: [String: Any] { ["menu": ["whole": true, "all": [["name": "Fried Rice", "cents": 900], ["name": "Boiled Eggs"]]]] }
    private static func with(_ some: [String: Any]...) -> [String: Any] { some.reduce([:]) { $0.merging($1) { $1 } } }
    /// Where the lead goes, for each of thirty throws of the dice.
    private static func leads(_ shops: [(String, String, Int)], _ says: [String: [String: Any]], _ ask: Ask? = .want(dumplings), now: Date = at(9), theRestIsOpen: Bool = true, _ change: (inout Stall) -> Void = { _ in }, advice: ((Note) -> Advice)? = nil) async -> Set<String> {
        var all: Set<String> = []
        for seed in 0..<30 as Range<UInt64> {
            var s = somebody(now: now, change); await s.ask(ask, Around(town: Town(shops), sky: clear(from: cal.startOfDay(for: now), hours: 156), now: now, helper: Helper(says, theRestIsOpen: theRestIsOpen)), seed: seed, advice: advice)
            all.insert(s.current?.spot.name ?? "nowhere")
        }
        return all
    }

    // MARK: Which one goes up

    /// Only what's open goes up at all, and of that whoever surely has it comes first.
    @Test func aSureThingComesFirst() async {
        let sure = Self.with(open("8-22"), Self.sells)
        #expect(await Self.leads([("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 14)], [:]) == ["Lucky Fold", "Corner Market"], "both are open, so it's either")
        for far in [4, 9, 16] { #expect(await Self.leads([("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", far)], ["Corner Market": sure]) == ["Corner Market"], "\(far)") }
        // More than ten minutes farther is too much for being sure.
        #expect(await Self.leads([("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 17)], ["Corner Market": sure]) == ["Lucky Fold", "Corner Market"])
        // Open and on the menu is better than open. That they sell it is no use when nobody says that they're open.
        let near = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9)]
        #expect(await Self.leads(near, ["Corner Market": open("8-22")], theRestIsOpen: false) == ["Corner Market"]); #expect(await Self.leads(near, ["Corner Market": Self.sells], theRestIsOpen: false) == ["nowhere"]); #expect(await Self.leads(near, ["Lucky Fold": open("8-22"), "Corner Market": sure]) == ["Corner Market"]); #expect(await Self.leads(near, ["Corner Market": Self.sells]) == ["Corner Market"])
        // On Christmas Day nobody's sure, whatever they do on other days.
        let christmas = at(9, day: 25, month: 12), usual = open("8-22", from: "2026-12-25"), there = ["still": ["is": "there", "by": "Overture"]], both = ["Lucky Fold": there, "Corner Market": usual]; #expect(await Self.leads(near, both, .want(dumplings, .laterToday), now: christmas, theRestIsOpen: false) == ["Corner Market"], "the day after"); #expect(await Self.leads(near, both, now: at(9, day: 26, month: 12), theRestIsOpen: false) == ["Corner Market"])
    }
    /// What somebody's website says about an ordinary week isn't about Christmas. So nobody hears that they open today, only when they do after that.
    @Test func onAHolidayTheNextTimeIsTheDayAfter() async {
        let christmas = at(9, day: 25, month: 12); var s = somebody(now: christmas); await s.ask(.want(dumplings, .now), Around(town: Town([("dumplings", "Lucky Fold", 6), ("park", "Heron Park", 9)]), sky: clear(from: at(0, day: 25, month: 12), hours: 156), now: christmas, helper: Helper(["Lucky Fold": open("11-22", from: "2026-12-25")], theRestIsOpen: false)))
        #expect(s.current?.spot.name == "Heron Park" && words.above(s.current!, now: christmas)?.about == "We know of nothing like that open right now. This is close by. The first one opens tomorrow at 11:00.", "\(s.current.flatMap { words.above($0, now: christmas)?.about } ?? "nothing")")
    }
    /// A model that helps with choosing hears what kind of place it is and how far, and nothing about whether anybody's there. So it only chooses between those that are as sure.
    @Test func whoeverHelpsChooseCantSendThemToAGuess() async {
        let near = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 14)], sure = ["Corner Market": Self.with(open("8-22"), Self.sells)]
        func closest(_ note: Note) -> Advice { Advice(order: note.places.indices.filter { note.places[$0].far == .short }.map { $0 + 1 }) }
        #expect(await Self.leads(near, [:]) { $0.getsHelp = true } advice: { closest($0) } == ["Lucky Fold"], "it says the closest, and nobody knows better")
        #expect(await Self.leads(near, sure) { $0.getsHelp = true } advice: { closest($0) } == ["Corner Market"])
    }
    /// Right now it's hardly ever the place that came up last time. But something new that may be shut is no better than one that's open.
    @Test func rightNowASureThingCanComeUpTwice() async {
        let near = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9)]
        func inARow(_ says: [String: [String: Any]]) async -> [String?] {
            let around = Around(town: Town(near), now: at(12), helper: Helper(says)); var s = somebody(now: at(12)), names: [String?] = []
            for seed in 0..<6 as Range<UInt64> { await s.ask(.want(dumplings, .now), around, seed: seed); names.append(s.current?.spot.name) }
            return names
        }
        let turns = await inARow([:]); #expect(zip(turns, turns.dropFirst()).allSatisfy { $0 != $1 } && Set(turns) == ["Lucky Fold", "Corner Market"], "nobody knows anything, so they take turns")
        #expect(Set(await inARow(["Corner Market": Self.with(open("8-22"), Self.sells)])) == ["Corner Market"])
    }
    @Test func aMenuWithoutItComesLast() async throws {
        let near = [("dumplings", "Lucky Fold", 4), ("dumplings", "Corner Market", 24)], without = ["Lucky Fold": Self.with(open("8-22"), Self.doesnt)]
        #expect(await Self.leads(near, [:]) == ["Lucky Fold", "Corner Market"]); #expect(await Self.leads(near, without) == ["Corner Market"], "however far the other one is")
        // Where there's nothing else it goes up all the same, and knows it.
        let around = Around(town: Town([("dumplings", "Lucky Fold", 4)]), helper: Helper(without)); var s = somebody(); await s.ask(.want(dumplings), around); #expect(s.current?.spot.name == "Lucky Fold" && s.current?.isOffTheMenu == true)
        // With some of the menu read, or for something no menu tells, it isn't held against them.
        let some = ["Lucky Fold": ["menu": ["all": [["name": "Fried Rice"]]]] as [String: Any]]; #expect(await Self.leads(near, some) == ["Lucky Fold", "Corner Market"])
        let lunch = want("lunch"), there = [(Lookup.rules(for: lunch).query, "Lucky Fold", 4), (Lookup.rules(for: lunch).query, "Corner Market", 24)]; #expect(await Self.leads(there, without, .want(lunch)).contains("Lucky Fold"))
    }
    @Test func whoeverHasABandTonightComesFirst() async throws {
        let music = want("live music", .place), near = [(music.lookup.query, "The Cellar", 5), (music.lookup.query, "Second Chapter", 14)], jo = on(["name": "Jo & the Slow Dogs", "starts": "2026-05-12T19:00", "ends": "2026-05-12T20:00"])
        #expect(await Self.leads(near, ["Second Chapter": jo], .want(music, .tonight), now: at(12)) { $0.rules.afterDark = true; $0.rules.latestHour = 23 } == ["Second Chapter"])
        // A calendar that was read whole, with nothing on it, is a no. One nobody has read isn't.
        #expect(await Self.leads(near, ["The Cellar": on()], .want(music, .tonight), now: at(12)) { $0.rules.afterDark = true; $0.rules.latestHour = 23 } == ["Second Chapter"])
    }
    /// Whatever stands beside the lead was looked at the same way.
    @Test func nothingShutStandsBesideIt() async {
        let near = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9), ("dumplings", "Slow Pour", 12), ("noodles", "Elm Street Noodles", 8), ("park", "Heron Park", 9)], says = ["Lucky Fold": open("8-22"), "Corner Market": open("8-22", on: 2..<8), "Slow Pour": open("1-2"), "Elm Street Noodles": open("1-2")]
        for seed in 0..<30 as Range<UInt64> { for ask in [Ask.want(dumplings), .want(dumplings, .tomorrow), .minutes(25, .laterToday), .minutes(25, .tomorrow), .want(dumplings, .now)] {
            var s = somebody(now: at(12)); await s.ask(ask, Around(town: Town(near), now: at(12), helper: Helper(says)), seed: seed)
            #expect(Set(([s.current].compactMap(\.self) + s.others).map(\.spot.name)).isSubset(of: ["Lucky Fold", "Heron Park"]), "\(ask)")
        } }
    }
    /// Nobody publishes anything, or there's nobody to ask. Then nobody is sent to a door, and a park has none.
    @Test func whereNobodySaysAnythingNoDoorGoesUp() async {
        let near = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 14), ("noodles", "Elm Street Noodles", 8), ("park", "Heron Park", 9), (want("live music", .place).lookup.query, "The Cellar", 12)]
        let list = [dumplings, want("live music", .place)]
        for seed in 0..<20 as Range<UInt64> { for ask in [nil, Ask.want(dumplings), .minutes(25, .now), .want(list[1], .tonight)] { for helper in [Helper(theRestIsOpen: false), Helper(answers: false)] {
            var s = somebody(list, now: at(12)); await s.ask(ask, Around(town: Town(near), now: at(12), helper: helper), seed: seed)
            let up = ([s.current].compactMap(\.self) + s.others).map(\.spot.name); #expect(!up.isEmpty && Set(up) == ["Heron Park"], "\(ask.map { "\($0)" } ?? "today"): \(up)")
        } } }
    }

    // MARK: When everything's shut

    private static func look(_ shops: [(String, String, Int)], _ says: [String: [String: Any]], _ ask: Ask?, _ list: [Want] = [dumplings], now: Date = at(12), busy: [DateInterval] = [], _ change: (inout Stall) -> Void = { _ in }) async -> Stall {
        var s = somebody(list, now: now, change); await s.ask(ask, Around(town: Town(shops), busy: busy, now: now, helper: Helper(says))); return s
    }
    @Test func aStreetOfShutDoorsIsAReasonOfItsOwn() async throws {
        let two = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9)], late = ["Lucky Fold": open("11-21", on: 1..<8), "Corner Market": open("17-21", on: 3..<8)]
        // Something else is open, so that goes up, and says why it isn't what they asked for.
        let noodles = two + [("noodles", "Elm Street Noodles", 8)]
        for (when, said) in [(Ask.When.laterToday, "later today"), (.now, "right now")] {
            let s = await Self.look(noodles, late.merging(["Elm Street Noodles": open("8-22")]) { $1 }, .want(dumplings, when))
            #expect(s.current?.spot.name == "Elm Street Noodles"); #expect(line(s, now: at(12)) == "For dumplings, everything near you is shut \(said). This is close by. The first one opens tomorrow at 11:00.")
        }
        // With nothing else it's the next time one of them is open, and not some time tomorrow that nobody has checked.
        let s = await Self.look(two, late, .want(dumplings, .laterToday)); #expect(line(s) == "For dumplings, everything near you is shut later today. This is the next good time."); #expect(try #require(s.current).spot.name == "Lucky Fold" && (at(11, day: 13)...at(14, day: 13)).contains(s.current!.arrive) || s.current!.arrive > at(17, day: 13))
        // Anything will do, and there's nothing open.
        let any = await Self.look(two, late, .minutes(25, .now), []); #expect(line(any) == nil || line(any) == "Everything near you is shut right now. This is the next good time." || any.current?.spot.name == "Heron Park")
        // It's their list, and nobody has asked for anything.
        let list = await Self.look(two + [("bakery", "Crumb & Sons", 7)], late.merging(["Crumb & Sons": open("7-12", on: 2..<8)]) { $1 }, nil, [dumplings, bread]); #expect(list.current.map { $0.leave > at(0, day: 13) } == true)
    }
    @Test func whoeverDoesntSayIsntShut() async {
        // One of the two is open, so nobody can say that everything is shut.
        let two = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9)], s = await Self.look(two, ["Lucky Fold": open("11-21", on: 1..<8)], .want(dumplings, .laterToday)); #expect(s.current?.spot.name == "Corner Market" && line(s) == nil)
        // One of them says nothing. Then it isn't up, and nobody calls it shut either: it's only that nobody knows of one that's open.
        let silent = await { var s = somebody(now: at(12)); await s.ask(.want(dumplings, .laterToday), Around(town: Town(two), now: at(12), helper: Helper(["Lucky Fold": open("11-21", on: 1..<8)], theRestIsOpen: false))); return s }(); #expect(silent.current?.spot.name == "Lucky Fold" && line(silent)?.contains("shut") == false && line(silent)?.contains("open") == true, "\(line(silent) ?? "nothing")")
        // After a no something else was open, so nobody says that nothing is.
        var other = await Self.look([("dumplings", "Lucky Fold", 6)], ["Lucky Fold": open("11-14")], .want(dumplings, .laterToday), now: at(9)); #expect(other.current != nil && line(other) == nil)
        other.better(.badTime, now: at(9), calendar: cal); await other.finish(Around(town: Town([("dumplings", "Lucky Fold", 6)]), helper: Helper(["Lucky Fold": open("11-14")]))); #expect(line(other)?.contains("shut") != true)
    }
    @Test func nothingFitsSaysWhenTheFirstOneOpens() async {
        let two = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9)], away = [DateInterval(start: at(0, day: 13), duration: 8 * 86400)], says = ["Lucky Fold": open("11-21", on: 3..<8), "Corner Market": open("17-21", on: 1..<8)]
        let s = await Self.look(two, says, .want(dumplings, .laterToday), busy: away); #expect(s.phase == .closed(.time)); #expect(words.nothingFits(s, now: at(12)) == "For dumplings, everything near you is shut later today. The first one opens tomorrow at 5:00.")
        let never = await Self.look(two, ["Lucky Fold": ["hours": ["by": "map", "open": []]], "Corner Market": ["hours": ["by": "site", "open": []]]], .want(dumplings, .laterToday)); #expect(never.phase == .closed(.time) && words.nothingFits(never, now: at(12)) == "For dumplings, everything near you is shut later today.")
        // Whose own hours are in the way hears that, and not that it's shut.
        for (says, busy) in [(open("21-23"), []), (open("17-19"), []), (open("11-13:30"), [DateInterval(start: at(12, 30), duration: 5400)])] {
            let late = await Self.look(two, ["Lucky Fold": says, "Corner Market": says], .want(dumplings, .laterToday), busy: busy + away) { $0.rules.latestHour = 17 }; #expect(!words.nothingFits(late, now: at(12)).contains("shut"), "\(words.nothingFits(late, now: at(12)))")
        }
    }
    @Test func anEveningWithoutABandIsAReasonToo() async throws {
        let music = want("live music", .place), one = [(music.lookup.query, "The Cellar", 12)], says = ["The Cellar": Self.with(open("16-23"), on(["name": "Jo & the Slow Dogs", "starts": "2026-05-15T18:30"]))]
        let s = await Self.look(one, says, .want(music, .tonight), [music]), o = try #require(s.current); #expect(o.showing?.name == "Jo & the Slow Dogs" && o.arrive == at(18, 20, day: 15)); #expect(line(s) == "For live music, we know of nothing that's on near you tonight. This is the next one.")
        let gone = await Self.look(one, says, .want(music, .tonight), [music], busy: [DateInterval(start: at(0, day: 13), duration: 8 * 86400)]); #expect(gone.phase == .closed(.time)); #expect(words.nothingFits(gone, now: at(12)) == "For live music, we know of nothing that's on near you tonight. The next one starts Friday at 6:30.")
        let park = await Self.look(one + [("park", "Heron Park", 9)], says, .want(music, .laterToday), [music]); #expect(park.current?.showing?.name == "Jo & the Slow Dogs" && park.others.map(\.spot.name) == ["Heron Park"], "\(park.phase)"); #expect(line(park) == "For live music, we know of nothing that's on near you later today. This is the next one.")
    }

    // MARK: Asking

    /// Runs one look with a helper, and says what it had asked by the end.
    private static func run(_ s: Stall, _ around: Around, patience: Duration = .seconds(600), time: Duration = .seconds(600), asks: Allowance = Allowance(Cards.asks)) async -> (answer: Look.Answer, wants: [Want]) {
        var r = SplitMix(1), look = Look(s, at: home, cards: around.cards, asks: asks, now: around.now, calendar: cal, using: &r); look.time = time; look.thinks = .seconds(600); look.patience = patience
        return (await look.run(around), look.wants)
    }
    private static func looking(_ list: [Want] = [dumplings, bread], _ ask: Ask? = .minutes(25, .laterToday), now: Date = at(9)) -> Stall { var s = somebody(list, now: now); s.look(for: ask, now: now, calendar: cal); return s }
    /// Whether that comes about by itself. It gives up after a while, so a test where it doesn't fails, and never hangs.
    private static func happens(within most: Duration = .seconds(30), _ it: () -> Bool) async -> Bool {
        let end = ContinuousClock.now + most; while !it(), ContinuousClock.now < end { try? await Task.sleep(for: .milliseconds(5)) }; return it()
    }
    private static func names(_ answer: Look.Answer) -> [String] { if case .up(let found, let beside) = answer { Array(Set((found + beside.joined()).map(\.spot.name))).sorted() } else { [] } }

    @Test func theNearestOfEachAreAskedAboutInTurn() async throws {
        let shops: [Town.Shop] = (1...9).map { .init(search: "dumplings", name: "Dumplings \($0)", minutes: $0 * 2 + 2, site: "https://dumplings.example/menu?from=map#\($0)") } + (1...3).map { .init(search: bread.lookup.query, name: "Bread \($0)", minutes: $0 * 5) } + [.init(search: "park", name: "Heron Park", minutes: 4)]
        let helper = Helper(), around = Around(town: Town(shops), helper: helper); _ = await Self.run(Self.looking(), around)
        let ask = try #require(helper.asks.first), names = ask.places.map(\.name); #expect(helper.asks.count == 1 && ask.day.text == "2026-05-12")
        #expect(names.prefix(4).count { $0.hasPrefix("Bread") } == 2, "one for each in turn: \(names)"); #expect(!names.contains("Heron Park"), "a park has no door")
        for thing in ["Dumplings", "Bread"] { let its = names.filter { $0.hasPrefix(thing) }; let first = Array(its.prefix(3)), rest = Array(its.dropFirst(3)); #expect(its.count > 1 && first == first.sorted() && rest == rest.sorted(), "the three it knows the way to and then the others, the nearest of each first: \(its)") }
        #expect(ask.places.allSatisfy { $0.site == nil || $0.site == "https://dumplings.example/menu" }); #expect(ask.places.allSatisfy { $0.area.wholeMatch(of: #/40\.\d\d?,-7[34]\.\d\d?/#) != nil }, "\(ask.places.map(\.area))")
        // Nothing with a door is nothing to ask about.
        let none = Helper(); _ = await Self.run(Self.looking([], .minutes(25, .now)), Around(town: Town([("park", "Heron Park", 9)]), helper: none)); #expect(none.asks.isEmpty)
    }
    @Test func nothingIsAskedTwice() async {
        let helper = Helper(["Lucky Fold": open("8-22")]), town = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9)]; var around = Around(town: Town(town), helper: helper)
        for _ in 0..<3 { #expect(Self.names(await Self.run(Self.looking([dumplings], .want(dumplings, .laterToday)), around).answer).contains("Lucky Fold")) }; #expect(helper.asks.count == 1, "what one look has heard is there for the next")
        // After an hour it's worth asking again.
        around.now = at(10, 1); _ = await Self.run(Self.looking([dumplings], .want(dumplings, .laterToday), now: at(10, 1)), around); #expect(helper.asks.count == 2)
    }
    /// Half of it, and the rest a moment later. Somebody's still waiting, so it's asked for once more, and never a third time.
    @Test func whatWasStillBeingReadIsAskedForOnceMore() async {
        let town = Town([("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9), ("noodles", "Elm Street Noodles", 8)]), says = ["Lucky Fold": open("1-2"), "Corner Market": open("8-22")]
        let helper = Helper(says, unread: ["Lucky Fold"]), s = Self.looking([dumplings], .want(dumplings, .laterToday)), answer = await Self.run(s, Around(town: town, helper: helper, cards: Cards(moment: .milliseconds(50)))).answer
        #expect(helper.asks.map { $0.places.map(\.name) } == [["Lucky Fold", "Corner Market"], ["Lucky Fold"]]); #expect(Self.names(answer) == ["Corner Market"])
        // By then the other ask can be gone. Whoever hasn't said anything isn't up.
        let once = Helper(says, unread: ["Lucky Fold"]); #expect(Self.names(await Self.run(s, Around(town: town, helper: once, cards: Cards(moment: .milliseconds(50))), asks: Allowance(1)).answer) == ["Corner Market"]); #expect(once.asks.count == 1)
    }
    /// It takes an hour, and nobody waits that long: when the time of the look runs out it goes on without, however much patience there is. Until then nobody has said that anything's open, so there's nothing better to do than wait. A Mac that's so busy that six seconds aren't enough to ask in gets a minute.
    @Test(.timeLimit(.minutes(10)), arguments: [Duration.seconds(0.2), .seconds(600)]) func aHelperThatTakesForeverKeepsNobodyWaiting(_ patience: Duration) async {
        let shops = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9), ("park", "Heron Park", 9)], s = Self.looking([dumplings], .want(dumplings, .laterToday)); var asked = 0, slow: Look.Answer?
        for time in [6.0, 60] where asked == 0 {
            let helper = Helper(["Lucky Fold": open("1-2")], takes: .seconds(3600)); slow = await within(.seconds(time + 120)) { await Self.run(s, Around(town: Town(shops), helper: helper), patience: patience, time: .seconds(time)).answer }; asked = helper.asks.count
        }
        #expect(asked == 1 && slow.map(Self.names).map { Set($0).isDisjoint(with: ["Lucky Fold", "Corner Market"]) } == true, "\(slow.map(Self.names) ?? [])")
        #expect(Look.patience == .seconds(4) && Look.time == .seconds(12) && Cards.asks == 4, "that's what the app has")
    }
    /// The bakery is shut tomorrow, and it rains whenever the café they'd have instead is open. The board that says to stay in still knows the day the bakery is open and it's dry.
    @Test func whatTheyAskedForStillHasAGoodDay() async {
        let bread = want("good bread"), wet = clear(from: at(0), hours: 156) { h in if cal.component(.hour, from: h.start) >= 11 { h.rainPct = 90 } }
        var s = somebody([bread], now: at(9)); await s.ask(.want(bread, .tomorrow), Around(town: Town([("bakery", "Crumb & Sons", 9), ("coffee", "Slow Pour", 8)]), sky: wet, helper: Helper(["Crumb & Sons": open("8-11", on: [2]), "Slow Pour": open("12-17")])))
        #expect(s.phase == .closed(.weather("Rain is likely")), "\(s.phase)"); #expect(s.goodDays.map(\.spot.name) == ["Crumb & Sons"] && s.goodDays.allSatisfy { cal.isDate($0.leave, inSameDayAs: at(9, day: 14)) }, "\(s.goodDays.map(\.leave))")
    }
    /// What comes too late for one look is there for the next.
    @Test func aLateAnswerIsntLost() async {
        let around = Around(town: Town([("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9), ("noodles", "Elm Street Noodles", 8)]), helper: Helper(["Lucky Fold": open("1-2")], takes: .milliseconds(1500))), noodles = want("noodles"), s = Self.looking([dumplings, noodles])
        // As long as nothing is known to be open there's nothing to show, so then it waits, whatever patience there is.
        #expect(Self.names(await Self.run(Self.looking([noodles], .want(noodles, .laterToday)), around, patience: .milliseconds(1)).answer) == ["Elm Street Noodles"])
        // By now that one is, so nobody waits for the rest.
        #expect(Self.names(await Self.run(s, around, patience: .milliseconds(1)).answer) == ["Elm Street Noodles"])
        // It's still on its way, or it has come, and either way nobody asks for it again.
        #expect(Self.names(await Self.run(s, around).answer) == ["Corner Market", "Elm Street Noodles"]); #expect(around.helper?.asks.count == 2)
    }
    /// It didn't answer, so for a minute nobody asks it again. What has no door is there all the same. Here that minute is an hour, because a busy Mac takes longer than one for three looks.
    @Test func noAnswerIsNoReasonToWait() async {
        let around = Around(town: Town([("dumplings", "Lucky Fold", 6), ("park", "Heron Park", 8)]), helper: Helper(answers: false), cards: Cards(rest: .seconds(3600))), s = Self.looking([dumplings], .want(dumplings, .laterToday)); #expect(Cards.rest == .seconds(60))
        for _ in 0..<3 { #expect(Self.names(await Self.run(s, around).answer) == ["Heron Park"]) }; #expect(around.helper?.asks.count == 1)
    }
    /// The app was closed in between, so nobody remembers what was said, and the helper doesn't answer now. What was up still knows.
    @Test func whatWasUpBringsItsOwnAlong() async throws {
        let one = [("dumplings", "Lucky Fold", 6)], s = await Self.look(one, ["Lucky Fold": open("15-16")], .want(dumplings, .laterToday), now: at(9)); #expect((at(15)...at(15, 40)).contains(try #require(s.current).arrive))
        var again = s; again.better(.badTime, now: at(9), calendar: cal); await again.finish(Around(town: Town(one), helper: Helper(answers: false)))
        #expect((at(15, day: 13)...at(15, 40, day: 13)).contains(try #require(again.current).arrive), "\(again.current!.arrive)")
    }
    /// Something that isn't an answer to this, or that nobody can read, says nothing about anybody, and isn't asked for again right away.
    @Test func anAnswerThatMakesNoSenseSaysNothing() async throws {
        final class Odd: Sendable { let said: String, asked = Mutex(0); init(_ said: String) { self.said = said } }
        struct Strange: Scout {
            let real: Around, odd: Odd
            func lookup(for want: Want) async -> Lookup { await real.lookup(for: want) }
            func find(_ searches: [Lookup], _ rules: Rules, _ bounds: Bounds) async -> Found { await real.find(searches, rules, bounds) }
            func sky() async throws -> Sky { try await real.sky() }
            func busy(_ span: DateInterval) async -> [DateInterval] { await real.busy(span) }
            func cards(_ ask: CardAsk) async -> CardNews? { odd.asked.withLock { $0 += 1 }; return try? RunnerJSON.decoder.decode(CardNews.self, from: Data(odd.said.utf8)) }
        }
        let shut = #"{"read":"2026-05-12","hours":{"by":"site","open":[]}}"#
        for said in ["", "{}", #"{"cards":[]}"#, #"{"cards":[\#(shut)]}"#, #"{"cards":[\#(shut),\#(shut),\#(shut)]}"#, #"{"cards":["shut",17]}"#, #"{"cards":[{"hours":{"by":"site","open":[]}},{"read":"today","hours":{"by":"site","open":[]}}]}"#, #"{"cards":[{"read":"2026-05-12","hours":{"by":"somebody","open":[]}},{"read":"2026-05-12","hours":{"by":"site","open":[["2026-05-12T09:00"]]}}]}"#] {
            let real = Around(town: Town([("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9), ("park", "Heron Park", 9)]), cards: Cards(rest: .seconds(3600))), odd = Odd(said)
            for _ in 0..<2 { var r = SplitMix(1), look = Look(Self.looking([dumplings], .want(dumplings, .laterToday)), at: home, cards: real.cards, now: at(9), calendar: cal, using: &r); look.time = .seconds(600); look.thinks = look.time; look.patience = look.time; #expect(Self.names(await look.run(Strange(real: real, odd: odd))) == ["Heron Park"], "\(said)") }
            #expect(odd.asked.withLock { $0 } == 1, "\(said)")
        }
    }
    /// While "When?" is up the places are asked already, so whoever has said when finds the answers there. It's one look, so all its asks count together.
    @Test func thePlacesAreAskedWhileTheySayWhen() async throws {
        let shops = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 9), ("noodles", "Elm Street Noodles", 8), ("park", "Heron Park", 7)], says = ["Lucky Fold": open("1-2"), "Corner Market": open("8-22")]
        func early(_ around: Around, _ asks: Allowance, unless isOver: @escaping @Sendable () -> Bool = { false }) async throws { var look = try #require(Look.early(for: .want(dumplings), at: [.now, .laterToday, .tomorrow], somebody(), from: home, cards: around.cards, asks: asks, now: around.now, calendar: cal, seed: 1)); look.time = .seconds(600); look.thinks = look.time; _ = await look.askEarly(around, unless: isOver) }
        let around = Around(town: Town(shops), helper: Helper(says)), asks = Allowance(Cards.asks); try await early(around, asks)
        #expect(await Self.happens { !around.helper!.asks.isEmpty })
        #expect(Self.names(await Self.run(Self.looking([dumplings], .want(dumplings, .laterToday)), around, asks: asks).answer) == ["Corner Market"]); #expect(around.helper?.asks.count == 1 && asks.count == 0, "and once there's an answer nothing else is asked for it")
        // Half of it was read then, and there's one more ask for the rest. Both are shut, so the third is for what's close to that, and then there's none left.
        let half = Around(town: Town(shops), helper: Helper(["Lucky Fold": open("1-2"), "Corner Market": open("1-2")], unread: ["Lucky Fold"]), cards: Cards(moment: .milliseconds(50))), two = Allowance(Cards.asks); try await early(half, two)
        _ = await Self.run(Self.looking([dumplings], .want(dumplings, .laterToday)), half, asks: two); #expect(half.helper!.asks.count == 3 && two.count == 0, "\(half.helper!.asks.map { $0.places.map(\.name) })")
        // They've gone back, so nobody's asked.
        let back = Around(town: Town(shops), helper: Helper(says)); try await early(back, Allowance(Cards.asks)) { true }; #expect(back.helper?.asks.isEmpty == true)
    }
}

/// What's remembered of what places said, and what they're asked for.
struct CardsTests {
    private static func spots(_ n: Range<Int>) -> [Spot] { n.map { Spot(name: "Place \($0)", latitude: 40.71 + Double($0) / 100, longitude: -74, minutes: 5) } }
    private static func read(_ cards: Cards, _ spots: [Spot], _ helper: Helper, _ asks: Allowance = Allowance(Cards.asks), at now: Date = at(9)) async { await cards.read(spots, asks, at: now, cal.timeZone, until: .now + .seconds(600)) { await helper.answer($0) } }

    @Test func thereAreEightInAnAskAndTheRestCanWait() async {
        let cards = Cards(), helper = Helper(["Place 3": open("8-22")]), all = Self.spots(0..<12); await Self.read(cards, all, helper)
        #expect(helper.asks.map { $0.places.count } == [8], "nobody waits for the ninth"); #expect(cards.known(all, at(9)).count == 8 && cards.known(all, at(9))[all[3].key]?.hours != nil)
        // The next one brings those along, because it's asked for something new anyway.
        await Self.read(cards, Self.spots(20..<22) + all, helper); #expect(helper.asks.map { $0.places.count } == [8, 6]); await Self.read(cards, all, helper); #expect(helper.asks.count == 2)
    }
    /// Two boards at once are after the same places. One ask is on its way, so the other waits for that one.
    @Test func twoAtOnceShareAnAsk() async {
        let cards = Cards(), helper = Helper(takes: .milliseconds(100)), all = Self.spots(0..<3); async let one: () = Self.read(cards, all, helper); async let two: () = Self.read(cards, all, helper); _ = await (one, two)
        #expect(helper.asks.count == 1 && cards.known(all, at(9)).count == 3)
    }
    @Test func whateverHappensItsTwoAsksAtMost() async {
        // It never gets done with one of them.
        final class Never: Sendable { let asked = Mutex<[ContinuousClock.Instant]>([]) }
        let never = Never(), moment = Duration.milliseconds(200), cards = Cards(moment: moment); await cards.read(Self.spots(0..<2), Allowance(Cards.asks), at: at(9), cal.timeZone, until: .now + .seconds(600)) { ask in never.asked.withLock { $0.append(.now) }; return try! RunnerJSON.decoder.decode(CardNews.self, from: CardTests.bytes(["cards": ask.places.map { _ in NSNull() }, "more": true])) }
        let asked = never.asked.withLock { $0 }; #expect(asked.count == Cards.asks && cards.known(Self.spots(0..<2), at(9)).isEmpty)
        #expect(asked[1] - asked[0] >= moment && Cards.moment == .seconds(3), "it gets a moment to finish before it's asked again")
    }
    /// An answer that took its time has given the helper that moment already, so what was still being read then is asked for at once.
    @Test func afterALongAnswerNobodyWaitsAgain() async {
        final class Slow: Sendable { let all = Mutex<[(asked: ContinuousClock.Instant, said: ContinuousClock.Instant)]>([]) }
        let slow = Slow(), cards = Cards(moment: .seconds(4)); await cards.read(Self.spots(0..<2), Allowance(2), at: at(9), cal.timeZone, until: .now + .seconds(600)) { ask in
            let asked = ContinuousClock.now, isFirst = slow.all.withLock { $0.isEmpty }; if isFirst { try? await Task.sleep(for: .seconds(4.2)) }; slow.all.withLock { $0.append((asked, .now)) }
            return try! RunnerJSON.decoder.decode(CardNews.self, from: CardTests.bytes(["cards": ask.places.map { _ in NSNull() }, "more": isFirst]))
        }
        let all = slow.all.withLock { $0 }; #expect(all.count == 2 && all[1].asked - all[0].said < .seconds(3), "\(all)")
    }
    /// A plan leads to one place, and it's heard from again once that was an hour ago. What was beside it goes along then, and is no reason to ask.
    @Test func aPlanAsksAboutWhereItGoes() async {
        let cards = Cards(), helper = Helper(["Place 0": open("8-22")]), all = Self.spots(0..<12).map { Outing(want: dumplings, spot: $0, leave: at(15), hour: nil) }, park = Outing(want: want("a park", .place), spot: spot("Heron Park"), leave: at(15), hour: nil)
        func hear(_ o: Outing, _ rest: [Outing], _ now: Date) async -> [String: PlaceCard] { await cards.hear(from: o, rest, at: now, cal, within: .seconds(600)) { await helper.answer($0) } }
        var said = await hear(all[0], Array(all[1...2]), at(9)); #expect(said.count == 3 && said[all[0].spot.key]?.hours != nil && helper.asks.map { $0.places.map(\.name) } == [["Place 0", "Place 1", "Place 2"]])
        said = await hear(all[0], all, at(9, 59)); #expect(said.count == 3 && helper.asks.count == 1); said = await hear(all[0], all, at(10)); #expect(said.count == 8 && helper.asks.count == 2 && helper.asks[1].places.map(\.name) == (0..<8).map { "Place \($0)" })
        said = await hear(park, all, at(15)); #expect(said.isEmpty && helper.asks.count == 2, "a park is always open, and nobody's going to the others")
    }
    @Test func nobodyIsAskedAboutAPlaceWithoutAName() async { let helper = Helper(); await Self.read(Cards(), [Spot(name: "  ", latitude: 40.71, longitude: -74, minutes: 5)], helper); #expect(helper.asks.isEmpty) }
}
