import SweetWalkCore
import Foundation
import Testing

/// What's heard, and what moves along with it.
struct ChimeTests {
    private static let minutes = Array(1...120)

    /// Each tick belongs to a ray, and the second of the two taps to the last one.
    @Test(arguments: minutes) func aTickComesWithItsRay(_ minutes: Int) {
        let ticks = Chime.beats(minutes)
        #expect((1...Chime.mostTicks).contains(ticks.count) && ticks.count >= min(minutes, Chime.mostTicks / 2)); #expect(zip(ticks, ticks.dropFirst()).allSatisfy { $1 - $0 > 0.02 })
        #expect(ticks.allSatisfy { $0 >= Moment.going.lasts * Moment.turning - 1e-9 && $0 < Moment.going.lasts })
        let each = (minutes + Chime.mostTicks - 1) / Chime.mostTicks
        for (i, tick) in ticks.enumerated() { #expect(Moment.lit(minutes, at: Moment.lighting(at: (tick + 0.001) / Moment.going.lasts)) >= i * each + 1, "tick \(i) of \(minutes)") }
    }
    @Test func theTwoTapsEndIt() {
        let tick = [Int16](repeating: 100, count: 400), pair = [Int16](repeating: 1000, count: 9000), start = Int(((Moment.going.lasts - Chime.apart) * Double(Chime.rate)).rounded())
        for minutes in [0, 1, 18, 90] {
            let all = Chime.yes(minutes, tick: tick, pair: pair)
            #expect(all.count == start + pair.count); #expect(all[start...].allSatisfy { $0 >= 1000 }); #expect(minutes > 0 || all[..<start].allSatisfy { $0 == 0 })
        }
        // As loud as it gets, and not round to the other side.
        #expect(Chime.yes(120, tick: [Int16](repeating: .max, count: 9000), pair: [.max]).allSatisfy { $0 >= 0 })
    }
    @Test func aFileHoldsWhatWasPutIn() {
        let samples: [Int16] = [0, 1, -1, .max, .min, 300], file = Chime.file(samples)
        #expect(file.count == 44 + samples.count * 2 && file.prefix(4) == Data("RIFF".utf8)); #expect(Chime.samples(in: Data(file.dropFirst(44))) == samples)
        #expect(Chime.samples(in: Data()).isEmpty && Chime.samples(in: Data([1])).isEmpty)
    }
    /// They light up one by one, sooner and sooner, and none goes out again.
    @Test(arguments: [1, 2, 8, 25, 90]) func theMinutesCountUp(_ minutes: Int) {
        let lit = (0...1000).map { Moment.lit(minutes, at: Double($0) / 1000) }
        #expect(lit.first == 1 && lit.last == minutes && Set(lit).count == minutes); #expect(zip(lit, lit.dropFirst()).allSatisfy { $0 <= $1 })
        for i in 0...10 { let share = Double(i) / 10; #expect(abs(1 - pow(1 - Moment.reaches(share), 0.62) - share) < 1e-9) }
    }
}

struct FootstepsTests {
    @Test func aPlannedWalkIsNoReasonToGoWithout() {
        for phase: Stall.Phase in [.empty, .looking, .offer(outing()), .closed(.quiet), .going(outing())] { #expect(Footsteps.mayPlay(over: phase), "\(phase)") }
    }
    @Test func nobodyWaitsForThemOnAWalk() {
        for phase: Stall.Phase in [.walking(outing(), since: at(12, 30)), .paid(outing()), .asking] { #expect(!Footsteps.mayPlay(over: phase), "\(phase)") }
    }
    @Test func aGlanceAtSomethingElseIsNotComingBack() { #expect(!Footsteps.play(afterBeingAway: 59)); #expect(Footsteps.play(afterBeingAway: 60) && Footsteps.play(afterBeingAway: 86400)) }
}

struct BreathTests {
    @Test func eightAMinuteThreeTimes() {
        #expect(Breath.one == 7.5 && 60 / Breath.one == 8 && Breath.lasts == 22.5)
        let all = (0...2250).map { Breath.depth(after: Double($0) / 100) }
        #expect(all.allSatisfy { (0...1).contains($0) } && all.first == 0 && all.last == 0); #expect(Breath.depth(after: -1) == 0 && Breath.depth(after: 100) == 0)
        // It never jumps, not from one breath to the next either.
        #expect(zip(all, all.dropFirst()).allSatisfy { abs($0 - $1) < 0.01 })
        #expect(zip(zip(all, all.dropFirst()), all.dropFirst(2)).count { $0.1 > $0.0 && $0.1 >= $1 } == 3)
    }
    @Test func theRaysMoveOut() {
        for ray in Burst.round(18, size: 100) {
            #expect(ray.breathed(0, size: 100) == ray)
            let deep = ray.breathed(1, size: 100); #expect(deep.length > ray.length && deep.angle == ray.angle && hypot(deep.x - ray.x, deep.y - ray.y) < 3)
        }
    }
}

struct ShowTests {
    /// Whoever reads the minutes finds them the way they were.
    @Test(arguments: Show.allCases, [1, 2, 7, 18, 45, 90]) func itBeginsAndEndsAsTheRing(_ show: Show, _ minutes: Int) {
        let rays = Burst.round(minutes, size: 200)
        for seconds in [0, Show.lasts, Show.lasts + 5] {
            let all = show.strands(minutes, size: 200, wide: 300, high: 170, after: seconds); #expect(all.count == minutes)
            for (strand, ray) in zip(all, rays) { #expect(abs(strand.points[0].x + 100 - ray.x) < 1e-6 && abs(strand.points[0].y + 100 - ray.y) < 1e-6 && abs(strand.half.last! - ray.wide - ray.soft) < 1e-6) }
        }
        #expect(Show.number(after: 0) == 1 && Show.number(after: Show.lasts) == 1 && Show.number(after: 1.2) == 0 && Show.ring(after: 1.2) == 0)
    }
    /// It stays in its place on the card, with a ray for each minute all the while. What sways or leans may do that a little past its side, where the card still has room.
    @Test(arguments: Show.allCases, [1, 2, 3, 4, 5, 7, 12, 18, 24, 45, 90, 120]) func nothingLeavesItsPlace(_ show: Show, _ minutes: Int) {
        for (wide, high) in [(302.0, 170.0), (262, 124), (302, 70), (150, 170)] {
            for step in 0...50 {
                let all = show.strands(minutes, size: 60, wide: wide, high: high, after: Double(step) / 50 * Show.lasts); #expect(all.count == minutes)
                let isIn = all.allSatisfy { zip($0.points, $0.half).allSatisfy { point, half in half > 0 && half < 12 && abs(point.x) <= wide * 0.62 && abs(point.y) <= high * 0.56 } }
                #expect(isIn, "\(show), \(minutes) minutes, \(step), \(wide) by \(high)")
            }
        }
    }
    /// Nobody would see that it moves if it were the same thing all along.
    @Test(arguments: Show.allCases) func itMoves(_ show: Show) { #expect(show.strands(18, size: 170, wide: 302, high: 170, after: 0.8) != show.strands(18, size: 170, wide: 302, high: 170, after: 1.4)) }
    @Test func everythingThereIsHasOne() {
        #expect(Set(Kind.allCases.map(Show.of)) == Set(Show.allCases))
        #expect(Show.of(.park) == .grass && Show.of(.view) == .sun && Show.of(.bookshop) == .books && Show.of(.seeingSomeone) == .friends && Show.of(.somethingToEat) == .steam)
    }
}
