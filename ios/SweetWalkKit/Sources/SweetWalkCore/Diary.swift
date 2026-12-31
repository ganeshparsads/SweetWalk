import Foundation
import Synchronization

// A plan in their own calendar. The app writes one event for it and touches no other, and that one only for as long as it still looks the way it was written.

/// What stands there about a plan.
public struct Entry: Codable, Hashable, Sendable {
    /// The place, and its address if the map gave one. With that and the spot itself the calendar can say when to leave.
    public var title, place: String, at: Dot, from, to: Date, note: String
    /// There's something on it that this app never puts there, such as other people, or that it's every week.
    public var hasMore = false
    public init(title: String, place: String, at: Dot, from: Date, to: Date, note: String) { self.title = title; self.place = place; self.at = at; self.from = from; self.to = to; self.note = note }
    /// Nobody has changed it since. Some calendars keep only the minute, or break lines of their own accord.
    public func isStill(_ written: Entry) -> Bool {
        func same(_ a: String, _ b: String) -> Bool { a.split(whereSeparator: \.isWhitespace) == b.split(whereSeparator: \.isWhitespace) }
        return !hasMore && same(title, written.title) && same(place, written.place) && same(note, written.note) && abs(from.timeIntervalSince(written.from)) < 60 && abs(to.timeIntervalSince(written.to)) < 60
    }
}

/// What was written about a plan, and whose it is now. It's kept until the plan is over, so exactly that event can be moved or taken out again.
public struct Noted: Codable, Equatable, Sendable {
    public enum Whose: Codable, Equatable, Sendable {
        /// It's ours, and goes by this name in there.
        case ours(String)
        /// They put it in on Apple's sheet, or have changed it since. Either way it isn't touched again.
        case theirs
        /// It isn't in there: they've taken it out, or there's no calendar to write in.
        case out
    }
    public var plan: Outing.ID, spot: String, entry: Entry, whose: Whose
    init(_ jot: Jot, _ whose: Whose) { plan = jot.plan; spot = jot.spot; entry = jot.entry; self.whose = whose }

    /// What it goes by in their calendar. Nil when it isn't ours, or isn't in there.
    public var name: String? { if case .ours(let name) = whose { name } else { nil } }
    /// What else they have on. The plan's own event isn't in the way of another time for it.
    public func besides(_ busy: [DateInterval]) -> [DateInterval] {
        guard case .ours = whose, let own = busy.firstIndex(where: { abs($0.start.timeIntervalSince(entry.from)) < 60 && abs($0.end.timeIntervalSince(entry.to)) < 60 }) else { return busy }
        var rest = busy; rest.remove(at: own); return rest
    }
}
/// The next thing to do in there: write what a plan says now, over what was written before if there's something, or take that out.
public struct Jot: Equatable, Sendable {
    var plan: Outing.ID, spot: String, entry: Entry
    public var old: Noted?, isGone = false
}

/// A calendar, as much of one as this needs. The phone's own is behind `OnPhone`. A test and a staged board bring a list in memory, so neither ever sees anybody's.
public protocol Diary: Sendable {
    /// They've said it may be read, and then it may be written in.
    var isOpen: Bool { get }
    /// The event that goes by this name, as it is now. A calendar that's synced can give it another one, so then it's the one that looks exactly like what was written. Nil when it's gone.
    func find(_ name: String, like written: Entry) async -> (name: String, entry: Entry)?
    /// A new event, or that one changed. What it's called, or nil when there's nowhere to write.
    func write(_ entry: Entry, over name: String?) async -> String?
    func remove(_ name: String) async -> Bool
    /// Apple's own sheet with everything filled in. It asks for no permission, and nothing in the calendar can be seen from here. Whether they've put it in.
    @MainActor func offer(_ entry: Entry) async -> Bool
}
extension Diary {
    /// Does it, and says what's true from then on. An event they've changed is left as it is.
    public func take(_ jot: Jot) async -> Noted? {
        guard let old = jot.old else { return Noted(jot, await write(jot.entry, over: nil).map(Noted.Whose.ours) ?? .out) }
        var left = old; left.whose = .theirs
        guard isOpen, case .ours(let name) = old.whose else { return left }
        guard let now = await find(name, like: old.entry) else { left.whose = .out; return left }
        guard now.entry.isStill(old.entry) else { return left }
        if jot.isGone { return await remove(now.name) ? nil : left }
        return await write(jot.entry, over: now.name).map { Noted(jot, .ours($0)) } ?? left
    }
}

