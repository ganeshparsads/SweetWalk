import Foundation
import Testing
@testable import SweetWalkCore

/// The list of places to get to one day, and the thirteen kinds of label.
struct WantToGoTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), here = Dot(40.71, -74)
    /// A place that many minutes north of here, in a straight line.
    private func place(_ name: String, _ minutes: Double, _ address: String? = nil) -> SavedPlace {
        SavedPlace(Spot(name: name, latitude: here.latitude + minutes * Reach.meters(in: 1) / 111_320, longitude: here.longitude, minutes: 0, address: address), added: at(9, day: 2))
    }

    @Test func theNearestComesFirstAndWhatsTooFarIsApart() throws {
        var s = somebody(); s.rules.longestWalk = 25; for it in [place("Kite Hill", 60), place("Lucky Fold", 20), place("Slow Pour", 5), place("The Cellar", 40)] { let isNew = s.save(it); #expect(isNew) }
        let (near, far) = s.closeEnough(from: here); #expect(near.map(\.name) == ["Slow Pour", "Lucky Fold"] && far.map(\.name) == ["The Cellar", "Kite Hill"])
        s.rules.longestWalk = 120; #expect(s.closeEnough(from: here).far.isEmpty && s.closeEnough(from: here).near.count == 4)
        #expect(Stall.minutes(to: place("Next door", 0), from: here) == 1, "nowhere is no minutes away")
    }
    @Test func undoPutsItBackWhereItWas() throws {
        var s = somebody(); for it in [place("A", 5), place("B", 10), place("C", 15)] { s.save(it) }
        let was = s.wishes, at = 1, gone = was[at]; s.unwish(gone.id); #expect(s.wishes.count == 2)
        s.putBack(gone, at: at); #expect(s.wishes == was); s.putBack(gone, at: 0); #expect(s.wishes == was, "it's there once"); s.unwish(gone.id); s.putBack(gone, at: 99); #expect(s.wishes.last?.id == gone.id)
    }
    @Test func aLineSaysTheStreetAndAboutHowFar() {
        let it = place("Lucky Fold", 20, "12 Example Street, Oldtown"); #expect(words.whereabouts(it, 22) == "Example Street, about 22 minutes on foot" && words.whereabouts(it, nil) == "Example Street" && words.whereabouts(place("X", 5), 5) == "About 5 minutes on foot")
    }

    /// "12 4th Ave" was "th Ave" on a real phone.
    @Test func aStreetKeepsTheNumberItsNamedAfter() {
        for (address, street) in [("12 4th Ave, Oldtown", "4th Ave"), ("4th Ave, Oldtown", "4th Ave"), ("500 21st St", "21st St"), ("12 Example Street, Oldtown", "Example Street"), ("23 1/2 Main St", "Main St"), ("12B Main St", "Main St")] {
            #expect(words.street(place("X", 5, address)) == street, "\(address)")
        }
        #expect(words.street(place("X", 5, "12, Oldtown")) == nil && words.street(place("X", 5)) == nil)
    }

    // MARK: Labels

    /// Whatever label a walk can bring has its place on the page, and only one of the thirteen.
    @Test func everyKindHasItsPlace() {
        var s = Stall(now: at(9), secret: secret); let none = s.labels(calendar: cal, degrees: .fahrenheit); #expect(none.map(\.kind) == LabelKind.allCases && none.count == 13 && none.allSatisfy(\.got.isEmpty))
        for degrees in [Degrees.fahrenheit, .celsius] { #expect(Set(LabelKind.allCases.map { $0.comes(degrees) }).count == 13 && LabelKind.allCases.allSatisfy { !$0.label.isEmpty }) }
        s = KeepTests.walked(); let all = s.stickers(calendar: cal, degrees: .fahrenheit); #expect(!all.isEmpty && all.allSatisfy { LabelKind($0) != nil }, "\(all.map(\.id))")
        #expect(s.labels(calendar: cal, degrees: .fahrenheit).reduce(0) { $0 + $1.got.count } == all.count)
    }
}
