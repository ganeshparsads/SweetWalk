import Foundation
import Testing
@testable import SweetWalkCore

struct StallTests {
    var random = SplitMix(3)

    func walking() -> Stall { var s = offered(); s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); return s }

    @Test func theWholeDay() {
        var s = offered()
        guard case .offer(let o) = s.phase else { Issue.record("no offer"); return }
        s.yes(now: at(9, 1), calendar: cal); #expect(s.phase == .going(o))
        s.setOff(now: at(12, 31)); #expect(s.phase == .walking(o, since: at(12, 31)))
        s.arrive(now: at(12, 45), calendar: cal); #expect(s.phase == .paid(o))
        #expect(s.crate.map(\.minutes) == [14] && s.crate[0].worthIt == nil)
        s.rate(true, now: at(12, 50), calendar: cal)
        #expect(s.phase == .closed(.finished) && s.crate[0].worthIt == true)
    }
    @Test func stepsOutOfOrderDoNothing() {
        let fresh = Stall(now: at(9), secret: 1)
        for step: (inout Stall) -> Void in [{ $0.yes(now: at(9), calendar: cal) }, { $0.no(nil, now: at(9), calendar: cal) }, { $0.setOff(now: at(9)) }, { $0.arrive(now: at(9), calendar: cal) }, { $0.rate(true, now: at(9), calendar: cal) }, { $0.changeOfPlan(now: at(9)) }, { $0.back(now: at(9)) }] {
            var s = fresh; step(&s); #expect(s == fresh)
        }
        var twice = walking(); twice.arrive(now: at(13), calendar: cal); twice.arrive(now: at(13), calendar: cal); #expect(twice.crate.count == 1, "two taps, one slice")
    }
    @Test func quittingAtAnyMomentIsSafe() throws {
        var paid = walking(); paid.arrive(now: at(12, 45), calendar: cal)
        var closed = offered(); closed.no(.tooFar, now: at(9), calendar: cal)
        var asked = offered(asked: false); asked.yes(now: at(9), calendar: cal); asked.setOff(now: at(12, 30)); asked.arrive(now: at(12, 45), calendar: cal); asked.rate(true, now: at(12, 45), calendar: cal); #expect(asked.phase == .asking)
        for s in [Stall(now: at(9), secret: 1), offered(), walking(), paid, closed, asked] {
            var back = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))
            #expect(back == s)
            back.wake(now: at(12, 46), calendar: cal)
            if case .offer = s.phase { continue }   // an offer whose time has passed is replaced, checked below
            #expect(back.phase == s.phase)
        }
    }
    @Test func aPlanForAnotherDayWaitsForThatDay() {
        var s = offered(); #expect(!s.mayLeave(now: at(9), calendar: cal), "it's not a plan yet")
        s.yes(now: at(9), calendar: cal); #expect(s.mayLeave(now: at(9), calendar: cal), "sooner the same day is fine")
        #expect(!s.mayLeave(now: at(22, day: 11), calendar: cal) && s.mayLeave(now: at(0, day: 12), calendar: cal))
        s.setOff(now: at(12, 30)); #expect(!s.mayLeave(now: at(12, 31), calendar: cal), "they've left")
    }
    @Test func aStalePlanIsLetGoWithoutComment() {
        var s = offered(); let before = s.phase; s.wake(now: at(12, 35), calendar: cal); #expect(s.phase == before)
        s.wake(now: at(12, 41), calendar: cal); #expect(s.phase == .looking)
        var w = walking(); w.wake(now: at(9, 0, day: 13), calendar: cal); #expect(w.phase == .looking && w.crate.isEmpty)
    }
    @Test func aNoHoldsForTheDay() {
        var s = offered(); s.no(.badTime, now: at(9), calendar: cal)
        s.wake(now: at(18), calendar: cal); #expect(s.phase == .closed(.declined(.badTime)))
        s.wake(now: at(8, 0, day: 13), calendar: cal); #expect(s.phase == .looking)
    }
    @Test func badWeatherIsCheckedAgainOnTheNextLook() {
        var s = offered(), r = SplitMix(1); s.look(now: at(9), calendar: cal)
        s.found(.failure(.init(why: .weather("It's too windy"))), now: at(9), calendar: cal, using: &r)
        #expect(s.phase == .closed(.weather("It's too windy")))
        s.wake(now: at(11), calendar: cal); #expect(s.phase == .looking)
    }
    @Test func everyDayCanHaveASign() {
        var s = offered(); s.wake(now: at(9, 0, day: 15), calendar: cal); #expect(s.phase == .looking, "the 15th used to be quiet")
        let old = try? JSONDecoder().decode(Stall.Phase.self, from: JSONEncoder().encode(Stall.Phase.closed(.quiet))); #expect(old == .closed(.quiet), "files from quiet days still open")
    }
    @Test func aChangeOfPlanTeachesNothing() {
        var s = offered(); s.yes(now: at(9), calendar: cal); let taste = s.taste
        s.changeOfPlan(now: at(10)); #expect(s.taste == taste && s.crate.isEmpty)
    }
    @Test(arguments: Taste.Reason.allCases) func backUndoesANoAndWhatItTaught(_ reason: Taste.Reason) {
        var s = offered(), r = SplitMix(4); s.add(bread); let up = s
        s.no(reason, now: at(9, 1), calendar: cal)
        _ = s.tease(now: at(9, 1), calendar: cal, using: &r)
        // That a place has closed for good says nothing about them, and it's undone all the same.
        #expect(s.canGoBack && s.teased != nil && (reason == .gone ? s.taste == up.taste && s.closed.count == 1 : s.taste != up.taste && s.owed != nil), "there's something to undo")
        s.back(now: at(9, 2))
        #expect(s.phase == up.phase && s.taste == up.taste && s.owed == nil && s.teased == nil && s.closed.isEmpty, "the same walk, as if nothing was said")
        #expect(!s.canGoBack); let once = s; s.back(now: at(9, 3)); #expect(s == once, "two taps, one step")
    }
    @Test func backPicksUpAPlanOrAWalkWhereItWas() {
        var plan = offered(); plan.yes(now: at(9), calendar: cal)
        for (was, now) in [(plan, at(10)), (walking(), at(12, 35))] {
            var s = was; s.changeOfPlan(now: now); #expect(s.phase == .closed(.declined(nil)) && s.canGoBack)
            s.back(now: now + 20); #expect(s.phase == was.phase && s.taste == was.taste, "a walk keeps the time it started")
            s.wake(now: now + 30, calendar: cal); #expect(s.phase == was.phase)
        }
        var w = walking(); w.changeOfPlan(now: at(12, 35)); w.back(now: at(12, 36)); w.arrive(now: at(12, 45), calendar: cal); #expect(w.crate.count == 1, "and it can still be finished")
    }
    @Test func backStillWorksAfterQuitting() throws {
        var no = offered(); let up = no.phase; no.no(.tooFar, now: at(9), calendar: cal)
        var off = walking(); let out = off.phase; off.changeOfPlan(now: at(12, 35))
        for (s, was, now) in [(no, up, at(11)), (off, out, at(12, 40))] {
            var again = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))
            again.wake(now: now, calendar: cal); #expect(again.canGoBack); again.back(now: now); #expect(again.phase == was)
        }
    }
    /// Copies of the app from before there was a Back have saved files that don't mention it.
    @Test func olderSavedDaysStillOpen() throws {
        let out = walking(), saved = try JSONEncoder().encode(out)
        #expect(!String(decoding: saved, as: UTF8.self).contains("\"before\"")); #expect(try JSONDecoder().decode(Stall.self, from: saved) == out)
    }
    @Test func aWalkWhoseTimeHasGoneIsNotBroughtBack() {
        var s = offered(); s.no(.tooFar, now: at(9), calendar: cal); s.back(now: at(12, 41)); s.wake(now: at(12, 41), calendar: cal); #expect(s.phase == .looking)
        var tomorrow = offered(); tomorrow.no(.tooFar, now: at(9), calendar: cal); tomorrow.wake(now: at(9, 0, day: 13), calendar: cal); #expect(!tomorrow.canGoBack)
        var another = offered(); another.no(.tooFar, now: at(9), calendar: cal); another.look(now: at(9), calendar: cal); #expect(!another.canGoBack, "they asked for something else")
    }
    @Test func backNeverBringsBackWhatWasErased() {
        var known = offered(); known.yes(now: at(9), calendar: cal); known.look(now: at(9), calendar: cal)
        var r = SplitMix(3); known.found(.success([outing()]), now: at(9), calendar: cal, using: &r); #expect(known.taste.beliefs["far/middle"] != nil)
        known.no(.badTime, now: at(9), calendar: cal)
        var one = known; one.forget("far/middle"); one.back(now: at(9)); #expect(one.taste.beliefs["far/middle"] == nil && one.taste.beliefs["place/new"] != nil, "one belief rubbed out")
        var all = known; all.forgetEverything(); #expect(!all.canGoBack); all.back(now: at(9)); #expect(all.taste == Taste(), "everything rubbed out")
        var gone = offered(); gone.add(bread); gone.no(.tooFar, now: at(9), calendar: cal); gone.remove(dumplings.id); #expect(!gone.canGoBack, "off the list, so not on a sign")
        var other = offered(); other.add(bread); other.no(.tooFar, now: at(9), calendar: cal); other.remove(bread.id); #expect(other.canGoBack)
        var swapped = offered(); swapped.no(.tooFar, now: at(9), calendar: cal); swapped.trade([Swap("TV")], calendar: cal); swapped.back(now: at(9)); #expect(swapped.taste.moment == "time/evening" && swapped.habits == [Swap("TV", around: 20)], "a new habit is kept")
    }
    @Test func theTeaserIsKeptIfItCanBe() {
        var s = offered(), r = SplitMix(4); s.add(bread)
        let teased = s.tease(now: at(20, 0, day: 15), calendar: cal, using: &r)
        #expect(teased?.want == bread, "dumplings were up last")
        s.look(now: at(9, 0, day: 16), calendar: cal)
        s.found(.success([dumplings, bread].map { Outing(want: $0, spot: spot(), leave: at(12, 0, day: 16), hour: clear().hours[36]) }), now: at(9, 0, day: 16), calendar: cal, using: &r)
        guard case .offer(let o) = s.phase else { Issue.record("no offer"); return }
        #expect(o.want == bread)
        let after = s.tease(now: at(20, 0, day: 14), calendar: cal, using: &r)
        #expect(cal.component(.day, from: after!.day) == 15, "always for the next day")
    }
    @Test func looksForNoMoreThanItNeeds() {
        var s = offered(), r = SplitMix(9); s.add(bread); s.add(want("Maya", .person)); for i in 0..<6 { s.add(want("thing \(i)")) }
        let looked = s.toLookFor(atMost: 4, using: &r)
        #expect(looked.count == 4 && !looked.contains { $0.kind == .person } && looked.last != nil && !looked.contains(dumplings), "yesterday's want waits its turn")
    }
    @Test func aSwapIsAskedAboutAndCounted() {
        var s = offered(); s.trade([Swap("ordering in", around: 12)], calendar: cal)
        s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal)
        s.tookItsPlace(true, now: at(12, 45)); s.rate(true, now: at(12, 46), calendar: cal); #expect(s.phase == .closed(.finished) && s.swaps == (1, 1), "both on one board")
        s.rate(false, now: at(12, 46), calendar: cal); #expect(s.crate[0].worthIt == true, "the first answer stands")
    }
    @Test func anOutingAtAnotherTimeOfDayIsNotASwap() {
        var s = offered(); s.trade([Swap("TV", around: 20)], calendar: cal)
        s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal)
        #expect(s.crate[0].insteadOf == nil); s.rate(true, now: at(12, 46), calendar: cal); #expect(s.phase == .closed(.finished))
    }
    @Test func erasingLeavesOnlyTheWants() {
        var s = walking(); s.arrive(now: at(13), calendar: cal); s.rate(true, now: at(13), calendar: cal); s.print(ReceiptLine(at: at(9), to: "Apple Maps", sent: "dumplings"))
        s.forgetEverything()
        #expect(s.crate.isEmpty && s.receipt.isEmpty && s.taste == Taste() && s.wants == [dumplings])
    }
    @Test func wantsAreKeptTidy() {
        var s = Stall(now: at(9), secret: 1); s.add(want("Pho")); s.add(want("pho")); #expect(s.wants.count == 1)
        for i in 0..<60 { s.add(want("thing \(i)")) }; #expect(s.wants.count == 40)
        for w in s.wants { s.remove(w.id) }; #expect(s.phase == .empty)
    }
}

