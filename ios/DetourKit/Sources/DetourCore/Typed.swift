import Foundation

/// What somebody typed can be something to eat, a person, somewhere, or something to do.
public enum Typed: String, CaseIterable, Sendable {
    case food, person, place, toDo

    public var name: String { switch self { case .food: say("Food"); case .person: say("Someone"); case .place: say("Somewhere"); case .toDo: say("Something to do") } }
    /// How it goes on the list. Something to do is done somewhere.
    public var kind: Want.Kind { switch self { case .food: .food; case .person: .person; case .place, .toDo: .place } }

    /// What there is to tap, on the tiles at setup and on their own page later, in the language someone picked and ready to go into a sentence: something to eat, someone, somewhere and things to do.
    public static var ready: [(words: String, typed: Typed)] { prepared.map { (say(kept: $0.words), $0.typed) } }
    /// People believe a suggestion, so every one of them leads to a real place. The last words are what a map gets asked, and `docs/joys.json` says in how many of five US cities it finds that. The things to do have places of their own, in `Joy`.
    static let prepared: [(words: String, typed: Typed, search: String?)] = [
        ("dumplings", .food, "dumplings"), ("good coffee", .food, "coffee"), ("ice cream", .food, "ice cream"), ("a friend", .person, "cafe"), ("a park", .place, "park"), ("the water", .place, "marina"),
        ("Live music", .toDo, nil), ("Climbing", .toDo, nil), ("Books", .toDo, nil), ("Dogs", .toDo, nil), ("Art", .toDo, nil), ("somewhere new", .place, "park"),
        ("a bakery", .food, "bakery"), ("noodles", .food, "noodles"), ("a garden", .place, "garden"), ("a good view", .place, "park"), ("a group", .person, "cafe"),
        ("Comedy", .toDo, nil), ("Theater", .toDo, nil), ("Museums", .toDo, nil), ("Dancing", .toDo, nil), ("Swimming", .toDo, nil), ("Board games", .toDo, nil),
    ]

    // MARK: Guessing

    /// What it sounds like, when the words give it away. A guess, for the person to correct, and nil when there's no telling.
    public static func guess(_ words: String) -> Typed? {
        // "A park and then an ice cream" starts at a park.
        if let turn = Want.inTurn(words) { return guess(turn.first) }
        if let ready = prepared.first(where: { Tongue.isSame(words.trimmingCharacters(in: .whitespacesAndNewlines), $0.words) }) { return ready.typed }
        if isSomeone(words) { return .person }
        if Film.isNamed(in: words) { return Film.couldBeSomeone(words) ? nil : .toDo }
        // "Yoga in the park" is about yoga, and "the view at sunset" about the view.
        let about = Gist.first(words), said = Gist.words(about).filter { !Gist.small.contains($0) }.map(Tongue.inEnglish)
        guard let last = said.last, let head = Tongue.current == .spanish ? said.first : last else { return nil }
        if classes.contains(last) || classes.contains(head) { return .toDo }
        // "Powell's Books" is a shop.
        if about.contains(" "), about.contains(where: "'\u{2019}".contains), about.split(separator: " ").allSatisfy({ $0.first?.isUppercase == true }), !Lookup.isFood(about) { return .place }
        if let venue = Venue(called: about) { return venue.isFood ? .food : .place }
        if said.contains(where: ["somewhere", "place", "spot", "lugar", "sitio"].contains) { return .place }
        // Two words or more that are on the list by themselves: "baking bread" isn't bread, and "wine tasting" isn't a glass of wine.
        if said.count > 1, Pastime.isListed(about) { return .toDo }
        if Lookup.isFood(about) { return .food }
        // "The woods" are somewhere, and "waterfalls" are something they like.
        let isAnySuch = head.hasSuffix("s") && !articles.contains(Gist.words(about)[0]) && Pastime.isListed(about)
        if !isAnySuch, isSomewhere(about, head) { return .place }
        return Pastime.at(about) != nil || Pastime.itsOwn(about) != nil || Pastime.at(words) != nil || said.contains(where: isDoing) || Tongue.current == .spanish && isDoingInSpanish(head) ? .toDo : nil
    }

