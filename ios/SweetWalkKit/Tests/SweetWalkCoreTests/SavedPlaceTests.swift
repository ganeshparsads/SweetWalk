import Foundation
import Testing
@testable import SweetWalkCore

/// Particular places someone wants to get to one day.
struct SavedPlaceTests {
    static let home = Dot(40.70, -74.00)
    /// A place this many meters north of home.
    static func north(_ name: String, _ meters: Double) -> SavedPlace { SavedPlace(name, latitude: home.latitude + meters / 111_320, longitude: home.longitude, added: at(9))! }

    /// Goes to the offer that's up and says it was worth it, the way a real walk ends.
    static func walk(_ s: inout Stall) {
        s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal); s.say(.sweet, now: at(12, 46), calendar: cal)
    }

    @Test func aWishIsTidiedLikeAWant() {
        #expect(SavedPlace("  Tartine   Bakery!! ", latitude: 37.76, longitude: -122.42, added: at(9))?.name == "Tartine Bakery")
        #expect(SavedPlace(" ?! ", latitude: 37.76, longitude: -122.42, added: at(9)) == nil, "nothing left of the name")
        #expect(SavedPlace("Nowhere", latitude: .nan, longitude: 0, added: at(9)) == nil)
        #expect(SavedPlace("Off the map", latitude: 91, longitude: 0, added: at(9)) == nil)
        #expect(SavedPlace(String(repeating: "a", count: 80), latitude: 1, longitude: 1, added: at(9))?.name.count == 60)
    }

    @Test func theSamePlaceIsOnTheListOnce() {
        var s = Stall(now: at(9), secret: secret)
        let first = s.save(Self.north("Rose Garden", 1000)), again = s.save(Self.north("rose garden", 1080))
        let across = s.save(Self.north("Rose Garden", 3000)), other = s.save(Self.north("Tea House", 1000))
        #expect(first && other)
        #expect(!again, "the same name a few doors along is the same place")
        #expect(across, "the same name across town is another place")
        #expect(s.wishes.map(\.name) == ["Rose Garden", "Rose Garden", "Tea House"])
    }

    @Test func theWishlistIsAsLongAsTheList() {
        var s = Stall(now: at(9), secret: secret)
        for i in 0..<Stall.longestWishlist { let ok = s.save(Self.north("Place \(i)", Double(i) * 500)); #expect(ok) }
        let tooMany = s.save(Self.north("One too many", 99_000))
        #expect(!tooMany)
        #expect(s.wishes.count == Stall.longestWishlist && Stall.longestWishlist == 40)
    }

    @Test func aWishCanBeTakenOff() {
        var s = Stall(now: at(9), secret: secret)
        let tea = Self.north("Tea House", 1000)
        s.save(tea); s.save(Self.north("Rose Garden", 2000))
        s.unwish(tea.id)
        #expect(s.wishes.map(\.name) == ["Rose Garden"])
        let back = s.save(tea)
        #expect(back, "and put back")
    }

    @Test func onlyWishesWithinTheWalkAreNear_nearestFirst() {
        var s = Stall(now: at(9), secret: secret)
        // On foot, a minute is about 64 meters in a straight line, so 20 minutes reaches about 1,275.
        for w in [Self.north("Far", 1300), Self.north("Middle", 900), Self.north("Close", 300)] { s.save(w) }
        #expect(s.wishes(near: Self.home, within: 20).map(\.name) == ["Close", "Middle"])
        #expect(s.wishes(near: Self.home, within: 20, .bike).map(\.name) == ["Close", "Middle", "Far"], "a ride goes further")
        #expect(s.wishes(near: Self.home, within: 3).isEmpty)
        let edge = Reach.meters(in: 10)
        var t = Stall(now: at(9), secret: secret); t.save(Self.north("Exactly ten", edge - 0.01))
        #expect(t.wishes(near: Self.home, within: 10).map(\.name) == ["Exactly ten"])
    }

    @Test func goingThereTicksItOff_andItStopsBeingNear() {
        var s = offered()
        let o = s.current!
        let wish = SavedPlace(o.spot, added: at(9))
        s.save(wish); s.save(Self.north("Somewhere else", 500))
        #expect(wish.key == o.spot.key, "the same name the walk gets")
        #expect(!s.hasBeen(to: wish) && s.wishesToGo.count == 2 && s.wishesDone.isEmpty)
        #expect(Goal.somewhereNew.fits(o, been: s.been), "a wish nobody has been to yet counts as somewhere new")
        Self.walk(&s)
        #expect(s.hasBeen(to: wish))
        #expect(s.wishesDone.map(\.name) == [o.spot.name] && s.wishesToGo.map(\.name) == ["Somewhere else"])
        #expect(!s.wishes(near: o.spot.at, within: 30).contains(wish), "somewhere they've been isn't offered as a wish")
        #expect(!Goal.somewhereNew.fits(o, been: s.been))
    }

    @Test func eraseEverythingTakesTheWishlistToo() {
        var s = offered()
        s.save(Self.north("Rose Garden", 1000))
        s.forgetEverything()
        #expect(s.wishes.isEmpty)
    }

    @Test func forgettingAPlaceForgetsWishingForIt() {
        var s = offered()
        let o = s.current!
        s.save(SavedPlace(o.spot, added: at(9))); s.save(Self.north("Rose Garden", 1000))
        Self.walk(&s)
        s.forget(place: o.spot.key)
        #expect(s.wishes.map(\.name) == ["Rose Garden"])
    }

    @Test func aWishlistIsSavedAndOpensAgain() throws {
        var s = Stall(now: at(9), secret: secret)
        s.save(Self.north("Rose Garden", 1000)); s.save(Self.north("Tea House", 2000))
        let back = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))
        #expect(back.wishes == s.wishes && back == s)
    }

    @Test func aFileFromBeforeWishesOpensWithAnEmptyWishlist() throws {
        let data = try Data(contentsOf: repo.appending(path: "ios/SweetWalkKit/Tests/Fixtures/stall-0.1.0-declined.json"))
        let s = try JSONDecoder().decode(Stall.self, from: data)
        #expect(s.wishes.isEmpty && !s.wants.isEmpty, "the rest of what was saved is still there")
    }

    @Test("A name the map ends with a space doesn't leave a gap in a sentence") func aNameWithoutEdges() {
        let spot = Spot(name: "Second Chapter\u{00A0} ", latitude: 45.52, longitude: -122.68, minutes: 12)
        #expect(spot.name == "Second Chapter")
        #expect(SavedPlace(spot, added: .now).name == "Second Chapter")
    }
}
