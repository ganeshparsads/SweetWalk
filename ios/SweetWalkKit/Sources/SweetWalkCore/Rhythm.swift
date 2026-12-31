import Foundation

// Walks that are planned for them. They say once how often, and when never, and from then on the look that goes by itself (`HeadsUp.swift`, `Next.swift`) fills the days ahead.
// It's the same look as ever: one forecast, one question to the map for each thing and one to the helper, however many days it's for. What comes of it is a plan like any other and waits in `upcoming`, so its reminder, its weather, its door, its table and its event in their calendar are looked after where that's always done.
// Planning asks for nothing and buys nothing. A table, a spot or an order still takes a yes of theirs, see `ForTheWeek`.

/// How often they'd like to be out, and when never. Said once, and changed whenever they like.
public struct Rhythm: Codable, Hashable, Sendable {
    /// How many walks in seven days. Nil is one every day, and then only the next one is planned.
    public var times: Int?
    /// Days of the week it never is, by the numbers a calendar gives them: Sunday is 1.
    public private(set) var never: Set<Int>
    /// Parts of the day it never is.
    public private(set) var notAt: Set<PartOfDay>
    public static let choices = 1...6
    public init(times: Int? = 3, never: Set<Int> = [], notAt: Set<PartOfDay> = []) { self.times = times.map { min(max($0, Self.choices.lowerBound), Self.choices.upperBound) }; self.never = never; self.notAt = notAt }

    /// The same on one slider. All the way over is every day.
    public static let scale = Scale(1...7)
    public var inAWeek: Int { get { times ?? Self.scale.all.upperBound } set { times = newValue > Self.choices.upperBound ? nil : max(newValue, Self.choices.lowerBound) } }
    public static func often(_ inAWeek: Int) -> String { inAWeek > choices.upperBound ? say("Every day") : inAWeek <= 1 ? say("Once a week") : say("\(inAWeek) times a week") }
    /// "3", or "3 times".
    public static func number(in typed: String) -> Int? { typed.split { !$0.isNumber }.first.map { Int($0) ?? scale.all.upperBound } }

    /// The days of the week it can be on, and the parts of the day. One of each always stays, because otherwise there'd be nothing to plan.
    public mutating func may(_ on: Bool, on weekday: Int) { if on { never.remove(weekday) } else if never.count < 6 { never.insert(weekday) } }
    public mutating func may(_ on: Bool, at part: PartOfDay, of theirs: Set<PartOfDay>) { if on { notAt.remove(part) } else if !theirs.subtracting(notAt).subtracting([part]).isEmpty { notAt.insert(part) } }
    func allows(_ then: Date, _ calendar: Calendar) -> Bool { allows(day: then, calendar) && !notAt.contains(.of(then, calendar)) }
    func allows(day: Date, _ calendar: Calendar) -> Bool { !never.contains(calendar.component(.weekday, from: day)) }
    /// How far apart they'd be if they were spread over a week.
    var apart: Int { times.map { 7 / $0 } ?? 1 }
}

/// What has been planned for them, and what became of it. It stays on this phone.
struct LineUp: Codable, Equatable, Sendable {
    /// A day it has planned something for. That day has had its walk, whatever they did with it, so nothing takes its place and nobody hears about it again.
    struct Day: Codable, Equatable, Sendable {
        var day: String, walk: Outing.ID
        /// The walk they've taken off that day, for as long as it can be put back.
        var off: Outing?
        /// What else there was that day.
        var others: [Outing]?
    }
    var days: [Day] = []
    var changes: [Change] = []
    /// When it last looked for walks.
    var looked: Date?
}

/// A walk of theirs that didn't fit any more, and what there is in its place.
public struct Change: Codable, Equatable, Identifiable, Sendable {
    public enum Why: Codable, Equatable, Sendable { case sky(Sky.Reason), shut, busy }
    public var id: Outing.ID
    public var words, place: String, when: Date, why: Why
    /// Nil while there's nothing in its place.
    public var now: Outing.ID?
}

extension Stall {
    // MARK: Who it plans for

