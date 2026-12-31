import Foundation

/// The only kind of message a phone could ever send us. It names no one, and it may be a lie.
public struct PrivateAnswer: Codable, Equatable, Sendable {
    /// Everyone has an answer to every question, and the calendar picks which one is asked.
    /// Otherwise the question itself would say what someone had been doing.
    public enum Question: String, Codable, CaseIterable, Sendable {
        /// Did you take a walk of ten minutes or more yesterday?
        case walk
        /// Did you go for something in the last seven days that was worth it?
        case worth
        /// In the last seven days, did an outing take the place of the habit it was meant to?
        case swap
        /// In your seventh week, did you go out for something?
        case week7
    }
    public var v = 1
    public var q: Question
    /// Only for `walk`: whether a sign was up.
    public var day: Day?
    public var a: Bool
    public enum Day: String, Codable, Sendable { case sign, quiet }

    /// A phone answers at most this many times in its life, once a week.
    public static let lifetime = 8

    public init(_ q: Question, day: Day? = nil, truth: Bool, using random: inout some RandomNumberGenerator) {
        self.q = q; self.day = day; self.a = Self.maybeLie(truth, using: &random)
    }
    /// Which question is due, from the calendar alone. Phones that don't count walks are never asked about them, and today none of them does.
    public static func due(week: Int, countsWalks: Bool) -> Question {
        if week == 6 { return .week7 }
        let turns: [Question] = countsWalks ? [.walk, .worth, .swap] : [.worth, .swap]
        return turns[max(0, week) % turns.count]
    }
    /// Exactly what goes over the wire.
    public var json: String {
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }
    /// Flip two coins. Two heads, and the phone says the opposite.
    public static func maybeLie(_ truth: Bool, using random: inout some RandomNumberGenerator) -> Bool {
        let twoHeads = Bool.random(using: &random) && Bool.random(using: &random)
        return twoHeads ? !truth : truth
    }

    public struct Total: Equatable, Sendable {
        public static let fewest = 1000
        public var share: Double
        /// Half the width of the 95% range.
        public var give: Double
        /// Nil until enough phones have answered for the lies to cancel out.
        public init?(yes: Int, of n: Int) {
            guard n >= Self.fewest, (0...n).contains(yes) else { return nil }
            let s = Double(yes) / Double(n)
            share = min(1, max(0, 2 * s - 0.5))
            give = 1.96 * 2 * (s * (1 - s) / Double(n)).squareRoot()
        }
    }
}

/// Everything that leaves the phone gets a line, before it goes.
public struct ReceiptLine: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var at: Date
    /// Who got it. What was written down stays as it was, and it's only said in today's words.
    public var to: String { recipient.withHelper }
    private var recipient: String
    public var sent: String
    /// How often, when the same thing went out more than once in a row.
    public var times: Int?
    public init(id: UUID = UUID(), at: Date, to: String, sent: String) { self.id = id; self.at = at; recipient = to; self.sent = sent }
    private enum CodingKeys: String, CodingKey { case id, at, recipient = "to", sent, times }
}
