import Foundation

// Three plans to pick from. The large model drafts them in the two questions it gets anyway: which kinds of place somebody's words could mean, and which order the places go in. It names kinds from a list and numbers from ours, and nothing else it says is read.
// So a draft is an idea and never a promise. The map, the way there, the hours, the weather, the light and their calendar say whether it's a plan, and only then it's on a card.

/// An idea that was looked into and didn't get a card, and what was in the way.
public struct Dropped: Codable, Hashable, Sendable {
    public enum Why: Codable, Hashable, Sendable {
        /// There's none of it close by. That's also what's left to say when the only one has closed for good.
        case nowhere
        /// There's one, and it's farther than this many minutes.
        case far(Int)
        /// They say themselves that they're shut then. `unsure` is when nobody says that they're open.
        case shut, unsure
        /// They're there, and nothing's on.
        case quiet
        /// Nobody would go there at that hour.
        case wrongHour
        /// Limits of their own: home before dark, and the hours they're out.
        case dark, beforeSunrise, late
        case busy
        case weather(Sky.Reason)
    }
    /// What it was, the way a card would say it.
    public var words: String
    public var why: Why
    public init(_ words: String, _ why: Why) { self.words = words; self.why = why }
    /// More than two would be a list, and nobody has asked for one.
    static let most = 2
}

extension Want {
    /// Each kind of place the large model took their words to mean, as something to look for by itself, the likeliest first. "Something weird" is an antique shop, a comic shop and a museum, and those are three plans.
    /// It's only itself when nobody had to read it. So it is when they've named a dish: what comes after "empanadas" is who else may make them.
    var drafts: [Want] {
        guard let means, means.wish != nil, let search, theirs(search) == nil else { return [self] }
        return ([search] + means.then).prefix(Meaning.most).enumerated().map { n, search in
            var one = self; one.id = id.draft(n); one.search = search; one.means = Means(then: [], wish: means.wish); return one
        }
    }
}
extension UUID {
    /// One for each kind of place the same words can mean, for as long as a look goes on. It's always the same, so a look that began early knows it again.
    func draft(_ n: Int) -> UUID { var all = uuid; all.0 ^= UInt8(n); return UUID(uuid: all) }
}

extension Note.Place {
    /// Two plans are two ideas when they're for another kind of place, in another part of the day, one alone and the other with somebody, or one near and the other further.
    func isSameIdea(as other: Self) -> Bool { spot == other.spot && kind == other.kind && part == other.part && company == other.company && far == other.far }
}

extension Words {
    /// What else was looked into, when that's why there are fewer than three: "A comic shop: shut at that time." Empty when there's nothing to say.
    public func didntFit(_ o: Outing) -> [String] { fell(o).map { "\($0.what): \($0.why)." } }
    /// The same in two parts, what it was and what was in the way, because the first is in bold on the card.
    public func fell(_ o: Outing) -> [(what: String, why: String)] { (o.dropped ?? []).map { ($0.words.capitalizedFirst, why($0.why)) } }
    private func why(_ why: Dropped.Why) -> String {
        switch why {
        case .nowhere: say("none close by")
        case .far(let most): say("more than \(most) minutes away")
        case .shut: say("shut at that time")
        case .unsure: say("nobody says that it's open")
        case .quiet: say("nothing on at that time")
        case .wrongHour: say("not at that hour")
        case .dark: say("you'd be home after dark")
        case .beforeSunrise: say("you'd be out in the dark")
        case .late: say("past the hours you're out")
        case .busy: say("you're busy then")
        // A warning has a name of its own, and that can be longer than all of this.
        case .weather(let reason): reason.isWarning ? say("there's a weather warning") : say(kept: reason.words).lowercasedFirst
        }
    }
}
