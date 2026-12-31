import Foundation

// A day the way it goes, for looking at and for tapping: the hours they're out, what's on in them, and the gaps that a walk fits in.

/// One day, from the first of their hours to the last. Of whatever else they have on there's only when it is, as in `DayLine`.
public struct OneDay: Equatable, Sendable {
    /// A gap that a walk fits in, and an answer to "When?" for whoever taps it.
    public struct Open: Codable, Hashable, Identifiable, Sendable {
        /// From when to when they could set off. The planner says so, and nobody else.
        public var leave: ClosedRange<Date>
        /// Which of the times to pick from this belongs to. Nil on a day that nothing can be looked for yet.
        public var when: Ask.When?
        /// They'd be home after dark whenever they set off in it, and that isn't how they usually go. A tap says that it's fine this time.
        public var lift: Lift?
        public var id: Date { leave.lowerBound }
        /// When they'd be home from the last walk that fits in it.
        public var end: Date { leave.upperBound + Planner.closest }
        /// The whole question, for whoever has said what they'd like and taps when.
        public func ask(for what: Ask.What) -> Ask? { when.map(what.at) }
    }
    /// A moment of that day.
    public var day: Date
    /// What there is to see of it: the hours they're out, and more only where a walk of theirs is outside those.
    public var hours: ClosedRange<Date>
    /// Only today has one, and only while it's between those hours.
    public var now: Date?
    /// What's on, in the order it comes. Two things of theirs that overlap are one, because either keeps them.
    public var lines: [DayLine]
    /// Where a walk fits, in the order it comes. None of these is ever on top of something that's on.
    public var open: [Open]

    /// How far down the day a moment is: 0 at the top, and 1 at the end.
    public func place(of moment: Date) -> Double { min(1, max(0, moment.timeIntervalSince(hours.lowerBound) / hours.upperBound.timeIntervalSince(hours.lowerBound))) }
    /// The full hours in it, every so many of them, by the clock on the wall.
    public func marks(every: Int, _ calendar: Calendar) -> [Date] {
        var all: [Date] = [], next = hours.lowerBound
        while next <= hours.upperBound {
            if calendar.component(.minute, from: next) == 0, calendar.component(.hour, from: next) % every == 0 { all.append(next) }
            next += 900
        }
        return all
    }
}

extension OneDay {
    /// Where a finger can have each of these, for a day that's so tall. What there is to see stays as long as it really is, and half an hour can be a sliver. So whatever's shorter than a finger gets more room, as evenly as its neighbors allow, and none is ever on top of another.
    /// `spans` are from where to where each one is, in the order they come. Where there isn't room for all of them the shortest have none, and those are nil.
    public static func fingers(_ spans: [ClosedRange<Double>], least: Double = 44, within height: Double) -> [ClosedRange<Double>?] {
        func long(_ span: ClosedRange<Double>) -> Double { span.upperBound - span.lowerBound }
        let room = max(0, Int(height / least)), kept = spans.indices.sorted { (long(spans[$0]), -$0) > (long(spans[$1]), -$1) }.prefix(room).sorted()
        guard !kept.isEmpty else { return spans.map { _ in nil } }
        // Where one ends and the next begins: halfway between them, and then moved until each has its room.
        var ends = zip(kept, kept.dropFirst()).map { (spans[$0].upperBound + spans[$1].lowerBound) / 2 } + [height], last = 0.0
        for i in ends.indices { ends[i] = max(ends[i], last + least); last = ends[i] }
        last = height + least; for i in ends.indices.reversed() { ends[i] = min(ends[i], last - least); last = ends[i] }
        var found = [ClosedRange<Double>?](repeating: nil, count: spans.count), top = 0.0
        for (i, end) in zip(kept, ends) {
            let tall = max(least, min(long(spans[i]), end - top)), middle = (spans[i].lowerBound + spans[i].upperBound) / 2, start = min(end - tall, max(top, middle - tall / 2))
            found[i] = start...(start + tall); top = end
        }
        return found
    }
}

extension DayLine {
    /// From when to when that is. A walk is as long as it takes to get there, to stay for a while and to come back.
    public var time: DateInterval {
        switch self {
        case .coming(let o): DateInterval(start: o.leave, end: max(o.leave, o.home))
        // It's kept by when they got there.
        case .been(let s): Self.walk(from: s.when - Double(s.minutes) * 60, s.minutes)
        case .missed(let m): Self.walk(from: m.when, m.minutes)
        case .busy(let time): time
        }
    }
    private static func walk(from leave: Date, _ minutes: Int) -> DateInterval { DateInterval(start: leave, duration: Double(minutes) * 120 + Outing.stay) }
    public var isTheirs: Bool { if case .busy = self { true } else { false } }
}

