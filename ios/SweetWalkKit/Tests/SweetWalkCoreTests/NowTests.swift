import Foundation
import Testing
@testable import SweetWalkCore

/// "Right now": one walk they can leave for this minute.
struct NowTests {
    let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    let now = Ask.minutes(25, .now), pond = want("the pond", .place), music = want("live music", .place), park = want("a park", .place), books = want("a bookshop", .place)
    static let near = [("dumplings", "Lucky Fold", 14), ("bakery", "Crumb & Sons", 9), (query(for: "the pond"), "Heron Pond", 12), (query(for: "a park"), "Heron Park", 11), (query(for: "a bookshop"), "Second Chapter", 16), (query(for: "live music"), "The Cellar", 13), ("coffee", "Slow Pour", 8)]
    private func around(_ now: Date, sky: Sky? = nil, busy: [DateInterval] = [], _ near: [(String, String, Int)] = near) -> Around {
        Around(town: Town(near), sky: sky ?? clear(from: cal.startOfDay(for: now), hours: 156), busy: busy, now: now)
    }
    private func winter(_ h: Int, _ m: Int = 0, busy: [DateInterval] = []) -> Around { around(at(h, m, month: 12), busy: busy) }
    private func from(_ start: Date, _ end: Date) -> DateInterval { DateInterval(start: start, end: end) }

    // MARK: What comes up

