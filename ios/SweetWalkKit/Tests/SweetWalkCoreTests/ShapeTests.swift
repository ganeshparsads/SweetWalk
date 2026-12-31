import Foundation
import Testing
@testable import SweetWalkCore

struct PaintTests {
    @Test(arguments: Paint.all) func everyPairIsReadableAsBodyText(_ p: Paint) { #expect(p.contrast >= 4.5); #expect(p.turned.contrast >= 4.5) }
    /// Words as large as a button's need 3 at least. The button itself is still something to see on the board.
    @Test(arguments: Paint.all) func whatCantBePressedYetCanStillBeRead(_ p: Paint) {
        for p in [p, p.turned] { #expect(Paint.contrast(p.paint, p.faded) >= 3, "\(p.name)"); #expect(Paint.contrast(p.ground, p.faded) >= 1.3, "\(p.name)") }
        #expect(Paint(name: "", ground: 0x102030, paint: 0x90A0B0).faded == 0x304050)
    }
    /// A color says what a walk is for, so it's never up to chance: what nobody knows the kind of is just a walk.
    @Test func everyKindHasTheColorOfWhatItsFor() {
        for (words, purpose) in [("Lemons, basil, pasta", Purpose.food), ("good coffee", .food), ("grandma's steak", .food), ("a park I've never seen", .outdoors), ("the water", .outdoors), ("the view at sunset", .outdoors), ("a mural", .activity), ("live music", .activity), ("a bookshop", .activity), ("climbing", .activity),
                                 ("Maya", .walk), ("that alley", .walk), ("", .walk)] { #expect(Purpose.of(words) == purpose, "\(words)") }
        #expect(Want("Maya", .person).map(Purpose.of) == .people && Want("grandma's special", .food).map(Purpose.of) == .food, "what they said it is counts, also where the words say nothing")
        #expect(Set(Kind.allCases.map(Purpose.of)) == Set(Purpose.allCases) && Kind.allCases.allSatisfy { !$0.isFood || Purpose.of($0) == .food })
    }
    /// Each of the five can be told from the others, and its words can be read in both of its pairs.
    @Test func theFiveAreFive() {
        #expect(Set(Purpose.allCases.map(\.paint.ground)).count == 5 && Set(Purpose.allCases.map(\.tile.paint)).count == 5)
        for one in Purpose.allCases { #expect(one.paint.contrast >= 4.5 && one.tile.contrast >= 4.5 && one.paint.ground == one.tile.ground && one.paint.paint == Paint.page.ground, "\(one)") }
        #expect(Purpose.allCases.allSatisfy { $0.paint.turned.ground == Paint.page.ground }, "turned over it's a page with words in the walk's color")
    }
    /// A card nobody can see is no card.
    @Test(arguments: Paint.all) func aCardStandsOutFromTheBoardItLiesOn(_ p: Paint) {
        for board in Paint.all.flatMap({ [$0, $0.turned] }) {
            for card in [p, p.turned].map({ $0.standing(on: board) }) { #expect(Paint.contrast(card.ground, board.ground) >= 1.3, "\(p.name) on \(board.name)"); #expect(card.contrast >= 4.5) }
        }
        #expect(p.standing(on: p) == p.turned)
    }
    @Test func contrastMatchesTheStandard() {
        #expect(abs(Paint(name: "", ground: 0x000000, paint: 0xFFFFFF).contrast - 21) < 0.01)
        #expect(abs(Paint(name: "", ground: 0x777777, paint: 0xFFFFFF).contrast - 4.48) < 0.01)
    }
}

struct WantTests {
    @Test func wordsAreTidied() {
        #expect(Want("  hot   chocolate. ", .food)?.words == "hot chocolate")
        #expect(Want(" ...", .food) == nil)
        #expect(Want("lemons, basil ,pasta", .food)?.items == ["lemons", "basil", "pasta"])
        #expect(Want(String(repeating: "a", count: 300), .food)!.words.count == 48)
    }
    @Test(arguments: [("lemons, basil, pasta", "grocery store"), ("fresh strawberries", "grocery store"), ("dumplings", "dumplings"), ("pho", "pho"), ("a really good croissant", "bakery"), ("good bread", "bakery"), ("bread, milk", "grocery store"), ("birthday cake and candles", "birthday cake and candles")])
    func foodIsLookedUpWhereItsSold(_ words: String, _ query: String) { #expect(Lookup.rules(for: want(words)).query == query) }
    @Test func aPlaceNeverSeenMeansNew() {
        #expect(Lookup.rules(for: want("a park I’ve never seen", .place)) == Lookup(query: "park", newOnly: true))
        #expect(Lookup.rules(for: want("somewhere new", .place)) == Lookup(query: "park", newOnly: true))
        #expect(Lookup.rules(for: want("the museum", .place)) == Lookup(query: "museum"))
        #expect(Lookup.rules(for: want("Maya", .person)) == Lookup(query: "park"), "nobody's name ever reaches the map")
    }
}
