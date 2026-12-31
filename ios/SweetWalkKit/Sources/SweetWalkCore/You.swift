import Foundation

/// What each row on their page says is set, so nobody has to open one to know.
extension Words {
    /// "Any, up to 25 minutes"
    public func suits(_ rules: Rules) -> String { say("\(rules.pay.name), up to \(rules.longestWalk) minutes") }
    /// "7:30 AM", or "19:30" where hours go up to 24. For a time of day that's so many minutes in.
    public func hour(_ minutes: Int) -> String { starting(moment(minutes)) }
    /// That time on any day on which no clock is changed.
    func moment(_ minutes: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 1, day: 15, hour: minutes / 60, minute: minutes % 60)) ?? .distantPast }
    /// "Dumplings, live music, Maya and more". Something to do is kept with a capital, and only a name needs one in the middle of a line.
    public func list(_ s: Stall) -> String {
        let mine = s.list, some = mine.prefix(3).map { $0.isWhole && !$0.words.dropFirst().contains(where: \.isUppercase) ? $0.words.lowercasedFirst : $0.words }.joined(separator: ", ").capitalizedFirst
        return mine.isEmpty ? say("Say what you'd go out for") : mine.count > 3 ? say("\(some) and more") : some
    }
    /// What never comes up: "Bouldering caves, Sushi and more". Places they don't want to be sent to again count too.
    public func never(_ s: Stall) -> String {
        let all = s.nevers + s.avoided.map { String($0.prefix { $0 != "@" }) }, some = all.prefix(3).joined(separator: ", ")
        return all.isEmpty ? say("Nothing yet") : all.count > 3 ? say("\(some) and more") : some
    }
    /// "Ordering in, around lunchtime and around dinner time". With more than one habit, which they are says more than when.
    public func instead(_ habits: [Swap], paying: Pay = .foot) -> String {
        guard let first = habits.first else { return switch paying { case .foot, .either: say("Let a walk take the place of a habit"); case .run: say("Let a run take the place of a habit"); case .bike: say("Let biking take the place of a habit") } }
        return (habits.map { Swap.said($0.habit) } + (habits.count == 1 ? [times(first.moments)] : [])).joined(separator: ", ").capitalizedFirst
    }
    private func times(_ all: [Swap.Moment]) -> String { all.count == 2 ? say("\(all[0].when) and \(all[1].when)") : all.map(\.when).joined(separator: ", ") }
    /// How long it has gone on, over their week: "13 days in a row", or "Day one". Before the first day there's nothing to say, and after one that broke it nobody is told that either.
    public func inARow(_ streak: Streak) -> String? { streak.count == 0 ? nil : streak.count == 1 ? say("Day one") : say("\(streak.count) days in a row") }
    /// How far along they are with a goal this week. Days out are counted on past what they aimed for.
    public func done(_ done: Int, of most: Int, for goal: Goal) -> String {
        done >= most ? say("Done this week") : say("\(done) of \(goal.often(most)) this week")
    }
    /// Who the app asks things once somebody goes somewhere, and what for. It's on "What went out" until the first line is.
    public func whoGetsAsked(hasHelper: Bool) -> [(name: String, does: String)] {
        [(say("Apple Maps"), say("Looks for places near you")), (say("US weather service"), say("Gives the forecast for your area"))] + (hasHelper ? [(say("Your helper"), say("Reads a shop's website"))] : [])
    }
    public func passes(_ streak: Streak) -> String { streak.passes == 0 ? say("No passes left") : streak.passes == 1 ? say("1 pass left") : say("\(streak.passes) passes left") }
    public func placesSoFar(_ count: Int) -> String { count == 0 ? say("Nowhere yet") : say("\(count) so far") }
    /// Under the tile. How many are close is only known once the phone has said where it is.
    public func wantToGo(_ s: Stall, near here: Dot?) -> String {
        let all = s.wishesToGo.count
        guard all > 0 else { return s.wishes.isEmpty ? say("Add a place") : say("You've been to all of them") }
        guard let here else { return say("\(all) saved") }
        let close = s.closeEnough(from: here).near.count
        return close == 0 ? say("\(all) saved, none close by") : say("\(all) saved, \(close) close by")
    }
    /// How well they know one, how often they've been, and what for the last time.
    public func met(_ place: Place) -> String {
        let last = place.visits[0].words
        return place.visits.count == 1 ? say("\(known(place.known)). The last time was for \(last).") : say("\(known(place.known)), \(place.visits.count) times so far. The last time was for \(last).")
    }
    /// The same for whoever's phone it is: for a guest it orders nothing, and that's no limit they've set.
    public func helps(_ s: Stall, now: Date = .now) -> String { s.isHeldBack ? say("Looks places up. It orders once you've signed in.") : s.permit(now: now).map { say("Orders ahead, up to \(budget(s.rules.week)) a week, and by itself up to \(budget($0.each)).") } ?? helps(s.rules) }
    /// The same limit by itself, on the row that leads to it.
    public func weeklyBudget(_ s: Stall, now: Date = .now) -> String {
        if s.isHeldBack { return say("Sign in to set one") }
        if s.rules.week == 0 { return say("$0, so nothing gets ordered") }
        if let given = s.permit(now: now) { return say("Up to \(budget(s.rules.week)) in seven days, and by itself up to \(budget(given.each)).") }
        return say("Up to \(budget(s.rules.week)) in seven days.") + " " + asksFirst
    }
    /// What the helper does for them, with the most it may spend. It stands in a row, so with the largest letters it still has to fit a screen.
    public func helps(_ rules: Rules) -> String { rules.week == 0 ? say("Looks places up. Ordering ahead is off.") : say("Orders ahead, up to \(budget(rules.week)) a week.") + " " + asksFirst }
    /// Goes wherever a week's limit is shown. A limit on its own reads as if the helper could spend that much without a word.
    public var asksFirst: String { say("It asks you before every order.") }
}

extension Stall {
    /// What's written over their own page. Tidied, and nil when nothing's left of it.
    public mutating func call(me name: String?) {
        let tidy = (name ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        myName = tidy.isEmpty ? nil : String(tidy.prefix(Self.longestName))
    }
    public static let longestName = 20
}
