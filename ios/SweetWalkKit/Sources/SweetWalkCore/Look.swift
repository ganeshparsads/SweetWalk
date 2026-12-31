import Foundation

/// Whoever knows, while something is being looked for.
public protocol Scout: Sendable {
    /// What to type into a map for it.
    func lookup(for want: Want) async -> Lookup
    func find(_ searches: [Lookup], _ rules: Rules, _ bounds: Bounds) async -> Found
    /// Throws `Sky.Uncovered` where there's no forecast at all.
    func sky() async throws -> Sky
    func busy(_ span: DateInterval) async -> [DateInterval]
    /// What these places say about themselves. Nil when there's nobody to ask, or no answer.
    func cards(_ ask: CardAsk) async -> CardNews?
    /// Which restaurants around there take orders through Square. Nil the same way.
    func sellers(_ ask: SellerAsk) async -> SellerNews?
    /// How long it takes to get to one place they've saved. Nil when it's too far for them, or when nobody can say.
    func way(to place: Somewhere, _ rules: Rules) async -> Spot?
}
extension Scout {
    public func way(to place: Somewhere, _ rules: Rules) async -> Spot? { nil }
    public func cards(_ ask: CardAsk) async -> CardNews? { nil }
    public func sellers(_ ask: SellerAsk) async -> SellerNews? { nil }
}

/// One look. It ends with somewhere to go: what was asked for, or what comes closest to that, now or as soon as it can be.
public struct Look: Sendable {
    /// Every look keeps to this many questions, all kinds together. Apple's map stops answering after about fifty a minute, and somebody can say no four times in one.
    public static let most = 29
    /// Kept back: the forecast is three questions, and each can need a second try. Then there are the streets to the place, twice if the map doesn't know the bike lanes.
    static let forecast = 6, streets = 2
    /// The first time round stops here. Whatever it finds, there's enough left to search for what would do instead, and for all that most people like.
    static let atFirst = 14
    /// With as many asked, nobody asks about a kitchen that only may have what they want.
    static let beforeKitchens = 5
    /// Whoever wants to go now and has a dish on their list hears of another kitchen that's open before they hear of a bookshop. That many of those each take the place of something that would do instead, so a look asks no more than it did.
    static let swaps = 2
    /// Nobody waits longer than this for a board. Only a test has all day, so a slow Mac doesn't change what it finds.
    public static let time = Duration.seconds(12)
    /// After "It looks fine" the forecast is asked for all the same. It gets this long.
    static let glance = Duration.seconds(2)
    /// What the phone itself gets, for a word nobody thought of or for the calendar. After this the small table says where a mood leads.
    static let thinks = Duration.seconds(3)
    /// What the places say about themselves is worth waiting this long for, all in all, once everything else is there.
    static let patience = Duration.seconds(4)
    /// Which restaurants take orders is known in a moment, or it isn't waited for.
    static let glimpse = Duration.seconds(0.5)
    /// That many of those are looked for by their name and address, in case the map wouldn't have come up with them.
    static let named = 2
    /// Of what's a bit farther than they said that many doors are read, which is one ask.
    static let doors = 8
    var time = Self.time, glance = Self.glance, thinks = Self.thinks, patience = Self.patience, glimpse = Self.glimpse

    public enum Answer: Sendable {
        /// Any of these can lead, and be beside what does. What's `beside` is for the others only, where it comes first: the closest of what they asked for, and then whatever else is close, each with the times that are good for it.
        case up([Outing], beside: [[Outing]])
        /// The weather is in the way of a walk that day, the gravest first, and these are after it. On the days that are `bad` it's the weather again, and nothing else. `own` is for limits of their own that are in the way of that walk as well.
        case stay([Sky.Reason], Date, after: [Outing], bad: Set<Date> = [], own: Miss? = nil)
        /// Nobody knows what it's like out.
        case unknown(isCovered: Bool)
        /// Nothing fits at any time there is. When that's only because of their own limits, it says which.
        case time(Miss? = nil)
        case nearby, silent
    }

    private let stall: Stall, people: [Want], limits: Rules, now: Date, calendar: Calendar
    /// What was asked for, and once there's none of that close by, what would do instead.
    private(set) var wants: [Want]
    private(set) var instead: [Want]?
    /// It has looked past forty minutes for a movie theater, and there is one.
    private var goesFar = false
    /// One search, the way to one place, and a second try.
    private static let oneMore = 3
    private var spots: [UUID: [Spot]] = [:], unanswered: Set<UUID> = []
    /// Those among them whose minutes are a guess, because the map never said the way there.
    private var guessed: Set<String> = []
    /// What else the map found for each, which nobody has asked the way to. Their doors are read with the first ones, and only one that's open is asked about.
    private var others: [UUID: [Spot]] = [:]
    /// What it found past their limit. Nobody has asked the way there either.
    private var past: [UUID: [Spot]] = [:]
    /// What each of them was looked for as, and with it what to try next.
    private var lookups: [UUID: Lookup] = [:]
    /// What the forecast said, and when.
    public private(set) var sky: Sky?, asked: Date?
    /// Questions to the map so far.
    public private(set) var questions = 0
    private var at = Dot(0, 0)
    /// How many of those the first ones may be.
    private var most = Self.atFirst
    /// What the places say about themselves, how often the helper may still be asked, and all of that as far as it's known by now.
    private let cards: Cards, asks: Allowance
    private var deck = Deck()
    /// What's still being read when the first good one goes up, and for how much longer somebody would have waited for it.
    private var goesOn: (reading: Task<Void, Never>, time: Duration)?
    /// What has turned out to have closed for good, by the name its spot goes by. It's as if the map hadn't found those.
    public private(set) var closed: [String: PlaceCard] = [:]
    /// What has lost a place that way, and the map hasn't been asked about the next ones yet.
    private var hadToClose: Set<UUID> = []
    /// Whatever has ever lost one that way in this look.
    private var hasLost: Set<UUID> = []
    /// Kitchens that were asked for in the place of something that would do instead.
    private var swapped = 0
    /// The restaurants around here that take orders through Square.
    private var sellers: [Seller] = []
    /// The places on their wish list that may be in reach, and those that are, each as something to look for.
    var saved: [SavedPlace], listed: [Want] = []
    /// What decided whether and when somebody could go.
    private var seen: Planner.Around?
    /// Which words a kind of place was drafted for, by the name it goes by in here. Whatever leaves this look goes by the name of those words again.
    private let typed: [UUID: UUID]
    /// What it went out for that nothing came of, and why. Whoever puts the plans up says it when there are fewer than three.
    public private(set) var dropped: [Dropped] = []

    /// Looks for what `stall` is looking for. `known` is a forecast from a moment ago, so nobody has to be asked again. `early` is how much of this look was asked while they were still saying when, and how long that has kept them waiting since. `asks` is how often the helper may be asked for all of it, before that and after.
    public init(_ stall: Stall, at: Dot, known: (sky: Sky, asked: Date)? = nil, early: (questions: Int, waited: Duration)? = nil, cards: Cards = Cards(), asks: Allowance = Allowance(Cards.asks), now: Date, calendar: Calendar, using random: inout some RandomNumberGenerator) {
        self.stall = stall; self.at = at; self.now = now; self.calendar = calendar; self.cards = cards; self.asks = asks; limits = stall.limits; saved = stall.wishesToLookFor(from: at)
        let theirs = stall.toLookFor(atMost: limits.pay == .either ? 3 : 4, at: (now, calendar), using: &random)
        // Where the large model has read their words, all it named is looked for at once, so three plans are there as soon as one was. "Another time" is about the one they liked.
        wants = if case .want? = stall.ask, stall.sameWalk == nil { theirs.flatMap(\.drafts) } else { theirs }
        typed = Dictionary((theirs + stall.wasUp.map(\.want)).filter { $0.means?.wish != nil }.flatMap { want in (0..<Meaning.most).map { (want.id.draft($0), want.id) } }) { a, _ in a }
        // Whoever's on their list only comes along when they've said it's with a friend. Without a name on it, it's a friend all the same.
        let friends = stall.wants.filter { [wants] in $0.kind == .person && !wants.contains($0) }
        people = !stall.isWithFriend ? [] : friends.isEmpty ? [Stall.anyFriend] : friends
        sky = known?.sky; asked = known?.asked
        if let early { questions = early.questions; time = max(Self.glance, time - early.waited) }
    }

