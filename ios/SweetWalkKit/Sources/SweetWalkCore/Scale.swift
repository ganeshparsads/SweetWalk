import Foundation

/// What there is to pick from on one of our sliders, and where its ends can go. The board only draws it, and everything it can come to is worked out here.
/// A finger goes in steps. Whoever types, or picked something before there were sliders, can have any number in between.
public struct Scale: Equatable, Sendable {
    public enum End: Sendable { case first, last }
    public let all: ClosedRange<Int>, step: Int
    /// The least there is between two ends, so there's always something left in the middle.
    public let apart: Int
    /// Where the steps aren't all the same: each place there is to stop at. They're as far from each other on the track, so small amounts are as easy to hit as large ones.
    private let stops: [Int]
    public init(_ all: ClosedRange<Int>, step: Int = 1, apart: Int = 0) { self.all = all; self.step = step; self.apart = apart; stops = [] }
    /// `stops` go up, and there are at least two.
    public init(stops: [Int]) { all = stops[0]...stops[stops.count - 1]; step = 1; apart = 0; self.stops = stops }
    /// The last stop that isn't past it.
    public func stop(upTo n: Int) -> Int { stops.last { $0 <= n } ?? all.lowerBound }

    public func within(_ n: Int) -> Int { min(max(n, all.lowerBound), all.upperBound) }
    /// How far along something is: 0 where reading starts, and 1 at the other side.
    public func share(of n: Int) -> Double {
        guard let i = stops.lastIndex(where: { $0 <= within(n) }), i + 1 < stops.count else { return all.count == 1 ? 1 : Double(within(n) - all.lowerBound) / Double(all.upperBound - all.lowerBound) }
        return (Double(i) + Double(within(n) - stops[i]) / Double(stops[i + 1] - stops[i])) / Double(stops.count - 1)
    }
    /// The step closest to a finger.
    public func value(at share: Double) -> Int {
        if !stops.isEmpty { return stops[Int((min(max(share, 0), 1) * Double(stops.count - 1)).rounded())] }
        let far = min(max(share, 0), 1) * Double(all.upperBound - all.lowerBound)
        return within(all.lowerBound + Int((far / Double(step)).rounded()) * step)
    }
    /// One step on or back, for whoever moves it by swiping up and down. From between two steps it's the next one on that side.
    public func next(to n: Int, isUp: Bool) -> Int {
        if !stops.isEmpty { return (isUp ? stops.first { $0 > n } : stops.last { $0 < n }) ?? within(n) }
        let from = within(n) - all.lowerBound, steps = isUp ? from / step + 1 : (from + step - 1) / step - 1
        return within(all.lowerBound + steps * step)
    }
    /// The end a finger takes hold of. It's the closer one, and where both are as close the one that can still go that way.
    public func end(at share: Double, of both: ClosedRange<Int>) -> End {
        let first = self.share(of: both.lowerBound), last = self.share(of: both.upperBound)
        return abs(share - first) == abs(share - last) ? (share < first ? .first : .last) : abs(share - first) < abs(share - last) ? .first : .last
    }
    /// Puts one end somewhere. Under a finger it stops short of the other one. A number that somebody typed counts as it is, so then the other one makes room.
    public func put(_ end: End, of both: ClosedRange<Int>, at n: Int, isTyped: Bool = false) -> ClosedRange<Int> {
        switch end {
        case .first:
            let first = max(all.lowerBound, min(within(n), (isTyped ? all.upperBound : within(both.upperBound)) - apart))
            return first...max(within(both.upperBound), first + apart)
        case .last:
            let last = min(all.upperBound, max(within(n), (isTyped ? all.lowerBound : within(both.lowerBound)) + apart))
            return min(within(both.lowerBound), last - apart)...last
        }
    }
}

// MARK: - The ones there are

