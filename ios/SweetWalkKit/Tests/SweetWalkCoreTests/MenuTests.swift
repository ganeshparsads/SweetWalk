import Foundation
import Testing
@testable import SweetWalkCore

/// What somebody's after, held against what's on a menu. The helper never hears what that is.
struct MenuTests {
    /// "Al Pastor Taco: Tacos, 450" is a dish, the part of the menu it's in, and what it costs.
    static func menu(_ lines: [String], whole: Bool = true) -> PlaceCard.Menu {
        let all = lines.map { line -> PlaceCard.Dish in
            let parts = line.split(separator: ": ", maxSplits: 1).map(String.init), more = (parts.dropFirst().first ?? "").split(separator: ", ").map(String.init), cents = more.compactMap { Int($0) }.first
            return PlaceCard.Dish(name: parts[0], section: more.first { Int($0) == nil }, cents: cents)
        }
        return PlaceCard.Menu(isWhole: whole, all: all)
    }
    /// The name of what fits, "nothing" for a whole menu without it, or nil when nobody can say.
    private static func held(_ words: String, _ lines: [String], whole: Bool = true, at place: String = "Corner Market", in tongue: Tongue = .english) -> String? {
        Tongue.$pretend.withValue(tongue) {
            guard let menu = Craving(want(words))?.held(against: Carte(menu(lines, whole: whole)), at: place) else { return nil }
            return menu.all.first?.name ?? (menu.isWhole ? "nothing" : "?")
        }
    }

