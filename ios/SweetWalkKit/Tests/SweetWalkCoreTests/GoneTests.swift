import Foundation
import Testing
@testable import SweetWalkCore

/// A place that has closed for good never goes up again, whoever says so: the place on its own website, Overture's list, or somebody who stood in front of it. And a good one isn't hidden by mistake.
struct GoneTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private static let books = want("a bookshop", .place), park = want("a park", .place)
    private static let shops = [("dumplings", "Lucky Fold", 6), ("dumplings", "Corner Market", 11), (query(for: "a bookshop"), "Second Chapter", 16), (query(for: "a park"), "Heron Park", 9)]
    private static let town = Town(shops)
    private static func there(_ name: String, _ town: Town = town) -> Dot { town.at(town.shops.first { $0.name == name }!) }
    private static func key(_ name: String) -> String { let at = there(name); return Spot(name: name, latitude: at.latitude, longitude: at.longitude, minutes: 0).key }
    /// Their own page says so, and an app that doesn't know that word takes them for shut.
    private static var page: [String: Any] { ["hours": ["by": "site", "open": [[String]]()] as [String: Any], "still": ["is": "gone", "by": "site"]] }
    /// The list says so about one that many meters north of there.
    private static func list(_ name: String, _ state: String = "gone", off meters: Double = 0) -> [String: Any] {
        let at = there(name); return ["still": ["is": state, "by": "Overture", "at": [String(format: "%.4f,%.4f", at.latitude + meters / 111_320, at.longitude)]] as [String: Any]]
    }
    private static func around(_ says: [String: [String: Any]], _ shops: [(String, String, Int)] = shops, now: Date = at(9), takes: Duration = .zero, answers: Bool = true) -> Around { Around(town: Town(shops), now: now, helper: Helper(says, takes: takes, answers: answers)) }
    private static func up(_ s: Stall) -> [String] { ([s.current].compactMap(\.self) + s.others).map(\.spot.name) }
    private static let asks: [Ask?] = [nil, .want(dumplings), .want(dumplings, .now), .want(dumplings, .tonight), .want(dumplings, .tomorrow), .minutes(25, .soon), .minutes(25, .now)]

    // MARK: Whoever says so

    /// It was the nearest, and it would have led.
    @Test func whatHasClosedForGoodIsNeverSuggested() async throws {
        for says in [Self.page, Self.list("Lucky Fold"), Self.list("Lucky Fold", off: 60)] {
            for ask in Self.asks {
                var with = somebody([dumplings, Self.park]) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }, seen = false
                for seed in 0..<12 where !seen { var without = with; without.look(for: ask, now: at(12), calendar: cal); await without.finish(Self.around([:], now: at(12)), seed: UInt64(seed)); seen = Self.up(without).contains("Lucky Fold") }
                #expect(seen, "it would have gone up: \(ask.map { "\($0)" } ?? "today")")
                await with.ask(ask, Self.around(["Lucky Fold": says], now: at(12))); #expect(with.current != nil && !Self.up(with).contains("Lucky Fold"), "\(ask.map { "\($0)" } ?? "today")")
                #expect(with.closed.map(\.name) == ["Lucky Fold"])
                // The next time nobody answers, and it's still known.
                for seed in 0..<6 { with.look(for: ask, now: at(12), calendar: cal); await with.finish(Self.around([:], now: at(12), answers: false), seed: UInt64(seed)); #expect(!Self.up(with).contains("Lucky Fold")) }
            }
        }
    }
    /// The same name half a kilometer on is another place, and hiding this one would be just as bad.
    @Test func theListOnlyMeansTheOneAtThatSpot() async {
        for off in [100.0, 500] { var s = somebody(); await s.ask(.want(dumplings), Self.around(["Lucky Fold": Self.list("Lucky Fold", off: off)])); #expect(Self.up(s).contains("Lucky Fold") && s.closed.isEmpty, "\(off)") }
    }
    /// Closed for now is shut today, and nobody knows about tomorrow.
    @Test func closedForNowIsShutToday() async {
        let says = ["Lucky Fold": Self.list("Lucky Fold", "away"), "Corner Market": Self.list("Corner Market", "away")]
        for ask in [Ask.want(dumplings, .now), .want(dumplings, .tonight)] { var s = somebody { $0.rules.afterDark = true; $0.rules.latestHour = 23 }; await s.ask(ask, Self.around(says)); #expect(s.current.map { !cal.isDate($0.leave, inSameDayAs: at(9)) || $0.want.id != s.wants[0].id } ?? true, "\(ask)"); #expect(s.closed.isEmpty) }
        var s = somebody(); await s.ask(.want(dumplings, .tomorrow), Self.around(says)); #expect(s.current?.want.id == s.wants[0].id && s.closed.isEmpty)
        let shut = card(Self.list("Lucky Fold", "away")).at(Self.there("Lucky Fold")); #expect(shut.says(at(12), cal.timeZone) == .list && shut.doors(cal.timeZone)?.at(at(12)) == .shut && shut.doors(cal.timeZone)?.at(at(12, day: 13)) == nil)
        // The day after, that isn't known any more.
        #expect(shut.renewed(by: card(["read": "2026-05-13"], from: "2026-05-13")).still == nil); #expect(shut.renewed(by: card([:])).still?.state == .away)
    }
    /// Everything of that kind has closed, so it looks further, the way it does when the map finds none.
    @Test func whereAllOfThemHaveClosedItLooksFurther() async {
        let both = ["Lucky Fold": Self.page, "Corner Market": Self.list("Corner Market")]
        for ask in [Ask.want(dumplings), .want(dumplings, .now), .want(dumplings, .tomorrow)] { var s = somebody(); await s.ask(ask, Self.around(both)); #expect(["Second Chapter", "Heron Park"].contains(s.current?.spot.name) && s.closed.count == 2, "\(ask): \(s.phase)") }
        // And with nothing else around, that's what the board says.
        let shops = Array(Self.shops.prefix(2)); for ask in [Ask.want(dumplings), .want(dumplings, .now)] { var s = somebody(); await s.ask(ask, Self.around(both, shops)); #expect(s.phase == .closed(.nearby), "\(ask): \(s.phase)") }
    }
    /// The map finds more than anybody asks the way to. When the near one has closed, the next one counts, even when it's farther than they like.
    @Test func whereTheNearOneHasClosedTheNextOneCounts() async throws {
        var s = somebody(); await s.ask(.want(dumplings), Self.around(["Lucky Fold": Self.page], [("dumplings", "Lucky Fold", 6), ("dumplings", "Slow Pour", 33)])); let o = try #require(s.current); #expect(o.spot.name == "Slow Pour" && o.minutes > 25 && words.above(o) != nil)
    }
    /// Nothing else is near, and what was up before that one still is.
    @Test func whatWasUpBeforeItStillIs() async throws {
        let shops = [("dumplings", "Lucky Fold", 6), (query(for: "a park"), "Heron Park", 9)], around = Self.around([:], shops, now: at(12)); var s = somebody([dumplings]); await s.ask(.want(dumplings), around); let first = try #require(s.current)
        s.better(.notInTheMood, now: at(12), calendar: cal); await s.finish(around); let other = try #require(s.current); #expect(other.spot.key != first.spot.key)
        s.better(.gone, now: at(12), calendar: cal); await s.finish(around); #expect(s.current?.spot.key == first.spot.key && s.current.flatMap { words.above($0)?.about } == "There's nothing else that fits.", "\(s.phase)")
    }
    /// It's known with whether they're open, and nobody waits a moment longer for it than for that. With something open up already the look goes on without an answer, and the next one knows.
    @Test func nobodyWaitsForIt() async {
        let noodles = want("noodles"), around = Self.around(["Lucky Fold": Self.page], [("dumplings", "Lucky Fold", 6), ("noodles", "Elm Street Noodles", 8)], now: at(12), takes: .milliseconds(1500))
        var s = somebody([noodles], now: at(12)); await s.ask(.want(noodles), around); s = somebody([dumplings, noodles], now: at(12)); s.look(for: .minutes(25, .laterToday), now: at(12), calendar: cal)
        var r = SplitMix(5), look = Look(s, at: home, cards: around.cards, now: at(12), calendar: cal, using: &r); look.time = .seconds(600); look.thinks = look.time; look.glance = look.time; look.patience = .milliseconds(200)
        let answer = await look.run(around); #expect(look.closed.isEmpty); if let pick = s.pick(answer, now: at(12), calendar: cal, using: &r) { s.putUp(pick, now: at(12)) }
        #expect(Self.up(s) == ["Elm Street Noodles"], "of the other one nobody has said anything by then"); #expect(around.helper?.asks.count == 2, "one ask for each look, and it's the one about when they're open")
        try? await Task.sleep(for: .seconds(3)); await s.ask(.want(dumplings), around); #expect(!Self.up(s).contains("Lucky Fold") && s.closed.count == 1 && around.helper?.asks.count == 2)
    }

    // MARK: Somebody who stood in front of it

    @Test func oneTapAndItNeverComesUpAgain() async throws {
        var s = somebody([dumplings, Self.books, Self.park]); let around = Self.around([:]); await s.ask(.want(dumplings), around)
        let o = try #require(s.current), taste = s.taste; #expect(o.canClose); #expect(o.want.id == s.wants[0].id)
        s.better(.gone, now: at(9), calendar: cal); #expect(s.phase == .looking && s.ask == .want(s.wants[0]) && s.closed.map(\.id) == [o.spot.key] && s.closed[0].by == nil)
        await s.finish(around); let next = try #require(s.current); #expect(next.spot.key != o.spot.key && next.want.id == o.want.id, "the same thing somewhere else")
        #expect(next.miss == nil && s.taste.beliefs == taste.beliefs && s.taste.answers == taste.answers, "it was no opinion about dumplings")
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))
        for ask in Self.asks { for seed in 0..<8 { s.look(for: ask, now: at(9), calendar: cal); await s.finish(around, seed: UInt64(seed)); #expect(!Self.up(s).contains(o.spot.name), "\(ask.map { "\($0)" } ?? "today")") } }
        // A month changes nothing about what they've seen with their own eyes. And what the place itself says doesn't either.
        s.wake(now: at(9, day: 30, month: 6), calendar: cal); s.hear([o.spot.key: card(open("9-21"))], now: at(9)); #expect(s.closed.map(\.id) == [o.spot.key])
        s.isOpen(o.spot.key, now: at(9)); #expect(s.closed.isEmpty && s.gone.isEmpty); var seen = false; for seed in 0..<8 { s.look(for: .want(dumplings), now: at(9), calendar: cal); await s.finish(around, seed: UInt64(seed)); seen = seen || Self.up(s).contains(o.spot.name) }; #expect(seen, "it's open after all")
    }
    /// A finger can land on the wrong line, so one step back takes it back.
    @Test func oneStepBackTakesItBack() async throws {
        var s = somebody(); let around = Self.around([:]); await s.ask(.want(dumplings), around); let o = try #require(s.current); s.better(.gone, now: at(9), calendar: cal); await s.finish(around)
        #expect(s.canGoBack && s.current?.spot.key != o.spot.key); s.back(now: at(9)); #expect(s.current == o && s.closed.isEmpty && s.wish == nil && !s.canGoBack)
    }
    /// What they'd wanted better is still what it looks for.
    @Test func afterCloserItsStillCloser() async throws {
        let shops = [("dumplings", "Lucky Fold", 20), ("dumplings", "Corner Market", 12), ("dumplings", "Slow Pour", 10), ("dumplings", "Two Scoops", 24)], around = Self.around([:], shops); var s = somebody(); s.look(for: .want(dumplings), now: at(9), calendar: cal)
        let town = Town(shops), at20 = town.at(town.shops[0]); s.putUp(Outing(want: s.wants[0], spot: Spot(name: "Lucky Fold", latitude: at20.latitude, longitude: at20.longitude, minutes: 20), leave: at(12), hour: clear().hours[12]), now: at(9))
        s.better(.tooFar, now: at(9), calendar: cal); await s.finish(around); let closer = try #require(s.current); #expect(closer.minutes <= 12)
        s.better(.gone, now: at(9), calendar: cal); #expect(s.wantsCloser && s.limits.longestWalk < 20); await s.finish(around); let next = try #require(s.current); #expect(next.minutes <= 12 && next.spot.key != closer.spot.key)
        s.back(now: at(9)); #expect(s.current == closer && s.wish == .tooFar && s.closed.isEmpty)
    }
    /// They know better than any page and any list.
    @Test func whoeverKnowsBetterCanSaySo() async throws {
        let around = Self.around(["Lucky Fold": Self.list("Lucky Fold")]), key = Self.key("Lucky Fold"); var s = somebody(); await s.ask(.want(dumplings), around); #expect(s.closed.map(\.id) == [key] && s.closed[0].by == .list && words.whoClosed(s.closed[0]) == "Overture Maps Foundation")
        s.isOpen(key, now: at(9)); #expect(s.closed.isEmpty); var seen = false
        for seed in 0..<8 { s.look(for: .want(dumplings), now: at(9), calendar: cal); await s.finish(around, seed: UInt64(seed)); seen = seen || Self.up(s).contains("Lucky Fold"); #expect(s.closed.isEmpty) }; #expect(seen)
        s.wake(now: at(9, day: 30, month: 6), calendar: cal); s.hear([key: card(Self.page)], now: at(9)); #expect(s.closed.isEmpty, "for good")
    }
    /// Somebody may have opened it again, or the list was wrong. So after a month what others say is looked up once more, and sooner when it's heard of anyway.
    @Test func whatOthersSayIsGoodForAMonth() {
        var s = somebody(); let key = Self.key("Lucky Fold"); s.hear([key: card(Self.page)], now: at(9)); #expect(s.closed.map(\.by) == [.site])
        s.wake(now: at(8, day: 11, month: 6), calendar: cal); #expect(s.closed.count == 1); s.wake(now: at(10, day: 11, month: 6), calendar: cal); #expect(s.closed.isEmpty)
        s.hear([key: card(Self.page)], now: at(9)); s.hear([key: card([:])], now: at(9)); #expect(s.closed.count == 1, "nobody says anything"); s.hear([key: card(open("9-21"))], now: at(9)); #expect(s.closed.isEmpty)
        s.hear([key: card(Self.page)], now: at(9)); s.isClosed("Slow Pour@40.71,-74.0", now: at(9)); s.forgetEverything(); #expect(s.gone.isEmpty)
    }

    // MARK: A sign of life

    /// Between two that are as good as each other, the one that somebody has confirmed goes first.
    @Test func theOneThatSomebodyHasConfirmedGoesFirst() async {
        let shops = [("dumplings", "Lucky Fold", 9), ("dumplings", "Corner Market", 11)]
        let signs: [[String: Any]] = [["still": ["is": "there", "by": "site"]], ["still": ["is": "there", "by": "Overture"]], ["ways": [["to": "order", "url": "https://corner.example/order"]]]]
        func walk(_ name: String, _ minutes: Int, _ says: [String: Any]?) -> Outing { var o = Outing(want: dumplings, spot: spot(name, minutes), leave: at(12), hour: nil); o.card = says.map { card($0) }; return o }
        for sign in signs { #expect(Planner.surest([walk("Lucky Fold", 9, [:]), walk("Corner Market", 11, sign)], cal).map(\.spot.name) == ["Corner Market"], "\(sign)") }
        #expect(Planner.surest([walk("Lucky Fold", 9, nil)], cal).count == 1, "one that nobody has ever heard of is still better than nothing")
        var seen = Set<String>(); for seed in 0..<12 { var s = somebody(); s.look(for: .want(dumplings), now: at(9), calendar: cal); await s.finish(Self.around(["Corner Market": signs[1]], [("dumplings", "Lucky Fold", 5), ("dumplings", "Corner Market", 14)]), seed: UInt64(seed)); seen.insert(s.current!.spot.name) }; #expect(seen.contains("Lucky Fold"))
    }

    // MARK: Hidden is hidden everywhere

    /// "Show me others", for as long as there are any.
    @Test func showMeOthersNeverHasIt() async {
        var s = somebody([dumplings, Self.books, Self.park]); let around = Self.around(["Lucky Fold": Self.page], now: at(12)); var seen = Set<String>()
        for seed in 0..<10 { s.look(for: .minutes(25, .soon), again: seed > 0, now: at(12), calendar: cal); await s.finish(around, seed: UInt64(seed)); seen.formUnion(Self.up(s)) }
        #expect(seen == ["Corner Market", "Second Chapter", "Heron Park"])
    }
    /// The walk for tomorrow is found by itself, and nobody has to have the app open for that.
    @Test func theWalkForTomorrowIsntThereEither() async throws {
        for says in [[:], ["Lucky Fold": Self.page]] {
            let s = somebody(), around = Self.around(says, now: at(20, 30)), look = await s.lookAhead(from: home, free: nil, around, cards: around.cards, within: .seconds(600), now: at(20, 30), calendar: cal), next = try #require(s.next(from: look, free: nil, now: at(20, 30), calendar: cal))
            let all = [next.outing] + next.others; #expect(all.contains { $0.spot.name == "Lucky Fold" } == says.isEmpty || says.isEmpty); #expect(look.closed.keys.map { $0 } == (says.isEmpty ? [] : [Self.key("Lucky Fold")]))
        }
        // One that's been found and not said yet is dropped once that's known.
        var s = somebody([dumplings]) { $0.tellsMe = true }; let around = Self.around([:], [("dumplings", "Lucky Fold", 6)], now: at(9, 30)); await s.lookByItself(around); #expect(s.unasked?.found?.next?.outing.spot.name == "Lucky Fold")
        s.hear([Self.key("Lucky Fold"): card(Self.page)], now: at(9, 30)); #expect(s.unasked?.found == nil)
    }
    /// A storm keeps them in today, and what's good after that is somewhere that's still there.
    @Test func theDaysAfterDontHaveItEither() async {
        let storm = clear(from: at(0), hours: 156, alerts: [Sky.Alert(event: "Wind Advisory", severity: "Moderate", from: at(0), until: at(6, day: 14), headline: nil)])
        for seed in 0..<6 { var s = somebody([dumplings, Self.books]), around = Self.around(["Lucky Fold": Self.list("Lucky Fold")]); around.sky = storm; s.look(for: .want(dumplings), now: at(9), calendar: cal); await s.finish(around, seed: UInt64(seed)); #expect(!s.goodDays.isEmpty && !s.goodDays.contains { $0.spot.name == "Lucky Fold" }) }
    }
    /// A friend can still ask, because they may not know. The board says so before anybody answers.
    @Test func aFriendsPlanSaysSo() {
        var s = somebody(); let along = lunch(), key = Spot(name: "Lucky Fold", latitude: along.at.latitude + 0.0005, longitude: along.at.longitude, minutes: 0).key; #expect(s.closing(along) == nil); s.hear([key: card(Self.page)], now: at(9))
        #expect(s.closing(along).map(words.closed)?.text == "Lucky Fold has closed for good." && s.closing(along).map(words.closed)?.source == "Their website"); #expect(s.closing(lunch(place: "Slow Pour")) == nil)
        s.isClosed(key, now: at(9)); #expect(s.closing(along).map(words.closed)?.text == "You said that Lucky Fold has closed for good." && s.closing(along).map(words.closed)?.source == nil)
    }

    // MARK: A plan that's up already

    private static func plan(_ says: [String: Any]? = open("11-21:30")) -> Stall {
        var s = somebody([dumplings]) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }, r = SplitMix(2); s.look(for: .want(s.wants[0]), now: at(9), calendar: cal)
        func out(_ want: Want, _ name: String, _ leave: Date) -> Outing { let at = there(name); var o = Outing(want: want, spot: Spot(name: name, latitude: at.latitude, longitude: at.longitude, minutes: 6), leave: leave, hour: clear().hours[15]); if name == "Lucky Fold", let says { o.card = card(says) }; return o }
        let pick = s.pick(.up([out(s.wants[0], "Lucky Fold", at(15, 30))], beside: [[out(books, "Second Chapter", at(15, 30))], [out(park, "Heron Park", at(18))]]), now: at(9), calendar: cal, using: &r); s.putUp(pick!, now: at(9)); s.yes(now: at(9), calendar: cal); return s
    }
    private static func check(_ s: inout Stall, _ says: [String: PlaceCard], now: Date = at(11)) { var r = SplitMix(4); s.check(clear(from: at(0), hours: 156), asked: now, cards: says, busy: [], at: home, now: now, calendar: cal, using: &r) }

    @Test func aPlanThatGoesThereSaysSo() throws {
        let key = Self.key("Lucky Fold")
        for (says, source) in [(card(Self.page), "Their website, today"), (card(Self.list("Lucky Fold")).at(Self.there("Lucky Fold")), "Overture Maps Foundation")] {
            var s = Self.plan(); #expect(!s.isPlanGone); Self.check(&s, [key: says]); #expect(s.phase == .closed(.shut) && s.hasTurned)
            #expect(words.turned(s, now: at(11)) == .init(sign: ["CLOSED", "FOR GOOD"], spoken: "Closed for good", text: "Lucky Fold has closed for good.", source: source, means: nil))
            // There's no other time for it, on no day. What was beside it is still there.
            #expect(s.goodDays.allSatisfy { $0.spot.key != key } && s.later == nil && s.otherPlans(now: at(11)).map(\.spot.name) == ["Second Chapter", "Heron Park"] && !s.mayGoAnyway && s.closed.map(\.id) == [key])
            // It's still that when nobody answers the next time.
            Self.check(&s, [key: card([:])]); #expect(words.turned(s, now: at(11))?.spoken == "Closed for good"); Self.check(&s, [:]); #expect(s.phase == .closed(.shut))
            Tongue.$pretend.withValue(.spanish) { let words = Words(calendar: cal, locale: Locale(identifier: "es_US")); #expect(words.turned(s, now: at(11))?.sign == ["CERRÓ", "PARA SIEMPRE"] && words.turned(s, now: at(11))?.text == "Lucky Fold cerró para siempre.") }
        }
        // They've said so themselves, on the page about that place.
        var s = Self.plan(); s.isClosed(key, now: at(11)); #expect(s.isPlanGone); Self.check(&s, [:]); #expect(words.turned(s, now: at(11))?.text == "You said that Lucky Fold has closed for good." && words.turned(s, now: at(11))?.source == nil && !s.isPlanGone)
        // And after all it's open, so the plan is back.
        s.isOpen(key, now: at(11)); Self.check(&s, [:]); #expect(s.phase.outing?.spot.key == key)
        // Whoever has ordered there knows better.
        var ordered = AheadTests.plan(links: [AheadTests.order]); let o = ordered.plan!; ordered.opens(Page(AheadTests.order, for: o.spot)!); ordered.tells(.order, true); Self.check(&ordered, [o.spot.key: card(Self.page)]); #expect(ordered.phase.outing?.spot.key == o.spot.key && !ordered.hasTurned && !ordered.isPlanGone)
    }
    /// "Let's go", and it has closed meanwhile. Then it looks for something else instead of sending them off.
    @Test func nobodySetsOffForIt() async throws {
        var s = somebody(); let around = Self.around([:], now: at(12)); await s.ask(.want(dumplings, .now), around); let o = try #require(s.current); #expect(o.goesNow)
        s.goNow(clear(), busy: [], cards: [o.spot.key: card(Self.page)], now: at(12), calendar: cal); #expect(s.phase == .looking && s.closed.map(\.id) == [o.spot.key]); await s.finish(around); #expect(s.current.map { $0.spot.key != o.spot.key } == true)
    }
}
