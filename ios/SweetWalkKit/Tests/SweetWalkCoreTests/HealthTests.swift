import Foundation
import Testing
@testable import SweetWalkCore

/// Finished walks for Apple Health. All of these have one in memory, so nothing here ever sees anybody's.
struct HealthTests {
    /// Fourteen minutes each way, off at half past twelve and there at a quarter to one, unless a test says otherwise.
    private func walked(_ s: Stall = offered(), way: Way = .foot, off: Date = at(12, 30), there: Date = at(12, 45), id: UUID = UUID()) -> Stall {
        var s = s, o = outing(); o.id = id; o.spot.way = way; s.phase = .going(o); s.setOff(now: off); s.arrive(now: there, calendar: cal); return s
    }
    private func saysYes(_ s: Stall, now: Date = at(12, 46)) -> Stall { var s = s; s.putInHealth(true, now: now); return s }
    /// What the app does: one walk after another until there's none left that can go in now.
    private func settle(_ s: inout Stall, _ book: Logbook, now: Date) async { for _ in 0..<5 { if let walk = s.toHealth(now: now), await book.take(walk, now: now) { s.isInHealth(walk.id) } } }

    // H1
    @Test(arguments: Way.allCases) func aFinishedWalkIsOneWorkoutFromSettingOffToBeingThere(_ way: Way) async throws {
        let id = UUID(); var s = saysYes(walked(way: way, id: id)); let book = Logbook(.yes); await settle(&s, book, now: at(12, 46))
        #expect(book.walks == [Workout(id: id, way: way, from: at(12, 30), to: at(12, 45))]); #expect(s.hasWalksInHealth)
    }
    // H2
    @Test func onlyWalksThatHappenedGoIn() {
        #expect(saysYes(walked()).toHealth(now: at(13)) != nil, "this one did")
        var planned = saysYes(offered()); planned.yes(now: at(9), calendar: cal); #expect(planned.plan != nil && planned.toHealth(now: at(13)) == nil, "a plan")
        planned.setOff(now: at(12, 30)); #expect(planned.toHealth(now: at(13)) == nil, "one they're still on")
        var off = planned; off.changeOfPlan(now: at(12, 40)); #expect(off.crate.isEmpty && off.toHealth(now: at(13)) == nil, "one that was called off")
        var left = planned; left.wake(now: at(9, day: 13), calendar: cal); #expect(left.crate.isEmpty && left.toHealth(now: at(9, 0, day: 13)) == nil, "one that nobody ever finished")
        var practice = saysYes(walked()); practice.isPractice = true; #expect(practice.toHealth(now: at(13)) == nil && practice.asksAfterAWalk(hasHealth: true, maySignIn: true) == nil, "practice")
    }
    /// It's fourteen minutes there. Half of that is a fast run, and twice that with a quarter of an hour on top is somebody who took their time.
    @Test(arguments: [(0.0, false), (1, false), (6.9, false), (7, true), (14, true), (43, true), (43.1, false), (180, false), (-5, false)]) func minutesThatCantBeRightStayOut(_ took: Double, _ goesIn: Bool) {
        #expect((saysYes(walked(there: at(12, 30) + took * 60), now: at(18)).toHealth(now: at(18)) != nil) == goesIn)
    }
    @Test func aWalkFromBeforeItWasKeptWhenTheySetOffStaysOut() { var s = saysYes(walked()); s.crate[0].since = nil; #expect(s.toHealth(now: at(13)) == nil) }
    /// Whoever tries the app out is there seconds after setting off. They're asked all the same, and what they say is about the walks to come.
    @Test func aWalkThatsTooShortIsReasonEnoughToAsk() {
        let next = UUID(); var s = walked(there: at(12, 30) + 5); #expect(s.asksAfterAWalk(hasHealth: true, maySignIn: false) == .health && s.mayComeUpByItself)
        s.putInHealth(true, now: at(12, 31)); #expect(s.putsInHealth && s.toHealth(now: at(13)) == nil); s = walked(s, off: at(15), there: at(15, 14), id: next); #expect(s.toHealth(now: at(16))?.id == next); s.isInHealth(next); #expect(s.toHealth(now: at(18)) == nil, "the short one never goes in")
    }

    // H3
    @Test func eachGoesInOnceAlsoWhenTheAppWasClosedInBetween() async throws {
        var s = saysYes(walked()); let book = Logbook(.yes); await settle(&s, book, now: at(12, 46)); let looks = book.looks
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(s.toHealth(now: at(14)) == nil); await settle(&s, book, now: at(14)); #expect(book.walks.count == 1 && book.looks == looks)
        // Closed before anything was put in, it goes in the next time.
        var later = saysYes(walked()); later = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(later)); let other = Logbook(.yes); await settle(&later, other, now: at(18)); #expect(other.walks.count == 1)
        // And closed after it went in and before that was written down, it's the same walk again: its number is what Health knows it by.
        #expect(await other.take(try #require(later.crate[0].workout), now: at(18))); #expect(other.walks.count == 1 && other.walks[0].id == later.crate[0].id)
    }

