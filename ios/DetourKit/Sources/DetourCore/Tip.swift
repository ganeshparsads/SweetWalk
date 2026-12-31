import Foundation

/// One thing you'd have to be there for: who says so, when it was true, and how long that's worth repeating.
public struct Tip: Codable, Hashable, Identifiable, Sendable {
    /// In the order they get someone out: first what won't wait, last what you could read at home.
    public enum Kind: String, Codable, CaseIterable, Sendable { case on, alive, taste, view, play, art, story }
    public enum Source: String, Codable, CaseIterable, Sendable {
        case sightings, map, encyclopedia, theirs, sun
        /// Wikipedia's sentences may be shown for as long as its license is named with them.
        public var name: String {
            switch self { case .sightings: "iNaturalist"; case .map: "OpenStreetMap"; case .encyclopedia: "Wikipedia, CC BY-SA 4.0"; case .theirs: say("Their website"); case .sun: say("Worked out here") }
        }
    }
    public var kind: Kind
    /// What you'd say you found: "great blue heron".
    public var thing: String
    /// A whole sentence for the sign: "A great blue heron was here on Sunday."
    public var line: String
    public var source: Source
    public var asOf: Date
    public var until: Date
    /// The words it rests on, when a model wrote the line.
    public var quote: String?
    /// The words that say when it's on, when they're not in the quote. A name and its dates are lines of their own on most websites.
    public var when: String?
    /// The page those words are on, if the answer said. It's only ever opened as an `Origin`, which looks at it first.
    public var page: String?
    /// It's off the place's menu, and the helper that read the menu says so. A drink can have the name of a singer, and nobody who hears only that would know.
    public var menu: Bool?
    public var id: String { "\(source.rawValue)/\(thing.lowercased())" }

    public init(_ kind: Kind, _ thing: String, _ line: String, from source: Source, asOf: Date, until: Date, quote: String? = nil, when: String? = nil, page: String? = nil, menu: Bool? = nil) {
        self.kind = kind; self.thing = thing; self.line = line; self.source = source; self.asOf = asOf; self.until = until; self.quote = quote; self.when = when; self.page = page; self.menu = menu
    }

    public static let longestLine = 72, longestThing = 32

    /// The few worth saying: still true when you'd get there, no two of a kind, and what this person likes first.
    public static func best(_ tips: [Tip], liked: (Tip) -> Bool = { _ in false }, now: Date, arrive: Date, atMost most: Int = 3) -> [Tip] {
        func worth(_ tip: Tip) -> Double {
            let order = Double(Kind.allCases.count - Kind.allCases.firstIndex(of: tip.kind)!)
            let age = max(0, now.timeIntervalSince(tip.asOf)) / 86400, fresh = 1 / (1 + age / 3)
            return order + (liked(tip) ? 10 : 0) + fresh
        }
        let usable = tips.filter { $0.until >= arrive && $0.asOf <= now + 60 && !$0.line.isEmpty && $0.line.count <= longestLine }
        var kept: [Tip] = []
        for tip in usable.enumerated().sorted(by: { (worth($0.element), -$0.offset) > (worth($1.element), -$1.offset) }).map(\.element) where kept.count < most && !kept.contains(where: { $0.kind == tip.kind }) { kept.append(tip) }
        return kept
    }
}

extension Tip.Kind {
    /// What someone who gets out for this would look for anywhere: climbing leans toward things to play on, gardens toward things alive.
    static func leaning(_ joy: String) -> Set<Tip.Kind> {
        let words = Joy.inEnglish(joy).lowercased().split(whereSeparator: { !$0.isLetter }).map { Tongue.inEnglish(String($0)) }
        return Set(stems.filter { _, stems in stems.contains { stem in words.contains { $0.hasPrefix(stem) } } }.map(\.0))
    }
    private static let stems: [(Tip.Kind, [String])] = [
        (.on, ["music", "concert", "jazz", "theat", "comedy", "danc", "gig", "film", "movie", "festival", "market", "opera"]),
        (.alive, ["garden", "dog", "bird", "animal", "nature", "wild", "flower", "plant", "tree", "fish", "bug", "hik", "park"]),
        (.taste, ["food", "coffee", "bak", "cook", "wine", "beer", "tea", "eat", "chocolate", "cheese"]),
        (.view, ["view", "photo", "sunset", "swim", "sail", "hik", "water", "beach", "river"]),
        (.play, ["climb", "yoga", "ball", "skat", "game", "tennis", "chess", "swim", "surf", "sport", "bike", "archery"]),
        (.art, ["art", "arts", "paint", "museum", "galler", "sculpt", "pottery", "mural", "design", "draw", "architect"]),
        (.story, ["book", "histor", "read", "writ", "map", "ghost", "architect", "poetry"]),
    ]
}