extension Stall {
    /// What has to be done in their calendar for it to say what the plan says. Nil when it does. `isOpen` is whether it may be written in.
    public func toNote(_ words: Words, isOpen: Bool, now: Date) -> Jot? {
        if let old = takeOut?.first(where: { !isOver($0, now) }) { return Jot(plan: old.plan, spot: old.spot, entry: old.entry, old: old, isGone: true) }
        return toNoteHere(words, isOpen: isOpen, now: now) ?? upcoming.lazy.compactMap { $0.plan.flatMap { about($0.id)?.toNoteHere(words, isOpen: isOpen, now: now) } }.first
    }
    /// The same for the one that's up.
    private func toNoteHere(_ words: Words, isOpen: Bool, now: Date) -> Jot? {
        let plan = held, old = noted
        if let old, case .ours = old.whose, old.plan != plan?.id, !isOver(old, now) { return Jot(plan: old.plan, spot: old.spot, entry: old.entry, old: old, isGone: true) }
        guard let plan else { return nil }
        let entry = words.entry(plan, run)
        guard let old, old.plan == plan.id else { return isOpen ? Jot(plan: plan.id, spot: plan.spot.key, entry: entry) : nil }
        if case .ours = old.whose, old.entry != entry { return Jot(plan: plan.id, spot: plan.spot.key, entry: entry, old: old) }
        return nil
    }
    /// A plan that's on, also while the weather is in its way or they're out for it.
    private var held: Outing? { if case .walking(let o, _) = phase { o } else { plan } }
    /// They went, or its time has gone. Then it stays in there, as something that was.
    func isOver(_ old: Noted, _ now: Date) -> Bool { old.entry.to <= now || crate.contains { $0.id == old.plan } }
    /// What came of one of those. Writing can take a moment, so by now another walk may be up, or that one is off. Then what was written for it comes out again.
    public mutating func note(_ new: Noted?, for jot: Jot) {
        if jot.isGone, let i = takeOut?.firstIndex(where: { $0 == jot.old }) { takeOut!.remove(at: i); if takeOut!.isEmpty { takeOut = nil }; return }
        if jot.plan == held?.id || jot.old != nil && jot.old == noted { noted = new; return }
        if on(jot.plan, { $0.noted = new }) == nil { letGo(of: new) }
    }
    /// They've put a plan in themselves.
    public mutating func putIn(_ entry: Entry, for id: Outing.ID? = nil) {
        if let id, id != held?.id { on(id) { $0.putIn(entry) }; return }
        if let held { noted = Noted(Jot(plan: held.id, spot: held.spot.key, entry: entry), .theirs) }
    }
    /// Everything that's in there about a walk they've planned.
    public var allNoted: [Noted] { [noted].compactMap(\.self) + upcoming.compactMap(\.noted) + (takeOut ?? []) }
    /// Whether the plan that's up is in their calendar.
    public var isNoted: Bool { noted.map { $0.plan == held?.id && $0.whose != .out } ?? false }
    /// Something about a plan that isn't one any more, which only they can take out.
    var isLeftIn: Bool { noted.map { $0.whose == .theirs && $0.plan != held?.id } ?? false }
}

#if DEBUG
/// A calendar in memory, for tests and staged boards. Never part of a release.
public final class Jotter: Diary {
    private let events: Mutex<[String: Entry]>, open: Mutex<Bool>, sheet: @MainActor @Sendable (Entry) async -> Bool, takes: Duration
    /// `takes` is how long each change takes, because a real one can be slow.
    public init(isOpen: Bool = true, _ theirs: [String: Entry] = [:], takes: Duration = .zero, sheet: @escaping @MainActor @Sendable (Entry) async -> Bool = { _ in false }) { events = Mutex(theirs); open = Mutex(isOpen); self.sheet = sheet; self.takes = takes }
    public var isOpen: Bool { get { open.withLock { $0 } } set { open.withLock { $0 = newValue } } }
    /// Everything that's in there, by name. A test changes something the way they would.
    public var all: [String: Entry] { get { events.withLock { $0 } } set { events.withLock { $0 = newValue } } }
    public func find(_ name: String, like written: Entry) async -> (name: String, entry: Entry)? { all[name].map { (name, $0) } ?? all.first { $0.value.isStill(written) }.map { ($0.key, $0.value) } }
    public func write(_ entry: Entry, over name: String?) async -> String? { try? await Task.sleep(for: takes); let name = name ?? "event \(UUID())"; events.withLock { $0[name] = entry }; return name }
    public func remove(_ name: String) async -> Bool { try? await Task.sleep(for: takes); return events.withLock { $0.removeValue(forKey: name) } != nil }
    public func offer(_ entry: Entry) async -> Bool { await sheet(entry) }
}
#endif
