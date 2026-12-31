import Foundation
import Testing
@testable import SweetWalkCore

/// Whoever has got there taps what they find, and can type what nobody had told them about.
struct FindsTests {
    /// Somebody who has just got to Lucky Fold, where a heron is said to be.
    private func there(_ s: Stall = blank(), on day: Int = 12, tips: [Tip] = [heron]) -> Stall {
        var s = s, r = SplitMix(1), o = Outing(want: dumplings, spot: spot(), leave: at(12, 0, day: day), hour: clear(from: at(12, 0, day: day), hours: 1).hours[0]); o.tips = tips
        s.add(o.want); s.look(now: at(11, 0, day: day), calendar: cal); s.found(.success([o]), now: at(11, 0, day: day), calendar: cal, using: &r)
        s.yes(now: at(11, 0, day: day), calendar: cal); s.setOff(now: at(12, 0, day: day)); s.arrive(now: at(12, 14, day: day), calendar: cal); return s
    }
    private func labels(_ s: Stall) -> [String] { s.stickers(calendar: cal, degrees: .fahrenheit).filter { $0.id.hasPrefix("found/") }.map(\.label) }
    private let now = at(12, 15)

    @Test func whatTheyTypedCountsLikeWhatTheyTapped() {
        var s = there(); s.saw(heron, true); s.found(own: "  A dog in\n a hat. ", true, now: now)
        #expect(s.crate[0].spotted == [heron] && s.crate[0].own == ["A dog in a hat"], "on one line")
        #expect(labels(s) == ["GREAT BLUE HERON", "A DOG IN A HAT"]); #expect(s.stickers(calendar: cal, degrees: .fahrenheit).last?.story == "You found it at Lucky Fold.")
        #expect(s.places(calendar: cal)[0].own == ["A dog in a hat"] && s.places(calendar: cal)[0].spotted == [heron])
        s.found(own: "a DOG in a hat", true, now: now); #expect(s.crate[0].own.count == 1, "it's the same one")
        s.found(own: "a dog in a hat", false, now: now); #expect(s.crate[0].own.isEmpty && s.places(calendar: cal)[0].own.isEmpty && labels(s) == ["GREAT BLUE HERON"], "another tap takes it back, everywhere")
    }
    /// Nobody has to notice that it's there to tap already.
    @Test func typingWhatsThereToTapTapsIt() {
        var s = there(); s.found(own: "Great blue heron!", true, now: now); #expect(s.crate[0].spotted == [heron] && s.crate[0].own.isEmpty)
        var other = there(tips: []); other.found(own: "Great blue heron!", true, now: now); #expect(other.crate[0].own == ["Great blue heron"], "nobody had said so")
    }
    /// A place has each thing once, however often they've been.
    @Test func aPlaceHasEachFindOnce() {
        var s = there(); s.found(own: "a dog in a hat", true, now: now); s.say(.sweet, now: now, calendar: cal)
        s = there(s, on: 13); s.found(own: "A dog in a hat", true, now: at(12, 15, day: 13)); s.found(own: "a very old tree", true, now: at(12, 15, day: 13)); s.say(.sweet, now: at(12, 16, day: 13), calendar: cal)
        s = there(s, on: 14, tips: [Tip(.view, "very old tree", "There's a very old tree.", from: .map, asOf: at(8), until: at(20, 0, day: 14))]); s.found(own: "Very old tree", true, now: at(12, 15, day: 14))
        let place = s.places(calendar: cal)[0]; #expect(place.spotted.map(\.thing) == ["very old tree"] && place.own == ["A dog in a hat", "a very old tree"]); #expect(labels(s).count == 3)
    }
    /// It says that it's too long. It never keeps the half of it.
    @Test func nothingIsCutOff() {
        let most = String(repeating: "wow ", count: Tip.longestThing / 4 - 1) + "wow!", over = most + " wow"
        var s = there(tips: []); #expect(Stall.find(most)?.count == Tip.longestThing - 1 && !Stall.isTooLong(most)); s.found(own: over, true, now: now); #expect(s.crate[0].own.isEmpty && Stall.find(over) == nil && Stall.isTooLong(over))
        #expect(Stall.find(String(repeating: "a", count: Tip.longestThing)) != nil && Stall.isTooLong(String(repeating: "a", count: Tip.longestThing + 1)))
        for nothing in ["", "  ", "...", "\n"] { s.found(own: nothing, true, now: now); #expect(Stall.find(nothing) == nil && !Stall.isTooLong(nothing)) }; #expect(s.crate[0].own.isEmpty)
        #expect(Stall.find(String(repeating: " ", count: 80) + "a duck") == "a duck", "only what there is to read counts")
    }
    /// Only while they're there. After that it's a walk like any other.
    @Test func onlyWhileTheyreThere() {
        var s = offered(); s.found(own: "a duck", true, now: at(9)); #expect(s.crate.isEmpty); s = there(); s.rate(true, now: now, calendar: cal); s.tookItsPlace(true, now: now); #expect(s.current == nil)
        let was = s.crate; s.found(own: "a duck", true, now: now); #expect(s.crate == was && was.count == 1)
    }
    /// It's in the file on this phone and nowhere else: not in what goes to the large model, to friends or to a place, and the receipt has nothing to say about it.
    @Test func itStaysOnThePhone() throws {
        var s = there(); s.found(own: "a zeppelin", true, now: now); s.say(.sweet, now: now, calendar: cal); #expect(s.crate[0].own == ["a zeppelin"])
        let note = try #require(NoteTests.fill(&s)); #expect(!note.about.lately.isEmpty, "the walk itself is in there, as a kind of thing")
        func has(_ any: some Encodable) throws -> Bool { try String(decoding: JSONEncoder().encode(any), as: UTF8.self).localizedCaseInsensitiveContains("zeppelin") }
        #expect(try has(s) && !has(note)); #expect(try !has(s.glimpse(of: s.crate[0], as: #require(Me("Sam", picture: 0)), calendar: cal))); #expect(try !has(s.receipt) && !has(s.errands))
        #expect(!s.likes(Tip(.view, "zeppelin", "A zeppelin.", from: .map, asOf: at(8), until: at(20))), "and it steers nothing")
    }
    /// A file from before this opens with none. And a copy from before this opens a new file: it skips a name it doesn't know, but not a source it doesn't know, so what they typed is never among those.
    @Test func filesOpenBothWays() throws {
        var s = there(); s.saw(heron, true); s.found(own: "a dog in a hat", true, now: now); let slice = s.crate[0]
        var file = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(slice)) as? [String: Any]); #expect(file["own"] as? [String] == ["a dog in a hat"])
        #expect((file["spotted"] as? [[String: Any]])?.compactMap { $0["source"] as? String } == [Tip.Source.sightings.rawValue])
        func opened(_ file: [String: Any]) throws -> Stall.Slice { try JSONDecoder().decode(Stall.Slice.self, from: JSONSerialization.data(withJSONObject: file)) }
        file["a name from next year"] = ["x"]; #expect(try opened(file) == slice); file["own"] = nil; let older = try opened(file); #expect(older.own.isEmpty && older.spotted == [heron])
    }
}