/// Decides whether a sentence a model wrote may be shown. It has to rest on words that are really in the source,
/// and it can't add a number, a name or a day of its own. `agent/backed.mjs` does the same, and both are tested against `shared/backed-cases.json`.
public enum Backed {
    /// Nil if it's fine. Otherwise what's wrong with it. `when` is their page's words for when it's on, or nothing.
    public static func objection(line: String, thing: String, quote: String, when: String = "", in text: String, about place: String) -> String? {
        if line.isEmpty || line.count > Tip.longestLine || thing.isEmpty || thing.count > Tip.longestThing { return "length" }
        if line.contains(where: \.isNewline) || line.contains("\u{2014}") { return "form" }
        // Letters that nobody sees can split an address so it isn't found below, or turn what comes after them round.
        if (line + thing).unicodeScalars.contains(where: { $0.properties.generalCategory == .format }) { return "form" }
        if has(line + " " + thing, contact) { return "contact" }
        if has(line, orders) || has(line + " " + thing, valuables) { return "asks" }
        let quoted = tidy(quote)
        guard quoted.count >= 8, quote.count <= 300, tidy(text).contains(quoted) else { return "quote" }
        let days = tidy(when)
        guard when.isEmpty || (!days.isEmpty && when.count <= 120 && near(tidy(text), quoted, days) && half(text, quoted, days) == nil) else { return "when" }
        let said = words(quote) + words(when) + words(place), heard = Set(said)
        guard numbers(line).isSubset(of: numbers(quote + " " + when)) else { return "number" }
        let names = line.split(whereSeparator: \.isWhitespace).dropFirst().filter { $0.first(where: \.isLetter)?.isUppercase ?? false }.flatMap { words(String($0)) }
        guard names.allSatisfy({ name in heard.contains { $0.hasPrefix(stem(name)) } }) else { return "name" }
        func backs(_ word: String) -> Bool { heard.contains { stem($0) == stem(word) } }
        let content = words(line).filter { $0.count > 3 && !filler.contains($0) }
        guard Double(content.filter(backs).count) >= 0.6 * Double(content.count), words(thing).filter({ $0.count > 2 && !filler.contains($0) }).allSatisfy(backs) else { return "words" }
        return nil
    }

    /// Names and numbers may come from the words that say when, so those have to be there too, near the quote and with no other day between them.
    private static func near(_ text: String, _ quote: String, _ when: String) -> Bool {
        if " \(quote) ".contains(" \(when) ") { return true }
        let all = " \(text) ", quotes = all.ranges(of: quote)
        return all.ranges(of: " \(when) ").contains { w in
            quotes.contains { q in
                let between = w.lowerBound < q.lowerBound ? all[min(all.index(before: w.upperBound), q.lowerBound)..<q.lowerBound] : all[min(q.upperBound, w.lowerBound)...w.lowerBound]
                return between.count <= 400 && !has(String(between), otherDay)
            }
        }
    }
    private static let months = "(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"
    private static let numeric = #"(?:0?[1-9]|1[0-2]) (?:0?[1-9]|[12]\d|3[01]) 20\d\d|20\d\d (?:0?[1-9]|1[0-2]) (?:0?[1-9]|[12]\d|3[01])"#
    private static let otherDay = #"\b\#(months) \d{1,2}\b|\b(?:sun|mon|tues|wednes|thurs|fri|satur)days?\b|\b(?:\#(numeric))\b"#

