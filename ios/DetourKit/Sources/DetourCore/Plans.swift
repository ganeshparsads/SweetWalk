import Foundation

// More than one walk at a time. One of them is up, the way it always was, and the others wait in `upcoming`, each with everything that's its own: its order or table, its event in their calendar, the weather over it.
// A yes to an order belongs to one walk and one price. So nothing is ever worked out for a walk with something of another's. Whatever has to be done for one that waits is done by the same steps as always, with that one put up for a moment. See `on`.

/// A walk that's planned and isn't the one that's up.
struct Upcoming: Codable, Equatable, Sendable {
    /// Going, or closed with what's in its way in `storm`.
    var phase: Stall.Phase, storm: Storm?, others: [Outing]?, ask: Ask?
    var run: Run?, former: Run?, noted: Noted?, settled: Date
    var plan: Outing? { if case .going(let o) = phase { o } else { storm?.plan } }
    /// The same, and also the one they're out for by now.
    var walk: Outing? { if case .walking(let o, _) = phase { o } else { plan } }
    /// When they're out for it, also while they are.
    var takes: DateInterval? { if case .walking(let o, let since) = phase { DateInterval(start: since, end: max(since, o.home)) } else { plan?.takes } }
}
/// Tells a yes to something new from an old plan that comes back. One does that whenever they've looked for something else and gone back, or have called it off and go after all.
public struct PlansSoFar: Equatable, Sendable {
    private var known: Set<Outing.ID>
    public init(_ s: Stall) { known = s.agreed }
    /// Whether there has been one since this was last asked.
    public mutating func hasNew(in s: Stall) -> Bool { let now = s.agreed; defer { known.formUnion(now) }; return !now.isSubset(of: known) }
}
extension Outing { var takes: DateInterval { DateInterval(start: leave, end: max(leave, home)) } }

/// A walk whose time went by. Nobody's asked why, and nothing is learned from it.
public struct Missed: Codable, Hashable, Identifiable, Sendable {
    public var id: Outing.ID, words, place, spot: String, minutes: Int, when: Date, with: String?
    init(_ o: Outing) { id = o.id; words = o.words; place = o.spot.name; spot = o.spot.key; minutes = o.minutes; when = o.leave; with = o.friend }
}

extension Stall {
    /// Every walk that's planned, the next one first.
    public var plans: [Outing] { ([plan] + upcoming.map(\.plan)).compactMap(\.self).sorted { $0.leave < $1.leave } }
    /// Whether today's board is about the one that's next. The start board has a card for that one, so there nothing else has to lead back to it.
    public var isNextUp: Bool { plan.map { $0.id == plans.first?.id } ?? false }
    /// Every walk they've said yes to that isn't over, whether it's up, put aside for a moment, or the one they're out on.
    public var agreed: Set<Outing.ID> { Set(([asUpcoming] + upcoming).compactMap { $0.walk?.id }) }
    /// One of them, as it is by now.
    public func planned(_ id: Outing.ID?) -> Outing? { plans.first { $0.id == id } }
    /// How the order or the table for a walk stands. Never that of another.
    public func run(for id: Outing.ID) -> Run? { run?.id == id ? run : upcoming.lazy.compactMap(\.run).first { $0.id == id } }

    // MARK: One of those that wait

    /// All there is to know about a walk, as if it was the one that's up. Nil when it isn't planned any more.
    public func about(_ id: Outing.ID) -> Stall? {
        if plan?.id == id || current?.id == id { return self }
        guard let i = upcoming.firstIndex(where: { $0.plan?.id == id }) else { return nil }
        var s = self; let it = s.upcoming.remove(at: i)
        // What's up waits meanwhile, so it's still known when they're out for it.
        s.upcoming.append(s.asUpcoming); s.putUp(it); return s
    }
    private var asUpcoming: Upcoming { Upcoming(phase: phase, storm: storm, others: alternatives, ask: ask, run: run, former: former, noted: noted, settled: settledAt) }
    /// A step for one of them, whichever is up. What's up stays that, with everything that's its own. Nil when it isn't planned any more.
    @discardableResult public mutating func on<T>(_ id: Outing.ID, _ step: (inout Stall) -> T) -> T? {
        if plan?.id == id || current?.id == id { return step(&self) }
        guard var s = about(id) else { return nil }
        let was = self, said = step(&s), it = s.asUpcoming
        s.upcoming.removeLast(); if it.plan == nil { s.letGo(of: it) } else { s.wait(it) }
        s.putBack(was); self = s; return said
    }
    /// The same step for each of them.
    public mutating func each(_ step: (inout Stall) -> Void) { let all = upcoming.compactMap(\.plan?.id); step(&self); for id in all { on(id, step) } }
    mutating func wait(_ it: Upcoming) { upcoming = (upcoming + [it]).sorted { ($0.plan?.leave ?? .distantFuture) < ($1.plan?.leave ?? .distantFuture) } }

    /// When they're out for the walks they've planned, and for the one they're on. Everything they look for keeps clear of that, the way it does of whatever else they have on.
    /// One that's to give way to what they're looking for is in the way of nothing.
    func outFor(besides ids: Set<Outing.ID> = []) -> [DateInterval] { ([asUpcoming] + upcoming).filter { one in one.walk.map { !ids.contains($0.id) && $0.id != replacing } ?? true }.compactMap(\.takes) }

    // MARK: Which one is up

