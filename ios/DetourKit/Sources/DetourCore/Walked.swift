import Foundation

// Steps and calories from Apple Health, for whoever turns them on. What's in here decides which walks count, what may be shown, and how it's said.
// How much it was is read again each time it's shown. It's never saved, and nothing that's suggested, no goal and no streak goes by it.

/// The two that somebody can have shown to them. Each is a switch of its own, and both are off until they turn them on.
public enum Figure: String, Codable, CaseIterable, Sendable {
    case steps, calories
    /// What that is in Health.
    public var measure: Measure { self == .steps ? .steps : .energy }
    public var name: String { self == .steps ? say("Steps") : say("Calories") }
}

/// What was measured on one walk, or on several. It can't be saved or sent as it is, and that's on purpose.
public struct Walked: Equatable, Sendable {
    public private(set) var figures: [Figure: Int] = [:]
    /// How many walks that's from.
    public private(set) var walks = 0
    public init() {}
    /// Nothing counts as nothing measured: a phone that was left at home has no zero to show.
    public init(_ sums: [Figure: Double]) { figures = sums.mapValues { Int($0.rounded()) }.filter { $0.value > 0 }; walks = figures.isEmpty ? 0 : 1 }
    public static func + (a: Walked, b: Walked) -> Walked { var sum = a; sum.figures.merge(b.figures, uniquingKeysWith: +); sum.walks += b.walks; return sum }
    public var isEmpty: Bool { figures.isEmpty }
    public var orNil: Walked? { isEmpty ? nil : self }
    /// Only these, for somebody who has turned one of them off, or adds only one to a picture.
    public func only(_ some: Set<Figure>) -> Walked { var it = self; it.figures = figures.filter { some.contains($0.key) }; if it.isEmpty { it.walks = 0 }; return it }
}

extension Stall {
    /// What they've turned on.
    public var shows: Set<Figure> { showing ?? [] }
    public mutating func show(_ figure: Figure, _ on: Bool) { var all = shows; if on { all.insert(figure) } else { all.remove(figure) }; showing = all }
    /// This week's walks that Health may know something about, and this one, whenever it was. Only walks with Sweet Walk count, never the whole day, and practice isn't one.
    public func toCount(now: Date, calendar: Calendar, and walk: UUID? = nil) -> [Workout] {
        guard isPractice != true, let monday = Week.days(of: now, calendar: calendar).first else { return [] }
        return crate.filter { $0.id == walk || $0.when >= monday && $0.when <= now }.compactMap(\.workout)
    }
    /// Whether that's one of them. "I'm there" right after setting off isn't.
    public func isCounted(_ walk: UUID) -> Bool { isPractice != true && crate.contains { $0.id == walk && $0.workout != nil } }
}

extension Health {
    /// What was measured on this walk, of what they've turned on. Nil while it can't be read or more is still on its way, so a number doesn't go up while somebody looks at it.
    /// It's the same samples that go in with the walk, so what's here and what's in Health never differ.
    public func walked(on walk: Workout, _ figures: Set<Figure>, now: Date) async -> Walked? {
        let what = walk.measures.filter { m in figures.contains { $0.measure == m } }
        guard !what.isEmpty else { return Walked() }
        guard let all = await measured(what, on: walk) else { return nil }
        guard walk.isAllThere(all) || now.timeIntervalSince(walk.to) >= Workout.patience else { return nil }
        let picked = walk.picks(all); guard !picked.isEmpty else { return Walked() }
        guard let sums = await sums(of: picked) else { return nil }
        return Walked(Dictionary(uniqueKeysWithValues: figures.compactMap { f in sums[f.measure].map { (f, $0) } }))
    }
}

extension Words {
    /// "19,100", the way they write numbers.
    public func number(_ n: Int) -> String { n.formatted(.number.locale(locale)) }
    /// "2,300 steps".
    public func counted(_ figure: Figure, _ n: Int) -> String {
        switch figure {
        case .steps: n == 1 ? say("1 step") : say("\(number(n)) steps")
        case .calories: n == 1 ? say("1 calorie") : say("\(number(n)) calories")
        }
    }
    /// "2,300 steps", "95 calories".
    func each(_ walked: Walked) -> [String] { Figure.allCases.compactMap { f in walked.figures[f].map { counted(f, $0) } } }
    /// "2,300 steps and 95 calories". Nil when there are none.
    public func counted(_ walked: Walked) -> String? {
        let all = each(walked)
        return switch all.count { case 0: nil; case 1: all[0]; default: say("\(all[0]) and \(all[1])") }
    }
    /// Under "How was it?"
    public func onThisWalk(_ walked: Walked) -> String? { counted(walked).map { say("\($0) on this walk.") } }
    /// What the numbers are about. Nobody walks calories, so by themselves they're only "on" it.
    public func about(_ walked: Walked) -> String { walked.figures[.steps] == nil ? say("On Sweet Walk") : say("Walked on Sweet Walk") }
    public func thisWeek(_ walked: Walked) -> String { walked.walks == 1 ? say("This week, from one walk.") : say("This week, from \(walked.walks) walks.") }
    /// The row in Settings: what's shown, and whether finished walks go in. They only do where iOS lets them, whatever the switch says.
    public func appleHealth(_ s: Stall, _ leave: Lets.Leave) -> String {
        let shown = switch (s.shows.contains(.steps), s.shows.contains(.calories)) { case (true, true): say("Steps and calories"); case (true, false): Figure.steps.name; case (false, true): Figure.calories.name; default: "" }
        return switch (shown.isEmpty, s.putsInHealth && leave == .yes) { case (true, true): say("Saves your walks"); case (true, false): say("Off"); case (false, true): say("\(shown). Saves your walks"); case (false, false): shown }
    }
}