    /// Whether nothing is left to pay for it. In a copy of the app that sells nothing that's so for everybody, see `Plus.swift`. Who it's for at all is `mayHavePlanned`.
    public func hasPlus(now: Date) -> Bool { sells != true || plus?.isIn(now: now) == true }
    /// Whether walks are planned for them. Without that everything is as it is for anybody.
    /// Taking back the yes or signing out stops it the way the end of a paid plan does: what's planned stays, nothing new comes, and how often is kept for later.
    public func isPlannedFor(now: Date) -> Bool { rhythm != nil && mayHavePlanned && hasPlus(now: now) }
    /// The walks it has planned for them that are still ahead, the next one first.
    public var lined: [Outing] { plans.filter { $0.isPlanned == true } }

    /// They've said how often. What's planned already stays as far as it fits, and the rest goes. Whatever is ordered, held or asked for there is theirs and stays.
    public mutating func setRhythm(_ new: Rhythm, now: Date, calendar: Calendar) {
        guard new != rhythm else { return }
        rhythm = new; let mine = lined.filter { !isBound($0) }, most = new.times ?? 1
        for (n, o) in mine.enumerated() where n >= most || !new.allows(o.leave, calendar) { drop(o.id, now: now) }
        // A day they've taken off stays off. The others are open again.
        var all = lineUp ?? LineUp(); let ahead = Set(lined.map(\.id)); all.days.removeAll { !ahead.contains($0.walk) && $0.off == nil }; all.looked = nil; all.changes = []; lineUp = all
    }
    /// Nothing is planned for them any more, and what was goes. What's arranged stays, because letting go of that is another question.
    public mutating func stopPlanning(now: Date) {
        for o in lined where !isBound(o) { drop(o.id, now: now) }
        rhythm = nil; lineUp = nil
    }
    /// Something is ordered, held or asked for there, so it's more than an idea of ours.
    private func isBound(_ o: Outing) -> Bool { about(o.id)?.isArranged(o) ?? false }

    // MARK: Which days

