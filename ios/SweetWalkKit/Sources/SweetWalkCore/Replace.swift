import Foundation

// "Change of plan": cancel the walk, put another in its place, or keep it. The old one stays planned until there's a yes to a new one, so whoever goes back has lost nothing.

extension Stall {
    /// The plan that's up is to give way to another. From here on what they look for may be at the same time.
    public mutating func replacesPlan() { replacing = plan?.id }
    /// They'd rather keep it, or are after something else altogether.
    public mutating func keepsPlan() { replacing = nil }
    public var isReplacing: Bool { replaced != nil }
    /// The one that gives way, as long as it's still planned.
    public var replaced: Outing.ID? { planned(replacing)?.id }
    /// The yes to another one is the end of it. Whoever counts on it hears that now and not before, and its order or table is called off.
    mutating func giveWay(_ old: Outing.ID?, now: Date) {
        guard let old, let was = planned(old), plan?.id != old else { return }
        for one in counts(on: was, now: now) { tellItsOff(one.id) }
        drop(old, now: now)
    }
}

extension Words {
    /// Under "Change of plan?": which walk it is, and that no other one is touched.
    public func changing(_ o: Outing, of count: Int, now: Date) -> Trouble {
        Trouble(lines: two(say("CHANGE OF PLAN?")), spoken: say("Change of plan?"), text: "\(o.spot.name), \(when(o.leave, now: now))." + (count > 1 ? " " + say("Your other walks stay as they are.") : ""), note: nil)
    }
    /// The second question comes only when something would be lost. With a new walk in its place that isn't yet.
    public var untilThen: String { say("Nothing changes until you pick another walk.") }
    /// The table or the spot that the helper holds.
    public func givingUp(_ run: Run) -> Trouble {
        run.news?.booking?.isTable == false
            ? Trouble(lines: halves(say("GIVE UP YOUR SPOT?")), spoken: say("Give up your spot?"), text: say("Your spot at \(run.place) goes back to them, and you might not get it again."), note: nil)
            : Trouble(lines: halves(say("GIVE UP THE TABLE?")), spoken: say("Give up the table?"), text: say("Your table at \(run.place) goes back to them, and you might not get it again."), note: nil)
    }
    /// A friend has said yes to a walk of yours. Nil when nobody has, or when it was theirs.
    public func coming(_ all: [Together]) -> Trouble? {
        guard !all.isEmpty, all.allSatisfy({ !$0.isTheirs && $0.state == .isIn }) else { return nil }
        let names = Self.names(all.map(\.name)), big = names.uppercased(with: locale)
        return all.count == 1
            ? Trouble(lines: two(say("\(big) IS COMING")), spoken: say("\(names) is coming"), text: say("\(names) said yes to this walk. We'll let \(names) know it's off."), note: nil)
            : Trouble(lines: two(say("\(big) ARE COMING")), spoken: say("\(names) are coming"), text: say("\(names) said yes to this walk. We'll let them know it's off."), note: nil)
    }
}
