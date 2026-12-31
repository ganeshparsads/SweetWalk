import Foundation

// The app's own calendar: what's planned, what has been, and what didn't happen, a day at a time.

/// One thing on a day. Ours have a name and a place. Of whatever else they have on there's only when it is, because that's all the app ever hears about it.
public enum DayLine: Equatable, Identifiable, Sendable {
    case coming(Outing), been(Stall.Slice), missed(Missed), busy(DateInterval)
    public var from: Date { switch self { case .coming(let o): o.leave; case .been(let s): s.when; case .missed(let m): m.when; case .busy(let time): time.start } }
    public var id: String { switch self { case .coming(let o): "coming \(o.id)"; case .been(let s): "been \(s.id)"; case .missed(let m): "missed \(m.id)"; case .busy(let time): "busy \(time.start.timeIntervalSince1970) \(time.duration)" } }
}

extension Stall {
    /// What's on that day, in the order it comes. Something else that goes on past midnight is on both days, and on each only for its part.
    public func lines(on day: Date, busy: [DateInterval] = [], calendar: Calendar) -> [DayLine] {
        guard let whole = calendar.dateInterval(of: .day, for: day) else { return [] }
        let ours: [DayLine] = plans.map(DayLine.coming) + crate.map(DayLine.been) + missed.map(DayLine.missed)
        let others: [DayLine] = busy.compactMap { whole.intersection(with: $0) }.filter { $0.duration > 0 }.map(DayLine.busy)
        return (ours.filter { $0.from >= whole.start && $0.from < whole.end } + others).sorted { $0.from < $1.from }
    }
    /// The last ones they've been on, the newest first. A list of everything would be a page nobody gets to the end of, and the months have the rest.
    public func been(atMost most: Int = 30) -> [Slice] { Array(crate.sorted { $0.when > $1.when }.prefix(most)) }
}

extension Words {
    /// Something else they have on. When, and nothing more.
    public func busy(_ time: DateInterval) -> String { say("Busy from \(self.time(time.start)) to \(self.time(time.end))") }
    /// A walk that didn't happen, without a word about why.
    public func missed(_ m: Missed) -> String { say("\(m.place), \(moment(m.when)). Didn't happen.") }
    /// "Dumplings with Maya", for a walk they've been on or one that didn't happen.
    public func title(_ words: String, with: String?) -> String { (with.flatMap { $0 == words ? nil : say("\(words) with \($0)") } ?? words).capitalizedFirst }
    /// The slim line on the start board. With one walk it's where and when. With several it's how many, and which one is next.
    public func strip(_ plans: [Outing], now: Date) -> (title: String, detail: String) {
        guard let next = plans.first else { return ("", "") }
        let today = day(of: next.leave, now: now) == nil, when = when(next.leave, now: now)
        guard plans.count > 1 else { return (next.spot.name, today ? say("Today \(at(next.leave))") : when.capitalizedFirst) }
        return (say("\(plans.count) walks planned"), say("Next: \(next.spot.name), \(today ? time(next.leave) : when)"))
    }
    /// Everything that's coming up, under the day it's on.
    public func byDay(_ plans: [Outing], now: Date) -> [(name: String, walks: [Outing])] {
        Dictionary(grouping: plans) { calendar.startOfDay(for: $0.leave) }.sorted { $0.key < $1.key }
            .map { (day(of: $0.key, now: now)?.capitalizedFirst ?? say("Today"), $0.value.sorted { $0.leave < $1.leave }) }
    }
    /// "12:30, home by 1:34".
    public func outAndBack(_ o: Outing) -> String { "\(time(o.leave)), \(homeBy(o.home))" }
}
