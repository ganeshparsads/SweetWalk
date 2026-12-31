import Foundation

/// The ring breathes on the way there, eight times a minute, for whoever wants to breathe along. It takes three breaths when somebody looks, and then it's still, because the phone goes away on a walk.
public enum Breath {
    static let comesIn = 3.2, goesOut = 4.3, times = 3
    /// One of them, and all of them, in seconds.
    public static let one = comesIn + goesOut
    public static let lasts = one * Double(times)

    /// How deep it is this many seconds in: 0 is out, and 1 is all the way in.
    public static func depth(after seconds: Double) -> Double {
        guard seconds > 0, seconds < lasts else { return 0 }
        let now = seconds.truncatingRemainder(dividingBy: one)
        func soft(_ t: Double) -> Double { 0.5 - 0.5 * cos(.pi * t) }
        return now < comesIn ? soft(now / comesIn) : 1 - soft((now - comesIn) / goesOut)
    }
}

extension Burst.Ray {
    /// It moves out a little and gets longer and wider, in a ring this large.
    public func breathed(_ depth: Double, size: Double) -> Burst.Ray {
        let out = size * 0.022 * depth
        return Burst.Ray(x: x + sin(angle) * out, y: y - cos(angle) * out, angle: angle, length: length * (1 + 0.5 * depth), narrow: narrow * (1 + 0.35 * depth), wide: wide * (1 + 0.35 * depth), soft: soft * (1 + 0.35 * depth))
    }
}