extension Scale {
    /// How many minutes there, at most.
    public static let minutes = Scale(5...120, step: 5)
    /// The same for one walk. It ends where My kind of walk says that they'd go no farther.
    public static func minutes(upTo longest: Int) -> Scale { Scale(minutes.all.lowerBound...minutes.within(longest), step: minutes.step) }
    /// "45", "45 min", "2 h", or "1:30" for an hour and a half.
    public static func minutes(in typed: String) -> Int? {
        let numbers = typed.split { !$0.isNumber }.compactMap { Int($0) }, hasHours = typed.contains(":") || typed.lowercased().first(where: \.isLetter) == "h"
        // Nobody walks for a thousand hours, and a number has to end somewhere.
        guard let first = numbers.first, first < 1000 else { return numbers.first.map { _ in 999 } }
        return hasHours ? first * 60 + (numbers.count > 1 ? min(numbers[1], 59) : 0) : first
    }
}
extension Rules {
    /// What the helper may spend in a week, in cents.
    public static let spending = Scale(stops: [0] + weeks)
    /// "60", "$60" or "60 dollars". It never comes to more than they typed, and less than the first step is nothing.
    public static func dollars(in typed: String) -> Int? { typed.split { !$0.isNumber }.first.map { spending.stop(upTo: min(Int($0) ?? 1000, 1000) * 100) } }
    /// Up to how much an order may be that nobody taps for, dollar by dollar.
    public static let anOrder = Scale(Permit.amounts[0]...order, step: 100)
    public static func dollarsForOne(in typed: String) -> Int? { typed.split { !$0.isNumber }.first.map { anOrder.within(min(Int($0) ?? 1000, 1000) * 100) } }
    /// From when to when they're out, in minutes since midnight. A walk of twenty minutes and a look around fits into an hour, so there's at least that much.
    public static let hours = Scale(4 * 60...23 * 60 + 45, step: 15, apart: 60)
    /// "7:30", "7.30 pm", "730" or "19:30". Where nobody says which half of the day it is, it's the one closer to what was there.
    public static func read(_ typed: String, near was: Int) -> Int? {
        let numbers = typed.split { !$0.isNumber }.compactMap { Int($0) }, letters = typed.lowercased().filter(\.isLetter)
        guard let first = numbers.first else { return nil }
        let isOne = numbers.count == 1 && first >= 100, hour = isOne ? first / 100 : first, minute = isOne ? first % 100 : numbers.count > 1 ? numbers[1] : 0
        guard 0...24 ~= hour, 0...59 ~= minute else { return nil }
        let said = hour % 24 * 60 + minute
        // Midnight is the end of a day for whoever says when it's over.
        if said == 0 || said == 720 && letters.hasPrefix("a") { return was > 720 ? 1440 : 0 }
        guard 1...12 ~= hour else { return said }
        let early = said % 720, late = early + 720
        if letters.hasPrefix("a") { return early }; if letters.hasPrefix("p") { return late }
        return abs(early - was) <= abs(late - was) ? early : late
    }
}
extension Comfort {
    /// In whole degrees, the way the phone writes them. It goes no further than the limits that hold for everybody.
    public static func scale(_ degrees: Degrees) -> Scale { degrees == .celsius ? Scale(-7...35, apart: 3) : Scale(Int(Sky.limits.minF)...Int(Sky.limits.maxF), apart: 5) }
    /// The coldest and the hottest they like, the way the phone writes degrees.
    public func between(_ degrees: Degrees) -> ClosedRange<Int> {
        let scale = Self.scale(degrees), first = scale.within(degrees.whole(Double(coldest)))
        return first...max(first, scale.within(degrees.whole(Double(hottest))))
    }
    /// An end that hasn't moved stays exactly what it was. One that has is written down on the safe side, so a day that's shown as too cold never counts as fine.
    public mutating func keep(_ both: ClosedRange<Int>, in degrees: Degrees) {
        let was = between(degrees), limits = Sky.limits
        func f(_ n: Int) -> Double { degrees == .celsius ? Double(n) * 9 / 5 + 32 : Double(n) }
        if both.lowerBound != was.lowerBound { coldest = Int(max(limits.minF, f(both.lowerBound).rounded(.up))) }
        if both.upperBound != was.upperBound { hottest = Int(min(limits.maxF, f(both.upperBound).rounded(.down))) }
    }
}
extension Degrees {
    /// "41", "41°" or "-5".
    public static func read(_ typed: String) -> Int? {
        let isBelow = typed.trimmingCharacters(in: .whitespaces).first.map { "-\u{2212}".contains($0) } == true
        return typed.split { !$0.isNumber }.first.flatMap { Int($0) }.map { isBelow ? -$0 : $0 }
    }
}