    // H5, H6
    @Test func nothingGoesInBeforeAYesOrAfterANo() {
        var s = walked(); #expect(!s.putsInHealth && s.toHealth(now: at(13)) == nil && s.asksAfterAWalk(hasHealth: true, maySignIn: false) == .health)
        s.putInHealth(false, now: at(12, 46)); #expect(s.toHealth(now: at(13)) == nil && s.asksAfterAWalk(hasHealth: true, maySignIn: false) == nil)
        s = walked(s, off: at(15), there: at(15, 14)); #expect(s.crate.count == 2 && s.asksAfterAWalk(hasHealth: true, maySignIn: false) == nil, "nobody's asked twice")
    }
    @Test func aYesTakesTheWalkItWasAskedAfterAndNoneBefore() {
        let first = UUID(), second = UUID(), third = UUID(); var s = walked(walked(id: first), off: at(15), there: at(15, 14), id: second); s.putInHealth(true, now: at(15, 20))
        #expect(s.toHealth(now: at(16))?.id == second); s.isInHealth(second); #expect(s.toHealth(now: at(16)) == nil)
        s = walked(s, off: at(17), there: at(17, 14), id: third); #expect(s.toHealth(now: at(18))?.id == third)
    }
    @Test func switchedOffNothingNewGoesInAndSwitchedOnAgainOnlyWhatComesAfter() {
        let missed = UUID(), next = UUID(); var s = saysYes(walked()); s.isInHealth(s.crate[0].id)
        s.putInHealth(false, now: at(14)); s = walked(s, off: at(15), there: at(15, 14), id: missed); #expect(s.toHealth(now: at(16)) == nil && s.hasWalksInHealth)
        s.putInHealth(true, now: at(16)); #expect(s.toHealth(now: at(16)) == nil, "not the one from while it was off")
        // Saying it again changes nothing about which.
        s = walked(s, off: at(17), there: at(17, 14), id: next); s.putInHealth(true, now: at(17, 20)); #expect(s.toHealth(now: at(18))?.id == next)
    }
    @Test func whoeverErasesEverythingIsToldThatHealthKeepsIt() {
        let words = Words(calendar: cal); var s = saysYes(walked()); #expect(words.leftInHealth(s) == nil, "nothing's in there yet"); s.isInHealth(s.crate[0].id)
        #expect(words.leftInHealth(s) == "Your walks in Apple Health stay there. To remove them, open the Health app, tap your profile, then Apps, then Sweet Walk, and delete its data.")
        s.forgetEverything(); #expect(words.leftInHealth(s) == nil && s.putsInHealth && s.toHealth(now: at(18)) == nil, "what they've said about it stays")
    }

