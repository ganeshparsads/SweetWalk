import Foundation
import Synchronization

/// A place the map knows, before anybody has asked how long it takes to get there.
public struct Somewhere: Hashable, Sendable {
    public var name: String, at: Dot, site, address: String?
    public init(_ name: String, _ at: Dot, site: String? = nil, address: String? = nil) { self.name = name; self.at = at; self.site = site; self.address = address }
    var key: String { Spot(name: name, latitude: at.latitude, longitude: at.longitude, minutes: 0).key }
}

/// Whoever knows the streets: Apple does, and a test makes some up. Each search and each time is one question.
public protocol Map: Sendable {
    /// What goes with these words, this many meters around.
    func search(_ lookup: Lookup, within meters: Double, _ way: Way) async throws -> [Somewhere]
    /// How many minutes it takes. Nil when there's no way there. `asWalk` is for a ride where the map doesn't know the bike lanes: the streets on foot, at the pace of a bike.
    func minutes(to place: Dot, _ way: Way, asWalk: Bool) async throws -> Int?
    /// What's about to be asked, for the receipt. A question that needs a second try is only written down once.
    func write(_ asked: Asked) async
}
public enum Asked: Hashable, Sendable { case search(Lookup, Way), times(Int), way(String) }
/// The map answers so many questions a minute, and then none for the rest of it.
public struct Enough: Error { public init() {} }
/// What was found for each search, with how long it takes to get there, and how many questions that took. A search without an answer isn't in it.
public struct Found: Sendable {
    public var spots: [Lookup: [Spot]], asked: Int
    /// The rest of what a search came up with within their limit, the nearest first. Nobody has asked the way to those, so their minutes are a guess. When the first ones turn out to be shut, one of these can be open.
    public var others: [Lookup: [Spot]] = [:]
    /// What it came up with past their limit, the nearest first and by the way that goes farthest. That's for what they asked for and there's none of any nearer, and it's empty where `Bounds.farthest` is.
    public var past: [Lookup: [Spot]] = [:]
    /// Those among the first ones that the map never said the way to: there was no question left, or it had had enough. Their minutes are a guess too, and rather too many than too few.
    public var guessed: Set<String> = []
    public init(spots: [Lookup: [Spot]], asked: Int) { self.spots = spots; self.asked = asked }
}

/// What the map said in the last ten minutes. The same question from about the same spot isn't asked again. It's only kept in memory, so closing the app forgets it.
public final class Lately: Sendable {
    static let good = 600.0, nearby = 100.0, rest = 60.0
    private struct Said<Answer: Sendable>: Sendable {
        var answer: Answer, from: Dot, at: Date
        func holds(_ here: Dot, _ now: Date) -> Bool { from.meters(to: here) <= Lately.nearby && now.timeIntervalSince(at) < Lately.good && now >= at }
    }
    private struct Search: Hashable { var lookup: Lookup, way: Way }
    private struct Trip: Hashable { var name: String, to: Dot, way: Way }
    /// How far around that was. Somebody who goes farther has more to find.
    private struct Around: Sendable { var said: Said<[Somewhere]>, meters: Double }
    private struct Kept { var searches: [Search: [Around]] = [:], trips: [Trip: Said<Int?>] = [:], lanes: Said<Lanes>?, enough = Date.distantPast }
    private struct Lanes { var known = 0, unknown = 0 }
    private let kept = Mutex(Kept())
    public init() {}

