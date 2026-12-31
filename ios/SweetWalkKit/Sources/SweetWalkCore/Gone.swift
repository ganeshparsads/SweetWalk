import Foundation

// Whether a place is still there at all. One that has closed for good never goes up again, whoever says so: the place on its own website, Overture's open list of places, or somebody who stood in front of it.
// Hiding a good place by mistake is just as bad. So a list only counts for the very spot it means, what others say is good for a month, and whoever knows better can say so.

extension PlaceCard {
    /// What's known about that, and who says so. `shared/cards.json` says what each of these means.
    public struct Still: Codable, Hashable, Sendable {
        /// Closed for good, closed for now, or confirmed by somebody.
        public enum State: String, Codable, Sendable { case gone, away, there }
        public let state: State, by: Source
        /// Where the closed one was, until somebody has compared that with where this one is.
        fileprivate var at: [Dot]?
        var spots: [Dot]? { at }
        /// That far apart it's still the same place. The list and the map each put their pin somewhere on the building.
        static let near = 80.0

        /// Their own website speaks for itself. A list only counts with a spot, and nobody else says anything about it.
        init?(_ state: String, by: String, at spots: [String]?) {
            guard let state = State(rawValue: state), let by = Source(rawValue: by), by == .site || by == .list, by == .list || state != .away else { return nil }
            self.state = state; self.by = by
            guard by == .list, state != .there else { return }
            let all = (spots ?? []).map { $0.split(separator: ",", omittingEmptySubsequences: false).compactMap { Double($0) } }
            guard !all.isEmpty, all.count <= Most.ways, all.allSatisfy({ $0.count == 2 && abs($0[0]) <= 90 && abs($0[1]) <= 180 }) else { return nil }
            at = all.map { Dot($0[0], $0[1]) }
        }
    }
    /// It has closed for good. As long as nobody has compared the spots, nobody says that.
    var isGone: Bool { still.map { $0.state == .gone && $0.at == nil } ?? false }
    /// Somebody has confirmed that there's such a place: it says something about itself, somebody has its hours, or it's on a list and open.
    var isConfirmed: Bool { still.map { $0.state == .there } ?? (hours != nil || today != nil || menu != nil || on != nil || !ways.isEmpty) }
    /// The same card for whatever is at this very spot. The helper only knows to about a kilometer where that is, so another one with the same name can be the one that has closed.
    func at(_ spot: Dot) -> PlaceCard {
        guard let at = still?.at else { return self }
        var card = self; card.still!.at = nil
        guard at.contains(where: { $0.meters(to: spot) <= Still.near }) else { card.still = nil; return card }
        // Closed for now is shut today. Nobody says until when, so tomorrow is as open a question as it was.
        if card.still!.state == .away, card.today == nil { card.today = Today(day: day, open: []) }
        return card
    }
}

extension Stall {
    /// A place that has closed for good.
    public struct Gone: Codable, Hashable, Identifiable, Sendable {
        /// What its spot goes by in here, with the name in it.
        public let id: String
        /// Nil when they've said so themselves.
        public let by: PlaceCard.Source?
        public let said: Date
        /// They know that it's open, whatever anybody else says about it.
        var isOpen = false
        public var name: String { String(id[..<(id.lastIndex(of: "@") ?? id.endIndex)]) }
        /// What others say is looked up again after this long. Somebody may have opened it once more.
        static let month = 30 * 86400.0
        func counts(_ now: Date) -> Bool { by == nil || isOpen || now.timeIntervalSince(said) < Self.month }
    }

    /// The ones that have closed for good, and they can say otherwise about any of them. What they've said themselves comes first, and then what was heard last.
    public var closed: [Gone] { let all = gone.filter { !$0.isOpen }.sorted { $0.said > $1.said }; return all.filter { $0.by == nil } + all.filter { $0.by != nil } }
    /// Nowhere in here is ever suggested: where they'd rather not be sent again, and what has closed for good.
    var offLimits: Set<String> { Set(avoided).union(closed.map(\.id)) }
    /// Who says that it has closed for good. What they've said about it themselves counts for more than any card. Nil when nobody does.
    func closing(_ place: String, _ card: PlaceCard?, _ now: Date) -> Gone? {
        if let said = gone.first(where: { $0.id == place }) { return said.isOpen ? nil : said }
        return card.flatMap { $0.isGone ? Gone(id: place, by: $0.still!.by, said: now) : nil }
    }
    /// What places say, without what they know better.
    func deck(_ cards: [String: PlaceCard], _ zone: TimeZone) -> Deck {
        let open = Set(gone.lazy.filter(\.isOpen).map(\.id))
        return Deck(open.isEmpty ? cards : Dictionary(uniqueKeysWithValues: cards.map { key, card in var card = card; if open.contains(key), card.isGone { card.still = nil }; return (key, card) }), zone)
    }

    /// What was found out about places, by the names their spots go by. Whatever has closed for good isn't looked at again for a month, and what's there after all is.
    public mutating func hear(_ cards: [String: PlaceCard], now: Date) {
        letGoOfOld(now)
        for (key, card) in cards.sorted(by: { $0.key < $1.key }) {
            if let said = gone.first(where: { $0.id == key }), said.isOpen || said.by == nil { continue }
            guard card.isGone else { if card.isConfirmed { gone.removeAll { $0.id == key } }; continue }
            isClosed(Gone(id: key, by: card.still!.by, said: now))
        }
    }
    /// "It's closed for good", from somebody who stood in front of it. That stays until they say otherwise.
    public mutating func isClosed(_ place: String, now: Date) { isClosed(Gone(id: place, by: nil, said: now)) }
    private mutating func isClosed(_ new: Gone) { gone.removeAll { $0.id == new.id }; gone.append(new); dropFound(at: new.id) }
    /// "It's open after all." When it was somebody else who said that it isn't, they'd say so again, so that's remembered.
    public mutating func isOpen(_ place: String, now: Date) {
        guard let i = gone.firstIndex(where: { $0.id == place }) else { return }
        if gone[i].by == nil { gone.remove(at: i) } else { gone[i].isOpen = true }
    }
    mutating func letGoOfOld(_ now: Date) { gone.removeAll { !$0.counts(now) } }

    /// A place a friend asks along to, if it has closed for good as far as anybody here knows. Their phone writes down where it is a little differently.
    public func closing(_ along: Along) -> Gone? { closed.first { one in one.name == along.place && Self.dot(in: one.id).map { $0.meters(to: along.at) < 2 * PlaceCard.Still.near } == true } }
    /// The plan goes somewhere that has closed for good, and the board doesn't say so yet.
    public var isPlanGone: Bool { storm == nil && plan.map { closing($0.spot.key, $0.card, $0.leave) != nil && !isExpected($0) } ?? false }
}

extension Outing {
    /// Only what has a door can close for good. A park is always there.
    public var canClose: Bool { hasDoor }
}

extension Words {
    /// Who says so, on the list of them.
    public func whoClosed(_ one: Stall.Gone) -> String { one.by?.name ?? say("You said so") }
    /// "Lucky Fold has closed for good." and who says so, with nobody named when that was them.
    public func closed(_ one: Stall.Gone) -> (text: String, source: String?) { (one.by == nil ? say("You said that \(one.name) has closed for good.") : say("\(one.name) has closed for good."), one.by?.name) }
}
