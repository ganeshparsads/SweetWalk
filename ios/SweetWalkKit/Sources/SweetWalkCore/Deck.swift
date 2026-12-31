import Foundation

/// What's on there and when, once it's clear which walk goes to it. The walk is timed by it, and it's what the walk is for.
public struct Showing: Codable, Hashable, Sendable {
    public var name: String, starts: Date, ends: Date?
    /// Only the day is known. The time is on their page.
    public var isAllDay = false
    public var cents: Int?, by: PlaceCard.Source
    /// That nobody gets in any more, which can only turn out once it's a plan.
    var state: PlaceCard.Show.Out?
    /// Where they say more about it, or sell its tickets. `Page` looks at it before anybody can open it.
    var url: String? = nil

    /// Whoever plays there has the door open, whatever hours the place gives. Those are often its box office's, and a club that's open from Wednesday on has something on some Sundays too. It's from half an hour before that starts until it's over.
    func opensTheDoor(_ arrive: Date) -> Bool { !isAllDay && state != .off && starts - 1800 <= arrive && arrive < (ends ?? starts + 3600) }
}

/// The cards of the places a look has found. What's asked about them hundreds of times is worked out once.
struct Deck: Sendable, Equatable {
    struct Place: Sendable { let card: PlaceCard, doors: PlaceCard.Doors?, menu: Carte? }
    private var places: [String: Place] = [:], zone = TimeZone.gmt
    /// Everything else in it is worked out from the cards.
    static func == (a: Deck, b: Deck) -> Bool { a.zone == b.zone && a.places.mapValues(\.card) == b.places.mapValues(\.card) }
    init() {}
    init(_ cards: [String: PlaceCard], _ zone: TimeZone) {
        self.zone = zone; places = cards.mapValues { Place(card: $0, doors: $0.doors(zone), menu: $0.menu.map(Carte.init)) }
    }
    var isEmpty: Bool { places.isEmpty }
    subscript(_ spot: Spot) -> Place? { isEmpty ? nil : places[spot.key] }
    /// The card that goes with a walk. Of the menu it only keeps what they're after.
    func card(_ spot: Spot, for want: Want) -> PlaceCard? {
        guard let place = self[spot] else { return nil }
        var card = place.card; card.menu = place.menu.flatMap { Craving(want)?.held(against: $0, at: spot.name) }
        return card
    }

    /// What's on at a place on one day.
    enum Bill: Equatable, Sendable {
        /// Nobody says, so any usual hour will do.
        case unsaid
        /// Something is, and nobody says when.
        case sometime(Showing)
        /// These are, and nothing else. None at all is a day when there's no reason to go.
        case at([Showing])
    }
    /// A movie theater lists what else is on there, and seldom its films. So a day without any of that says nothing about those.
    func bill(_ spot: Spot, on date: Date, for kind: Kind? = nil) -> Bill {
        guard let program = self[spot]?.card.on, let first = self[spot]?.card.day else { return .unsaid }
        let day = PlaceCard.Day(of: date, zone), all = program.all.filter { $0.starts.day == day }, open = all.filter { !$0.isOut }
        // Whatever is sold out or called off was the reason to go that day.
        guard !open.isEmpty else { return !all.isEmpty || program.isWhole && kind != .movies && first..<first.ahead(PlaceCard.Most.days) ~= day ? .at([]) : .unsaid }
        let showings = open.map { showing($0, program.by) }, timed = showings.filter { !$0.isAllDay }
        return timed.isEmpty ? .sometime(showings[0]) : .at(timed)
    }
    private func showing(_ show: PlaceCard.Show, _ by: PlaceCard.Source) -> Showing {
        Showing(name: show.name, starts: show.starts.moments(zone).lowerBound, ends: show.ends?.moments(zone).upperBound, isAllDay: show.isAllDay, cents: show.cents, by: by, state: show.state, url: show.url)
    }
    /// The same one as they have it by now. Nil when it isn't there any more, and that can mean anything.
    func again(_ show: Showing, _ spot: Spot) -> Showing? {
        guard let program = self[spot]?.card.on else { return nil }
        let day = PlaceCard.Day(of: show.starts, zone), all = program.all.filter { $0.name == show.name && $0.starts.day == day }.map { showing($0, program.by) }
        return all.min { abs($0.starts.timeIntervalSince(show.starts)) < abs($1.starts.timeIntervalSince(show.starts)) }
    }
    /// When the next one starts that somebody can still get into.
    func next(after then: Date, _ spot: Spot) -> Date? { self[spot]?.card.on?.all.filter { !$0.isOut && !$0.isAllDay }.map { $0.starts.moments(zone).lowerBound }.first { $0 > then } }
    /// When to be there for it: ten minutes before, or once they've opened, if that's any later.
    func arrival(for show: Showing, _ spot: Spot) -> Date {
        let early = show.starts - 600
        guard let opens = self[spot]?.doors?.next(after: early), opens <= show.starts else { return early }
        return opens
    }
}

