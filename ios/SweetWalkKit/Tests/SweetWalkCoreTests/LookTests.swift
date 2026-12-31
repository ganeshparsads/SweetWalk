import Foundation
import Synchronization
import Testing
@testable import SweetWalkCore

/// Where every made-up day starts.
let home = Dot(40.71, -74.01)

/// A made-up town. Like the real map it counts what it's asked, and it can have had enough.
final class Town: Map {
    struct Shop: Sendable { var search: String, name: String, minutes: Int, way = Way.foot, site: String? = nil, address: String? = nil }
    let shops: [Shop], most: Int, isDown: Bool, knowsBikes: Bool
    /// Searches it never has an answer to.
    let silent: Set<String>
    /// How much longer the streets are than the straight line.
    let streets: Double
    /// How many it names at most, in the order they're in here.
    let atMost: Int
    /// Where somebody sets off in it.
    let home: Dot
    private let asked = Mutex<(questions: [String], times: Int, lines: [Asked])>(([], 0, [])), around = Mutex<[String: Double]>([:])
    var questions: [String] { asked.withLock { $0.questions } }
    var lines: [Asked] { asked.withLock { $0.lines } }
    /// `most` is how many times it says how long something takes before it stops.
    init(_ shops: [Shop], most: Int = .max, isDown: Bool = false, knowsBikes: Bool = true, silent: Set<String> = [], streets: Double = 1, atMost: Int = .max, home: Dot = SweetWalkCoreTests.home) { self.home = home; self.shops = shops; self.atMost = atMost; self.most = most; self.isDown = isDown; self.knowsBikes = knowsBikes; self.silent = silent; self.streets = streets }
    convenience init(_ shops: [(String, String, Int)], silent: Set<String> = []) { self.init(shops.map { Shop(search: $0.0, name: $0.1, minutes: $0.2) }, silent: silent) }

    /// Each on a street of its own, as far as it takes on foot in a straight line.
    func at(_ shop: Shop) -> Dot {
        let turn = Double(shop.name.utf8.reduce(14_695_981_039_346_656_037 as UInt64) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 } >> 12) / Double(1 << 52 as UInt64) * 2 * .pi, meters = (Double(shop.minutes) - 0.4) * shop.way.metersPerMinute
        return Dot(home.latitude + meters * cos(turn) / 111_320, home.longitude + meters * sin(turn) / 111_320 / cos(home.latitude * .pi / 180))
    }
    func search(_ lookup: Lookup, within meters: Double, _ way: Way) async throws -> [Somewhere] {
        // Whoever goes far is asked about twice, once as far as they go and once close by. The same question twice is still the same line.
        let line = "\(lookup.query), \(way)", first = around.withLock { all in let first = all[line] ?? meters; all[line] = first; return first }
        asked.withLock { $0.questions.append(first == meters ? line : "\(line), within \(Int(meters)) m") }
        if isDown || silent.contains(lookup.query) { throw URLError(.notConnectedToInternet) }
        return shops.filter { $0.search == lookup.query && home.meters(to: at($0)) < meters }.prefix(atMost).map { Somewhere($0.name, at($0), site: $0.site, address: $0.address) }
    }
    func minutes(to place: Dot, _ way: Way, asWalk: Bool) async throws -> Int? {
        let isTooMany = asked.withLock { $0.questions.append("\(place.latitude), \(place.longitude), \(way), \(asWalk)"); $0.times += 1; return $0.times > most }
        if isTooMany { throw Enough() }
        if way == .bike, !asWalk, !knowsBikes { throw URLError(.badServerResponse) }
        return max(1, Int((streets * home.meters(to: place) / way.metersPerMinute).rounded(.up)))
    }
    func write(_ line: Asked) async { asked.withLock { $0.lines.append(line) } }
}

/// Everything around somebody on a made-up day.
struct Around: Scout {
    var town: Town, sky: Sky? = clear(from: at(0), hours: 156), isCovered = true, busy: [DateInterval] = []
    var now = at(9), lately = Lately()
    /// What the places say about themselves. One that a test says nothing about is open at the usual hours for what it is, unless the test wants the rest to say nothing.
    /// None of them is ever slow here, because this computer may be busy.
    var helper: Helper?, cards = Cards(slow: .seconds(600))
    /// Nobody around takes orders through Square, unless somebody does.
    var square: Sellers?
    /// How long a look waits for them. That's as long as it takes, because this computer may be busy.
    var glimpse = Duration.seconds(600)
    final class Notes: Sendable { let all = Mutex<(spans: [DateInterval], forecasts: Int)>(([], 0)) }
    let notes = Notes()
    var spans: [DateInterval] { notes.all.withLock { $0.spans } }
    var forecasts: Int { notes.all.withLock { $0.forecasts } }

    func lookup(for want: Want) async -> Lookup { Lookup.rules(for: want) }
    func find(_ searches: [Lookup], _ rules: Rules, _ bounds: Bounds) async -> Found {
        var finder = Finder(map: town, lately: lately, from: town.home, now: now, bounds); finder.moment = .zero
        return await finder.find(searches, rules)
    }
    func way(to place: Somewhere, _ rules: Rules) async -> Spot? {
        var finder = Finder(map: town, lately: lately, from: town.home, now: now, Bounds(most: 4, until: .now + .seconds(600))); finder.moment = .zero
        return await finder.way(to: place, rules)
    }
    func sky() async throws -> Sky {
        notes.all.withLock { $0.forecasts += 3 }
        guard isCovered else { throw Sky.Uncovered() }
        guard let sky else { throw URLError(.timedOut) }
        return sky
    }
    func busy(_ span: DateInterval) async -> [DateInterval] { notes.all.withLock { $0.spans.append(span) }; return busy.filter { $0.start < span.end && $0.end > span.start } }
    func cards(_ ask: CardAsk) async -> CardNews? { await (helper ?? Helper()).answer(ask, in: town) }
    func sellers(_ ask: SellerAsk) async -> SellerNews? { await square?.answer(ask) }
}

extension Town {
    /// Every place in it with a door, open at the usual hours for what it's found as.
    func usually(from day: PlaceCard.Day) -> [String: [String: Any]] { Dictionary(shops.map { ($0.name, usualHours(Kind.named(in: $0.search) ?? .somewhere, from: day)) }) { a, _ in a } }
}
/// The hours most places of a kind have, as if this one had written them on its website. Where there are none to go by, it never shuts.
func usualHours(_ kind: Kind, from day: PlaceCard.Day) -> [String: Any] {
    let isAlways = kind.hours(on: .weekday) == nil, all = isAlways ? [[day.text + "T00:00", day.ahead(8).text + "T00:00"]] : (0..<8).flatMap { n -> [[String]] in
        let then = day.ahead(n), spans = kind.hours(on: Kind.Day(then.starts(cal.timeZone), cal)) ?? []
        return spans.map { span in [span.lowerBound, span.upperBound].map { (hour: Double) in hour == 24 ? PlaceCard.Time(day: then.ahead(1)).text : PlaceCard.Time(day: then, minute: Int(hour * 60)).text } }
    }
    return ["hours": ["by": "site", "open": all] as [String: Any]]
}

/// A helper that has read what some places publish, by their names. What it hasn't heard of publishes nothing. Like the real one it can be slow, have only half of it at first, or have no answer at all.
final class Helper: Sendable {
    private let says: [String: Data], takes: Duration, answers: Bool, theRestIsOpen: Bool
    /// It's still at these when it's asked for the first time.
    private let unread: Set<String>, heard = Mutex<[CardAsk]>([])
    var asks: [CardAsk] { heard.withLock { $0 } }
    init(_ says: [String: [String: Any]] = [:], takes: Duration = .zero, unread: Set<String> = [], answers: Bool = true, theRestIsOpen: Bool = true) { self.says = says.mapValues(CardTests.bytes); self.takes = takes; self.unread = unread; self.answers = answers; self.theRestIsOpen = theRestIsOpen }
    func answer(_ ask: CardAsk, in town: Town? = nil) async -> CardNews? {
        let isFirst = heard.withLock { $0.append(ask); return $0.count == 1 }
        if takes > .zero { try? await Task.sleep(for: takes) }
        guard answers else { return nil }
        let usually = town?.usually(from: ask.day) ?? [:], isMore = isFirst && ask.places.contains { unread.contains($0.name) }
        let cards = ask.places.map { place -> Any in
            let own = says[place.name].map { try! JSONSerialization.jsonObject(with: $0) as! [String: Any] }, saysWhen = own?["hours"] != nil || own?["today"] != nil
            let usual = theRestIsOpen && !saysWhen ? usually[place.name] : nil
            guard !(isFirst && unread.contains(place.name)), own != nil || usual != nil else { return NSNull() }
            return ["read": ask.day.text].merging(usual ?? [:]) { $1 }.merging(own ?? [:]) { $1 }
        }
        return try! RunnerJSON.decoder.decode(CardNews.self, from: CardTests.bytes(["cards": cards].merging(isMore ? ["more": true] : [:]) { $1 }))
    }
}