    /// `further` is told before it looks a second time, and says whether anybody's still waiting.
    public mutating func run(_ scout: some Scout, further: @Sendable () async -> Bool = { true }) async -> Answer {
        // One after the other: what comes first goes by what the look has found out.
        let found = await look(scout, further), last = different(first(found))
        dropped = fallen(from: last)
        let answer = asTyped(last)
        // Whoever wants to see somebody hears about the two of them, whatever it was that didn't fit.
        guard let who = stall.toSee?.words else { return answer }
        func seeing(_ some: [Outing]) -> [Outing] { some.map { o in o.miss.map { o.missing(.seeing(who, $0)) } ?? o } }
        switch answer {
        case .up(let found, let beside): return .up(seeing(found), beside: beside.map(seeing))
        case .stay(let reasons, let walk, let after, let bad, let own): return .stay(reasons, walk, after: seeing(after), bad: bad, own: own)
        case .time(let miss): return .time(miss.map { .seeing(who, $0) })
        default: return answer
        }
    }
    private mutating func look(_ scout: some Scout, _ further: @Sendable () async -> Bool) async -> Answer {
        let until = ContinuousClock.now + time
        // Once there's an answer nobody's waiting any more, so nothing else is asked for it. Only what the first good one hasn't waited for is read as far as it would have been, because the next one comes out of that.
        defer { if let (reading, time) = goesOn { Task { [asks] in _ = await within(time) { await reading.value }; asks.end() } } else { asks.end() } }
        let found = await withShows(await fillingUp(await aBitFarther(await whatThereIs(scout, until, further), scout, until), scout, until, further), scout, until)
        return asEarlyAsTheySaid(found)
    }
    private mutating func whatThereIs(_ scout: some Scout, _ until: ContinuousClock.Instant, _ further: @Sendable () async -> Bool) async -> Answer {
        let known = sky, isFine = stall.saysFine(now) && stall.ask?.when?.earliest == nil
        async let weather = Self.weather(scout, known, for: isFine ? glance : time)
        let theirs = Task { [thinks, now] in await Self.busy(scout, DateInterval(start: now, duration: 48 * 3600), for: thinks) }
        // The way to what's on their wish list is asked at the same time. It takes its questions, second tries and all, from what the first time round has.
        let places = saved.map(\.there), rules = limits, here = at, asking = places.reduce(0) { $0 + 2 * Reach.ways(to: here.meters(to: $1.at), for: rules).count }; questions += asking
        async let ways = Self.ways(scout, to: places, rules, until)
        await find(wants, scout, Bounds(most: max(most - questions, wants.count * limits.pay.ways.count), until: until))
        // There are few movie theaters, and one that's a bit under an hour away is still what they asked for. With none within forty minutes it goes as far as that. The streets can be longer than the map's straight line, so one that's been found already can turn out to be past forty.
        if !stall.wantsCloser, stall.sameWalk == nil, isForAMovie, let one = askedFor.first, isAnswered(one), (spots[one.id] ?? []).allSatisfy({ $0.minutes > farthest }) {
            goesFar = true; if (spots[one.id] ?? []).isEmpty, (past[one.id] ?? []).isEmpty { await find([one], scout, Bounds(most: Self.oneMore, until: until)) }
        }
        for (place, spot) in zip(saved, await ways) { if let want = place.want, let spot, !stall.wasTurnedDown(spot.key) { spots[want.id] = [spot]; listed.append(want) } }
        // A wish can mean more than one kind of place. The next one is only looked for when there's none of the one before.
        await goOn(scout, until, isBare: { $0.isAnythingNow && !$0.hasNear($0.theirs) }) { look, want in !look.hasNear([want]) }
        // The one they wanted at another time can be shut for days, and that's known by now. Then the other things their wish could mean count again.
        if stall.sameWalk != nil { lay(); await goOn(scout, until) { look, _ in !look.hasAnHour() } }
        // Where it's all too far, the doors that count are the ones it finds next.
        var reading = hasNear(wants) ? read(scout, until) : nil
        lay(); await findTheNext(scout, until)
        // What's there and has no good hour, whatever the forecast says, needs no forecast to look further.
        if !hasNear(wants) || !isAnythingNow && !hasAnHour() { await lookFurther(scout, until, further) } else if isAnythingNow, !hasAnHour() { await lookFurther(scout, until) { true } }
        if reading == nil || instead != nil { reading = read(scout, until) }
        let (sky, isCovered) = await weather
        self.sky = sky; if known == nil { asked = now }
        // A question without an answer isn't "nothing near".
        let isAsked = if case .want? = stall.ask { true } else { false }
        let none: Answer? = isNowhere && !unanswered.isEmpty || isAsked && wants.allSatisfy({ unanswered.contains($0.id) }) ? .silent : isNowhere && wasUp.isEmpty ? .nearby : nil
        // With a place from their wish list in reach there's still something to say.
        if let none, !hasNear(listed) { return none }
        guard sky != nil || isFine else { return none ?? .unknown(isCovered: isCovered) }

        var around = Planner.Around(sky: sky, busy: await theirs.value + stall.outFor(), at: at, rules: limits, now: now, calendar: calendar)
        seen = around; await hear(reading!, scout, until)
        // Where what was near has closed for good, the next ones count. Where all of it has, nothing was near, so it looks further, the way it does when the map finds nothing.
        for _ in 0..<3 where !closed.isEmpty {
            let before = found; await findTheNext(scout, until)
            if instead == nil, !hasNear(all) { await goOn(scout, until) { look, want in !look.hasNear([want]) } }
            if !hasNear(all) { await lookFurther(scout, until, further) }
            guard !found.isSubset(of: before) else { lay(); break }
            await hear(read(scout, until), scout, until)
        }
        around.cards = deck
        if let none { return none }
        if isNowhere, wasUp.isEmpty { return .nearby }
        // The same when every door of it is shut, and once is enough for that. Whoever typed "dumplings" hears that those are shut then, and when they open. Where nobody says when that is, a kitchen that's surely open does more for them.
        if !isNowhere, instead == nil {
            let had = self
            // One kitchen after the other, for as long as none of them is open and there's something they can take the place of.
            for turn in 0...(isAnythingNow ? Self.swaps : 0) {
                let before = questions; await goOn(scout, until, once: true, isBare: { [around] in $0.isAnythingNow && !$0.hasAnything(around, for: $0.theirs) }) { [around] look, want in
                    // A full calendar isn't the kitchen's fault, so nobody goes on from one that has it to one that only may.
                    if look.isAnythingNow { return look.onlyHopes(want) ? !look.hasAnything(around, for: look.theirs) && look.isNoUse(want, around) : turn == 0 && !look.hasAnything(around) }
                    return switch look.shutOut(around, [want]) { case .shut(.open, _, _, _)?, .quiet(.known, _, _, _)?: true; case nil: false; default: look.lookups[want.id]?.isGuess == true }
                }
                guard questions > before else { break }
                await hear(read(scout, until), scout, until); around.cards = deck
            }
            // When the other kitchens are shut as well, or have closed for good, it's what they named that opens later.
            for want in had.wants where had.onlyHopes(want) && (isAnythingNow ? isNoUse(want, around) : !hasNear([want])) { putBack(want, as: had) }
        }
        // When every door is shut that they asked about, what's open then hasn't been looked for yet.
        if !isNowhere, !isAnythingNow, instead == nil, shutOut(around, wants) != nil {
            await lookFurther(scout, until, further); await hear(read(scout, until), scout, until); around.cards = deck
        }
        // The first of those that opens goes up beside it, and that can be days away.
        if !isNowhere, !isForNow, sky != nil, shutOut(around, wants) != nil { around.busy = await Self.busy(scout, Planner.span(from: now), for: thinks) + stall.outFor() }
        if !isNowhere, let answer = verdict(around, goesOn: false) { return blamingTheDark(answer, around) }
        // Whoever wants to go now would rather have something else now than this at four. The weather's the same for all of it, though.
        if !isNowhere, isAnythingNow, instead == nil, !hasAnything(around) {
            await lookFurther(scout, until) { true }; await hear(read(scout, until), scout, until); around.cards = deck
            if let answer = verdict(around, goesOn: false) { return blamingTheDark(answer, around) }
        }
        // The days after take a longer look at the calendar, and nobody asks for that unless it's needed.
        if sky != nil { around.busy = await Self.busy(scout, Planner.span(from: now), for: thinks) + stall.outFor(); seen = around }
        // What was up a moment ago is near all the same. If that has no time left either, it's the time and not the place.
        guard !isNowhere else { return asBefore(around) ?? (wasUp.isEmpty ? .nearby : .time()) }
        var answer = verdict(around, goesOn: true)!
        // The same when it's the forecast or their calendar that leaves it no time.
        while case .time = answer, stall.sameWalk != nil {
            let before = questions; await goOn(scout, until, once: true) { _, _ in true }
            guard questions > before else { break }
            await hear(read(scout, until), scout, until); around.cards = deck; answer = verdict(around, goesOn: true)!
        }
        // It's round the corner, and there's never a good time for it, or nobody says that it's open. Something else can have one, and if none of that has, then the rest of what most people like.
        while case .time = answer, instead.map({ _ in !stall.standIns(for: all, isLast: true).isEmpty }) ?? true {
            let before = questions; await lookFurther(scout, until, further)
            guard questions > before else { break }
            await hear(read(scout, until), scout, until); around.cards = deck; answer = verdict(around, goesOn: true)!
        }
        if case .time = answer { answer = asBefore(around) ?? .time() }
        answer = blamingTheDark(answer, around)
        if case .time(nil) = answer, let shut = shutOut(around, sought) { return .time(shut) }
        return answer
    }
    /// Each is one question for every way of getting there.
    private static func ways(_ scout: some Scout, to places: [Somewhere], _ rules: Rules, _ until: ContinuousClock.Instant) async -> [Spot?] {
        guard !places.isEmpty else { return [] }
        return await within(until - .now) {
            await withTaskGroup(of: (Int, Spot?).self) { group in
                for (i, place) in places.enumerated() { group.addTask { (i, await scout.way(to: place, rules)) } }
                return await group.reduce(into: [Spot?](repeating: nil, count: places.count)) { $0[$1.0] = $1.1 }
            }
        } ?? []
    }
    /// A calendar that doesn't answer is no reason to keep anybody waiting.
    private static func busy(_ scout: some Scout, _ span: DateInterval, for time: Duration) async -> [DateInterval] { await within(time) { await scout.busy(span) } ?? [] }
    private static func weather(_ scout: some Scout, _ known: Sky?, for time: Duration) async -> (Sky?, isCovered: Bool) {
        if let known { return (known, true) }
        let answer = await within(time) { () async -> Result<Sky, any Error> in do { return .success(try await scout.sky()) } catch { return .failure(error) } }
        switch answer {
        case .success(let sky)?: return (sky.isEmpty ? nil : sky, true)
        case .failure(let error)?: return (nil, !(error is Sky.Uncovered))
        case nil: return (nil, true)
        }
    }

    // MARK: What there is