    /// The board with that question comes up by itself after the walk. Closed before there was an answer, it's there once more the next time, and from then on the question is only on Profile.
    @Test func itsBoardComesUpAfterTheWalkAndOnceMoreAfterTheAppWasClosed() throws {
        func closed(_ s: Stall) throws -> Stall { try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) }
        func asks(_ s: Stall) -> Bool { s.asksAfterAWalk(hasHealth: true, maySignIn: false) == .health }
        var s = walked(); s.cameUp(.health); #expect(s.mayComeUpByItself, "on Profile it hasn't come up by itself"); s.cameUp(.health, byItself: true); s = try closed(s); #expect(asks(s) && s.mayComeUpByItself)
        s.cameUp(.health, byItself: true); s = try closed(s); #expect(asks(s) && !s.mayComeUpByItself, "still open, and it doesn't come by itself any more")
        s = walked(s, off: at(15), there: at(15, 14)); #expect(asks(s) && s.mayComeUpByItself, "after the next walk it does"); s.putInHealth(false, now: at(15, 15)); #expect(!asks(try closed(s)), "a no is an answer")
    }
    /// Two things may be asked after the first walk that was worth it, and Health goes first. What else gets them out is for the next one.
    @Test func whatElseGetsThemOutWaitsWhileHealthIsAsked() {
        let new = offered(asked: false); var s = walked(new); s.say(.sweet, now: at(12, 46), calendar: cal, hasHealth: true); #expect(s.phase == .closed(.finished) && s.askedJoys == nil)
        s.putInHealth(false, now: at(12, 47)); s = walked(s, off: at(15), there: at(15, 14)); s.say(.sweet, now: at(15, 15), calendar: cal, hasHealth: true); #expect(s.phase == .asking)
        var other = walked(new); other.say(.sweet, now: at(12, 46), calendar: cal); #expect(other.phase == .asking, "without Health it comes after the first one")
    }

    /// Health first, then signing in after the next walk, and never both after the same one.
    @Test func thereIsOneQuestionAfterAWalkAtMost() {
        func asks(_ s: Stall, health: Bool = true, signIn: Bool = true) -> AfterAWalk? { s.asksAfterAWalk(hasHealth: health, maySignIn: signIn) }
        #expect(asks(offered()) == nil, "nobody has been anywhere"); var s = walked(); #expect(asks(s) == .health); s.cameUp(.health); #expect(asks(s) == .health, "it stays until it's answered")
        var said = s; said.putInHealth(true, now: at(13)); #expect(asks(said) == nil, "signing in doesn't come in its place"); said = walked(said, off: at(15), there: at(15, 14)); #expect(asks(said) == .signIn); said.cameUp(.signIn); #expect(asks(said) == .signIn && asks(said, signIn: false) == nil)
        // Left alone, it makes room for the other one, and comes back after that.
        s = walked(s, off: at(15), there: at(15, 14)); #expect(asks(s) == .signIn && asks(s, signIn: false) == .health); s.cameUp(.signIn); #expect(asks(s, signIn: false) == nil); s = walked(s, off: at(17), there: at(17, 14)); #expect(asks(s) == .health)
        // Without Health nobody waits for it.
        #expect(asks(walked(), health: false) == .signIn && asks(walked(), health: false, signIn: false) == nil)
        // The board only says so once per walk, whatever else comes up.
        var fixed = walked(); fixed.cameUp(.health); fixed.cameUp(.signIn); #expect(asks(fixed) == .health)
    }

    // H12, H13
    private let walk = Workout(id: UUID(), way: .foot, from: at(12, 30), to: at(12, 45))
    private func steps(_ from: Double, _ to: Double, by source: String = "phone", _ what: Measure = .steps, isTyped: Bool = false) -> Measured { Measured(what, by: source, from: at(12, 30) + from * 60, to: at(12, 30) + to * 60, isTyped: isTyped) }

    @Test func onlyWhatWasMeasuredOnTheWayGoesIn() {
        let mine = [steps(0.1, 6), steps(6, 15.5)]
        #expect(walk.picks([steps(-10, -1), steps(-2, 3), steps(0, 1)] + mine + [steps(14, 25), steps(20, 25)]) == mine)
        #expect(walk.picks([steps(1, 14, isTyped: true)]).isEmpty, "nobody has measured what somebody typed"); #expect(walk.picks([]).isEmpty, "and nothing is made up")
    }
    /// A watch and a phone count the same steps. Both together would be twice as many.
    @Test func ofEachKindOnlyWhatOneOfThemMeasuredGoesIn() {
        let phone = [steps(1, 5), steps(5, 9)], watch = [steps(1, 14, by: "watch")], energy = [steps(1, 14, by: "watch", .energy)], way = [steps(1, 12, .distance)]
        #expect(walk.picks(phone + watch + energy + way) == watch + way + energy); #expect(walk.picks(way + energy + watch + phone) == watch + way + energy)
        let same = [steps(1, 5, by: "b"), steps(1, 5, by: "a")]; #expect(walk.picks(same) == walk.picks(same.reversed()) && walk.picks(same).count == 1)
    }
    @Test func aRideTakesNoStepsAlong() { let ride = Workout(id: UUID(), way: .bike, from: walk.from, to: walk.to); #expect(ride.picks(Logbook.everything(ride)).map(\.what) == [.energy]); #expect(Workout(id: UUID(), way: .run, from: walk.from, to: walk.to).measures == Measure.allCases) }
    /// Phone and watch save in batches. A walk waits for the last one, though not for ever, and what was never measured is left out.
    @Test func itWaitsForWhatIsStillOnItsWay() async {
        let early = [steps(1, 6)], book = Logbook(.yes) { _ in early }; #expect(await !book.take(walk, now: at(12, 46)) && book.walks.isEmpty)
        book.measures { _ in [] }; #expect(await !book.take(walk, now: at(12, 59)), "nothing at all may only be late")
        let some = [steps(1, 14), steps(1, 14, .distance)], late = [steps(1, 5, by: "watch", .energy)]; book.measures { _ in some + late }; #expect(await !book.take(walk, now: at(12, 46)), "the watch isn't through yet")
        book.measures { _ in some }; #expect(await book.take(walk, now: at(12, 46))); #expect(book.went(with: walk.id) == some)
        let none = Logbook(.yes) { _ in [] }; #expect(await none.take(walk, now: at(13)) && none.went(with: walk.id) == [], "after a quarter of an hour it goes in with its minutes and nothing else")
    }
    @Test func lockedOrNotAllowedNothingGoesInAndNothingIsLost() async {
        let book = Logbook(.yes); book.isLocked = true; #expect(await !book.take(walk, now: at(18)), "that Health can't be read doesn't mean that nothing was measured"); book.isLocked = false; #expect(await book.take(walk, now: at(18)))
        for leave in [Lets.Leave.no, .unasked] { let other = Logbook(leave); #expect(await !other.take(walk, now: at(18)) && other.looks == 0 && other.walks.isEmpty) }
    }

    // H14
    /// iOS asks for exactly these, and what comes back has no number in it that anybody could keep.
    @Test func nothingElseIsAskedForAndNoAmountEverComesOut() {
        #expect(Measure.allCases.map(\.rawValue) == ["steps", "distance", "energy"]); #expect(Mirror(reflecting: steps(1, 2)).children.map(\.label) == ["id", "what", "source", "from", "to", "isTyped"])
    }
    /// All that's kept is what they've said, and that a walk went in.
    @Test func nothingFromHealthIsKept() async throws {
        var s = saysYes(walked()); let before = try JSONEncoder().encode(s); await settle(&s, Logbook(.yes), now: at(13)); var after = s; after.crate[0].isInHealth = nil
        #expect(s.crate[0].isInHealth == true); #expect(try JSONDecoder().decode(Stall.self, from: before) == after)
    }
    @Test func whatStandsOverTheSwitch() {
        let words = Words(calendar: cal), says = words.whatHealthGets; var s = walked(); #expect(words.health(s, .unasked) == says); s = saysYes(s); #expect(words.health(s, .yes) == says && words.health(s, .unasked) == says)
        #expect(words.health(s, .no) == "Health isn't taking walks from Sweet Walk. To change that, open the Health app, tap your profile, then Apps, then Sweet Walk.")
        s.isInHealth(s.crate[0].id); s.putInHealth(false, now: at(14)); #expect(words.health(s, .yes) == says + " The walks that are in there stay.")
    }
}