    /// The one that went least far past that. `isExact` is for what's close by, which a wide search mostly leaves out.
    func places(for lookup: Lookup, within meters: Double, _ way: Way, from here: Dot, _ now: Date, isExact: Bool = false) -> [Somewhere]? {
        kept.withLock { $0.searches[Search(lookup: lookup, way: way)]?.filter { (isExact ? $0.meters == meters : $0.meters >= meters) && $0.said.holds(here, now) }.min { $0.meters < $1.meters }?.said.answer }
    }
    func keep(_ places: [Somewhere], for lookup: Lookup, within meters: Double, _ way: Way, from here: Dot, _ now: Date) {
        kept.withLock {
            let search = Search(lookup: lookup, way: way), others = $0.searches[search, default: []].filter { $0.meters != meters && $0.said.holds(here, now) }
            $0.searches[search] = others + [Around(said: Said(answer: places, from: here, at: now), meters: meters)]
        }
    }
    /// The outer nil means nobody asked, and the inner one that there's no way there.
    func minutes(to place: Somewhere, _ way: Way, from here: Dot, _ now: Date) -> Int?? {
        kept.withLock { $0.trips[Trip(name: place.name, to: place.at, way: way)].flatMap { $0.holds(here, now) ? .some($0.answer) : nil } }
    }
    func keep(_ minutes: Int?, to place: Somewhere, _ way: Way, from here: Dot, _ now: Date) {
        kept.withLock { $0.trips[Trip(name: place.name, to: place.at, way: way)] = Said(answer: minutes, from: here, at: now) }
    }
    /// Whether the map doesn't know the bike lanes here. Two places without them say so, for as long as no other has any: one alone can be on an island.
    func lacksLanes(_ here: Dot, _ now: Date) -> Bool { kept.withLock { $0.lanes.map { $0.holds(here, now) && $0.answer.known == 0 && $0.answer.unknown > 1 } ?? false } }
    func keep(hasLanes: Bool, from here: Dot, _ now: Date) {
        kept.withLock {
            var lanes = $0.lanes.flatMap { $0.holds(here, now) ? $0 : nil } ?? Said(answer: Lanes(), from: here, at: now)
            if hasLanes { lanes.answer.known += 1 } else { lanes.answer.unknown += 1 }
            $0.lanes = lanes
        }
    }
    /// Whether it has stopped answering for now.
    func isResting(_ now: Date) -> Bool { kept.withLock { now >= $0.enough && now.timeIntervalSince($0.enough) < Self.rest } }
    func hadEnough(_ now: Date) { kept.withLock { $0.enough = now } }
}

/// What whoever's looking allows.
public struct Bounds: Sendable {
    /// Never more questions than this, second tries included.
    public var most: Int
    /// When whoever's waiting has waited long enough. Nothing's asked a second time after that.
    public var until: ContinuousClock.Instant
    /// One search as far as they'd go, and not one for each way of getting there.
    public var isWide = false
    /// How many minutes a search goes, where that's more than they'd go themselves. Then it also says what's past their limit.
    var farthest: Int?
    /// Only the way to these is asked, by their names, however far they are.
    var only: Set<String> = []
    /// These are for one place at one address, so one search as far as they'd go finds it.
    var once: Set<Lookup> = []
    /// Places that are no use for a search, so how long it takes to get there isn't asked: the ones they avoid, for "somewhere new" the ones they've been to, and another place than the one that was looked for by its address.
    public var isOut: @Sendable (Lookup, Somewhere) -> Bool = { _, _ in false }
    /// Whether it's on their wish list, or the one they want at another time. One of those that's within their limit is asked about before any other.
    public var isFirst: @Sendable (Somewhere) -> Bool = { _ in false }
    /// Nobody's waiting for it any more, so nothing else is asked. What's under way comes back and is kept.
    public var isOver: @Sendable () -> Bool = { false }
    public init(most: Int, until: ContinuousClock.Instant) { self.most = most; self.until = until }
}

/// Finds places for a few searches at once, and how long it takes to get to the best of them.
public struct Finder<Streets: Map>: Sendable {
    public var map: Streets, lately: Lately, from: Dot, now: Date, bounds: Bounds
    /// Between a question that failed and the second try.
    public var moment = Duration.seconds(0.4)
    public init(map: Streets, lately: Lately, from: Dot, now: Date, _ bounds: Bounds) { self.map = map; self.lately = lately; self.from = from; self.now = now; self.bounds = bounds }

    private struct Trip: Hashable { var place: Somewhere, way: Way }

