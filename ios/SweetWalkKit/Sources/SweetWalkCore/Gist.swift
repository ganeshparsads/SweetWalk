import Foundation

/// What some words come down to, however they're typed. "Bird watching", "birding" and "watching the birds" are all about birds, and "knit" is knitting.
struct Gist {
    /// Every word that says something, and what's left of those without "playing", "good" and the like. Each is cut down to its stem.
    let said, stems: [String]
    /// What's worth asking a map, in the words they typed.
    let asked: String
    /// Nothing in it says what or where, as in "somewhere nice".
    let isVague: Bool
    /// The words that say it's something to learn: "learning" in "learning Japanese", and "class" in "a Japanese class".
    let lessons: [String]

    init(_ words: String) {
        let every = Self.words(words), all = every.filter { !Self.small.contains($0) }, told = all.filter { !Self.light.contains($0) }
        said = (all.isEmpty ? every : all).map(Self.stem)
        // "Playing" has nothing else in it, and still means something.
        stems = told.isEmpty ? said : told.map(Self.stem); isVague = told.isEmpty
        lessons = all.filter(Self.schooling.contains).map(Self.stem)
        asked = (told.isEmpty ? all.isEmpty ? every : all : told).map(Tongue.inEnglish).joined(separator: " ")
    }
    /// The same whatever order they're in, because "stamp collecting" is "collecting stamps".
    var whole: String { Self.key(said[...]) }
    var key: String { Self.key(stems[...]) }
    private static func key(_ stems: ArraySlice<String>) -> String { stems.sorted().joined(separator: " ") }
    /// Its ends, from the longest, and then its starts: "street photography" is photography, and "painting outside" is painting. In Spanish it's the start that says what it is.
    var runs: [String] {
        guard stems.count > 1, !isVague else { return [] }
        let ends = (1..<stems.count).map { Self.key(stems[$0...]) }, starts = (1..<stems.count).reversed().map { Self.key(stems[..<$0]) }
        return (Tongue.current == .spanish ? starts + ends : ends + starts).filter { !Self.vague.contains($0) }
    }
    static func isVague(_ words: String) -> Bool { Self.words(words).allSatisfy { small.contains($0) || light.contains($0) } }

    // MARK: What it's about

    /// Without who comes along. "Coffee with Maya" is coffee, and a friend's name is nobody else's business.
    static func alone(_ words: String) -> String { cut(words, at: ["with", "con"]) }
    /// What they name first: "the best burger in town" is a burger, and "a café near the library" is a café.
    static func first(_ words: String) -> String { cut(alone(words), at: ["in", "at", "by", "on", "near", "along", "around", "through", "from", "to", "for", "before", "after", "until", "during", "en", "junto", "cerca", "por", "para", "antes", "hasta"]) }
    /// Whoever or whatever follows "with", when there's nothing before it but time: "an evening with Maya" is about her.
    static func company(_ words: String) -> String? {
        let all = words.split(whereSeparator: \.isWhitespace).map(String.init)
        guard let i = all.firstIndex(where: { ["with", "con"].contains($0.lowercased()) }), i > 0, i + 1 < all.count else { return nil }
        let start = all[..<i].joined(separator: " ")
        guard isVague(start), Self.words(start).contains(where: times.contains) else { return nil }
        return all[(i + 1)...].joined(separator: " ")
    }
    /// Nothing is cut when what's before it doesn't say anything yet: "a place to read" is about reading.
    private static func cut(_ words: String, at stops: Set<String>) -> String {
        let all = words.split(whereSeparator: \.isWhitespace).map(String.init)
        guard let i = all.indices.dropFirst().first(where: { stops.contains(all[$0].lowercased()) }) else { return words }
        let start = all[..<i].joined(separator: " ")
        return isVague(start) ? words : start
    }

    // MARK: Words

