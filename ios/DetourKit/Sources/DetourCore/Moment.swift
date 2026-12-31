import Foundation

/// The moments worth feeling. Each is seen, and felt in the hand, and none of them holds anything up: whatever is on the board works from the start.
public enum Moment: CaseIterable, Sendable {
    /// Something picked at setup is painted on the board.
    case picked
    /// A suggestion is hung up.
    case hung
    /// "I'll go." The rays round the minutes light up, once round.
    case going
    /// "I'm there."
    case sweet
    /// What they said at setup has come true, so it's painted once more.
    case swapped

    public enum Tap: Sendable { case tick, soft, firm, strongest }
    public var tap: Tap { switch self { case .picked: .tick; case .hung: .soft; case .going, .swapped: .firm; case .sweet: .strongest } }
    /// How long it moves, in seconds. Only a yes takes more than one, because its minutes light up one by one, with a tick each. The plan works from the start all the same.
    public var lasts: Double { switch self { case .picked: 0.45; case .hung, .sweet: 0.7; case .going: 1.75; case .swapped: 0.6 } }

    /// A button that has just turned into another one by itself takes no taps for this long: the finger was on its way to the one before.
    public static let steady = 0.5
    /// iOS asks about notifications right across the screen, so it waits until the plan has been up this long, with everything still.
    public static let still = Moment.going.lasts + 1

    /// "I'll go" turns the board over before it lights the rays, so one thing moves at a time. How far each has got, this far into both.
    public static let turning = 0.24 / 1.75
    public static func turned(at share: Double) -> Double { min(1, max(0, share / turning)) }
    public static func lighting(at share: Double) -> Double { min(1, max(0, (share - turning) / (1 - turning))) }
    /// How many of the rays are lit this far through them. The first is lit from the start, and each comes a little sooner after the last.
    public static func lit(_ count: Int, at share: Double) -> Int { min(count, max(1, Int(((1 - pow(1 - min(1, max(0, share)), quicker)) * Double(count)).rounded(.up)))) }
    /// The other way round: how far through them this share of the rays is lit.
    public static func reaches(_ rays: Double) -> Double { 1 - pow(1 - min(1, max(0, rays)), 1 / quicker) }
    private static let quicker = 0.62
    /// Rays are drawn from the one just past the bottom. They light up like a clock, so from the one at the top.
    public static func clockwise(_ count: Int) -> [Int] { let top = count / 2; return Array(top..<count) + Array(0..<top) }
    /// How much of each painted line there is this far in. They go up one after another, and each starts before the last is done.
    public static func painted(_ line: Int, of lines: Int, at share: Double) -> Double {
        guard lines > 0 else { return 1 }
        let each = 1.6 / (Double(lines) + 0.6), start = lines > 1 ? (1 - each) * Double(line) / Double(lines - 1) : 0
        return min(1, max(0, (share - start) / each))
    }
}
