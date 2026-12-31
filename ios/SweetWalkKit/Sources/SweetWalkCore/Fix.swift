import Foundation

/// Where a phone thinks it is, and how many meters it could be off.
public struct Fix: Hashable, Sendable {
    public var at: Dot, off: Double
    public init(_ at: Dot, off: Double) { self.at = at; self.off = off }

    /// Close enough to say what's a few minutes away.
    static let good = 100.0
    /// Any further off, and "14 minutes on foot" would be made up.
    static let rough = 1500.0
    /// How many seconds ago it may have been there to still be there, and how many until it's worth nothing: somebody who's been on a train since then would be told about where they got on.
    public static let fresh = 60.0, holds = 600.0

    /// What a phone says while it finds out.
    public enum News: Sendable {
        /// iOS is asking whether it may. Whoever is reading that has all the time they want.
        case asking
        /// Somebody has said yes to that, so from here on it's the phone that takes its time.
        case answered
        case refused
        /// iOS hands over where it was before it knows where it is, however long ago that was. So nobody can say a place without saying how many seconds old it is.
        case at(Fix, old: TimeInterval)
    }

    /// The first that's good, or the best there's been once the time is up. `last` is where the phone was the last time anybody asked.
    ///
    /// The clock runs by itself. A phone that lies still has nothing new to say, so whoever waits for its next word can wait for ever.
    public static func best(of news: AsyncStream<News>, last: Fix? = nil, better: Duration = Wait.better, time: Duration = Wait.time) async -> Fix? {
        let (all, say) = AsyncStream<News?>.makeStream(), began = ContinuousClock.now
        let listening = Task { for await one in news { say.yield(one) } }
        let clock = Task { while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(50)); say.yield(nil) } }
        defer { listening.cancel(); clock.cancel(); say.finish() }
        var wait = Wait(last: last, better: better, time: time)
        for await one in all { wait.hear(one, at: .now - began); if wait.isOver { break } }
        return wait.answer
    }

    /// How long it's worth waiting for the phone, and what it comes to. It's told what time it is, so trying it out takes no time.
    public struct Wait {
        /// How long a rough answer waits for a better one, and how long anybody waits at all.
        public static let better = Duration.seconds(3), time = Duration.seconds(12)
        private let better: Duration, time: Duration, given: Duration
        private var last: Fix?, best: Fix?, isAsking = false, isRefused = false, until: Duration
        private(set) var isOver = false

        /// What the phone said last still holds for whoever asks again soon, so then a moment is all it gets for anything newer.
        init(last: Fix? = nil, better: Duration = Wait.better, time: Duration = Wait.time) {
            self.last = last; self.better = better; self.time = time; given = last == nil ? time : min(better, time); until = given
        }
        /// What it comes to with everything said so far. Nil when nobody knows, or may know.
        var answer: Fix? { isRefused ? nil : best ?? last }

        /// No news is the clock.
        mutating func hear(_ news: News?, at now: Duration) {
            switch news {
            case .asking?: isAsking = true
            case .answered?: isAsking = false
            case .refused?: isRefused = true; isOver = true
            case .at(let fix, let old)?:
                isAsking = false
                guard fix.off < rough, old < holds else { break }
                if best == nil { until = min(until, now + better) }
                // It counts like what it said last: good enough if nothing newer comes, and never better than that.
                guard old <= fresh else { last = fix; break }
                if fix.off < best?.off ?? .infinity { best = fix }
                if fix.off <= good { isOver = true }
            case nil: if isAsking { until = now + given } else if now >= until { isOver = true }
            }
        }
    }
}
