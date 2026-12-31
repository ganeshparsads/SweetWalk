#if DEBUG
import Foundation

/// What each part of one search took, in one line of the log: `LOOK 5.3 s: here 0.0, map 2.1 (7 asked), help 0.6, extras 2.5`.
/// There's no place in it, no words of theirs and nothing about where they are. A release has none of this.
struct LookClock {
    enum Part: String, CaseIterable { case here, map, help, extras }
    private let start = ContinuousClock.now
    private var last = ContinuousClock.now, took: [Part: Duration] = [:]
    /// Questions to the map.
    var asked = 0
    /// Whatever has gone by since the part before went into this one, or since `then` if that's later: the looking board needs its time too, so the parts can come to less than all of it.
    mutating func did(_ part: Part, since then: ContinuousClock.Instant? = nil) { let now = ContinuousClock.now; took[part, default: .zero] += max(.zero, now - max(last, then ?? last)); last = now }
    /// Up to now.
    var line: String {
        let parts = Part.allCases.map { "\($0) \(Self.seconds(took[$0] ?? .zero))\($0 == .map ? " (\(asked) asked)" : "")" }
        return "LOOK \(Self.seconds(.now - start)) s: \(parts.joined(separator: ", "))"
    }
    private static func seconds(_ time: Duration) -> String { String(format: "%.1f", time / .seconds(1)) }
}
#endif