    public func find(_ searches: [Lookup], _ rules: Rules) async -> Found {
        let left = Allowance(bounds.most), ways = rules.pay.ways, found = await places(for: searches, ways, rules, left, andCloseBy: true)
        var trips: [Lookup: [Trip]] = [:]
        for (search, places) in found { let places = places.filter { !bounds.isOut(search, $0) }; trips[search] = bounds.only.isEmpty ? picked(places, rules) : exactly(places, rules) }
        // The first choice of every search comes before the second of any. Whatever there's no question left for isn't asked about, unless it's all a search has.
        let known = { (trip: Trip) in lately.minutes(to: trip.place, trip.way, from: from, now) }
        var turn = 0, asked: [Trip] = []
        while trips.values.contains(where: { $0.count > turn }) {
            for search in searches { if let trip = trips[search]?.dropFirst(turn).first, known(trip) == nil, !asked.contains(trip) { asked.append(trip) } }
            turn += 1
        }
        asked = lately.isResting(now) || bounds.isOver() ? [] : Array(asked.prefix(left.count))
        if !asked.isEmpty { left.take(asked.count); await map.write(.times(asked.count)) }
        let answers = await withTaskGroup(of: (Trip, Int?).self) { group in
            for trip in asked { group.addTask { (trip, await minutes(trip, left)) } }
            return await group.reduce(into: [Trip: Int?]()) { $0[$1.0] = .some($1.1) }
        }
        var guessed: Set<String> = []
        let spots = trips.mapValues { all -> [Spot] in
            let certain = all.compactMap { trip in (answers[trip] ?? known(trip) ?? nil).map { spot(trip, $0) } }, rest = all.filter { answers[$0] == nil && known($0) == nil }
            // Only what the map really said is kept, so that tells the two apart.
            let sure = Set(all.filter { known($0) != nil }.map(\.place.key)); guessed.formUnion(all.map(\.place.key).filter { !sure.contains($0) })
            // With nobody to ask, a place isn't dropped. The straight line says about how long it takes.
            return lately.isResting(now) ? certain + rest.map { spot($0, guess($0)) } : certain.isEmpty ? rest.prefix(1).map { spot($0, guess($0)) } : certain
        }
        var all = Found(spots: spots, asked: bounds.most - left.count); all.guessed = guessed
        for (search, places) in found { let rest = places.filter { place in !bounds.isOut(search, place) && !(spots[search] ?? []).contains { $0.key == place.key } }; all.others[search] = others(rest, rules); all.past[search] = past(rest, rules) }
        return all
    }
    /// How far a search goes.
    private func farthest(_ rules: Rules) -> Int { max(bounds.farthest ?? 0, Reach.farthest(for: rules)) }
    private func exactly(_ places: [Somewhere], _ rules: Rules) -> [Trip] {
        places.filter { bounds.only.contains($0.key) }.compactMap { place in
            let meters = from.meters(to: place.at), way = rules.pay.ways.first { meters < Reach.meters(in: rules.longestWalk, $0) } ?? rules.pay.ways.last
            return way.map { Trip(place: place, way: $0) }
        }
    }
    /// Those past their limit, whichever way they go. Nobody has asked the way to them either.
    private func past(_ places: [Somewhere], _ rules: Rules) -> [Spot] {
        guard let farthest = bounds.farthest, let way = rules.pay.ways.last else { return [] }
        let all = places.map { ($0, from.meters(to: $0.at)) }.filter { $0.1 >= Reach.meters(in: rules.longestWalk, way) && $0.1 < Reach.meters(in: farthest, way) }
        return all.sorted { $0.1 < $1.1 }.map { let trip = Trip(place: $0.0, way: way); return spot(trip, guess(trip)) }
    }
    /// Those that nobody was asked the way to, also because there was no question left for it, each by the way of getting there that's nearest to what they'd do anyway.
    private func others(_ places: [Somewhere], _ rules: Rules) -> [Spot] {
        places.map { ($0, from.meters(to: $0.at)) }.sorted { $0.1 < $1.1 }.compactMap { place, meters in
            guard let way = rules.pay.ways.first(where: { meters < Reach.meters(in: rules.longestWalk, $0) }) else { return nil }
            let trip = Trip(place: place, way: way); return spot(trip, min(guess(trip), rules.longestWalk))
        }
    }

    /// The way to one place that somebody else has picked. Whoever goes either way walks there, unless that's longer than they like and the bike is quicker.
    /// Nil when it's too far for them, or when there's no way there.
    public func way(to place: Somewhere, _ rules: Rules) async -> Spot? {
        let left = Allowance(bounds.most); var best: Spot?, isWritten = false
        for way in Reach.ways(to: from.meters(to: place.at), for: rules) {
            let trip = Trip(place: place, way: way), minutes: Int?
            if let known = lately.minutes(to: place, way, from: from, now) { minutes = known } else if lately.isResting(now) || !left.take() { minutes = guess(trip) } else {
                if !isWritten { isWritten = true; await map.write(.way(place.name)) }
                minutes = await self.minutes(trip, left)
            }
            if let minutes, best.map({ minutes < $0.minutes }) ?? true { best = spot(trip, minutes) }
            if let best, best.minutes <= rules.longestWalk { break }
        }
        return best
    }