struct WordsTests {
    let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    let o = outing(), now = at(9)

    @Test func theFactsSayWhereTheWeatherAndWhenYoureHome() {
        #expect(words.yes(o, now: now) == "I'll go at 12:30" && words.yes(outing(leave: at(11, 30, day: 13)), now: now) == "I'll go tomorrow at 11:30")
        #expect(words.facts(outing(leave: at(11, 30)), now: now) == ["Stay 20 minutes, home by 12:18."]); #expect(words.facts(outing(leave: at(11, 30, day: 13)), now: now) == ["Stay 20 minutes, home by 12:18."], "the day is in the yes")
        #expect(words.spoken(outing(company: "Maya")) == "Dumplings with Maya, 14 minutes on foot" && words.sign(outing(company: "Maya")) == ["DUMPLINGS WITH MAYA"])
    }
    @Test func theRewardComesFirst() {
        for text in [words.nudge(o, now: now).title, words.arrival(o).title, words.teaser(o.want).title, words.invitation(o, now: now), words.spoken(o), words.sign(o)[0].lowercased()] {
            #expect(text.lowercased().hasPrefix("dumplings"), "\(text)")
        }
    }
    @Test func aListIsOneSign() {
        #expect(words.sign(outing("lemons, basil, pasta")) == ["LEMONS", "BASIL", "PASTA"])
        #expect(words.sign(outing("a, b, c, d, e, f")) == ["A", "B", "C", "+ 3 MORE"])
    }
    @Test func clocksFollowTheRegion() {
        #expect(Words(calendar: cal, locale: Locale(identifier: "en_GB")).time(at(22, 30)) == "22:30"); #expect(words.time(at(22, 30)) == "10:30")
        #if !os(Linux)   // Foundation there writes 05:30, and the app never runs there.
        #expect(words.time(at(17, 30)) == "5:30")
        #endif
    }
}