    private var all: [Want] { wants + (instead ?? []) }
    private var found: Set<String> { Set(spots.values.joined().map(\.key)) }
    private var isNowhere: Bool { !hasNear(all) && all.allSatisfy { far($0).isEmpty } }
    /// Lemons and strawberries both need a grocery store. The map is asked once for each search, not for each want.
    private mutating func find(_ wants: [Want], _ scout: some Scout, _ bounds: Bounds, as next: [UUID: Lookup] = [:]) async {
        let eats = next.isEmpty ? wants.filter { $0.kind == .food } : [], about = SellerAsk(day: .init(of: now, calendar.timeZone), area: at.area)
        let glimpse = glimpse; async let selling = eats.isEmpty ? [] : cards.sellers(about, at: now, within: glimpse) { await scout.sellers($0) }
        var lookups = await withTaskGroup(of: (UUID, Lookup).self) { [stall] group in
            // One of ours says itself what finds it.
            for want in wants {
                if let next = next[want.id] { group.addTask { (want.id, next) }; continue }
                group.addTask { [thinks] in
                    // What somebody has read already says itself what finds it.
                    if want.search != nil, want.means != nil { return (want.id, .rules(for: want)) }
                    guard stall.wants.contains(want) || stall.ask?.want == want else { return (want.id, want.lookup) }
                    return (want.id, await within(thinks) { await scout.lookup(for: want) } ?? .rules(for: want))
                }
            }
            return await group.reduce(into: [UUID: Lookup]()) { $0[$1.0] = $1.1 }
        }
        // For another time they still want the comic shop, and not the antique shop that "something weird" begins with.
        if next.isEmpty, let same = stall.sameWalk?.want { lookups[same.id] = lookups[same.id]?.beginning(with: same.search) }
        var searches: [Lookup] = []
        for want in wants { if let search = lookups[want.id]?.search, !searches.contains(search) { searches.append(search) } }
        let known = await selling; if !known.isEmpty { sellers = known }
        // Only the first time round has questions left for that.
        let named = instead == nil && !eats.isEmpty ? Seller.first(Self.named, of: sellers, for: eats, today: stall.ask?.when?.isTomorrow != true) : [], theirs = Dictionary(named.map { ($0.search, $0) }) { a, _ in a }
        searches += named.map(\.search).filter { !searches.contains($0) }
        let avoided = stall.offLimits.union(closed.keys), been = stall.been, asking = Dictionary(grouping: lookups, by: \.value.search)
        // Where it was up already, and they said none of these, is out as well. Then the map is asked the way to the next ones.
        let isOut = { @Sendable [stall] (id: UUID, lookup: Lookup, place: String) in avoided.contains(place) || lookup.newOnly && been.contains(place) || stall.wasTurnedDown(place) }
        var bounds = bounds; bounds.once = Set(theirs.keys); bounds.farthest = wants.allSatisfy { Kind.of($0) == .movies } ? farthest : Reach.farthest(for: limits, isBoth: isBoth); let toGo = stall.wishesToGo, same = stall.sameWalk?.spot.key; bounds.isFirst = { place in same.map { $0 == place.key } ?? toGo.contains { $0.isThere(place.name, place.at) } }
        bounds.isOut = { [stall] search, place in
            if let one = theirs[search] { return avoided.contains(place.key) || stall.isNever(place: place.name) || one.isSame(as: place.name, at: place.address) == nil }
            return stall.isNever(place: place.name) || asking[search]?.allSatisfy { isOut($0.key, $0.value, place.key) } ?? false
        }
        let found = await scout.find(searches, limits, bounds)
        count(found)
        for want in wants {
            guard let lookup = lookups[want.id] else { continue }
            guard let there = found.spots[lookup.search] else { if next[want.id] == nil { unanswered.insert(want.id) } else { self.lookups[want.id]?.then = [] }; continue }
            let more = named.filter { $0.has(want) }.flatMap { found.spots[$0.search] ?? [] }.filter { spot in !there.contains { $0.key == spot.key } }
            let new = (there + more).filter { !isOut(want.id, lookup, $0.key) && !stall.isNever(place: $0.name) }, had = spots[want.id]
            spots[want.id] = new; others[want.id] = (found.others[lookup.search] ?? []).filter { spot in !isOut(want.id, lookup, spot.key) && !stall.isNever(place: spot.name) && !new.contains { $0.key == spot.key } }
            // What was far away before is still better than nothing.
            guard had == nil || goesFar && had?.isEmpty == true || hasNear([want]) else { spots[want.id] = had; self.lookups[want.id]?.then = lookup.then; continue }
            past[want.id] = (found.past[lookup.search] ?? []).filter { !isOut(want.id, lookup, $0.key) && !stall.isNever(place: $0.name) }
            self.lookups[want.id] = lookup
            // From here on it goes by what was found.
            let found = original(want).placed(by: lookup)
            for i in self.wants.indices where self.wants[i].id == want.id { self.wants[i] = found }
            for i in (instead ?? []).indices where instead![i].id == want.id { instead![i] = found }
        }
        // One place is one place, whichever of them knew it first. The map says where it is, and Square what it sells.
        let eating = all.filter { $0.kind == .food }.map(\.id), its = Seller.among(eating.flatMap { (spots[$0] ?? []) + (others[$0] ?? []) }, sellers)
        func sold(_ some: [Spot]?) -> [Spot]? { some?.map { spot in var spot = spot; spot.square = its[spot.key] ?? spot.square; return spot } }
        for id in eating { spots[id] = sold(spots[id]); others[id] = sold(others[id]) }
    }
    /// The way they typed it. One of ours is itself.
    private func original(_ want: Want) -> Want { stall.wants.first { $0.id == want.id } ?? stall.ask?.want.flatMap { $0.id == want.id ? $0 : nil } ?? want }
    /// What's on their own list, or saved for later. The rest is only there to fill up the board.
    private var theirs: [Want] { listed + wants.filter { want in stall.wants.contains { $0.id == want.id } } }
    /// There's none of it near, or all of it is shut then.
    private func isNoUse(_ want: Want, _ around: Planner.Around) -> Bool { !hasNear([want]) || shutOut(around, [want]) != nil }
    private mutating func putBack(_ want: Want, as had: Look) {
        guard let i = wants.firstIndex(where: { $0.id == want.id }) else { return }
        var lookup = had.lookups[want.id]; lookup?.then = lookups[want.id]?.then ?? []
        wants[i] = want; lookups[want.id] = lookup; spots[want.id] = had.spots[want.id]; others[want.id] = had.others[want.id]; past[want.id] = had.past[want.id]
    }
    /// What it would look for next is a kitchen that only may have it.
    private func onlyHopes(_ want: Want) -> Bool { lookups[want.id]?.next.map { original(want).hoped(at: $0.query) != nil } == true }
    /// Looks for the next thing a wish could mean, for each one that the last thing did nothing for. All of it stays within what the first ones may ask.
    /// `isBare` says whether nothing of theirs would do so far. Then a kitchen may take the place of something they never asked for.
    private mutating func goOn(_ scout: some Scout, _ until: ContinuousClock.Instant, once: Bool = false, isBare: (Look) -> Bool = { _ in false }, _ isStuck: (Look, Want) -> Bool) async {
        repeat {
            let ways = limits.pay.ways.count, room = (most - questions) / ways, stuck = wants.compactMap { want in lookups[want.id]?.next.flatMap { isStuck(self, want) ? (want.id, $0) : nil } }
            // A kitchen that only may have it takes no more than leaves enough for whatever else would do, so it's one search as far as they'd go.
            let kitchens = wants.filter { want in stuck.contains { $0.0 == want.id && original(want).hoped(at: $0.1.query) != nil } }.map(\.id), free = max(0, Self.beforeKitchens - questions)
            let hopes = Set(kitchens.dropFirst(free + (isBare(self) ? Self.swaps - swapped : 0)))
            let next = Dictionary(uniqueKeysWithValues: stuck.filter { !hopes.contains($0.0) }.prefix(max(0, room)))
            swapped += max(0, kitchens.count { next[$0] != nil } - free)
            guard !next.isEmpty, ContinuousClock.now < until else { return }
            let some = wants.filter { next[$0.id] != nil }; var bounds = Bounds(most: most - questions, until: until); bounds.isWide = some.allSatisfy { original($0).hoped(at: next[$0.id]!.query) != nil }
            await find(some, scout, bounds, as: next)
        } while !once
    }
    /// The map found more than it was asked the way to. Where all of those have closed for good, the next ones count, and so does the nearest that's too far.
    private mutating func findTheNext(_ scout: some Scout, _ until: ContinuousClock.Instant) async {
        for isWide in [false, true] {
            let some = (isWide ? instead ?? [] : wants).filter { hadToClose.contains($0.id) && !hasNear([$0]) }, same = Dictionary(uniqueKeysWithValues: some.compactMap { want in lookups[want.id].map { (want.id, $0) } })
            guard !same.isEmpty, left > 0, ContinuousClock.now < until else { continue }
            for id in same.keys { spots[id] = nil; hadToClose.remove(id) }
            var bounds = Bounds(most: left, until: until); bounds.isWide = isWide
            await find(some, scout, bounds, as: same); lay()
        }
    }
    /// Has the doors read that they could go to. What's just there needs no door, so nobody hears about a park.
    private func read(_ scout: some Scout, _ until: ContinuousClock.Instant, unless isOver: @escaping @Sendable () -> Bool = { false }) -> Task<Void, Never> {
        // The nearest for each thing first, and what's new before what was asked about already.
        let lines = (listed + (instead ?? []) + wants).filter { $0.hasDoor }.map { want in
            let close = near(want).sorted { $0.minutes < $1.minutes } + corner(want) + beyond(want); return close.isEmpty ? far(want) : close
        }
        let spots = (0..<(lines.map(\.count).max() ?? 0)).flatMap { n in lines.compactMap { $0.count > n ? $0[n] : nil } }
        return Task { [self] in await cards.read(spots, asks, at: now, calendar.timeZone, until: until, unless: isOver, isEnough: { open([near, corner, beyond], isSure: true).count >= Self.few }) { await scout.cards($0) } }
    }
    /// With fewer doors than this that are open when they'd get there, there's hardly anything to choose from.
    private static let few = 3
    /// What they could be sent to that has a door.
    private var doors: [Want] { (listed + (instead ?? []) + wants).filter { $0.hasDoor } }
    /// The places among these that are surely open at the time they meant, by what's known by now, the nearest first.
    /// After those come the movie theaters that were asked and said nothing. They can go up as well, but `isSure` leaves them out, so that they don't keep anybody from asking the next ones.
    private func open(_ spots: [Places], isSure: Bool = false) -> [Spot] {
        var look = self; look.lay(); var seen = Set<String>()
        let around = Planner.Around(sky: nil, busy: [], at: at, rules: limits, now: now, calendar: calendar, cards: look.deck)
        let all = spots.flatMap { look.chances(look.meant(around), doors, $0, within: limits.longestWalk, around).joined().map { (spot: $0.outing.spot, isGuess: $0.outing.hasNoTimes(calendar), isAsked: $0.outing.card != nil) } }
        return all.filter { !$0.isGuess || !isSure && $0.isAsked }.filter { seen.insert($0.spot.key).inserted }.sorted { ($0.isGuess ? 1 : 0, $0.spot.minutes) < ($1.isGuess ? 1 : 0, $1.spot.minutes) }.map(\.spot)
    }
    /// What that took, and which of the places the map has said the way to by now.
    private mutating func count(_ found: Found) { questions += found.asked; guessed = guessed.subtracting(found.spots.values.joined().map(\.key)).union(found.guessed) }
    /// Those that look too far by a guess and can be within their limit all the same. They're taken for as near as they may be, like the others.
    private func maybe(_ want: Want) -> [Spot] {
        let most = Int((Reach.roundabout * Double(limits.longestWalk)).rounded(.up))
        return (spots[want.id] ?? []).filter { guessed.contains($0.key) && $0.minutes > limits.longestWalk && $0.minutes <= most }.map { var spot = $0; spot.minutes = limits.longestWalk; return spot }
    }
    private func beyond(_ want: Want) -> [Spot] { Planner.inReach(others[want.id] ?? [], limits) }
    /// When too few of the first ones are open, the nearest of the others that are go with them. Only now is the map asked how long it really takes to get there. It still knows what it found for these searches, so that's no question again.
    private mutating func fill(_ scout: some Scout, _ until: ContinuousClock.Instant) async {
        let missing = Self.few - open([near, corner]).count; guard missing > 0, left > 0, ContinuousClock.now < until else { return }
        let new = Set(open([beyond]).prefix(missing).map(\.key)), theirs = doors.filter { beyond($0).contains { new.contains($0.key) } }; guard !new.isEmpty else { return }
        var bounds = Bounds(most: left, until: until), searches: [Lookup] = []; bounds.isOut = { _, place in !new.contains(place.key) }
        for want in theirs { if let search = lookups[want.id]?.search, !searches.contains(search) { searches.append(search) } }
        let found = await scout.find(searches, limits, bounds); count(found)
        for want in theirs {
            let had = Dictionary(beyond(want).map { ($0.key, $0) }) { a, _ in a }; others[want.id] = others[want.id]?.filter { !new.contains($0.key) }
            for var spot in lookups[want.id].flatMap({ found.spots[$0.search] }) ?? [] { if let old = had[spot.key], new.contains(spot.key) { spot.square = old.square; spots[want.id, default: []].append(spot) } }
        }
    }
    /// Waits for that while there's any patience left for it, and goes by what's known then. The reading is over by the time the look has to be.
    /// The one place that's slow to answer is no reason to keep somebody from one that's good. So an eighth of the way into the look, a second and a half after the tap, the first good one ends the wait. Choosing takes up to as long again, and what's worth it there half a second, and that's under four.
    /// With nothing yet that's surely open, there'd be nothing to show for it, so then it gets all the time there is. The first one that's open ends that, because the answers about the next places can take until there's no time left to ask the way.
    private mutating func hear(_ reading: Task<Void, Never>, _ scout: some Scout, _ until: ContinuousClock.Instant) async {
        let start = ContinuousClock.now, soon = until - time / 8 * 7; var isRead = false
        func isOver(within most: Duration) async -> Bool { await within(most) { await reading.value; return true } ?? false }
        if patience > .zero {
            isRead = await isOver(within: min(patience, max(soon - start, .milliseconds(50))))
            while !isRead, ContinuousClock.now < start + patience {
                let had = deck; lay(); var isGood = hasAGoodOne
                if !isGood, deck != had { await fill(scout, until); isGood = hasAGoodOne }
                if isGood { patience -= .now - start; goesOn = (reading, max(patience, .zero)); return }
                isRead = await isOver(within: min(.seconds(0.25), start + patience - .now))
            }
            patience -= .now - start
        }
        lay(); await fill(scout, until); var isOpen = hasAnHour(isSure: true)
        while !isRead, !isOpen, ContinuousClock.now < until {
            isRead = await within(min(.seconds(0.25), until - .now)) { await reading.value; return true } ?? false
            let had = deck; lay(); if deck != had { await fill(scout, until); isOpen = hasAnHour(isSure: true) }
        }
    }
    /// Whether what would go up by now is what they asked for, at the time they meant: the door is known to be open, and neither the weather nor their calendar is in the way. One that opens later isn't that, because one that's open now can be among those nobody has answered for yet.
    /// It has to be from their own list, too. A park they never asked for has no door, so it's always open, and it would go up while somebody is still asking about their dumplings.
    /// Whoever has named something gets three plans, so for them it takes three. Who plays is only clear once all of them have said so, and what's on their wish list comes first, so its door is waited for.
    private var hasAGoodOne: Bool {
        guard var around = seen, !stall.hasShows(stall.ask?.what) else { return false }; around.cards = deck
        guard !listed.contains(where: { want in want.hasDoor && near(want).contains { deck[$0] == nil } }), case .up(let found, _)? = verdict(around, goesOn: false) else { return false }
        let named = stall.ask?.want != nil, own = Set(theirs.map(\.id))
        let good = found.filter { !$0.hasNoTimes(calendar) && $0.miss == nil && (named || own.isEmpty || own.contains($0.want.id)) && (stall.ask != nil || calendar.isDate($0.leave, inSameDayAs: now)) }
        return Set(good.map(\.spot.key)).count >= (named ? Self.few : 1)
    }
    /// What's known by now. What was up a moment ago brings its own along, in case nobody remembers any more. Of a menu that's only what they were after then, so it says nothing about anything else.
    private mutating func lay() {
        let own = wasUp.compactMap { o in o.card.map { card in var card = card; card.menu = nil; return (o.spot.key, card) } }
        let said = Dictionary(own) { a, _ in a }.merging(cards.known((all + listed).flatMap { (spots[$0.id] ?? []) + (others[$0.id] ?? []) + (past[$0.id] ?? []) } + wasUp.map(\.spot), now)) { $1 }
        deck = stall.deck(said, calendar.timeZone); closed.merge(said.filter { stall.closing($0.key, $0.value, now) != nil }) { $1 }
        for (id, there) in others { others[id] = there.filter { closed[$0.key] == nil } }
        for (id, there) in past { past[id] = there.filter { closed[$0.key] == nil } }
        for (id, there) in spots where there.contains(where: { closed[$0.key] != nil }) { spots[id] = there.filter { closed[$0.key] == nil }; hadToClose.insert(id); hasLost.insert(id) }
    }
    private var left: Int { Self.most - Self.forecast - Self.streets - questions }
    /// The closest things to what was asked for, unless nobody's waiting any more or the time is up.
    private mutating func lookFurther(_ scout: some Scout, _ until: ContinuousClock.Instant, _ further: @Sendable () async -> Bool) async {
        // Where all of what would do instead has closed for good as well, only the rest is left to look for.
        let isOnlyTheRest = instead?.isEmpty == false; instead = instead ?? []
        guard ContinuousClock.now < until, await further() else { return }
        // Four that are close to it. That there's nothing within their limit is only said once the rest of what most people like was looked for too.
        for isLast in isOnlyTheRest ? [true] : [false, true] where (isOnlyTheRest || !hasNear(instead!)) && ContinuousClock.now < until {
            let more = stall.standIns(for: all, isLast: isLast, without: isLast ? 0 : swapped)
            instead! += more
            var bounds = Bounds(most: isLast ? left : left - Kind.mostLiked.count + 1, until: until); bounds.isWide = true
            await find(more, scout, bounds)
        }
    }
    /// Within their limit. Round the corner is hardly a walk, so that only counts when there's nothing else.
    private func near(_ want: Want) -> [Spot] { Planner.inReach(spots[want.id] ?? [], limits) }
    private func corner(_ want: Want) -> [Spot] { (spots[want.id] ?? []).filter { $0.minutes < Stall.fewest } }
    /// A movie and nothing else is what they've asked for.
    private var isForAMovie: Bool { let asked = askedFor; return asked.count == 1 && Kind.of(asked[0]) == .movies }
    private var farthest: Int { max(Reach.farthest(for: limits, isBoth: isBoth), goesFar ? Reach.movies : 0) }
    /// Past their limit, and still no more than forty minutes, or an hour for a movie when there's none any nearer. The nearest of them will do.
    private func far(_ want: Want) -> [Spot] { (spots[want.id] ?? []).filter { $0.minutes > limits.longestWalk && $0.minutes <= farthest }.min { $0.minutes < $1.minutes }.map { [$0] } ?? [] }
    private func hasNear(_ wants: [Want]) -> Bool { wants.contains { !near($0).isEmpty || !corner($0).isEmpty } }
    /// Whether the map found anything within reach for each thing on their list. Someone who asked for ten minutes hasn't learned anything about what's fifteen minutes away, and that there's no other place says nothing about the first.
    public var searched: [UUID: Bool] {
        let isAll = limits.longestWalk >= stall.rules.longestWalk, silent = Set(all.filter { !isAnswered($0) }.map { real($0.id) })
        return Dictionary(all.filter(isAnswered).map { (real($0.id), hasNear([$0])) }) { $0 || $1 }.filter { $0.value || isAll && !stall.wantsDifferent && !silent.contains($0.key) }
    }

    /// "Something different" can be a kind they've never picked, once everything they did pick was up, and then the board says so. What they've named is what they get, so that's about anything else.
    private func different(_ answer: Answer) -> Answer {
        guard stall.wantsDifferent, case .up(let found, let beside) = answer, stall.wants.contains(where: { $0.kind != .person }) else { return answer }
        if case .want? = stall.ask { return answer }
        let theirs = Set(stall.wants.map(Kind.of)).subtracting([.somewhere]), ids = Set((stall.wants + listed + people).map(\.id))
        func say(_ o: Outing) -> Outing { var o = o; o.isUnpicked = ids.contains(o.want.id) || theirs.contains(o.kind) ? nil : true; return o }
        return .up(found.map(say), beside: beside.map { $0.map(say) })
    }

    // MARK: Three plans for the same words

