import Foundation
import Testing
@testable import SweetWalkCore

struct TypedTests {
    @Test(arguments: [
        ("coffee with Maya", .food), ("tacos al pastor", .food), ("Dumplings", .food), ("a really good croissant", .food), ("hot dogs", .food), ("Joe's Pizza", .food), ("a café", .food), ("Brunch", .food), ("Thai food", .food), ("the best burger in town", .food),
        ("eating tacos", .food), ("milk and eggs", .food), ("a glass of wine", .food), ("lunch with mom", .food), ("a coffee shop", .food), ("a café near the library", .food), ("lemons, basil, pasta", .food), ("a bowl of pho", .food),
        ("the Grotto", .place), ("The Grotto", .place), ("swimming pool", .place), ("The library", .place), ("a park", .place), ("a park I've never seen", .place), ("Farmers market", .place), ("the view at sunset", .place), ("the zoo", .place), ("a bookshop", .place), ("Downtown", .place),
        ("somewhere quiet", .place), ("a quiet place to read", .place), ("a lake", .place), ("Powell's Books", .place), ("bowling alley", .place), ("the beach", .place), ("a bench by the river", .place), ("a cathedral", .place), ("the woods", .place),
        ("my sister", .person), ("Aunt Rosa", .person), ("my best friend Sam", .person), ("the kids", .person), ("time with Maya", .person), ("Grandma", .person), ("an evening with my sister", .person), ("Someone new", .person), ("a day out with Maya", .person),
        ("swimming", .toDo), ("Bird watching", .toDo), ("yoga in the park", .toDo), ("pottery class", .toDo), ("knitting with my sister", .toDo), ("Jazz", .toDo), ("chess", .toDo), ("a concert", .toDo), ("a picnic", .toDo), ("Knit", .toDo), ("baking bread", .toDo), ("book club", .toDo),
        ("photography", .toDo), ("wine tasting", .toDo), ("board games with friends", .toDo), ("Bowling", .toDo), ("trainspotting", .toDo), ("reading in a café", .toDo), ("walking along the river", .toDo), ("sushi making classes", .toDo), ("mountains", .toDo), ("a run", .toDo),
    ] as [(String, Typed)]) func itKnowsWhatYouMean(_ words: String, _ typed: Typed) { #expect(Typed.guess(words) == typed) }

    /// A wrong guess has to be undone, and no guess costs nothing.
    @Test(arguments: ["Maya", "Taylor Swift", "napoleon", "classic cars", "a hammock", "tarot", "", " ", "?!", "🐦", "zzz 555-0100", "the"]) func itSaysNothingWhenItCantTell(_ words: String) { #expect(Typed.guess(words) == nil) }

    @Test(arguments: [
        ("café con Maya", .food), ("helado de chocolate", .food), ("comida tailandesa", .food), ("comer tacos", .food), ("pan dulce", .food), ("arroz con pollo", .food), ("un café", .food),
        ("la biblioteca", .place), ("una piscina", .place), ("un lugar tranquilo", .place), ("la playa", .place), ("el centro", .place), ("un parque que no conozco", .place), ("el agua", .place),
        ("mi hermana", .person), ("Tía Rosa", .person), ("tiempo con amigos", .person), ("los niños", .person),
        ("nadar", .toDo), ("observar aves", .toDo), ("clase de cerámica", .toDo), ("leer en un café", .toDo), ("pasear por el río", .toDo), ("ajedrez", .toDo), ("hornear pan", .toDo),
    ] as [(String, Typed)]) func soItDoesInSpanish(_ words: String, _ typed: Typed) { Tongue.$pretend.withValue(.spanish) { #expect(Typed.guess(words) == typed) } }

    /// A board has room for 48 characters. "A quiet bench with a view of the water and nobod" was on one, and in the question after the walk.
    @Test(arguments: [
        ("a quiet bench with a view of the water and nobody around for an hour", "a quiet bench with a view of the water"), ("somewhere with live music that my sister and I would both like", "somewhere with live music that my sister"),
        ("lemons, basil, pasta, olive oil, two kinds of bread, tomatoes and garlic", "lemons, basil, pasta, olive oil"), ("the kind of noodles my grandmother used to make on Sundays", "the kind of noodles my grandmother used to make"),
        ("una banca tranquila con vista al agua y sin nadie alrededor", "una banca tranquila con vista al agua"), ("un lugar con música en vivo que nos guste a mi hermana y a mí", "un lugar con música en vivo que nos guste"),
        ("limones, albahaca, pasta, aceite de oliva, dos panes, jitomates", "limones, albahaca, pasta, aceite de oliva"), ("dumplings", "dumplings"),
    ]) func whatTheyTypeEndsWhereAWordDoes(_ typed: String, _ kept: String) throws {
        let want = try #require(Want(typed, .place)), joy = try #require(Joy(typed, [])), swap = Swap(want.words)
        #expect(want.words == kept && joy.words == kept && Want(kept, .place)?.words == kept)
        // So it does in everything that's made from it.
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            let words = Words(calendar: cal, locale: Locale(identifier: tongue == .spanish ? "es_US" : "en_US")), all = Set(typed.lowercased().split { !$0.isLetter })
            for line in words.sign(want.words) { #expect(all.isSuperset(of: line.lowercased().split { !$0.isLetter }), "\(line)") }
            #expect(words.instead([swap]).lowercased().contains(kept.lowercased()))
        } }
    }
    /// "A park and then an ice cream" gave three parks, and nobody said a word about the ice cream.
    @Test(arguments: [("a park and then an ice cream", "a park", "an ice cream"), ("a park, then ice cream", "a park", "ice cream"), ("Un parque y luego un helado", "Un parque", "un helado"), ("un parque y después un café", "un parque", "un café")])
    func twoThingsInTurnAreTwo(_ typed: String, _ first: String, _ later: String) throws {
        let turn = try #require(Want.inTurn(typed)); #expect(turn.first == first && turn.later == later)
        let want = try #require(Want.typed(typed, .place)); #expect(want.words == first.lowercased() && want.later == later && Kind.of(want) == .park, "\(want)")
        #expect(Typed.guess(typed) == Typed.guess(first) && Lure.green.chips(for: typed).map(\.words) == [first, later], "two on a list")
        #expect(try JSONDecoder().decode(Want.self, from: JSONEncoder().encode(want)) == want)
    }
    @Test(arguments: ["now and then", "every now and then a park", "then", "music from back then", "then a park", "a park and then", "un helado después de un parque", "mac and cheese", "a park"])
    func oneThingIsOne(_ typed: String) { #expect(Want.inTurn(typed) == nil && Want.typed(typed, .place)?.later == nil) }
    /// The sentence was cut to "... y luego" without a word. Now both halves arrive, and with more than there's room for the field says so.
    @Test func nothingIsCutWithoutAWord() throws {
        let long = "un parque tranquilo con sombra y luego un helado ya"; #expect(long.count == 51 && !Want.isTooLong(long))
        let want = try #require(Want.typed(long, .place)); #expect(want.words == "un parque tranquilo con sombra" && want.later == "un helado ya")
        let full = String(repeating: "a", count: Want.most); #expect(!Want.isTooLong(full) && !Want.isTooLong("  \(full). ") && Want.typed(full, .place)?.words == full)
        for over in [full + "a", "a park and then " + full + "a", full + "a and then a park"] { #expect(Want.isTooLong(over) && Lure.isTooLong("tacos, \(over)"), "\(over)") }
        #expect(!Want.isTooLong("") && !Lure.isTooLong("tacos, \(full), \(full)"), "each thing on a list has the room to itself")
    }
    /// Wherever the end falls. Only one word that fills the board by itself is cut off.
    @Test func noLengthCutsAWord() {
        let words = ["a", "quiet", "bench", "un", "atardecer", "librería", "with", "música", "extraordinarily", "de"]
        for start in words.indices { for count in 1...30 {
            let typed = (0..<count).map { words[(start + $0 * 3) % words.count] }, kept = Want(typed.joined(separator: " "), .place)?.words ?? ""
            #expect(kept.count <= Want.most && Array(typed.prefix(kept.split(separator: " ").count)) == kept.split(separator: " ").map(String.init), "\(kept)")
        } }
        #expect(Want(String(repeating: "a", count: 90), .place)?.words.count == Want.most); #expect(Want(String(repeating: "b", count: 90) + " and more", .place)?.words.count == Want.most)
        #expect(Whereabouts.tidy(",,,,") == nil && Whereabouts.tidy(String(repeating: "Heron Park ", count: 20))?.hasSuffix("Heron Park") == true)
        #expect(Me("Anna Magdalena Bach", picture: 0)?.name == "Anna Magdalena" && Me("Anna Magdalene Jo", picture: 0)?.name == "Anna Magdalene")
        #expect(Along(what: "St.Johns bridge and the long way back by the river", place: nil, at: Dot(41.88, -87.62), meet: at(17), zone: nil).what == "St. Johns bridge and the long way back by the")
    }

    /// "The water" used to ask the map for water, and got shops that sell it.
    @Test func whateverThereIsToTapLeadsToARealPlace() {
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            #expect(Typed.ready.count == 23 && Set(Typed.ready.map(\.typed)) == Set(Typed.allCases))
            for (words, typed) in Typed.ready {
                #expect(Typed.guess(words) == typed && Typed.guess(words.capitalizedFirst) == typed, "\(words)")
                let searches = typed == .toDo ? Joy.known(words)!.map(\.search) : [Lookup.rules(for: want(words, typed.kind)).query]
                for search in searches { #expect(Counted.isFound(search), "\(words) asks for \(search): \(Counted.shared.found[search] ?? 0) of five") }
            }
            let asked = Dictionary(uniqueKeysWithValues: Typed.ready.filter { $0.typed != .toDo }.map { ($0.words, Lookup.rules(for: want($0.words, $0.typed.kind))) })
            #expect(asked[say(kept: "the water")] == Lookup(query: "marina") && asked[say(kept: "a friend")] == Lookup(query: "cafe"), "by the water, and somewhere to sit together")
            #expect(asked[say(kept: "somewhere new")] == Lookup(query: "park", newOnly: true) && asked[say(kept: "good coffee")] == Lookup(query: "coffee", foodOnly: true))
        } }
        for want in Want.starters where want.kind != .person { #expect(Counted.isFound(Lookup.rules(for: want).query), "\(want.words) goes up before there's a list") }
        for joy in Joy.written { for kind in joy.kinds { #expect(Counted.isFound(kind.search), "\(kind.words)") } }
    }
}
