import Foundation
import Testing
@testable import SweetWalkCore

struct FitTests {
    private static let file = try! Data(contentsOf: repo.appending(path: "shared/places.json"))
    private let fit = try! JSONDecoder().decode(Fit.self, from: Self.file)
    private func want(_ words: String, _ kind: Want.Kind = .place) -> Want { Want(words, kind)! }

    /// The small model's test goes through the same list, in test/model.test.mjs. If either side changes alone, one of the two goes red.
    @Test func aPlaceHasToGoWithWhatWasAsked() throws {
        let cases = try #require((JSONSerialization.jsonObject(with: Self.file) as? [String: Any])?["cases"] as? [[Any]])
        #expect(cases.count > 50)
        for c in cases {
            let asked = try #require(c[0] as? String), name = try #require(c[1] as? String), kind = try #require(c[2] as? String), does = try #require(c[3] as? Bool)
            #expect(fit.goes(asked, name, kind.isEmpty ? nil : kind) == does, "\(asked): \(name) (\(kind.isEmpty ? "no kind" : kind))")
        }
    }
    /// Whoever wants lemons has to end up where there are some.
    @Test func lemonsComeFromAShopThatHasThem() throws {
        let groceries = try #require((JSONSerialization.jsonObject(with: Self.file) as? [String: Any])?["groceries"] as? [String: Any]), cases = try #require(groceries["cases"] as? [[Any]]); #expect(cases.count > 25)
        for c in cases { let name = try #require(c[0] as? String), does = try #require(c[1] as? Bool); #expect(fit.sellsGroceries(name) == does, "\(name)") }
        let search = Lookup.rules(for: want("lemons", .food)); #expect(fit.keep(search, [("Maison du Vin", "FoodMarket"), ("Elm Street Market", "FoodMarket")]) == [1])
    }
    /// Whoever wants a seat in the library has no use for the one where lawyers look things up.
    @Test func aPlaceForAProfessionOnlyCountsWhereThereIsNoOther() throws {
        let some = try #require((JSONSerialization.jsonObject(with: Self.file) as? [String: Any])?["for some"] as? [String: Any]), cases = try #require(some["cases"] as? [[Any]]); #expect(cases.count > 8)
        for c in cases { let asked = try #require(c[0] as? String), name = try #require(c[1] as? String), does = try #require(c[2] as? Bool); #expect(fit.isForAnybody(asked, name) == does, "\(asked): \(name)") }
        let found: [(name: String, kind: String?)] = [("Elm County Law Library", "Library"), ("Elm Public Library", "Library"), ("Heron Branch", "Library")]
        #expect(fit.keep(Lookup(query: "public library"), found) == [1, 2]); #expect(fit.keep(Lookup(query: "public library"), [found[0]]) == [0], "it's still a library"); #expect(fit.keep(Lookup(query: "law library"), found).contains(0))
    }
    @Test func whatDoesntGoIsLeftOut() {
        let found: [(name: String, kind: String?)] = [("Hot Dog Harry", "Restaurant"), ("Riverside Dog Park", "Park"), ("Elm Park", "Park"), ("Bark Park", nil)]
        #expect(fit.keep(Lookup(query: "dog park"), found) == [1, 3])
        #expect(fit.keep(Lookup(query: "dog park"), [found[0], found[2]]).isEmpty, "nothing beats the wrong place")
        #expect(fit.keep(Lookup(query: "park"), found) == [1, 2], "where a friend is met, and only where the map says that it's a park")
        #expect(fit.keep(Lookup(query: "marina"), [("Marina Furniture", "Store"), ("Marina Vista", nil), ("Heron Cove Marina", "Marina")]) == [2], "nobody goes to a sofa shop for the water")
        #expect(fit.keep(Lookup(query: "dumplings", foodOnly: true), [("E-Tang", "Restaurant")]) == [0], "the map knows food better than we do")
    }
    /// "OMSI" is a museum, and nothing in its name says so.
    @Test func aNameIsTakenAtItsWord() {
        let found: [(name: String, kind: String?)] = [("Museum of Science and Industry", "Museum"), ("Elm Park", "Park")]
        for named in ["OMSI", "the Grotto", "that MoMA place"] {
            let search = Lookup.rules(for: want(named)); #expect(search.isNamed && search.search.isNamed)
            #expect(fit.keep(search, found) == [0], "\(named): the map's first answer, and only that")
        }
        for plain in ["Darts", "a park I’ve never seen", "a place I'd love", "somewhere I haven't been", "the pond"] { #expect(!Lookup.rules(for: want(plain)).isNamed, "\(plain)") }
        #expect(!Lookup.rules(for: want("Thai food", .food)).isNamed && !Lookup.rules(for: Want("a bookshop on Elm", .place, search: "bookstore")!).isNamed)
        #expect(fit.keep(Lookup.rules(for: want("Darts")), found).isEmpty)
    }
}