    @Test(arguments: [
        ("tacos", "Al Pastor Taco: 450"), ("tacos", "Carnitas: Tacos, 450"), ("the best taco in town", "Tacos de Lengua"), ("birria tacos", "Birria: Tacos"), ("dumplings", "Pork Dumplings: Small Plates, 950"), ("dumplings with Sam", "Potstickers (6)"), ("dumplings", "Wonton Soup"),
        ("noodles", "Beef Pho"), ("a bowl of noodles", "Dan Dan Noodles"), ("spicy noodles", "Spicy Miso Ramen"), ("noodles", "Chicken Noodle Soup"), ("ramen", "Tonkotsu Ramen"), ("soup", "Clam Chowder"), ("soup", "Sopa de Tortilla"), ("a burger", "Double Cheeseburger with Fries"), ("a donut", "Glazed Doughnut"),
        ("ice cream", "Helado de Vainilla"), ("ice cream", "Pistachio Gelato"), ("good coffee", "Drip Coffee"), ("coffee", "Café de Olla"), ("good bread", "Pan de Campo"), ("bread", "Sourdough Bread"), ("breakfast", "Breakfast Burrito"), ("lunch", "Soup and Half a Sandwich: Lunch, 1200"), ("fish tacos", "Fish: Tacos"), ("mac and cheese", "Truffle Mac & Cheese"),
        ("khachapuri", "Adjaruli Khachapuri"), ("croissants", "Almond Croissant"), ("pizza", "Margherita: Pizzas"), ("shrimp", "Garlic Prawns"),
    ]) func whatTheyWantIsOnTheMenu(_ words: String, _ line: String) { #expect(Self.held(words, ["Espresso: Drinks, 300", line, "Side of Rice"]) == String(line.split(separator: ": ")[0])) }

    /// In Spanish it's the same menu, and somebody whose app is in English can order at a taqueria too.
    @Test(arguments: [
        ("tacos al pastor", "Al Pastor: Tacos"), ("empanadas", "Beef Empanada"), ("sopa", "Tomato Soup"), ("sopa", "Sopa de Lima"), ("fideos", "Udon Noodles"), ("un helado", "Two Scoops of Ice Cream"), ("pan", "Country Bread"), ("empanadillas", "Pork Dumplings"), ("hamburguesas", "Smashburger"), ("un café con Sam", "Flat White"), ("ensalada", "Caesar Salad"),
    ]) func inSpanishToo(_ words: String, _ line: String) { #expect(Self.held(words, ["Agua Fresca: Drinks, 300", line, "Arroz"], in: .spanish) == String(line.split(separator: ": ")[0])) }

    /// The name can have the word in it, and it's something else.
    @Test(arguments: [("coffee", "Coffee Cake"), ("pizza", "Pizza Fries"), ("tacos", "Taco Salad"), ("tea", "Tea Sandwiches"), ("bread", "Bread Pudding"), ("bread", "Pan Seared Salmon"), ("tacos", "Carne Asada Burrito: Tacos & Burritos"), ("ramen", "Ramen Burger"), ("spicy noodles", "Cold Sesame Noodles")])
    func somethingElseByThatNameIsntIt(_ words: String, _ line: String) { #expect(Self.held(words, [line], whole: false) == nil) }

    @Test func theBestOneIsWhatItsCalledAndWhatItCosts() {
        // Called that before being under that, and one with a price before one without. Otherwise it's the first on the menu.
        #expect(Self.held("tacos", ["Al Pastor: Tacos, 400", "Fish Taco: Specials", "Shrimp Taco: Specials, 600", "Beef Taco: Specials, 500"]) == "Shrimp Taco"); #expect(Self.held("tacos", ["Al Pastor: Tacos", "Fish Taco: Specials"]) == "Fish Taco")
        let menu = Craving(want("dumplings"))!.held(against: Carte(Self.menu(["Rice: 200", "Pork dumplings: Small plates, 950", "Chive dumplings: Small plates, 900"])), at: "Lucky Fold")
        #expect(menu == .init(isWhole: false, all: [.init(name: "Pork dumplings", section: "Small plates", cents: 950)]))
    }

    @Test func aWholeMenuWithoutItSaysSo() {
        for (words, tongue) in [("dumplings", Tongue.english), ("tacos", .english), ("ramen", .english), ("a burger", .english), ("good bread", .english), ("ice cream", .english), ("empanadillas", .spanish), ("sopa", .spanish), ("hamburguesas", .spanish), ("un helado", .spanish), ("empanadas", .spanish)] {
            let other = ["Espresso: Coffee, 300", "Oat Bar: 400", "Fruit: 350"]
            #expect(Self.held(words, other, in: tongue) == "nothing", "\(words)"); #expect(Self.held(words, other, whole: false, in: tongue) == nil, "only some of it was read: \(words)")
        }
    }
    /// Nobody writes these on a menu, and plenty of places leave out the coffee. So a menu without them says nothing.
    @Test func someThingsAreNeverHeldAgainstAPlace() {
        for words in ["coffee", "good coffee", "tea", "lunch", "dinner", "breakfast", "brunch", "something to eat", "something sweet", "something warm", "something new", "food", "a snack", "dessert", "a drink", "a beer", "Korean food", "a bakery", "something from a bakery", "seafood", "chocolate", "lemons, basil, pasta", "lemons", "khachapuri", "a restaurant"] { #expect(Self.held(words, ["Fried Rice: 900", "Boiled Eggs: 300"]) == nil, "\(words)") }
        for words in ["café", "un buen café", "almuerzo", "cena", "algo dulce", "algo caliente", "algo rico", "comida", "postre", "algo de comer", "desayuno", "té", "una cerveza", "una panadería", "mariscos", "limones"] { #expect(Self.held(words, ["Fried Rice: 900", "Boiled Eggs: 300"], in: .spanish) == nil, "\(words)") }
        // It isn't about food, so no menu says anything about it.
        for want in [want("a bookshop", .place), want("live music", .place), want("Maya", .person), want("the Grotto", .place)] { #expect(Craving(want) == nil, "\(want.words)") }
    }
    /// What could be it by another name isn't missing. It's only that nobody can say so.
    @Test func whatCouldBeItIsntMissing() {
        for (words, line) in [("pizza", "Margherita"), ("sandwich", "The Reuben"), ("tacos", "Al Pastor"), ("sushi", "Salmon Nigiri"), ("a burger", "Double Patty Smash"), ("steak", "Ribeye"), ("soup", "Beef Pho"), ("fried chicken", "Karaage"), ("birria tacos", "Carnitas Taco"), ("ice cream", "Single Scoop"), ("bread", "Baguette"), ("cake", "Slice of the Day"), ("tacos", "Fish: Tacos & More")] {
            #expect(Self.held(words, ["Fried Rice: 900", line]) != "nothing", "\(words)")
        }
        // A place that's called that has it, whatever its menu calls it.
        for (words, place) in [("dumplings", "Lucky Dumpling"), ("tacos", "Tacos El Rey"), ("pizza", "Kite Hill Pizzeria"), ("ice cream", "Two Scoops")] { #expect(Self.held(words, ["Number One: 900", "Number Two: 300"], at: place) == nil, "\(place)"); #expect(Self.held(words, ["Number One: 900", "Number Two: 300"]) == "nothing") }
    }
    /// The card of a walk only keeps what they're after, so nothing else on a menu is kept, and nothing about somebody else's wish is said.
    @Test func aWalkKeepsOnlyWhatTheyWant() {
        let there = spot(), deck = deck([(there, card(["menu": ["whole": true, "all": [["name": "Pork dumplings", "in": "Small plates", "cents": 950], ["name": "Fried rice"]]]]))])
        #expect(deck.card(there, for: want("dumplings"))?.menu?.all.map(\.name) == ["Pork dumplings"]); #expect(deck.card(there, for: want("tacos"))?.menu == .init(isWhole: true, all: [])); #expect(deck.card(there, for: want("lunch"))?.menu == nil)
        #expect(deck.card(there, for: want("a bookshop", .place)) != nil && deck.card(there, for: want("a bookshop", .place))?.menu == nil); #expect(deck.card(spot("The Kettle"), for: want("dumplings")) == nil)
    }
}
