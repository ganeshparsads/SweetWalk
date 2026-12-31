import Foundation
import Synchronization

/// What places have said about themselves lately. It's only kept in memory, so closing the app forgets it. Whoever has to know more has the helper asked through this, so two looks share one answer and nothing is asked twice.
public final class Cards: Sendable {
    /// The helper reads a page once a week, so nobody misses anything by asking again after an hour.
    static let good = 3600.0
    /// After an ask that nobody answered there isn't another one for this long.
    static let rest = Duration.seconds(60)
    /// Each ask can cost the helper a live call, and there are only so many of those for everybody. So a look has four, with whatever was asked for it while they were still saying when: most need one, one is for the next places when few of the first are open or nobody has said yet, one for what was still being read, and one for what would do instead when none of them is.
    public static let asks = 4
    /// How long the helper gets to finish what it was still reading, from the moment it was asked. Asked again sooner it would say the same, and that was the second ask. After an answer that took this long, nobody waits for it a second time.
    public static let moment = Duration.seconds(3)
    /// Most answers are there in half a second. One that takes longer than this can take four, while the one about the next places comes at once. So those are asked about meanwhile.
    static let slow = Duration.seconds(1)

    private struct Kept {
        /// Nil for a place that was asked about, and what came back can't be read.
        var said: [String: (card: PlaceCard?, at: Date)] = [:]
        var coming: [String: Task<Void, Never>] = [:]
        /// The helper hadn't finished with these. From then on it's worth another ask.
        var unread: [String: ContinuousClock.Instant] = [:]
        var rests = ContinuousClock.now
        /// The restaurants that take orders, by the area and the day, and until when that's good.
        var sellers: [SellerAsk: (all: [Seller], until: Date)] = [:], asking: [SellerAsk: Task<Void, Never>] = [:], isQuiet = ContinuousClock.now
        /// What was said about it, if that isn't too long ago.
        func told(_ key: String, _ now: Date, _ long: Double) -> (card: PlaceCard?, at: Date)? { said[key].flatMap { abs(now.timeIntervalSince($0.at)) < long ? $0 : nil } }
    }
    private let kept = Mutex(Kept()), moment, rest, slow: Duration
    /// What was read before anybody knew that a place takes orders at Square didn't have its menu there. So that's asked for once more.
    private static func name(_ spot: Spot) -> String { spot.square.map { "\(spot.key) \($0)" } ?? spot.key }
    public convenience init() { self.init(moment: Cards.moment) }
    init(moment: Duration = Cards.moment, rest: Duration = Cards.rest, slow: Duration = Cards.slow) { self.moment = moment; self.rest = rest; self.slow = slow }

    /// What's known by now about these.
    func known(_ spots: [Spot], _ now: Date, for long: Double = good) -> [String: PlaceCard] {
        kept.withLock { kept in Dictionary(spots.compactMap { spot in (kept.told(Self.name(spot), now, long) ?? kept.told(spot.key, now, long))?.card.map { (spot.key, $0) } }) { a, _ in a } }
    }

    /// What's been said by now where somebody's about to go, and at what's beside that. Nobody hears about a park here either.
    /// If it's been a while since anybody heard from there, the helper is asked once, and the others go along with that. It's never asked about them alone.
    public func hear(from there: Outing, _ beside: [Outing], at now: Date, _ calendar: Calendar, within time: Duration, _ ask: @escaping @Sendable (CardAsk) async -> CardNews?) async -> [String: PlaceCard] {
        let all = ([there] + beside).filter { $0.hasDoor }.map(\.spot), first = all.filter { $0.key == there.spot.key }
        await read(Array(first.prefix(1)), and: all, Allowance(1), at: now, calendar.timeZone, until: .now + time, ask)
        return known(all, now)
    }
    /// Whether that would take any time: nobody has heard from there lately, and the helper is reading up on it or can be asked.
    public func isNews(from there: Outing, at now: Date) -> Bool {
        there.hasDoor && RunnerAsk.Trip.Place(toRead: there.spot) != nil && kept.withLock { $0.told(Self.name(there.spot), now, Self.good) == nil && ($0.coming[Self.name(there.spot)] != nil || .now >= $0.rests) }
    }
    /// What's known from there without asking anybody.
    public func lately(from there: Outing, at now: Date) -> [String: PlaceCard] { known([there.spot], now) }