    private func real(_ id: UUID) -> UUID { typed[id] ?? id }
    private func isAnswered(_ want: Want) -> Bool { !unanswered.contains(want.id) && spots[want.id] != nil }
    /// What was up for the same words can be for several kinds of place, and each is one thing in here.
    private func apart(_ up: [Outing]) -> [Outing] {
        var kinds: [UUID: [String?]] = [:]
        return up.map { o in
            guard o.want.means?.wish != nil else { return o }
            var o = o, all = kinds[o.want.id] ?? []; if !all.contains(o.want.search) { all.append(o.want.search); kinds[o.want.id] = all }
            o.want.id = o.want.id.draft(all.firstIndex(of: o.want.search)!); return o
        }
    }
    /// Everybody else knows them by the words they were typed as, so what's learned about one of them is about those words.
    private func asTyped(_ answer: Answer) -> Answer {
        func named(_ some: [Outing]) -> [Outing] { some.map { o in var o = o; o.want.id = real(o.want.id); return o } }
        return switch answer {
        case .up(let found, let beside): .up(named(found), beside: beside.map(named))
        case .stay(let reasons, let walk, let after, let bad, let own): .stay(reasons, walk, after: named(after), bad: bad, own: own)
        default: answer
        }
    }
    /// What it went out for and has no plan for at the time that goes up. What the board says in front already isn't said again.
    private func fallen(from answer: Answer) -> [Dropped] {
        guard var around = seen, case .up(let found, let beside) = answer, let first = found.first, wants.count > 1 || first.miss == nil else { return [] }
        around.cards = deck
        let up = found + beside.joined(), when = stall.ask?.when, all: Places = { spots[$0.id] ?? [] }
        // The first time there was anything good is the one that's up.
        let slots = meant(around) + (around.sky == nil ? [] : Planner.after(when)), slot = slots.first { slot in chances([slot], wants + (instead ?? []), all, within: farthest, around).joined().contains { one in found.contains { $0.spot.key == one.outing.spot.key && $0.leave == one.outing.leave } } } ?? slots[0]
        return wants.filter { want in want.kind != .person && !up.contains { $0.want.id == want.id || $0.want.hasSameWords(as: want) } }.reduce(into: []) { some, want in
            guard !isGone(want), !some.contains(where: { $0.words.caseInsensitiveCompare(want.words) == .orderedSame }), let why = whyNot(want, slot, around) else { return }
            // Nobody has said that it's open because they were still being asked, and that's no answer.
            if goesOn != nil, why == .unsure { return }
            some.append(Dropped(want.words, why))
        }
    }
    /// They asked for a place by its name, and it has closed for good. That name is no use to anybody any more.
    private func isGone(_ want: Want) -> Bool {
        func plain(_ words: some StringProtocol) -> Set<String> { Set(Gist.words(String(words)).filter { !Gist.small.contains($0) }.map(Gist.stem)) }
        return hasLost.contains(want.id) && (want.isOnePlace || closed.keys.contains { plain($0[..<($0.lastIndex(of: "@") ?? $0.endIndex)]) == plain(want.words) })
    }
    /// What was in the way of one thing at that time. One hurdle after the other is taken away, their own first, and the one it takes is the one that's said. Nil when there's no telling, or when nothing was.
    private func whyNot(_ want: Want, _ slot: Planner.Slot, _ around: Planner.Around) -> Dropped.Why? {
        guard isAnswered(want) else { return nil }
        let there = near(want) + corner(want); guard !there.isEmpty else { return far(want).isEmpty ? .nowhere : .far(limits.longestWalk) }
        func some(_ around: Planner.Around, atAnyHour: Bool = false) -> [Planner.Chance] { [near, corner].flatMap { chances([slot], [want], $0, within: limits.longestWalk, around, atAnyHour: atAnyHour).joined() } }
        let could = some(around); if !could.isEmpty { return could.contains(where: \.isFine) ? nil : could[0].reasons.first.map { .weather($0) } }
        var free = around; free.busy = []; if !some(free).isEmpty { return .busy }
        for (lift, why) in [(Lift(dark: true), .dark), (Lift(hours: true), .late), (Lift(dark: true, hours: true), .dark)] as [(Lift, Dropped.Why)] { free.rules = lift.off(around.rules); let fits = some(free); if !fits.isEmpty { return why == .dark && !fits.contains { $0.outing.dark == true } ? .beforeSunrise : why } }
        // Whatever their own limits are, it's the door now, or the hour. What each of the places says about its own door comes before the hours that such places usually have.
        let none = Kind.of(want).hasShows && there.contains { deck[$0]?.card.on != nil } ? Dropped.Why.quiet : .shut; free.sky = nil
        if there.allSatisfy({ deck[$0]?.doors != nil }), some(free, atAnyHour: true).isEmpty { return none }
        free.sky = around.sky; free.cards = Deck(); free.mayGuess = true; guard !some(free).isEmpty else { return .wrongHour }
        return there.allSatisfy { deck[$0].map { $0.doors != nil || $0.card.on != nil } ?? false } ? none : .unsure
    }

    // MARK: What comes first

    /// What's on their wish list, open and in reach comes before anything else that was found, at the time they meant and with a time that's as soon. What the weather is in the way of stays what it is.
    private func first(_ answer: Answer) -> Answer {
        guard var around = seen, !listed.isEmpty else { return answer }
        around.cards = deck
        guard case .up(let mine) = weigh(chances(meant(around), listed, near, within: limits.longestWalk, around).map { $0.filter(isLikelyOpen) }, around), let day = mine.map(\.leave).min() else { return answer }
        // Whoever asked for live music hears about who plays before they hear about a place that's only on that list.
        if case .up(let found, let beside) = answer, stall.hasShows(stall.ask?.what), found.contains(where: { $0.showing != nil }), !mine.contains(where: { $0.showing != nil }) { return .up(found, beside: [mine] + beside) }
        switch answer {
        case .up(let found, let beside):
            guard let first = found.map(\.leave).min(), !calendar.isDate(first, inSameDayAs: day) else { return .up(mine + found, beside: beside) }
            return first < day ? answer : .up(mine, beside: [])
        case .time, .nearby, .silent: return .up(mine, beside: [])
        case .stay, .unknown: return answer
        }
    }
    /// Where nobody knows the hours, the usual ones for what it's called will do. A name that says nothing about that is taken for a shop.
    private func isLikelyOpen(_ chance: Planner.Chance) -> Bool {
        let o = chance.outing; guard chance.makesSense else { return false }
        return o.kind != .somewhere || deck[o.spot]?.doors != nil || Kind.shop.makesSense(o.arrive, calendar, light: nil)
    }

    // MARK: What it comes to

    /// "Right now". What can be left for this minute, and after that whatever comes first.
    private var isForNow: Bool { stall.ask?.isNow == true }
    /// Then anything will do, but for whoever named something.
    private var isAnythingNow: Bool { isForNow && stall.ask?.want == nil }
    /// The time they meant. Without a forecast it's now or never.
    private func meant(_ around: Planner.Around) -> [Planner.Slot] { around.sky == nil && !isForNow ? [(0, .soon)] : Planner.meant(stall.ask?.when) }
    /// Whether there's anything at that time, whatever the weather says about it.
    private func hasAnything(_ around: Planner.Around, for some: [Want]? = nil) -> Bool { [near, corner].contains { spots in chances(meant(around), some ?? all, spots, within: limits.longestWalk, around).contains { !$0.isEmpty } } }

    /// Whether there may be any hour for what was asked for, at the time they meant or after it. The forecast, their calendar and doors that nobody has answered for can only take some away, so nobody has to wait for those to know that there's none.
    /// `isSure` is for what's known by now to have one.
    private func hasAnHour(isSure: Bool = false) -> Bool {
        let around = Planner.Around(sky: nil, busy: [], at: at, rules: limits, now: now, calendar: calendar, cards: deck, mayGuess: !isSure), when = stall.ask?.when
        // A movie theater can go up without anybody knowing its hours, and that's no reason to stop asking for them.
        return [near, corner].contains { spots in chances(Planner.meant(when) + (isAnythingNow ? [] : Planner.after(when)), wants, spots, within: limits.longestWalk, around).joined().contains { !isSure || !$0.outing.hasNoTimes(calendar) } }
    }

    /// Whoever they asked for by name, as they're on the list. It's the same person however often the name was typed.
    private var friend: Want? { if let want = stall.ask?.want, want.kind == .person { wants.first { $0.kind == .person } ?? want } else { nil } }