    /// The plan that's up waits beside the others, so there's room for something else.
    mutating func putAside() {
        guard let plan else { return }
        // What's in their calendar about a walk before that one isn't this one's.
        if noted?.plan != plan.id { letGo(of: noted); noted = nil }
        wait(asUpcoming); run = nil; former = nil; noted = nil; storm = nil; alternatives = nil; phase = .closed(.finished)
    }
    /// With nothing else up it's the walk that's next, by itself.
    mutating func rise(now: Date) {
        guard phase == .empty || phase == .closed(.finished), !upcoming.isEmpty else { return }
        letTimeGo(now: now); if let next = upcoming.first { upcoming.removeFirst(); letGo(of: asUpcoming); putUp(next, now: now) }
    }
    /// Puts up one that waits, because they've tapped it or a word about it. Out on a walk, that one stays up. False when it isn't planned any more.
    @discardableResult public mutating func show(_ id: Outing.ID, now: Date) -> Bool {
        if plan?.id == id { return true }
        switch phase { case .walking, .paid, .asking: return false; default: break }
        guard let i = upcoming.firstIndex(where: { $0.plan?.id == id }) else { return false }
        let it = upcoming.remove(at: i); if plan == nil { callOff() }
        putAside(); letGo(of: asUpcoming); putUp(it, now: now); return true
    }

    // MARK: Two at the same time

    /// The other walks they'd still be out for, door to door. Back by the minute the next one starts is no clash.
    public func clashes(with o: Outing, now: Date) -> [Outing] { let o = o.asOf(now); return plans.filter { $0.id != o.id && $0.id != replacing && ![$0.takes].during(o.leave, o.home).isEmpty } }
    /// Two walks that have come to be at the same time without a yes that said so: a shop or a friend has moved one of them. The sooner one first.
    public func overlap(now: Date) -> (Outing, Outing)? { let all = plans; return all.lazy.compactMap { one in clashes(with: one, now: now).first { $0.leave >= one.leave }.map { (one, $0) } }.first }
    /// Nobody is at two walks at once. So a yes to one that's at the same time as others only counts when it names each of them, and then those are off.
    private func isRoom(for o: Outing, insteadOf ids: Set<Outing.ID>, now: Date) -> Bool { clashes(with: o, now: now).allSatisfy { ids.contains($0.id) } }
    mutating func makesRoom(for o: Outing, insteadOf ids: Set<Outing.ID>, now: Date) -> Bool {
        guard isRoom(for: o, insteadOf: ids, now: now) else { return false }
        for one in clashes(with: o, now: now) { drop(one.id, now: now) }; return true
    }

    // MARK: The end of one

    /// One of them is off, and none of the others. Its order or table is called off, and its event comes out of their calendar.
    public mutating func drop(_ id: Outing.ID, now: Date) {
        if plan?.id == id { callOff(); settle(.closed(.finished), now); rise(now: now) }
        guard let i = upcoming.firstIndex(where: { $0.plan?.id == id }) else { return }
        var it = upcoming.remove(at: i); it.run?.isOff = true; letGo(of: it)
    }
    /// What still has to be done about something that's gone: the helper hears that it's off, and our event about it comes out.
    private mutating func letGo(of it: Upcoming) { letGo(of: it.former); letGo(of: it.run); letGo(of: it.noted) }
    mutating func letGo(of run: Run?) {
        guard let run, run.isToBeStopped, loose != run.id, !alsoLoose.contains(run.id) else { return }
        if loose == nil { loose = run.id } else { alsoLoose.append(run.id) }
    }
    mutating func letGo(of noted: Noted?) { if let noted, noted.name != nil, !(takeOut ?? []).contains(noted) { takeOut = (takeOut ?? []) + [noted] } }
    /// Those whose time has gone while they waited. Nothing's ordered for them any more.
    mutating func letTimeGo(now: Date) {
        let left = (takeOut ?? []).filter { !isOver($0, now) }; takeOut = left.isEmpty ? nil : left
        for o in upcoming.compactMap(\.plan) where o.home <= now { drop(o.id, now: now); miss(o) }
    }
    /// It's written down as what it was. After a few months it isn't of any use to anybody. One that was only planned for them isn't: they never said they'd go.
    mutating func miss(_ o: Outing) { guard o.isPlanned != true else { return }; missed = missed.filter { $0.id != o.id }.suffix(59) + [Missed(o)] }
    /// They'd rather not see it any more.
    public mutating func takeOut(missed id: Outing.ID) { missed.removeAll { $0.id == id } }
}

extension Words {
    /// What's said about one walk while the app is closed.
    public struct Reminder: Equatable, Sendable { public var note: Note, at: Date }
    /// For each of the walks that are next: a word shortly before it's time to leave, unless something's in the way of it, and a quiet one well before that if the weather may be.
    public func reminders(_ s: Stall, atMost most: Int, now: Date) -> [(nudge: Reminder?, warning: Reminder?)] {
        s.plans.prefix(most).compactMap { s.about($0.id) }.map { one in
            var nudge: Reminder?, warning = warning(one, now: now).map { Reminder(note: $0.note, at: $0.at) }
            if case .going(let o) = one.phase { nudge = Reminder(note: self.nudge(o, now: now), at: o.leave - 600) }
            // A tap on it puts that walk up.
            nudge?.note.about = one.plan?.id; warning?.note.about = one.plan?.id; return (nudge, warning)
        }
    }
}
extension RunnerAsk {
    /// The walk it's about.
    public var about: UUID? { switch self { case .go(let trip): trip.trip; case .news(let id), .off(let id), .stop(let id), .pay(let id): id; default: nil } }
}