    /// Lowercase and without accents. "D&D" is two words, and "children's" is one.
    static func words(_ text: String) -> [String] {
        text.filter { !"'\u{2019}".contains($0) }.lowercased().folding(options: .diacriticInsensitive, locale: nil).split { !($0.isLetter || $0.isNumber) }.map(String.init)
    }
    static func stem(_ word: String) -> String {
        var w = word
        if ["news", "rocks"].contains(w) { return w }   // not something new, and not the music
        if w.count > 3, w.hasSuffix("s"), !w.hasSuffix("ss") { w.removeLast() }
        if w.count > 5, w.hasSuffix("ing") {
            w.removeLast(3)
            // "Swimming" is "swim", and "grilling" is "grill".
            if let last = w.last, w.dropLast().last == last, !"lsfz".contains(last) { w.removeLast() }
        }
        if w.count > 3, w.hasSuffix("ie") { return w.dropLast(2) + "y" }
        return w.count > 3 && w.hasSuffix("e") ? String(w.dropLast()) : w
    }
    static let small: Set<String> = ["a", "an", "the", "some", "any", "my", "our", "your", "his", "her", "their", "this", "that", "these", "those", "i", "im", "id", "ive", "me", "we", "us", "it", "its", "of", "for", "in", "on", "at", "to", "by", "from", "into", "near", "with", "and", "or", "is", "be", "just", "can",
        "un", "una", "unos", "unas", "el", "la", "los", "las", "lo", "al", "del", "de", "en", "por", "para", "con", "y", "o", "que", "mi", "mis", "tu", "su", "se"]
    private static let schooling: Set<String> = ["learn", "learning", "practice", "practicing", "class", "classes", "lesson", "lessons", "course", "courses", "workshop", "workshops", "aprender", "practicar", "clase", "clases", "curso", "cursos", "taller", "talleres"]
    private static let times: Set<String> = ["time", "day", "night", "evening", "afternoon", "morning", "weekend", "tiempo", "tarde", "noche", "dia", "rato", "manana"]
    /// What goes with nearly anything, and says nothing about where to go.
    static let light: Set<String> = times.union(["go", "going", "out", "do", "doing", "being", "get", "getting", "have", "having", "play", "playing", "watch", "watching", "see", "seeing", "look", "looking", "listen", "listening", "hear", "hearing", "learn", "learning", "practice", "practicing", "try", "trying", "take", "taking", "make", "making",
        "eat", "eating", "drink", "drinking", "visit", "visiting", "find", "finding", "enjoy", "love", "loving", "like", "want", "more", "really", "good", "great", "nice", "best", "favorite", "new", "cute", "cool", "cozy", "quiet", "little", "big", "local", "nearby", "somewhere", "anywhere", "place", "places", "spot", "spots",
        "something", "anything", "stuff", "things", "thing", "nights", "class", "classes", "lesson", "lessons", "club", "clubs", "group", "groups", "circle", "meetup", "meetups", "session", "sessions", "course", "courses", "workshop", "workshops", "league", "team", "never", "havent", "seen", "been",
        "ir", "voy", "hacer", "ver", "mirar", "jugar", "tocar", "escuchar", "tomar", "practicar", "aprender", "salir", "estar", "ser", "comer", "beber", "algo", "algun", "alguna", "lugar", "lugares", "sitio", "clase", "clases", "curso", "cursos", "taller", "talleres", "grupo", "buen", "bueno", "buena", "buenos", "buenas", "nuevo", "nueva", "nuevos", "nuevas", "mejor", "no", "conozco"])
    /// These say something by themselves, and next to another word hardly anything: rock is music, and painted rocks aren't.
    static let vague: Set<String> = Set(["rock", "metal", "shopping", "games", "cards", "sports", "parties", "festivals", "water", "space", "stars", "tools", "repairs", "letters", "sun", "magic", "design", "travel", "vintage", "work", "blues", "woods",
        "rocks", "hanging", "walking", "running", "rowing", "boxing", "lifting", "spin", "swings", "slides", "catch", "sitting", "reading", "thinking", "animals", "company", "food", "shows", "weather", "dolls", "boots", "knights"].map(stem))
}

extension Tongue {
    /// What the app calls something, in every language it speaks.
    static func names(of english: String) -> [String] { allCases.map { $0.sentences[english] ?? english } }
    /// Whether these words are the app's own for it, in any of them.
    static func isSame(_ words: String, _ english: String) -> Bool { names(of: english).contains { $0.caseInsensitiveCompare(words) == .orderedSame } }
}