extension Stall {
    /// How a day looks: `lines(on:)` for what's on, and the planner for what's free. `busy` is what they've let the app see of it, and their planned walks it knows by itself.
    public func look(of day: Date, at place: Dot? = nil, busy: [DateInterval] = [], now: Date, calendar: Calendar) -> OneDay {
        let whole = calendar.dateInterval(of: .day, for: day) ?? DateInterval(start: day, duration: 86400), theirs = rules.out(on: day, calendar) ?? whole.start...whole.end
        let lines = lines(on: day, busy: Self.joined(busy), calendar: calendar)
        var hours = theirs
        for walk in lines where !walk.isTheirs {
            // From a full hour to a full hour, so a walk before breakfast doesn't begin at the very edge.
            let first = calendar.dateInterval(of: .hour, for: walk.time.start)?.start ?? walk.time.start, last = calendar.dateInterval(of: .hour, for: walk.time.end)?.end ?? walk.time.end
            hours = max(whole.start, min(hours.lowerBound, first))...min(whole.end, max(hours.upperBound, last))
        }
        // What's over before they'd go out, or begins after that, keeps them from nothing.
        let shown = lines.filter { !$0.isTheirs || $0.time.start < hours.upperBound && $0.time.end > hours.lowerBound }
        return OneDay(day: day, hours: hours, now: calendar.isDate(day, inSameDayAs: now) && hours.contains(now) ? now : nil, lines: shown, open: open(on: day, at: place, busy: busy, now: now, calendar: calendar))
    }
    /// The gaps of that day, in the light, and after those whatever is left of it after dark, for whoever doesn't usually go then.
    private func open(on day: Date, at place: Dot?, busy: [DateInterval], now: Date, calendar: Calendar) -> [OneDay.Open] {
        guard let ahead = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: day)).day, (0...Planner.farthest).contains(ahead) else { return [] }
        func gaps(_ lift: Lift) -> [ClosedRange<Date>] { Planner.windows((ahead, .all), around(at: place, busy: busy + outFor(), lift: lift, now: now, calendar: calendar)) }
        let dark = Lift(dark: true), light = gaps(Lift()), late: [ClosedRange<Date>] = gaps(dark).compactMap { gap in
            guard let last = light.filter({ $0.overlaps(gap) }).map(\.upperBound).max() else { return gap }
            let next = Planner.round(last + 1, up: 1800); return next <= gap.upperBound ? next...gap.upperBound : nil
        }
        func open(_ leave: ClosedRange<Date>, _ lift: Lift?) -> OneDay.Open { OneDay.Open(leave: leave, when: Self.when(leave, ahead: ahead, now: now, calendar), lift: lift) }
        return (light.map { open($0, nil) } + late.map { open($0, dark) }).sorted { $0.id < $1.id }
    }
    /// The time to pick from that has the most of a gap in it. Tomorrow that's the earliest they'd leave, the same as on the slider, and nothing can be looked for on the days after that.
    private static func when(_ leave: ClosedRange<Date>, ahead: Int, now: Date, _ calendar: Calendar) -> Ask.When? {
        return switch ahead {
        case 0: calendar.component(.hour, from: leave.lowerBound) >= Planner.evening ? .tonight : leave.upperBound >= now + Planner.later ? .laterToday : .soon
        case 1: .tomorrowFrom(calendar.minutes(of: leave.lowerBound))
        default: nil
        }
    }
    /// Two things at the same time are one stretch that's taken. One right after the other are still two.
    private static func joined(_ busy: [DateInterval]) -> [DateInterval] {
        busy.sorted { ($0.start, $0.end) < ($1.start, $1.end) }.reduce(into: []) { all, next in
            if let last = all.last, next.start < last.end { all[all.count - 1] = DateInterval(start: last.start, end: max(last.end, next.end)) } else { all.append(next) }
        }
    }
    /// What there's room for on a day goes by this, on the times to pick from and in the day itself. `place` is about the light there. Until the phone knows that, nothing is said about the dark.
    func around(at place: Dot?, busy: [DateInterval], lift: Lift, now: Date, calendar: Calendar) -> Planner.Around {
        var usual = rules; if place == nil { usual.afterDark = true }
        return Planner.Around(sky: nil, busy: busy, at: place ?? Dot(0, 0), rules: lift.off(usual), now: now, calendar: calendar)
    }
}

extension Calendar {
    /// How far into its day that is, by the clock on the wall.
    func minutes(of date: Date) -> Int { component(.hour, from: date) * 60 + component(.minute, from: date) }
}

extension Words {
    /// "Leave between 1 and 2:30", or "Leave at 1" where there's room for no more than that.
    public func leave(_ open: OneDay.Open) -> String { leave(between: open.leave) }
    /// What a gap is, over from when to when: room for a walk, or that it's after dark.
    public func room(_ open: OneDay.Open) -> String { open.lift?.dark == true ? say("After dark") : say("Room for a walk") }
    /// What whoever listens hears of a gap.
    public func spoken(_ open: OneDay.Open) -> String { [room(open), leave(open)].map { say("\($0).") }.joined(separator: " ") }
    /// What a tap on it does, and which of the times to pick from that is.
    public func hint(_ open: OneDay.Open) -> String? { open.when.map { say("Looks for a walk \(inWords($0))") } }
    /// "11 to 1", for something that says by itself that it's taken.
    public func hours(_ time: DateInterval) -> String { say("\(mark(time.start)) to \(mark(time.end))") }
    /// Today, tomorrow, or its date.
    public func name(of day: Date, now: Date) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return say("Today") }
        return calendar.date(byAdding: .day, value: 1, to: now).map { calendar.isDate(day, inSameDayAs: $0) } == true ? say("Tomorrow") : date(day).capitalizedFirst
    }
    /// All of a day in one breath, for where it's one button.
    public func spoken(_ day: OneDay, now: Date) -> String {
        ([name(of: day.day, now: now)] + (day.open.isEmpty ? [say("No room for a walk")] : day.open.map(leave))).map { say("\($0).") }.joined(separator: " ")
    }
}
