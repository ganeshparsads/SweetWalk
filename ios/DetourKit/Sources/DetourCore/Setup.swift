import Foundation

/// The boards of setup. Their numbers are in people's files, for whoever closes the app halfway, so a number keeps its meaning and a new board gets a new one.
/// 3 used to ask about walking or biking. The start board does that now, and whoever stopped there goes on with what comes next.
/// 4 was a board of its own about the large model that picks. The question has a new one now, 13, and whoever stopped on the old one goes on with that, or with the last where there's nobody to ask.
public enum Setup: Int, CaseIterable, Sendable {
    case hello = 0, out = 1, instead = 2, limits = 3
    /// How it works, in three.
    case start = 5, walk = 6, after = 7
    /// Whether they want a goal at all, and only then which.
    case wantsGoal = 8, goals = 9
    case ready = 10
    /// The sign-in, and what's different for a guest.
    case door = 11, guest = 12
    /// Whether a large model may help to choose. Only where there's one to ask, and right before the last.
    case better = 13
    /// What's off until somebody wants it: a weekly budget, their walks in Apple Health, and the coach. Only where there's any of it, and not for a guest.
    case extras = 14

    /// How somebody comes in. `plain` is a copy that can't sign anybody in, and there the large name is the first board. Everywhere else it's for whoever has just signed in.
    public enum Way: CaseIterable, Sendable { case plain, member, guest }
    /// In the order they come. Goals are only shown after a yes.
    public static func order(goals: Bool, way: Way = .plain, picks: Bool = false, extras: Bool = false) -> [Setup] {
        (way == .plain ? [.hello] : way == .member ? [.door, .hello] : [.door, .guest]) + [.start, .walk, .after, .out, .wantsGoal] + (goals ? [.goals] : []) + [.instead, .limits] + (picks ? [.better] : []) + (extras && way != .guest ? [.extras] : []) + [.ready]
    }
    /// How it works lies side by side, so a finger slides from one of these to the next and back.
    public static let sideBySide: [Setup] = [.start, .walk, .after]
    /// Which of them it is once a finger lets go, after it has moved this one by so much of its width. To the left is on, and a fifth of the way is enough. Before the first and after the last there's nothing to slide to.
    public func landing(after share: Double) -> Setup {
        guard let i = Self.sideBySide.firstIndex(of: self), abs(share) >= 0.2 else { return self }
        let to = i + (share < 0 ? 1 : -1); return Self.sideBySide.indices.contains(to) ? Self.sideBySide[to] : self
    }
    /// The one after this, or the one before it.
    public func step(_ by: Int, goals: Bool, way: Way = .plain, picks: Bool = false, extras: Bool = false) -> Setup? {
        // Whatever is up is always one of them. The board for guests is only up for a guest, and the large name for nobody who is one.
        let way = self == .guest || self == .door && way == .plain ? .guest : [.hello, .extras].contains(self) && way == .guest ? .member : way
        let all = Self.order(goals: goals || self == .goals, way: way, picks: picks || self == .better, extras: extras || self == .extras), i = all.firstIndex(of: self)! + by
        // Nobody goes back to being asked to sign in once they have.
        return all.indices.contains(i) && !(way == .member && all[i] == .door) ? all[i] : nil
    }
    /// For the blocks at the top. A part with more than one board fills up a share at a time, so every board moves them. The first board and the last have none.
    public func howFar(picks: Bool = false, extras: Bool = false) -> HowFar? {
        let last = 1 + (picks ? 1.0 : 0) + (extras ? 1 : 0)
        let (part, filled): (Int, Double) = switch self {
        case .hello, .ready, .door, .guest: (0, 0)
        case .start: (1, 1 / 3); case .walk: (1, 2 / 3); case .after: (1, 1)
        case .out: (2, 1)
        case .wantsGoal: (3, 1 / 3); case .goals: (3, 2 / 3); case .instead: (3, 1)
        case .limits: (4, 1 / last); case .better: (4, extras ? 2 / last : 1); case .extras: (4, 1)
        }
        return part == 0 ? nil : HowFar(part: part, filled: filled, of: 4, page: Self.sideBySide.firstIndex(of: self).map { $0 + 1 })
    }
    /// Where whoever closed the app halfway goes on. In a file from before that was written down, what they'd picked says it.
    /// Whoever is in front of the first board and could sign in is asked that first, and a copy that can't sign anybody in never asks.
    /// Nobody gets past the question about the large model without an answer, and where there's nobody to ask it isn't asked.
    public static func goesOn(_ stall: Stall, way: Way, picks: Bool = false, extras: Bool = false) -> Setup {
        let board = goesOn(stall)
        if picks && board == .ready && stall.isUnasked { return .better }
        if !picks && board == .better || !(extras && way != .guest) && board == .extras { return .ready }
        return way == .guest && board == .hello ? .door : way != .guest && [.door, .guest].contains(board) ? .hello : board
    }
    public static func goesOn(_ stall: Stall) -> Setup {
        if let board = stall.reached.flatMap({ $0 == 4 ? .ready : Setup(rawValue: $0) }) { return board }
        return !stall.habits.isEmpty ? .instead : !stall.list.isEmpty ? .out : .hello
    }
}

/// Which part of setup this is, how much of it is full, and how many parts there are.
public struct HowFar: Equatable, Sendable {
    public let part: Int, filled: Double, of: Int
    /// Which of the boards about how it works this is. They're one part, so without this all three would sound the same.
    public var page: Int?
    public var spoken: String { page.map { say("Part \(part) of \(of), page \($0) of \(Setup.sideBySide.count)") } ?? say("Part \(part) of \(of)") }
    /// How full one of the blocks is: the ones behind all the way, and the ones ahead not at all.
    public func share(of block: Int) -> Double { block < part ? 1 : block == part ? filled : 0 }
}

extension Stall {
    /// Passing "Instead of" takes back what was picked on that board, and leaves the habit a goal is about: that was said on the one before.
    public mutating func passInstead(calendar: Calendar) { trade(named: goals.compactMap(\.habit), calendar: calendar) }
    /// The app hasn't chosen anything for them yet, so the first time it does, that's what setup was for.
    public var isFirst: Bool { last == nil }
}
