import SweetWalkCore
import Foundation
import Testing

/// The three moments where color goes all out. What's drawn goes by these numbers.
struct CheerTests {
    private static let shares = (0...200).map { Double($0) / 200 }

    /// Color grows once and goes once. Nothing on the way turns back, so nothing can flash.
    @Test(arguments: [Cheer.filled, Cheer.shrunk, Cheer.grown, Cheer.settled]) func nothingTurnsBack(_ how: @Sendable (Double) -> Double) {
        let all = Self.shares.map(how)
        #expect(all.first == 0 && abs(all.last! - 1) < 1e-9); #expect(zip(all, all.dropFirst()).allSatisfy { $0 <= $1 })
    }
    /// The screen is full before the color starts to go, and a new label's rays are all out before they turn plum.
    @Test func oneThingAtATime() {
        #expect(Self.shares.allSatisfy { Cheer.shrunk($0) == 0 || Cheer.filled($0) == 1 }); #expect(Self.shares.allSatisfy { Cheer.settled($0) == 0 || Cheer.grown($0) == 1 })
    }
    @Test(arguments: 1...7) func theWeekLightsUpDayByDayAndThenTheNumber(_ days: Int) {
        let lit = Self.shares.map { Cheer.lit($0, of: days) }
        #expect(lit.first == 0 && lit.last == days); #expect(zip(lit, lit.dropFirst()).allSatisfy { $1 - $0 == 0 || $1 - $0 == 1 }); #expect(Self.shares.allSatisfy { !Cheer.counts($0) || Cheer.lit($0, of: days) == days })
        #expect(Cheer.burst(0.5).grown == 0 && Cheer.burst(1).left == 0)
    }
    /// They run off every edge of the screen, from an iPhone to the largest iPad, and never touch what's in the middle. All five colors get as many.
    @Test func raysGoAllTheWayRound() {
        let rays = Burst.around(20, size: 0, wide: 300, high: 200, reach: 1500, grown: 1)
        // Their round ends count: those start on the oval, and end as far out as asked.
        #expect(rays.count == 20 && rays.allSatisfy { abs($0.length + $0.wide + hypot($0.x, $0.y) - 1500) < 1e-6 })
        #expect(rays.allSatisfy { let x = ($0.x - sin($0.angle) * $0.narrow) / 150, y = ($0.y + cos($0.angle) * $0.narrow) / 100; return abs(x * x + y * y - 1) < 1e-6 })
        #expect(rays.allSatisfy { $0.narrow < $0.wide }); #expect(Burst.around(20, size: 0, wide: 300, high: 200, reach: 1500, grown: 0).isEmpty)
        // With a floor none of them comes out again under it, and those that go up or sideways are as long as before.
        let held = Burst.around(20, size: 0, wide: 300, high: 200, reach: 1500, grown: 1, floor: 420)
        #expect(held.allSatisfy { $0.y - cos($0.angle) * $0.length + $0.wide <= 420.5 || -cos($0.angle) < 0.2 }); #expect(zip(held, rays).allSatisfy { cos($1.angle) < 0 || abs($0.length - $1.length) < 1e-6 })
        // Long and short in turn on the way out.
        let half = Burst.around(20, size: 0, wide: 200, high: 200, reach: 1500, grown: 0.5); #expect(half[0].length > half[1].length && half[1].length > 0)
    }
    /// Once a day, and again the next.
    @Test func theWeekLightsUpOnceADay() {
        var s = Stall(now: at(9), secret: 1)
        let first = s.lightsTheWeek(now: at(9), calendar: cal), later = s.lightsTheWeek(now: at(20), calendar: cal), next = s.lightsTheWeek(now: at(8, day: 14), calendar: cal)
        #expect(first && !later && next)
    }
}
