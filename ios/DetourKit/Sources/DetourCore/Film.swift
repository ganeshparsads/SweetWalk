import Foundation

/// A film somebody names: "the new Dune", "Dune movie", "see Dune", "watch Dune". Nobody here knows what's out, so it's told by the words around the name.
/// Whoever types one is after a movie theater, and not after a bar of that name. Whether it's on there is for the theater to say, so to a board it's a movie theater and no more.
enum Film {
    static func isNamed(in words: String) -> Bool {
        // Most words have none of these around them.
        guard Gist.words(words).contains(where: { called.contains($0) || seeing.contains($0) || new.contains($0) }) else { return false }
        let alone = Gist.alone(words); guard !Typed.isSomeone(words), Pastime.exactly(alone) == nil, Pastime.itsOwn(alone) == nil else { return false }
        return isCalledOne(alone) || isAfterOne(Gist.first(alone))
    }
    /// "See Maya" and "see Dune" read the same, so there somebody still has to say which it is.
    static func couldBeSomeone(_ words: String) -> Bool {
        let all = Gist.words(Gist.first(words)); return all.contains(where: meeting.contains) && !all.contains(where: new.contains) && told(all).count == 1
    }

    /// "Dune movie", "a movie about Dune" and "la película de Dune". "Movie posters" are posters, and "Elm Street Movies" is the name of a theater.
    private static func isCalledOne(_ words: String) -> Bool {
        let all = Gist.words(words), said = told(all); guard let i = all.firstIndex(where: called.contains), said.contains(where: { !called.contains($0) }) else { return false }
        let isName = words.split(whereSeparator: \.isWhitespace).dropFirst().contains { $0.first?.isUppercase == true && $0.lowercased().hasSuffix("s") && called.contains($0.lowercased()) }
        return !isName && (called.contains(said.last!) || i + 1 < all.count && about.contains(all[i + 1]) || Tongue.current == .spanish && called.contains(said[0]))
    }
    /// "The new Dune" and "watch Dune", where nothing else in it says what they're after: "the new library" is a library, and "watching birds" is about birds.
    private static func isAfterOne(_ words: String) -> Bool {
        let all = Gist.words(words), start = all.prefix { !seeing.contains($0) && !new.contains($0) }; guard start.count < all.count, start.allSatisfy({ before.contains($0) || Gist.small.contains($0) }) else { return false }
        let isNew = new.contains(all[start.count]), rest = Array(all[(start.count + 1)...]), name = told(rest); guard !name.isEmpty, !isNew || start.last.map(articles.contains) == true else { return false }
        // "See the orcas" and "watch planes" are about what there is to look at, unless somebody writes it like a name.
        let isMany = !isNew && !rest.contains(where: new.contains) && name.last!.hasSuffix("s") && !Lookup.isName(words)
        // "The new Thai place" is somewhere to eat. In "The Paper Place" it's written like a name.
        guard !words.split(whereSeparator: \.isWhitespace).contains(where: { somewhere.contains(String($0)) }) else { return false }
        return !isMany && !name.allSatisfy(sights.contains) && !isOurs(name.joined(separator: " "))
    }
    /// What the app has a word for.
    private static func isOurs(_ name: String) -> Bool {
        Kind.named(in: name) != nil || Pastime.at(name) != nil || Pastime.itsOwn(name) != nil || Venue(called: name) != nil || Mood(in: name) != nil || Lookup.isFood(name)
            || name.split(separator: " ").contains { Typed.isPlace(Tongue.inEnglish(String($0))) || Typed.people.contains(String($0)) }
    }
    private static func told(_ words: [String]) -> [String] { words.filter { !Gist.small.contains($0) && !Gist.light.contains($0) && !times.contains($0) } }

    private static let called: Set<String> = ["movie", "movies", "film", "films", "flick", "pelicula", "peliculas", "peli", "pelis"], about: Set<String> = ["about", "called", "named", "de", "del", "sobre"]
    private static let meeting: Set<String> = ["see", "seeing", "ver"], seeing = meeting.union(["watch", "watching"]), new: Set<String> = ["new", "newest", "latest", "nuevo", "nueva", "ultimo", "ultima"], articles: Set<String> = ["the", "that", "this", "el", "la", "esa", "ese"]
    private static let somewhere: Set<String> = ["place", "places", "spot", "spots", "joint", "lugar", "sitio"]
    /// What leads up to seeing one.
    private static let before: Set<String> = ["go", "going", "want", "like", "love", "finally", "lets", "maybe", "ir", "voy", "vamos", "quiero"], times: Set<String> = ["tonight", "today", "tomorrow", "now", "later", "soon", "again", "hoy", "ahora", "luego"]
    /// These are out there for anybody to look at.
    private static let sights: Set<String> = ["tide", "rain", "snow", "fog", "storm", "sky", "moon", "sun", "world", "leaves", "game", "match", "race", "fight", "show", "play", "baby", "marea", "lluvia", "nieve", "luna", "cielo", "mundo", "partido", "juego", "obra"]
}

extension Meaning {
    /// What a model made of it, held against what they typed. A model hears of a new film last, and could take its name for anything. A movie theater is the only place for one, so none of the others is worth trying.
    public func checked(for words: String) -> Meaning { Film.isNamed(in: words) ? Meaning(places: [.cinema], food: food) : self }
}