    private enum Weighed { case up([Outing]), stay([Sky.Reason], Date), none }
    /// What comes after the time they meant. `moved` is what would have been sooner without a warning, by the walk that goes up: what's in the way of that, and when it would have been.
    private struct Later {
        var good: [Outing] = [], bad: Set<Date> = [], moved: [UUID: (reasons: [Sky.Reason], leave: Date)] = [:]
        /// Why that one isn't quite what they asked for, with the warning if there is one.
        func says(_ miss: Miss?, _ o: Outing) -> Miss? { moved[o.id].map { .warned($0.reasons, $0.leave, miss) } ?? miss }
    }
    private typealias Places = (Want) -> [Spot]
    private func chances(_ slots: [Planner.Slot], _ wants: [Want], _ spots: Places, within longest: Int, _ around: Planner.Around, atAnyHour: Bool = false) -> [[Planner.Chance]] {
        var around = around; around.rules.longestWalk = longest
        // A movie theater that nobody knows the times of is for whoever wants a movie, and not for whoever wanted something else.
        let ours = Set(wants.filter { want in Kind.of(want) == .movies && !isTheirs(want) }.map(\.id))
        func days(_ some: [Want], with people: [Want]) -> [[Planner.Chance]] {
            let all = Planner.chances(slots, some + people, Dictionary(uniqueKeysWithValues: some.map { ($0.id, spots($0)) }), around, atAnyHour: atAnyHour)
            return ours.isEmpty ? all : all.map { $0.filter { !ours.contains($0.outing.want.id) || !$0.outing.hasNoTimes(calendar) } }
        }
        guard stall.isWithFriend || friend != nil else { return days(wants, with: []) }
        guard let friend else {
            // Every one of them is for two then, and one they've typed a name into says already who it's with.
            func says(_ want: Want) -> Bool { want.kind == .person || Together.named(in: want.words) != nil }
            return days(wants, with: people).map { $0.filter { ($0.outing.company == nil) == says($0.outing.want) } }
        }
        // Somebody to see is worth a walk by themselves, and goes along to wherever's instead of the usual spot. Where both are the same place, it's one walk.
        let own = days(wants.filter { $0.kind == .person }, with: []), usual = Set(own.joined().map(\.outing.spot.key)), along = days(wants.filter { $0.kind != .person }, with: [friend])
        return zip(own, along).map { $0 + $1.filter { $0.outing.company != nil && !usual.contains($0.outing.spot.key) } }
    }
    private func weigh(_ days: [[Planner.Chance]], _ around: Planner.Around) -> Weighed {
        for day in days {
            let fine = day.filter(\.isFine), set = fine.isEmpty || stall.goesAnyway ? day.filter { !$0.isFine && isSetAside($0) } : [], may = set.isEmpty ? fine : set
            if !may.isEmpty { return .up(may.map { outing($0, around) }) }
        }
        return days.first { !$0.isEmpty }.map { day in .stay(stall.inTheWay(day.flatMap { one in one.reasons.map { ($0, one.outing.leave) } }), day[0].outing.leave) } ?? .none
    }
    /// The first time for each of these at its place, where there'd have been an earlier one but for a warning. A suggestion that would be up without it as well wasn't moved by it, so nobody says so.
    private func moved(_ up: [Outing], by days: [[Planner.Chance]]) -> [UUID: (reasons: [Sky.Reason], leave: Date)] {
        guard days.joined().contains(where: { $0.reasons.contains(where: \.isWarning) }) else { return [:] }
        // Nothing on a day that was only looked at after this one would have come before it.
        let ids = Set(up.map(\.id)), looked = days.prefix((days.firstIndex { day in day.contains { ids.contains($0.outing.id) } } ?? 0) + 1), all = Dictionary(grouping: looked.joined()) { Stall.name($0.outing) }
        return up.reduce(into: [:]) { moved, o in
            let before = (all[Stall.name(o)] ?? []).filter { $0.outing.leave < o.leave }.sorted { $0.outing.leave < $1.outing.leave }
            guard !before.contains(where: { $0.isFine || ids.contains($0.outing.id) }), let first = before.first(where: { $0.reasons.contains(where: \.isWarning) }) else { return }
            moved[o.id] = (stall.inTheWay(first.reasons.map { ($0, first.outing.leave) }), first.outing.leave)
        }
    }
    /// Nil when only the days after could have something, and nobody has looked at those yet.
    private func verdict(_ around: Planner.Around, goesOn: Bool) -> Answer? {
        // "It looks fine" is good for two hours, so whoever can't leave this minute still has those.
        let when = stall.ask?.when, meant = meant(around), after: [Planner.Slot] = !goesOn ? [] : around.sky != nil ? Planner.after(when) : isForNow ? [(0, .soon)] : []
        /// What's good after the walk that the weather is in the way of, and never before it: whoever picked tomorrow afternoon isn't sent out that morning. Beside that, the days on which they could go but for the weather.
        func later(than walk: Date, for wants: [Want], _ spots: Places, within longest: Int) -> Later {
            func past(_ slots: [Planner.Slot]) -> [Planner.Chance] { chances(slots, wants, spots, within: longest, around).joined().filter { $0.outing.leave > walk } }
            let there = past(after), days = Dictionary(grouping: past(meant) + there) { calendar.startOfDay(for: $0.outing.leave) }
            return Later(good: there.filter(\.isFine).map { outing($0, around) }, bad: Set(days.filter { !$0.value.contains(where: \.isFine) }.keys))
        }
        /// What there is of these at the time they meant, or else after that.
        func time(for wants: [Want], _ spots: Places, within longest: Int) -> (weighed: Weighed, isLate: Bool, later: Later) {
            let then = chances(meant, wants, spots, within: longest, around), now = weigh(then, around)
            switch now {
            // Whoever has said when can be sent off later than that by a warning, and hears so. Without a time of their own nobody has been kept waiting.
            case .up(let some): return (now, false, Later(moved: when == nil ? [:] : moved(some, by: then)))
            case .stay(_, let walk): return (now, false, later(than: walk, for: wants, spots, within: longest))
            case .none:
                let days = chances(after, wants, spots, within: longest, around), then = weigh(days, around)
                return (then, true, Later(moved: { if case .up(let some) = then { moved(some, by: days) } else { [:] } }()))
            }
        }
        // What they asked for, then the rest of their list, and then what would do instead.
        var storm: Answer?, next: Answer?, shut: Miss?
        for (some, spots) in (isAnythingNow ? [all] : [wants, mine, ours]).flatMap({ [($0, near), ($0, corner)] }) as [([Want], Places)] {
            guard some.contains(where: { !spots($0).isEmpty }) else { continue }
            let (weighed, isLate, then) = time(for: some, spots, within: limits.longestWalk)
            // With every door shut that they asked about, something else at that time comes before the same thing on another day.
            if some == wants, isLate, !isAnythingNow { shut = shut ?? shutOut(around, wants) }
            switch weighed {
            case .up(var found):
                let late: Miss? = isLate ? shut != nil ? shutOut(around, sought) ?? .time(when) : isForNow ? whyNotNow(around) : .time(when, isOther: stall.wish == .badTime) : around.sky == nil ? when.flatMap { [.soon, .now].contains($0) ? nil : .unknown($0) } : nil
                if isForNow, isLate { found = firsts(found) }
                // Whoever likes the evenings and asks for later today can still get breakfast at a quarter past eight. That's later today, so nothing says that it isn't.
                func why(_ o: Outing) -> Miss? { isLate && when == .laterToday && o.leave >= now + Planner.later && calendar.isDate(o.leave, inSameDayAs: now) ? nil : then.says(late, o) }
                if isAnythingNow { return .up(found.map { $0.missing(why($0)) }, beside: []) }
                guard some != wants else {
                    let answer = Answer.up(found.map { $0.missing(why($0)) }, beside: [])
                    guard shut != nil, instead != nil else { return answer }
                    next = next ?? answer; continue
                }
                if some == ours { found = closest(found) }
                // After "Closer", what they asked for and is farther is no use to them.
                var beside = stall.wantsCloser ? [] : real(time)
                if shut != nil, let first = firstToOpen(around) { beside.insert([first], at: 0) }
                let rest = ours.filter { want in !found.contains { $0.want.id == want.id } }
                let others = time(for: rest, near, within: limits.longestWalk)
                // Beside one that's for right now there's nothing for four o'clock.
                if case .up(let more) = others.weighed, !isForNow || isLate || !others.isLate { beside += rest.map { want in more.filter { $0.want.id == want.id }.map { $0.missing(others.later.says(miss, $0)) } }.filter { !$0.isEmpty } }
                // One of ours isn't what they asked for, and that goes for any time.
                func whyThis(_ o: Outing) -> Miss? { if !isWanted(o.want), let miss = (saysWhatItWants ? shut?.instead : nil) ?? miss { then.says(miss, o) } else { why(o) } }
                let answer = Answer.up(found.map { $0.missing(whyThis($0)) }, beside: beside)
                // Something they didn't name for today comes before something from the rest of their list on Saturday.
                guard isLate else { return answer }
                next = next ?? answer
            case .stay(let reasons, let walk):
                guard goesOn else { return nil }
                // With no good day for these there may be one for something that had no time at all on the day they meant.
                if !isLate { let then = !then.good.isEmpty ? then : later(than: walk, for: all, near, within: limits.longestWalk); return .stay(reasons, walk, after: then.good, bad: then.bad) }
                storm = storm ?? .stay(reasons, walk, after: [])
            case .none: guard goesOn || isAnythingNow || shut != nil else { return nil }
            }
        }
        if let next { return next }
        // Close by and later comes before far away and now.
        if isAnythingNow || shut != nil, !goesOn, hasNear(all) { return nil }
        // What would do instead hasn't been looked for yet, and that comes before going farther.
        guard storm == nil, instead != nil else { return goesOn ? storm ?? .time() : nil }
        // The nearest will do, unless it never has a good time and the next one does.
        let far: Places = if case .none = time(for: all, self.far, within: farthest).weighed { { farther($0) } } else { { self.far($0) } }
        switch time(for: all, far, within: farthest) {
        case (.up(let found), _, let then):
            // The nearest leads, and says why it does.
            let places = Dictionary(grouping: found, by: \.want.id).values.sorted { ($0[0].minutes, $0[0].want.words) < ($1[0].minutes, $1[0].want.words) }, there = isWanted(places[0][0].want) ? [] : real(time)
            // Beside one that's for right now there's nothing for four o'clock.
            let real = places[0][0].goesNow ? there.map { $0.filter(\.goesNow) }.filter { !$0.isEmpty } : there
            // Something can be within their limit all the same, and never have a good time.
            let most = limits.longestWalk, never = hasNear(wants) ? miss : nil
            let why: Miss = !isSure(all) ? .unsure : hasNear(all) ? never ?? .unfit(within: most) : .far(within: most, isOther: stall.wish == .notInTheMood)
            return .up(places[0].map { $0.missing(then.says(why, $0)) }, beside: real + places.dropFirst().filter { some in !real.joined().contains { $0.want.id == some[0].want.id } })
        case (.stay(let reasons, let walk), _, let then): return goesOn ? .stay(reasons, walk, after: then.good, bad: then.bad) : nil
        case (.none, _, _): return goesOn ? .time() : nil
        }
    }
    /// They wanted something better, and there's nothing of the kind. Then what was up is what there is, in the same order and first at the time they asked for, and the map isn't asked for that.
    private func asBefore(_ around: Planner.Around) -> Answer? {
        guard let wish = stall.wish, !wasUp.isEmpty else { return nil }
        let wants = wasUp.map(\.want).reduce(into: [Want]()) { some, want in if !some.contains(where: { $0.id == want.id }) { some.append(want) } }
        var around = around; around.rules = stall.lifting(stall.rules)
        // Whoever has said the earliest they'd leave gets nothing before that here either.
        let when = stall.ask?.when, rest = when?.earliest == nil ? Planner.meant(nil) + Planner.after(nil) : []
        let days = chances(Planner.meant(when) + rest + Planner.after(when), wants, { want in Array(Set(wasUp.filter { $0.want.id == want.id }.map(\.spot))) }, within: farthest, around)
        switch weigh(days, around) {
        case .up(var found):
            if isForNow { found = firsts(found) }
            let places = wants.map { want in found.filter { $0.want.id == want.id }.map { $0.missing(.again(wish)) } }.filter { !$0.isEmpty }
            return .up(places[0], beside: Array(places.dropFirst()))
        case .stay(let reasons, let walk): return .stay(reasons, walk, after: [])
        case .none: return nil
        }
    }
    /// When all that's in the way of what they asked for is that they'd be home after dark, or that they aren't usually out at that hour, that's what the board says. Those are limits of their own, and one tap lifts them.
    /// Both are only blamed when it takes both. The hour is only for somebody who has said when: whatever goes up by itself keeps to the hours they're out.
    /// With the weather in the way of that walk too, lifting a limit isn't enough. Then it's STAY IN about that walk, with both, and "Go anyway" goes over both. What would have gone up is a better time to go. That's for whoever has said when, and hasn't said no to anything since.
    private func blamingTheDark(_ answer: Answer, _ around: Planner.Around) -> Answer {
        switch answer { case .time, .stay: break; case .up(let found, _) where found.contains { $0.miss?.isAboutTheHour == true }: break; default: return answer }
        let when = stall.ask?.when, hasSaidWhen = when != nil && when != .soon
        let ways = [Lift(dark: true), Lift(hours: true), Lift(dark: true, hours: true)].filter { !($0.dark && limits.afterDark) && !($0.hours && (limits.anyHour || !hasSaidWhen)) }
        func freed(_ lift: Lift, inAnyWeather: Bool = false) -> (lift: Lift, weighed: Weighed, all: [Outing])? {
            var free = around; free.rules = lift.off(limits)
            for spots in [near, corner] {
                let days = chances(meant(around), sought, spots, within: limits.longestWalk, free), weighed = weigh(days, free)
                switch weighed { case .up(let found): return (lift, weighed, found); case .stay where inAnyWeather: return (lift, weighed, days.joined().map(\.outing)); default: continue }
            }
            return nil
        }
        // What's just round the corner is no walk to put up, and it can fit all the same. Then no limit of theirs is in the way, and lifting one brings nothing.
        guard freed(Lift()) == nil else { return answer }
        let saysBoth = hasSaidWhen && stall.wish == nil && freed(Lift(), inAnyWeather: true) == nil
        if case .stay = answer, !saysBoth { return answer }
        guard let (lift, weighed, fits) = ways.lazy.compactMap({ freed($0) }).first ?? (saysBoth ? ways.lazy.compactMap { freed($0, inAnyWeather: true) }.first : nil) else { return answer }
        // What's dark and doesn't end after sunset starts before sunrise.
        let isEarly = !fits.contains { $0.dark == true }
        // They see for themselves that it's dark out. That it will be before they're back is worth saying with the time.
        let dusk = Daylight.on(now, latitude: at.latitude, longitude: at.longitude, calendar: calendar).flatMap { $0.contains(now) ? $0.end : nil }
        let first = limits.first(on: now, calendar) ?? now, last = limits.last(on: now, calendar) ?? now
        func blamed(_ miss: Miss) -> Miss {
            if case .warned(let reasons, let leave, let miss?) = miss { return .warned(reasons, leave, blamed(miss)) }
            var miss = miss
            if lift.dark { switch miss { case .time(.now, false): miss = .now(.dark(dusk)); case .next(let name, _): miss = .next(name, .dark(dusk)); default: break } }
            if lift.hours { miss = isForNow && now < first ? .early(first, miss) : .late(last, miss) }
            return !lift.dark ? miss : isEarly ? .beforeSunrise(miss) : .dark(miss)
        }
        let own = blamed(.time(when))
        switch (weighed, answer) {
        // What they could leave for sooner than that walk still goes up.
        case (.stay(_, let walk), .up(let found, _)) where found.contains { $0.leave <= walk }: return answer
        case (.stay(let reasons, let walk), .up(let found, _)): return .stay(reasons, walk, after: found.map { $0.missing(nil) }, own: own)
        case (.stay(let reasons, let walk), .stay(_, _, let after, let bad, _)): return .stay(reasons, walk, after: after, bad: bad, own: own)
        case (.stay(let reasons, let walk), _): return .stay(reasons, walk, after: [], own: own)
        // It's dry then, or they've said "Go anyway" to that already, and it's the weather on every day after it.
        case (_, .stay(let reasons, let walk, let after, let bad, _)): return .stay(reasons, walk, after: after, bad: bad, own: own)
        default: break
        }
        guard case .up(let found, let beside) = answer else { return .time(own) }
        func why(_ o: Outing) -> Outing { o.miss.map { $0.isAboutTheHour ? o.missing(blamed($0)) : o } ?? o }
        return .up(found.map(why), beside: beside.map { $0.map(why) })
    }
    /// What keeps them from leaving this minute, if it's something in their calendar. That's what it is when there'd be a walk without it, whatever else there is. After "Something else" there was one, so then nobody says there's none.
    /// What they named can also have the wrong hour for it, and that's no limit of theirs.
    private func whyNotNow(_ around: Planner.Around) -> Miss {
        guard stall.wish == nil else { return .time(.now, isOther: true) }
        if let shut = shutOut(around, sought) { return shut }
        let named = stall.ask?.want, name = named.flatMap(stall.name)
        var free = around; free.busy = []; free.rules = Lift(dark: true, hours: true).off(around.rules)
        let home = [near, corner].flatMap { chances(meant(around), named == nil ? all : wants, $0, within: limits.longestWalk, free).joined().map(\.outing.home) }.min()
        guard let home else { return named == nil ? .time(.now) : .next(name, wants.count == 1 ? noHour(for: wants[0]) : nil) }
        guard let event = around.busy.missed(from: now, to: home).first else { return named == nil ? .time(.now) : .next(name, nil) }
        let hurdle = event.start > now ? Miss.Hurdle.busy(event.start) : .busyUntil(event.end)
        return named == nil ? .now(hurdle) : .next(name, hurdle)
    }
    /// None of the doors there are for these is known to be open at the time they meant, or there's nothing on behind them. It's true whatever their own limits are, and whatever is in their calendar.
    /// Only when each of the places says so itself are they all shut. Otherwise it's that we know of none that's open. After a no something else was open, so then nobody says that nothing is.
    private func shutOut(_ around: Planner.Around, _ wants: [Want]) -> Miss? {
        let places = wants.flatMap { near($0) + corner($0) }, isLate = stall.ask?.isLate == true, isSaid = (places + wants.flatMap(beyond) + wants.flatMap(maybe)).allSatisfy { deck[$0].map { $0.doors != nil || $0.card.on != nil } ?? false }
        // A place without a door isn't shut, and neither is the one they've named when nobody says so. If it's no good then, that's for another reason.
        func hasNoWord(_ want: Want) -> Bool { !want.hasDoor || want.isOnePlace && !(near(want) + corner(want)).allSatisfy { deck[$0]?.doors != nil } }
        // Nor is a park that the map found and nobody has asked the way to. That can be shorter than the estimate, and then it's near.
        func mayBeNear(_ want: Want) -> Bool { !want.hasDoor && (others[want.id] ?? []).contains { Double($0.minutes) <= (Reach.roundabout * Double(limits.longestWalk)).rounded(.up) } }
        guard stall.wish == nil || stall.wish == .gone, !places.isEmpty, !wants.contains(where: { !(near($0) + corner($0)).isEmpty && hasNoWord($0) }) else { return nil }
        guard !wants.contains(where: mayBeNear) else { return nil }
        func there(_ cards: Deck, atAnyHour: Bool = true, mayGuess: Bool = false) -> [Date] {
            var free = around; free.busy = []; free.cards = cards; free.mayGuess = mayGuess; free.rules = Lift(dark: true, hours: true).off(around.rules)
            free.rules.out = 0...23 * 60; free.rules.parts = Set(PartOfDay.allCases)
            return [near, corner, beyond, maybe].flatMap { chances(meant(around), wants, $0, within: limits.longestWalk, free, atAnyHour: atAnyHour).joined().map(\.outing.arrive) }
        }
        guard let last = there(Deck(), mayGuess: true).max(), there(deck, atAnyHour: !isLate).isEmpty else { return nil }
        // What an ordinary week says about a holiday isn't when they open.
        let next = places.compactMap { deck[$0]?.doors?.open.first { $0.lowerBound > last && Holiday.on($0.lowerBound, calendar) == nil }?.lowerBound }.min(), starts = places.compactMap { deck.next(after: last, $0) }.min()
        // What's on at certain hours isn't open or shut. Where not everybody has said what's on, it's that we know of nobody who plays then.
        let isOn = stall.hasShows(stall.ask?.what) || wants.allSatisfy { Kind.of($0).hasShows }
        if saysWhatItWants, isOn, isLate || !isSaid || Holiday.on(last, calendar) != nil { return .quiet(.known(named), stall.ask?.when, next: starts) }
        if isLate || !isSaid || Holiday.on(last, calendar) != nil { return .shut(saysWhatItWants ? .open : .openNear, stall.ask?.when, next: next) }
        let what: Miss.Sought = if !saysWhatItWants { .all } else if stall.ask?.want != nil { .it(named) } else { stall.onlyThing.map { .it($0) } ?? .list }
        guard isOn, places.contains(where: { deck[$0]?.card.on != nil }) else { return .shut(what, stall.ask?.when, next: next) }
        return .quiet(what, stall.ask?.when, next: starts)
    }
    /// What they've asked for, if it can be said in a sentence, or else the only thing on their list.
    private var named: String? { if let want = stall.ask?.want { stall.name(of: want) } else { stall.onlyThing } }
    /// With every door shut at the time they meant, the first that opens after it. Whoever wants to go right now only hears when that is.
    private func firstToOpen(_ around: Planner.Around) -> Outing? {
        guard !isForNow, around.sky != nil else { return nil }
        for spots in [near, corner] {
            let days = chances(Planner.after(stall.ask?.when), wants, spots, within: limits.longestWalk, around)
            if case .up(let found) = weigh(days, around) { return firsts(found).first.map { $0.missing(Later(moved: moved([$0], by: days)).says(shutOut(around, sought), $0)) } }
        }
        return nil
    }
    /// Why nobody would be there when they'd get there, whatever they think of the dark.
    private func noHour(for want: Want) -> Miss.Hurdle? {
        guard !want.isOnePlace, let minutes = (near(want) + corner(want)).map(\.minutes).min() else { return nil }
        return want.hoursLike.wrongHour(now + Double(minutes) * 60, calendar, light: Daylight.on(now, latitude: at.latitude, longitude: at.longitude, calendar: calendar))
    }
    /// Each thing at the first time there is for it. Whoever wanted to go now isn't kept waiting for the best one. They're in the order of the day.
    private func firsts(_ found: [Outing]) -> [Outing] { var seen = Set<String>(); return found.sorted { $0.leave < $1.leave }.filter { seen.insert(Stall.name($0)).inserted } }
    private var wasUp: [Outing] { apart(stall.wasUp.filter { closed[$0.spot.key] == nil }) }
    /// The closest of what was asked for, to go beside something else.
    private func real(_ time: ([Want], Places, Int) -> (weighed: Weighed, isLate: Bool, later: Later)) -> [[Outing]] {
        guard saysWhatItWants, case .up(let found) = time(wants, far, farthest).weighed, let least = found.map(\.minutes).min() else { return [] }
        return [found.filter { $0.minutes == least }]
    }
    private func isSetAside(_ chance: Planner.Chance) -> Bool { chance.reasons.allSatisfy { stall.isSetAside($0, leaving: chance.outing.leave) } }
    private func outing(_ chance: Planner.Chance, _ around: Planner.Around) -> Outing {
        var o = chance.outing
        o.outlook = around.sky.map { Sky.Outlook(asked: asked ?? now, news: chance.news, despite: chance.reasons, mayOrder: chance.isFine && $0.objections(from: o.leave, to: o.home).isEmpty) }
        return o
    }
    /// They asked for a thing, or it's the daily sign, which is about their list. Anything within the limit is what "Get me moving" is for.
    private var saysWhatItWants: Bool { switch stall.ask { case .minutes?: false; case .want?: true; case nil: stall.wish != .notInTheMood } }
    private var sought: [Want] { saysWhatItWants ? wants : all }
    /// What they asked for by name, or if they didn't, anything on their list.
    private func isWanted(_ want: Want) -> Bool { if wants.contains(want) { true } else if case .want? = stall.ask { false } else { stall.wants.contains { $0.id == want.id } } }
    /// They've asked for it, or it's on their list, whatever they've asked for now.
    private func isTheirs(_ want: Want) -> Bool { (wants + listed + stall.wants).contains { $0.id == want.id } }
    private var mine: [Want] { (instead ?? []).filter(isWanted) }
    private var ours: [Want] { (instead ?? []).filter { !isWanted($0) } }
    /// Something to eat, for something to eat. On a holiday its doors are likely shut, and then a park is as good.
    private func closest(_ found: [Outing]) -> [Outing] {
        let family = Set(wants.flatMap { Kind.of($0).family }), like = found.filter { family.contains($0.kind) && Holiday.on($0.arrive, calendar) == nil }
        return like.isEmpty ? found : like
    }
    /// Whether the map answered about all of these. Nobody says there's none of something it said nothing about.
    private func isSure(_ wants: [Want]) -> Bool { wants.allSatisfy { !unanswered.contains($0.id) } }
    /// What's said about one of ours.
    private var miss: Miss? {
        guard saysWhatItWants else { return nil }
        guard isSure(wants) else { return .unsure }
        let isAsked = if case .want? = stall.ask { true } else { false }
        if hasNear(wants) { return .never(named, isOther: stall.wish == .badTime) }
        if wants.contains(where: { stall.wasTurnedDown(for: $0.id) }) { return .other(named) }
        // A long list isn't looked for down to the last thing on it, and something else on it can be close by.
        let isAll = !hasNear(mine) && stall.wants.allSatisfy { want in want.kind == .person || all.contains { $0.id == want.id } }
        return isAsked || named != nil ? .near(named, within: limits.longestWalk) : isAll ? .list(within: limits.longestWalk) : .unlisted
    }
}
private extension Outing { func missing(_ miss: Miss?) -> Outing { var o = self; o.miss = miss; return o } }
private extension Miss {
    /// It's near enough, and there's no good time for it.
    var isAboutTheHour: Bool { switch self { case .time, .now, .next, .never, .unfit, .again: true; case .warned(_, _, let miss?): miss.isAboutTheHour; default: false } }
    /// The same about something else that goes up in its place.
    var instead: Miss { switch self { case .shut(let words, let when, let next, _): .shut(words, when, next: next, isOther: true); case .quiet(let words, let when, let next, _): .quiet(words, when, next: next, isOther: true); default: self } }
}

