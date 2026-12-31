import Foundation
import Testing
@testable import SweetWalkCore

/// Finding out where a phone is, with a phone that says what these tests want it to say. The time is made up as well, so a busy Mac can't get in the way.
struct FixTests {
    private func fix(_ off: Double, _ x: Double = 0) -> Fix { Fix(Dot(40.71 + x, -74), off: off) }
    /// What it comes to, and after how many seconds. The phone says each of these at its second, and then nothing any more. Nil is an hour without an answer.
    private func ends(_ news: [(at: Double, says: Fix.News)] = [], last: Fix? = nil) -> (fix: Fix?, after: Double)? {
        var wait = Fix.Wait(last: last), left = news[...]
        for tick in 0...72_000 {
            let now = Double(tick) / 20
            while let one = left.first, one.at <= now, !wait.isOver { wait.hear(one.says, at: .seconds(now)); left.removeFirst() }
            if !wait.isOver { wait.hear(nil, at: .seconds(now)) }
            if wait.isOver { return (wait.answer, now) }
        }
        return nil
    }

    @Test func theFirstGoodOneIsTaken() throws {
        #expect(try #require(ends([(0, .at(fix(900), old: 0)), (0.5, .at(fix(30, 0.01), old: 0)), (1, .at(fix(5, 0.02), old: 0))])) == (fix(30, 0.01), 0.5))
    }
    /// An iPad on a table said where it was once, from the Wi-Fi around it, and never again. The board said LOOKING until somebody gave up.
    @Test func aPhoneThatLiesStillKeepsNobodyWaiting() throws {
        #expect(try #require(ends([(0, .at(fix(400), old: 0))])) == (fix(400), 3))
        #expect(try #require(ends([(11, .at(fix(400), old: 0))])) == (fix(400), 12), "a rough one that comes late isn't waited for any longer")
        #expect(try #require(ends()) == (nil, 12))
    }
    /// The same iPad a few minutes later. It knew where it was, and everybody looked at LOOKING for twelve seconds all the same.
    @Test func whoKnewAMomentAgoIsntAskedForLong() throws {
        #expect(try #require(ends(last: fix(60))) == (fix(60), 3), "what it last said still holds")
        #expect(try #require(ends([(1, .at(fix(30, 0.01), old: 0))], last: fix(60))) == (fix(30, 0.01), 1), "somebody who's been on a bus since then")
    }
    /// iOS may start with the last place it knew, however long ago that was. Two devices were suggested coffee in a city they weren't in any more.
    @Test func whereItWasLongAgoCountsForNothing() throws {
        #expect(try #require(ends([(0, .at(fix(5), old: 3600)), (2, .at(fix(40, 0.01), old: 0))])) == (fix(40, 0.01), 2))
        #expect(try #require(ends([(0, .at(fix(5), old: 600))])) == (nil, 12), "then nobody knows, and that's what it says")
    }
    @Test func aFewMinutesOldOnlyStandsInForANewerOne() throws {
        #expect(try #require(ends([(0, .at(fix(5), old: 300))])) == (fix(5), 3), "somebody who's sitting at home")
        #expect(try #require(ends([(0, .at(fix(5), old: 300)), (1, .at(fix(400, 0.01), old: 0))])) == (fix(400, 0.01), 3), "a rough one from now says more than a sharp one from before")
        #expect(try #require(ends([(0, .at(fix(5), old: 60))])) == (fix(5), 0), "a minute ago is as good as now")
    }
    @Test func theBestOfTheRoughOnesIsTaken() throws {
        #expect(try #require(ends([(0, .at(fix(900), old: 0)), (1, .at(fix(300, 0.01), old: 0)), (2, .at(fix(700, 0.02), old: 0))])) == (fix(300, 0.01), 3))
        #expect(try #require(ends([(0, .at(fix(4000), old: 0))])) == (nil, 12), "14 minutes on foot from somewhere in this city isn't worth saying")
    }
    /// The question is on the screen, and somebody is reading it. Once they've said yes, the phone has as long as ever.
    @Test func nobodyIsHurriedWhileIOSAsks() throws {
        #expect(try #require(ends([(0, .asking), (60, .at(fix(20), old: 0))])) == (fix(20), 60))
        #expect(try #require(ends([(0, .asking), (60, .at(fix(4000), old: 0))])).fix == nil)
        #expect(try abs(#require(ends([(0, .asking), (60, .at(fix(4000), old: 0))])).after - 72) < 0.1)
    }
    /// Whoever says "Allow Once" is asked again the next time the app is opened. From their yes on it's the phone that takes its time, also when it has nothing to say.
    @Test func onceItsAnsweredTheClockRuns() throws {
        #expect(try #require(ends([(0, .asking), (60, .answered)])).fix == nil)
        #expect(try abs(#require(ends([(0, .asking), (60, .answered)])).after - 72) < 0.1, "a yes, and then nothing: somebody deep in a building")
        #expect(try #require(ends([(0, .asking), (1, .answered)], last: fix(60))).fix == fix(60))
        #expect(try abs(#require(ends([(0, .asking), (1, .answered)], last: fix(60))).after - 4) < 0.1, "what it last said still holds, so a moment is all it gets")
        #expect(try #require(ends([(0, .asking), (60, .answered), (61, .at(fix(20), old: 0))])) == (fix(20), 61))
    }
    @Test func aNoIsANo() throws {
        #expect(try #require(ends([(0, .asking), (1, .refused)], last: fix(10))) == (nil, 1))
    }

    /// The real one, on a real clock. It doesn't hang up after its last word, just as iOS doesn't, and it says nothing more either.
    private func phone(_ news: Fix.News...) -> AsyncStream<Fix.News> { AsyncStream { out in for one in news { out.yield(one) } } }
    @Test(.timeLimit(.minutes(5))) func theClockRunsByItself() async {
        #expect(await Fix.best(of: phone(.at(fix(400), old: 0)), better: .seconds(0.1), time: .seconds(3600)) == fix(400))
        #expect(await Fix.best(of: phone(.asking, .at(fix(900), old: 0), .at(fix(30, 0.01), old: 0)), better: .seconds(3600), time: .seconds(3600)) == fix(30, 0.01))
        #expect(await Fix.best(of: phone(.asking, .refused), last: fix(10), better: .seconds(3600), time: .seconds(3600)) == nil)
    }
}