    /// Which of these there's at least one of within their limit, by the way that goes farthest. One without an answer isn't in it.
    public func isNear(_ searches: [Lookup], _ rules: Rules) async -> [Lookup: Bool] {
        guard let way = rules.pay.ways.last else { return [:] }
        return await places(for: searches, [way], rules, Allowance(bounds.most)).mapValues { $0.contains { from.meters(to: $0.at) < Reach.meters(in: rules.longestWalk, way) } }
    }

    /// Someone who'd walk or ride gets asked about twice: a search as wide as a ride mostly finds what's too far to walk to.
    /// So does somebody who goes farther than most, for as long as that leaves the way to three places to ask for each. `andCloseBy` is for whoever wants to know what's there, and not only whether there's anything.
    private func places(for searches: [Lookup], _ ways: [Way], _ rules: Rules, _ left: Allowance, andCloseBy: Bool = false) async -> [Lookup: [Somewhere]] {
        let farthest = farthest(rules), wide = searches.flatMap { search in (bounds.isWide || bounds.once.contains(search) ? ways.suffix(1) : ways).map { (search, $0) } }
        let isFar = andCloseBy && rules.longestWalk > Reach.farthest && ways.count == 1 && !bounds.isWide && left.count >= wide.count + 4 * searches.count
        let close = isFar ? searches.filter { !bounds.once.contains($0) }.map { ($0, ways[0]) } : [], all = wide + close
        let answers = await withTaskGroup(of: (Int, [Somewhere]?).self) { group in
            for (i, (search, way)) in all.enumerated() {
                let isClose = i >= wide.count, meters = Reach.meters(in: isClose ? Reach.farthest : farthest, way)
                if let kept = lately.places(for: search, within: meters, way, from: from, now, isExact: isClose) { group.addTask { (i, kept) }; continue }
                guard !bounds.isOver(), left.take() else { continue }
                group.addTask {
                    await map.write(.search(search, way))
                    let places = try? await again(left) { try await map.search(search, within: meters, way) }
                    if let places { lately.keep(places, for: search, within: meters, way, from: from, now) }
                    return (i, places)
                }
            }
            return await group.reduce(into: [Int: [Somewhere]]()) { $0[$1.0] = $1.1 }
        }
        var found: [Lookup: [Somewhere]] = [:]
        // What's close by comes first. The first one the map names there is what most people mean.
        for i in Array(wide.count..<all.count) + Array(0..<wide.count) {
            let search = all[i].0
            for place in answers[i] ?? [] where !(found[search] ?? []).contains(where: { $0.name == place.name && $0.at.meters(to: place.at) < 30 }) { found[search, default: []].append(place) }
            if answers[i] != nil { found[search] = found[search] ?? [] }
        }
        return found
    }
    /// The ones worth asking about. When nothing's within their limit, that's the nearest there is.
    private func picked(_ places: [Somewhere], _ rules: Rules) -> [Trip] {
        let meters = places.map { from.meters(to: $0.at) }, picked = Reach.pick(meters, longest: rules.longestWalk, paying: rules.pay, inMapsOrder: true)
        guard picked.isEmpty, let way = rules.pay.ways.last, let nearest = meters.indices.min(by: { meters[$0] < meters[$1] }), meters[nearest] < Reach.meters(in: farthest(rules), way) else {
            let trips = picked.map { Trip(place: places[$0.index], way: $0.way) }
            func way(_ i: Int) -> Way? { rules.pay.ways.first { meters[i] < Reach.meters(in: rules.longestWalk, $0) } }
            guard let i = places.indices.filter({ bounds.isFirst(places[$0]) && way($0) != nil }).min(by: { meters[$0] < meters[$1] }) else { return trips }
            let first = Trip(place: places[i], way: way(i)!); return [first] + trips.filter { $0 != first }
        }
        return [Trip(place: places[nearest], way: way)]
    }
    /// Nil when there's no way there.
    private func minutes(_ trip: Trip, _ left: Allowance) async -> Int? {
        do {
            var minutes: Int?
            if trip.way == .bike, lately.lacksLanes(from, now) { minutes = try await again(left) { try await map.minutes(to: trip.place.at, .bike, asWalk: true) } } else if trip.way == .bike {
                do { minutes = try await once { try await map.minutes(to: trip.place.at, .bike, asWalk: false) } } catch let enough as Enough { throw enough } catch {}
                let hasLanes = minutes != nil
                if !hasLanes { guard left.take() else { return guess(trip) }; minutes = try await once { try await map.minutes(to: trip.place.at, .bike, asWalk: true) } }
                if minutes != nil { lately.keep(hasLanes: hasLanes, from: from, now) }
            } else { minutes = try await again(left) { try await map.minutes(to: trip.place.at, trip.way, asWalk: false) } }
            lately.keep(minutes, to: trip.place, trip.way, from: from, now)
            return minutes
        } catch { if error is Enough { lately.hadEnough(now) }; return guess(trip) }
    }
    private func spot(_ trip: Trip, _ minutes: Int) -> Spot { Spot(name: trip.place.name, latitude: trip.place.at.latitude, longitude: trip.place.at.longitude, minutes: minutes, way: trip.way, site: trip.place.site, address: trip.place.address) }
    /// On the long side, so a limit still holds.
    private func guess(_ trip: Trip) -> Int { max(1, Int((Reach.roundabout * from.meters(to: trip.place.at) / trip.way.metersPerMinute).rounded(.up))) }

