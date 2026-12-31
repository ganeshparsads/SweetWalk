import Foundation
import Testing
@testable import SweetWalkCore

private func from(_ start: Date, _ end: Date) -> DateInterval { DateInterval(start: start, end: end) }

/// What it needs to look by itself, how it asks for that, and what it says without it.
struct LetsTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private static let said: [Lets.Leave] = [.unasked, .yes, .no]
    private static let everything = said.flatMap { calendar in said.flatMap { notices in [true, false].map { Lets(calendar: calendar, notices: notices, background: $0) } } }

    /// Somebody who has asked to hear about the next walk.
    private var asked: Stall { somebody { $0.tellsMe = true } }

    /// One sentence and one button, about telling them, and only in My kind of walk. Whoever wants to hear nothing isn't asked whether they'd like to.
    @Test func tellingThemIsAskedOnce() {
        #expect(words.needs(Lets(calendar: .yes), somebody(), now: at(9)) == Words.Needs("When there's a gap that fits, it can tell you. Once a day at most.", .tellMe) && words.needs(Lets(), somebody(), now: at(9)) == nil)
        var quiet = somebody(); quiet.tellsMe = false; #expect(words.needs(Lets(calendar: .yes), quiet, now: at(9)) == Words.Needs("It looks at your calendar while you're here, and says nothing by itself."))
    }
    /// Setup says why, once, and iOS asks on the way on from there. No other board says it again.
    @Test func whyIsSaidOnceAndInSetup() {
        #expect(words.why(Lets()) == "It finds the gap for a walk in your calendar, and only sees when you're busy, never what with.")
        for lets in Self.everything {
            for s in [somebody(), asked] { for needs in [words.needs(lets, s, now: at(9)), words.sees(lets)].compactMap(\.self) { #expect(!needs.text.contains("never what"), "\(lets): \(needs)") } }
        }
        #expect(words.why(Lets(calendar: .yes)) == "It finds the gap for a walk in your calendar now." && words.why(Lets(calendar: .no)) == "Then it goes by the hours you've set here.")
    }
    /// Under their day there's one small line: what a tap is for, then how much of it the app sees, and after a no where that can be changed. Nobody is sent to Settings before they've said no.
    @Test func oneSmallLineUnderTheDay() {
        #expect(words.sees(Lets()) == Words.Needs("Tap your day to let it see when you're busy, and only that.") && words.sees(Lets(calendar: .yes)) == Words.Needs("It only sees when you're busy."))
        #expect(words.sees(Lets(calendar: .no)) == Words.Needs("It can't see when you're busy. In Settings that's Calendars, with Full Access.", .settings))
    }
    /// Before iOS asks whether it may send any, a plan says which reminders there would be, and how often. "Not now" is good for a week.
    @Test func whatThereWouldBeToHearIsSaidFirst() throws {
        let both = Reminds(before: true, there: true), neither = Reminds(before: false, there: false)
        #expect([both, Reminds(before: true, there: false), neither].map(words.remindMe) == ["Remind me twice", "Remind me once", "No reminders"])
        #expect(words.reminds(nil, next: false) == "Asks the first time" && words.reminds(both, next: false) == "Before you leave, and when you should be there" && words.reminds(neither, next: false) == "Off")
        #expect(words.reminds(Reminds(before: true, there: false), next: true) == "Before you leave. When there's time for a walk" && words.reminds(neither, next: true) == "When there's time for a walk")
        var s = somebody(); #expect(s.mayOfferReminders(now: at(9))); s.passReminders(now: at(9)); s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))
        #expect(!s.mayOfferReminders(now: at(9, day: 18)) && s.mayOfferReminders(now: at(9, day: 19)))
        // Whoever has said which isn't asked again, also not after neither.
        #expect(s.remindsBefore && s.remindsThere); s.remind(neither); #expect(!s.mayOfferReminders(now: at(9, day: 28)) && !s.remindsBefore && !s.remindsThere)
    }
    /// Each of the eight ways to let it do some of it: what's missing first, why that matters, and where to change it. None of them is a question, so nobody is asked again for what they've turned down.
    @Test func whateverTheyLet() {
        for calendar in [Lets.Leave.yes, .no] { for notices in [Lets.Leave.yes, .no] { for background in [true, false] {
            let lets = Lets(calendar: calendar, notices: notices, background: background), needs = words.needs(lets, asked, now: at(9))
            let due: Words.Needs? = switch (calendar, notices, background) {
            case (.no, _, _): nil
            case (_, .no, _): Words.Needs("It can't tell you about a gap, because its notifications are off in Settings.", .switches)
            case (_, _, false): Words.Needs("It can't look while it's closed, so it only knows your day from when you were last here. In Settings that's Background App Refresh.", .settings)
            default: Words.Needs("Once a day at most, and never while you're busy.")
            }
            #expect(needs == due, "\(lets)")
            // Before they've asked for it, it says that it can, and says nothing by itself.
            if calendar == .yes { #expect(words.needs(lets, somebody(), now: at(9)) == (notices == .no ? Words.Needs("It looks at your calendar while you're here, and says nothing by itself.") : Words.Needs("When there's a gap that fits, it can tell you. Once a day at most.", .tellMe))) }
        } } }
    }
    /// It says when it last looked while it was closed, and that it had to stop if it did.
    @Test func whenItLastLooked() {
        let all = Lets(calendar: .yes, notices: .yes); var s = asked; s.lookedByItself(isCut: false, now: at(7, 2))
        func says(_ now: Date) -> String { (words.needs(all, s, now: now)?.text ?? "nothing").replacing("Once a day at most, and never while you're busy. ", with: "") }
        #expect(says(at(9)) == "It last looked by itself today at 7:02." && says(at(9, day: 13)) == "It last looked by itself yesterday at 7:02." && says(at(9, day: 15)) == "It last looked by itself 3 days ago.")
        s.lookedByItself(isCut: true, now: at(10)); #expect(says(at(11)) == "It last looked by itself today at 10:00, and ran out of time." && says(at(11, day: 13)) == "It last looked by itself yesterday at 10:00, and ran out of time.")
        s.lookedByItself(isCut: false, now: at(12)); #expect(says(at(13)) == "It last looked by itself today at 12:00.")
    }

    /// Nothing that's asked outside has a time of theirs in it. The map and the helper hear the same whether they have a lot on that day or nothing at all.
    @Test func whatTheyHaveOnStaysHere() async throws {
        let books = want("a bookshop", .place)
        func hears(_ busy: [DateInterval]) async -> (map: [String], helper: [String], found: Date?) {
            let helper = Helper(["Lucky Fold": open("8-22", on: 0..<7), "Second Chapter": open("8-22", on: 0..<7)]), town = Town([("dumplings", "Lucky Fold", 14), (query(for: "a bookshop"), "Second Chapter", 16)])
            var s = somebody([dumplings, books]) { $0.tellsMe = true }; await s.lookByItself(Around(town: town, busy: busy, now: at(9, 30), helper: helper))
            return (town.questions.sorted(), helper.asks.map { String(decoding: try! RunnerJSON.encoder.encode($0), as: UTF8.self) }, s.foundAhead(now: at(9, 30))?.outing.leave)
        }
        let nothing = await hears([]); #expect(!nothing.map.isEmpty && !nothing.helper.isEmpty && nothing.found != nil)
        // At minutes nothing else would come up with.
        for theirs in [[from(at(9, 47), at(11, 53)), from(at(15, 37), at(17, 29))], [from(at(9, 31), at(13, 7))], [from(at(9, 11), at(23, 43))], [from(at(9), at(23, 59, day: 14))]] {
            let some = await hears(theirs); #expect(some.found != nil && some.found != nothing.found, "it did go by it")
            #expect(some.map == nothing.map && some.helper == nothing.helper, "\(theirs): \(some.helper) instead of \(nothing.helper)")
        }
    }
}
