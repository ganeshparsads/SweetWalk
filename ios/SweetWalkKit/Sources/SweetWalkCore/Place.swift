import Foundation

/// Somewhere you've been. Everything here is worked out from the crate, so there's only one record of where you went.
public struct Place: Equatable, Identifiable, Sendable {
    /// How well you know it. It comes from separate days there, and it never goes down.
    public enum Known: Int, Comparable, CaseIterable, Sendable {
        case met, familiar, regular
        public static func < (a: Known, b: Known) -> Bool { a.rawValue < b.rawValue }
        init(days: Int) { self = days >= 4 ? .regular : days >= 2 ? .familiar : .met }
    }
    public var id, name: String
    /// Missing if two places had this name before Sweet Walk kept locations.
    public var at: Dot?
    public var site: String?
    public var trail: Trail?
    public var known: Known
    /// What you usually go there for.
    public var usual: String
    /// And the color that has.
    public var purpose: Purpose { visits.first { $0.words == usual }?.purpose ?? visits.first { $0.with == $0.words }?.purpose ?? .walk }
    /// Newest first.
    public var visits: [Stall.Slice]
    /// What turned up there, once each.
    public var spotted: [Tip]
    /// And what they found there by themselves.
    public var own: [String] = []
}

extension Stall {
    /// Newest first.
    public func places(calendar: Calendar) -> [Place] {
        var order: [String] = [], visits: [String: [Slice]] = [:]
        let homes = addresses()
        for slice in crate.reversed() {
            let id = homes[slice.id]!
            if visits[id] == nil { order.append(id) }
            visits[id, default: []].append(slice)
        }
        return order.map { id in
            let there = visits[id]!, words = there.map { $0.with == $0.words ? SweetWalkCore.say("a walk with \($0.words)") : $0.words }
            let most = Dictionary(grouping: words, by: { $0 }).mapValues(\.count), usual = words.max { most[$0]! < most[$1]! }!
            let spotted: [Tip] = there.flatMap(\.spotted).reduce(into: []) { all, tip in if !all.contains(where: { $0.thing == tip.thing }) { all.append(tip) } }
            return Place(id: id, name: there[0].place, at: there.lazy.compactMap(\.spot?.at).first ?? Self.dot(in: id), site: there.lazy.compactMap(\.spot?.site).first, trail: there.lazy.compactMap(\.trail).first,
                         known: .init(days: Set(there.map { calendar.startOfDay(for: $0.when) }).count), usual: usual, visits: there,
                         spotted: spotted, own: there.flatMap(\.own).reduce(into: []) { all, find in if !(spotted.map(\.thing) + all).contains(where: { Self.isSame($0, find) }) { all.append(find) } })
        }
    }
    public func place(at spot: Spot, calendar: Calendar) -> Place? { places(calendar: calendar).first { $0.id == spot.key } }
    /// A key ends in where the place is, to about a hundred meters.
    static func dot(in key: String) -> Dot? {
        guard let mark = key.lastIndex(of: "@") else { return nil }
        let parts = key[key.index(after: mark)...].split(separator: ",").compactMap { Double($0) }
        return parts.count == 2 ? Dot(parts[0], parts[1]) : nil
    }
}
