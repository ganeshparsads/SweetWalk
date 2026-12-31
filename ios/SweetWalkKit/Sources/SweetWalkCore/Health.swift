import Foundation
import Synchronization

// Finished walks for Apple Health, so that other apps can count them. What's in here decides which walks go in, when, and with what. For that it only has to know that something was measured, when, and by what. How much it was is for whoever turns that on, see `Walked`.

/// A finished walk the way Health gets it: from setting off to "I'm there".
public struct Workout: Equatable, Sendable {
    public var id: UUID, way: Way, from, to: Date
    public init(id: UUID, way: Way, from: Date, to: Date) { self.id = id; self.way = way; self.from = from; self.to = to }
}
/// What a phone or a watch measures on the way by itself. These three and the workout are all that iOS is ever asked for.
public enum Measure: String, CaseIterable, Sendable { case steps, distance, energy }
extension Workout {
    /// What may go in with it. A phone in somebody's pocket on a bike counts steps that nobody took, and the distance it measures is for walking and running.
    public var measures: [Measure] { way == .bike ? [.energy] : Measure.allCases }
}

/// Something that's in Health already: what it's about, who measured it and when. How much it was stays in there.
public struct Measured: Equatable, Identifiable, Sendable {
    public var id: UUID, what: Measure, source: String, from, to: Date
    /// Somebody typed it in, so nothing has measured it.
    public var isTyped: Bool
    public init(id: UUID = UUID(), _ what: Measure, by source: String, from: Date, to: Date, isTyped: Bool = false) { self.id = id; self.what = what; self.source = source; self.from = from; self.to = to; self.isTyped = isTyped }
}

extension Workout {
    /// What was measured can end a moment after the tap that says they're there.
    static let edge = 60.0
    /// Phone and watch save what they've measured in batches, so the last of it can come minutes later. After this long the walk goes in with what there is.
    public static let patience = 900.0

    /// What goes in with it: whatever lies inside of these minutes, and of each kind only what one of them measured. A phone and a watch both count the same steps.
    public func picks(_ all: [Measured]) -> [Measured] {
        measures.flatMap { what in
            let mine = Dictionary(grouping: all.filter { $0.what == what && !$0.isTyped && $0.from > from && $0.to <= to + Self.edge }, by: \.source)
            func covers(_ it: [Measured]) -> Double { it.reduce(0) { $0 + $1.to.timeIntervalSince($1.from) } }
            // The one that measured the most of the way. When it's the same, it's always the same one.
            return mine.max { a, b in (covers(a.value), b.key) < (covers(b.value), a.key) }?.value ?? []
        }
    }
    /// Whether nothing more is on its way: whatever was measured at all was measured until about the end.
    func isAllThere(_ all: [Measured]) -> Bool {
        let ends = measures.compactMap { what in all.filter { $0.what == what && !$0.isTyped }.map(\.to).max() }
        return !ends.isEmpty && ends.allSatisfy { $0 >= to - 2 * Self.edge }
    }
}

extension Stall.Slice {
    /// Nil for one that Health shouldn't hear of. "I'm there" a minute after setting off is somebody trying the app out, and hours after it somebody who had forgotten about it. Nobody knows when either of them walked.
    var workout: Workout? {
        guard let since, minutes > 0 else { return nil }
        let took = when.timeIntervalSince(since), way = Double(minutes) * 60
        return took >= max(60, way / 2) && took <= way * 2 + 900 ? Workout(id: id, way: spot?.way ?? .foot, from: since, to: when) : nil
    }
}

/// What somebody has said about their walks and Health, and from when on they go in.
struct IntoHealth: Codable, Equatable, Sendable { var isOn: Bool, from: Date }

/// What may be asked after a finished walk. Never two things after the same one. `plus` is whether they'd like their walks planned for them.
public enum AfterAWalk: String, Codable, Sendable { case health, signIn, plus }
/// Which question that walk has, and how often that has come up by itself, on a board of its own.
struct Turn: Codable, Equatable, Sendable { var walk: UUID, what: AfterAWalk, boards: Int? = nil }