    /// Not a second time when the map has had enough, or there's no question left.
    private func again<T: Sendable>(_ left: Allowance, _ ask: @escaping @Sendable () async throws -> T) async throws -> T {
        try await twice(until: bounds.until, moment: moment, unless: { $0 is Enough || bounds.isOver() || !left.take() }) { try await once(ask) }
    }
    private func once<T: Sendable>(_ ask: @escaping @Sendable () async throws -> T) async throws -> T {
        let answer = await within(bounds.until - .now) { () async -> Result<T, any Error> in do { return .success(try await ask()) } catch { return .failure(error) } }
        return try (answer ?? .failure(CancellationError())).get()
    }
}

/// How many questions there are left to ask.
public final class Allowance: Sendable {
    private let left: Mutex<Int>
    public init(_ most: Int) { left = Mutex(max(0, most)) }
    var count: Int { left.withLock { $0 } }
    @discardableResult func take(_ n: Int = 1) -> Bool { left.withLock { guard $0 >= n else { return false }; $0 -= n; return true } }
    func end() { left.withLock { $0 = 0 } }
}

/// Asked once more after a moment if it didn't get through, unless the time for that is up by then, or another try wouldn't help.
public func twice<T: Sendable>(until: ContinuousClock.Instant, moment: Duration = .seconds(0.4), unless isFinal: (any Error) -> Bool, _ ask: () async throws -> T) async throws -> T {
    do { return try await ask() } catch {
        guard ContinuousClock.now + moment < until, !isFinal(error) else { throw error }
        try? await Task.sleep(for: moment)
        return try await ask()
    }
}

/// The same for somebody who mostly answers in a moment, and now and then takes many seconds over one question while the next one gets its answer at once. After `slow` it's asked a second time, and whichever answer comes first counts. It's never asked a third time.
public func twice<T: Sendable>(until: ContinuousClock.Instant, moment: Duration = .seconds(0.4), slow: Duration, unless isFinal: @escaping @Sendable (any Error) -> Bool, _ ask: @escaping @Sendable () async throws -> T) async throws -> T {
    let second = Allowance(1)
    return try await withThrowingTaskGroup(of: T?.self) { group in
        group.addTask { try await twice(until: until, moment: moment, unless: { isFinal($0) || !second.take() }, ask) }
        group.addTask { try await Task.sleep(for: slow); return ContinuousClock.now < until && second.take() ? try await ask() : nil }
        defer { group.cancelAll() }
        var trouble: any Error = CancellationError()
        while let one = await group.nextResult() {
            switch one {
            case .success(let answer?): return answer
            case .success(nil): continue
            case .failure(let error): trouble = error; if isFinal(error) { throw error }
            }
        }
        throw trouble
    }
}

/// The answer, or nil when time is up. Something slow is left to finish by itself: cancelling only asks, and not everything listens.
public func within<T: Sendable>(_ time: Duration, _ work: @escaping @Sendable () async -> T) async -> T? {
    await withCheckedContinuation { c in
        let once = Once<T>(c), clock = Task { try? await Task.sleep(for: time); once.give(nil) }
        Task { once.give(await work()); clock.cancel() }
    }
}
private final class Once<T: Sendable>: Sendable {
    private let waiting: Mutex<CheckedContinuation<T?, Never>?>
    init(_ c: CheckedContinuation<T?, Never>) { waiting = Mutex(c) }
    func give(_ answer: T?) { waiting.withLock { let c = $0; $0 = nil; return c }?.resume(returning: answer) }
}
