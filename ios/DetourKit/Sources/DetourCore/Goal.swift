import Foundation

/// What someone wants more of. Up to three, each with a number they set, counted by the week, and only on this phone.
public enum Goal: String, Codable, CaseIterable, Sendable {
    case outFiveDays, minutesOut, scrollLess, orderLess, withAFriend, somewhereNew
    public static let most = 3

    public var name: String {
        switch self {
        case .outFiveDays: say("Days out")
        case .minutesOut: say("Minutes out")
        case .scrollLess: say("Less screen time")
        case .orderLess: say("Order in less")
        case .withAFriend: say("More friend time")
        case .somewhereNew: say("See somewhere new")
        }
    }
    /// The same on their own page. Where the number is the goal, that's what it's called.
    public func title(_ n: Int) -> String { switch self { case .outFiveDays: n == 1 ? say("1 day a week") : say("\(n) days a week"); case .minutesOut: say("\(n) minutes a week"); default: name } }
    /// What it's a number of. "2 times" under "LESS TAKEOUT" would say how often they mean to order in, so it's the walks that are counted.
    public func often(_ n: Int) -> String {
        switch self {
        case .outFiveDays: n == 1 ? say("1 day") : say("\(n) days")
        case .minutesOut: say("\(n) minutes")
        case .somewhereNew: n == 1 ? say("1 place") : say("\(n) places")
        case .scrollLess, .orderLess, .withAFriend: n == 1 ? say("1 walk") : say("\(n) walks")
        }
    }
    /// Short enough to paint on a tile.
    public var sign: [String] {
        switch self {
        case .outFiveDays: Lure.halves(say("DAYS OUT"))
        case .minutesOut: Lure.halves(say("MINUTES OUT"))
        case .scrollLess: [say("LESS"), say("SCREEN TIME")]
        case .orderLess: [say("LESS"), say("TAKEOUT")]
        case .withAFriend: [say("MORE"), say("FRIEND TIME")]
        case .somewhereNew: Lure.halves(say("NEW PLACES"))
        }
    }
    /// A shade of plum for each row they stand in, two to a row. A color would say what a walk is for.
    public var paint: Paint { Paint.goalRows[Self.allCases.firstIndex(of: self)! / 2] }
    /// The question over its number, and what counts toward it.
    public var asks: String { switch self { case .outFiveDays: say("How many days a week?"); case .minutesOut: say("How many minutes a week?"); case .somewhereNew: say("How many places a week?"); case .scrollLess, .orderLess, .withAFriend: say("How many walks a week?") } }
    public var means: String {
        switch self {
        case .outFiveDays: say("A day counts once you finish a walk.")
        case .minutesOut: say("Every walk you finish adds its minutes, there and back.")
        case .scrollLess: say("Counts walks you took instead of scrolling, gaming, TV or working on a screen.")
        case .orderLess: say("Counts walks you took instead of ordering in.")
        case .withAFriend: say("Counts walks you took with somebody.")
        case .somewhereNew: say("Counts places you hadn't been to.")
        }
    }
    /// How far the number goes, and what it is until they set it. For every goal there was before, that's what it always was.
    public var scale: Scale { self == .minutesOut ? Scale(10...300, step: 10) : Scale(1...7) }
    public var usual: Int { switch self { case .outFiveDays: 5; case .minutesOut: 90; case .scrollLess, .orderLess: 2; case .withAFriend, .somewhereNew: 1 } }
    /// "3", "3 walks", or "1:30" for ninety minutes.
    public func number(in typed: String) -> Int? { self == .minutesOut ? Scale.minutes(in: typed) : typed.split { !$0.isNumber }.first.map { Int($0) ?? scale.all.upperBound } }

    /// The habit a walk is meant to take the place of. It's one of `Swap.habits`, so it's kept in English.
    public var habit: String? { switch self { case .scrollLess: Swap.onAPhone; case .orderLess: Swap.orderingIn; default: nil } }
    /// Whether a walk instead of this one counts. The TV and the desk are screens as well.
    public func counts(_ habit: String) -> Bool { self == .scrollLess ? [Swap.onAPhone, "TV", "staying at my desk"].contains(habit) : habit == self.habit }
    public var swap: Swap? { habit.map { Swap($0, around: Swap.usualHour(for: $0)) } }

    /// Whether a suggestion would count. Days and minutes are about how often and how long, so no one walk fits them better than another.
    public func fits(_ o: Outing, been: Set<String>) -> Bool {
        switch self {
        case .outFiveDays, .minutesOut, .scrollLess: false
        case .orderLess: o.want.kind == .food
        case .withAFriend: o.friend != nil
        case .somewhereNew: !been.contains(o.spot.key)
        }
    }
    /// How much of it is done, given this week's walks.
    public func done(in walks: [Stall.Slice], calendar: Calendar) -> Int {
        switch self {
        case .outFiveDays: Set(walks.map { Stall.key($0.when, calendar) }).count
        // A walk is kept with the minutes one way.
        case .minutesOut: walks.reduce(0) { $0 + $1.minutes * 2 }
        case .scrollLess, .orderLess: walks.count { $0.tookItsPlace == true && $0.insteadOf.map(counts) == true }
        case .withAFriend: walks.count { $0.with != nil }
        case .somewhereNew: walks.count { $0.wasNew == true }
        }
    }
}

/// What's picked on the board with the goals, and the number each of them is on. One that isn't picked shows its usual number, and setting that picks it.
public struct Aims: Equatable, Sendable {
    public private(set) var goals: [Goal], numbers: [Goal: Int]
    public init(_ goals: [Goal] = [], numbers: [Goal: Int] = [:]) { self.goals = goals; self.numbers = numbers.filter { goals.contains($0.key) } }
    public var isFull: Bool { goals.count >= Goal.most }
    public func has(_ goal: Goal) -> Bool { goals.contains(goal) }
    public func number(for goal: Goal) -> Int { numbers[goal] ?? goal.usual }
    public mutating func tap(_ goal: Goal) { if has(goal) { goals.removeAll { $0 == goal }; numbers[goal] = nil } else if !isFull { goals.append(goal) } }
    public mutating func set(_ goal: Goal, to n: Int) {
        if !has(goal) { tap(goal) }
        if has(goal) { numbers[goal] = goal.scale.within(n) }
    }
}