/// Somebody with a list, who's already been out once.
func somebody(_ wants: [Want] = [dumplings], now: Date = at(9), _ change: (inout Stall) -> Void = { _ in }) -> Stall {
    var s = Stall(now: now, secret: secret); s.answerJoys(now: now); s.welcome()
    for want in wants { s.add(want) }
    change(&s); return s
}
extension Stall {
    /// Every time there is for a walk that isn't on a slider for today: right now, what's left of today, and tomorrow. That one is under "Another time" and in a gap of theirs, and it's worked out the same way.
    func everyTime(at place: Dot? = nil, busy: [DateInterval] = [], from earliest: Int? = nil, now: Date, calendar: Calendar) -> [Choice] {
        let all = choices(at: place, busy: busy, from: earliest, now: now, calendar: calendar); return [all.first, restOfToday(at: place, busy: busy, now: now, calendar: calendar), all.last].compactMap(\.self)
    }
    /// One whole look, the way the app does it, with whatever a model says about what was found. Returns how many questions it took.
    @discardableResult mutating func finish(_ around: Around, seed: UInt64 = 5, advice: ((Note) -> Advice)? = nil) async -> Int {
        var r = SplitMix(seed), look = Look(self, at: home, cards: around.cards, now: around.now, calendar: cal, using: &r); look.time = .seconds(600); look.thinks = look.time; look.glance = look.time; look.patience = look.time; look.glimpse = around.glimpse
        let answer = await look.run(around)
        searched(look.searched); hear(look.closed, now: around.now)
        if let advice, case .up(let found, _) = answer, let note = askForHelp(.success(found), now: around.now, calendar: cal, using: &r) { hear(advice(note), to: note) }
        if let pick = pick(answer, dropped: look.dropped, now: around.now, calendar: cal, using: &r) { putUp(pick, now: around.now) }
        return look.questions
    }
    @discardableResult mutating func ask(_ ask: Ask?, _ around: Around, seed: UInt64 = 5, advice: ((Note) -> Advice)? = nil) async -> Int { look(for: ask, now: around.now, calendar: cal); return await finish(around, seed: seed, advice: advice) }
}
extension Stall {
    /// Says no to it until that counts as an opinion.
    mutating func refuse(_ want: Want) {
        for _ in 0..<4 { look(now: at(9), calendar: cal); putUp(Outing(want: want, spot: spot(), leave: at(12), hour: clear().hours[12]), now: at(9)); no(.notInTheMood, now: at(9), calendar: cal) }
    }
}
/// What the app types into a map for this. Which words those are is for `Lookup` to say, so a test that needs such a place asks there.
func query(for words: String) -> String { Lookup.rules(for: want(words, .place)).query }
func line(_ s: Stall, now: Date = .now) -> String? { s.current.flatMap { Words(calendar: cal, locale: Locale(identifier: "en_US")).above($0, now: now)?.about } }

struct LookTests {
    let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    let dumplings = want("dumplings")

    // MARK: Nobody waits for ever

    /// The town as it always is, except that one of the things that get asked never answers.
    struct Stuck: Scout {
        enum What: CaseIterable { case lookup, find, sky, busy }
        let what: What, real: Around
        private func hang(_ here: What) async { if here == what { try? await Task.sleep(for: .seconds(3600)) } }
        func lookup(for want: Want) async -> Lookup { await hang(.lookup); return await real.lookup(for: want) }
        func find(_ searches: [Lookup], _ rules: Rules, _ bounds: Bounds) async -> Found {
            // The app's own finder keeps to the time it's given, and `ReachTests` holds it to that.
            if what == .find { try? await Task.sleep(until: bounds.until, clock: .continuous); return Found(spots: [:], asked: searches.count) }
            return await real.find(searches, rules, bounds)
        }
        func sky() async throws -> Sky { await hang(.sky); return try await real.sky() }
        func busy(_ span: DateInterval) async -> [DateInterval] { await hang(.busy); return await real.busy(span) }
    }
    /// Whatever hangs does so for an hour, so ending at all is the proof. How soon isn't measured: a busy Mac takes its time with everything.
    @Test(.timeLimit(.minutes(5)), arguments: Stuck.What.allCases) func whateverDoesntAnswerNobodyWaitsForEver(_ what: Stuck.What) async {
        var s = somebody([dumplings, want("bird watching", .place)]), r = SplitMix(1); s.look(for: .minutes(25, .soon), now: at(9), calendar: cal)
        // What the whole look has is only short where that's what ends it. Otherwise it could be over before the rest had its turn.
        var look = Look(s, at: home, now: at(9), calendar: cal, using: &r); look.time = [.find, .sky].contains(what) ? .seconds(1) : .seconds(600); look.thinks = .seconds(0.3)
        let around = Around(town: Town([("dumplings", "Lucky Fold", 14), (query(for: "bird watching"), "Heron Cove", 18)]))
        let answer = await look.run(Stuck(what: what, real: around))
        switch (what, answer) {
        case (.lookup, .up), (.busy, .up), (.sky, .unknown(isCovered: true)), (.find, .silent): break
        default: Issue.record("\(what): \(answer)")
        }
    }

    // MARK: Nothing near