    /// Which restaurants around here take orders through Square. Whoever looks waits this long for that and no longer. What comes later is there for the next look, and while nobody answers they aren't asked again for a minute.
    func sellers(_ about: SellerAsk, at now: Date, within time: Duration, _ ask: @escaping @Sendable (SellerAsk) async -> SellerNews?) async -> [Seller] {
        let coming = kept.withLock { kept -> Task<Void, Never>? in
            if let had = kept.sellers[about], now < had.until { return nil }
            if let coming = kept.asking[about] { return coming }
            guard ContinuousClock.now >= kept.isQuiet else { return nil }
            let task = Task { hear(await ask(about), about, now) }
            kept.asking[about] = task; return task
        }
        if let coming { _ = await within(time) { await coming.value } }
        return kept.withLock { kept in kept.sellers[about].flatMap { now < $0.until ? $0.all : nil } ?? [] }
    }
    private func hear(_ news: SellerNews?, _ about: SellerAsk, _ now: Date) {
        kept.withLock { kept in
            kept.asking[about] = nil
            guard let news else { kept.isQuiet = .now + rest; return }
            // What Square hadn't finished saying is only good for a moment.
            kept.sellers[about] = (news.all, now + (news.isMore ? 10 : Self.good))
        }
    }

    /// Has the first eight of these read that nobody knows about, and comes back once that's all there is to know, or when the time is up. An ask that has room for more takes the rest along, and then the `others`.
    /// It's asked once more about whatever was still being read, for as long as somebody's waiting. What comes too late is there for whoever looks next.
    /// `isEnough` says whether these are something to choose from. If not, the next eight are asked about right away, and that's as far as it goes. The same when the first answer takes its time.
    func read(_ spots: [Spot], and others: [Spot] = [], _ asks: Allowance, at now: Date, _ zone: TimeZone, for long: Double = good, until: ContinuousClock.Instant, unless isOver: @escaping @Sendable () -> Bool = { false }, isEnough: @Sendable () -> Bool = { true }, _ ask: @escaping @Sendable (CardAsk) async -> CardNews?) async {
        var seen = Set<String>()
        let (new, more) = kept.withLock { kept in
            func isNew(_ spot: Spot) -> Bool { RunnerAsk.Trip.Place(toRead: spot) != nil && kept.told(Self.name(spot), now, long) == nil && seen.insert(Self.name(spot)).inserted }
            return (spots.filter(isNew), others.filter(isNew))
        }
        var wanted = Array(new.prefix(PlaceCard.Most.places)), further = Array(new.dropFirst(PlaceCard.Most.places)), hasHeard = false
        while !isOver(), ContinuousClock.now < until {
            if hasHeard, !further.isEmpty, asks.count > 0, !isEnough() { wanted += further.prefix(PlaceCard.Most.places); further = [] }
            switch next(wanted, further + more, asks, now, zone, long, ask) {
            case .coming(let some):
                let most = until - .now, goesOn = !hasHeard && !further.isEmpty && asks.count > 0
                _ = await within(goesOn ? min(slow, most) : most) { for one in some { await one.value } }; hasHeard = true
            case .unread(let then): try? await Task.sleep(until: min(then, until), clock: .continuous)
            case .done: return
            }
        }
    }
    private enum Next { case coming([Task<Void, Never>]), unread(ContinuousClock.Instant), done }
    private func next(_ wanted: [Spot], _ rest: [Spot], _ asks: Allowance, _ now: Date, _ zone: TimeZone, _ long: Double, _ ask: @escaping @Sendable (CardAsk) async -> CardNews?) -> Next {
        kept.withLock { kept in
            let moment = ContinuousClock.now, left = wanted.filter { kept.told(Self.name($0), now, long) == nil }
            func isDue(_ spot: Spot) -> Bool { let name = Self.name(spot); return kept.told(name, now, long) == nil && kept.coming[name] == nil && kept.unread[name].map { $0 <= moment } ?? true }
            let due = left.filter(isDue)
            if !due.isEmpty, moment >= kept.rests, let new = CardAsk(due + rest.filter(isDue), day: PlaceCard.Day(of: now, zone)), asks.take() {
                let asked = Array((due + rest.filter(isDue)).prefix(new.places.count)), task = Task { let start = ContinuousClock.now; hear(await ask(new), new, asked, now, since: start) }
                for spot in asked { kept.coming[Self.name(spot)] = task }
            }
            let coming = left.compactMap { kept.coming[Self.name($0)] }
            guard coming.isEmpty else { return .coming(coming) }
            guard asks.count > 0, moment >= kept.rests, let then = left.compactMap({ kept.unread[Self.name($0)] }).min() else { return .done }
            return .unread(then)
        }
    }
    private func hear(_ news: CardNews?, _ ask: CardAsk, _ asked: [Spot], _ now: Date, since start: ContinuousClock.Instant) {
        kept.withLock { kept in
            for (i, spot) in asked.enumerated() {
                let name = Self.name(spot); kept.coming[name] = nil; kept.unread[name] = nil
                guard let news else { continue }
                if let card = news.cards(for: ask)[i] { kept.said[name] = (card.at(spot.at), now) } else if news.isMore { kept.unread[name] = start + moment } else { kept.said[name] = (nil, now) }
            }
            if news == nil { kept.rests = .now + rest }
        }
    }
}
