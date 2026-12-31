import Foundation
import Testing
@testable import SweetWalkCore

/// What a walk takes the place of, when they picked more than one thing it could.
struct HabitTests {
    private func picked(_ habits: String...) -> Stall { var s = offered(); s.trade(habits.map { Swap($0) }, calendar: cal); return s }
    private func habit(_ s: Stall, _ o: Outing) -> String? { s.habit(for: o, calendar: cal)?.habit }
    private func park(_ leave: Date) -> Outing { outing("a park", leave: leave, kind: .place) }

    @Test func asManyAsTheyPick() throws {
        let s = picked("ordering in", "TV", "biting my nails", "tv")
        #expect(s.habits == [Swap("ordering in", around: 18), Swap("TV", around: 20), Swap("biting my nails", around: 20)])
        let back = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(back == s && back.habits.count == 3)
        var none = s; none.trade([], calendar: cal); #expect(none.habits.isEmpty && none.goals.isEmpty && none.taste.moment == nil)
    }
    @Test func eachWalkGoesWithTheOneItFits() {
        let all = picked("TV", "staying at my desk", "ordering in", "scrolling")
        #expect(habit(all, outing(leave: at(15))) == "ordering in", "something to eat, whenever it is")
        #expect(habit(all, park(at(12, 30))) == "staying at my desk" && habit(all, park(at(19))) == "TV" && habit(all, park(at(15, 30))) == "scrolling")
        #expect(habit(picked("staying at my desk", "TV"), park(at(16))) == nil, "none of them, so nobody says it is")
        // Without anything to eat on the list, somebody can still go out instead of ordering in.
        #expect(habit(picked("ordering in"), park(at(18))) == "ordering in" && habit(picked("ordering in"), park(at(11))) == nil && habit(picked("ordering in", "scrolling"), park(at(18))) == "scrolling")
        #expect(habit(picked("biting my nails"), outing(leave: at(10))) == "biting my nails", "nobody has said when that happens")
    }
    @Test func aGoalAndItsHabitGoTogether() {
        var s = picked("scrolling", "TV"); #expect(s.goals == [.scrollLess], "nobody is asked twice")
        s.aim(for: [], calendar: cal); #expect(s.habits.map(\.habit) == ["scrolling", "TV"], "what they picked themselves stays without the goal")
        s.trade(["scrolling", "TV", "ordering in"].map { Swap($0) }, calendar: cal); #expect(s.goals == [.orderLess], "and a goal they turned off stays off")
        s.trade([Swap("TV")], calendar: cal); #expect(s.goals.isEmpty && s.habits == [Swap("TV")])
        s.aim(for: [.scrollLess], calendar: cal); #expect(s.habits.map(\.habit) == ["TV", "scrolling"])
        var full = offered(); full.aim(for: [.outFiveDays, .withAFriend, .somewhereNew], numbers: [.outFiveDays: 4], calendar: cal); full.trade([Swap("scrolling")], calendar: cal)
        #expect(full.goals == [.outFiveDays, .withAFriend, .somewhereNew] && full.habits.map(\.habit) == ["scrolling"], "three goals are enough")
    }
    @Test func eachOfTheirHoursGetsAHeadStart() {
        let s = picked("staying at my desk", "TV"); func start(_ part: String) -> Double { s.taste.belief("time/\(part)").mean }
        #expect(start("midday") > start("morning") && start("evening") == start("midday") && start("afternoon") == start("morning"))
        let o = outing(), options = [8, 10, 12, 15, 20].map { Outing(want: o.want, spot: o.spot, leave: at($0), hour: o.hour) }
        let went = (0..<200 as Range<UInt64>).map { seed in var r = SplitMix(seed); return cal.component(.hour, from: Planner.choose(from: options, taste: s.taste, been: [], last: nil, habits: s.habits, calendar: cal, using: &r)!.leave) }
        #expect(went.count { $0 == 12 } > 50 && went.count { $0 == 20 } > 50, "\(went.count { $0 == 12 }) at noon and \(went.count { $0 == 20 }) in the evening, of 200")
    }
    @Test func wordOfItComesBeforeTheHabitItCouldReplace() {
        let s = picked("ordering in", "staying at my desk", "TV")
        #expect(s.usualHours(for: dumplings) == [18] && s.usualHours(for: want("a park", .place)) == [12] && picked("ordering in").usualHours(for: want("a park", .place)).isEmpty)
    }
    /// Some order in for lunch and for dinner. Both stay on, in the file as well, and an app from before that still finds the first.
    @Test func oneHabitCanStartSeveralTimesADay() throws {
        var s = picked("ordering in"); func tap(_ m: Swap.Moment) { let one = s.habits[0]; s.expect(one.habit, around: one.tapped(m).hours, calendar: cal) }
        tap(.lunchtime); #expect(s.habits[0].moments == [.lunchtime, .dinner] && s.habits[0].hours == [12, 18])
        let file = try JSONEncoder().encode(s.habits[0]), tree = try #require(JSONSerialization.jsonObject(with: file) as? [String: Any]); #expect(tree["hour"] as? Int == 12)
        #expect(try JSONDecoder().decode(Swap.self, from: file) == s.habits[0]); #expect(try JSONDecoder().decode(Swap.self, from: Data(#"{"habit":"TV","hour":20}"#.utf8)) == Swap("TV", around: 20))
        let habit = s.habits[0]; #expect(habit.isTraded(by: outing(leave: at(12, 30)), calendar: cal) && habit.isTraded(by: outing(leave: at(18)), calendar: cal) && !habit.isTraded(by: outing(leave: at(15)), calendar: cal))
        #expect(s.taste.belief("time/midday").mean > s.taste.belief("time/morning").mean && s.taste.belief("time/evening").mean > s.taste.belief("time/morning").mean, "both get a head start")
        #expect(s.usualHours(for: dumplings) == [12, 18] && s.far(at(11, 30), for: dumplings, orAtNoon: false, cal) == 0 && s.far(at(17, 30), for: dumplings, orAtNoon: false, cal) == 0)
        #expect(Words(calendar: cal, locale: Locale(identifier: "en_US")).instead(s.habits) == "Ordering in, around lunchtime and around dinner time")
        tap(.dinner); #expect(s.habits[0].moments == [.lunchtime]); tap(.lunchtime); #expect(s.habits[0].moments == [.lunchtime], "it starts some time, so the last one stays")
        for m in Swap.Moment.allCases { tap(m) }; #expect(s.habits[0].moments == Swap.Moment.allCases.filter { $0 != .lunchtime }, "a tap on one that's on takes it off")
    }
    /// There's room for one in a note, so it's the one that's closest.
    @Test func aNoteNamesTheOneThatIsClosestInTheDay() throws {
        var (s, found) = NoteTests.telling(); s.trade([Swap("TV"), Swap("staying at my desk")], calendar: cal); var r = SplitMix(9)
        #expect(try #require(s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r)).about.instead == .stayingAtMyDesk)
    }
    /// What's on their page is what they gained. A walk that didn't take the place of anything isn't on it, and nothing says how many there were.
    @Test func whatCameTrueIsAddedUp() {
        var s = picked("ordering in", "TV", "biting my nails"); #expect(s.traded.isEmpty && s.swaps.made == 0 && Words(calendar: cal).traded(s) == "")
        func went(_ w: Want, _ day: Int, _ did: Bool = true) {
            let now = at(19, 0, day: day); s.look(now: now, calendar: cal); s.putUp(Outing(want: w, spot: spot(), leave: now, hour: clear().hours[19]), now: now)
            s.yes(now: now, calendar: cal); s.setOff(now: now); s.arrive(now: now + 900, calendar: cal); s.rate(true, now: now + 960, calendar: cal); s.tookItsPlace(did, now: now + 970)
        }
        went(dumplings, 12); went(want("a park", .place), 13); went(want("Maya", .person), 14); went(want("Dumplings"), 15); went(bread, 16, false); went(want("the pond", .place), 17, false)
        #expect(s.traded.map(\.times) == [2, 1, 1] && s.swaps == (4, 6))
        #expect(Words(calendar: cal).traded(s) == "Dumplings instead of ordering in, twice. A walk with Maya instead of TV. A park instead of TV.")
        went(dumplings, 18); #expect(Words(calendar: cal).traded(s, atMost: 1) == "Dumplings instead of ordering in, 3 times.", "the few that happened most")
        #expect(Tongue.$pretend.withValue(.spanish) { Words(calendar: cal).traded(s, atMost: 2) } == "Dumplings en vez de pedir a domicilio, 3 veces. Un paseo con Maya en vez de ver la tele.")
        s.forgetEverything(); #expect(s.traded.isEmpty && s.swaps.made == 0)
    }
    /// Each of the ready ones is asked about in words of its own. What somebody typed could be anything, so that gets the plain question.
    @Test func theQuestionAboutWhenFitsTheHabit() {
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            let asked = Swap.habits.map { Swap($0).askedWhen }, plain = Swap("biting my nails").askedWhen
            #expect(Set(asked).count == Swap.habits.count && !asked.contains(plain), "\(asked)")
        } }
        #expect(Swap("ordering in").askedWhen == "When do you usually order in?" && Swap("biting my nails").askedWhen == "When does that usually start?")
    }
}
