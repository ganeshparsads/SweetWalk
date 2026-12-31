import Foundation

/// What they never want to have suggested, in their own words: a place, a food or a thing to do. What's skipped is only liked less and can come up again. This can't, unless they ask for that very thing.
extension Stall {
    /// As many as anybody reads down.
    public static let mostNevers = 40

    /// Puts it on the list, or takes it off again. The newest is first.
    public mutating func never(_ words: String, _ on: Bool) {
        guard let tidy = Want.tidy(words).map({ Want.short($0) }) else { return }
        nevers.removeAll { Self.split($0) == Self.split(tidy) }
        guard on else { return }
        nevers = Array(([tidy.capitalizedFirst] + nevers).prefix(Self.mostNevers))
        if let next = unasked?.found?.next, ([next.outing] + next.others).contains(where: { isNever($0) }) { unasked!.found = nil }
    }
    /// Whether this is on the list, by its own words or by what the map would be asked for: "ramen" is out with "ramen", and "sushi for lunch" with "sushi".
    func isNever(_ want: Want) -> Bool {
        guard !nevers.isEmpty, want.kind != .person, ask?.want?.id != want.id else { return false }
        let words = Self.split(want.words), query = want.lookup.query
        return nevers.contains { never in
            Self.has(words, never) || [Want.Kind.food, .place].contains { kind in Want(never, kind).map { !$0.lookup.isGuess && $0.lookup.query == query } ?? false }
        }
    }
    /// Whether a place is, by its name. Whoever asks for something by those words means it, so then it may be there.
    func isNever(place name: String) -> Bool {
        guard !nevers.isEmpty else { return false }
        let asked = Self.split(ask?.what.words ?? ask?.want?.words ?? ""), words = Self.split(name)
        return nevers.contains { Self.has(words, $0) && !Self.has(asked, $0) }
    }
    func isNever(_ outing: Outing) -> Bool { isNever(outing.want) || isNever(place: outing.spot.name) }

    /// What they've passed on more than once and still have on their list, so it can go on this one with a tap.
    /// It's only there to read, like the hunches: nothing is picked by it, and for a guest there's none.
    public var keepsSkipping: [Want] {
        guard !isHeldBack else { return [] }
        let down = Set(taste.strong.filter { !$0.isUp }.map(\.id))
        return Array(wants.filter { down.contains("want/\($0.id)") && $0.kind != .person && !isNever($0) }.prefix(3))
    }

    private static func split(_ words: String) -> [String] {
        words.lowercased().folding(options: .diacriticInsensitive, locale: nil).filter { !"'\u{2019}".contains($0) }.split { !($0.isLetter || $0.isNumber) }.map { $0.count > 3 && $0.hasSuffix("s") && !$0.hasSuffix("ss") ? String($0.dropLast()) : String($0) }
    }
    /// Whole words only, one after the other: "bar" isn't in "barber".
    private static func has(_ words: [String], _ never: String) -> Bool {
        let never = split(never); guard !never.isEmpty, words.count >= never.count else { return false }
        return (0...words.count - never.count).contains { Array(words[$0..<$0 + never.count]) == never }
    }
}
