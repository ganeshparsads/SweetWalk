import Foundation
import Testing
@testable import SweetWalkCore

/// What's on "Never recommend me" never comes up by itself, and whoever asks for it still gets it.
struct NeverTests {
    private let sushi = Want("sushi", .food)!, pottery = Want("pottery", .place)!, ramen = Want("ramen", .food)!

    @Test func whatIsOnTheListIsntLookedFor() {
        for seed in 0..<40 {
            var s = blank(), r = SplitMix(UInt64(seed)); for want in [sushi, pottery, ramen, dumplings] { s.add(want) }
            s.never("Sushi", true); s.never("pottery", true)
            let words = s.toLookFor(atMost: 4, using: &r).map(\.words); #expect(words.contains("ramen") && !words.contains("sushi") && !words.contains("pottery"), "\(words)")
        }
    }
    @Test func neitherIsWhatFillsUpAShortList() {
        var s = blank(); let first = Want.starters[0]; s.never(first.words, true)
        for seed in 0..<40 { var r = SplitMix(UInt64(seed)); #expect(!s.toLookFor(atMost: 4, using: &r).contains { $0.id == first.id }) }
        #expect(!s.standIns(for: [pottery]).contains { s.isNever($0) })
    }
    @Test func aPlaceIsKnownByItsNameAndOnlyByWholeWords() {
        var s = blank(); s.never("bar", true); s.never("Bouldering caves", true)
        #expect(s.isNever(place: "The Copper Bar") && s.isNever(place: "City Bouldering Cave") && !s.isNever(place: "Joe's Barber Shop") && !s.isNever(place: "Bouldering Gym"))
    }
    @Test func whateverWasFoundThereIsntOffered() {
        var s = blank(), r = SplitMix(1); s.add(dumplings); s.never("Lucky Fold", true); s.look(now: at(9), calendar: cal)
        s.found(.success([Outing(want: dumplings, spot: spot(), leave: at(12), hour: clear().hours[12])]), now: at(9), calendar: cal, using: &r); #expect(s.phase == .closed(.nearby))
    }
    @Test func whoeverAsksForItGetsIt() {
        var s = blank(), r = SplitMix(1); s.add(sushi); s.never("sushi", true)
        s.ask = .want(sushi); #expect(s.toLookFor(atMost: 4, using: &r).map(\.words) == ["sushi"] && !s.isNever(place: "Sushi Ota"))
    }
    @Test func itCanBeTakenOffAndIsThereOnce() throws {
        var s = blank(); s.never("  sushi ", true); s.never("SUSHI", true); s.never("?!", true); #expect(s.nevers.count == 1 && s.nevers[0].lowercased() == "sushi")
        let again = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(again.nevers == s.nevers)
        s.never("sushi", false); #expect(s.nevers.isEmpty)
        for n in 0..<60 { s.never("thing \(n)", true) }; #expect(s.nevers.count == Stall.mostNevers && s.nevers[0] == "Thing 59")
    }
    @Test func theSettingsSayWhatIsOnIt() {
        var s = blank(); let words = Words(calendar: cal, locale: Locale(identifier: "en_US")); #expect(words.never(s) == "Nothing yet"); s.never("sushi", true); s.avoid(spot().key, true); #expect(words.never(s) == "Sushi, Lucky Fold")
    }
}