extension Stall {
    /// Walks go into Health because somebody has said so, and not before.
    public var putsInHealth: Bool { intoHealth?.isOn == true }
    /// Some of what's in Health came from here, and it stays there whatever becomes of it here.
    public var hasWalksInHealth: Bool { crate.contains { $0.isInHealth == true } }
    /// Yes or no, on the board that asks or with the switch. With the first yes the walk goes in that it was asked after, and after that only new ones.
    public mutating func putInHealth(_ on: Bool, now: Date) {
        guard on != intoHealth?.isOn else { return }
        intoHealth = IntoHealth(isOn: on, from: intoHealth == nil ? crate.last?.when ?? now : now)
    }
    /// The next walk that has to go in. Nil when there's none.
    public func toHealth(now: Date) -> Workout? {
        guard isPractice != true, let intoHealth, intoHealth.isOn else { return nil }
        return crate.lazy.filter { $0.isInHealth != true && $0.when >= intoHealth.from && $0.when <= now }.compactMap(\.workout).first
    }
    public mutating func isInHealth(_ walk: UUID) { if let i = crate.firstIndex(where: { $0.id == walk }) { crate[i].isInHealth = true } }

    /// The one question there is after this walk, if any. Health comes first, signing in is for the next finished walk, and the plan is never for the first one, and only for one that was worth it.
    /// It's about every walk to come, so one that's too short for Health is reason enough to ask.
    /// `hasHealth` is whether this copy can put walks in there, and `maySignIn` whether there's still somebody to ask about signing in. `hasPlans` is whether this copy can plan walks for them. Whoever has said "Not now" about the plan isn't asked again.
    public func asksAfterAWalk(hasHealth: Bool, maySignIn: Bool, hasPlans: Bool = false) -> AfterAWalk? {
        guard isPractice != true, let last = crate.last else { return nil }
        let isDue: [AfterAWalk: Bool] = [.health: hasHealth && intoHealth == nil, .signIn: maySignIn, .plus: hasPlans && maySeePlus && rhythm == nil && passedPlus != true && last.worthIt == true && crate.count > 1]
        // What came up after a walk keeps it, and once that's answered nothing else comes in its place.
        if let turn, turn.walk == last.id { return isDue[turn.what] == true ? turn.what : nil }
        let due = [AfterAWalk.health, .signIn, .plus].filter { isDue[$0] == true }
        return due.first { $0 != turn?.what } ?? due.first
    }
    /// That question is on a board now. `byItself` is when it has that board for itself, and nobody opened it.
    public mutating func cameUp(_ what: AfterAWalk, byItself: Bool = false) {
        guard let last = crate.last else { return }
        var now = turn?.walk == last.id ? turn! : Turn(walk: last.id, what: what)
        if byItself, now.what == what { now.boards = (now.boards ?? 0) + 1 }
        turn = now
    }
    /// It comes up by itself after a walk, and once more when the app was closed before there was an answer. From then on it only stands on Profile.
    public var mayComeUpByItself: Bool { (turn?.walk == crate.last?.id ? turn?.boards ?? 0 : 0) < 2 }
}

extension Words {
    /// What goes in there, and what for.
    public var whatHealthGets: String { say("Other apps can count a walk once it's in Apple Health. The steps, distance and calories measured on the way go in with it.") }
    /// The same over the switch, or what's in its way. iOS says whether walks may be put in, and never whether anything may be read, so nothing here is about that.
    public func health(_ s: Stall, _ leave: Lets.Leave) -> String {
        if s.putsInHealth { return leave == .no ? say("Health isn't taking walks from Sweet Walk. To change that, open the Health app, tap your profile, then Apps, then Sweet Walk.") : whatHealthGets }
        return s.hasWalksInHealth ? "\(whatHealthGets) \(say("The walks that are in there stay."))" : whatHealthGets
    }
    /// For whoever erases everything. Nil when nothing from here is in there.
    public func leftInHealth(_ s: Stall) -> String? { s.hasWalksInHealth ? say("Your walks in Apple Health stay there. To remove them, open the Health app, tap your profile, then Apps, then Sweet Walk, and delete its data.") : nil }
}