extension Sky {
    /// The service doesn't know this part of the world.
    public struct Uncovered: Error { public init() {} }
}

extension Stall {
    /// Who this is about, when it's about somebody: whoever they asked for, or the only one on a list with nothing else on it.
    var toSee: Want? { if let ask { ask.want.flatMap { $0.kind == .person ? $0 : nil } } else { isWithFriend && wants.count == 1 && wants[0].kind == .person ? wants[0] : nil } }
    /// The one thing on their list, or the one thing they like doing, if it can be said the same way. After setup there's often just that.
    var onlyThing: String? {
        let things = wants.filter { $0.kind != .person }
        guard let first = things.first, things.allSatisfy({ $0.id == first.id || $0.joy != nil && $0.joy == first.joy }) else { return nil }
        return name(of: first)
    }
    /// What they call it themselves, if that can be said in a sentence: "live music", and not "a small stage". What they've asked for goes by the words they asked with, whether it's on their list or not.
    func name(of want: Want) -> String? {
        if let what = ask?.what, what.want?.id == want.id, let words = what.words, !want.hasSameWords(as: words) { return Want(words, want.kind)?.nameable }
        return want.joy.flatMap { id in joys.first { $0.id == id } }.map { Want($0.words.lowercasedFirst, .place)?.nameable } ?? want.nameable
    }
    /// Up to four that would do instead of these: the closest to them first, and at least one of what most people like. `isLast` is the rest of those. Only ever things they haven't turned down for good.
    func standIns(for asked: [Want], isLast: Bool = false, without swapped: Int = 0) -> [Want] {
        let refused = Set(goesBy.strong.filter { !$0.isUp }.map(\.id)), up = owed?.things ?? []
        var kinds = Set(asked.map(Kind.of)), some: [Want] = []
        func mayBe(_ want: Want) -> Bool { !refused.contains("want/\(want.id)") && !up.contains(want.id) && !isNever(want) && !(asked + some).contains { $0.id == want.id || $0.hasSameWords(as: want) } }
        // Something of that kind on their own list, with all that's been learned about it, comes before one of ours.
        func add(_ kind: Kind) {
            guard some.count < 4 - swapped, kinds.insert(kind).inserted, let want = wants.first(where: { $0.kind != .person && !$0.isOnePlace && Kind.of($0) == kind }) ?? kind.standIn, mayBe(want) else { return }
            some.append(want)
        }
        if !isLast {
            // The rest of their list is closer to what they want than anything we could think of.
            if case .want? = ask {} else { for want in wants where want.kind != .person && some.count < 3 - swapped && mayBe(want) { some.append(want); kinds.insert(Kind.of(want)) } }
            let families = asked.map { Kind.of($0).family }
            for i in 0..<(families.map(\.count).max() ?? 0) { for family in families where i < family.count && some.count < 3 - swapped { add(family[i]) } }
        }
        for kind in Kind.mostLiked { add(kind) }
        return some
    }
}

// MARK: - How far and what for

/// Which half of what they've asked for a suggestion gives up, where they've said both how far and what for.
public enum Half: Codable, Hashable, Sendable {
    /// It's this many minutes past how far they said.
    case far(by: Int)
    /// It's no farther than they said, and something else than this. Nil when that can't be said in a sentence.
    case other(than: String?, within: Int)
}

extension Look {
    private var isBoth: Bool { stall.ask?.isBoth == true }
    /// Nil for what's both, or when they've only said one of the two.
    private func half(_ o: Outing) -> Half? {
        guard isBoth else { return nil }
        let most = limits.longestWalk; if o.minutes > most { return .far(by: o.minutes - most) }
        return isWanted(o.want) || o.friend != nil ? nil : .other(than: stall.ask?.want.flatMap(stall.name), within: most)
    }
    /// They've said both, and where fewer than three are both, the next best go with those: the same thing a little farther, and something else that isn't farther than they said. Each says which half it gives up.
    /// It takes the questions that are left. The places it finds are asked when they're open like any other, and it only goes by the time they meant.
    private mutating func fillingUp(_ answer: Answer, _ scout: some Scout, _ until: ContinuousClock.Instant, _ further: @Sendable () async -> Bool) async -> Answer {
        guard isBoth, case .up(var found, var beside) = answer else { return answer }
        func marked(_ some: [Outing]) -> [Outing] { some.map { o in var o = o; o.gives = half(o); return o } }
        // Where nothing is both, the look has gone on to the next best already. "Another time" is about the walk they liked, and after "Closer" what's farther is no use to them.
        let isSeeing = stall.toSee != nil, are = { (some: [Outing]) in Set(some.map(\.spot.key)).count }
        guard stall.sameWalk == nil, let first = found.first, isWanted(first.want), first.minutes <= limits.longestWalk, first.miss.map({ if case .again = $0.inside { false } else { true } }) ?? true else { return .up(marked(found), beside: beside.map(marked)) }
        var missing = Self.few - are(found)
        guard missing > 0 else { return .up(marked(found), beside: beside.map(marked)) }

        // Where there's no door, nobody has asked about what else is within their limit.
        let more = wants.filter { !$0.hasDoor }.flatMap { others[$0.id] ?? [] }.sorted { $0.minutes < $1.minutes }.prefix(missing).map(\.key)
        let known = Set(wants.flatMap(farther).map(\.key)), next = stall.wantsCloser ? [] : wants.flatMap { past[$0.id] ?? [] }.filter { !known.contains($0.key) }.sorted { $0.minutes < $1.minutes }.prefix(max(0, min(missing, 2) - known.count)).map(\.key)
        await askTheWay(to: Set(more + next), scout, until)
        await readDoors(of: wants.flatMap(farther), scout, until)
        guard var around = seen else { return .up(marked(found), beside: beside.map(marked)) }
        around.cards = deck
        /// What there is of one thing at the time they meant, at one of these places.
        func there(_ want: Want, at spots: [Spot], within longest: Int) -> [Outing] { if case .up(let some) = weigh(chances(meant(around), [want], { _ in spots }, within: longest, around), around) { some } else { [] } }
        let new = Set(more), fresh = wants.flatMap { want in there(want, at: near(want).filter { new.contains($0.key) }, within: limits.longestWalk) }
        // One that's at the time they meant comes before what's only good later.
        if !fresh.isEmpty { if first.miss == nil { found += fresh } else { found = fresh; beside = [] } }
        missing = Self.few - are(found)
        let far = stall.wantsCloser || missing < 1 ? [] : wants.flatMap { want in farther(want).map { there(want, at: [$0], within: farthest) } }.filter { !$0.isEmpty }.sorted { $0[0].minutes < $1[0].minutes }
        var rest: [[Outing]] = []
        if !isSeeing, missing > (far.isEmpty ? 0 : 1), ContinuousClock.now < until {
            if instead == nil { await lookFurther(scout, until, further); await readDoors(of: ours.flatMap(near), scout, until); around.cards = deck }
            rest = ours.map { there($0, at: near($0), within: limits.longestWalk) }.filter { !$0.isEmpty }
        }
        let isForNow = found[0].goesNow, up = (Array(far.prefix(1)) + rest + far.dropFirst()).map { isForNow ? $0.filter(\.goesNow) : $0 }.filter { !$0.isEmpty }
        return .up(marked(found), beside: beside.map(marked) + up.prefix(max(0, missing)).map(marked))
    }
    /// Past their limit, by the time it really takes, the nearest first.
    private func farther(_ want: Want) -> [Spot] { (spots[want.id] ?? []).filter { $0.minutes > limits.longestWalk && $0.minutes <= farthest }.sorted { $0.minutes < $1.minutes } }
    /// How long it takes to places that a search has found already, by the name their spots go by. The map still knows those searches, so only the way is a question.
    /// `isFar` is for what's past their limit: the search that goes farthest has all of those.
    private mutating func askTheWay(to places: Set<String>, _ scout: some Scout, _ until: ContinuousClock.Instant, isFar: Bool = false) async {
        guard !places.isEmpty, left > 0, ContinuousClock.now < until else { return }
        let theirs = wants.filter { want in ((others[want.id] ?? []) + (past[want.id] ?? [])).contains { places.contains($0.key) } }
        var bounds = Bounds(most: left, until: until), searches: [Lookup] = []; bounds.only = places; bounds.farthest = farthest; bounds.isWide = isFar
        for want in theirs { if let search = lookups[want.id]?.search, !searches.contains(search) { searches.append(search) } }
        let found = await scout.find(searches, limits, bounds); count(found)
        for want in theirs {
            let had = Dictionary(((others[want.id] ?? []) + (past[want.id] ?? [])).map { ($0.key, $0) }) { a, _ in a }
            for var spot in lookups[want.id].flatMap({ found.spots[$0.search] }) ?? [] { if let old = had[spot.key], spots[want.id]?.contains(where: { $0.key == spot.key }) != true { spot.square = old.square; spots[want.id, default: []].append(spot) } }
            others[want.id]?.removeAll { places.contains($0.key) }; past[want.id]?.removeAll { places.contains($0.key) }
        }
    }
    /// Has the doors of these read, and waits a moment for that. What nobody knows by then doesn't go up.
    private mutating func readDoors(of spots: [Spot], _ scout: some Scout, _ until: ContinuousClock.Instant) async {
        let wait = min(max(patience, glance), until - .now); guard !spots.isEmpty, wait > .zero else { return }
        let reading = Task { [cards, asks, now, zone = calendar.timeZone] in await cards.read(spots, asks, at: now, zone, until: until) { await scout.cards($0) } }
        _ = await within(wait) { await reading.value }; lay()
    }
}

