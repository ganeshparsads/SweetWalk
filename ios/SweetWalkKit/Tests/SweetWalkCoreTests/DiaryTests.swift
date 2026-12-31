import Foundation
import Testing
@testable import SweetWalkCore

/// A plan in their own calendar. All of these have a calendar in memory, with things in it that are none of the app's business.
struct DiaryTests {
    private static let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    /// Something else at the same time, somebody's own walk to the same place, and one that only looks like ours.
    private static let theirs: [String: Entry] = [
        "dentist": Entry(title: "Dentist", place: "", at: Dot(0, 0), from: at(12, 30), to: at(13), note: ""),
        "own walk": Entry(title: "Dumplings", place: "Lucky Fold", at: Dot(40.71, -74), from: at(12, 30), to: at(13, 18), note: ""),
        "next week": Entry(title: "Dumplings", place: "Lucky Fold", at: Dot(40.71, -74), from: at(12, 30, day: 19), to: at(13, 18, day: 19), note: "14 minutes on foot, and the same back.\nFrom Sweet Walk."),
    ]
    private func planned(_ o: Outing = outing()) -> Stall { var s = offered(); s.putAside(o); s.yes(now: at(9), calendar: cal); return s }
    /// What the app does after every change: one step after another until the calendar says what the plan says.
    private func settle(_ s: inout Stall, in diary: Jotter, now: Date = at(9)) async {
        for _ in 0..<5 { guard let jot = s.toNote(Self.words, isOpen: diary.isOpen, now: now) else { return }; s.note(await diary.take(jot), for: jot) }
        Issue.record("it never settles")
    }
    /// Ours, whatever it's called.
    private func own(_ diary: Jotter) -> [Entry] { diary.all.filter { Self.theirs[$0.key] == nil }.map(\.value) }
    private func isUntouched(_ diary: Jotter) -> Bool { Self.theirs.allSatisfy { diary.all[$0.key] == $0.value } }

