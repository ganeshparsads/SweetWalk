import Foundation
import Testing
@testable import SweetWalkCore

struct HolidayTests {
    static let park = want("a park", .place), words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    /// Dumplings and a park, equally far and at the same time.
    static func both(_ leave: Date) -> [Outing] { [dumplings, park].map { Outing(want: $0, spot: spot($0.words), leave: leave, hour: clear().hours[12]) } }
    /// How often the park goes first in four hundred draws, for somebody who hasn't said anything yet.
    static func parks(_ leave: Date) -> Int {
        (0..<400).count { seed in var r = SplitMix(UInt64(seed)); return Planner.choose(from: both(leave), taste: Taste(), been: [], last: nil, calendar: cal, using: &r)?.want == park }
    }

    @Test func itKnowsTheDaysMostDoorsAreShut() {
        func on(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ c: Calendar = cal) -> Holiday? { Holiday.on(cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!, c) }
        #expect(on(2026, 12, 25) == .christmas && on(2027, 1, 1) == .newYear && on(2026, 11, 26) == .thanksgiving && on(2027, 11, 25) == .thanksgiving && on(2028, 11, 23) == .thanksgiving)
        #expect(on(2026, 11, 19) == nil && on(2026, 11, 25) == nil && on(2026, 11, 27) == nil && on(2026, 12, 24, 23) == nil && on(2026, 12, 26, 0) == nil)
        var hebrew = Calendar(identifier: .hebrew); hebrew.timeZone = cal.timeZone
        #expect(on(2026, 12, 25, 12, hebrew) == .christmas, "whichever way the phone counts the months")
        for y in 2026...2045 { #expect((1...30).count { on(y, 11, $0) != nil } == 1, "one Thanksgiving in \(y)") }
    }
    @Test func itSaysToCheckThatTheyreOpen() {
        let christmas = Self.both(at(12, 30, day: 25, month: 12)), new = at(9, day: 25, month: 12)
        #expect(christmas.map { Self.words.mayBeShut($0, now: new) } == ["It's Christmas Day, so check that they're open.", nil], "a park has no door")
        #expect(Self.words.mayBeShut(christmas[0], now: at(20, day: 24, month: 12)) == "Tomorrow is Christmas Day, so check that they're open.")
        #expect(Self.words.mayBeShut(christmas[0], now: at(20, day: 23, month: 12)) == "That's Christmas Day, so check that they're open.")
        #expect(Self.both(at(12, 30, day: 26, month: 12)).allSatisfy { Self.words.mayBeShut($0, now: new) == nil })
    }
    /// Where the sign says it: last, beside the price. The plan has it too.
    @Test func theSuggestionSaysIt() {
        let christmas = Self.both(at(12, 30, day: 25, month: 12)), new = at(9, day: 25, month: 12)
        #expect(Self.words.facts(christmas[0], now: new).last == "It's Christmas Day, so check that they're open.")
        #expect(Self.words.facts(christmas[1], now: new).allSatisfy { !$0.contains("check") } && Self.words.facts(Self.both(at(12, 30))[0], now: at(9)).allSatisfy { !$0.contains("check") })
    }
    @Test func whereThereAreShowsItSaysToCheckWhatsOn() throws {
        func first(_ want: Want, _ leave: Date, _ now: Date) -> String { Self.words.facts(Outing(want: want, spot: spot("The Small Hours"), leave: leave, hour: clear().hours[12]), now: now).dropFirst().joined(separator: " ") }
        let kinds = try #require(Joy.known("live music")), music = try #require(Joy("Live music", kinds)?.want(for: kinds.first))
        #expect(first(music, at(19), at(9)) == "Check what's on." && first(want("theater", .place), at(19), at(9)) == "Check what's on.")
        #expect(first(dumplings, at(12, 30), at(9)) == "" && first(want("a museum", .place), at(12, 30), at(9)) == "")
        let christmas = Self.words.facts(Outing(want: music, spot: spot("The Small Hours"), leave: at(19, day: 25, month: 12), hour: clear().hours[12]), now: at(9, day: 25, month: 12))
        #expect(christmas[0].hasPrefix("Stay 20 minutes, home by ") && christmas.count { $0.lowercased().contains("check") } == 1, "it never says to check twice: \(christmas)")
        #expect(Set(Venue.allCases.filter { Kind.named(in: $0.search)?.hasShows == true }) == [.musicVenue, .theater, .comedyClub, .cinema])
    }
    @Test func whatHasNoDoor() throws {
        let open = Kind.allCases.filter { !$0.hasDoor }
        #expect(Set(open) == [.seeingSomeone, .park, .trail, .water, .view, .beach, .playground, .dogPark, .ballGames])
        // What somebody typed goes by where it's done, and birds are in the park on Christmas Day too.
        let kinds = try #require(Joy.known("bird watching")), birds = try #require(Joy("Bird watching", kinds)?.want(for: kinds.first))
        #expect(Self.words.mayBeShut(Outing(want: birds, spot: spot("Heron Park"), leave: at(12, 30, day: 25, month: 12), hour: clear().hours[12]), now: at(9, day: 25, month: 12)) == nil)
    }
    @Test func onThoseDaysPlacesWithoutADoorComeFirst() {
        let usual = Self.parks(at(12, 30, day: 16, month: 12)), christmas = Self.parks(at(12, 30, day: 25, month: 12))
        #expect((150...250).contains(usual), "no opinion on any other day: \(usual)"); #expect((280..<400).contains(christmas), "it leans, and rules nothing out: \(christmas)")
    }
    /// Plenty of places are open on Christmas Day, dumplings above all.
    @Test func whoAsksForDumplingsGetsThem() throws {
        for seed in 0..<40 {
            var s = Stall(now: at(9, day: 25, month: 12), secret: secret), r = SplitMix(UInt64(seed)); s.answerJoys(now: at(9)); s.add(dumplings); s.add(Self.park)
            s.look(for: .want(dumplings), now: at(9, day: 25, month: 12), calendar: cal)
            let wanted = s.toLookFor(atMost: 4, using: &r); #expect(wanted == [dumplings], "only what they asked for is searched")
            s.found(.success(Self.both(at(12, 30, day: 25, month: 12)).filter { wanted.contains($0.want) }), now: at(9, day: 25, month: 12), calendar: cal, using: &r)
            #expect(s.phase.outing?.want == dumplings)
        }
    }
}
