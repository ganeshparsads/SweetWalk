import Foundation

/// Days out in a row, and what kept them going.
///
/// A day out adds one. A missed day uses a pass if there is one. A day the app said to stay in is free.
/// Covered days keep the streak going and never add to it.
public struct Streak: Equatable, Sendable {
    public enum Day: Equatable, Sendable { case out, pass, weather, missed }
    public static let mostPasses = 2, firstPasses = 1, daysForAPass = 7

    public private(set) var count = 0
    public private(set) var passes = Streak.firstPasses
    /// The first day of the run that's still going.
    public private(set) var since: Date?
    /// Every day up to yesterday, and today if there's something to say about it.
    public private(set) var days: [String: Day] = [:]
    /// Days in the current run that didn't count but didn't break it.
    public private(set) var covered: (passes: Int, weather: Int) = (0, 0)

    public init(outs: Set<String>, stayedIn: Set<String>, first: Date?, now: Date, calendar: Calendar) {
        guard var day = first.map(calendar.startOfDay(for:)) else { return }
        let today = calendar.startOfDay(for: now)
        var towards = 0
        while day <= today {
            let key = Stall.key(day, calendar)
            if outs.contains(key) {
                days[key] = .out; count += 1; since = since ?? day; towards += 1
                if towards == Self.daysForAPass { towards = 0; passes = min(Self.mostPasses, passes + 1) }
            } else if stayedIn.contains(key) {
                days[key] = .weather; if count > 0 { covered.weather += 1 }
            } else if day < today {   // today isn't missed until it's over
                if count > 0, passes > 0 { passes -= 1; days[key] = .pass; covered.passes += 1 } else { days[key] = .missed; count = 0; since = nil; covered = (0, 0) }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = calendar.startOfDay(for: next)
        }
    }
    /// Which of these days belong to the run that's still going, by where they are in the row, and whether it began before the first of them. A day that a pass or the weather covered keeps it going, so it's one of them.
    /// Today is one once they've been out. Nil when none of them is.
    public func run(in week: [Date], _ calendar: Calendar) -> (days: ClosedRange<Int>, isOlder: Bool)? {
        guard count > 0, let since else { return nil }
        let its = week.indices.filter { week[$0] >= since && [.out, .pass, .weather].contains(days[Stall.key(week[$0], calendar)]) }
        guard let from = its.first, let to = its.last else { return nil }
        return (from...to, since < week[0])
    }
    public static func == (a: Streak, b: Streak) -> Bool { a.count == b.count && a.passes == b.passes && a.since == b.since && a.days == b.days && a.covered == b.covered }
}

/// Weeks start on Monday, for goals and for friends.
public enum Week {
    public static func days(of now: Date, calendar: Calendar) -> [Date] {
        let today = calendar.startOfDay(for: now), back = (calendar.component(.weekday, from: today) + 5) % 7
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0 - back, to: today) }
    }
    /// A month as rows of seven, Monday first. Nil where a week starts or ends in another month.
    public static func month(of now: Date, calendar: Calendar) -> [Date?] {
        guard let month = calendar.dateInterval(of: .month, for: now), let count = calendar.range(of: .day, in: .month, for: now)?.count else { return [] }
        let blanks = (calendar.component(.weekday, from: month.start) + 5) % 7
        return Array(repeating: nil, count: blanks) + (0..<count).map { calendar.date(byAdding: .day, value: $0, to: month.start) }
    }
}
