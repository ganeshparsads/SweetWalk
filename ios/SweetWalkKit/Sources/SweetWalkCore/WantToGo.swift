import Foundation

// The list of places somebody wants to get to one day, in words and by how far they are.

extension Words {
    /// "Alder Street, about 22 minutes on foot". It goes by a straight line, and only the map knows the way, so it says about.
    public func whereabouts(_ place: SavedPlace, _ minutes: Int?) -> String {
        [street(place), minutes.map { say("about \($0) minutes on foot") }].compactMap(\.self).joined(separator: ", ").capitalizedFirst
    }
    /// The street alone. The house's number and the town are no help on a small line. A street can have a number for a name: of "12 4th Ave" it's "4th Ave" that's left.
    public func street(_ place: SavedPlace) -> String? {
        guard let line = place.address?.split(separator: ",").first else { return nil }
        var words = line.split(separator: " ")
        if let first = words.first, first.first?.isNumber == true, !["st", "nd", "rd", "th"].contains(where: { first.lowercased().hasSuffix($0) }) { words.removeFirst() }
        // "23 1/2 Main St"
        if let half = words.first, half.contains("/"), half.allSatisfy({ $0.isNumber || $0 == "/" }) { words.removeFirst() }
        return words.isEmpty ? nil : words.joined(separator: " ")
    }
    public func listed(_ place: SavedPlace) -> String { say("On your list since \(date(place.added)).") }
    public func tooFar(_ rules: Rules) -> String { say("That's farther than your longest walk, \(rules.longestWalk) minutes, so we won't suggest it from here.") }
}

extension Stall {
    /// About how long it takes to walk there.
    public static func minutes(to place: SavedPlace, from here: Dot) -> Int { max(1, Int((here.meters(to: place.at) / Reach.meters(in: 1)).rounded(.up))) }
    /// The places still to go to: those within their longest walk, and those for a longer day, the nearest of each first.
    public func closeEnough(from here: Dot) -> (near: [SavedPlace], far: [SavedPlace]) {
        let near = wishes(near: here, within: rules.longestWalk), has = Set(near.map(\.id))
        return (near, wishesToGo.filter { !has.contains($0.id) }.sorted { here.meters(to: $0.at) < here.meters(to: $1.at) })
    }
    /// The one on their list that this is a walk to.
    public func wish(at spot: Spot) -> SavedPlace? { wishes.first { $0.isThere(spot) } }
    /// One they took off a moment ago goes back to where it was.
    public mutating func putBack(_ wish: SavedPlace, at index: Int) { if !wishes.contains(where: { $0.id == wish.id }) { wishes.insert(wish, at: min(max(index, 0), wishes.count)) } }
}
