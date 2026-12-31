import Foundation
import Testing
@testable import SweetWalkCore

/// Steps and calories for whoever turns them on. Health is one in memory: a hundred steps and four calories for every minute.
struct WalkedTests {
    private func walked(_ s: Stall = offered(), way: Way = .foot, off: Date = at(12, 30), there: Date = at(12, 45), id: UUID = UUID()) -> Stall {
        var s = s, o = outing(); o.id = id; o.spot.way = way; s.phase = .going(o); s.setOff(now: off); s.arrive(now: there, calendar: cal); return s
    }
    private let walk = Workout(id: UUID(), way: .foot, from: at(12, 30), to: at(12, 45)), words = Words(calendar: cal, locale: Locale(identifier: "en_US"))

    @Test func bothAreOffUntilSomebodyTurnsThemOn() async {
        var s = walked(); #expect(s.shows.isEmpty); s.show(.steps, true); #expect(s.shows == [.steps]); s.show(.calories, true); s.show(.steps, false); #expect(s.shows == [.calories])
        let book = Logbook(.yes); #expect(await book.walked(on: walk, [], now: at(13)) == Walked() && book.looks == 0, "with both off nothing is read")
    }
    @Test func onlyWhatIsOnIsRead() async throws {
        let book = Logbook(.yes), both = try #require(await book.walked(on: walk, [.steps, .calories], now: at(13))); #expect(both.figures == [.steps: 1500, .calories: 60] && both.walks == 1)
        #expect(await book.walked(on: walk, [.steps], now: at(13))?.figures == [.steps: 1500]); #expect(both.only([.calories]).figures == [.calories: 60]); #expect(both.only([]).orNil == nil)
        // On a bike nobody takes steps.
        let ride = Workout(id: UUID(), way: .bike, from: walk.from, to: walk.to); #expect(await book.walked(on: ride, [.steps, .calories], now: at(13))?.figures == [.calories: 60]); #expect(await book.walked(on: ride, [.steps], now: at(13)) == Walked())
    }
    /// A watch and a phone count the same steps, and only one of them is right to add up. It's the same samples as go in with the walk.
    @Test func nothingCountsTwice() async throws {
        let book = Logbook(.yes) { w in [Measured(.steps, by: "phone", from: w.from + 60, to: w.from + 660), Measured(.steps, by: "watch", from: w.from + 1, to: w.to), Measured(.steps, by: "phone", from: w.from - 600, to: w.from), Measured(.steps, by: "hand", from: w.from + 1, to: w.to, isTyped: true)] }
        #expect(await book.walked(on: walk, [.steps], now: at(13))?.figures == [.steps: 1500])
    }
    @Test func itWaitsUntilAllOfItIsThere() async {
        let early = Logbook(.yes) { w in [Measured(.steps, by: "phone", from: w.from + 1, to: w.from + 300)] }; #expect(await early.walked(on: walk, [.steps], now: at(12, 46)) == nil); #expect(await early.walked(on: walk, [.steps], now: at(13))?.figures == [.steps: 500], "though not for ever")
        let book = Logbook(.yes); book.isLocked = true; #expect(await book.walked(on: walk, [.steps], now: at(13)) == nil, "locked doesn't mean that nothing was measured")
        let no = Logbook(agrees: false); #expect(await no.walked(on: walk, [.steps], now: at(12, 46)) == nil); #expect(await no.walked(on: walk, [.steps], now: at(13)) == Walked(), "iOS never says that somebody said no")
    }
    /// Monday to now, only walks with Sweet Walk, and none that can't have been one.
    @Test func thisWeeksWalksCount() {
        let last = UUID(), first = UUID(); let old = walked(off: at(12, 30, day: 3), there: at(12, 45, day: 3), id: last); let s = walked(old, off: at(9, 0, day: 12), there: at(9, 14, day: 12), id: first), now = at(18, 0, day: 12)
        #expect(s.toCount(now: now, calendar: cal).map(\.id) == [first]); #expect(s.toCount(now: now, calendar: cal, and: last).map(\.id) == [last, first], "the one on a picture counts whenever it was"); #expect(s.isCounted(last) && !s.isCounted(UUID()))
        var practice = s; practice.isPractice = true; #expect(practice.toCount(now: now, calendar: cal, and: last).isEmpty && !practice.isCounted(first)); #expect(!walked(there: at(12, 30), id: last).isCounted(last), "there right after setting off")
    }
    @Test func whatItSays() {
        let one = Walked([.steps: 2300.4, .calories: 95]), week = (0..<7).map { _ in Walked([.steps: 2728.6, .calories: 117.2]) }.reduce(Walked(), +); #expect(words.onThisWalk(one) == "2,300 steps and 95 calories on this walk."); #expect(words.onThisWalk(one.only([.calories])) == "95 calories on this walk."); #expect(words.onThisWalk(Walked()) == nil)
        #expect(words.counted(week) == "19,103 steps and 819 calories"); #expect(words.thisWeek(week) == "This week, from 7 walks." && words.thisWeek(one) == "This week, from one walk.")
        #expect(words.about(one) == "Walked on Sweet Walk" && words.about(one.only([.calories])) == "On Sweet Walk"); #expect(Walked([.steps: 0]).orNil == nil, "a phone that was left at home has no zero to show"); #expect(words.counted(Walked([.steps: 1, .calories: 1])) == "1 step and 1 calorie")
        Tongue.$pretend.withValue(.spanish) { #expect(Words(calendar: cal, locale: Locale(identifier: "es_US")).onThisWalk(one) == "2,300 pasos y 95 calorías en este paseo.") }
    }
    @Test func whatStandsInSettings() {
        var s = walked(); #expect(words.appleHealth(s, .yes) == "Off"); s.show(.calories, true); #expect(words.appleHealth(s, .yes) == "Calories"); s.show(.steps, true); #expect(words.appleHealth(s, .yes) == "Steps and calories")
        s.putInHealth(true, now: at(13)); #expect(words.appleHealth(s, .yes) == "Steps and calories. Saves your walks"); s.show(.steps, false); s.show(.calories, false); #expect(words.appleHealth(s, .yes) == "Saves your walks")
        #expect(words.appleHealth(s, .no) == "Off", "iOS has said no, so nothing goes in"); s.show(.steps, true); #expect(words.appleHealth(s, .no) == "Steps")
    }
    /// Without the walks there's nothing to count, and whoever deletes their account starts with both off again.
    @Test func erasingAndDeletingHideThem() {
        var s = walked(); s.show(.steps, true); s.show(.calories, true); let id = s.crate[0].id; #expect(s.toCount(now: at(13), calendar: cal).count == 1); var gone = s; gone.forgetEverything(); #expect(gone.toCount(now: at(13), calendar: cal, and: id).isEmpty && !gone.isCounted(id))
        s.purse = Purse(asked: at(9)); s.hears(.isIn, to: .join, now: at(9)); #expect(s.signedIn != nil); var out = s; out.hears(.out, to: .leave, now: at(14)); #expect(out.shows.count == 2, "signing out is no goodbye"); s.hears(.out, to: .delete, now: at(14)); #expect(s.shows.isEmpty)
    }
    /// What's saved is which switches are on, and nothing the phone has measured.
    @Test func noNumberIsSaved() throws {
        var s = walked(); let before = s; s.show(.steps, true); s.show(.calories, true); let back = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(back == s && back.shows == [.steps, .calories]); s.showing = nil; #expect(s == before)
    }
}