struct AnswerTests {
    /// Ten weeks of opening the app every day.
    func answers(sharing: Bool, goes: Bool = false) -> [(day: Int, answer: PrivateAnswer)] {
        var s = offered(), out: [(Int, PrivateAnswer)] = []
        s.sharesAnswers = sharing
        for d in 0..<100 {
            let now = cal.date(byAdding: .day, value: d, to: at(9))!
            if goes, case .offer = s.phase { s.yes(now: now, calendar: cal); s.setOff(now: now); s.arrive(now: now, calendar: cal); s.rate(true, now: now, calendar: cal) }
            if goes { var r = SplitMix(3); s.look(now: now, calendar: cal); s.found(.success([outing(leave: now + 3600)]), now: now, calendar: cal, using: &r) }
            let shown = s.nextAnswer(now: now, calendar: cal)
            if let a = s.answer(now: now, calendar: cal) { #expect(a == shown, "the message shown is the message sent"); out.append((d, a)) }
        }
        return out
    }
    @Test func nothingIsSentUnlessAsked() { #expect(answers(sharing: false).isEmpty); #expect(!Stall(now: at(9), secret: 1).sharesAnswers) }
    @Test func atMostOneAWeekAndEightEver() {
        let sent = answers(sharing: true)
        #expect(sent.count == PrivateAnswer.lifetime)
        for (a, b) in zip(sent, sent.dropFirst()) { #expect(b.day - a.day >= 7) }
    }
    @Test func theQuestionSaysNothingAboutThePerson() {
        let homebody = answers(sharing: true, goes: false), walker = answers(sharing: true, goes: true)
        #expect(homebody.map(\.answer.q) == walker.map(\.answer.q) && homebody.map(\.answer.day) == walker.map(\.answer.day) && homebody.map(\.day) == walker.map(\.day))
        #expect(Set(homebody.map(\.answer.q)) == [.worth, .swap, .week7], "nobody's walks are counted, so nobody is asked about them")
    }
    /// Nobody here ever goes out, so every yes is a lie.
    @Test func thePhonesOwnCoinsAreFair() throws {
        var lies = [Int](repeating: 0, count: PrivateAnswer.lifetime)
        for phone in 0..<2000 {
            var s = Stall(now: at(9), secret: UInt64(phone) &* 0x2545F4914F6CDD1D); s.sharesAnswers = true
            for n in lies.indices {
                let answer = s.answer(now: at(9) + Double(n) * 7 * 86400, calendar: cal)
                lies[n] += try #require(answer).a ? 1 : 0
            }
        }
        // Four standard errors either side of one in four.
        for (n, count) in lies.enumerated() { #expect(abs(Double(count) / 2000 - 0.25) < 0.039, "answer \(n + 1): \(count) of 2000") }
        #expect(abs(Double(lies.reduce(0, +)) / 16000 - 0.25) < 0.0137, "\(lies)")
    }
    @Test func theMessageIsOnlyWhatWeShow() {
        var r = SplitMix(1)
        let a = PrivateAnswer(.worth, truth: true, using: &r)
        #expect(a.json == "{\"a\":\(a.a),\"q\":\"worth\",\"v\":1}")
        #expect(PrivateAnswer(.walk, day: .quiet, truth: true, using: &r).json.contains("\"day\":\"quiet\""))
    }
}
