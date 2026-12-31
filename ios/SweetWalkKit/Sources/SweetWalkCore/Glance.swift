import Foundation

/// The back of a card at a glance: how often they've been there, and a word or two for what's there. Opened, it says the same in whole sentences.
/// A word is only there when it's sure and makes sense by itself. Without one there's just the visits, and that's fine.
public struct Glance: Hashable, Sendable {
    /// "2 visits", or "First visit".
    public var visits: String
    /// At most two, the best first: "Lemons", "Local art!".
    public var highlights: [String]
    /// What it opens to, a sentence each.
    public var says: [String]
    public static let most = 2
    /// What fits beside the visits and an arrow, for one of them.
    static let longest = 16
}

extension Words {
    /// `sayings` is what the place says itself, and `tips` the best of what else is known. Nobody says that nothing is known while somebody is still finding out.
    public func glance(_ place: Place?, _ sayings: [Saying], _ tips: [Tip], at o: Outing, isFindingOut: Bool = false, now: Date) -> Glance {
        let days = place.map { Set($0.visits.map { calendar.startOfDay(for: $0.when) }).count } ?? 0, visits = days == 0 ? say("First visit") : days == 1 ? say("1 visit") : say("\(days) visits")
        let known = sayings.map(\.text) + tips.map(invites)
        if known.isEmpty {
            if isFindingOut { return Glance(visits: visits, highlights: [], says: [been(days), say("Finding out what's worth it there.")]) }
            if days == 0 { return Glance(visits: visits, highlights: [say("Nothing known yet")], says: [say("This one's a mystery, and that's half the fun!"), say("Go see what's there, and come back with a story.")]) }
            return Glance(visits: visits, highlights: [], says: [been(days), say("Take a different street this time and see what's down there.")])
        }
        let isOn = o.showing.map { $0.state != .sold && $0.state != .off } ?? false
        let words = [isOn ? say("Something's on!") : nil, o.dish.flatMap { short($0.name) }].compactMap(\.self) + tips.compactMap(highlight)
        let highlights = words.reduce(into: [String]()) { all, new in if !all.contains(where: { $0.lowercased() == new.lowercased() }) { all.append(new) } }
        return Glance(visits: visits, highlights: Array(highlights.prefix(Glance.most)), says: [been(days)] + known)
    }
    /// How far it is and whether it's open, in one line: "18 minutes on foot. Open until 10 PM."
    public func atAGlance(_ o: Outing, isExpected: Bool = false, now: Date) -> String {
        [far(o), openUntil(o.asOf(now), now: now) ?? hours(o, isExpected: isExpected, now: now)?.text].compactMap(\.self).joined(separator: " ")
    }
    private func been(_ days: Int) -> String {
        switch days { case 0: say("It's your first time here!"); case 1: say("You've been here once!"); case 2: say("You've been here twice!"); default: say("You've been here \(days) times!") }
    }
    /// What's on the map without a name is something to look out for. Everything else says it well enough already.
    private func invites(_ tip: Tip) -> String {
        guard tip.source == .map, let called = Sights.called(tip), !called.hasName else { return line(tip) }
        return called.what == "artwork" ? say("Keep an eye out for some local art around the corner!") : say("Keep an eye out for \(say(kept: called.what.withArticle)) around the corner!")
    }
    /// The word for it goes by what kind of thing it is. A name could be anything, so nobody hears one here without the sentence it's from.
    /// Only the place's own words can stand for themselves, and only where they're really in its sentence.
    private func highlight(_ tip: Tip) -> String? {
        switch tip.source {
        case .map: Sights.called(tip).flatMap { $0.what == "artwork" ? say("Local art!") : short(say(kept: $0.what)) }
        case .encyclopedia: switch tip.kind { case .art: say("Local art!"); case .story: say("Local history"); default: nil }
        case .sightings: say("Local nature")
        case .sun: say("Sunset!")
        case .theirs: tip.line.range(of: tip.thing, options: [.caseInsensitive, .diacriticInsensitive]) == nil ? nil : short(tip.thing)
        }
    }
    private func short(_ words: String) -> String? { words.isEmpty || words.count > Glance.longest || words.contains(where: \.isNumber) ? nil : words.capitalizedFirst }
}

extension Sights {
    /// What a line off the map is about, and whether that has a name. Nil unless it's exactly one of the sentences that are made from it.
    static func called(_ tip: Tip) -> (what: String, hasName: Bool)? {
        for what in Set(worth.values.map(\.called)) {
            let one = say(kept: what.withArticle)
            if tip.line == say("There's \(one) close by.") { return (what, false) }
            if tip.line == say("There's \(one) called \(tip.thing) close by.") { return (what, true) }
        }
        return tip.line == say("\(tip.thing) is close by.") ? ("fountain", true) : nil
    }
}