    @Test func whatWouldDoLeadsAndTheRealThingIsFirstUnderOr() async throws {
        let around = Around(town: Town([("dumplings", "Lucky Fold", 38), ("noodles", "Elm Street Noodles", 14), ("park", "Heron Park", 9), ("coffee", "Small Hours", 12)]))
        for seed in 0..<20 as Range<UInt64> {
            var s = somebody(); await s.ask(.want(dumplings), around, seed: seed)
            let lead = try #require(s.current), first = try #require(s.others.first)
            #expect(lead.minutes <= 25 && lead.want.id != s.wants[0].id, "the lead keeps to the limit")
            #expect(line(s) == "No dumplings within 25 minutes. This is close by.")
            #expect(first.want == s.wants[0] && first.minutes == 38 && words.apart(first, limit: 25) == "Farther than your 25 minutes.", "the real thing is first")
            #expect(s.others.count == 2 && Set(([lead] + s.others).map(\.want.id)).count == 3)
            // It's one tap away, like any other, and that changes no limit.
            s.prefer(first)
            #expect(s.current?.id == first.id && s.rules == Rules() && line(s) == nil)
        }
    }
    /// What the look has put beside its answer comes before whatever else was in the answer.
    @Test func whatIsBesideComesFirstOfTheOthers() throws {
        for seed in 0..<10 as Range<UInt64> {
            var s = somebody([dumplings, want("a park", .place)]), r = SplitMix(seed); s.look(for: .minutes(25, .soon), now: at(9), calendar: cal)
            func up(_ want: Want, _ name: String) -> Outing { Outing(want: want, spot: spot(name, 12), leave: at(12), hour: clear().hours[12]) }
            let pick = try #require(s.pick(.up([up(s.wants[0], "Lucky Fold"), up(s.wants[1], "Heron Park")], beside: [[up(want("a bookshop", .place), "Second Chapter")]]), now: at(9), calendar: cal, using: &r)); s.putUp(pick, now: at(9))
            #expect(s.others.count == 2 && s.others.first?.spot.name == "Second Chapter", "\(pick.spot.name), then \(s.others.map(\.spot.name))")
        }
    }
    /// Whoever would like dumplings gets noodles, and not a park, for as long as there's something to eat. The park is beside it.
    @Test func somethingToEatTakesThePlaceOfSomethingToEat() async throws {
        let town = Town([("noodles", "Elm Street Noodles", 17), ("park", "Heron Park", 9), ("coffee", "Small Hours", 6)])
        for seed in 1...20 as ClosedRange<UInt64> {
            var s = somebody([dumplings]); await s.ask(.want(dumplings), Around(town: town), seed: seed)
            #expect(s.current?.spot.name == "Elm Street Noodles" && s.others.map(\.spot.name) == ["Heron Park"], "\(s.current?.spot.name ?? "nowhere"), then \(s.others.map(\.spot.name))")
        }
        // On Christmas Day the noodles are likely shut, and a park never is. That goes for the night before too.
        for now in [at(9, day: 25, month: 12), at(21, day: 24, month: 12)] {
            var leads: Set<String> = []
            for seed in 1...20 as ClosedRange<UInt64> {
                var s = somebody([dumplings], now: now); await s.ask(.want(dumplings), Around(town: town, sky: clear(from: at(0, day: 24, month: 12), hours: 156), now: now), seed: seed)
                leads.insert(s.current?.spot.name ?? "nowhere")
            }
            #expect(leads.contains("Heron Park"), "\(leads)")
        }
    }
    /// What keeps them from something to eat doesn't have to keep them from a park.
    @Test func aParkTodayComesBeforeCoffeeTomorrow() async throws {
        let good = want("good bread"), town = Town([("coffee", "Small Hours", 6), ("park", "Heron Park", 9)])
        // It blows until five, and that's when the coffee shops close.
        for seed in 1...10 as ClosedRange<UInt64> {
            var s = somebody([good]); await s.ask(.want(good), Around(town: town, sky: clear(hours: 156, change: { if $0.start < at(17) { $0.windMph = 40 } })), seed: seed)
            #expect(s.current?.spot.name == "Heron Park" && s.current.map { cal.isDate($0.leave, inSameDayAs: at(9)) } == true, "\(s.phase)")
            #expect(s.others.map(\.spot.name) == ["Small Hours"])
        }
        // It blows today and tomorrow, and every day after that until five.
        var s = somebody([good]); await s.ask(.want(good), Around(town: town, sky: clear(hours: 156, change: { if $0.start < at(0, day: 14) || cal.component(.hour, from: $0.start) < 17 { $0.windMph = 40 } })))
        #expect(s.phase == .closed(.weather("It's too windy")) && Set(s.goodDays.map(\.spot.name)) == ["Heron Park"], "\(s.phase), \(s.goodDays.map(\.spot.name))")
    }
    @Test func theClosestIsSaidToBeTheClosest() async throws {
        var s = somebody(); await s.ask(.want(dumplings), Around(town: Town([("noodles", "Elm Street Noodles", 38), ("park", "Heron Park", 31), ("dumplings", "Lucky Fold", 36)])))
        #expect(s.current?.spot.name == "Heron Park" && line(s) == "Nothing within 25 minutes. This is the closest.")
        #expect(s.others.map(\.spot.name) == ["Lucky Fold", "Elm Street Noodles"], "what they asked for, and then the next closest")
        var only = somebody(); await only.ask(.want(dumplings), Around(town: Town([("dumplings", "Lucky Fold", 36), ("park", "Heron Park", 39)])))
        #expect(only.current?.spot.name == "Lucky Fold" && only.others.map(\.spot.name) == ["Heron Park"] && line(only) == "Nothing within 25 minutes. This is the closest.")
    }
    @Test func nothingWithinFortyMinutesIsNothingNear() async {
        let town = Town([("dumplings", "Lucky Fold", 55), ("park", "Heron Park", 44)]); var s = somebody()
        await s.ask(.want(dumplings), Around(town: town))
        #expect(words.nothingNear(s) == "Nothing like that is within 40 minutes on foot.", "it looked farther than their 25")
        #expect(s.phase == .closed(.nearby))
        #expect(Kind.mostLiked.allSatisfy { town.questions.contains("\($0.standIn!.lookup.query), foot") }, "everything most people like was looked for: \(town.questions)")
    }
    /// The daily sign, "Get me moving" and the first one after setup go the same way.
    @Test(arguments: [nil, .minutes(25, .soon), .minutes(15, .laterToday)] as [Ask?]) func everyLookGoesTheSameWay(ask: Ask?) async throws {
        var s = somebody([dumplings, want("curry")]); await s.ask(ask, Around(town: Town([("noodles", "Elm Street Noodles", 13), ("dumplings", "Lucky Fold", 38)]), now: at(12)))
        let lead = try #require(s.current)
        #expect(lead.spot.name == "Elm Street Noodles")
        // Minutes are all that "Get me moving" asks for, so it's exactly what they wanted. The daily sign is about their list.
        #expect(line(s) == (ask == nil ? "Nothing on your list within 25 minutes. This is close by." : nil))
        #expect(s.others.map(\.spot.name) == (ask == nil ? ["Lucky Fold"] : []))
    }
    /// After setup there's often one thing on the list, and then that's what the line is about.
    @Test func aListOfOneThingIsCalledByItsName() async throws {
        let near = [("park", "Heron Park", 9), ("record store", "Side B", 14)]
        var s = somebody(); await s.ask(nil, Around(town: Town(near + [("dumplings", "Lucky Fold", 38)])))
        #expect(line(s) == "No dumplings within 25 minutes. This is close by." && s.others.first?.spot.name == "Lucky Fold")
        // Something to do is one thing too, however many kinds of place there are for it.
        let music = try #require(Joy("Live music", [Joy.Kind("a jazz bar", "jazz bar"), Joy.Kind("a small stage", "live music venue")])); s = somebody([]) { $0.enjoy(music, music.kinds) }
        await s.ask(nil, Around(town: Town(near))); #expect(line(s) == "No live music within 25 minutes. This is close by.")
        await s.ask(.want(s.wants[1]), Around(town: Town(near))); #expect(line(s) == "No live music within 25 minutes. This is close by.", "typed again, it's the one from their list, and still called what they call it")
        // Somebody to see isn't something there's none of.
        s = somebody([want("Maya", .person)]); await s.ask(nil, Around(town: Town(near))); #expect(line(s) == nil || line(s) == "Nothing on your list within 25 minutes. This is close by.")
    }
    /// Something better is looked for the same way, so it's never empty-handed either.
    @Test func closerIsNeverEmptyHanded() async throws {
        let around = Around(town: Town([("dumplings", "Lucky Fold", 20), ("noodles", "Elm Street Noodles", 12)])); var s = somebody()
        await s.ask(.want(dumplings), around); #expect(s.current?.minutes == 20)
        s.better(.tooFar, now: at(9), calendar: cal); await s.finish(around)
        #expect(s.current?.spot.name == "Elm Street Noodles" && line(s) == "No dumplings within 19 minutes. This is close by." && s.others.isEmpty, "what was too far isn't put beside it")
    }
    /// A minute less isn't what anybody means by it. What saves a good bit of the way leads, and what doesn't is only up when that's all there is.
    @Test(arguments: [nil, .minutes(25, .soon), .minutes(25, .now), .minutes(25, .tomorrow)] as [Ask?]) func closerIsAGoodBitCloser(ask: Ask?) async throws {
        let far = ("park", "Heron Park", 16), list = [want("a park", .place), want("curry"), want("noodles"), dumplings]
        for seed in 0..<12 {
            var around = Around(town: Town([far]), now: at(12)), s = somebody(list); await s.ask(ask, around); #expect(s.current?.minutes == 16)
            around.town = Town([far, ("curry", "The Kettle", 15), ("noodles", "Elm Street Noodles", 12), ("dumplings", "Lucky Fold", 5)]); around.lately = Lately()
            s.better(.tooFar, now: at(12), calendar: cal); await s.finish(around, seed: UInt64(seed))
            #expect(try #require(s.current).minutes <= 12 && s.others.first.map { $0.minutes <= 12 } != false, "\(s.current!.minutes) after 16, with \(s.others.map(\.minutes)) under it")
        }
        var around = Around(town: Town([far]), now: at(12)), s = somebody(list); await s.ask(ask, around)
        around.town = Town([far, ("curry", "The Kettle", 15)]); around.lately = Lately(); s.better(.tooFar, now: at(12), calendar: cal); await s.finish(around)
        #expect(s.current?.minutes == 15, "and it's still closer")
    }
    /// "Not today" is all that ends the looking. With nothing else in the world, what was up is what there is, and the line says so.
    @Test(arguments: [(Taste.Reason.notInTheMood, "There's nothing else that fits."), (.tooFar, "There's nothing closer that fits."), (.badTime, "There's no other time that fits.")])
    func withNothingBetterItsWhatWasUp(reason: Taste.Reason, says: String) async throws {
        for ask in [nil, .want(dumplings), .minutes(25, .soon)] as [Ask?] {
            var around = Around(town: Town([("dumplings", "Lucky Fold", 14), ("curry", "The Kettle", 16), ("park", "Heron Park", 18)]), now: at(12)), s = somebody([dumplings, want("curry"), want("a park", .place)])
            await s.ask(ask, around); let was = [try #require(s.current)] + s.others
            // Now the map knows nothing at all.
            around.town = Town([]); around.lately = Lately(); s.better(reason, now: at(12), calendar: cal); await s.finish(around)
            #expect([try #require(s.current)].map(\.want) + s.others.map(\.want) == was.map(\.want).reduce(into: []) { if !$0.contains($1) { $0.append($1) } } && line(s) == says, "\(line(s) ?? "nothing") for \(was.map(\.want.words))")
            s.back(now: at(12)); #expect(s.current?.id == was[0].id && line(s) == nil)
        }
    }
    /// Somebody who likes evenings and asked for now gets it once more for now, and not for tonight.
    @Test func itsBackAtTheTimeTheyAskedFor() async throws {
        var around = Around(town: Town([("park", "Heron Park", 15)]), now: at(9)), s = somebody([want("a park", .place)]) { $0.rules.parts = [.evening] }
        await s.ask(.minutes(25, .soon), around); #expect(try #require(s.current).leave < at(11))
        around.town = Town([]); around.lately = Lately(); s.better(.notInTheMood, now: at(9), calendar: cal); await s.finish(around)
        #expect(try #require(s.current).leave < at(11) && line(s) == "There's nothing else that fits.", "\(s.current!.leave)")
    }
    /// Something was up a moment ago, so there is something near. If there's no time left for it, the time is what's in the way, and not the place.
    @Test func whatWasUpIsStillNearWhenThereIsNoTimeForIt() async throws {
        var around = Around(town: Town([("park", "Heron Park", 15)]), now: at(9)), s = somebody([want("a park", .place)])
        await s.ask(nil, around); #expect(s.current?.spot.name == "Heron Park")
        around.town = Town([]); around.lately = Lately(); around.busy = [DateInterval(start: at(0), duration: 14 * 86400)]
        s.better(.notInTheMood, now: at(9), calendar: cal); await s.finish(around)
        #expect(s.phase == .closed(.time), "\(s.phase)")
        // With nothing up before, there really is nothing near.
        s = somebody([want("a park", .place)]); await s.ask(nil, around); #expect(s.phase == .closed(.nearby), "\(s.phase)")
    }
    /// The rest of their list comes before anything we'd think of, and that needs no explaining.
    @Test func theRestOfTheirListComesFirst() async throws {
        let list = [dumplings, want("curry"), want("the arcade", .place), want("a museum", .place), want("ice cream")]
        var leads: Set<String> = []
        for seed in 0..<20 as Range<UInt64> {
            var s = somebody(list); await s.ask(nil, Around(town: Town([("ice cream", "The Scoop", 12), ("park", "Heron Park", 9)]), now: at(12)), seed: seed)
            #expect(s.current?.spot.name == "The Scoop" && line(s) == nil, "\(seed): \(line(s) ?? "nothing")")
            // But something close by for today comes before something they didn't ask for by name on Thursday.
            let week = Around(town: Town([("museum", "The Old Mill", 12), ("park", "Heron Park", 9)]), busy: [12, 13].map { DateInterval(start: at(10, day: $0), end: at(18, day: $0)) }, now: at(8))
            s = somebody(list); await s.ask(nil, week, seed: seed); leads.insert("\(s.current?.spot.name ?? "nowhere"): \(line(s) ?? "nothing")")
        }
        #expect(leads == ["Heron Park: This isn't on your list, and it's close by.", "The Old Mill: Nothing fits today or tomorrow. This is the next one."])
        // A long list isn't looked for down to the last thing, so nobody says there's nothing on it.
        var s = somebody(list + [want("ramen"), want("tacos"), want("breakfast"), want("a climbing wall", .place)]); await s.ask(nil, Around(town: Town([("park", "Heron Park", 9)]), now: at(12)))
        #expect(s.current?.spot.name == "Heron Park" && line(s) == "This isn't on your list, and it's close by.")
    }
    /// Something can be close by and never fit, and then nobody says there's nothing.
    @Test func whatNeverFitsIsntNothing() async throws {
        let music = want("live music", .place), around = Around(town: Town([(query(for: "live music"), "The Cellar", 12), ("park", "Heron Park", 31)]))
        for (ask, says) in [(Ask.minutes(25, .soon), "Nothing that fits within 25 minutes. This is the closest."), (.want(music), "No good time for live music. This is the next best thing."), (nil, "No good time for live music. This is the next best thing.")] as [(Ask?, String)] {
            var s = somebody([music]) { $0.rules.latestHour = 14 }; await s.ask(ask, around)
            #expect(s.current?.spot.name == "Heron Park" && line(s) == says, "\(line(s) ?? "nothing")")
        }
    }
    @Test func aPlaceRoundTheCornerIsNearEnough() async {
        var s = somebody(); await s.ask(.want(dumplings), Around(town: Town([("dumplings", "Lucky Fold", 2), ("noodles", "Elm Street Noodles", 14)])))
        #expect(s.current?.spot.name == "Lucky Fold" && line(s) == nil, "there are dumplings, so nobody says there are none")
        var both = somebody(); await both.ask(.want(dumplings), Around(town: Town([("dumplings", "Lucky Fold", 2), ("dumplings", "Second Fold", 11)])))
        #expect(both.current?.spot.name == "Second Fold" && both.others.isEmpty, "the walk is the point, if there is one")
        // And if something round the corner is all there is instead, it's still somewhere to go.
        var park = somebody(); await park.ask(.want(dumplings), Around(town: Town([("park", "Heron Park", 2), ("dumplings", "Lucky Fold", 38)])))
        #expect(park.current?.spot.name == "Heron Park" && line(park) == "No dumplings within 25 minutes. This is close by." && park.others.map(\.spot.name) == ["Lucky Fold"])
    }
    /// Somebody to see comes along to wherever it is instead.
    @Test func aPersonStillComesAlong() async throws {
        var s = somebody(); await s.ask(.want(want("Maya", .person)), Around(town: Town([("coffee", "Small Hours", 12)])))
        let lead = try #require(s.current)
        #expect(lead.spot.name == "Small Hours" && lead.friend == "Maya" && line(s) == nil, "\(line(s) ?? "nothing")")
    }
    @Test(arguments: [("the view at sunset", Want.Kind.place, "Nothing like that"), ("a bookshop", .place, "No bookshop"), ("good coffee", .food, "No good coffee"), ("somewhere I've never been", .place, "Nothing like that"), ("lemons, basil, pasta", .food, "Nothing like that"), ("some fresh air", .place, "No fresh air")])
    func theLineIsInTheirWordsWhenItCanBe(typed: String, kind: Want.Kind, starts: String) {
        var o = outing(); o.miss = .near(want(typed, kind).nameable, within: 25)
        #expect(words.above(o)?.about == "\(starts) within 25 minutes. This is close by.")
        Tongue.$pretend.withValue(.spanish) { #expect(words.above(o)?.about?.hasPrefix("No hay ") == true) }
    }

    // MARK: What would do instead

    @Test func everyKindHasAFamilyOfItsOwn() throws {
        for kind in Kind.allCases {
            let family = kind.family
            #expect(family.count >= 2 && Set(family).count == family.count && !family.contains(kind), "\(kind)")
            // A food never leads to a place, or the other way round. Somebody to see leads to somewhere to sit down.
            if kind != .seeingSomeone { #expect(family.allSatisfy { $0.isFood == kind.isFood }, "\(kind): \(family)") }
            for other in family { #expect(other.standIn != nil, "\(kind) leads to \(other), and nothing finds that") }
        }
        #expect(Kind.dumplings.family == [.noodles, .soup, .sushi, .curry] && Kind.climbing.family == [.swimming, .ballGames, .skating, .trail])
        #expect(Kind.bookshop.family == [.library, .recordShop, .art] && Kind.seeingSomeone.family == [.coffee, .park])
    }
    @Test func aStandInIsAWantLikeAnyOther() throws {
        let all = Kind.allCases.compactMap { kind in kind.standIn.map { (kind, $0) } }
        #expect(Set(all.map(\.1.id)).count == all.count && all.count > 30)
        for (kind, want) in all {
            #expect(Kind.of(want) == kind && kind.standIn?.id == want.id && !want.isOnePlace && want.kind == (kind.isFood ? .food : .place), "\(want.words): \(Kind.of(want))")
            #expect(want.lookup.foodOnly == kind.isFood && !want.lookup.isNamed)
            let (spanish, lookup) = try Tongue.$pretend.withValue(.spanish) { let it = try #require(kind.standIn); return (it, it.lookup) }
            #expect(spanish.id == want.id && lookup == want.lookup && Tongue.spanishSentences[want.words] == spanish.words, "\(want.words): \(lookup)")
        }
        // What's learned about it has words of its own in "What it knows".
        var s = somebody(); let noodles = try #require(Kind.noodles.standIn); s.refuse(noodles)
        #expect(s.hunches.contains { $0.id == "want/\(noodles.id)" })
    }
    @Test func whatTheyWontHaveIsntOffered() throws {
        var s = somebody([dumplings]); s.look(for: .want(dumplings), now: at(9), calendar: cal)
        let first = s.standIns(for: [dumplings]); #expect(first.map(\.words) == ["noodles", "soup", "sushi", "a park"], "the closest first, and one that most people like")
        #expect(s.standIns(for: [dumplings] + first, isLast: true).map(\.words) == ["good coffee", "a bakery", "a bookshop"], "and if none of those is near, the rest of what most people like")
        // Their own noodles, with all that's been learned about them, and not ours.
        let ramen = want("ramen"); s.add(ramen)
        #expect(s.standIns(for: [dumplings]).first == ramen)
        s.refuse(ramen); s.look(for: .want(dumplings), now: at(9), calendar: cal)
        #expect(s.standIns(for: [dumplings]).map(\.words) == ["soup", "sushi", "curry", "a park"], "they keep saying no to noodles")
        // For the daily sign, what's left of their own list comes first.
        s = somebody([dumplings, want("curry"), want("the arcade", .place), want("pho")]); s.look(now: at(9), calendar: cal)
        #expect(s.standIns(for: [dumplings]).prefix(2).map(\.words) == ["curry", "the arcade"])
    }
    @Test func nowhereTheyAvoidIsUsed() async {
        let town = Town([("dumplings", "Lucky Fold", 38), ("noodles", "Elm Street Noodles", 14), ("soup", "The Ladle", 16)]); var s = somebody()
        s.avoid("Elm Street Noodles@" + (town.shops[1]).key(in: town), true)
        await s.ask(.want(dumplings), Around(town: town)); #expect(s.current?.spot.name == "The Ladle")
        // And nobody asks how far it is, so the ones that are any use get asked about.
        let folds = Town([("dumplings", "One", 11), ("dumplings", "Two", 14), ("dumplings", "Three", 17), ("dumplings", "Four", 20)]); s = somebody()
        for shop in folds.shops.prefix(3) { s.avoid("\(shop.name)@" + shop.key(in: folds), true) }
        await s.ask(.want(dumplings), Around(town: folds)); #expect(s.current?.spot.name == "Four" && folds.questions.count == 2, "\(folds.questions)")
    }
    /// A yes to something like it says that much, and nothing about dumplings.
    @Test func aStandInTeachesOnlyAboutItself() async throws {
        let around = Around(town: Town([("dumplings", "Lucky Fold", 38), ("noodles", "Elm Street Noodles", 14)])); var s = somebody()
        await s.ask(.want(dumplings), around); #expect(s.taste == Taste(), "being shown one teaches nothing")
        let lead = try #require(s.current); s.yes(now: at(9), calendar: cal)
        #expect(s.taste.belief("want/\(lead.want.id)").answers > 0 && s.taste.belief("want/\(s.wants[0].id)").answers == 0)
        #expect(s.wants.map(\.words) == ["dumplings"], "and their list is theirs")
    }
    /// Somebody who typed "bird watching" gets a park and a lake for it, both called that.
    @Test func twoWithTheSameWordsArentBothUnderOr() async throws {
        let joy = Joy("Bird watching", [])!, park = Want("bird watching", .place, joy: joy.id, search: "park")!, lake = Want("bird watching", .place, joy: joy.id, search: "lake")!, books = want("a bookshop", .place)
        let shops = [spot("Heron Park", 12), spot("Heron Pond", 14), spot("Second Chapter", 16)]
        func found(_ wants: [Want]) -> [Outing] { zip(wants, shops).flatMap { want, spot in [10, 11, 12].map { Outing(want: want, spot: spot, leave: at($0), hour: clear().hours[$0]) } } }
        for seed in 0..<20 as Range<UInt64> {
            var r = SplitMix(seed), s = somebody([want("a pond", .place)]); s.look(for: .minutes(25, .soon), now: at(9), calendar: cal)
            s.found(.success(found([park, lake, books])), now: at(9), calendar: cal, using: &r)
            let up = [try #require(s.current)] + s.others
            #expect(Set(up.prefix(2).map(\.want.words)).count == 2, "\(up.map(\.want.words))")
            #expect(up.count == 3, "with nothing else left, the other one is still a choice")
        }
    }

    /// "Books & art" for tomorrow once brought two libraries, while the big bookshop and the main library were nearer than either and nobody had asked how far those are.
    @Test func aJoyWithSeveralKindsBringsSeveralKinds() async throws {
        let kinds = try #require(Joy.anyOfIt.first { $0.words == "Books & art" }).kinds, joy = try #require(Joy("Books & art", kinds))
        // In the order a map has them: what it names first is what most people mean.
        let shops = [("bookstore", "Second Chapter", 6), ("bookstore", "Side Street Books", 14), ("bookstore", "Slow Pages", 20), ("bookstore", "Last Page", 22), ("public library", "Elm Public Library", 17), ("public library", "West Branch", 12), ("public library", "Hill Branch", 13), ("public library", "Lake Branch", 14), ("public library", "Pond Branch", 15)]
        for seed in 0..<20 as Range<UInt64> {
            let around = Around(town: Town(shops)); var s = somebody { $0.enjoy(joy, kinds) }
            await s.ask(.want(try #require(s.joys.first { $0.id == joy.id }?.whole)), around, seed: seed)
            let up = [try #require(s.current)] + s.others
            #expect(up.count == 3 && Set(up.prefix(2).map(\.want.id)).count == 2, "\(up.map(\.want.words))")
            #expect(Set(up.map(\.spot.key)).count == 3, "\(up.map(\.spot.name))")
        }
        let town = Town(shops), found = await Around(town: town).find(["bookstore", "public library"].map { Lookup(query: $0) }, Rules(), Bounds(most: 6, until: .now + .seconds(600)))
        #expect(Set(found.spots.values.joined().map(\.name)).isSuperset(of: ["Second Chapter", "Elm Public Library"]), "with two questions for each, it knows how far the first ones are")
    }
    /// Somebody asked for climbing and was sent to "a trail to warm up on", with a climbing wall in reach. What they've asked for leads, however near the rest is and whatever the large model would rather have. With none of it in reach, or only shut, the rest will do.
    @Test(arguments: [("Climbing", "climbing gym", "hiking trail"), ("Climbing", "bouldering", "hiking trail"), ("Yoga", "yoga studio", "park"), ("Swimming", "swimming pool", "marina"), ("Swimming", "swimming pool", "spa"), ("Skating", "ice skating rink", "trail"), ("Gardens", "community garden", "florist"), ("Games", "arcade", "cafe")])
    func whatTheyAskedForComesBeforeWhatGoesWithIt(_ wish: String, _ itself: String, _ more: String) async throws {
        let kinds = try #require(Joy.known(wish)), joy = try #require(Joy(wish, kinds)), shut = open("8-22", on: [])
        func asked(_ shops: [(String, String, Int)], _ says: [String: [String: Any]] = [:], _ seed: UInt64 = 5) async -> Stall {
            var s = somebody([], now: at(12)) { $0.enjoy(joy, joy.kinds); $0.getsHelp = true }
            await s.ask(.want(joy.whole!), Around(town: Town(shops), now: at(12), helper: Helper(says)), seed: seed) { note in Advice(order: note.places.indices.filter { note.places[$0].far == .short }.map { $0 + 1 }) }
            return s
        }
        let both = [(more, "Heron Park", 4), (itself, "The Wall", 22)]
        for seed in 0..<8 as Range<UInt64> { let s = await asked(both, [:], seed); #expect(s.current?.spot.name == "The Wall" && s.others.map(\.spot.name) == ["Heron Park"], "\(s.current?.spot.name ?? "nothing"), then \(s.others.map(\.spot.name))") }
        #expect(await asked([both[0]]).current?.spot.name == "Heron Park"); #expect(await asked(both, ["The Wall": shut]).current?.spot.name == "Heron Park")
    }

    // MARK: What it asks

    @Test(arguments: [Pay.foot, .bike, .either], [true, false]) func aLookKeepsToThirtyQuestions(pay: Pay, knowsBikes: Bool) async {
        // The worst there is: everything's there, a little too far, and so is what would do instead.
        let list = ["dumplings", "noodles", "soup", "sushi", "curry", "tacos"].map { want($0) }
        let searches = list.map(\.words) + ["coffee", "park", "bakery", query(for: "a bookshop"), "burger", "sandwich", "pizza"], way: Way = pay == .foot ? .foot : .bike
        #expect(Look.atFirst + 4 + Kind.mostLiked.count - 1 <= Look.most - Look.forecast - Look.streets, "whatever the first look takes, there's room for the second")
        for minutes in [[26, 27, 28, 29], [12, 26, 31, 39], [45, 50]] {
            for ask in [nil, .want(list[0]), .minutes(10, .soon), .minutes(25, .tomorrow)] as [Ask?] {
                let town = Town(searches.flatMap { search in minutes.map { Town.Shop(search: search, name: "\(search) \($0)", minutes: $0, way: way) } }, knowsBikes: knowsBikes), around = Around(town: town)
                var s = somebody(list) { $0.rules.pay = pay }; let count = await s.ask(ask, around)
                let all = town.questions.count + around.forecasts + 1 + (pay == .foot ? 0 : 1)
                #expect(count == town.questions.count && all < 30, "\(all) questions")
                #expect(Set(town.questions).count == town.questions.count, "nothing is asked twice: \(town.questions)")
            }
        }
        // And when nothing answers the first time.
        let down = Town([], isDown: true), around = Around(town: down, sky: nil); var s = somebody(list) { $0.rules.pay = pay }
        await s.ask(nil, around); #expect(down.questions.count + 2 * around.forecasts + 2 < 30 && s.phase == .closed(.offline))
        #expect(down.lines.count == Set(down.questions).count, "a second try isn't written down")
    }
    /// Everything on their list is over the river, and finding that out takes all the questions the first time round may ask. What's on this side is found all the same.
    @Test(arguments: [Pay.foot, .bike, .either]) func theresAlwaysEnoughLeftForWhatMostPeopleLike(pay: Pay) async {
        let list = ["dumplings", "noodles", "soup", "sushi", "curry", "tacos"].map { want($0) }, way: Way = pay == .foot ? .foot : .bike
        let town = Town(list.flatMap { want in [20, 22, 24].map { Town.Shop(search: want.words, name: "\(want.words) \($0)", minutes: $0, way: way) } } + [.init(search: query(for: "a bookshop"), name: "Second Chapter", minutes: 9, way: way)], knowsBikes: false, streets: 1.5)
        // Not the first suggestion ever: that one goes a bit farther for what's on their list.
        var s = somebody(list) { $0.rules.pay = pay }; await s.ask(nil, Around(town: Town([.init(search: query(for: "a bookshop"), name: "Side B", minutes: 9, way: way)]))); s.leave(now: at(9)); let count = await s.ask(nil, Around(town: town))
        #expect(s.current?.spot.name == "Second Chapter" && count <= Look.most - Look.forecast - Look.streets, "\(s.phase), after \(town.questions)")
    }
    /// Closer, another time, something different, and round again, on a map that has had enough after fifty travel times. They take fewer than that, and fewer still since somebody who has named dumplings goes on getting dumplings. So it's also tried on one that has had enough after three.
    @Test(arguments: [Pay.foot, .either], [50, 3]) func sixLooksInARowAllLeadSomewhere(pay: Pay, most: Int) async throws {
        let searches = ["dumplings", "noodles", "soup", "sushi", "curry", "tacos", "coffee", "park", "bakery", query(for: "a bookshop"), "public library", "record store", "art gallery", "garden", "trail", "marina", "sandwich", "pizza"]
        let town = Town(searches.flatMap { search in [6, 13, 19, 24, 33].map { Town.Shop(search: search, name: "\(search) \($0)", minutes: $0) } + [Town.Shop(search: search, name: "\(search) by bike", minutes: 17, way: .bike)] }, most: most)
        let list = [dumplings, want("curry"), want("a bookshop", .place), want("tacos"), want("a garden", .place), want("pizza")]
        var s = somebody(list) { $0.rules.pay = pay }, around = Around(town: town)
        await s.ask(.want(dumplings), around); #expect(s.current != nil)
        var limit = 25
        for (i, reason) in [Taste.Reason.notInTheMood, .badTime, .tooFar, .notInTheMood, .tooFar].enumerated() {
            let was = try #require(s.current)
            around.now += 10; s.better(reason, now: around.now, calendar: cal); await s.finish(around, seed: UInt64(i))
            let lead = try #require(s.current, "look \(i + 2), after \(reason), found nothing: \(s.phase)")
            if reason == .tooFar { limit = was.minutes - 1; #expect(lead.minutes <= limit || lead.miss == .far(within: limit), "\(lead.minutes) after \(was.minutes)") } else { #expect(lead.minutes <= Reach.aBit(past: 25, upTo: 40), "once the near ones were all up, it's dumplings a bit farther") }
        }
        #expect(Set(town.questions).count == town.questions.count, "nothing is asked twice")
        let written = town.lines.reduce(0) { if case .times(let n) = $1 { $0 + n } else { $0 + 1 } }
        #expect(written == town.questions.count, "and what wasn't asked isn't written down")
        let times = town.questions.count { $0.contains("true") || $0.contains("false") }; #expect(most == 50 ? times <= 50 : times > most, "\(times) travel times")
    }
    /// Without a word from the map on how long it takes, the straight line says about how long, and rather too much than too little.
    @Test func aMapThatHasHadEnoughDropsNoPlace() async throws {
        let town = Town([.init(search: "dumplings", name: "Lucky Fold", minutes: 14), .init(search: "dumplings", name: "Second Fold", minutes: 16)], most: 0); var around = Around(town: town), s = somebody()
        await s.ask(.want(dumplings), around)
        let lead = try #require(s.current)
        #expect(lead.spot.name == "Lucky Fold" && (15...25).contains(lead.minutes), "\(lead.minutes)")
        // It isn't asked again for a minute, and all of them are still there.
        let asked = town.questions.count; await s.ask(.want(dumplings), around)
        #expect(town.questions.count == asked && Set(([s.current].compactMap(\.self) + s.others).map(\.spot.name)) == ["Lucky Fold", "Second Fold"])
        around.now += 61; await s.ask(.want(dumplings), around); #expect(town.questions.count == asked + 2, "and then it is")
    }
    @Test func whatTheMapSaidIsGoodForTenMinutesAndAHundredMeters() async {
        let town = Town([("dumplings", "Lucky Fold", 14)]), lately = Lately(), search = Lookup(query: "dumplings")
        func find(_ here: Dot, _ now: Date) async -> Int { var f = Finder(map: town, lately: lately, from: here, now: now, Bounds(most: 9, until: .now + .seconds(600))); f.moment = .zero; return await f.find([search], Rules()).asked }
        func north(_ meters: Double) -> Dot { Dot(home.latitude + meters / 111_320, home.longitude) }
        #expect(await find(home, at(9)) == 2)
        #expect(await find(home, at(9, 9)) == 0)
        #expect(await find(north(90), at(9, 9)) == 0, "a few doors down it's all the same")
        #expect(await find(home, at(9, 11)) == 2, "that was ten minutes ago")
        #expect(await find(north(150), at(9, 12)) == 2, "and this is from somewhere else")
    }
    @Test func aQuestionThatFailsIsAskedOnceMore() async {
        final class Shaky: Map {
            let tries = Mutex(0), fails: Int, error: any Error; init(fails: Int, _ error: any Error = URLError(.timedOut)) { self.fails = fails; self.error = error }
            func search(_ lookup: Lookup, within meters: Double, _ way: Way) async throws -> [Somewhere] { if tries.withLock({ $0 += 1; return $0 <= fails }) { throw error }; return [Somewhere("Lucky Fold", Dot(home.latitude + 0.008, home.longitude))] }
            func minutes(to place: Dot, _ way: Way, asWalk: Bool) async throws -> Int? { 14 }
            let lines = Mutex(0); func write(_ asked: Asked) async { lines.withLock { $0 += 1 } }
        }
        func find(_ map: Shaky, until: Duration = .seconds(600)) async -> Found { var f = Finder(map: map, lately: Lately(), from: home, now: at(9), Bounds(most: 9, until: .now + until)); f.moment = .milliseconds(1); return await f.find([Lookup(query: "dumplings")], Rules()) }
        let once = Shaky(fails: 1), twice = Shaky(fails: 2), enough = Shaky(fails: 1, Enough()), late = Shaky(fails: 1)
        #expect(await find(once).spots.values.first?.count == 1 && once.lines.withLock { $0 } == 2, "written down once")
        #expect(await find(twice).spots.isEmpty && twice.tries.withLock { $0 } == 2, "and not a third time")
        #expect(await find(enough).spots.isEmpty && enough.tries.withLock { $0 } == 1, "a map that has had enough is left alone")
        #expect(await find(late, until: .zero).spots.isEmpty && late.tries.withLock { $0 } <= 1, "nor once the time for looking is up")
    }
    /// The forecast service mostly answers in a moment, and now and then it takes many seconds over one question. Then the same question goes out once more, and whichever answer comes first counts. A no is a no at once, and there's never a third.
    @Test(.timeLimit(.minutes(5))) func aQuestionThatHangsIsAskedOnceMore() async throws {
        struct No: Error {}; let tries = Mutex(0), start = ContinuousClock.now
        func ask(_ hangs: Int, _ error: (any Error)? = nil) async throws -> Int {
            try await twice(until: .now + .seconds(600), moment: .milliseconds(1), slow: .milliseconds(50), unless: { $0 is No }) { let n = tries.withLock { $0 += 1; return $0 }; if n <= hangs { try await Task.sleep(for: .seconds(60)) }; if let error { throw error }; return n }
        }
        #expect(try await ask(1) == 2); tries.withLock { $0 = 0 }
        await #expect(throws: No.self) { try await ask(0, No()) }; #expect(tries.withLock { $0 } == 1); tries.withLock { $0 = 0 }
        await #expect(throws: URLError.self) { try await ask(0, URLError(.timedOut)) }; #expect(tries.withLock { $0 } == 2 && ContinuousClock.now - start < .seconds(240))
    }
    /// Everybody takes a while to answer, and it's written down who was asked when. What a look takes is how many answers it had to wait for one after another.
    private struct Slow: Scout {
        final class Log: Sendable {
            private let all = Mutex<[(asked: ContinuousClock.Instant, said: ContinuousClock.Instant)]>([]), takes: Duration
            init(takes: Duration) { self.takes = takes }
            func second<T>(_ answer: () async throws -> T) async rethrows -> T {
                let asked = ContinuousClock.now; try? await Task.sleep(for: takes); all.withLock { $0.append((asked, .now)) }
                return try await answer()
            }
            var inLine: Int {
                all.withLock { all in
                    var line: [Int] = []; let all = all.sorted { $0.asked < $1.asked }
                    for one in all { line.append(1 + (zip(all, line).filter { $0.0.said <= one.asked }.map(\.1).max() ?? 0)) }
                    return line.max() ?? 0
                }
            }
        }
        struct Streets: Map {
            let town: Town, log: Log
            func search(_ lookup: Lookup, within meters: Double, _ way: Way) async throws -> [Somewhere] { try await log.second { try await town.search(lookup, within: meters, way) } }
            func minutes(to place: Dot, _ way: Way, asWalk: Bool) async throws -> Int? { try await log.second { try await town.minutes(to: place, way, asWalk: asWalk) } }
            func write(_ asked: Asked) async { await town.write(asked) }
        }
        /// How many answers one after another the forecast is: where to ask, and then for the hours.
        let real: Around, forecast: Int, log: Log
        func lookup(for want: Want) async -> Lookup { await real.lookup(for: want) }
        func find(_ searches: [Lookup], _ rules: Rules, _ bounds: Bounds) async -> Found { await Finder(map: Streets(town: real.town, log: log), lately: real.lately, from: home, now: real.now, bounds).find(searches, rules) }
        func sky() async throws -> Sky { for _ in 1..<forecast { await log.second {} }; return try await log.second { try await real.sky() } }
        func busy(_ span: DateInterval) async -> [DateInterval] { await log.second { await real.busy(span) } }
        func cards(_ ask: CardAsk) async -> CardNews? { await log.second { await real.cards(ask) } }
    }
    /// Maya's usual is the park, and that's a minute past their limit. She's worth it, whether she's on the list, was typed again or both, and also to somebody who never wants to go there alone. And whatever else is up is with her.
    @Test(arguments: [false, true]) func aFriendAskedForByNameIsWorthALongerWalk(noParks: Bool) async throws {
        for list in [[], [want("Maya", .person)], [dumplings, want("Maya", .person)]] {
            var s = somebody(list) { $0.rules.longestWalk = 15 }; if noParks { s.refuse(try #require(Kind.park.standIn)) }
            await s.ask(.want(want("Maya", .person)), Around(town: Town([("park", "Heron Park", 16), ("coffee", "Small Hours", 18)])))
            let up = [s.current].compactMap(\.self) + s.others
            #expect(up.map(\.spot.name) == ["Heron Park", "Small Hours"] && up.allSatisfy { $0.friend == "Maya" }, "\(up.map(\.spot.name)) with \(list.map(\.words))")
            #expect(line(s) == "Nowhere to go with Maya within 15 minutes. This is the closest.", "\(line(s) ?? "nothing") with \(list.map(\.words))")
        }
    }
    @Test func nobodyStandsInLineWhoCouldBeAskedAtOnce() async throws {
        /// The look somebody waits for, beside the same one where all the answers are there at once.
        func look(_ s: Stall, _ shops: [(String, String, Int)], forecast: Int = 2, takes: Duration) async -> (inLine: Int, asked: Int, says: String) {
            let around = Around(town: Town(shops)), twin = Around(town: Town(shops))
            func run(_ scout: some Scout) async -> (String, Look) { var r = SplitMix(5), look = Look(s, at: home, now: around.now, calendar: cal, using: &r); look.time = .seconds(600); look.thinks = look.time; look.glance = look.time; let answer = await look.run(scout); return (names(answer), look) }
            func names(_ answer: Look.Answer) -> String { if case .up(let all, let beside) = answer { "\(all.map(what)), \(beside.map { $0.map(what) })" } else { "\(answer)" } }
            func what(_ o: Outing) -> String { "\(o.want.words) at \(o.spot.name), \(o.minutes) min, \(o.leave), \(o.miss.map { "\($0)" } ?? "")" }
            let slow = Slow(real: around, forecast: forecast, log: .init(takes: takes)), (said, took) = await run(slow), (says, _) = await run(twin)
            #expect(said == says && around.town.questions.sorted() == twin.town.questions.sorted())
            return (slow.log.inLine, took.questions, said)
        }
        /// A Mac that's busy with something else can only make the line look longer, by asking too late. So then everybody takes longer to answer, and what's left is what really waits.
        func shortest(_ s: Stall, _ shops: [(String, String, Int)], forecast: Int = 2, _ inLine: Int) async -> (inLine: Int, asked: Int, says: String) {
            var last = await look(s, shops, forecast: forecast, takes: .seconds(1))
            for takes in [5, 20] where last.inLine > inLine { last = await look(s, shops, forecast: forecast, takes: .seconds(takes)) }
            return last
        }
        // Three things on a list, and the forecast and the calendar with them: where they are, how long it takes to get there, and until when they're open.
        let shops = [("dumplings", "Lucky Fold", 14), ("dumplings", "Second Fold", 18), ("bakery", "Crumb & Sons", 12), (query(for: "a bookshop"), "Second Chapter", 22)]
        var s = somebody([dumplings, bread, want("a bookshop", .place)]); s.look(now: at(9), calendar: cal)
        let usual = await shortest(s, shops, 3)
        #expect(usual.inLine == 3 && usual.asked == 7, "\(usual)")
        // There's live music, and never while they're out. Nobody waits for the forecast before looking for something else, however long it takes today.
        let music = want("live music", .place); s = somebody([music]) { $0.rules.latestHour = 14 }; s.look(for: .want(music), now: at(9), calendar: cal)
        let never = await shortest(s, [(query(for: "live music"), "Two Scoops", 12), ("park", "Heron Park", 14), ("coffee", "Small Hours", 16)], forecast: 3, 5)
        #expect(never.inLine == 5 && never.asked == 7 && never.says.contains("Heron Park"), "\(never)")
    }
    /// Where the map doesn't know the bike lanes, the first ride finds that out. The next one goes by the streets on foot right away.
    @Test func aMapWithoutBikeLanesIsOnlyAskedForThemOnce() async {
        let town = Town((1...3).map { .init(search: "bakery", name: "Crumb & Sons \($0)", minutes: 10 + $0, way: .bike) } + (1...3).map { .init(search: "coffee", name: "Small Hours \($0)", minutes: 11 + $0, way: .bike) }, knowsBikes: false)
        var rules = Rules(); rules.pay = .bike; let lately = Lately()
        func find(_ query: String, _ town: Town, from here: Dot = home, _ now: Date = at(9)) async -> (minutes: [Int], asked: Int) {
            var f = Finder(map: town, lately: lately, from: here, now: now, Bounds(most: 14, until: .now + .seconds(600))); f.moment = .zero
            let found = await f.find([Lookup(query: query)], rules); return (found.spots.values.first?.map(\.minutes) ?? [], found.asked)
        }
        let first = await find("bakery", town), next = await find("coffee", town)
        #expect(first.asked == 7 && next.asked == 4 && next.minutes.sorted() == [12, 13, 14], "\(first), \(next)")
        #expect(await find("coffee", town, at(9, 11)).asked == 7, "for ten minutes, like everything the map says")
        // One place without them can be on an island, and where there are some the others are asked about.
        let some = Lately(); some.keep(hasLanes: false, from: home, at(9)); #expect(!some.lacksLanes(home, at(9))); some.keep(hasLanes: false, from: home, at(9)); #expect(some.lacksLanes(home, at(9)))
        some.keep(hasLanes: true, from: home, at(9)); #expect(!some.lacksLanes(home, at(9)))
    }
    /// It says that it's looking for something else, and stops if nobody's waiting for that any more.
    @Test func itOnlyLooksFurtherForSomebodyWhosWaiting() async {
        for isWaiting in [true, false] {
            let town = Town([("noodles", "Elm Street Noodles", 14)]); var s = somebody(), r = SplitMix(1); s.look(for: .want(dumplings), now: at(9), calendar: cal)
            var look = Look(s, at: home, now: at(9), calendar: cal, using: &r); look.time = .seconds(600); look.thinks = look.time; let told = Mutex(0)
            _ = await look.run(Around(town: town)) { told.withLock { $0 += 1 }; return isWaiting }
            #expect(told.withLock { $0 } == 1 && town.questions.contains("noodles, foot") == isWaiting)
        }
        // Something that's there needs no second look.
        var s = somebody(), r = SplitMix(1); s.look(for: .want(dumplings), now: at(9), calendar: cal); var look = Look(s, at: home, now: at(9), calendar: cal, using: &r); look.time = .seconds(600); look.thinks = look.time; let told = Mutex(0)
        _ = await look.run(Around(town: Town([("dumplings", "Lucky Fold", 14)]))) { told.withLock { $0 += 1 }; return true }
        #expect(told.withLock { $0 } == 0)
    }
    /// A thing nobody could ask about isn't "nothing near", and nobody says there's none of it.
    @Test func silenceIsntNothingNear() async {
        var s = somebody(); await s.ask(.want(dumplings), Around(town: Town([], isDown: true))); #expect(s.phase == .closed(.offline))
        #expect(s.ask == .want(s.wants[0]) && !s.scarce.contains(s.wants[0].id))
        for (minutes, silent) in [(14, "curry"), (34, "curry"), (34, "soup")] {
            var s = somebody([dumplings, want("curry")]); await s.ask(nil, Around(town: Town([("noodles", "Elm Street Noodles", minutes)], silent: [silent])))
            #expect(s.current?.spot.name == "Elm Street Noodles" && line(s) == "The map only answered part of it. This is what it found.", "\(silent) at \(minutes): \(line(s) ?? "nothing")")
        }
    }

    // MARK: Nothing fits the time

    @Test func theNextTimeThatWorks() async throws {
        let town = Town([("bakery", "Crumb & Sons", 9), ("coffee", "Small Hours", 12), ("park", "Heron Park", 14)]), bread = want("good bread")
        // Nothing before nine tomorrow: the evening's gone.
        var late = Around(town: town, now: at(21)); var s = somebody([bread])
        await s.ask(.minutes(25, .soon), late)
        var lead = try #require(s.current)
        #expect(cal.isDate(lead.leave, inSameDayAs: at(9, day: 13)) && line(s) == "Nothing fits in the next two hours. This is the next one.")
        #expect(words.yes(lead, now: at(21)).hasPrefix("I'll go tomorrow at ") && s.others.allSatisfy { line(s) != nil && $0.miss == .time(.soon) })
        #expect(late.spans.map { Int($0.duration / 3600) } == [48, 168], "the calendar is asked about the days after only now")
        // Somebody whose week is full until Saturday.
        late.now = at(9); late.busy = [DateInterval(start: at(0), end: at(0, day: 16))]; let week = Around(town: town, busy: late.busy)
        s = somebody([bread]); await s.ask(nil, week); lead = try #require(s.current)
        #expect(cal.isDate(lead.leave, inSameDayAs: at(9, day: 16)) && line(s) == "Nothing fits today or tomorrow. This is the next one.")
        #expect(words.yes(lead, now: at(9)) == "I'll go Saturday \(words.at(lead.leave))" && words.facts(lead, now: at(9))[1].hasPrefix("Stay 20 minutes, home by "), "the day is said once")
        #expect(words.invitation(lead, now: at(9)).contains(" Saturday at ") && words.planned(lead.leave, now: at(9)).hasPrefix("for Saturday at "))
        let nudge = words.nudge(lead, now: at(9))
        #expect(nudge.title == "Good bread \(words.at(lead.leave))?" && nudge.body == "Open me and I'll check the weather first.")
        #expect(words.nudge(lead, now: at(8, day: 16)).body.hasPrefix("Leave in ten minutes."))
        Tongue.$pretend.withValue(.spanish) {
            let words = Words(calendar: cal, locale: Locale(identifier: "es_US"))
            #expect(words.yes(lead, now: at(9)).hasPrefix("Voy el sábado a la") && words.facts(lead, now: at(9))[1].hasPrefix("Quédate 20 minutos, en casa a la"), "\(words.facts(lead, now: at(9)))")
        }
    }
    /// With nothing after the time they said, something sooner is still better than nothing.
    @Test func soonerIsBetterThanNothing() async throws {
        var around = Around(town: Town([("dumplings", "Lucky Fold", 14), ("bakery", "Crumb & Sons", 9)]), sky: clear(from: at(0), hours: 22)), s = somebody()
        await s.ask(.minutes(25, .tomorrow), around)
        #expect(s.current.map { cal.isDate($0.leave, inSameDayAs: at(9)) } == true && line(s) == "Nothing fits tomorrow. This is the next one.")
        around.sky = clear(from: at(0), hours: 10); s = somebody([bread]); await s.ask(.minutes(25, .laterToday), around)
        #expect(s.current?.spot.name == "Crumb & Sons" && s.current!.leave < at(10) && line(s) == "Nothing fits later today. This is the next one.")
    }
    /// What it says about why is different every time, in both languages.
    @Test func everyReasonHasWordsOfItsOwn() {
        let all: [Miss] = [.near("dumplings", within: 25), .near(nil, within: 25), .other("dumplings"), .other(nil), .list(within: 25), .unlisted, .far(within: 25), .far(within: 25, isOther: true), .unfit(within: 25), .time(nil), .time(.soon), .time(.laterToday), .time(.tomorrow),
            .time(nil, isOther: true), .time(.soon, isOther: true), .time(.laterToday, isOther: true), .time(.tomorrow, isOther: true), .time(.now), .time(.now, isOther: true), .now(.dark(at(16, 30))), .now(.dark(nil)), .now(.busy(at(15))), .now(.busyUntil(at(15))), .never("dumplings"), .never(nil), .never("dumplings", isOther: true), .never(nil, isOther: true), .again(.tooFar), .again(.badTime), .again(.notInTheMood),
            .time(.tomorrowMorning), .time(.tomorrowAfternoon), .time(.tomorrowMorning, isOther: true), .time(.tomorrowAfternoon, isOther: true), .time(.tomorrowFrom(540)), .time(.tomorrowFrom(990)), .time(.tomorrowFrom(540), isOther: true), .time(.todayFrom(540)), .unknown(.tomorrow), .unknown(.laterToday), .unknown(.tonight), .unsure, .dark(.time(.soon)), .dark(.never("dumplings")), .dark(.never(nil)), .time(.tonight), .time(.tonight, isOther: true),
            .next("dumplings", nil), .next(nil, nil), .next("dumplings", .busy(at(15))), .next(nil, .busyUntil(at(15))), .next("dumplings", .tooEarly(at(11))), .next(nil, .tooEarly(at(11))), .next("dumplings", .tooLate(at(21))), .next("a park", .tooDark), .next(nil, .tooDark),
            .late(at(20), .time(.now)), .late(at(20), .time(.tonight)), .late(at(20), .next("dumplings", nil)), .late(at(20), .never("dumplings")), .early(at(8), .time(.now)), .early(at(8), .next("dumplings", nil)),
            .dark(.late(at(20), .time(.tonight))), .dark(.late(at(20), .now(.dark(nil)))), .dark(.late(at(20), .now(.dark(at(16, 30))))), .dark(.late(at(20), .next("dumplings", .dark(nil)))), .dark(.early(at(8), .now(.dark(nil)))), .beforeSunrise(.time(.tomorrowMorning)), .beforeSunrise(.now(.dark(nil))), .beforeSunrise(.next("dumplings", .dark(nil))), .beforeSunrise(.never("dumplings")), .beforeSunrise(.never(nil))]
            + [nil, .near("dumplings", within: 25), .never(nil), .late(at(20), .time(.tonight)), .beforeSunrise(.never(nil))].map { .warned([.warning(SeeingTests.flood)], at(9), $0) }
            + [false, true].flatMap { other in [nil, Ask.When.tonight].flatMap { when in [Miss.Sought.it("dumplings"), .it(nil), .list, .all, .open].map { .shut($0, when, next: at(11), isOther: other) } + [.it("live music"), .list].map { .quiet($0, when, next: nil, isOther: other) } } }
        func said() -> [String] { all.compactMap { var o = outing(); o.miss = $0; return words.above(o)?.about } }
        let english = said(), spanish = Tongue.$pretend.withValue(.spanish) { said() }
        #expect(english.count == all.count && Set(english + spanish).count == 2 * all.count)
    }
    @Test func aDayThatHasSomethingNeedsNoLongerLook() async {
        let around = Around(town: Town([("dumplings", "Lucky Fold", 14)])); var s = somebody(); await s.ask(.want(dumplings), around)
        #expect(around.spans.map { Int($0.duration / 3600) } == [48] && line(s) == nil)
        // As far as the forecast goes, and no farther.
        let full = Around(town: around.town, sky: clear(from: at(0), hours: 100), busy: [DateInterval(start: at(0), end: at(0, day: 17))]); await s.ask(.want(dumplings), full)
        #expect(s.phase == .closed(.time))
    }
    /// Live music isn't on in the morning, and somebody who only goes out then still gets something.
    @Test func somethingElseForWhatHasNoGoodTime() async throws {
        let music = want("live music", .place); var s = somebody([music]) { $0.rules.parts = [.morning] }
        await s.ask(.want(music), Around(town: Town([(query(for: "live music"), "The Cellar", 12), ("record store", "Side B", 11)])))
        #expect(s.current?.spot.name == "Side B" && line(s) == "No good time for live music. This is the next best thing.")
    }
    // MARK: Only the dark is in the way

    /// A December day: the sun's down at half past four, and home before that is where everybody starts.
    private func winter(_ hour: Int, _ minute: Int = 0, _ change: (inout Sky.Hour) -> Void = { _ in }) -> Around {
        let near = [("dumplings", "Lucky Fold", 14), (query(for: "live music"), "The Cellar", 12), ("record store", "Side B", 11), ("park", "Heron Park", 9), ("coffee", "Small Hours", 7)]
        return Around(town: Town(near), sky: clear(from: at(0, month: 12), hours: 156, change: change), now: at(hour, minute, month: 12))
    }
    private let music = want("live music", .place), sunset = want("a sunset", .place)

    /// The board says that it's the dark, and once that's fine with them it's what they asked for.
    @Test func theDarkIsSaidToBeInTheWay() async throws {
        for (ask, hour, says) in [(Ask.minutes(25, .soon), 17, "You'd be home after dark. This is the next one."), (.want(music), 9, "For live music you'd be home after dark. This is the next best thing."),
                                  (.want(sunset), 9, "For a sunset you'd be home after dark. This is the next best thing.")] {
            let around = winter(hour); var s = somebody([dumplings, music, sunset], now: around.now); await s.ask(ask, around)
            let before = try #require(s.current); #expect(line(s) == says && before.lift == Lift(dark: true) && before.dark == false, "\(line(s) ?? "nothing")")
            #expect(s.others.allSatisfy { $0.miss == nil || $0.lift == Lift(dark: true) }, "nor does it change when another one leads")
            s.rules.afterDark = true; await s.ask(ask, around)
            let after = try #require(s.current); #expect(line(s) == nil && after.lift == nil && after.dark == true && cal.isDate(after.leave, inSameDayAs: around.now), "\(line(s) ?? "nothing")")
            if let want = ask.want { #expect(after.want.id == want.id) }
        }
        Tongue.$pretend.withValue(.spanish) { var o = outing(); o.miss = .dark(.never("música en vivo")); #expect(words.above(o)?.about == "Para música en vivo llegarías a casa de noche. Esto es lo que más se le parece.") }
    }
    /// And only when it is. Anything else that would keep them in is what the board says, whatever they think of the dark.
    @Test func theDarkIsntBlamedForAnythingElse() async throws {
        func says(_ ask: Ask, _ around: Around, _ wants: [Want]? = nil, _ change: (inout Stall) -> Void = { _ in }) async -> String? { var s = somebody(wants ?? [dumplings, music], now: around.now, change); await s.ask(ask, around); #expect(s.current?.lift == nil); return line(s) }
        let soon = "Nothing fits in the next two hours. This is the next one."
        #expect(await says(.minutes(25, .soon), winter(20, 30)) == soon, "it's too late for anything")
        #expect(await says(.minutes(25, .soon), winter(17)) { $0.rules.afterDark = true } == nil)
        #expect(await says(.minutes(25, .soon), winter(17) { $0.rainPct = $0.start < at(0, day: 13, month: 12) ? 90 : 0 }) == soon, "it rains until midnight")
        #expect(await says(.want(want("a park", .place)), winter(17), [want("a park", .place)]) == nil, "there's nothing to see there in the dark, and tomorrow there is")
        var full = winter(9); full.busy = [DateInterval(start: at(15, month: 12), duration: 9 * 3600), DateInterval(start: at(15, day: 13, month: 12), duration: 9 * 3600)]
        #expect(await says(.want(music), full, [music]) == "No good time for live music. This is the next best thing.", "both evenings are taken")
        #expect(await says(.minutes(25, .soon), Around(town: winter(9).town, now: at(18, 30))) == nil, "it's light until eight in May")
        // It's too far, so that's what it says.
        #expect(await says(.want(music), Around(town: Town([(query(for: "live music"), "The Cellar", 34), ("park", "Heron Park", 9)]), sky: winter(9).sky, now: winter(9).now)) == "No live music within 25 minutes. This is close by.")
    }

    /// A plan for Saturday is still there on Friday, and until it's over.
    @Test func aPlanForSaturdaySurvivesTheDaysBefore() throws {
        var s = somebody(); s.look(now: at(9), calendar: cal); s.putUp(outing(leave: at(10, 30, day: 16)), now: at(9)); s.yes(now: at(9), calendar: cal)
        for day in 12...16 {
            s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); s.wake(now: at(8, day: day), calendar: cal)
            #expect(s.plan?.leave == at(10, 30, day: 16) && s.mayLeave(now: at(8, day: day), calendar: cal) == (day == 16))
        }
        s.wake(now: at(13, day: 16), calendar: cal); #expect(s.plan == nil)
    }
}
private extension Town.Shop {
    func key(in town: Town) -> String { let at = town.at(self); return "\((at.latitude * 1000).rounded() / 1000),\((at.longitude * 1000).rounded() / 1000)" }
}
