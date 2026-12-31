import Foundation

/// The thirteen kinds of label there are. My labels has a place for each from the start, and one that hasn't come yet is there in a single flat tone. A tap says how it comes.
public enum LabelKind: String, CaseIterable, Identifiable, Sendable {
    case first, bike, with, instead, golden, usual, early, cold, local, season, away, found, coach
    public var id: String { rawValue }
    /// A label's name begins with its kind: "with/maya" is one of those for two.
    public init?(_ sticker: Sticker) { self.init(rawValue: String(sticker.id.prefix { $0 != "/" })) }

    /// What's on it before it has come. Nobody knows yet what they'll find, or which season is next for them.
    public var label: String {
        switch self {
        case .first: say("DAY ONE"); case .bike: say("BIKE RIDE"); case .with: say("TWO FOR ONE"); case .instead: say("FAIR TRADE")
        case .golden: say("GOLDEN"); case .usual: say("THE USUAL"); case .early: say("FIRST PICK"); case .cold: say("COLD SNAP")
        case .local: say("LOCAL"); case .season: say("SPRING CROP"); case .away: say("IMPORTED"); case .found: say("FOUND IT"); case .coach: say("TEAM EFFORT")
        }
    }
    /// How it comes.
    public func comes(_ degrees: Degrees) -> String {
        switch self {
        case .first: say("Comes with your very first walk."); case .bike: say("Go by bike."); case .with: say("Go with a friend."); case .instead: say("Let a walk take the place of a habit.")
        case .golden: say("Get there as the sun goes down."); case .usual: say("Go to the same place on four days."); case .early: say("Get there before nine.")
        case .cold: say("Go when it's under \(degrees.write(40))."); case .local: say("Get to know five places."); case .season: say("Go out in a new season.")
        case .away: say("Go out in another town."); case .found: say("Spot something on What's there.")
        case .coach: say("Reach your weekly goal with coach's help.")
        }
    }
    /// The marks on the rim of one that hasn't come yet.
    public static let marks = 15
}
extension Stall {
    /// Every kind in its own place, with the newest label of it once there is one, and all of them behind that.
    public func labels(calendar: Calendar, degrees: Degrees) -> [(kind: LabelKind, got: [Sticker])] {
        let all = Dictionary(grouping: stickers(calendar: calendar, degrees: degrees)) { LabelKind($0) }
        return LabelKind.allCases.map { ($0, (all[$0] ?? []).reversed()) }
    }
}