// MARK: - What a walk knows about where it goes

extension Outing {
    /// Whether it's open while they're there. Nil when nobody says, or when nobody has looked.
    func opening(_ calendar: Calendar) -> PlaceCard.Opening? { card?.doors(calendar.timeZone)?.at(arrive).flatMap { $0 == .shut && showing?.opensTheDoor(arrive) == true ? nil : $0 } }
    /// A movie theater that nobody knows anything about for then: not what plays, and not whether it's open. On a holiday the hours of an ordinary week say nothing either.
    /// It's for whoever asked for movies or has them on their list. Nobody is sent there by a walk that's planned for them, and nothing is held there.
    func hasNoTimes(_ calendar: Calendar) -> Bool {
        guard kind == .movies, showing == nil else { return false }
        guard let opening = opening(calendar) else { return true }
        return opening != .shut && Holiday.on(arrive, calendar) != nil
    }
    /// What they're after, as the menu has it.
    var dish: PlaceCard.Dish? { card?.menu?.all.first }
    /// Whether they may have it there: it's a kitchen that makes it as a rule, and no menu says yes or no.
    var isHope: Bool { want.means?.hoped != nil && dish == nil && !isOffTheMenu }
    /// All of the menu was read, and it isn't on it.
    var isOffTheMenu: Bool { card?.menu.map { $0.isWhole && $0.all.isEmpty } ?? false }
}

extension Planner {
    /// Farther than this isn't worth it for being sure.
    static let detour = 10
    /// Up to this many minutes apart, two are as good as each other.
    static let step = 5
    /// The ones that surely lead to what they're for. A door that's open, with that behind it, comes before one nobody knows anything about, unless it's a good bit farther. That's between places for the same thing.
    /// A film at a time that's known comes before every other movie theater, however far, and one that's open before one that nobody knows about.
    /// A menu without it comes last of all, whatever the others are for.
    /// Between two that are equally good, the one that somebody has confirmed goes first. One that nobody has ever heard of may not be there any more.
    static func surest(_ options: [Outing], _ calendar: Calendar) -> [Outing] {
        guard options.contains(where: { $0.card != nil || $0.showing != nil }) else { return options }
        var doors: [String: PlaceCard.Doors?] = [:], dishes: [UUID: Bool] = [:]
        /// The less there is to wonder about, the lower.
        func doubt(_ o: Outing) -> Int {
            guard !o.isOffTheMenu else { return 4 }
            let key = o.spot.key, its = doors[key] ?? o.card?.doors(calendar.timeZone); doors[key] = its
            // On a holiday nobody can say so, whatever they do on other days.
            let isOpen = its?.at(o.arrive).map { $0 != .shut } == true && Holiday.on(o.arrive, calendar) == nil
            guard !o.kind.hasShows else { return o.showing.map { $0.isAllDay ? 1 : 0 } ?? (isOpen ? 2 : 3) }
            let isDish = dishes[o.want.id] ?? Craving(o.want)?.isDish ?? false; dishes[o.want.id] = isDish
            return (isOpen ? 0 : 2) + (isDish && o.dish == nil ? 1 : 0)
        }
        let all = options.map { (outing: $0, doubt: doubt($0)) }, isAll = all.allSatisfy { $0.doubt == 4 }
        let nearest = Dictionary(grouping: all, by: \.outing.want.id).mapValues { its in (0..<4).map { n in its.filter { $0.doubt == n }.map(\.outing.minutes).min() } }
        let sure = all.filter { one in isAll || one.doubt < 4 && !nearest[one.outing.want.id]![..<one.doubt].contains { $0.map { one.outing.kind == .movies || $0 <= one.outing.minutes + detour } ?? false } }
        func isConfirmed(_ o: Outing) -> Bool { o.card?.isConfirmed == true }
        return sure.filter { one in isConfirmed(one.outing) || !sure.contains { $0.doubt == one.doubt && $0.outing.want.id == one.outing.want.id && $0.outing.minutes <= one.outing.minutes + step && isConfirmed($0.outing) } }.map(\.outing)
    }
}
