import Foundation

/// Who makes something as a matter of course, without saying so in their name. A map mostly goes by names, so in the middle of a Chinatown it can know nobody for dumplings.
/// Nobody has looked at their menus. That's why a board says they may have it, for as long as no menu says so.
enum Kitchen {
    /// What's looked for, and who else makes it, the likeliest first. Every one more is a question to the map, and is only asked when there's none of the ones before it near.
    private static let makers: [(dish: String, by: [String])] = [
        ("dumpling", ["dim sum", "chinese restaurant", "asian restaurant", "polish restaurant"]), ("wonton", ["chinese restaurant"]), ("potsticker", ["chinese restaurant"]), ("gyoza", ["japanese restaurant"]), ("pierogi", ["polish restaurant"]),
        ("ramen", ["japanese restaurant"]), ("udon", ["japanese restaurant"]), ("soba", ["japanese restaurant"]), ("sushi", ["japanese restaurant"]), ("pho", ["vietnamese restaurant"]), ("banh mi", ["vietnamese restaurant"]), ("pad thai", ["thai restaurant"]),
        ("curry", ["indian restaurant", "thai restaurant"]), ("taco", ["mexican restaurant"]), ("burrito", ["mexican restaurant"]), ("quesadilla", ["mexican restaurant"]), ("tamale", ["mexican restaurant"]), ("pizza", ["italian restaurant"]), ("bagel", [Venue.bakery.search]),
    ].map { (plain($0), $1) }
    /// What they're called on a board. A bakery has a name already.
    private static let called = ["dim sum": "dim sum", "chinese restaurant": "a Chinese restaurant", "asian restaurant": "an Asian restaurant", "polish restaurant": "a Polish restaurant", "japanese restaurant": "a Japanese restaurant", "vietnamese restaurant": "a Vietnamese restaurant",
        "thai restaurant": "a Thai restaurant", "indian restaurant": "an Indian restaurant", "mexican restaurant": "a Mexican restaurant", "italian restaurant": "an Italian restaurant"]

    private static func plain(_ words: String) -> String { Gist.words(words).map(Gist.stem).joined(separator: " ") }
    static func makers(of search: String) -> [String] { let said = " \(plain(search)) "; return makers.first { said.contains(" \($0.dish) ") }?.by.filter { $0 != search } ?? [] }
    static func words(for search: String) -> String? { called[search].map { say(kept: $0) } }
}
