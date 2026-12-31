import Foundation
import Testing
@testable import SweetWalkCore

/// The six tiles at setup: what there is to tap, where it leads, and what the list says afterwards.
struct LureTests {
    /// The way the app does it: whatever has to come off does, then it's put on.
    private func tap(_ chip: Lure.Chip, _ lure: Lure, _ s: inout Stall) {
        let (off, goesOn) = s.tapped(chip, among: s.tiles()[lure] ?? [])
        for want in off { if let joy = s.joys.first(where: { $0.id == want.id }) { s.drop(joy) } else { s.remove(want.id) } }
        guard goesOn else { return }
        if chip.typed == .toDo { let kinds = Joy.rules(for: chip.words); s.enjoy(Joy(chip.words, kinds)!, kinds) } else { s.add(Want.typed(chip.words, chip.typed.kind)!) }
    }
    private func names(_ s: Stall, _ lure: Lure) -> [String] { (s.tiles()[lure] ?? []).map(\.name) }
    private func searches(_ chip: Lure.Chip) -> [String] { chip.typed == .toDo ? Joy.known(chip.words)!.map(\.search) : [Lookup.rules(for: want(chip.words, chip.typed.kind)).query] }

    // MARK: Where they lead

    @Test func everyPickLeadsToARealPlace() {
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            for lure in Lure.allCases {
                #expect(lure.chips.count == lure.ready.count && (3...4).contains(lure.chips.count), "\(lure): one that isn't in the table")
                for chip in lure.choices { for search in searches(chip) { #expect(Counted.isFound(search), "\(chip.name) asks for \(search): \(Counted.shared.found[search] ?? 0) of five") } }
                #expect(Set(lure.chips.map(\.name)).count == lure.chips.count && lure.sign.count == 2 && lure.chips.allSatisfy { $0.name.count <= 14 })
            }
        } }
    }
    /// "Any of it" is one thing on the list, and it can lead to any of what's on the tile.
    @Test func anyOfItCanBeAnyOfIt() {
        for lure in Lure.allCases where lure != .friend {
            let any = Set(searches(lure.first)); #expect(any.count > 1)
            for chip in lure.chips { #expect(!any.isDisjoint(with: searches(chip)), "\(lure.name) never leads to \(chip.name)") }
        }
        #expect(Lure.friend.first == Lure.friend.chips[0], "anybody is a friend")
        #expect(Set(Joy.anyOfIt.map(\.words)) == Set(Lure.allCases.filter { $0 != .friend }.map(\.called)))
    }
    /// Two things on the list with the same words are one thing, so then a pick would have nowhere of its own to go.
    @Test func noTwoOfThemHaveTheSameWords() {
        let all = Typed.prepared.filter { $0.typed != .toDo }.map(\.words) + Joy.written.flatMap { $0.kinds.map(\.words) }
        #expect(Set(all).count == all.count, "\(Dictionary(grouping: all) { $0 }.filter { $1.count > 1 }.keys.sorted())")
        for joy in Joy.anyOfIt { for kind in joy.kinds { #expect(Kind.of(Want(kind.words, Joy(joy.words, joy.kinds)!.kind, joy: UUID(), search: kind.search)!) != .somewhere, "\(kind.words) tells whoever helps nothing") } }
    }
    @Test func goodFoodIsSomethingToEat() {
        var s = blank(); tap(Lure.food.first, .food, &s)
        #expect(s.wants.count == 4 && s.wants.allSatisfy { $0.kind == .food } && s.list.map(\.kind) == [.food])
        #expect(s.wants.allSatisfy { Lookup.rules(for: $0).foodOnly }, "a shop called Noodles won't do")
        tap(Lure.green.first, .green, &s); s.trade([Swap("scrolling"), Swap(Swap.orderingIn)], calendar: cal)
        #expect(s.pair(with: Swap.orderingIn)?.words == "Good food" && s.pair(with: "scrolling")?.words == "Green places")
    }

    // MARK: Tapping

    @Test func aChipTakesThePlaceOfAnyOfIt() {
        var s = blank(); let green = Lure.green, parks = green.chips[0], water = green.chips[3]
        tap(green.first, green, &s); #expect(s.list.map(\.words) == ["Green places"] && names(s, green) == ["Any of it"])
        tap(parks, green, &s); #expect(s.list.map(\.words) == ["a park"] && s.wants.map(\.words) == ["a park"] && names(s, green) == ["Parks"])
        tap(water, green, &s); #expect(names(s, green) == ["Parks", "Water"], "as many as they like")
        tap(Lure.food.first, .food, &s); #expect(names(s, green) == ["Parks", "Water"] && names(s, .food) == ["Any of it"], "each tile has its own")
        tap(green.first, green, &s); #expect(names(s, green) == ["Any of it"] && s.listed("a park") == nil)
        tap(green.first, green, &s); #expect(names(s, green).isEmpty && s.list.map(\.words) == ["Good food"], "a second tap takes it off")
        tap(parks, green, &s); tap(parks, green, &s); #expect(names(s, green).isEmpty)
    }
    @Test func whatTheySayIsReadBackInAnyLanguage() {
        var s = blank(); for lure in Lure.allCases { tap(lure.first, lure, &s) }; tap(Lure.friend.chips[2], .friend, &s); tap(Lure.games.chips[3], .games, &s)
        Tongue.$pretend.withValue(.spanish) {
            #expect(names(s, .food) == ["Lo que sea"] && names(s, .friend) == ["Un amigo", "Un perro"] && names(s, .games) == ["Juegos de mesa"])
            tap(Lure.friend.chips[0], .friend, &s); #expect(names(s, .friend) == ["Un perro"], "and taken off in it")
        }
        #expect(s.tiles().values.joined().count == 6)
    }

    /// An open tile says that it's open, and its chips say what's picked. It used to say "Good food, Any of it" right before a chip called "Good food, any of it", and both were on.
    @Test func anOpenTileIsntASecondThingToChoose() {
        for lure in Lure.allCases { #expect(lure.state([lure.first], isOpen: false) == lure.first.name && lure.state([lure.first], isOpen: true) == "Open" && lure.state([], isOpen: false).isEmpty) }
        #expect(Lure.food.state(Array(Lure.food.chips.prefix(2)), isOpen: false) == Lure.food.chips.prefix(2).map(\.name).joined(separator: ", ")); Tongue.$pretend.withValue(.spanish) { #expect(Lure.food.state([], isOpen: true) == "Abierto") }
    }

    // MARK: Their own words

    @Test func theirOwnWordsFitIntoAnyTile() {
        func said(_ lure: Lure, _ words: String) -> [String] { lure.chips(for: words).map { "\($0.words) \($0.typed)" } }
        #expect(said(.food, "tacos, Sourdough ,  ,?!") == ["tacos food", "Sourdough food"], "commas make several")
        #expect(said(.food, "zebulon") == ["zebulon food"] && said(.green, "zebulon") == ["zebulon place"] && said(.friend, "Maya") == ["Maya person"] && said(.games, "zebulon") == ["zebulon toDo"], "nobody can place it, so it's what the tile is about")
        #expect(said(.food, "my sister") == ["my sister person"] && said(.green, "bird watching") == ["bird watching toDo"], "what it sounds like comes first")
        #expect(Lure.green.chips(for: "parks, A GARDEN, any of it") == [Lure.green.chips[0], Lure.green.chips[1], Lure.green.first], "what there's a chip for is that chip")
    }
    @Test func theyAreFoundAgainOnATileThatFits() {
        var s = blank(); for (words, typed) in [("tacos", Typed.food), ("Maya", .person), ("the zoo", .place), ("the library", .place), ("chess", .toDo), ("karaoke", .toDo), ("falconry", .toDo)] { tap(Lure.Chip(name: words.capitalizedFirst, words: words, typed: typed), .food, &s) }
        #expect(names(s, .food) == ["Tacos"] && names(s, .friend) == ["Maya"] && names(s, .green).contains("The zoo") && names(s, .books) == ["The library"] && names(s, .games).contains("Falconry"))
        #expect(s.tiles().values.joined().count == 7, "none is lost")
        #expect(s.tiles(typed: ["maya": .shows, "tacos": .green])[.shows]?.map(\.name) == ["Maya"], "while they're at it, it's where they typed it")
    }

    // MARK: Coming back for more

    /// Behind their page there's a chip for everything on their list, whatever it is and however long it's been there, and a tap on that takes it off.
    @Test func whateverIsOnTheirListIsOnATileAndComesOff() {
        let all = Typed.prepared.map { ($0.words, $0.typed) } + Joy.written.map { ($0.words, .toDo) } + [("tacos", Typed.food), ("Maya", .person), ("that alley", .place), ("the library", .place), ("chess", .toDo), ("bird watching", .toDo), ("falconry", .toDo), ("zebulon", .toDo)]
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            for (words, typed) in all {
                var s = blank(); tap(Lure.Chip(name: words, words: words, typed: typed), .food, &s); #expect(s.list.count == 1, "\(words)")
                let found = s.tiles().flatMap { lure, chips in chips.map { (lure, $0) } }; #expect(found.count == 1, "\(words) is on \(found.count) tiles")
                for (lure, chip) in found { tap(chip, lure, &s) }
                #expect(s.list.isEmpty && s.wants.isEmpty && s.joys.isEmpty, "\(words) can't be taken off")
            }
        } }
    }
    /// Setup offers a few things on each tile. After the first walk there's more, and nothing that used to have a chip is without one.
    @Test func thereIsMoreToPickTheSecondTime() {
        let atSetup = Set(Lure.allCases.flatMap(\.choices).map(\.words)), later = Set(Lure.allCases.flatMap(\.allChoices).map(\.words)), before = Set(Typed.prepared.map(\.words) + Joy.prepared.map(\.words))
        #expect(before.subtracting(later) == ["Gardens", "Games"], "a garden and board games took their places"); #expect(later.subtracting(atSetup).count == 5)
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) { for lure in Lure.allCases {
            #expect(Set(lure.allChoices.map(\.name)).count == lure.allChoices.count && lure.more.allSatisfy { $0.name.count <= 16 && !$0.words.isEmpty })
            for chip in lure.more { for search in searches(chip) { #expect(Counted.isFound(search), "\(chip.name) asks for \(search)") } }
        } } }
        var s = blank(); tap(Lure.games.more[0], .games, &s); #expect(names(s, .games) == ["Yoga"] && s.tiles()[.games] == [Lure.games.more[0]], "and it's found again as that")
    }
    @Test func neverTwoOfTheSameName() {
        var s = blank(); s.enjoy(Joy("Gardens", Joy.rules(for: "Gardens"))!, Joy.rules(for: "Gardens"))
        let theirs = s.tiles()[.green] ?? [], shown = Lure.green.offers(Lure.green.allChoices, and: theirs)
        #expect(theirs.map(\.words) == ["Gardens"] && shown.count { $0.name == "Gardens" } == 1 && shown.contains(theirs[0]), "the one that's on their list")
        #expect(Lure.green.offers(Lure.green.choices, and: []) == Lure.green.choices && shown.last == Lure.green.first, "any of it comes last")
    }

    // MARK: Painted

    @Test func aTileSaysWhatsPicked() {
        let c = Lure.food.chips
        #expect(Lure.food.sign == ["GOOD", "FOOD"] && Lure.books.sign == ["BOOKS", "& ART"] && Lure.friend.sign == ["SEE A", "FRIEND"])
        #expect(Lure.food.sign(for: []).isEmpty && Lure.food.sign(for: [Lure.food.first]) == ["GOOD FOOD"] && Lure.food.sign(for: Array(c.prefix(2))) == ["COFFEE", "BAKERIES"])
        #expect(Lure.food.sign(for: [Lure.food.first], typing: "tacos") == ["TACOS"], "the way it will be")
        #expect(Lure.food.sign(for: c) == ["COFFEE", "BAKERIES", "NOODLES", "ICE CREAM"] && Lure.food.sign(for: c, typing: "tacos, pie") == ["COFFEE", "BAKERIES", "NOODLES", "+ 3"])
        #expect(Lure.food.sign(for: [c[0]], typing: "the best burger in town") == ["COFFEE", "THE BEST", "BURGER IN TOWN"], "something long gets two lines")
        #expect(Lure.food.sign(for: c, typing: "the best burger in town").count == 4)
    }

    // MARK: Without any

    /// Whoever skips it all still gets a suggestion, made from what's good for most people, with others beside it.
    @Test func skippingItAllStillEndsInASuggestion() async throws {
        var s = blank(); s.meet(); s.passInstead(calendar: cal); s.welcome(); #expect(s.list.isEmpty && s.habits.isEmpty)
        await s.ask(.minutes(15, .soon), Around(town: Town([("park", "Heron Park", 9), ("coffee", "Small Hours", 12), ("bookstore", "Second Chapter", 14)]), now: at(11)))   // before that the bookshop is shut
        let first = try #require(s.current, "\(s.phase)")
        #expect(first.minutes <= 15 && s.others.count == 2 && line(s) == nil, "nobody's told there's nothing on a list they don't have")
    }
    /// Whichever of its places a town has, "Any of it" ends up there.
    @Test(arguments: Lure.allCases) func whateverATownHasOfItIsFound(_ lure: Lure) async {
        for search in searches(lure.first) {
            // Somebody to see only counts once they say that it's with a friend.
            var s = blank(); s.go(withFriend: lure == .friend); s.welcome(); tap(lure.first, lure, &s)
            await s.ask(nil, Around(town: Town([(search, "Crumb & Sons", 14)]), now: at(11)))
            #expect(s.current?.spot.name == "Crumb & Sons", "\(lure) never got to a \(search): \(s.phase)")
        }
    }
}
