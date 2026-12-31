import Foundation

/// What someone asked for just now. The sign that goes up by itself once a day isn't asked for, so it has none.
public enum Ask: Codable, Hashable, Sendable {
    /// "Get me moving": this many minutes there, and find something good at the end.
    case minutes(Int, When)
    /// "I'm in the mood for": this thing, and find the walk. The first saved ones didn't say when.
    /// `within` is how many minutes there at most, for whoever has said that as well. Nil leaves it to the app: `Stall.usual(for:)`. Files from before both could be said don't have it.
    /// `said` is what they typed, when the wish behind it goes by other words. See `What.words`. It stays on this phone, and files from before don't have it.
    case want(Want, When? = nil, within: Int? = nil, said: String? = nil)

    /// Which of these there are to pick from depends on the clock, and `Stall.choices` is the one place that says so.
    public enum When: Hashable, Sendable {
        /// Within two hours. That's for what the app looks for by itself, and in files from when it could be picked.
        case soon
        case laterToday, tomorrow
        /// This minute.
        case now
        /// From five on. That's what's left of today once the afternoon is under way.
        case tonight
        /// Tomorrow before noon, and tomorrow from noon until they'd want to be home. Those are in files from when they could be picked. Now it's the earliest they'd leave.
        case tomorrowMorning, tomorrowAfternoon
        /// Tomorrow, and not before this. In minutes since midnight.
        case tomorrowFrom(Int)
        /// Later today, and not before this. It's also what tomorrow's becomes once that day has come.
        case todayFrom(Int)

        /// All of tomorrow, or a part of it.
        public var isTomorrow: Bool { switch self { case .tomorrow, .tomorrowMorning, .tomorrowAfternoon, .tomorrowFrom: true; default: false } }
        /// With nothing in one half the other one is closest, and that can be the earlier one.
        var isHalf: Bool { self == .tomorrowMorning || self == .tomorrowAfternoon }
        /// The earliest they'd leave, for whoever has said that. Nothing goes up that leaves before it.
        public var earliest: Int? { switch self { case .tomorrowFrom(let first), .todayFrom(let first): first; default: nil } }
    }
    /// What they say first: how far at most, what for, or both. Nobody goes looking for that before they've said when, and only then is it an ask.
    public enum What: Hashable, Sendable {
        case minutes(Int), want(Want, within: Int? = nil, said: String? = nil)
        public func at(_ when: When) -> Ask { switch self { case .minutes(let most): .minutes(most, when); case .want(let want, let most, let said): .want(want, when, within: most, said: said) } }
        /// The two halves of the question on the start board. Nil is what they left out.
        public var want: Want? { if case .want(let want, _, _) = self { want } else { nil } }
        public var minutes: Int? { switch self { case .minutes(let most): most; case .want(_, let most, _): most } }
        /// The same for another number of minutes.
        public func within(_ most: Int) -> What { switch self { case .minutes: .minutes(most); case .want(let want, _, let said): .want(want, within: most, said: said) } }
        /// As far as they usually go.
        public static func usual(_ rules: Rules) -> What { .minutes(Scale.minutes.within(rules.longestWalk)) }
    }

    public var what: What { switch self { case .minutes(let most, _): .minutes(most); case .want(let want, _, let most, let said): .want(want, within: most, said: said) } }
    public var when: When? { switch self { case .minutes(_, let when): when; case .want(_, let when, _, _): when } }
    /// What they named, if they did.
    var want: Want? { what.want }
    /// The same question, with this wish behind it.
    public func about(_ want: Want) -> Ask { switch self { case .minutes: self; case .want(_, let when, let most, let said): .want(want, when, within: most, said: said) } }
    /// They've said both how far and what for.
    var isBoth: Bool { what.want != nil && what.minutes != nil }
    /// "Right now": what can be left for this minute.
    public var isNow: Bool { when == .now }
    /// Someone's own number wins over their usual limit, for this search only.
    public func rules(_ usual: Rules) -> Rules {
        guard let most = what.minutes else { return usual }
        var r = usual; r.longestWalk = most; return r
    }
}

/// It's one word in a file, as it always was, and the earliest they'd leave stands behind it: "tomorrowFrom 540".
extension Ask.When: Codable {
    private static let words: [String: Self] = ["soon": .soon, "laterToday": .laterToday, "tomorrow": .tomorrow, "now": .now, "tonight": .tonight, "tomorrowMorning": .tomorrowMorning, "tomorrowAfternoon": .tomorrowAfternoon]
    private var word: String { switch self { case .tomorrowFrom(let first): "tomorrowFrom \(first)"; case .todayFrom(let first): "todayFrom \(first)"; default: Self.words.first { $0.value == self }!.key } }
    private init?(word: String) {
        let parts = word.split(separator: " "), first = parts.count == 2 ? Int(parts[1]).flatMap { 0..<1440 ~= $0 ? $0 : nil } : nil
        switch (parts.first, first) {
        case ("tomorrowFrom"?, let first?): self = .tomorrowFrom(first)
        case ("todayFrom"?, let first?): self = .todayFrom(first)
        default: guard let known = Self.words[word] else { return nil }; self = known
        }
    }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer(), word = try c.decode(String.self)
        guard let when = Self(word: word) else { throw DecodingError.dataCorruptedError(in: c, debugDescription: "No time is called that") }
        self = when
    }
    public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(word) }
}

public enum PartOfDay: String, Codable, CaseIterable, Sendable {
    case morning, afternoon, evening
    public var name: String { switch self { case .morning: say("Morning"); case .afternoon: say("Afternoon"); case .evening: say("Evening") } }
    static func of(_ date: Date, _ calendar: Calendar) -> PartOfDay {
        switch calendar.component(.hour, from: date) { case ..<12: .morning; case ..<17: .afternoon; default: .evening }
    }
    /// From when to when that is, in minutes since midnight.
    var minutes: ClosedRange<Int> { switch self { case .morning: 0...720; case .afternoon: 720...1020; case .evening: 1020...1440 } }
    /// Whether a time of day that's been learned about falls in it: "time/midday" is in the afternoon here.
    func covers(_ time: String) -> Bool { switch self { case .morning: time == "time/morning"; case .afternoon: time == "time/midday" || time == "time/afternoon"; case .evening: time == "time/evening" } }
}

/// The weather someone is happy to walk in. It can be stricter than the standard limits, and never looser, except about rain.
public struct Comfort: Codable, Equatable, Sendable {
    public var coldest = 20, hottest = 95
    public var rainIsFine = false
    public init() {}
}
