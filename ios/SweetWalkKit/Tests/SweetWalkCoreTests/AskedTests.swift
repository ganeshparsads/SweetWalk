import Foundation
import Testing
@testable import SweetWalkCore

/// Somebody who asks for noodles gets noodles, also where they're a few minutes farther than they said, and as early as they said they could leave. On a rainy afternoon in December five people were sent to a park instead, or an hour late, and nothing said why.
struct AskedTests {
    private let noodles = want("noodles"), tacos = want("tacos"), park = want("a park", .place)
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), espanol = Words(calendar: cal, locale: Locale(identifier: "es_US"))
    private static let soup = Lookup.rules(for: want("noodles")).query, taco = Lookup.rules(for: want("tacos")).query, green = Kind.park.standIn!.lookup.query
    private func up(_ s: Stall) -> [Outing] { [s.current].compactMap(\.self) + s.others }
    private func names(_ s: Stall) -> [String] { up(s).map(\.spot.name) }
    /// Noodles as far away as that, and Heron Park round the corner.
    private func town(_ minutes: Int..., at park: Int = 4) -> Town { Town(minutes.enumerated().map { (Self.soup, ["Lucky Fold", "The Kettle", "Corner Market"][$0.offset], $0.element) } + [(Self.green, "Heron Park", park)]) }
    /// Rain from midnight until then.
    private func rain(until dry: Date) -> Sky { clear(from: at(0), hours: 156) { if $0.start < dry { $0.rainPct = 80 } } }

    // MARK: A bit farther

    /// Noodles, five minutes at most, and the nearest are nine minutes away. The park is what they never asked for.
    @Test(arguments: [Ask.When.now, .tomorrow]) func noodlesABitFartherComeBeforeAPark(_ when: Ask.When) async throws {
        for seed in 0..<6 as Range<UInt64> {
            var s = somebody([bread]); await s.ask(.want(noodles, when, within: 5), Around(town: town(9), now: at(12)), seed: seed)
            let lead = try #require(s.current); #expect(names(s) == ["Lucky Fold", "Heron Park"] && lead.minutes == 9 && lead.miss == nil && line(s) == nil, "\(names(s)), \(line(s) ?? "")")
            let other = try #require(s.others.first); #expect(words.apart(lead, limit: 5) == "4 minutes farther." && words.apart(other, limit: 5) == "Not noodles, but within 5 minutes.")
        }
    }
    /// Twenty-five minutes aren't a bit for whoever has said five. Then the park is first, as it always was.
    @Test func muchFartherIsNoAnswer() async {
        for (minutes, isFirst) in [(9, true), (10, true), (11, false), (25, false)] {
            var s = somebody([bread]); await s.ask(.want(noodles, .now, within: 5), Around(town: town(minutes), now: at(12))); #expect((s.current?.spot.name == "Lucky Fold") == isFirst && names(s).contains("Heron Park"), "\(minutes): \(names(s))")
        }
        #expect([3, 5, 10, 25, 35, 40, 60].map { Reach.aBit(past: $0, upTo: 40) } == [6, 10, 20, 35, 40, 40, 40] && Reach.aBit(past: 60, upTo: 75) == 70)
    }
    /// With noodles within their five minutes nothing is any different, and nobody is asked anything more.
    @Test func withOneWithinTheirMinutesNothingChanges() async {
        var asked: [[String]] = []
        for town in [town(8), town(8, 18)] {
            var s = somebody([bread]) { $0.rules.longestWalk = 10 }; await s.ask(.want(noodles, .now), Around(town: town, now: at(12))); asked.append(town.questions.sorted())
            #expect(s.current?.spot.name == "Lucky Fold" && s.current?.gives == nil && s.current?.miss == nil, "\(names(s))")
        }
        #expect(asked[0] == asked[1], "nobody asks the way to the one that's a bit farther")
    }
    /// The one within five minutes is shut, and the next ones are only known from the first search. Two of those are asked how far they really are, and nobody searches for anything twice.
    @Test func aShutDoorNearbyIsNoReasonForAPark() async throws {
        let day = PlaceCard.Day(of: at(12), cal.timeZone), shut = ["hours": ["by": "site", "open": [[day.text + "T18:00", day.text + "T22:00"]]] as [String: Any]]
        let there = Around(town: town(4, 9, 10), now: at(12), helper: Helper(["Lucky Fold": shut])); var s = somebody([bread]); await s.ask(.want(noodles, .now, within: 5), there)
        let lead = try #require(s.current); #expect(lead.spot.name == "The Kettle" && lead.gives == .far(by: 4) && names(s).contains("Heron Park"), "\(names(s))")
        let searches = there.town.questions.filter { $0.contains(Self.soup) }; #expect(searches.count == 1, "\(searches)")
        // With nobody to say that they're open it's the park, like before.
        s = somebody([bread]); await s.ask(.want(noodles, .now, within: 5), Around(town: town(4, 9, 10), now: at(12), helper: Helper(["Lucky Fold": shut], theRestIsOpen: false))); #expect(s.current?.spot.name == "Heron Park", "\(names(s))")
    }
    /// Whoever has only said what for has minutes too: their own kind of walk. The line is the one there was for that already.
    @Test func theirUsualMinutesCountTheSame() async throws {
        var s = somebody([bread]) { $0.rules.longestWalk = 10 }; await s.ask(.want(noodles, .tomorrow), Around(town: town(17)))
        let lead = try #require(s.current); #expect(names(s) == ["Lucky Fold", "Heron Park"] && lead.miss == nil && words.apart(lead, limit: 10) == "Farther than your 10 minutes.", "\(names(s))")
        Tongue.$pretend.withValue(.spanish) { #expect(espanol.apart(lead, limit: 10) == "Más lejos que tus 10 minutos.") }
    }
    /// The pair from setup is what they've asked for as well, on the first suggestion they ever see. After that minutes leave it to the app what for.
    @Test func thePairFromSetupCountsToo() async {
        var s = somebody([noodles]); await s.ask(.minutes(5, .now), Around(town: town(9), now: at(12))); #expect(names(s) == ["Lucky Fold", "Heron Park"], "\(names(s))")
        s.leave(now: at(12)); #expect(!s.isFirst); await s.ask(.minutes(5, .now), Around(town: town(9), now: at(12))); #expect(s.current?.spot.name == "Heron Park", "\(names(s))")
    }
    /// "Closer" is no time to go farther.
    @Test func closerIsStillCloser() async {
        var s = somebody([bread]); let there = Around(town: town(5, 9), now: at(12)); await s.ask(.want(noodles, .now, within: 5), there); #expect(s.current?.spot.name == "Lucky Fold")
        s.better(.tooFar, now: at(12), calendar: cal); await s.finish(there); #expect(up(s).allSatisfy { $0.minutes <= 5 }, "\(names(s))")
    }

    // MARK: Home in time

    /// Nine minutes there and back with twenty in between are 38, and the park takes 28. With half an hour left it's the park, whatever they've asked for.
    @Test func nobodyIsSentFartherThanTheyHaveTimeFor() async {
        func lead(_ busy: [DateInterval] = [], _ now: Date = at(12, 25), _ change: (inout Stall) -> Void = { _ in }) async -> String? {
            var s = somebody([bread], change); await s.ask(.want(noodles, .now, within: 5), Around(town: town(9), busy: busy, now: now)); #expect(up(s).allSatisfy { o in o.home <= at(20) && !busy.contains { $0.start < o.home } }); return s.current?.spot.name
        }
        #expect(await lead() == "Lucky Fold"); #expect(await lead { $0.rules.latestHour = 13 } == "Heron Park", "home by one")
        #expect(await lead([DateInterval(start: at(13, 5), end: at(14))]) == "Heron Park", "something at five past one"); #expect(await lead([DateInterval(start: at(13, 30), end: at(14))]) == "Lucky Fold")
    }

    // MARK: Better times to go

    /// Rain all day, and noodles. Both better times were for a park, and noodles were nine minutes away the whole time. After "Go anyway" they come first as well.
    @Test func betterTimesAreForWhatTheyAskedFor() async throws {
        for seed in 0..<6 as Range<UInt64> {
            var s = somebody([bread]); let there = Around(town: town(9), sky: rain(until: at(0, day: 13)), now: at(12)); await s.ask(.want(noodles, .now, within: 5), there, seed: seed)
            #expect(s.reasonToStay != nil && s.goodDays.map(\.spot.name) == ["Lucky Fold", "Lucky Fold"] && Set(s.goodDays.map { cal.startOfDay(for: $0.leave) }).count == 2, "\(s.goodDays.map(\.spot.name))")
            s.goAnyway(now: at(12), calendar: cal); await s.finish(there, seed: seed); #expect(names(s).first == "Lucky Fold" && names(s).contains("Heron Park"), "\(names(s))")
        }
    }
    /// With one day on which they're open that one is first, and something else goes under it. With none it's something else.
    @Test func onlyWithoutThemIsItSomethingElse() async {
        let day = PlaceCard.Day(of: at(12, day: 14), cal.timeZone), once = ["hours": ["by": "site", "open": [[day.text + "T11:00", day.text + "T21:00"]]] as [String: Any]], never = ["hours": ["by": "site", "open": [] as [[String]]] as [String: Any]]
        for (says, rows) in [(once, ["Lucky Fold", "Heron Park"]), (never, ["Heron Park", "Heron Park"])] {
            var s = somebody([bread]); await s.ask(.want(noodles, .now, within: 15), Around(town: town(9), sky: rain(until: at(0, day: 13)), now: at(12), helper: Helper(["Lucky Fold": says]))); #expect(s.goodDays.map(\.spot.name) == rows, "\(s.goodDays.map(\.spot.name))")
        }
    }
    /// Good food instead of ordering in, on a rainy evening, and both better times were a scoop of ice cream. Now one is a meal, and the other one is another kind.
    @Test func goodFoodInsteadOfOrderingInIsAMealFirst() async throws {
        let all = try #require(Joy.known("Good food")), food = try #require(Joy("Good food", all))
        for seed in 0..<12 as Range<UInt64> {
            var s = somebody([]) { $0.enjoy(food, food.kinds); $0.trade([Swap(Swap.orderingIn)], calendar: cal) }
            await s.ask(.minutes(25, .now), Around(town: Town([(Self.soup, "Lucky Fold", 9), ("ice cream", "Two Scoops", 14), (Self.green, "Heron Park", 6)]), sky: rain(until: at(0, day: 13)), now: at(12)), seed: seed)
            #expect(s.goodDays.map(\.spot.name) == ["Lucky Fold", "Two Scoops"], "\(s.goodDays.map(\.spot.name))")
        }
    }

    // MARK: As early as they said

    /// Tacos tomorrow, noon at the earliest, four minutes away by bike. It was 12:45, and 3:30 for the next one, for no reason at all: one of the parts of the day was drawn, and then one of the quarters of an hour in it.
    @Test func noonAtTheEarliestIsNoon() async throws {
        for seed in 0..<40 as Range<UInt64> {
            var s = somebody([bread]) { $0.rules.pay = .bike }; let town = Town([("Lucky Fold", 4), ("The Kettle", 9)].map { Town.Shop(search: Self.taco, name: $0.0, minutes: $0.1, way: .bike) })
            await s.ask(.want(tacos, .tomorrowFrom(720)), Around(town: town), seed: seed); #expect(up(s).count == 2 && up(s).allSatisfy { $0.leave == at(12, day: 13) && words.waits($0) == nil }, "\(up(s).map(\.leave))")
        }
    }
    /// What's later than they said says why, in one line, and it's true.
    @Test func laterThanTheySaidSaysWhy() async throws {
        let day = PlaceCard.Day(of: at(12, day: 13), cal.timeZone), late = Helper(["Lucky Fold": ["hours": ["by": "site", "open": [[day.text + "T17:00", day.text + "T22:00"]]] as [String: Any]]])
        func first(_ around: Around, from minutes: Int = 720, _ want: Want? = nil, _ change: (inout Stall) -> Void = { _ in }) async throws -> Outing { var s = somebody([bread], change); await s.ask(.want(want ?? noodles, .tomorrowFrom(minutes)), around); #expect(s.current?.miss == nil); return try #require(s.current) }
        let shut = try await first(Around(town: town(14), helper: late)); #expect(shut.leave == at(16, 45 + 1, day: 13) || shut.leave == at(17, day: 13), "\(shut.leave)"); #expect(words.waits(shut) == "They open at 5:00.")
        let wet = try await first(Around(town: town(14), sky: rain(until: at(14, day: 13)))); #expect(wet.leave == at(14, day: 13) && words.waits(wet) == "Rain is likely until 2:00.", "\(wet.leave)")
        let busy = try await first(Around(town: town(14), busy: [DateInterval(start: at(11, day: 13), end: at(12, 50, day: 13))])); #expect(busy.leave == at(13, day: 13) && words.waits(busy) == "You're busy until 12:50.", "\(busy.leave)")
        let dark = try await first(Around(town: town(14)), from: 300, park) { $0.rules.earliestHour = 5 }; #expect(cal.component(.hour, from: dark.leave) == 5 && words.waits(dark)?.hasPrefix("It's dark until 5:") == true, "\(dark.leave), \(words.waits(dark) ?? "")")
        Tongue.$pretend.withValue(.spanish) {
            #expect([shut, wet, busy].map(espanol.waits) == ["Abren a las 5:00.", "Es probable que llueva hasta las 2:00.", "Tienes algo hasta las 12:50."]); #expect(espanol.waits(dark)?.hasPrefix("Es de noche hasta las 5:") == true)
        }
        // At another time it's another matter, so a plan that moves doesn't say it any more.
        #expect(words.waits(wet.moved(to: at(16, day: 13), cal)) == nil)
        #expect(try JSONDecoder().decode(Outing.self, from: JSONEncoder().encode(wet)).waits == wet.waits)
    }
}