    /// The days that have a walk, had one, or have been said no to, up to a week back. Any walk counts, whoever thought of it.
    private func full(_ now: Date, _ calendar: Calendar) -> Set<Date> {
        let from = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) ?? now
        var all = Set((plans.map(\.leave) + crate.map(\.when)).map { calendar.startOfDay(for: $0) })
        if case .walking(_, let since) = phase { all.insert(calendar.startOfDay(for: since)) }
        for day in (lineUp?.days ?? []).map(\.day) + (unasked?.rests ?? []) { if let day = Self.day(day, calendar) { all.insert(day) } }
        return all.filter { $0 >= from }
    }
    static func day(_ key: String, _ calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }; guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
    /// The next day to plan something for, out of those with something good. Nil once there's enough.
    /// Every day: the first one that's open, and once that has its walk nothing after it. So many times a week: the day that's farthest from the others, and never more than that in any seven days.
    private func dayToFill(of good: Set<Int>, _ rhythm: Rhythm, besides chosen: Set<Int> = [], now: Date, _ calendar: Calendar) -> Int? {
        let today = calendar.startOfDay(for: now), full = full(now, calendar)
        func date(_ n: Int) -> Date { calendar.date(byAdding: .day, value: n, to: today) ?? today }
        let taken = Set((-6...Planner.farthest).filter { full.contains(date($0)) }).union(chosen)
        guard let times = rhythm.times else {
            let isAhead = Set(plans.map { calendar.startOfDay(for: $0.leave) })
            for n in 0...Planner.farthest where rhythm.allows(day: date(n), calendar) {
                if isAhead.contains(date(n)) || chosen.contains(n) { return nil }
                if good.contains(n), !taken.contains(n) { return n }
            }
            return nil
        }
        func isRoom(_ n: Int) -> Bool { ((n - 6)...n).allSatisfy { first in taken.count { (first...(first + 6)).contains($0) } < times } }
        func far(_ n: Int) -> Int { taken.map { abs($0 - n) }.min() ?? 7 }
        // The last day anybody can see waits when it's too close to another one. Tomorrow there's a day after it to choose from.
        let open = good.filter { !taken.contains($0) && rhythm.allows(day: date($0), calendar) && isRoom($0) && ($0 < Planner.farthest || far($0) >= rhythm.apart) }
        return open.max { (far($0), -$0) < (far($1), -$1) }
    }
    /// Whether there's still a day that could have a walk, whatever is good on it.
    private func hasOpenDay(now: Date, _ calendar: Calendar) -> Bool { rhythm.flatMap { dayToFill(of: Set(0...Planner.farthest), $0, now: now, calendar) } != nil }

    // MARK: The look

    /// Whether a look for them is any use now. It doesn't look more often than any other one that goes by itself.
    func mayPlanAhead(now: Date, calendar: Calendar) -> Bool {
        if case .walking = phase { return false }
        return isPlannedFor(now: now) && (lineUp?.looked.map { now.timeIntervalSince($0) >= Self.fresh } ?? true) && hasOpenDay(now: now, calendar)
    }
    /// The same person, looking for the days ahead with nobody along, because nobody has asked a friend yet. The parts of the day they've ruled out aren't theirs to be out in.
    var planningAhead: Stall {
        var s = lookingAhead; if s.isWithFriend { s.go(withFriend: false) }
        s.rules.parts.subtract(rhythm?.notAt ?? []); return s
    }
    /// Fills the days that are open with the best of what a look came back with, and says which walks are new. It learns nothing from that, because they haven't said anything yet.
    /// `isRough` is for a look that started from about where they were.
    @discardableResult public mutating func fillDays(from look: NextLook, isRough: Bool = false, now: Date, calendar: Calendar) -> [Outing] {
        guard let rhythm, isPlannedFor(now: now), let days = look.days else { return [] }
        var all = lineUp ?? LineUp(); all.looked = now; tidy(&all, now, calendar); lineUp = all
        var random = look.random, new: [Outing] = []
        func mine(_ o: Outing) -> Outing { var o = o; o.isPlanned = true; o.isUntaught = true; if isRough { o.isRough = true }; return o }
        // One place is better than none at all. With two there's never the same one twice in a row.
        let good = days.map { day in day.filter { [offLimits] o in o.company == nil && o.want.kind != .person && rhythm.allows(o.leave, calendar) && !offLimits.contains(o.spot.key) } }, isOnlyOne = Set(good.joined().map(\.spot.key)).count < 2
        var open = Dictionary(uniqueKeysWithValues: good.enumerated().map { ($0.offset, $0.element) }), isDone = false
        // First which days, and then what for, in the order they come: each of them minds the one before it. A day with nothing else than the place next to it gives way to another one.
        while !isDone {
            var chosen: Set<Int> = []; isDone = true
            while let n = dayToFill(of: Set(open.filter { !$0.value.isEmpty }.keys).subtracting(chosen), rhythm, besides: chosen, now: now, calendar) { chosen.insert(n) }
            for n in chosen.sorted() {
                let day = open.removeValue(forKey: n)!, beside = around(day[0].leave), some = isOnlyOne ? day : day.filter { !beside.places.contains($0.spot.key) }
                guard !some.isEmpty, let next = best(of: some, after: beside.last, calendar, using: &random) else { isDone = false; continue }
                let walk = mine(next.outing), key = Self.key(walk.leave, calendar); line(walk, beside: next.others.map(mine), now: now); new.append(walk)
                lineUp!.days.removeAll { $0.day == key }; lineUp!.days.append(.init(day: key, walk: walk.id))
                // What was planned there before, and didn't fit, has this in its place.
                for i in lineUp!.changes.indices where lineUp!.changes[i].now == nil && calendar.isDate(lineUp!.changes[i].when, inSameDayAs: walk.leave) { lineUp!.changes[i].now = walk.id }
            }
        }
        // Which places are next to it is only known now, and what there was beside it can be just those. Then something from elsewhere goes with it, so there's always one to swap it for.
        for o in new where swaps(for: o.id, now: now).isEmpty {
            let beside = around(besides: o), n = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: o.leave)).day ?? 0
            let rest = good[n].filter { $0.spot.key != o.spot.key && !beside.contains($0.spot.key) }
            if !rest.isEmpty, let other = best(of: rest, after: o.want.id, calendar, using: &random)?.outing { on(o.id) { $0.alternatives = ($0.alternatives ?? []) + [mine(other)] } }
        }
        rise(now: now); return new
    }
    /// Where they are right before and right after a time, by their walks, and what the last one was for.
    private func around(_ then: Date) -> (places: Set<String>, last: UUID?) {
        let was = plans.last { $0.leave < then }, been = crate.filter { $0.when < then }.max { $0.when < $1.when }, after = plans.first { $0.leave > then }
        return (Set([was?.spot.key ?? been?.spot?.key, after?.spot.key].compactMap(\.self)), was?.want.id)
    }
    /// The best of a day, by the same rules as the walk for tomorrow. Something that isn't planned for any other day comes first, so a week isn't dumplings and dumplings.
    private func best(of day: [Outing], after last: UUID?, _ calendar: Calendar, using random: inout SplitMix) -> Next? {
        let planned = lined, new = day.filter { o in !planned.contains { $0.want.isSameThing(as: o.want) } }, elsewhere = new.filter { o in !planned.contains { $0.spot.key == o.spot.key } }
        let lead = [elsewhere, new].first { !$0.isEmpty } ?? day
        return daily.choice(from: lead, beside: day, besides: last, orAtNoon: true, calendar, using: &random)
    }
    private mutating func line(_ o: Outing, beside others: [Outing], now: Date) {
        wait(Upcoming(phase: .going(o), storm: nil, others: others.isEmpty ? nil : others, ask: planningAhead.ask, run: nil, former: nil, noted: nil, settled: now))
    }
    /// What's a week old says nothing about the days ahead any more.
    private func tidy(_ all: inout LineUp, _ now: Date, _ calendar: Calendar) {
        let today = calendar.startOfDay(for: now), before = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        all.days.removeAll { Self.day($0.day, calendar).map { $0 < before } ?? true }; all.changes.removeAll { $0.when < today }
        for i in all.days.indices where all.days[i].off.map({ $0.leave - Self.notice <= now }) == true { all.days[i].off = nil; all.days[i].others = nil }
    }

    /// When there's a word about walks that were just planned while the app is shut: at once, but never outside the hours they gave. Nil for whoever wants to hear nothing.
    public func tellsPlanned(now: Date, calendar: Calendar) -> Date? {
        guard saysNothing != true, let first = rules.first(on: now, calendar), let last = rules.last(on: now, calendar) else { return nil }
        return now < first ? first : now < last ? now + 1 : nil
    }

    // MARK: Another one, or none that day

    /// What else that walk could be: at a time that's still ahead, when nothing else of theirs is on, and not where they are right before or after.
    public func swaps(for id: Outing.ID, now: Date) -> [Outing] {
        guard let o = planned(id), o.isPlanned == true, let one = about(id), case .going = one.phase, !one.isArranged(o) else { return [] }
        let rest = one.alternatives ?? [], beside = around(besides: o), free = rest.filter { $0.leave - Self.notice > now && clashes(with: $0, now: now).allSatisfy { $0.id == id } }
        return free.filter { !beside.contains($0.spot.key) }
    }
    private func around(besides o: Outing) -> Set<String> { var s = self; s.waiting = s.upcoming.filter { $0.plan?.id != o.id }; if s.plan?.id == o.id { s.phase = .empty; s.storm = nil }; return s.around(o.leave).places }
    /// "Another one." One tap, and the next one there was for that day takes its place. What was there goes to the end of the row, so whoever goes on tapping comes back to it.
    /// It says nothing about them, because all they've done is look.
    @discardableResult public mutating func swap(_ id: Outing.ID, now: Date) -> Outing? {
        guard let was = planned(id), let next = swaps(for: id, now: now).first, let one = about(id) else { return nil }
        put(next, for: was, beside: (one.alternatives ?? []).filter { $0.id != next.id } + [was], now: now); return next
    }
    /// One in the place of another. Whatever was looked up, asked or written down for the first one goes the way it does for any walk that's off.
    private mutating func put(_ next: Outing, for was: Outing, beside others: [Outing], now: Date) {
        let wasUp = plan?.id == was.id; drop(was.id, now: now); line(next, beside: others, now: now)
        if let i = lineUp?.days.firstIndex(where: { $0.walk == was.id }) { lineUp!.days[i].walk = next.id }
        if let i = lineUp?.changes.firstIndex(where: { $0.now == was.id }) { lineUp!.changes[i].now = next.id }
        if wasUp { show(next.id, now: now) } else { rise(now: now) }
    }
    /// "Not that day." It's off, that day stays theirs, and nothing is made of it. False when something is arranged there, because that has a board of its own.
    @discardableResult public mutating func skip(_ id: Outing.ID, now: Date) -> Bool {
        guard let o = planned(id), o.isPlanned == true, !isBound(o) else { return false }
        let others = about(id)?.alternatives; drop(id, now: now)
        if let i = lineUp?.days.firstIndex(where: { $0.walk == id }) { lineUp!.days[i].off = o; lineUp!.days[i].others = others }
        lineUp?.changes.removeAll { $0.now == id }; return true
    }
    /// The days they've taken off that could still have their walk back.
    public func skipped(now: Date) -> [Outing] { (lineUp?.days ?? []).compactMap(\.off).filter { $0.leave - Self.notice > now && clashes(with: $0, now: now).isEmpty }.sorted { $0.leave < $1.leave } }
    /// After all.
    public mutating func putBack(_ id: Outing.ID, now: Date) {
        guard let o = skipped(now: now).first(where: { $0.id == id }), let i = lineUp?.days.firstIndex(where: { $0.walk == id }) else { return }
        let others = lineUp!.days[i].others ?? []; lineUp!.days[i].off = nil; lineUp!.days[i].others = nil; line(o, beside: others, now: now); rise(now: now)
    }

    // MARK: When one doesn't fit any more

    /// What's in the way of a walk that was planned for them, if nobody has to be asked about it: they never said yes to it themselves, nothing is arranged there, and they aren't at the door.
    public func isTheirsToReplace(_ id: Outing.ID) -> Bool {
        guard let one = about(id), let storm = one.storm, let was = storm.plan else { return false }
        return was.isPlanned == true && !storm.isLeaving && !one.isArranged(was)
    }
    /// Something is in its way, so there's another one in its place: the same at a better time that day, or what else there was. With neither, the day is open again and the next look fills it. Call it after `check`. What has changed is written down, because the board says so.
    @discardableResult public mutating func replace(_ id: Outing.ID, now: Date, calendar: Calendar) -> Change? {
        guard isTheirsToReplace(id), let one = about(id), let storm = one.storm, let was = storm.plan else { return nil }
        let why: Change.Why = storm.reasons.first.map(Change.Why.sky) ?? (storm.clash == nil ? .shut : .busy)
        func fits(_ o: Outing) -> Bool { !o.hasNoTimes(calendar) && o.leave - Self.notice > now && calendar.isDate(o.leave, inSameDayAs: was.leave) && (rhythm?.allows(o.leave, calendar) ?? true) && clashes(with: o, now: now).allSatisfy { $0.id == id } }
        let beside = around(besides: was), others = (storm.others ?? []).filter { fits($0) && !beside.contains($0.spot.key) }
        var change = Change(id: UUID(), words: was.want.words, place: was.spot.name, when: was.leave, why: why)
        if let later = one.later, fits(later) {
            var moved = later; moved.id = was.id; moved.tips = was.tips; moved.isRough = was.isRough; moved.isPlanned = true; moved.isUntaught = true
            on(id) { $0.settle(.going(moved), now); $0.alternatives = others.isEmpty ? nil : others }; change.now = id
        } else if let other = others.first {
            var next = other; next.isPlanned = true; next.isUntaught = true; put(next, for: was, beside: Array(others.dropFirst()), now: now); change.now = next.id
        } else {
            drop(id, now: now); lineUp?.days.removeAll { $0.walk == id }; lineUp?.looked = nil
        }
        var all = lineUp ?? LineUp(); all.changes = (all.changes.filter { $0.now != change.now || $0.now == nil } + [change]).suffix(7); lineUp = all
        return change
    }
    /// Somewhere they'd rather not be sent. What was planned there is off, and another one takes that day.
    mutating func letGoOfPlanned(at place: String, now: Date) {
        for o in lined where o.spot.key == place && !isBound(o) { drop(o.id, now: now); lineUp?.days.removeAll { $0.walk == o.id }; lineUp?.looked = nil }
        for i in (lineUp?.days ?? []).indices { if lineUp!.days[i].off?.spot.key == place { lineUp!.days[i].off = nil; lineUp!.days[i].others = nil }; lineUp!.days[i].others?.removeAll { $0.spot.key == place } }
    }
    /// What has changed about the days ahead since it was planned, today first.
    public func changes(now: Date, calendar: Calendar) -> [Change] { (lineUp?.changes ?? []).filter { one in one.when >= calendar.startOfDay(for: now) && (one.now == nil || planned(one.now) != nil) }.sorted { $0.when < $1.when } }
    /// The one that a walk is there instead of.
    public func change(for id: Outing.ID, now: Date, calendar: Calendar) -> Change? { changes(now: now, calendar: calendar).last { $0.now == id } }
}

