import Foundation

/// The three moments where color goes all out, and then settles: after a walk, at a new label, and at the week the first time Profile is opened each day.
/// Each goes by how far it has got, from 0 to 1, so a frame can be drawn by itself. Color grows once and goes once, and never flashes.
public enum Cheer {
    /// How long each of them takes, in seconds. A tap skips to the end.
    public static let lasts = 2.5

    /// How far one part of it has got, which starts and ends at these shares of the whole. Quick at first, and then it settles.
    public static func part(_ share: Double, from start: Double, to end: Double) -> Double {
        let left = 1 - min(1, max(0, (share - start) / (end - start)))
        return 1 - left * left * left
    }

    /// After a walk: its color fills the screen from behind the word, the rays come out, and then all of it shrinks into today.
    public static func filled(_ share: Double) -> Double { part(share, from: 0, to: 0.2) }
    public static func shrunk(_ share: Double) -> Double { let t = min(1, max(0, (share - 0.68) / 0.3)); return t * t * (3 - 2 * t) }

    /// The rays fly out, after the word or the label is there.
    public static func grown(_ share: Double) -> Double { part(share, from: 0.12, to: 0.5) }
    /// Behind a new label all five colors turn soft plum, and what there is to say comes up.
    public static func settled(_ share: Double) -> Double { part(share, from: 0.68, to: 1) }

    /// How many days of the week are lit by now, up to the last one with something on it.
    public static func lit(_ share: Double, of days: Int) -> Int { min(days, Int(min(1, max(0, share / 0.6)) * Double(days))) }
    /// Once today is lit the number goes up by one, and there's a small burst from today: how far out it is, and how much of it is left.
    public static func counts(_ share: Double) -> Bool { share >= 0.62 }
    public static func burst(_ share: Double) -> (grown: Double, left: Double) { (part(share, from: 0.62, to: 0.85), 1 - min(1, max(0, (share - 0.78) / 0.2))) }
}

extension Burst {
    /// All the way round something in the middle of that `size`, out to `reach` from there. `wide` and `high` are what's kept clear for it, and an oval goes round that.
    /// `floor` is how far below the middle anything of them may be. Those that point down end there, round, so a button can cover their ends.
    /// On the way out they're long and short in turn. Once they're there they're all past the edge of the screen.
    public static func around(_ count: Int, size: Double, wide: Double, high: Double, reach: Double, grown: Double, floor: Double? = nil) -> [Ray] {
        guard count > 2, wide > 0, high > 0, grown > 0 else { return [] }
        let half = Double.pi / Double(count)
        return (0..<count).map { i in
            let angle = half * 2 * Double(i), s = sin(angle) / (wide / 2), c = cos(angle) / (high / 2), near = 1 / (s * s + c * c).squareRoot()
            // Every other one sets off later.
            let down = -cos(angle), most = floor.map { down > 0 ? min(reach, max(near, $0 / (down + tan(half) * 0.5))) : reach } ?? reach
            let out = min(1, max(0, i % 2 == 0 ? grown * 1.15 : grown * 1.3 - 0.3)), far = near + max(0, most - near) * out
            // As wide as half of its share of the circle, wherever it has got to.
            let narrow = near * tan(half) * 0.5
            return ray(size / 2, size / 2, angle, from: near, to: far, narrow: narrow, wide: max(narrow, far * tan(half) * 0.5))
        }
    }
}
