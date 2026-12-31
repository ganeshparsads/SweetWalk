import Foundation

/// What a walk is for. It's the only thing a color says about one, on its card, on the way there, on its day and at its place, and the calendar explains all five.
/// It comes from the kind of thing somebody went for and never from chance. Where nobody knows the kind, it's just a walk.
public enum Purpose: String, Codable, CaseIterable, Sendable {
    case walk, food, outdoors, people, activity

    public static func of(_ kind: Kind) -> Purpose {
        if kind.isFood { return .food }
        return switch kind {
        case .park, .garden, .trail, .water, .view, .beach, .playground, .dogPark: .outdoors
        case .seeingSomeone: .people
        case .somewhere: .walk
        default: .activity
        }
    }
    public static func of(_ want: Want) -> Purpose { of(Kind.of(want)) }
    /// For words that are all there is: a walk from before its kind was kept, a saved place, something found.
    public static func of(_ words: String) -> Purpose { Lookup.isFood(words) ? .food : Want(words, .place).map(of) ?? .walk }

    /// A card, its button, and the title over the way there. The words are always plum, so what there is to read looks the same on all five.
    public var paint: Paint { Paint(name: name, ground: ground, paint: Paint.page.ground) }
    /// A day, a label and a small picture, with ink of its own for each, so two of them side by side are told apart by more than what's behind.
    public var tile: Paint { Paint(name: name, ground: ground, paint: ink) }
    /// What it's called where the colors are explained.
    public var called: String { switch self { case .walk: say("Just a walk"); case .food: say("Food and drink"); case .outdoors: say("Parks and water"); case .people: say("With people"); case .activity: say("Things to do") } }
    /// The small sign on it for whoever has asked iOS to tell things apart without color. Just a walk has none.
    public var sign: String? { switch self { case .walk: nil; case .food: "fork.knife"; case .outdoors: "tree.fill"; case .people: "person.2.fill"; case .activity: "star.fill" } }
    /// Whose tile this is.
    public static func of(tile paint: Paint) -> Purpose? { allCases.first { $0.tile == paint } }
    private var ink: UInt32 { switch self { case .walk: 0x4A1036; case .food: 0x4A1C0A; case .outdoors: 0x12392A; case .people: 0x123A56; case .activity: 0x7E1233 } }
    private var ground: UInt32 { switch self { case .walk: 0xFFEBC2; case .food: 0xF5BE2A; case .outdoors: 0x6FB389; case .people: 0x93C4DE; case .activity: 0xF0AEB6 } }
    private var name: String { switch self { case .walk: "Just a walk"; case .food: "Food"; case .outdoors: "Outdoors"; case .people: "People"; case .activity: "Activity" } }
}