// MARK: - One yes for a week

/// Everything there is to hold or order ahead for the walks that are planned, as it stands on one board. A yes to that is a yes to each of these, for just that thing, at that time and at that price, and to nothing else.
public struct ForTheWeek: Equatable, Sendable {
    public struct Item: Equatable, Identifiable, Sendable { public var walk: Outing, deal: Deal; public var id: UUID { deal.trip } }
    public var items: [Item]
    public init(items: [Item]) { self.items = items }
    public var cents: Int { items.map(\.deal.cents).reduce(0, +) }
}
extension Stall {
    /// How far a table may be from when they'd be there. Any other time changes the walk, and that has a board of its own.
    static let near: TimeInterval = 1800
    /// A table or a spot can be held for any of them. An order only for a walk that a yes still reaches, because nothing is let through after twelve hours.
    public func forTheWeek(now: Date) -> ForTheWeek? {
        let items = plans.compactMap { o -> ForTheWeek.Item? in
            guard let one = about(o.id), case .going = one.phase else { return nil }
            func held(_ open: Openings) -> Deal? {
                let seat = one.seat(for: o), starts = open.times.min { abs($0.timeIntervalSince(seat.starts)) < abs($1.timeIntervalSince(seat.starts)) }
                return starts.flatMap { abs($0.timeIntervalSince(seat.starts)) <= Self.near ? open.deal(at: $0, for: seat.party) : nil }
            }
            let deal: Deal? = switch one.ahead(now: now) { case .ready(let deal, _): deal; case .hold(let open): held(open); default: nil }
            return deal.map { .init(walk: o, deal: $0) }
        }
        return items.isEmpty ? nil : ForTheWeek(items: items)
    }
    /// They've said yes to what was on that board. Each one gets a yes of its own, signed for just that, so the rules check every one of them the way they check any other. What has changed since the board went up isn't signed, and neither is anything that wasn't on it. Says which went through.
    @discardableResult public mutating func agree(to shown: ForTheWeek, pens: any Pens, now: Date) -> [ForTheWeek.Item] {
        shown.items.filter { item in
            on(item.id) { one in
                switch item.deal.what {
                case .order: one.haveItReady(item.deal, pens: pens, now: now); return one.run?.isWanted == true && one.run?.yes?.deal == item.deal
                case .book: one.hold(item.deal, pens: pens, now: now); return one.run?.seat?.deal == item.deal
                }
            } ?? false
        }
    }
}