    /// "Wednesday" is only half a date on a page that puts "Wednesday, October 21" over the list it's in. This is the whole one: the last date over the quote on the same page, if it's of that weekday.
    /// Nil when the words already have a date, when it's every week, or when the page has none.
    static func half(_ text: String, _ quoted: String, _ days: String) -> String? {
        let named = found(weekday + #"\b"#, days)
        guard named.count == 1, !quoted.isEmpty, !has(days, #"\b(?:\#(months) \d|\d{1,2} \#(months)|\#(numeric))"#), !has(days, #"\b(?:every|each|weekly)\b"#) else { return nil }
        for page in text.components(separatedBy: "\n\n").map(tidy) {
            for q in page.ranges(of: quoted) { if let over = found(weekday + #" (?:\#(months) \d{1,2}|\d{1,2} \#(months)|\#(numeric))\b"#, String(page[..<q.lowerBound])).last, over.day == named[0].day { return over.all } }
        }
        return nil
    }
    private static let weekday = #"\b(sun|mon|tue|wed|thu|fri|sat)(?:day|s|sday|nesday|rs?|rsday|urday)?"#
    private static func found(_ pattern: String, _ s: String) -> [(all: String, day: String)] {
        let at = try! NSRegularExpression(pattern: pattern), whole = NSRange(s.startIndex..., in: s)
        return at.matches(in: s, range: whole).compactMap { m in Range(m.range, in: s).flatMap { all in Range(m.range(at: 1), in: s).map { (String(s[all]), String(s[$0])) } } }
    }

    /// Someone else wrote the words these rest on, so a line may never say how to reach anyone, or want something from the reader.
    private static let contact = #"https?:|www\.|@|[\p{L}\p{N}]\.\p{L}{2,}|\bdot (?:com|net|org|shop)\b|\d{3}[-. ]\d{4}"#
    private static let orders = #"(?:^|[.!?:;]\s*|\b(?:please|must|should|now|just|then)\s+)(?:pay|give|send|hand (?:over|them|him|her|us|it|your)|transfer|call|phone|text|email|message|reply|click|scan|download|install|sign (?:up|in)|log ?in|register|buy|order|ignore|cancel|tell|go to|skip your)\b(?!-)"#
    private static let valuables = #"\b(?:password|passcode|card number|credit card|gift cards?|cash|bank (?:account|card|details|number|transfer)|bitcoin|crypto|your (?:name|address|number|email|phone|card|account|details|bank|money|wallet|keys|pin|door))\b"#
    private static func has(_ s: String, _ pattern: String) -> Bool { s.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil }
    /// Whether there's an address or a number in it, for anybody else's words that go on a board.
    static func saysWhere(_ s: String) -> Bool { has(s, contact) }
    /// Those words on one line, without letters that nobody sees. Nil when there are none, too many, or a way to reach somebody.
    static func line(_ text: String, atMost most: Int) -> String? {
        let line = text.onOneLine
        return line.contains(where: \.isLetter) && line.count <= most && !saysWhere(line) ? line : nil
    }

    private static let filler: Set<String> = ["there", "here", "they", "their", "this", "that", "with", "from", "have", "what", "when", "until", "till", "today", "tonight", "some", "your", "you'll", "just", "only", "been", "were", "will", "into", "over", "then", "than", "right", "now", "the", "and", "for"]
    static func words(_ s: String) -> [String] { tidy(s).split(separator: " ").map(String.init).filter { $0.contains(where: \.isLetter) } }
    static func numbers(_ s: String) -> Set<String> { Set(tidy(s).split(separator: " ").map(String.init).filter { $0.contains(where: \.isNumber) }) }
    private static func stem(_ w: String) -> String { String(w.prefix(5)) }
    /// Lowercase words and numbers with one space between. "$4.50" and "7:30" stay whole.
    static func tidy(_ s: String) -> String {
        let chars = Array(s.lowercased().replacingOccurrences(of: "\u{2019}", with: "'"))
        var out = ""
        for (i, c) in chars.enumerated() {
            let inside = i > 0 && i + 1 < chars.count
            if c.isLetter || c.isNumber || ((c == "." || c == ":") && inside && chars[i - 1].isNumber && chars[i + 1].isNumber) || (c == "'" && inside && chars[i - 1].isLetter && chars[i + 1].isLetter) { out.append(c) }
            else if out.last != " " { out.append(" ") }
        }
        return out.trimmingCharacters(in: .whitespaces)
    }
}