    @Test func aPlanGoesInWithEverythingItNeeds() async {
        var o = outing(company: "Maya"); o.spot.address = "12 Example Street, Oldtown"
        var s = planned(o); let diary = Jotter(Self.theirs); #expect(!s.isNoted); await settle(&s, in: diary)
        #expect(own(diary) == [Entry(title: "Sweet Walk: dumplings with Maya", place: "Lucky Fold, 12 Example Street, Oldtown", at: Dot(40.71, -74), from: at(12, 30), to: at(13, 18), note: "14 minutes on foot, and the same back.\nFrom Sweet Walk.")])
        #expect(s.isNoted && isUntouched(diary)); let once = diary.all; await settle(&s, in: diary); #expect(diary.all == once, "and only once")
    }
    @Test func anotherTimeMovesThatEventAndNoOther() async {
        var s = planned(); let diary = Jotter(Self.theirs); await settle(&s, in: diary)
        let name = diary.all.first { Self.theirs[$0.key] == nil }!.key
        var later = s.plan!; later.leave = at(16); s.phase = .going(later); await settle(&s, in: diary)
        #expect(own(diary).map(\.from) == [at(16)] && own(diary).map(\.to) == [at(16, 48)] && diary.all[name] != nil, "the same event, and not a second one")
        #expect(isUntouched(diary))
    }
    @Test func droppingThePlanTakesThatEventOutAndNoOther() async {
        var s = planned(); let diary = Jotter(Self.theirs); await settle(&s, in: diary)
        s.changeOfPlan(now: at(10)); await settle(&s, in: diary, now: at(10)); #expect(diary.all == Self.theirs && s.noted == nil)
        #expect(Self.words.closing(s) == nil, "there's nothing left to say about it")
        s.back(now: at(10)); await settle(&s, in: diary, now: at(10)); #expect(own(diary).count == 1 && isUntouched(diary), "Back puts it in again")
        s.look(for: .minutes(25, .soon), now: at(10), calendar: cal); await settle(&s, in: diary, now: at(10)); #expect(own(diary).count == 1 && isUntouched(diary), "and asking for something else leaves it there")
        diary.all = Self.theirs; var walk = planned(); await settle(&walk, in: diary); walk.setOff(now: at(12, 30)); await settle(&walk, in: diary, now: at(12, 30)); #expect(own(diary).count == 1, "it stays while they're out")
        walk.changeOfPlan(now: at(12, 35)); await settle(&walk, in: diary, now: at(12, 35)); #expect(diary.all == Self.theirs)
    }
    @Test(arguments: [{ $0.title = "Lunch, my treat" }, { $0.from += 1800; $0.to += 1800 }, { $0.place = "Two Scoops" }, { $0.note += "\nBring the book" }, { $0.hasMore = true }] as [@Sendable (inout Entry) -> Void])
    func anEventTheyveChangedIsTheirs(_ change: @Sendable (inout Entry) -> Void) async {
        var s = planned(); let diary = Jotter(Self.theirs); await settle(&s, in: diary)
        let name = diary.all.first { Self.theirs[$0.key] == nil }!.key; change(&diary.all[name]!); let changed = diary.all
        var moved = s, later = s.plan!; later.leave = at(16); moved.phase = .going(later); await settle(&moved, in: diary); #expect(diary.all == changed, "another time for the plan doesn't change it back")
        s.changeOfPlan(now: at(10)); await settle(&s, in: diary, now: at(10)); #expect(diary.all == changed, "and it isn't taken out")
        #expect(Self.words.closing(s) == "What's in your calendar stays there until you take it out.")
        s.back(now: at(10)); await settle(&s, in: diary, now: at(10)); #expect(diary.all == changed, "Back doesn't put a second one beside it")
        var other = outing("bread", leave: at(18)); other.id = UUID(); s.phase = .going(other); await settle(&s, in: diary, now: at(10)); #expect(diary.all.count == changed.count + 1, "another plan has one of its own")
    }
    @Test func oneTheyTookOutStaysOut() async {
        var s = planned(); let diary = Jotter(Self.theirs); await settle(&s, in: diary); diary.all = Self.theirs
        var later = s.plan!; later.leave = at(16); s.phase = .going(later); await settle(&s, in: diary); #expect(diary.all == Self.theirs && !s.isNoted)
        s.changeOfPlan(now: at(10)); await settle(&s, in: diary); #expect(diary.all == Self.theirs && Self.words.closing(s) == nil, "it isn't in there, so nothing says it is")
    }
    /// A calendar that's synced can call it something else afterwards.
    @Test func itsFoundUnderAnotherName() async {
        var s = planned(); let diary = Jotter(Self.theirs); await settle(&s, in: diary); let ours = own(diary)[0]
        diary.all = Self.theirs.merging(["renamed": ours]) { a, _ in a }; s.changeOfPlan(now: at(10)); await settle(&s, in: diary); #expect(diary.all == Self.theirs)
    }
    @Test func aWalkThatWasStaysInThere() async {
        var s = planned(); let diary = Jotter(Self.theirs); await settle(&s, in: diary); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 42), calendar: cal); let went = diary.all
        await settle(&s, in: diary, now: at(12, 42)); s.say(.sweet, now: at(12, 43), calendar: cal); await settle(&s, in: diary, now: at(12, 43)); #expect(diary.all == went)
        var next = outing("bread", leave: at(17)); next.id = UUID(); s.phase = .going(next); await settle(&s, in: diary, now: at(14)); #expect(diary.all.count == went.count + 1, "the next plan is another event")
        var missed = planned(); let other = Jotter(Self.theirs); await settle(&missed, in: other); let was = other.all; missed.wake(now: at(9, 0, day: 13), calendar: cal); #expect(missed.plan == nil)
        await settle(&missed, in: other, now: at(9, 0, day: 13)); #expect(other.all == was, "what's over isn't cleaned up behind anybody's back")
    }
    @Test func whatTheHelperBookedGoesInWithItsOwnTime() async {
        var s = AheadTests.plan(with: "Maya", times: [at(18), at(18, 30)]); let diary = Jotter(Self.theirs); await settle(&s, in: diary); #expect(own(diary).map(\.from) == [at(12, 30)])
        s.hold(s.openings(now: at(9))!.deal(at: at(18, 30), for: 2), pens: FakePens(), now: at(9)); await settle(&s, in: diary); #expect(own(diary).map(\.from) == [at(12, 30)], "nobody has said that it's held yet")
        AheadTests.hear(&s, booking: .init(state: .booked, what: "a table", times: nil, starts: at(18, 30), party: 2, number: "T7")); await settle(&s, in: diary)
        #expect(own(diary).map(\.from) == [at(18, 30)] && own(diary).map(\.to) == [at(19, 4)] && own(diary)[0].note == "For 2 at 6:30. Your number is T7.\nLeave at 6:16. It's 14 minutes on foot.\nFrom Sweet Walk.")
        #expect(isUntouched(diary))
    }
    /// Two walks on one day are easy to tell from everything else that's on, and from each other. That's so in both languages.
    @Test func itsNameSaysWhoseItIs() {
        let lunch = outing(company: "Maya"), bread = outing("bread", leave: at(18)); #expect([lunch, bread].map { Self.words.entry($0, nil).title } == ["Sweet Walk: dumplings with Maya", "Sweet Walk: bread"])
        Tongue.$pretend.withValue(.spanish) { #expect(Self.words.entry(lunch, nil).title == "Sweet Walk: dumplings con Maya") }
    }
    /// They fill in Apple's sheet themselves, and what's saved there can't be seen from here.
    @Test func withoutAccessNothingIsWrittenAndWhatTheyPutInIsTheirs() async {
        var s = planned(); let diary = Jotter(isOpen: false, Self.theirs); await settle(&s, in: diary); #expect(diary.all == Self.theirs && !s.isNoted)
        s.putIn(Self.words.entry(s.plan!, nil)); #expect(s.isNoted && Self.words.costs(s) == "What's in your calendar stays there until you take it out.")
        var later = s.plan!; later.leave = at(16); s.phase = .going(later); await settle(&s, in: diary); #expect(diary.all == Self.theirs)
        diary.isOpen = true; await settle(&s, in: diary); #expect(diary.all == Self.theirs, "and access that comes later doesn't put a second one beside it")
        s.changeOfPlan(now: at(10)); await settle(&s, in: diary, now: at(10)); #expect(Self.words.closing(s) == "What's in your calendar stays there until you take it out.")
        // Access can be taken away again. Then the one we wrote stays, and that's said too.
        var ours = planned(); await settle(&ours, in: diary); let with = diary.all; diary.isOpen = false; ours.changeOfPlan(now: at(10)); await settle(&ours, in: diary, now: at(10))
        #expect(diary.all == with && Self.words.closing(ours) == "What's in your calendar stays there until you take it out.")
    }
    /// The plan's own event would be in the way of every other time around it.
    @Test func itsOwnEventIsntInTheWay() async {
        var s = planned(); let diary = Jotter(); await settle(&s, in: diary); let own = DateInterval(start: at(12, 30), end: at(13, 18)), other = DateInterval(start: at(15), end: at(16))
        #expect(s.noted!.besides([other, own]) == [other] && s.noted!.besides([own, own]) == [own], "somebody else's at the same time still is")
        #expect(s.noted!.besides([DateInterval(start: at(12, 30), end: at(14))]).count == 1); s.putIn(s.noted!.entry); #expect(s.noted!.besides([own]) == [own], "one they've changed is something they have on")
    }
    @Test func erasingKeepsTheOneForAPlanThatsUp() async {
        var s = planned(); let diary = Jotter(); await settle(&s, in: diary); s.forgetEverything(); #expect(s.isNoted); s.changeOfPlan(now: at(10)); await settle(&s, in: diary); #expect(diary.all.isEmpty)
        s = planned(); s.putIn(Self.words.entry(s.plan!, nil)); s.changeOfPlan(now: at(10)); s.forgetEverything(); #expect(s.noted == nil)
        s = planned(); s.putIn(Self.words.entry(s.plan!, nil)); s.changeOfPlan(now: at(10)); s.forget(place: s.noted!.spot); #expect(s.noted == nil, "nor is the name of a place they've forgotten kept in there")
    }
}
private extension Stall { mutating func putAside(_ o: Outing) { phase = .offer(o) } }
