import Foundation
import Testing
@testable import SweetWalkCore

/// Where somebody has typed that they are.
struct WhereaboutsTests {
    let elm = Whereabouts("Elm Street", town: "Riverside", Dot(45.52, -122.68))!

    @Test func whatTheyTypeIsOneShortLine() {
        #expect(Whereabouts.tidy("  Elm \n Street ") == "Elm Street"); #expect(Whereabouts.tidy("12\u{202E}3") == "123")
        for nothing in ["", "  ", " , ", "\u{200B}"] { #expect(Whereabouts.tidy(nothing) == nil, "\(nothing)") }
        #expect(Whereabouts.tidy(String(repeating: "a", count: 5000))?.count == 100)
    }
    /// There's an Elm Street in every town.
    @Test func theTownGoesWithIt() {
        #expect(elm.name == "Elm Street, Riverside" && Whereabouts("Riverside", town: "Riverside", elm.at)?.name == "Riverside" && Whereabouts("Elm Street", elm.at)?.name == "Elm Street")
        #expect(Whereabouts("", town: "Riverside", elm.at) == nil && Whereabouts("Elm Street", Dot(91, 0)) == nil && Whereabouts("Elm Street", Dot(0, 181)) == nil)
    }
    /// What they've typed just now comes first. What they've told it to keep never stands in for a phone that knows better.
    @Test func whereALookStarts() {
        var s = somebody(); let phone = Dot(40.71, -74), oak = Whereabouts("Oak Street", Dot(45.6, -122.6))!
        #expect(s.start(typed: nil, phone: nil) == nil); #expect(s.start(typed: elm, phone: phone)?.at == elm.at && s.start(typed: elm, phone: phone)?.around == elm)
        s.keep(around: oak); #expect(s.start(typed: nil, phone: phone)?.at == phone && s.start(typed: nil, phone: phone)?.around == nil)
        #expect(s.start(typed: nil, phone: nil)?.at == oak.at && s.start(typed: nil, phone: nil)?.around == oak && s.start(typed: elm, phone: nil)?.at == elm.at)
        s.keep(around: nil); #expect(s.start(typed: nil, phone: nil) == nil)
    }
    /// Somebody who'd said no to location tapped "Show the way", and the maps app wanted to know where they were, because it had only been told where they were going. So without a yes the way starts where they typed that they are.
    @Test func theWayStartsWhereTheyTyped() throws {
        let oak = Whereabouts("Oak Street", Dot(45.6, -122.6))!, there = outing(leave: at(12, 30))
        var s = somebody(); s.look(now: at(9), calendar: cal); s.putUp(there, from: elm, now: at(9))
        func start(_ to: Spot? = nil, _ typed: Whereabouts? = nil) -> WayStart { s.wayStarts(to: to ?? there.spot, typed: typed, knowsWhere: false) }
        #expect(start() == .typed(elm) && s.wayStarts(to: there.spot, typed: elm, knowsWhere: true) == .phone, "a phone that may say where it is knows better")
        // The one they've said yes to keeps it, also when the app was closed in between, and whatever they've typed since.
        s.yes(now: at(9), calendar: cal); s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); s.keep(around: oak); #expect(start() == .typed(elm) && start(there.spot, oak) == .typed(elm))
        // Any other place is only as good as what they've typed last.
        let other = spot("The Kettle"); #expect(start(other) == .typed(oak) && start(other, elm) == .typed(elm)); s.keep(around: nil); #expect(start(other) == .nobodyKnows)
        // A walk that was found before they said no still has the streets on its map.
        var found = there; found.trail = Trail([Dot(40.72, -74.01), Dot(40.71, -74)]); s = somebody(); s.look(now: at(9), calendar: cal); s.putUp(found, now: at(9)); s.keep(around: oak)
        #expect(start() == .typed(Whereabouts("where you set out", Dot(40.72, -74.01))!)); #expect(s.wayStarts(to: found.spot, typed: nil, knowsWhere: true) == .phone)
    }
}