/// Apple Health, as much of it as this needs. The real one is `AppleHealth`. A test and a staged board bring one in memory, so neither ever sees anybody's.
public protocol Health: Sendable {
    /// Whether walks may be put in there. iOS keeps it to itself whether anything may be read.
    func leave() async -> Lets.Leave
    /// iOS's own sheet. It only ever comes up once, however often this is asked.
    func ask() async
    /// The same sheet for somebody who only wants to see these. It asks to read them and nothing else, and it comes up once for each.
    func ask(toRead what: Set<Measure>) async
    /// What was measured in these minutes, of these kinds. Nil when Health can't be read right now, which it can't while the phone is locked.
    func measured(_ what: [Measure], on walk: Workout) async -> [Measured]?
    /// How much these are together, of each kind. Nil when they can't be read right now.
    func sums(of these: [Measured]) async -> [Measure: Double]?
    /// Puts it in, with exactly these. Once more is the same walk and not a second one. Whether it's in there.
    func put(_ walk: Workout, with these: [Measured]) async -> Bool
}
extension Health {
    public func measured(on walk: Workout) async -> [Measured]? { await measured(walk.measures, on: walk) }
    /// Puts a walk in as soon as everything about it is there. False when it has to be tried again later.
    public func take(_ walk: Workout, now: Date) async -> Bool {
        guard await leave() == .yes, let all = await measured(on: walk) else { return false }
        guard walk.isAllThere(all) || now.timeIntervalSince(walk.to) >= Workout.patience else { return false }
        return await put(walk, with: walk.picks(all))
    }
}

#if DEBUG
/// Health in memory, for tests and staged boards. Never part of a release.
public final class Logbook: Health {
    private struct Kept { var leave: Lets.Leave, isLocked = false, isBusy = false, asked = 0, looks = 0, walks: [UUID: (walk: Workout, with: [Measured])] = [:], reads: [Set<Measure>] = [], measured: @Sendable (Workout) -> [Measured] }
    private let kept: Mutex<Kept>, agrees: Bool
    /// `agrees` is what somebody says on iOS's sheet, and `measured` what a phone has saved by the time it's looked at.
    public init(_ leave: Lets.Leave = .unasked, agrees: Bool = true, measured: @escaping @Sendable (Workout) -> [Measured] = Logbook.everything) { kept = Mutex(Kept(leave: leave, measured: measured)); self.agrees = agrees }
    /// By the name a staged board is started with.
    public convenience init?(_ name: String?) {
        guard let (leave, agrees) = ["unasked": (Lets.Leave.unasked, true), "refuses": (.unasked, false), "yes": (.yes, true), "refused": (.no, true)][name ?? ""] else { return nil }
        self.init(leave, agrees: agrees)
    }
    /// One of each, from just after setting off until they're there.
    public static let everything: @Sendable (Workout) -> [Measured] = { walk in Measure.allCases.map { Measured($0, by: "phone", from: walk.from + 1, to: walk.to) } }

    public var walks: [Workout] { kept.withLock { $0.walks.values.map(\.walk).sorted { $0.from < $1.from } } }
    public func went(with walk: UUID) -> [Measured]? { kept.withLock { $0.walks[walk]?.with } }
    /// What somebody was asked to let it read, each time.
    public var reads: [Set<Measure>] { kept.withLock { $0.reads } }
    /// How often iOS's sheet came up, and how often anything was read.
    public var asked: Int { kept.withLock { $0.asked } }
    public var looks: Int { kept.withLock { $0.looks } }
    public var isLocked: Bool { get { kept.withLock { $0.isLocked } } set { kept.withLock { $0.isLocked = newValue } } }
    /// Whether iOS is too busy to bring up its sheet. It says so after ten seconds, and nobody has been asked.
    public var isBusy: Bool { get { kept.withLock { $0.isBusy } } set { kept.withLock { $0.isBusy = newValue } } }
    public func measures(_ now: @escaping @Sendable (Workout) -> [Measured]) { kept.withLock { $0.measured = now } }

    public func leave() async -> Lets.Leave { kept.withLock { $0.leave } }
    public func ask() async { kept.withLock { if !$0.isBusy, $0.leave == .unasked { $0.asked += 1; $0.leave = agrees ? .yes : .no } } }
    public func ask(toRead what: Set<Measure>) async { kept.withLock { $0.reads.append(what) } }
    public func measured(_ what: [Measure], on walk: Workout) async -> [Measured]? { kept.withLock { $0.looks += 1; return $0.isLocked ? nil : agrees ? $0.measured(walk).filter { what.contains($0.what) } : [] } }
    /// A hundred steps and four calories for every minute. Whoever says no to iOS has nothing to read, and iOS doesn't say why.
    public func sums(of these: [Measured]) async -> [Measure: Double]? {
        guard !isLocked else { return nil }
        return these.reduce(into: [:]) { $0[$1.what, default: 0] += ($1.to.timeIntervalSince($1.from) / 60).rounded() * ($1.what == .steps ? 100 : $1.what == .energy ? 4 : 70) }
    }
    public func put(_ walk: Workout, with these: [Measured]) async -> Bool { kept.withLock { $0.walks[walk.id] = (walk, these); return true } }
}
#endif
