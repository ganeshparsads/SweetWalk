import Foundation
import Testing
@testable import SweetWalkCore

/// The app's own calendar: what's planned, what has been and what didn't happen, on its own day.
struct DaysTests {
    private static let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    /// One they've been on, one that didn't happen, and two that are still to come: dinner today and lunch tomorrow.
    private static func some() -> Stall {
        var s = offered(); let lunch = PlansTests.order(&s, at(12, 30)); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 44), calendar: cal); s.say(.sweet, now: at(12, 50), calendar: cal); #expect(s.crate.map(\.id).contains(lunch))
        PlansTests.suggest(&s, at(14), "bread", at: "Two Scoops", site: nil, now: at(13)); s.yes(now: at(13), calendar: cal); let bread = s.plan!.id
        PlansTests.suggest(&s, at(18), now: at(13)); s.yes(now: at(13), calendar: cal); PlansTests.suggest(&s, at(12, 0, day: 13), "a park", at: "Heron Park", site: nil, now: at(13)); s.yes(now: at(13), calendar: cal)
        s.wake(now: at(16), calendar: cal); #expect(s.missed.map(\.id) == [bread]); return s
    }
    private static func kinds(_ lines: [DayLine]) -> [String] { lines.map { switch $0 { case .coming: "coming"; case .been: "been"; case .missed: "missed"; case .busy: "busy" } } }

    /// Each walk is on the day it was for, in the order they come, and it's one of three things: planned, been, or it didn't happen.
    @Test func everyWalkIsOnItsDay() throws {
        let s = Self.some(), today = s.lines(on: at(9), calendar: cal), tomorrow = s.lines(on: at(20, day: 13), calendar: cal)
        #expect(Self.kinds(today) == ["been", "missed", "coming"] && Self.kinds(tomorrow) == ["coming"] && s.lines(on: at(9, day: 11), calendar: cal).isEmpty && s.lines(on: at(9, day: 14), calendar: cal).isEmpty)
        #expect(Set((today + tomorrow).map(\.id)).count == 4); let again = try s.reopened(); #expect(again.lines(on: at(9), calendar: cal) == today, "and still after a restart")
    }
    /// Of something else that's on there's a time and nothing else. The part of it that's on another day is on that day.
    @Test func whateverElseIsOnIsOnlyATime() {
        let s = Self.some(), call = DateInterval(start: at(15), end: at(15, 30)), night = DateInterval(start: at(23), end: at(1, 0, day: 13))
        #expect(Self.kinds(s.lines(on: at(9), busy: [night, call], calendar: cal)) == ["been", "missed", "busy", "coming", "busy"])
        #expect(s.lines(on: at(9), busy: [night], calendar: cal).last == .busy(DateInterval(start: at(23), end: at(0, day: 13))) && s.lines(on: at(9, day: 13), busy: [night], calendar: cal).first == .busy(DateInterval(start: at(0, day: 13), end: at(1, 0, day: 13))))
        #expect(s.lines(on: at(9, day: 13), busy: [DateInterval(start: at(23), end: at(0, day: 13))], calendar: cal).count == 1, "over at midnight is over")
        #expect(Self.words.busy(call) == "Busy from 3:00 to 3:30"); Tongue.$pretend.withValue(.spanish) { #expect(Words(calendar: cal, locale: Locale(identifier: "es_US")).busy(call).hasPrefix("Ocupado de ")) }
    }
    /// Nobody is asked why, nothing is made of it, and one tap takes it out. The next look doesn't hold it against them either.
    @Test func whatDidntHappenIsSaidWithoutBlame() {
        var s = Self.some(); let bread = s.missed[0]; #expect(Self.words.title(bread.words, with: bread.with) == "Bread" && Self.words.missed(bread).hasPrefix("Two Scoops, ") && Self.words.missed(bread).hasSuffix("Didn't happen."))
        let taste = s.taste; for said in [Self.words.missed(bread), Tongue.$pretend.withValue(.spanish) { Self.words.missed(bread) }] { for blame in ["missed", "fail", "forgot", "should", "skipped", "perdi", "olvid", "fall"] { #expect(!said.lowercased().contains(blame), "\(said)") } }
        s.takeOut(missed: UUID()); #expect(s.missed == [bread]); s.takeOut(missed: bread.id); #expect(s.missed.isEmpty && s.taste == taste && Self.kinds(s.lines(on: at(9), calendar: cal)) == ["been", "coming"])
    }
    /// The list has the newest of them first, and no more than somebody would read.
    @Test func whatHasBeenStartsWithTheNewest() {
        var s = Self.some(); let lunch = s.crate[0].id, dinner = s.plans[0].id; s.setOff(now: at(18)); s.arrive(now: at(18, 14), calendar: cal); s.say(.sweet, now: at(18, 20), calendar: cal)
        #expect(s.been().map(\.id) == [dinner, lunch] && s.been(atMost: 1).map(\.id) == [dinner])
    }
    /// On the start board the next one says where, when and how far, in one line each.
    @Test func theNextOneSaysWhereAndWhen() {
        let s = Self.some(), next = s.plans[0]; #expect(next.spot.name == "Lucky Fold" && Self.words.next(next, now: at(16)) == "At 6:00, 14 minutes on foot" && Self.words.next(s.plans[1], now: at(16)) == "Tomorrow at 12:00, 14 minutes on foot")
        // The way there is of no use the day before, and it is once there are less than two hours left.
        #expect(!next.isSoon(at(9)) && !next.isSoon(at(16)) && next.isSoon(at(16, 1)) && next.isSoon(at(18, 5)) && !s.plans[1].isSoon(at(18)))
    }
    /// Home has one slim line for whatever is planned. One walk says where and when, and several say how many and which is next.
    @Test func theStripSaysWhatIsPlanned() {
        let s = Self.some(), (dinner, park) = (s.plans[0], s.plans[1]), strip = { (all: [Outing]) in Self.words.strip(all, now: at(16)) }
        #expect(strip([dinner]) == ("Lucky Fold", "Today at 6:00") && strip([park]) == ("Heron Park", "Tomorrow at 12:00") && strip([dinner, park]) == ("2 walks planned", "Next: Lucky Fold, 6:00"))
        let days = Self.words.byDay([park, dinner], now: at(16)); #expect(days.map(\.name) == ["Today", "Tomorrow"] && days.map { $0.walks.map(\.id) } == [[dinner.id], [park.id]] && Self.words.byDay([], now: at(16)).isEmpty)
        #expect(Self.words.outAndBack(dinner).hasPrefix("6:00, home by "))
    }
    /// A day with two of them says so, and what each is for.
    @Test func aDaySaysHowManyArePlanned() {
        let s = Self.some(), (dinner, park) = (s.plans[0], s.plans[1]), says = { (all: [Outing]) in Self.words.planned(all) }
        #expect(says([]) == nil && says([park]) == "planned, a park" && says([dinner, park]) == "2 planned, dumplings and a park" && says([park, park]) == "2 planned, a park")
        #expect(Tongue.$pretend.withValue(.spanish) { Words(calendar: cal, locale: Locale(identifier: "es_US")).planned([park, park]) }?.hasPrefix("2 planeados, ") == true)
    }
    /// On the start board one thing leads to the walk that's next, and that's its card. Whatever else is up has no card there, so it keeps its way back.
    @Test func onlyTheNextOneIsOnTheCard() {
        var s = Self.some(); let next = s.plans[0], later = s.plans[1]; #expect(s.plan?.id == next.id && s.isNextUp)
        #expect(s.show(later.id, now: at(16)) && s.plan?.id == later.id && !s.isNextUp); #expect(s.show(next.id, now: at(16)) && s.isNextUp)
        PlansTests.suggest(&s, at(21), "bread", at: "Two Scoops", site: nil, now: at(16)); #expect(s.current?.want.words == "bread" && !s.plans.isEmpty && !s.isNextUp, "a suggestion is up")
        #expect(!offered().isNextUp)
    }
}
