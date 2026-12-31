import Foundation

/// Something to eat that somebody's after, the way a menu would write it: "tacos" is there when there's an Al Pastor Taco, or anything under "Tacos".
/// The helper never hears what that is, so the phone looks for it on the menu by itself.
struct Craving: Sendable {
    /// A word, and every other way to write it.
    private typealias Word = [[String]]
    /// Each word that says what it is, and of those the ones that matter most: "noodles", in "spicy noodles".
    private let words: [Word], main: [Word], isPhrase: Bool
    /// They want any noodles, so pho is as good. Nil for whoever wants pho.
    private let any: Kind?, anyWords: Set<String>
    private let hints: Set<String>, isMeal: Bool
    /// A menu would have it, if they sold it. Nobody writes "lunch" or "something sweet" on one, and plenty leave out the coffee.
    let isDish: Bool

    /// Nil for what isn't something to eat, and for what no menu says anything about.
    init?(_ want: Want) {
        guard want.kind == .food, want.items.count == 1 else { return nil }
        let said = Gist.words(Gist.first(want.after.words)).filter { !Gist.small.contains($0) && !Gist.light.contains($0) && !Self.idle.contains($0) }
        guard !said.allSatisfy(Self.tastes.contains) else { return nil }
        let stems = Self.english(said).map(Gist.stem), kind = Kind.named(in: Self.english(said).joined(separator: " "))
        func ways(_ word: String) -> Word { [[word], Self.english([word])].map { $0.map(Gist.stem) }.flatMap { way in [way] + (Self.alike[way.joined(separator: " ")] ?? []).map { [$0] } } }
        let known = said.filter { word in Self.english([word]).contains { Self.hiding[Gist.stem($0)] != nil || Kind.named(in: $0)?.isFood == true } }
        words = said.map(ways); main = known.isEmpty ? words : known.map(ways); isPhrase = known.isEmpty
        let name = Self.key(kind.flatMap { Self.broad[$0] } ?? "").split(separator: " ").map(String.init), isAny = !name.isEmpty && Set(name).isSubset(of: stems)
        any = isAny ? kind : nil; anyWords = isAny ? Set(name) : []
        hints = Set((stems + [stems.joined(separator: " ")]).flatMap { Self.hiding[$0] ?? [] })
        isMeal = stems.contains(where: Self.meals.contains)
        isDish = kind?.isFood == true && !isMeal && ![.coffee, .tea, .chocolate, .groceries, .farmersMarket].contains(kind!) && Kind.of(want) != .groceries
    }

    /// What a menu says about it: the one thing on it that comes closest, or that it isn't on a whole one, and then nothing's left of that. Nil when neither is sure.
    func held(against menu: Carte, at place: String) -> PlaceCard.Menu? {
        let fits = menu.lines.compactMap { line in rank(line).map { (rank: $0, dish: line.dish) } }
        if let best = fits.map(\.rank).min() {
            // The first of them on the menu, if it says what that costs. One that nobody has to choose anything about comes before that.
            let same = fits.filter { $0.rank == best }.map(\.dish), priced = same.filter { $0.cents != nil }
            return .init(isWhole: false, all: [priced.first { $0.choose != true } ?? priced.first ?? same[0]], by: menu.by)
        }
        guard isDish, menu.isWhole, !([Carte.Text(place)] + menu.lines.flatMap { [$0.name, $0.section] }).contains(where: maybe) else { return nil }
        return .init(isWhole: true, all: [], by: menu.by)
    }
    /// 0 when it's called that, 1 when it's one of those by another name, and 2 when that's the part of the menu it's in. Nil when it's something else.
    private func rank(_ line: Carte.Line) -> Int? {
        // Coffee cake isn't coffee, and pizza fries aren't pizza. A soup with noodles is both.
        let head = line.name.head, other = head.flatMap(Kind.named), isOther = !isMeal && other?.isFood == true && other != any && other != .soup && !words.contains { $0.contains([Gist.stem(head!)]) }
        if covers(line.name.stems, line.name.kind) { return isOther ? nil : covers(line.name.stems) ? 0 : 1 }
        // "Fish" is a taco when it's under "Tacos", and a burrito still isn't.
        return covers(line.name.stems.union(line.section.stems), line.section.kind) && (!isOther || other == .somethingToEat) ? 2 : nil
    }
    private func covers(_ stems: Set<String>, _ kind: Kind? = nil) -> Bool {
        words.allSatisfy { ways in ways.contains { $0.allSatisfy(stems.contains) || any != nil && kind == any && $0.allSatisfy(anyWords.contains) } }
    }
    /// Whether these words could be about it. As long as they could, nobody says it isn't there.
    private func maybe(_ text: Carte.Text) -> Bool {
        func isThere(_ ways: Word) -> Bool { ways.contains { $0.allSatisfy(text.stems.contains) } }
        return !text.stems.isDisjoint(with: hints) || any != nil && text.kind == any || (isPhrase ? main.allSatisfy(isThere) : main.contains(where: isThere))
    }
}

/// A menu, ready to be looked through.
struct Carte: Sendable {
    /// Some words the way they're on it, and what they come to in English. A menu in Portland can be in two languages.
    struct Text: Sendable {
        let stems: Set<String>, kind: Kind?
        /// What it is when all's said: "soup" for a noodle soup, and "burger" for one with fries.
        let head: String?
        init(_ text: String) {
            let words = Gist.words(text), english = Craving.english(words), main = english.prefix { !["with", "w", "in", "on", "over", "and", "con", "y", "en"].contains($0) }
            stems = Set((words + english).map(Gist.stem)); kind = Kind.named(in: english.joined(separator: " ")); head = main.last ?? english.last
        }
    }
    struct Line: Sendable { let dish: PlaceCard.Dish, name, section: Text }
    let isWhole: Bool, lines: [Line], by: PlaceCard.Source?
    init(_ menu: PlaceCard.Menu) {
        let sections = Dictionary(menu.all.compactMap(\.section).map { ($0, Text($0)) }) { a, _ in a }, none = Text("")
        isWhole = menu.isWhole; by = menu.by; lines = menu.all.map { Line(dish: $0, name: Text($0.name), section: $0.section.flatMap { sections[$0] } ?? none) }
    }
}

