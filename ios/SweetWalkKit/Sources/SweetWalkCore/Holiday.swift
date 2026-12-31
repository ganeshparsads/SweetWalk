import Foundation

/// The days most doors are shut, whatever a place says about its week. So on these the sign says to check, and places without a door come first.
public enum Holiday: String, CaseIterable, Sendable {
    case newYear = "New Year's Day", thanksgiving = "Thanksgiving", christmas = "Christmas Day"

    public static func on(_ day: Date, _ calendar: Calendar) -> Holiday? {
        // Somebody whose phone counts the months another way has the same Christmas.
        var gregorian = Calendar(identifier: .gregorian); gregorian.timeZone = calendar.timeZone
        return switch (gregorian.component(.month, from: day), gregorian.component(.day, from: day), gregorian.component(.weekday, from: day)) {
        case (1, 1, _): .newYear
        case (12, 25, _): .christmas
        case (11, 22...28, 5): .thanksgiving   // the fourth Thursday
        default: nil
        }
    }
    /// What a door costs on such a day, next to beliefs that start out about 1 wide each. Plenty are open, so it only leans.
    static let lean = 2.5
}

extension Kind {
    /// Somebody has to open it first. A park is just there. Where a friend is met only the want knows, so ask `Want.hasDoor`.
    public var hasDoor: Bool { self == .garden || !needsLight && self != .seeingSomeone }
    /// Whether it's worth going depends on what's on that day, and no map knows that either.
    public var hasShows: Bool { [.liveMusic, .movies, .theater].contains(self) }
}
extension Stall {
    /// Whether what they've asked for is only on at certain hours.
    func hasShows(_ what: Ask.What?) -> Bool {
        guard let want = what?.want, want.kind != .person else { return false }
        return (firstOfAll(want) ?? Kind.of(want)).hasShows
    }
}

extension Want {
    /// The kind of place it leads to. "A friend" is met at a café, and Maya at a park.
    private var leadsTo: SweetWalkCore.Kind {
        guard kind == .person else { return SweetWalkCore.Kind.of(self) }
        return SweetWalkCore.Kind.named(in: Lookup.rules(for: self).query) ?? .somewhere
    }
    /// Whether somebody has to open it first. A café can be shut, and a park can't.
    public var hasDoor: Bool { leadsTo.hasDoor }
    /// Whether there's nothing to see there after dark. That goes for the park where they meet Maya, too.
    public var needsLight: Bool { leadsTo.needsLight }
    /// The kind its hours go by. Somebody can be met at any hour, unless that's at a place that needs light.
    var hoursLike: SweetWalkCore.Kind { needsLight ? leadsTo : .of(self) }
}
extension Outing { public var hasDoor: Bool { want.hasDoor } }

extension Words {
    /// "It's Christmas Day, so check that they're open." Nothing for a park, and nothing on any other day.
    public func mayBeShut(_ o: Outing, now: Date) -> String? {
        guard !isPractice, o.hasDoor, let holiday = Holiday.on(o.arrive, calendar) else { return nil }
        let name = say(kept: holiday.rawValue)
        return switch calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: o.arrive)).day {
        case 0: say("It's \(name), so check that they're open.")
        case 1: say("Tomorrow is \(name), so check that they're open.")
        default: say("That's \(name), so check that they're open.")
        }
    }
}