    /// There's nothing to say first, and the button is the way out of the door.
    @Test func itLeavesThisMinute() async throws {
        let there = around(at(10, 7)); var s = somebody([dumplings, bread], now: there.now); await s.ask(now, there)
        let o = try #require(s.current)
        #expect(o.goesNow && o.leave == at(10, 7) && o.home == at(10, 7) + Double(2 * o.minutes + 20) * 60 && o.dark == false && line(s) == nil)
        #expect(words.yes(o, now: at(10, 7)) == "Let's go" && words.title(of: s) == "Up to 25 minutes, right now")
        #expect(there.forecasts == 3 && there.spans.count == 1, "the weather and the calendar are asked for it")
        #expect(!s.others.isEmpty && s.others.allSatisfy { $0.goesNow && $0.leave == at(10, 7) && words.yes($0, now: at(10, 7)) == "Let's go" }, "and the others leave right away too")
        // Nobody else hears "Let's go".
        await s.ask(.minutes(25, .soon), there); #expect(s.current.map { !$0.goesNow && words.yes($0, now: at(10, 7)) == "I'll go at 10:30" } == true)
    }
    /// Maya's on the list, and that alone brings nobody along: not this minute, and not for half past either. Once they say it's with a friend, she is, and right now as well. They know best who's standing beside them.
    @Test func whoComesAlongIsTheirsToSay() async throws {
        for seed in 0..<20 as Range<UInt64> { for time in [now, Ask.minutes(25, .soon)] {
            let there = around(at(12)); var s = somebody([dumplings, bread, want("Maya", .person)], now: at(12)); await s.ask(time, there, seed: seed); let alone = try #require(s.current)
            #expect(alone.goesNow == (time == now) && ([alone] + s.others).allSatisfy { $0.company == nil && $0.want.kind != .person })
            s.go(withFriend: true); await s.ask(time, there, seed: seed); let both = try #require(s.current)
            #expect(both.goesNow == (time == now) && ([both] + s.others).allSatisfy { $0.friend == "Maya" })
        } }
    }
    /// Their limit and their way of going hold for it too.
    @Test func itKeepsToTheirLimitAndTheirWay() async throws {
        let shops = [Town.Shop(search: "dumplings", name: "Lucky Fold", minutes: 22), .init(search: query(for: "a park"), name: "Heron Park", minutes: 9), .init(search: "dumplings", name: "Elm Street", minutes: 12, way: .bike)]
        for (pay, name) in [(Pay.foot, "Heron Park"), (.bike, "Elm Street")] {
            var s = somebody([dumplings, park], now: at(10)) { $0.rules.pay = pay; $0.rules.longestWalk = 15 }
            await s.ask(.minutes(s.rules.longestWalk, .now), Around(town: Town(shops), now: at(10)))
            let o = try #require(s.current); #expect(o.goesNow && o.minutes <= 15 && o.way == pay.ways[0] && (pay == .bike || o.spot.name == name), "\(pay): \(o.spot.name)")
        }
    }
    /// "Home by" is reckoned from the moment they look at it, and once they've gone from the moment they went.
    @Test func homeByCountsFromTheTap() async throws {
        let there = around(at(12)); var s = somebody(now: there.now); await s.ask(now, there); let o = try #require(s.current)
        #expect(words.facts(o, now: at(12)).contains { $0.contains("12:48") } && words.facts(o, now: at(12, 20)).contains { $0.contains("1:08") }, "\(words.facts(o, now: at(12, 20)))")
        s.goNow(there.sky, busy: [], now: at(12, 20), calendar: cal)
        guard case .walking(let out, let since) = s.phase else { Issue.record("\(s.phase)"); return }
        #expect(since == at(12, 20) && out.leave == since && out.home == at(13, 8) && !out.goesNow && out.id == o.id)
        #expect(words.facts(out, now: at(12, 40)).contains { $0.contains("1:08") }, "and there it stays")
        // It's still up an hour later. After that it's a new start.
        await s.ask(now, there); s.wake(now: at(12, 50), calendar: cal); #expect(s.current?.goesNow == true)
        s.wake(now: at(13, 1), calendar: cal); #expect(s.phase == .empty)
    }
    /// Nobody's sent to a bakery at night, or to a pond nobody can see.
    @Test func itMakesSenseAtThisHour() async throws {
        for seed in 0..<20 as Range<UInt64> {
            var s = somebody([bread, pond, music], now: at(21, 40)) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }
            await s.ask(now, around(at(21, 40)), seed: seed); #expect(s.current.map { $0.goesNow && $0.spot.name == "The Cellar" } == true, "\(s.phase)")
            // With nothing of the kind on their list it's something else, and still now.
            s = somebody([bread], now: at(19)) { $0.rules.afterDark = true }; await s.ask(now, around(at(19)), seed: seed)
            #expect(s.current.map { $0.goesNow && $0.want.words != "bread" } == true, "\(s.phase)")
            // Also when theirs would do later today: whoever wants to go now doesn't want live music at seven.
            s = somebody([music, want("jazz", .place), want("improv", .place), want("a concert hall", .place)], now: at(12)) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }; await s.ask(now, around(at(12)), seed: seed)
            #expect(s.current.map { $0.goesNow && $0.kind != .liveMusic } == true, "\(s.phase)")
        }
    }

    // MARK: A surprise, and still theirs

    /// Over many looks: always from their list, and never the same place twice in a row.
    @Test func itsTheirsAndRarelyTheSameTwice() async throws {
        let list = [dumplings, bread, pond, books], there = around(at(12)); var s = somebody(list, now: at(12)), led: [String] = []
        for seed in 0..<60 as Range<UInt64> {
            await s.ask(now, there, seed: seed); let o = try #require(s.current); led.append(o.spot.name)
            #expect(o.goesNow && list.contains { $0.id == o.want.id }, "\(o.want.words) isn't on their list")
        }
        let twice = zip(led, led.dropFirst()).count { $0 == $1 }
        #expect(twice == 0, "\(twice) times in a row the same: \(led)"); #expect(Set(led).count == 4, "all of it comes up: \(led)")
        // Nor where they went last.
        s = somebody(list, now: at(12)); await s.ask(now, there); let went = try #require(s.current?.spot.name)
        s.goNow(there.sky, busy: [], now: at(12), calendar: cal); s.arrive(now: at(12, 14), calendar: cal); s.say(.sweet, now: at(12, 15), calendar: cal)
        for seed in 0..<20 as Range<UInt64> { await s.ask(now, there, seed: seed); #expect(s.current?.spot.name != went) }
        // With one thing there is, that's what there is.
        s = somebody(now: at(12)); let one = around(at(12), [("dumplings", "Lucky Fold", 14)]); for _ in 0..<3 { await s.ask(now, one); #expect(s.current?.spot.name == "Lucky Fold") }
    }
    /// When it's the hour for one of their habits, it's something instead of that.
    @Test func itTakesThePlaceOfWhatTheyWouldDoNow() async throws {
        let there = around(at(18)), list = [pond, dumplings, books, music]
        for seed in 0..<20 as Range<UInt64> {
            var s = somebody(list, now: at(18)) { $0.rules.afterDark = true; $0.trade([Swap(Swap.orderingIn), Swap("driving")], calendar: cal) }
            await s.ask(now, there, seed: seed); #expect(s.current?.spot.name == "Lucky Fold" && s.current.flatMap { s.habit(for: $0, calendar: cal)?.habit } == Swap.orderingIn, "\(s.current?.spot.name ?? "\(s.phase)")")
        }
        // At ten it isn't dinner yet, so anything will do that's open by then.
        var led = Set<String>()
        let library = want("a library", .place), open = around(at(10), Self.near + [(query(for: "a library"), "Small Hours", 10)])
        for seed in 0..<20 as Range<UInt64> { var s = somebody(list + [library], now: at(10)) { $0.trade([Swap(Swap.orderingIn)], calendar: cal) }; await s.ask(now, open, seed: seed); if let o = s.current { led.insert(o.spot.name) } }
        #expect(led.count > 1, "\(led)")
    }
    /// "Something else" is for right now too, whatever they say about the first.
    @Test func somethingElseLeavesNowToo() async throws {
        let there = around(at(10))
        for reason in [Taste.Reason.notInTheMood, .tooFar] {
            var s = somebody([dumplings, bread, pond], now: at(10)); await s.ask(now, there); let first = try #require(s.current)
            s.better(reason, now: at(10, 1), calendar: cal); #expect(s.ask?.isNow == true)
            var later = there; later.now = at(10, 1); await s.finish(later)
            let next = try #require(s.current); #expect(next.goesNow && next.leave == at(10, 1) && next.spot != first.spot && line(s) == (reason == .notInTheMood && !["dumplings", "good bread", "the pond"].contains(next.want.words) ? "This isn't on your list." : nil), "\(reason): \(next.spot.name), \(line(s) ?? "")")
        }
        // Another time isn't now.
        var s = somebody([dumplings, bread], now: at(10)); await s.ask(now, there); let first = try #require(s.current)
        s.better(.badTime, now: at(10), calendar: cal); await s.finish(there)
        #expect(s.ask == .minutes(25, .laterToday) && s.current.map { !$0.goesNow && $0.leave > at(10) && $0.spot == first.spot } == true)
    }

    // MARK: When it can't be now

    /// One sentence with the reason, and the next good one with its time on the button.
    @Test func whatsInTheWayIsSaid() async throws {
        func says(_ there: Around, _ line: String, _ leaves: Date, _ change: (inout Stall) -> Void = { _ in }) async throws {
            var s = somebody([dumplings, bread], now: there.now, change); await s.ask(now, there)
            let o = try #require(s.current, "\(s.phase)"); #expect(SweetWalkCoreTests.line(s) == line && !o.goesNow && o.leave == leaves, "\(SweetWalkCoreTests.line(s) ?? "nothing"), at \(words.when(o.leave, now: there.now)), \(o.spot.name)")
            #expect(words.yes(o, now: there.now).hasPrefix("I'll go "), "\(words.yes(o, now: there.now))"); #expect(s.others.allSatisfy { !$0.goesNow })
        }
        try await says(around(at(10, 7), busy: [from(at(10, 25), at(11))]), "You're busy at 10:25, so nothing fits right now.", at(11))
        try await says(around(at(10, 7), busy: [from(at(9), at(11, 30))]), "You're busy until 11:30, so nothing fits right now.", at(11, 30))
        // It gets dark at 4:28, and home before that is where everybody starts. Tomorrow is a Sunday, and most bakeries open at nine then.
        try await says(winter(16, 9), "It gets dark at 4:28, so nothing fits right now.", at(9, day: 13, month: 12))
        try await says(winter(18), "It's dark out, so nothing fits right now.", at(9, day: 13, month: 12))
        // Home by eight is theirs to say, too. Nobody has dumplings at ten to eleven, whatever they say.
        try await says(around(at(19, 40)), "You'd be home after 8, so nothing fits right now.", at(8, day: 13)) { $0.rules.afterDark = true }
        try await says(around(at(22, 50)), "Nothing fits right now. This is the next one.", at(8, day: 13)) { $0.rules.afterDark = true; $0.rules.latestHour = 23 }
        Tongue.$pretend.withValue(.spanish) { var o = outing(); o.miss = .now(.busyUntil(at(13, 30))); #expect(words.above(o)?.about == "Tienes algo hasta la 1:30, así que ahora mismo no encaja nada.") }
    }
    /// It's their own limit, so one tap lifts it, and then it's now.
    @Test func afterDarkIsTheirsToSay() async throws {
        let there = winter(18); var s = somebody([dumplings, music], now: there.now); await s.ask(now, there); #expect(s.current?.lift == Lift(dark: true))
        s.rules.afterDark = true; await s.ask(now, there); #expect(s.current?.goesNow == true && s.current?.dark == true && line(s) == nil)
        // With something in the calendar too, the dark isn't all of it.
        let full = winter(18, busy: [from(at(17, month: 12), at(20, month: 12))]); s = somebody([dumplings, music], now: full.now); await s.ask(now, full)
        #expect(s.current?.lift == nil && line(s) == "You're busy until 8:00, so nothing fits right now.")
    }
    /// The sun won't wait. It has to go down while they're there.
    @Test func aSunsetIsNowOrItIsnt() async throws {
        let sunset = want("the view at sunset", .place), hill = [(query(for: "the view at sunset"), "Heron Hill", 12)]
        let down = Daylight.on(at(12), latitude: home.latitude, longitude: home.longitude, calendar: cal)!.end
        for (minutes, fits) in [(20.0, true), (31, true), (40, false), (5, false)] {
            let there = around(down - minutes * 60, hill); var s = somebody([sunset], now: there.now) { $0.rules.afterDark = true }; await s.ask(now, there)
            #expect(s.current?.goesNow == fits, "\(minutes) minutes before")
        }
    }

    // MARK: The weather

    /// STAY IN has the reason, and "Go anyway" goes on to a walk that leaves now.
    @Test func theWeatherIsTheirsToJudge() async throws {
        func storm(_ severity: String) -> Around { around(at(10), sky: clear(hours: 156, alerts: [.init(event: "Wind Advisory", severity: severity, from: at(8), until: at(18), headline: "WINDY")])) }
        let windy = storm("Moderate"); var s = somebody([dumplings, bread], now: at(10)); await s.ask(now, windy)
        #expect(s.reasonToStay != nil && s.mayGoAnyway && s.current == nil, "\(s.phase)")
        s.goAnyway(now: at(10), calendar: cal); await s.finish(windy)
        let o = try #require(s.current); #expect(o.goesNow && o.leave == at(10) && o.outlook?.despite.isEmpty == false && words.yes(o, now: at(10)) == "Let's go")
        s.goNow(windy.sky, busy: [], now: at(10, 5), calendar: cal); #expect(s.isOut, "they've said so already")
        s = somebody([dumplings, bread], now: at(10)); await s.ask(now, storm("Extreme")); #expect(s.reasonToStay != nil && !s.mayGoAnyway)
    }
    /// They've looked out of the window, and that's good for now, or for the next two hours.
    @Test func withoutAForecastItsUpToThem() async throws {
        var blind = around(at(10)); blind.sky = nil; var s = somebody([dumplings, bread], now: at(10)); await s.ask(now, blind); #expect(s.phase == .closed(.noForecast))
        s.looksFine(now: at(10)); await s.finish(blind); #expect(s.current?.goesNow == true && line(s) == nil)
        s.goNow(nil, busy: [], now: at(10, 1), calendar: cal); #expect(s.isOut)
        s = somebody([dumplings, bread], now: at(10)); blind.busy = [from(at(9, 30), at(10, 45))]; await s.ask(now, blind); s.looksFine(now: at(10)); await s.finish(blind)
        #expect(s.current?.leave == at(10, 45) && line(s) == "You're busy until 10:45, so nothing fits right now.")
    }

    // MARK: "Let's go"

    /// It was up for a while, and something came in the way. Then nobody's sent out: it's looked for again, and the same walk leads if there's a time for it.
    @Test func whatCameInTheWayMeanwhileIsLookedAtAgain() async throws {
        let there = around(at(10))
        for (busy, sky) in [([from(at(10, 30), at(11))], there.sky), ([], clear(hours: 156, alerts: [.init(event: "Wind Advisory", severity: "Moderate", from: at(10, 15), until: at(12), headline: "WINDY")]))] {
            var s = somebody([dumplings, bread, pond], now: at(10)); await s.ask(now, there); let first = try #require(s.current)
            s.goNow(sky, busy: busy, now: at(10, 20), calendar: cal)
            #expect(s.phase == .looking && s.ask?.isNow == true && s.run == nil, "\(s.phase)")
            var then = around(at(10, 20), sky: sky, busy: busy); then.now = at(10, 20); await s.finish(then)
            if busy.isEmpty { #expect(s.reasonToStay != nil) } else { #expect(s.current?.spot == first.spot && s.current?.leave == at(11) && line(s) == "You're busy at 10:30, so nothing fits right now.") }
        }
        // It got late, too.
        let dusk = winter(15, 30); var s = somebody(now: dusk.now); await s.ask(now, dusk); #expect(s.current?.goesNow == true)
        s.goNow(dusk.sky, busy: [], now: at(16, month: 12), calendar: cal); #expect(s.phase == .looking)
        // Only a suggestion that's for right now goes this way.
        s = offered(); s.goNow(clear(), busy: [], now: at(9), calendar: cal); #expect(s.current != nil && !s.isOut)
    }
    /// Nothing's ordered, held or signed by going now. The helper only ever hears where to read up.
    @Test func goingNowAsksNobodyForAnything() async throws {
        let there = Around(town: Town([.init(search: "dumplings", name: "Lucky Fold", minutes: 14, site: "https://luckyfold.example")]), now: at(12)); var s = somebody(now: at(12)); await s.ask(now, there)
        s.sendRunner(); guard case .go(let trip)? = s.toSay else { Issue.record("\(String(describing: s.toSay))"); return }
        #expect(trip.yes == nil && trip.leave == at(12))
        s.hear(RunnerNews(trip: trip.trip, state: .back, errands: [], tips: [Tip(.taste, "wontons", "Chili crisp wontons today.", from: .theirs, asOf: at(12), until: at(23), quote: "Chili crisp wontons today")], order: .init(state: .none, items: ["dumplings"], cents: 950)), to: .go(trip), now: at(12), calendar: cal)
        s.goNow(there.sky, busy: [], now: at(12, 2), calendar: cal)
        #expect(s.isOut && s.toSay == nil && s.deal == nil && s.run?.isWanted == false && s.run?.mayBeOrdered == false && s.run?.seat == nil && s.purse == nil && s.ahead(isSilent: false, now: at(12, 2)) == nil)
        #expect(s.current?.tips.contains { $0.thing == "wontons" } == true, "what it read is there all the same")
    }
    /// The yes teaches the same as any other, and Back from the walk is a change of plan like today.
    @Test func itsAYesLikeAnyOther() async throws {
        let there = around(at(12)); var s = somebody(now: at(12)); await s.ask(now, there); let o = try #require(s.current); var planned = s
        s.goNow(there.sky, busy: [], now: at(12), calendar: cal); planned.yes(now: at(12), calendar: cal); #expect(s.taste == planned.taste)
        s.changeOfPlan(now: at(12, 3)); #expect(s.current == nil && s.canGoBack); s.back(now: at(12, 4)); #expect(s.isOut && s.current?.id == o.id)
        s.arrive(now: at(12, 14), calendar: cal); #expect(s.crate.last?.words == "dumplings")
    }
    /// A plan for later stays one, with nothing said about it. It's only when the two are at the same time that they're asked which one it is.
    @Test func aPlanForLaterStays() async throws {
        let there = around(at(10)); var s = somebody([dumplings, bread], now: at(10)); await s.ask(.minutes(25, .laterToday), there); s.yes(now: at(10), calendar: cal)
        let plan = try #require(s.plan); await s.ask(now, there); let o = try #require(s.current); #expect(o.goesNow && s.plan == nil && s.plans == [plan] && s.clashes(with: o, now: at(10)).isEmpty)
        s.goNow(there.sky, busy: [], now: at(10), calendar: cal); #expect(s.isOut && s.plans == [plan])
    }

    // MARK: The same words

    /// Three parks are three green cards, because the color says what they're for. Which one is which is in their names.
    @Test func theSameWordsHaveTheSameColor() async throws {
        let parks = [(query(for: "a park"), "Heron Park", 11), (query(for: "a park"), "Kite Hill", 14), (query(for: "a park"), "Elm Square", 18)]
        var s = somebody([dumplings], now: at(9)); await s.ask(.want(park), Around(town: Town(parks)))
        let up = [try #require(s.current)] + s.others; #expect(up.count == 3 && Set(up.map(\.want.words)) == ["a park"])
        #expect(up.allSatisfy { $0.purpose == .outdoors && $0.paint == Purpose.outdoors.paint })
        // It keeps it all the way: in the lead, on the walk, and on the day it's become.
        let second = s.others[0]; s.prefer(second); #expect(s.current?.paint == second.paint)
        s.yes(now: at(9), calendar: cal); s.setOff(now: at(9)); s.arrive(now: at(9, 20), calendar: cal)
        if let walk = s.crate.last { #expect(walk.purpose == .outdoors); let kept = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(kept.crate.last?.purpose == .outdoors) }
    }

    // MARK: Saved

    /// A file from before opens with none of it, and one with it opens with all of it.
    @Test func itsKept() async throws {
        let there = around(at(10)); var s = somebody(now: at(10)); await s.ask(now, there)
        let kept = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(kept == s && kept.current?.goesNow == true && kept.ask == now)
        var old = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(offered())) as? [String: Any]); #expect(old.removeValue(forKey: "held") != nil); old["whim"] = nil
        let opened = try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: old)); #expect(opened.current?.goesNow == false)
    }
}
private extension Stall { var isOut: Bool { if case .walking = phase { true } else { false } } }