// MARK: - What menus call things

extension Craving {
    /// What's Spanish in English, whatever language the app is in. "Pan" is bread by itself or before another Spanish word, and "pan seared" isn't.
    static func english(_ words: [String]) -> [String] {
        words.indices.flatMap { i -> [String] in
            let word = words[i], next = i + 1 < words.count ? words[i + 1] : nil
            guard let english = Tongue.known[word], word != "pan" || words.count == 1 || next.map({ ["de", "con", "dulce", "integral", "blanco"].contains($0) }) == true else { return [word] }
            return english.split(separator: " ").map(String.init)
        }
    }
    /// The word that stands for all of a kind. A burrito is on the same list as a taco and isn't one, so tacos aren't here.
    private static let broad: [Kind: String] = [.noodles: "noodles", .dumplings: "dumplings", .soup: "soup", .curry: "curry", .salad: "salad", .pizza: "pizza", .sandwiches: "sandwich", .iceCream: "ice cream", .coffee: "coffee", .tea: "tea"]
    /// What a plate of it comes in, and what anybody would say about anything.
    private static let idle: Set<String> = ["bowl", "cup", "mug", "plate", "slice", "glass", "pint", "piece", "bite", "scoop", "side", "order", "fresh", "healthy", "cheap", "quick", "homemade", "tasty", "delicious", "yummy", "fancy", "simple", "real", "proper", "authentic", "hearty",
        "plato", "taza", "vaso", "trozo", "porcion", "fresco", "fresca", "casero", "casera", "caseros", "caseras", "rico", "rica", "ricos", "ricas", "barato", "barata", "sano", "sana"]
    /// Nobody can tell from a menu what's something sweet. Next to another word these say which one.
    private static let tastes: Set<String> = ["sweet", "savory", "salty", "spicy", "crunchy", "hot", "warm", "cold", "vegan", "vegetarian", "dulce", "dulces", "salado", "salada", "picante", "caliente", "calientes", "frio", "fria", "vegano", "vegana", "vegetariano", "vegetariana"]
    /// A time to eat, a place to do it, or a whole shelf of things. None of these is something on a menu.
    private static let meals = Set(["food", "meal", "snack", "treat", "breakfast", "brunch", "lunch", "dinner", "supper", "dessert", "restaurant", "hall", "truck", "diner", "bistro", "deli", "pub", "bar", "brewery", "bakery", "pastry", "seafood", "fish", "tapas", "barbecue", "bbq",
        "juice", "smoothie", "lemonade", "milkshake", "cider", "beer", "wine", "cocktail", "mocktail", "whiskey", "sake"].map(Gist.stem))
    /// Another way to write the same thing.
    private static let alike: [String: [String]] = table(["donut": "doughnut", "doughnut": "donut", "burger": "hamburger cheeseburger smashburger", "hamburger": "burger cheeseburger", "kebab": "kabob kebap", "falafel": "felafel", "hummus": "houmous", "shrimp": "prawn", "fries": "frites", "mac": "macaroni", "cake": "cheesecake cupcake"])
    /// What it's behind on a menu that doesn't say the word. That's never enough to say it's there, only not to say it isn't.
    private static let hiding: [String: [String]] = table(["pizza": "margherita marinara pepperoni calzone slice pie napoletana diavola bianca rossa", "taco": "pastor carnitas asada barbacoa birria suadero lengua tinga", "burger": "patty smash slider", "sushi": "nigiri maki sashimi roll temaki omakase",
        "sandwich": "reuben blt club hoagie grinder torta melt sub wrap cubano roll toast bagel panini banh croque cheesesteak", "noodles": "mein fun laksa vermicelli yakisoba spaghetti linguine fettuccine", "ramen": "tonkotsu shoyu miso shio", "soup": "broth stew pho ramen pozole menudo minestrone gazpacho chili",
        "salad": "caesar cobb greens slaw", "curry": "masala vindaloo korma madras saag paneer panang massaman rendang katsu", "dumplings": "mandu shumai siu gow xiao ravioli", "ice cream": "scoop cone sundae gelato sorbet pint vanilla pistachio",
        "bread": "sourdough baguette loaf loaves ciabatta focaccia brioche boule rye batard roll toast bolillo", "cake": "torte gateau slice", "cookie": "biscuit biscotti snickerdoodle", "donut": "glazed cruller", "croissant": "cornetto chocolat", "pancake": "flapjack hotcake",
        "steak": "ribeye sirloin filet strip flank skirt porterhouse asada bistec bavette", "fries": "papas poutine chips", "shrimp": "scampi gambas", "fried chicken": "chicken karaage tender wing", "chicken wing": "wing", "kebab": "skewer shish kofta souvlaki", "hot dog": "frank frankfurter wiener bratwurst"])
    private static func key(_ words: String) -> String { Gist.words(words).map(Gist.stem).joined(separator: " ") }
    private static func table(_ words: [String: String]) -> [String: [String]] { Dictionary(uniqueKeysWithValues: words.map { (key($0), Gist.words($1).map(Gist.stem)) }) }
}