extension Words {
    /// How often that is.
    public func often(_ rhythm: Rhythm) -> String { rhythm.times.map { $0 == 1 ? say("1 walk a week") : say("\($0) walks a week") } ?? say("A walk every day") }
    /// The same with the days it never is.
    public func rhythm(_ rhythm: Rhythm) -> String {
        let days = weekdays.filter { rhythm.never.contains($0) }.map { dayName($0) }, parts = PartOfDay.allCases.filter(rhythm.notAt.contains).map { $0.name.lowercased(with: locale) }
        return days.isEmpty && parts.isEmpty ? often(rhythm) : "\(often(rhythm)). \(say("Never: \(list(days + parts))."))"
    }
    /// The days of a week in the order this calendar has them, by their numbers.
    public var weekdays: [Int] { (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 } }
    public func dayName(_ weekday: Int, isShort: Bool = false) -> String {
        var calendar = calendar; calendar.locale = locale
        return (isShort ? calendar.shortStandaloneWeekdaySymbols : calendar.standaloneWeekdaySymbols)[weekday - 1]
    }
    private func because(_ why: Change.Why) -> String {
        switch why {
        case .sky(let reason): reason.isRain ? say("rain is likely then") : reason.isWarning ? say("there's a weather warning for then") : say("the weather isn't good for it then")
        case .shut: say("it's shut then")
        case .busy: say("you're busy then now")
        }
    }
    /// What was planned before, and why it isn't any more. `o` is what's there instead.
    public func change(_ one: Change, for o: Outing?, now: Date) -> String {
        guard let o else { return say("\(one.words.capitalizedFirst) \(when(one.when, now: now)): off, because \(because(one.why)).") }
        return o.spot.name == one.place && o.want.words == one.words ? say("It was \(at(one.when)), but \(because(one.why)).") : say("Instead of \(one.words) at \(one.place), because \(because(one.why)).")
    }
    /// The word about it, for whoever hasn't got the app open.
    public func changed(_ one: Change, for o: Outing?, now: Date) -> Note {
        var note = Note(title: o.map { say("New plan: \(title($0)), \(when($0.leave, now: now))") } ?? say("A planned walk is off"), body: change(one, for: o, now: now)); note.about = o?.id; return note
    }
    /// The word about the walks that were just planned. With several it leads to the page they're all on.
    public func planned(_ new: [Outing], now: Date) -> Note? {
        let all = new.sorted { $0.leave < $1.leave }.map { say("\(title($0)), \(when($0.leave, now: now))") }; guard let first = all.first else { return nil }
        guard all.count == 1 else { return Note(title: say("\(all.count) walks planned for you"), body: all.joined(separator: "\n")) }
        var note = Note(title: say("A walk planned for you"), body: first); note.about = new[0].id; return note
    }
    /// The one button for all of it.
    public func agree(_ week: ForTheWeek) -> String {
        let held = week.items.filter { $0.deal.items.isEmpty }.count, orders = week.items.count - held
        if orders == 0 { return held == 1 ? say("Hold it") : say("Hold all \(held)") }
        return held == 0 ? orders == 1 ? say("Order it, \(money(week.cents))") : say("Order all \(orders), \(money(week.cents))") : say("Yes to all \(week.items.count), \(money(week.cents))")
    }
    /// Where that is, for the way to that board.
    public func ready(_ week: ForTheWeek) -> String { list(week.items.map(\.walk.spot.name)) }
    /// What would be done for one of them: what it is, for whom, when, and what it costs.
    public func item(_ item: ForTheWeek.Item, now: Date) -> String {
        switch item.deal.what {
        case .order(let items, let cents): say("\(list(items).capitalizedFirst), ready when you get there \(when(item.walk.arrive, now: now)). \(money(cents)).")
        case .book(let what, let starts, let party): what == RunnerNews.Booking.aTable ? say("A table for \(party), \(when(starts, now: now)). It costs nothing to hold.") : say("A spot for \(party), \(when(starts, now: now)). It costs nothing to hold.")
        }
    }
}
