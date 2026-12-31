import Foundation

// The word that comes by itself, for whoever has asked for one. Everything about it is decided here, from their calendar, the clock and what the last look came to: what it says, when it comes, and when there's none.
// The app only carries that out, so a test can go through a year of days in a second.

/// One word about going out, set ahead for a moment when they're free. It isn't about a plan, so it has a switch of its own, and that's off until they turn it on.
public struct HeadsUp: Equatable, Sendable {
    public enum About: Equatable, Sendable {
        /// A walk that fits, with everything about it looked up shortly before.
        case walk(Outing, Gap, isDry: Bool)
        /// Only when they're free, and what the sign is for if anything was promised.
        case free(Gap, Want?)
        /// What the sign is for and no more, the way it is for whoever keeps their calendar to themselves.
        case want(Want)
        /// Not even that, because nobody has looked at that day yet.
        case day
    }
    public var at: Date, about: About
    /// The walk it's about, if it names one.
    public var walk: Outing? { if case .walk(let o, _, _) = about { o } else { nil } }
}

/// What's kept for that, on this phone and nowhere else. It goes with everything else it knows.
struct Unasked: Codable, Equatable, Sendable {
    /// About where they last looked from. It's as rough as what the weather service gets to hear.
    struct Area: Codable, Equatable, Sendable { var latitude, longitude: Double, on: Date }
    /// What the last look ahead came to. Without a walk there was nothing good for days.
    struct Found: Codable, Equatable, Sendable {
        var next: Next?
        var at: Date, isDry = false
    }
    var area: Area?, found: Found?
    /// When a word came or will come.
    var rings: [Date] = []
    /// When they last opened the app or answered one.
    var heard: Date?
    /// The days they've said "Not today" to.
    var rests: [String] = []
    /// When it last looked while the app was closed, and whether it had to stop before it was done.
    var looked: Date?, wasCut: Bool?
}

extension Stall {
    /// After this many that nobody answered it keeps quiet until they open the app.
    static let mostUnanswered = 4
    /// A place, its minutes and the weather are only named for this long after they were looked up.
    static let fresh: TimeInterval = 3 * 3600
    /// When they're free is only said for this long after their calendar was read.
    static let known: TimeInterval = 36 * 3600
    /// How long before leaving it says so, and how long before at the latest.
    static let ahead: TimeInterval = 1800, notice: TimeInterval = 600
    /// Whoever has just had the app open knows what's in it, so for this long there's nothing to say.
    static let hush: TimeInterval = 1800

    /// Whether it says anything about the next walk by itself. Only for whoever has asked for that. What a plan of theirs needs has nothing to do with it.
    public var tellsMe: Bool { get { saysNothing == false } set { saysNothing = !newValue } }
    /// Whether it's any use to look while it's closed: for a plan, because something can land on that, for the walks it plans for them, or for the word they've asked for.
    public var looksUnseen: Bool { !plans.isEmpty || rhythm != nil && mayHavePlanned ? saysNothing != true : tellsMe }

    // MARK: Where from

    /// Kept to about a kilometer, the way the weather service hears it. While the app is closed nobody tells it where the phone is, and it doesn't ask for that.
    public mutating func looked(from here: Dot, now: Date) {
        func rough(_ x: Double) -> Double { (x * 100).rounded() / 100 }
        remember { $0.area = .init(latitude: rough(here.latitude), longitude: rough(here.longitude), on: now) }
    }
    /// Where a look by itself starts from. After a week they could be anywhere, so then there's no such look.
    public func area(now: Date) -> Dot? { unasked?.area.flatMap { now.timeIntervalSince($0.on) <= 7 * 86400 ? Dot($0.latitude, $0.longitude) : nil } }
    private mutating func remember(_ change: (inout Unasked) -> Void) { var all = unasked ?? Unasked(); change(&all); unasked = all }

    // MARK: Looking ahead