// MARK: - A bit farther

extension Look {
    /// What they've named: typed, tapped, or, for the first suggestion ever, the pair from setup. The rest of the time minutes leave it to the app what for.
    private var askedFor: [Want] {
        guard stall.toSee == nil else { return [] }
        if case .want? = stall.ask { return wants.filter { $0.kind != .person } }
        return stall.isFirst && [nil, .gone].contains(stall.wish) ? wants.filter { want in want.kind != .person && stall.wants.contains { $0.id == want.id } } : []
    }
    /// With none of what they asked for within their minutes at the time they meant, one that's a bit farther comes before anything they never asked for. Whoever wants a movie is glad of the nearest theater, however far that search went. What would have gone up goes beside it.
    /// Under STAY IN the better times are for what they asked for as well, for as long as there's somewhere for it that's open then.
    /// The places are the ones the first look has found already, so nobody searches for them. Their doors are read, and then it's the way to two of them at most.
    private mutating func aBitFarther(_ answer: Answer, _ scout: some Scout, _ until: ContinuousClock.Instant) async -> Answer {
        var answer = answer; switch answer { case .up, .stay, .time: break; case .unknown, .nearby, .silent: return answer }
        let asked = askedFor, most = isForAMovie ? farthest : Reach.aBit(past: limits.longestWalk, upTo: farthest)
        // After "Closer" what's farther is no use to them, and "Another time" is about the walk they liked.
        guard !asked.isEmpty, var around = seen, !stall.wantsCloser, stall.sameWalk == nil else { return answer }
        around.cards = deck
        let when = stall.ask?.when, days = around.sky == nil ? [] : Planner.after(when), hasShows = stall.hasShows(stall.ask?.what)
        func times(_ slots: [Planner.Slot], _ spots: [Places], within longest: Int, _ around: Planner.Around) -> [[Planner.Chance]] {
            // Whoever wants a band hears of another bar only if somebody plays there. A movie theater is what they're after, whatever is known about it.
            spots.flatMap { chances(slots, asked, $0, within: longest, around) }.map { day in hasShows ? day.filter { $0.outing.showing != nil || $0.outing.kind == .movies } : day }
        }
        /// What's good later than the walk that the weather is in the way of.
        func later(_ spots: [Places], within longest: Int) -> [Outing] {
            guard case .stay(_, let walk, _, _, _) = answer else { return [] }
            return times(days, spots, within: longest, around).joined().filter { $0.isFine && $0.outing.leave > walk }.map { outing($0, around) }
        }
        // With one of those within their minutes it's as it always was. Only the times after a walk that the weather is in the way of can still be for one that's farther.
        let isNear = [near, corner].contains { if case .none = weigh(times(meant(around), [$0], within: limits.longestWalk, around), around) { false } else { true } }
        var better = later([near, corner], within: limits.longestWalk), lead: [Outing] = []
        if isNear { guard case .stay = answer else { return answer } }
        if !isNear || better.isEmpty, most > limits.longestWalk {
            func first() -> [Outing] {
                guard !isNear, case .up(let some) = weigh(times(meant(around), [near, corner, farther(upTo: most)], within: most, around), around), let nearest = some.filter(isThen).min(by: { $0.minutes < $1.minutes }) else { return [] }
                return some.filter { isThen($0) && $0.spot.key == nearest.spot.key && $0.want.id == nearest.want.id }
            }
            await readDoors(of: asked.filter(\.hasDoor).flatMap(farther(upTo: most)), scout, until); around.cards = deck; lead = first()
            if lead.isEmpty, await findTheWay(asked, within: most, meant(around) + days, scout, until) {
                around.cards = deck; lead = first()
                // One of those can be nearer than it looked, or good at another time only. That's for whoever weighs everything else to say.
                if case .stay = answer {} else if lead.isEmpty { switch blamingTheDark(verdict(around, goesOn: false) ?? verdict(around, goesOn: true) ?? answer, around) { case .time: break; case let other: answer = other } }
            }
            if better.isEmpty { better = later([farther(upTo: most)], within: most) }
        }
        func others(_ some: [[Outing]]) -> [[Outing]] {
            some.map { $0.filter { o in !(lead[0].goesNow && !o.goesNow) && !(o.want.id == lead[0].want.id && o.spot.key == lead[0].spot.key) } }.filter { !$0.isEmpty }
        }
        switch answer {
        // Where it leads already, it has said why.
        case .up(let found, let beside) where !lead.isEmpty && !found.contains { o in lead.contains { Stall.name($0) == Stall.name(o) && $0.leave == o.leave } }: return .up(lead, beside: others(byWant(found) + beside))
        case .time where !lead.isEmpty, .stay where !lead.isEmpty: return .up(lead, beside: [])
        case .stay(let reasons, let walk, let after, let bad, let own) where !better.isEmpty:
            let its = Set(better.map { "\(Stall.name($0)) \($0.leave)" }); return .stay(reasons, walk, after: better + after.filter { !its.contains("\(Stall.name($0)) \($0.leave)") }, bad: bad, own: own)
        default: return answer
        }
    }
    private func farther(upTo most: Int) -> Places { { want in farther(want).filter { $0.minutes <= most } } }
    /// Asks the way to the nearest two of what was found past their limit, once their doors say that they'd be open. A place that nobody has asked about yet looks farther than it is, so it's taken for as near as it may be.
    private mutating func findTheWay(_ asked: [Want], within most: Int, _ slots: [Planner.Slot], _ scout: some Scout, _ until: ContinuousClock.Instant) async -> Bool {
        let maybe: Places = { [past] want in (past[want.id] ?? []).filter { Double($0.minutes) <= (Reach.roundabout * Double(most)).rounded(.up) }.map { var spot = $0; spot.minutes = min(spot.minutes, most); return spot } }
        guard asked.contains(where: { !maybe($0).isEmpty }), var around = seen else { return false }
        await readDoors(of: Array(asked.filter(\.hasDoor).flatMap(maybe).sorted { $0.minutes < $1.minutes }.prefix(Self.doors)), scout, until); around.cards = deck
        let open = Set(chances(slots, asked, maybe, within: most, around).joined().map(\.outing.spot.key)), near = asked.flatMap { past[$0.id] ?? [] }.filter { open.contains($0.key) }.sorted { $0.minutes < $1.minutes }.map(\.key)
        await askTheWay(to: Set(near.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.prefix(2)), scout, until, isFar: true); return !near.isEmpty
    }
    /// Everything of one kind that was found, in the order it was in.
    private func byWant(_ some: [Outing]) -> [[Outing]] { some.reduce(into: []) { all, o in if let i = all.firstIndex(where: { $0[0].want.id == o.want.id }) { all[i].append(o) } else { all.append([o]) } } }

    /// Whoever has said the earliest they'd leave goes as early as each place lets them, and not at some other quarter of an hour that's as good. What's later than they said says why, where anybody knows.
    /// A show starts when it starts, and the sun goes down when it does. After "Another time" the hour they've said no to stays as it is, because that one isn't the first of anything.
    private func asEarlyAsTheySaid(_ answer: Answer) -> Answer {
        guard let when = stall.ask?.when, when.earliest != nil, stall.gap == nil, case .up(let found, let beside) = answer, var around = seen else { return answer }
        around.cards = deck; let from = max(starts(when), now + 900), no = stall.sameWalk.map { (Stall.name($0), $0.leave) }
        func isTimed(_ o: Outing) -> Bool { o.showing != nil || o.want.isSunset || !calendar.isDate(o.leave, inSameDayAs: from) || no.map { $0 == (Stall.name(o), o.leave) } == true }
        func early(_ some: [Outing]) -> [Outing] {
            let first = Dictionary(some.filter { !isTimed($0) }.map { (Stall.name($0), $0.leave) }, uniquingKeysWith: min)
            return some.filter { isTimed($0) || first[Stall.name($0)] == $0.leave }.map { o in var o = o; if !isTimed(o) { o.waits = waits(o, from, around) }; return o }
        }
        return .up(early(found), beside: beside.map(early))
    }
    /// What was in the way a quarter of an hour before that, and is over by then.
    private func waits(_ o: Outing, _ from: Date, _ around: Planner.Around) -> Waits? {
        let before = max(from, o.leave - 900), there = before + Double(o.minutes) * 60, home = o.home - o.leave.timeIntervalSince(before)
        guard before < o.leave, o.miss?.warned == nil else { return nil }
        if let doors = around.cards[o.spot]?.doors, doors.at(there) == .shut, let opens = doors.next(after: there), opens <= o.arrive { return .shut(opens) }
        if let sky = around.sky, let reason = sky.judge(from: before, to: home, comfort: limits.comfort)?.reasons.first {
            let over: Date? = if case .warning(let alert) = reason { alert.until } else { sky.hours.filter { $0.start < home && $0.end > before && $0.end <= o.leave }.map(\.end).max() }
            if let over, over <= o.leave { return .weather(reason, over) }
        }
        if let over = around.busy.missed(from: before, to: home).map(\.end).filter({ $0 <= o.leave }).max() { return .busy(over) }
        guard !limits.afterDark || o.kind.needsLight, let light = Daylight.on(o.leave, latitude: at.latitude, longitude: at.longitude, calendar: calendar)?.start, light > (limits.afterDark ? there : before), light <= o.arrive else { return nil }
        return .dark(light)
    }
}

// MARK: - What's on

