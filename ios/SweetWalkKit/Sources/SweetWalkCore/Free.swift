import Foundation

// When somebody's busy, and what's free around it. Nothing here knows what they're busy with.

/// An event in their calendar, as much of one as the app ever reads: when it is, and whether it keeps them from going out.
public struct Event: Equatable, Sendable {
    public var from, to: Date
    /// It's about the day and not about an hour in it, the way a birthday is.
    public var isAllDay: Bool
    /// They've marked it as free themselves.
    public var isFree: Bool
    public var isCalledOff: Bool
    /// They were asked along and have said no. One they haven't answered yet still keeps them, and so does a maybe.
    public var isDeclined: Bool
    public init(from: Date, to: Date, isAllDay: Bool = false, isFree: Bool = false, isCalledOff: Bool = false, isDeclined: Bool = false) {
        self.from = from; self.to = to; self.isAllDay = isAllDay; self.isFree = isFree; self.isCalledOff = isCalledOff; self.isDeclined = isDeclined
    }
    /// The time it takes from them. Nil when it takes none.
    public var takes: DateInterval? { isAllDay || isFree || isCalledOff || isDeclined || to <= from ? nil : DateInterval(start: from, end: to) }
}

extension [DateInterval] {
    /// Whoever goes out is back this long before the next thing begins.
    static var spare: TimeInterval { 600 }
    /// What somebody who's out from then until then wouldn't be back in time for, the first of it first.
    func missed(from leave: Date, to home: Date) -> [DateInterval] { filter { $0.start < home + Self.spare && $0.end > leave }.sorted { ($0.start, $0.end) < ($1.start, $1.end) } }
    func areFree(from leave: Date, to home: Date) -> Bool { !contains { $0.start < home + Self.spare && $0.end > leave } }
    /// What really is on at the same time as that, the first of it first. Being back only just in time is no clash.
    func during(_ from: Date, _ to: Date) -> [DateInterval] { filter { $0.start < to && $0.end > from }.sorted { ($0.start, $0.end) < ($1.start, $1.end) } }
    /// What they're in the middle of.
    func during(_ then: Date) -> DateInterval? { filter { $0.start <= then && $0.end > then }.max { $0.end < $1.end } }
    /// The first moment from then on when they're in the middle of nothing.
    func free(from then: Date) -> Date { var then = then; while let event = during(then) { then = event.end }; return then }
    /// What's free around a moment, as far as that day goes: since the last thing before it, and until the next one after it. Nil on a side where there's nothing.
    func gap(around then: Date, _ calendar: Calendar) -> Gap {
        let day = filter { calendar.isDate($0.end, inSameDayAs: then) || calendar.isDate($0.start, inSameDayAs: then) }
        return Gap(from: day.filter { $0.end <= then }.map(\.end).max(), to: day.filter { $0.start > then }.map(\.start).min())
    }
}
/// What's free between two things in their calendar.
public struct Gap: Codable, Hashable, Sendable {
    public var from, to: Date?
    public init(from: Date? = nil, to: Date? = nil) { self.from = from; self.to = to }
}