    /// Nobody says anything about a day they've been out on or have said no to, nor about the ones up to a plan.
    func isOpen(_ day: Date, _ calendar: Calendar) -> Bool {
        let since: Date? = if case .walking(_, let since) = phase { since } else { nil }, out = ([since].compactMap(\.self) + plans.map(\.leave)).max()
        if let out, calendar.startOfDay(for: day) <= calendar.startOfDay(for: out) { return false }
        return unasked?.rests.contains(Self.key(day, calendar)) != true && !crate.contains { calendar.isDate($0.when, inSameDayAs: day) }
    }
    /// That day has had its word.
    private func hasRung(on day: Date, _ now: Date, _ calendar: Calendar) -> Bool { unasked?.rings.contains { $0 <= now && calendar.isDate($0, inSameDayAs: day) } ?? false }
    /// What a look by itself is about: the rest of today for as long as a word about it could still come, and otherwise the days after it.
    public func lookingAhead(now: Date, calendar: Calendar) -> Stall {
        var s = lookingAhead
        if isOpen(now, calendar), !hasRung(on: now, now, calendar) { s.ask = .minutes(rules.longestWalk, .laterToday) }
        return s
    }
    /// The walk they were told about, for as long as they could still say yes to it. Nothing else is looked for until then, or their yes would be to something that's gone.
    public func isWaiting(now: Date, calendar: Calendar) -> Bool { unasked?.found?.next.map { hasRung(on: $0.outing.leave, now, calendar) && $0.outing.leave + Self.notice > now } ?? false }
    /// The same draw for the whole day, so whoever looks comes to the same walk, whether the app is open or not.
    public func draw(on day: Date, calendar: Calendar) -> SplitMix {
        SplitMix(Self.key(day, calendar).utf8.reduce(quiet.secret) { ($0 ^ UInt64($1)) &* 0x100000001B3 })
    }
    /// What a look by itself came to. When nobody answered, whatever was known before still stands.
    /// `isRough` is for one that started from the area instead of from where they are.
    public mutating func found(_ next: Next?, by look: NextLook, isRough: Bool, now: Date, calendar: Calendar) {
        switch look.answer { case .silent, .unknown: return; default: break }
        var next = next; if isRough { next?.outing.isRough = true; for i in (next?.others ?? []).indices { next!.others[i].isRough = true } }
        let hours = next.flatMap { found in look.sky?.hours.filter { $0.start < found.outing.home && $0.end > found.outing.leave } } ?? []
        let isDry = !hours.isEmpty && hours.allSatisfy { ($0.rainPct ?? 100) <= Words.dry }
        remember { $0.found = .init(next: next, at: min(look.asked ?? now, now), isDry: isDry) }
        if let next { _ = promise(next, calendar: calendar) }
    }
    /// Whether a look by itself is any use: there's somebody to tell, nothing's planned, and the last one is too old to go by. For whoever has their walks planned it is while there's a day without one.
    /// `isWoken` is when our server has woken it for the coach, who may have something else in mind today. Then the last look is never too young, and everything else goes on being so.
    public func mayLookAhead(isWoken: Bool = false, now: Date, calendar: Calendar) -> Bool {
        if isPlannedFor(now: now) { return mayPlanAhead(now: now, calendar: calendar) }
        guard tellsMe, unanswered(now) < Self.mostUnanswered, !isWaiting(now: now, calendar: calendar) else { return false }
        switch phase { case .empty, .closed, .offer, .looking: break; case .going(let o), .paid(let o): if now < o.home { return false }; case .walking, .asking: return false }
        return plans.allSatisfy { now >= $0.home } && (isWoken || unasked?.found.map { now.timeIntervalSince($0.at) >= Self.fresh } ?? true)
    }
    /// The walk it found by itself, for as long as they can still make it.
    public func foundAhead(now: Date) -> Next? { unasked?.found?.next.flatMap { $0.outing.leave + Self.notice > now ? $0 : nil } }
    /// Whether their day has changed so that the walk it found doesn't fit in there any more.
    public func hasLostItsGap(in busy: [DateInterval], now: Date) -> Bool { foundAhead(now: now).map { !busy.areFree(from: $0.outing.leave, to: $0.outing.home) } ?? false }

    // MARK: When there's something to say