    /// "My sister", "Aunt Rosa", "my friend Sam", and "an evening with Maya". A name by itself could be anything.
    static func isSomeone(_ words: String) -> Bool {
        let company = Gist.company(words), who = company ?? Gist.alone(words), said = who.split(whereSeparator: \.isWhitespace).map(String.init).filter { !Gist.isVague($0) && !["old", "best"].contains($0.lowercased()) }
        guard let first = said.first.map({ Gist.words($0).joined() }), company != nil || !who.split(whereSeparator: \.isWhitespace).contains(where: { ["with", "con"].contains($0.lowercased()) }) else { return false }
        if people.contains(first) { return said.dropFirst().allSatisfy { people.contains(Gist.words($0).joined()) || $0.first?.isUppercase == true } }
        return company != nil && Pastime.at(who) == nil && !Lookup.isFood(who)
    }
    /// "The Grotto" is a place because it has a name, and "the zoo" because everybody knows that one.
    private static func isSomewhere(_ words: String, _ head: String) -> Bool {
        places.contains(head) || head.hasSuffix("s") && places.contains(String(head.dropLast())) || Lookup.isName(words) && articles.contains(Gist.words(words)[0])
    }
    private static let articles: Set<String> = ["the", "a", "an", "my", "el", "la", "los", "las", "un", "una", "mi"]
    private static func isDoing(_ word: String) -> Bool { word.count > 5 && word.hasSuffix("ing") && !["thing", "evening", "morning", "spring", "string", "ceiling", "building", "wedding", "pudding", "sibling", "darling", "clothing", "during", "nothing", "something", "anything", "everything"].contains(word) }
    /// "Pasear", "leer", "escribir".
    private static func isDoingInSpanish(_ word: String) -> Bool { word.count > 3 && ["ar", "er", "ir"].contains { word.hasSuffix($0) } && !["mujer", "ayer", "hogar", "collar", "azar"].contains(word) }

    static let people: Set<String> = ["friend", "friends", "buddy", "buddies", "pal", "pals", "mate", "sister", "sisters", "brother", "brothers", "siblings", "mom", "mum", "mommy", "mother", "dad", "daddy", "father", "parents", "grandma", "grandpa", "grandmother", "grandfather", "grandparents", "granny", "nana",
        "aunt", "auntie", "uncle", "cousin", "cousins", "niece", "nephew", "son", "sons", "daughter", "daughters", "kid", "kids", "children", "toddler", "toddlers", "grandkids", "baby", "wife", "husband", "partner", "girlfriend", "boyfriend", "fiance", "fiancee", "family", "neighbor", "neighbors", "neighbour", "neighbours",
        "roommate", "roommates", "flatmate", "coworker", "coworkers", "colleague", "colleagues", "someone", "somebody",
        "amigo", "amiga", "amigos", "amigas", "hermana", "hermano", "hermanas", "hermanos", "mama", "papa", "madre", "padre", "padres", "abuela", "abuelo", "abuelos", "tia", "tio", "tios", "prima", "primo", "primos", "sobrina", "sobrino", "hija", "hijo", "hijos", "hijas", "nino", "nina", "ninos", "ninas", "nietos", "esposa", "esposo", "marido", "novia", "novio", "pareja", "familia",
        "vecina", "vecino", "vecinos", "companera", "companero", "companeros", "alguien"]
    /// The ones who'd rather be on a swing than at a table.
    static let kids: Set<String> = ["kid", "kids", "children", "toddler", "toddlers", "grandkids", "hijos", "hijas", "ninos", "ninas", "nietos"]
    private static let classes: Set<String> = ["class", "classes", "lesson", "lessons", "club", "clubs", "workshop", "workshops", "course", "courses", "meetup", "meetups", "league", "clase", "clases", "curso", "cursos", "taller", "talleres"]
    /// Whether a map finds these when they're typed in as they are. Nobody finds a quiet corner that way, only a shop on one.
    static func isOnMaps(_ word: String) -> Bool { !unmapped.contains(word) && isPlace(word) }
    static func isPlace(_ word: String) -> Bool { places.contains(word) || word.hasSuffix("s") && places.contains(String(word.dropLast())) }
    private static let unmapped: Set<String> = ["corner", "city", "town", "village", "neighborhood", "neighbourhood", "street", "avenue", "alley", "lane", "path", "office", "bench", "center", "centre", "uptown", "downtown", "field", "track", "station", "hotel", "airport", "school", "college", "barrio", "ciudad", "centro", "calle"]
    /// What a place is called when it isn't called by its name.
    private static let places: Set<String> = ["park", "playground", "trail", "path", "garden", "marina", "landmark", "campus", "field", "court", "stadium", "arena", "museum", "gallery", "library", "bookshop", "bookstore", "shop", "store", "venue", "theater", "theatre", "cinema", "church", "temple", "mosque", "synagogue", "cathedral", "chapel",
        "center", "centre", "gym", "studio", "pool", "rink", "spa", "market", "mall", "office", "zoo", "aquarium", "planetarium", "observatory", "arboretum", "greenhouse", "conservatory", "downtown", "uptown", "waterfront", "riverfront", "boardwalk", "promenade", "square", "plaza", "street", "avenue", "alley", "lane", "track", "castle", "palace", "tower",
        "monument", "memorial", "cemetery", "fountain", "bridge", "pier", "harbor", "harbour", "dock", "wharf", "river", "lake", "pond", "creek", "canal", "waterfall", "beach", "sea", "ocean", "bay", "coast", "shore", "island", "forest", "woods", "hill", "hilltop", "mountain", "canyon", "cave", "meadow", "view", "sunset", "sunrise", "rooftop", "viewpoint", "overlook", "lookout", "bench",
        "neighborhood", "neighbourhood", "corner", "city", "town", "village", "farm", "station", "airport", "hotel", "school", "university", "college", "courthouse", "skatepark", "lighthouse", "vineyard", "winery", "barrio", "ciudad", "centro", "calle", "tienda"]
}
