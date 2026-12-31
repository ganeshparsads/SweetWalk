import Foundation

/// The sounds that go with a moment, all of them taps on wood. There are none while somebody walks, and none for just finding one's way around.
/// "Sweet!" is two quick taps, the second higher and louder. Only a helper that was stopped goes without them, because that's no reason to be glad.
public enum Chime: String, CaseIterable, Sendable {
    /// Right foot, left foot, and then the logo lands.
    case opens
    /// "I'll go." A tick for the minutes as they light up.
    case yes
    /// "I'm there." It lasts as long as the color that fills the screen, see `Cheer`.
    case arrives
    /// A new label is pressed on.
    case label
    case stopped
    /// Somebody has said sweet to a friend's walk.
    case sweet

    /// How many samples there are in a second.
    public static let rate = 44_100
    /// How long the second of the two taps comes after the first.
    public static let apart = 0.075
    /// More of them than this would run together, so on a longer walk only every second or third minute has one.
    public static let mostTicks = 20

    /// When each tick comes, in seconds after the yes: with the ray it belongs to.
    public static func beats(_ minutes: Int) -> [Double] {
        guard minutes > 0 else { return [] }
        let each = (minutes + mostTicks - 1) / mostTicks, turn = Moment.going.lasts * Moment.turning, rest = Moment.going.lasts - turn
        var all = stride(from: 0, to: minutes, by: each).map { turn + rest * Moment.reaches(Double($0) / Double(minutes)) }
        // The last two can come so close that they'd sound like one that went wrong.
        if all.count > 1, all[all.count - 1] - all[all.count - 2] <= 0.02 { all.removeLast() }
        return all
    }
    /// The sound of a yes to a walk this long. The second of the two taps is there when the last ray has lit up. Without any minutes it's only the two.
    public static func yes(_ minutes: Int, tick: [Int16], pair: [Int16]) -> [Int16] {
        let beats = beats(minutes), last = Moment.going.lasts - apart
        func at(_ seconds: Double) -> Int { Int((seconds * Double(rate)).rounded()) }
        var all = [Int32](repeating: 0, count: max(at(last) + pair.count, (beats.last.map(at) ?? 0) + tick.count))
        for (i, start) in beats.enumerated() {
            // They get a little louder on the way.
            let loud = lerp(0.6, 1, Double(i) / Double(max(1, beats.count - 1)))
            for (n, sample) in tick.enumerated() { all[at(start) + n] += Int32(Double(sample) * loud) }
        }
        for (n, sample) in pair.enumerated() { all[at(last) + n] += Int32(sample) }
        return all.map { Int16(clamping: $0) }
    }
    /// Bare samples from a file, the way they're stored.
    public static func samples(in file: Data) -> [Int16] {
        let bytes = [UInt8](file)
        return stride(from: 0, to: bytes.count - 1, by: 2).map { Int16(bitPattern: UInt16(bytes[$0]) | UInt16(bytes[$0 + 1]) << 8) }
    }
    /// The same as a file that can be played.
    public static func file(_ samples: [Int16]) -> Data {
        var data = Data()
        func put(_ words: String) { data.append(contentsOf: words.utf8) }
        func put(_ number: Int, _ bytes: Int) { for i in 0..<bytes { data.append(UInt8(truncatingIfNeeded: number >> (8 * i))) } }
        let size = samples.count * 2
        put("RIFF"); put(36 + size, 4); put("WAVEfmt "); put(16, 4); put(1, 2); put(1, 2); put(rate, 4); put(rate * 2, 4); put(2, 2); put(16, 2); put("data"); put(size, 4)
        for sample in samples { put(Int(sample), 2) }
        return data
    }
}

/// When the footsteps and the logo play: each time the app starts, and when somebody comes back to it.
public enum Footsteps {
    /// Whoever only looked at a map or a message, or paid on another page, goes on where they were.
    public static let away = 60.0

    public static func play(afterBeingAway seconds: Double) -> Bool { seconds >= away }
    /// Nobody waits for them on a walk either, or on the questions after one. A walk that's planned is no reason to go without.
    public static func mayPlay(over phase: Stall.Phase) -> Bool {
        switch phase { case .walking, .paid, .asking: false; default: true }
    }
}