    /// Half an hour before they'd leave, or once the thing before it is over, and ten minutes before at the latest. Nil when none of that is in their hours.
    func moment(before leave: Date, busy: [DateInterval], now: Date, calendar: Calendar) -> Date? {
        guard let first = rules.first(on: leave, calendar), let last = rules.last(on: leave, calendar) else { return nil }
        let over = busy.filter { $0.start < leave }.map(\.end).max() ?? .distantPast, hushed = (unasked?.heard ?? .distantPast) + Self.hush
        let at = [leave - Self.ahead, over, first, now + 5, hushed].max()!
        return at <= leave - Self.notice && at < last ? at : nil
    }
    /// What there is to say in the coming week, at most one word a day. All of it is set ahead, because nobody can count on the app being woken.
    /// `busy` is their calendar as it is now, and nil when they keep it to themselves. Then it's one word about the next sign, and no more.
    public func headsUps(busy: [DateInterval]?, now: Date, calendar: Calendar) -> [HeadsUp] {
        // Whoever has their walks planned hears before each of those, and that's enough.
        guard tellsMe, !isPlannedFor(now: now) else { return [] }
        guard let busy else { return forTheSign(calendar).filter { $0.at > now } }
        let left = max(0, Self.mostUnanswered - unanswered(now)), today = calendar.startOfDay(for: now)
        var all: [HeadsUp] = []
        for n in 0...Planner.farthest where all.count < left {
            guard let day = calendar.date(byAdding: .day, value: n, to: today), isOpen(day, calendar), !hasRung(on: day, now, calendar) else { continue }
            if let one = headsUp(in: n, on: day, busy, now, calendar) { all.append(one) }
        }
        return all
    }
    /// Those that came since they last opened the app or answered one.
    func unanswered(_ now: Date) -> Int { unasked.map { kept in kept.rings.count { $0 <= now && $0 > kept.heard ?? .distantPast } } ?? 0 }
    private func headsUp(in days: Int, on day: Date, _ busy: [DateInterval], _ now: Date, _ calendar: Calendar) -> HeadsUp? {
        let found = unasked?.found
        // A look goes through the days in order, so those before the one it came to had nothing good. When there was none at all, that's true for as long as a forecast is.
        if let found, day < found.next.map({ calendar.startOfDay(for: $0.outing.leave) }) ?? found.at + 2 * 86400 { return nil }
        // Whoever has turned the coach off since, or has signed out, doesn't hear of it any more.
        if let found, let o = found.next.map({ next in var o = next.outing; if !isCoached { o.isCoached = nil }; return o }), calendar.isDate(o.leave, inSameDayAs: day), busy.areFree(from: o.leave, to: o.home), let at = moment(before: o.leave, busy: busy, now: now, calendar: calendar) {
            let gap = busy.gap(around: o.leave, calendar)
            return HeadsUp(at: at, about: isKnown(found, at: at, calendar) ? .walk(o, gap, isDry: found.isDry) : careful(gap, o.want, at, now))
        }
        let want = promisedFor == Self.key(day, calendar) ? self.next : nil
        guard let leave = likely(in: days, for: want, busy, now, calendar), let at = moment(before: leave, busy: busy, now: now, calendar: calendar) else { return nil }
        return HeadsUp(at: at, about: careful(busy.gap(around: leave, calendar), want, at, now))
    }
    /// Everything it would say is from a moment ago, and it's sure that somebody's there. On a holiday nobody can be.
    private func isKnown(_ found: Unasked.Found, at then: Date, _ calendar: Calendar) -> Bool {
        guard let o = found.next?.outing, o.hour != nil, then.timeIntervalSince(found.at) <= Self.fresh else { return false }
        // They've been somewhere else for two days, for all it knows.
        if o.isRough == true, found.at.timeIntervalSince(unasked?.area?.on ?? .distantPast) > 2 * 86400 { return false }
        guard o.hasDoor else { return true }
        return Holiday.on(o.arrive, calendar) == nil && (o.opening(calendar).map { $0 != .shut } ?? (o.showing?.opensTheDoor(o.arrive) == true))
    }
    private func careful(_ gap: Gap, _ want: Want?, _ at: Date, _ now: Date) -> HeadsUp.About {
        at.timeIntervalSince(now) <= Self.known ? .free(gap, want) : want.map(HeadsUp.About.want) ?? .day
    }
    /// When they'd leave on a day nobody has looked at yet: between their appointments, and as close to the best hour for it as those let them.
    private func likely(in days: Int, for want: Want?, _ busy: [DateInterval], _ now: Date, _ calendar: Calendar) -> Date? {
        let from = area(now: now); var rules = rules; if from == nil { rules.afterDark = true }
        let gaps = Planner.windows((days, .all), Planner.Around(sky: nil, busy: busy, at: from ?? Dot(0, 0), rules: rules, now: now, calendar: calendar))
        let times = gaps.flatMap { Array(stride(from: $0.lowerBound, through: $0.upperBound, by: 900)) }.filter { moment(before: $0, busy: busy, now: now, calendar: calendar) != nil }
        return times.min { far($0, for: want, orAtNoon: true, calendar) < far($1, for: want, orAtNoon: true, calendar) }
    }
    /// Without their calendar: at nine on the day of the next sign, or an hour before the habit it takes the place of, and in their hours either way.
    /// With a plan, or on the way, there's nothing to say about another one yet.
    private func forTheSign(_ calendar: Calendar) -> [HeadsUp] {
        switch phase { case .walking, .paid: return []; default: break }
        guard plans.isEmpty, let want = next, let day = signDay(calendar) else { return [] }
        let then = min(max((usualHours(for: want).first.map { max(9, $0 - 1) } ?? 9) * 60, rules.earliest), max(rules.latest - 60, rules.earliest))
        return calendar.date(bySettingHour: then / 60, minute: then % 60, second: 0, of: day).map { [HeadsUp(at: $0, about: .want(want))] } ?? []
    }
    private func signDay(_ calendar: Calendar) -> Date? {
        let parts = (promisedFor ?? "").split(separator: "-").compactMap { Int($0) }; guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    // MARK: What became of it

    /// These are set, and whatever was set before them isn't any more. Of those that came it keeps as many as it takes to know that nobody answers, however long ago that was. Where they were a week ago isn't kept.
    public mutating func willRing(_ all: [HeadsUp], now: Date) {
        let here = area(now: now); remember { $0.rings = $0.rings.filter { $0 <= now }.suffix(Self.mostUnanswered) + all.map(\.at); if here == nil { $0.area = nil } }
    }
    /// They've opened the app, or answered one.
    public mutating func isHeard(now: Date) { remember { $0.heard = now } }
    /// "Not today." Nobody asks why, and nothing is learned from it.
    public mutating func rest(on day: Date, calendar: Calendar) {
        let key = Self.key(day, calendar)
        remember { if !$0.rests.contains(key) { $0.rests = $0.rests.suffix(6) + [key] } }
        coachIsAnswered(day, calendar)
    }
    /// It has looked while the app was closed. `isCut` is when iOS gave it no more time.
    public mutating func lookedByItself(isCut: Bool, now: Date) { remember { $0.looked = now; $0.wasCut = isCut ? true : nil } }
    /// The last time it did, and whether it got to the end of it.
    public var lastLook: (at: Date, isCut: Bool)? { unasked.flatMap { kept in kept.looked.map { ($0, kept.wasCut == true) } } }

    // MARK: When to wake

    /// When the app would like to be woken next. iOS decides whether it is, and mostly it's later.
    /// Early in the morning, before their day begins. Once more two hours before a word that can't say much yet, so that it can. And with a plan every two hours, because something can land on that. Nil when there's nothing to look for.
    public func wakes(busy: [DateInterval]?, now: Date, calendar: Calendar) -> Date? {
        guard looksUnseen, let busy, !plans.isEmpty || unanswered(now) < Self.mostUnanswered else { return nil }
        let soon = now + 900, days = [now, calendar.date(byAdding: .day, value: 1, to: now)].compactMap(\.self)
        let mornings = days.compactMap { rules.first(on: $0, calendar)?.addingTimeInterval(-3600) }.filter { $0 > soon }
        if !plans.isEmpty { return plans.map { $0.leave - 3600 }.first { $0 > soon && $0 < now + 86400 }.map { min(now + 7200, $0) } ?? mornings.first }
        guard let next = headsUps(busy: busy, now: now, calendar: calendar).first, next.walk == nil, area(now: now) != nil else { return mornings.first }
        let before = next.at - 7200, isTried = (unasked?.found?.at ?? .distantPast) > next.at - Self.fresh
        let again = before > soon ? before : isTried || next.at < soon ? nil : soon
        return [again, mornings.first].compactMap(\.self).min()
    }
}
