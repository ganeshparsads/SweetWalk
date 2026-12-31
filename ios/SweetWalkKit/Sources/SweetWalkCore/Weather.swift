import Foundation

/// May somebody be sent out in this? That's theirs to judge, so there are three answers: it's fine, it's news, or it's a reason to stay in that they can set aside.
/// Whether the runner orders for that walk is another question, and `Sky.objections` answers it. That rule never bends, and this one goes by the same limits.
extension Sky {
    /// How bad the service says it is. One it doesn't grade could be anything, so it isn't taken lightly.
    enum Grade: Int, Comparable { case minor, unknown, moderate, severe, extreme; static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue } }
    public enum Limit: String, Codable, Sendable { case rain, wind, cold, heat }

    public enum Reason: Codable, Hashable, Sendable {
        case warning(Alert)
        /// `isTheirs` for the limit they've set themselves, which comes before the standard one.
        case limit(Limit, isTheirs: Bool)

        /// In the service's own words if it has some for a board, or else what it calls it. Ours are kept in English, so they can be said in any language.
        public var words: String {
            switch self {
            case .warning(let alert): alert.words
            case .limit(.rain, _): "Rain is likely"
            case .limit(.wind, _): "It's too windy"
            case .limit(.cold, let isTheirs): isTheirs ? "It's colder than you like" : "It's too cold"
            case .limit(.heat, let isTheirs): isTheirs ? "It's hotter than you like" : "It's too hot"
            }
        }
        /// The service means this one: a tornado, or a hurricane at the door. Nobody can set it aside.
        public var isFinal: Bool { if case .warning(let alert) = self { alert.grade == .extreme } else { false } }
        var isTheirs: Bool { if case .limit(_, isTheirs: true) = self { true } else { false } }
        var isRain: Bool { if case .limit(.rain, _) = self { true } else { false } }
        var isWarning: Bool { if case .warning = self { true } else { false } }
        private var weight: Int { switch self { case .warning(let alert): 10 + alert.grade.rawValue; case .limit(_, let isTheirs): isTheirs ? 0 : 1 } }
        /// The gravest first, and otherwise the way they came.
        static func gravest(_ all: [Reason]) -> [Reason] { all.enumerated().sorted { ($1.element.weight, $0.offset) < ($0.element.weight, $1.offset) }.map(\.element) }
        /// The same thing, whatever has been written about it since.
        func isSame(as other: Reason) -> Bool {
            switch (self, other) { case (.warning(let a), .warning(let b)): a.event == b.event; case (.limit(let a, _), .limit(let b, _)): a == b; default: false }
        }
        /// Whether a yes to this one is a yes to the other: the same thing, and no worse.
        func covers(_ other: Reason) -> Bool { isSame(as: other) && other.weight <= weight }
    }

    /// One without a single temperature in it says nothing.
    public var isEmpty: Bool { !hours.contains { $0.tempF != nil } }

    /// Everything in the way of a walk, the gravest first, and the gravest of what's only worth knowing.
    /// Nil when nobody knows: the forecast doesn't reach that far, or has no temperature. An hour that's missing something else is judged by what's there.
    func judge(from start: Date, to end: Date, comfort: Comfort = Comfort()) -> (reasons: [Reason], news: Alert?)? {
        let during = hours.filter { $0.start < end && $0.end > start }, limits = Self.limits
        guard let first = during.first, first.start <= start, during.last!.end >= end, during.contains(where: { $0.tempF?.isFinite == true }) else { return nil }
        var reasons = warnings(from: start, to: end).map(Reason.warning)
        for hour in during {
            if let f = hour.tempF {
                if f < limits.minF { reasons.append(.limit(.cold, isTheirs: false)) } else if f < Double(comfort.coldest) { reasons.append(.limit(.cold, isTheirs: true)) }
                if f > limits.maxF { reasons.append(.limit(.heat, isTheirs: false)) } else if f > Double(comfort.hottest) { reasons.append(.limit(.heat, isTheirs: true)) }
            }
            if let wind = hour.windMph, wind > limits.maxWindMph { reasons.append(.limit(.wind, isTheirs: false)) }
            if let rain = hour.rainPct, rain > limits.maxRainPct, !comfort.rainIsFine { reasons.append(.limit(.rain, isTheirs: false)) }
        }
        return (Reason.once(reasons), alerts(from: start, to: end).filter(\.isNews).enumerated().max { ($0.element.grade, $1.offset) < ($1.element.grade, $0.offset) }?.element)
    }
    /// What's in force between those that isn't only about water nobody walks on.
    private func alerts(from start: Date, to end: Date) -> [Alert] { alerts.filter { !Self.elsewhere.contains($0.event) && ($0.from ?? .distantPast) < end && ($0.until ?? .distantFuture) > start } }
    /// What of that is a reason to stay in, whether or not the forecast reaches that far. Every place that speaks of a warning goes by this.
    func warnings(from start: Date, to end: Date) -> [Alert] { alerts(from: start, to: end).filter { !$0.isNews } }
    /// What there is to say about the weather on one walk, and when the service was asked.
    public struct Outlook: Codable, Hashable, Sendable {
        public var asked: Date
        /// The gravest of what's only worth knowing.
        public var news: Alert?
        /// What stood in the way, and they said "Go anyway" to.
        public var despite: [Reason] = []
        /// Whether the runner's own rule lets it order for this walk.
        public var mayOrder = false
        public init(asked: Date, news: Alert? = nil, despite: [Reason] = [], mayOrder: Bool = false) { self.asked = asked; self.news = news; self.despite = despite; self.mayOrder = mayOrder }
    }

    /// A headline is somebody else's text. It's shown only as one short line, without letters that nobody sees and without anywhere to go. Otherwise the warning's name will do.
    static func headline(_ text: String?) -> String? {
        text.flatMap { Backed.line($0, atMost: longestHeadline) }
    }
    static let longestHeadline = 90
}
extension String {
    /// The service shouts: "WIND ADVISORY REMAINS IN EFFECT UNTIL 6 PM". The same words in normal letters, with a capital where everybody writes one. Anything that isn't all capitals stays as it is.
    var inNormalLetters: String {
        let letters = filter(\.isLetter); guard letters.count > 4, letters.allSatisfy(\.isUppercase) else { return self }
        var text = "", rest = lowercased()[...]
        while !rest.isEmpty {
            // Only a whole word is one of them. There's a "kansas" in "arkansas", too.
            if text.last?.isLetter != true, let name = Self.capitalized.first(where: { rest.hasPrefix($0.lowercased()) && rest.dropFirst($0.count).first?.isLetter != true }) {
                text += name; rest = rest.dropFirst(name.count)
                continue
            }
            // A new sentence begins with a capital, and what comes after "10 a.m." isn't one.
            let isNew = text.hasSuffix(". ") && !text.dropLast(2).suffix(2).contains("."), next = String(rest.removeFirst())
            text += isNew ? next.uppercased() : next
        }
        return text.capitalizedFirst
    }
    /// The days and months, how the service writes its hours, and the states. "May" and "march" are left alone, because both are words as well. What a town is called nobody can tell from its letters.
    private static let capitalized = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday", "January", "February", "April", "June", "July", "August", "September", "October", "November", "December", "Christmas", "Thanksgiving",
        "AM", "PM", "EST", "EDT", "CST", "CDT", "MST", "MDT", "PST", "PDT", "AKST", "AKDT", "HST", "US", "National Weather Service", "Pacific", "Atlantic", "Great Lakes", "Gulf of Mexico", "Puget Sound",
        "Alabama", "Alaska", "Arizona", "Arkansas", "California", "Colorado", "Connecticut", "Delaware", "Florida", "Georgia", "Hawaii", "Idaho", "Illinois", "Indiana", "Iowa", "Kansas", "Kentucky", "Louisiana", "Maine", "Maryland", "Massachusetts", "Michigan",
        "Minnesota", "Mississippi", "Missouri", "Montana", "Nebraska", "Nevada", "New Hampshire", "New Jersey", "New Mexico", "New York", "North Carolina", "North Dakota", "Ohio", "Oklahoma", "Oregon", "Pennsylvania", "Rhode Island", "South Carolina", "South Dakota",
        "Tennessee", "Texas", "Utah", "Vermont", "Virginia", "West Virginia", "Washington", "Wisconsin", "Wyoming"]
}
extension String {
    /// Somebody else's text on one line, without letters that nobody sees or that turn the others round.
    var onOneLine: String { String(String.UnicodeScalarView(unicodeScalars.map { $0.properties.isWhitespace ? " " : $0 }.filter { !Self.isUnseen($0) })).split(separator: " ").joined(separator: " ") }
    private static func isUnseen(_ c: Unicode.Scalar) -> Bool { [.control, .format, .privateUse, .surrogate, .unassigned].contains(c.properties.generalCategory) || c.properties.isDefaultIgnorableCodePoint }
}
extension Sky.Reason {
    /// Each of them once, the gravest first. A warning for the morning and one for the night are two, whatever they're called, because each has its own end.
    static func once(_ all: [Self]) -> [Self] { gravest(all).reduce(into: []) { some, one in if !some.contains(one) { some.append(one) } } }
}
extension Sky.Alert {
    var grade: Sky.Grade { switch severity { case "Minor": .minor; case "Moderate": .moderate; case "Severe": .severe; case "Extreme": .extreme; default: .unknown } }
    /// Worth knowing, and no reason to stay in: what the service grades Minor, or calls a statement without calling it severe.
    var isNews: Bool { grade == .minor || event.hasSuffix("Statement") && grade < .severe }
}

/// A reason they said "Go anyway" to. That's good until it ends or the day does, for that reason and nothing worse.
struct Aside: Codable, Hashable, Sendable {
    var reason: Sky.Reason, said, until: Date
    func covers(_ other: Sky.Reason, leaving: Date) -> Bool { leaving < until && reason.covers(other) }
}
