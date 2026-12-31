import Foundation

/// What's worth it at a place, from what other people have already written down about it. Every line comes from a record by a plain rule.
/// If the rules can't make a good sentence of one, it's left out.
public enum Sights {
    /// What's worth mentioning on the map, by OpenStreetMap's word for it, and what a neighbor would call it.
    /// The uncommon comes before the everyday: they're in the order they were counted on 28 squares of seven cities, from two climbing walls to 220 playgrounds.
    static let worth: [String: (kind: Tip.Kind, called: String, place: Int)] = {
        let counted: [(String, Tip.Kind, String)] = [
            ("climbing", .play, "climbing wall"), ("disc_golf", .play, "disc golf course"), ("beachvolleyball", .play, "beach volleyball court"), ("skateboard", .play, "skatepark"),
            ("miniature_golf", .play, "mini golf course"), ("volleyball", .play, "volleyball court"), ("boules", .play, "boules court"), ("table_tennis", .play, "ping-pong table"),
            ("american_handball", .play, "handball court"), ("chess", .play, "chess table"), ("soccer", .play, "soccer field"), ("dog_park", .play, "dog park"),
            ("pickleball", .play, "pickleball court"), ("picnic_site", .play, "picnic spot"), ("softball", .play, "ball field"), ("baseball", .play, "ball field"),
            ("tennis", .play, "tennis court"), ("basketball", .play, "basketball court"), ("playground", .play, "playground"),
            ("viewpoint", .view, "viewpoint"), ("fountain", .view, "fountain"), ("artwork", .art, "artwork"),
        ]
        return Dictionary(uniqueKeysWithValues: counted.enumerated().map { place, row in (row.0, (kind: row.1, called: row.2, place: place)) })
    }()

    /// Things to do and look at from map squares that are already here, so asking costs nothing and tells nobody.
    public static func around(_ place: Dot, on grounds: [Ground], within meters: Double = 200, now: Date) -> [Tip] {
        let near = grounds.flatMap(\.things).compactMap { thing -> (tip: Tip, order: [Double])? in
            let away = place.meters(to: thing.at)
            guard away <= meters, let worth = worth[thing.kind] else { return nil }
            let name = worth.kind == .play ? nil : name(thing.name), line: String
            if let name, name.contains("Fountain") { line = say("\(name) is close by.") }
            else if let name { line = say("There's \(say(kept: worth.called.withArticle)) called \(name) close by.") }
            else { line = say("There's \(say(kept: worth.called.withArticle)) close by.") }
            // The map is drawn again every week, so it was true some time in the last one. Hardly anything on it moves, so it's good for a month.
            let tip = Tip(worth.kind, name ?? say(kept: worth.called), line, from: .map, asOf: now - 7 * 86400, until: now + 30 * 86400)
            return (tip, [name == nil ? 1 : 0, Double(worth.place), away])
        }
        var seen = Set<String>()
        return near.sorted { $0.order.lexicographicallyPrecedes($1.order) }.map(\.tip).filter { seen.insert($0.id).inserted }
    }

    /// A name fit to say out loud. People type these in by hand, so some are labels, asides or whole sentences, and those are no name at all.
    static func name(_ typed: String?) -> String? {
        guard var name = typed?.replacingOccurrences(of: "\u{2019}", with: "'") else { return nil }
        // "Rosenberg Fountain (Hebe)" is Rosenberg Fountain.
        if let aside = name.firstIndex(of: "(") { name = String(name[..<aside]) }
        name = name.filter { !"\"\u{201C}\u{201D}".contains($0) }.trimmingCharacters(in: .whitespaces)
        let letters = name.filter(\.isLetter)
        if letters.count > 4, letters.allSatisfy(\.isUppercase) { name = name.capitalized }
        guard isPlain(name), letters.count > 1, name.count <= Tip.longestThing, !["untitled", "unknown", "unnamed"].contains(name.lowercased()) else { return nil }
        // Nor is a web address or a phone number.
        return name.range(of: #"\.\p{L}|\d{3}[-. ]\d{4}"#, options: .regularExpression) == nil ? name : nil
    }

    /// Only letters, numbers and what holds them together. No dashes, brackets, quotation marks or exclamation marks.
    static func isPlain(_ text: String) -> Bool { text.unicodeScalars.allSatisfy { $0.value < 0x250 && ($0.properties.isAlphabetic || " '.,&:-/#0123456789".unicodeScalars.contains($0)) } }

    /// Sunset, if you'd be there for it. Worked out from `Daylight` in Sky.swift.
    public static func sun(arrive: Date, stay: TimeInterval, at place: Dot, calendar: Calendar) -> Tip? {
        guard let set = Daylight.on(arrive, latitude: place.latitude, longitude: place.longitude, calendar: calendar)?.end, set >= arrive, set <= arrive + stay else { return nil }
        // Nobody has to report it, so it's been true all along. The day before is early enough for a walk that's planned tonight.
        let asOf = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -1, to: arrive) ?? arrive)
        return Tip(.view, say("sunset"), say("The sun sets \(Words(calendar: calendar).at(set)), while you're there."), from: .sun, asOf: asOf, until: set)
    }

    /// An address, put together from its parts.
    static func url(_ host: String, _ path: String, _ asks: [(String, String)] = []) -> URL {
        var parts = URLComponents()
        parts.scheme = "https"; parts.host = host; parts.path = path
        if !asks.isEmpty { parts.queryItems = asks.map { URLQueryItem(name: $0.0, value: $0.1) } }
        return parts.url!
    }
    /// To about a hundred meters. That's as near as a service has to know, and it's where the place is, not the person.
    static func rounded(_ degrees: Double) -> String { String(format: "%.3f", degrees) }

    /// Real answers are up to about 140 KB. Something much longer isn't one, and reading it would only hold up the sign.
    static func read<Answer: Decodable>(_ data: Data, with decoder: JSONDecoder = JSONDecoder()) throws -> Answer {
        guard data.count <= 1 << 20 else { throw NoAnswer() }
        return try decoder.decode(Answer.self, from: data)
    }
}

/// Something came back, but not an answer.
struct NoAnswer: Error {}
/// One record of many. One that can't be read is left out, and the rest still count.
struct Readable<Record: Decodable>: Decodable {
    let value: Record?
    init(from decoder: any Decoder) throws { value = try? Record(from: decoder) }
}

extension String {
    /// "a heron", "an owl", "a European starling", "an 11 foot tall sculpture". It goes by the sound.
    var withArticle: String {
        let isVowel = range(of: #"^([aeio8]|u|1[18](\D|\d\d\b|$))"#, options: [.regularExpression, .caseInsensitive]) != nil && range(of: #"^(eu|ew|one|uni|uta)"#, options: [.regularExpression, .caseInsensitive]) == nil
        return (isVowel ? "an " : "a ") + self
    }
}