extension Look {
    /// Whoever asks for something that's on at certain hours hears about the next time it is, before anything that would do instead: "live music", at two in the afternoon, is the band that plays tomorrow night.
    /// It's within their own minutes and their own way of going, on one of the next seven days, when they're free and the weather is fine. Their hours and the dark don't keep it from them. The card says that they'd be home after those, and a yes to it is only about this walk.
    /// The places have said what's on by the time this is worked out, so nobody is asked for it again. Only the way to one that nobody has asked about yet is a question to the map.
    private mutating func withShows(_ answer: Answer, _ scout: some Scout, _ until: ContinuousClock.Instant) async -> Answer {
        let stages = (listed + wants).filter { Kind.of($0).hasShows }
        guard stall.hasShows(stall.ask?.what), !stages.isEmpty, var around = seen, around.sky != nil else { return answer }
        let found: [Outing], beside: [[Outing]]
        switch answer {
        case .up(let some, let more): (found, beside) = (some, more)
        case .stay, .time: (found, beside) = ([], [])
        case .unknown, .nearby, .silent: return answer
        }
        around.cards = deck
        let playing = found.filter { $0.miss == nil && $0.showing != nil && isThen($0) }
        // Films run all day at a movie theater, also where nobody says which. So one at the time they meant is what they've asked for, after every film that's known to be on then and before any on another day.
        let theaters = found.filter { $0.miss == nil && $0.showing == nil && $0.kind == .movies }
        func rest(besides lead: [Outing]) -> [[Outing]] { byWant(found.filter { o in !lead.contains { $0.id == o.id } }) + beside }
        guard playing.isEmpty else { let lead = playing + theaters; return lead.count == found.count ? answer : .up(lead, beside: rest(besides: lead)) }

        // One that's farther by an estimate can be near by the streets. So the first of all of them is asked about before it goes up, and one after it if that's too far after all.
        var shows = whatIsOn(stages, [near, corner, beyond], around)
        if !shows.isEmpty { around.busy = await Self.busy(scout, Planner.span(from: now), for: thinks) + stall.outFor(); shows = whatIsOn(stages, [near, corner, beyond], around) }
        for _ in 0..<2 {
            guard let first = shows.first?.first, stages.contains(where: { want in beyond(want).contains { $0.key == first.spot.key } }) else { break }
            await askTheWay(to: [first.spot.key], scout, until); shows = whatIsOn(stages, [near, corner, beyond], around)
        }
        shows = whatIsOn(stages, [near, corner], around)
        guard let first = shows.first else { return noShows(answer, at: stages) }
        let up = first.map { $0.missing(why($0, around, stages)) }, second = shows.first { $0[0].spot.key != first[0].spot.key }.map { [$0.map { $0.missing(why($0, around, stages)) }] } ?? []
        // The same one, found on the way here, has said it already.
        func others(_ some: [Outing]) -> [Outing] { some.filter { o in o.showing == nil || !(up + second.joined()).contains { $0.spot.key == o.spot.key } } }
        if !theaters.isEmpty { return .up(theaters, beside: [up] + rest(besides: theaters).map(others).filter { !$0.isEmpty }) }
        // Under STAY IN they're better times to go than that walk, so only what's after it.
        if case .stay(let reasons, let walk, let after, let bad, let own) = answer { return .stay(reasons, walk, after: (up + second.joined()).filter { $0.leave > walk } + others(after), bad: bad, own: own) }
        return .up(up, beside: second + (byWant(found) + beside).map(others).filter { !$0.isEmpty })
    }
    /// What's on in the next seven days and can still be got to, the next one first. Each is all the ways there are to one of them.
    private func whatIsOn(_ stages: [Want], _ spots: [Places], _ around: Planner.Around) -> [[Outing]] {
        var free = around; free.rules = Lift(dark: true, hours: true).off(limits); free.rules.out = 0...(24 * 60 - 1); free.rules.spared = []; free.mayGuess = true
        var blind = free; blind.sky = nil
        let slots = (isForNow ? [(0, .now)] : []) + (0...Planner.farthest).map { ($0, .all) } as [Planner.Slot], from = starts(stall.ask?.when), was = stall.wish == nil ? [] : wasUp
        // Whoever has said the earliest they'd leave gets nothing before that, and no show either.
        let first = stall.ask?.when?.earliest == nil ? Date.distantPast : from
        func on(_ around: Planner.Around) -> [Planner.Chance] {
            spots.flatMap { places in chances(slots, stages, { places($0).filter { deck[$0]?.card.on != nil } }, within: limits.longestWalk, around).joined() }.filter { chance in
                let o = chance.outing; guard let show = o.showing, chance.isFine || isSetAside(chance), o.leave >= first else { return false }
                // Morning and evening is what they've said, and nothing in between.
                if limits.skipsTheAfternoon, !show.isAllDay, PartOfDay.of(o.leave, calendar) == .afternoon { return false }
                return !was.contains { $0.spot.key == o.spot.key && $0.showing?.starts == show.starts }
            }
        }
        // The forecast can end before the seven days do. What it doesn't reach goes up without a word about the weather, and that's asked for again.
        let known = on(free).map { outing($0, free) }, later = on(blind).map(\.outing).filter { around.sky?.judge(from: $0.leave, to: $0.home, comfort: limits.comfort) == nil }.map { o in var o = o; o.outlook = .init(asked: .distantPast); return o }
        var all = Dictionary(grouping: known + later) { "\($0.spot.key) \($0.showing!.starts.timeIntervalSince1970) \($0.showing!.name)" }.values.map { some -> [Outing] in
            // Nobody says when it is, so it's an hour that suits them, and nobody is told that one.
            guard some[0].showing!.isAllDay, let out = limits.out(on: some[0].leave, calendar) else { return some }
            let theirs = some.filter { out.contains($0.leave) && out.contains($0.home) }.sorted { $0.leave < $1.leave }; return Array((theirs.isEmpty ? some.sorted { $0.leave < $1.leave } : theirs).prefix(1))
        }
        func isSooner(_ o: Outing) -> Bool { let show = o.showing!; return show.starts < (show.isAllDay ? calendar.startOfDay(for: from) : from) }
        // "Another time" is about the place they liked, for as long as anybody else plays there.
        if let same = stall.sameWalk?.spot.key, all.contains(where: { $0[0].spot.key == same }) { all.removeAll { $0[0].spot.key != same } }
        func turn(_ o: Outing) -> (Int, Date, Int, TimeInterval, Int) {
            let show = o.showing!, isSooner = isSooner(o)
            // Sooner than they meant comes last, and then the closest to it. A day without an hour comes after the hours of that day.
            return (isSooner ? 1 : 0, isSooner ? from - show.starts.timeIntervalSince(from) : calendar.startOfDay(for: show.starts), show.isAllDay ? 1 : 0, show.starts.timeIntervalSince(from), o.minutes)
        }
        return all.map { $0.sorted { $0.minutes < $1.minutes } }.sorted { a, b in let x = turn(a[0]), y = turn(b[0]); return x == y ? a[0].spot.key < b[0].spot.key : x < y }
    }
    /// From when on something is at the time they meant.
    private func starts(_ when: Ask.When?) -> Date {
        func at(_ hour: Int, _ minute: Int = 0, ahead: Int) -> Date { calendar.date(byAdding: .day, value: ahead, to: now).flatMap { calendar.date(bySettingHour: hour, minute: minute, second: 0, of: $0) } ?? now }
        return switch when { case nil, .now, .soon, .laterToday: now; case .tonight: max(now, at(Planner.evening, ahead: 0)); case .tomorrow, .tomorrowMorning: at(0, ahead: 1); case .tomorrowAfternoon: at(Planner.noon, ahead: 1); case .tomorrowFrom(let first): at(first / 60, first % 60, ahead: 1); case .todayFrom(let first): max(now, at(first / 60, first % 60, ahead: 0)) }
    }
    /// Whether it's on at the time they meant. A band at ten at night isn't tomorrow afternoon, though that's when somebody picks who's out until eleven. Where only the day is known, the day is enough, and nobody can say that it's right now.
    private func isThen(_ o: Outing) -> Bool {
        guard let show = o.showing else { return true }
        let ahead = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: show.starts)).day ?? 0, hour = calendar.component(.hour, from: show.starts), when = stall.ask?.when
        switch when {
        case nil: return ahead <= 1
        case .now: return o.goesNow && !show.isAllDay
        case .soon: return !show.isAllDay && o.leave < now + Planner.soon
        case .laterToday: return ahead == 0
        case .tonight: return ahead == 0 && (show.isAllDay || hour >= Planner.evening)
        case .tomorrow: return ahead == 1
        case .tomorrowMorning: return ahead == 1 && (show.isAllDay || hour < Planner.noon)
        case .tomorrowAfternoon: return ahead == 1 && (show.isAllDay || (Planner.noon..<Planner.evening).contains(hour))
        case .tomorrowFrom(let first): return ahead == 1 && (show.isAllDay || calendar.minutes(of: o.leave) >= first)
        case .todayFrom(let first): return ahead == 0 && (show.isAllDay || calendar.minutes(of: o.leave) >= first)
        }
    }
    /// What the card of the next one says: that there's none at the time they meant, and which of their own limits it's outside of.
    private func why(_ o: Outing, _ around: Planner.Around, _ stages: [Want]) -> Miss? {
        let when = stall.ask?.when, isLikeAnyOther = stall.wish == nil || stall.wish == .gone
        // Only where every one of them has said so is there none. Otherwise it's that we know of none.
        var quiet: Miss?
        if !isThen(o) { quiet = if !isLikeAnyOther { .time(when, isOther: stall.wish == .badTime) } else if case .quiet(let what, _, _, _)? = shutOut(around, stages) { .quiet(what, when, next: nil) } else { .quiet(.known(named), when, next: nil) } }
        // Without an hour nobody knows when they'd be home.
        guard o.showing?.isAllDay == false else { return quiet }
        let out = limits.anyHour ? nil : limits.out(on: o.leave, calendar), isDark = !limits.afterDark && o.dark == true, after = out.flatMap { o.home > $0.upperBound ? $0.upperBound : nil }, before = out.flatMap { o.leave < $0.lowerBound ? $0.lowerBound : nil }
        return isDark || after != nil || before != nil ? .plays(quiet, isDark: isDark, after: after, before: before) : quiet
    }
    /// With nothing to send them to, what goes up instead says why. That we know of none in the next seven days is only said where we do know what's on, and where there is one after all, something of theirs or the weather is in the way of it.
    private func noShows(_ answer: Answer, at stages: [Want]) -> Answer {
        // Seven days from now end on the eighth by the calendar.
        // What a movie theater says is on is never all of it, so there nobody can say that it's nothing for a week.
        let places = stages.contains { Kind.of($0) == .movies } ? [] : stages.flatMap { near($0) + corner($0) + beyond($0) }, days = (0...Planner.farthest + 1).compactMap { calendar.date(byAdding: .day, value: $0, to: now) }, end = days.last ?? now
        let isNone = !places.isEmpty && places.allSatisfy { deck[$0].map { $0.doors != nil || $0.card.on != nil } ?? false } && !places.contains { place in days.contains { day in switch deck.bill(place, on: day) { case .unsaid: false; case .sometime: true; case .at(let shows): shows.contains { $0.starts > now && $0.starts < end } } } }
        func said(_ miss: Miss) -> Miss {
            switch miss {
            case .quiet(.known, let when, let next, let isOther): .quiet(.known(named, ahead: isNone), when, next: isNone ? nil : next, isOther: isOther)
            case .quiet(.it, let when, _, let isOther) where isNone: .quiet(.known(named, ahead: true), when, next: nil, isOther: isOther)
            case .shut(.it, let when, _, let isOther) where isNone: .quiet(.known(named, ahead: true), when, next: nil, isOther: isOther)
            case .dark(let miss): .dark(said(miss))
            case .beforeSunrise(let miss): .beforeSunrise(said(miss))
            case .late(let hour, let miss): .late(hour, said(miss))
            case .early(let hour, let miss): .early(hour, said(miss))
            case .warned(let reasons, let leave, let miss?): .warned(reasons, leave, said(miss))
            default: miss
            }
        }
        func say(_ some: [Outing]) -> [Outing] { some.map { o in o.missing(o.miss.map(said)) } }
        return switch answer {
        case .up(let found, let beside): .up(say(found), beside: beside.map(say))
        case .stay(let reasons, let walk, let after, let bad, let own): .stay(reasons, walk, after: say(after), bad: bad, own: own)
        case .time(let miss): .time(miss.map(said))
        default: answer
        }
    }
}

// MARK: - Before they've said when

extension Look {
    /// What a look for this would ask the map first, whichever of these times they pick. Nil when there's nothing they have in common.
    /// It draws the way the look itself will, so whoever starts that one with the same `seed` finds the answers there. What isn't used is forgotten with everything else the map said.
    public static func early(for what: Ask.What, at times: [Ask.When], _ stall: Stall, from: Dot, cards: Cards = Cards(), asks: Allowance = Allowance(Cards.asks), now: Date, calendar: Calendar, seed: UInt64) -> Look? {
        let looks = times.map { when in
            var stall = stall, random = SplitMix(seed); stall.look(for: what.at(when), now: now, calendar: calendar)
            return Look(stall, at: from, cards: cards, asks: asks, now: now, calendar: calendar, using: &random)
        }
        guard let first = looks.first else { return nil }
        let same = first.wants.filter { want in looks.allSatisfy { $0.wants.contains(want) } }
        return same.isEmpty ? nil : Look(first, only: same)
    }
    private init(_ look: Look, only same: [Want]) { self = look; wants = same; most = Self.atFirst * same.count / look.wants.count }
    /// Asks that, unless they've gone back. Returns how many questions that was. A map that said nothing at all hasn't had any.
    public mutating func askEarly(_ scout: some Scout, unless isOver: @escaping @Sendable () -> Bool) async -> Int {
        var bounds = Bounds(most: most, until: .now + time); bounds.isOver = isOver
        await find(wants, scout, bounds)
        // The places are asked as soon as it's clear which ones. Nobody waits for that here, so it goes on by itself, and what they say is there once somebody has said when.
        if !isOver() { _ = read(scout, .now + time * 2, unless: isOver) }
        return wants.allSatisfy { unanswered.contains($0.id) } ? 0 : questions
    }
}

// MARK: - The days after it

extension Look {
    /// What's good on each of the coming days, today first. Nobody is asked anything for it: the places, their doors and the forecast are the ones this look has already. `busy` is what they have on in all of those days.
    /// Nil without a forecast, because a day that isn't promised any weather is no promise either.
    func days(free busy: [DateInterval]) -> [[Outing]]? {
        guard var around = seen, around.sky != nil else { return nil }
        // What the doors have said came in after the rest was set down.
        around.cards = deck; around.busy = busy + stall.outFor()
        return chances((0...Planner.farthest).map { ($0, $0 == 0 ? .later : .all) }, wants, near, within: limits.longestWalk, around).map { day in
            day.filter { $0.isFine && !$0.outing.hasNoTimes(calendar) }.map { chance in var o = outing(chance, around); o.want.id = real(o.want.id); return o }
        }
    }
}
