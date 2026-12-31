import Foundation
import Testing
@testable import SweetWalkCore

struct ReachTests {
    let minute = Reach.meters(in: 1)
    func picked(_ minutes: [Double], longest: Int = 25) -> [Double] { Reach.pick(minutes.map { $0 * minute }, longest: longest).map { minutes[$0] } }

    /// Downtown there are three taco places round the corner. Offering those would make the walk pointless.
    @Test func theNearestPlacesAreNotTheBestOffer() {
        #expect(picked([1, 2, 3, 8, 11, 16, 22, 40]) == [11, 16, 8], "a real walk, one farther out, and one just short of it")
        #expect(picked([22, 3, 16, 1, 40, 11, 8, 2]) == [11, 16, 8], "whatever order they come in")
    }
    @Test func whereLittleIsThatFarItTakesTheNextBest() {
        #expect(picked([1, 2, 3, 4]) == [4, 3, 2]); #expect(picked([2, 14]) == [14, 2]); #expect(picked([12, 13, 14, 15]) == [12, 14, 13]); #expect(picked([5]) == [5]); #expect(picked([]) == [])
    }
    @Test func nothingBeyondTheLimit() {
        #expect(picked([11, 18, 24.9, 25.1, 60], longest: 25) == [11, 18, 24.9]); #expect(picked([4, 8, 9, 11], longest: 10) == [9, 8, 4]); #expect(picked([30], longest: 25) == [])
    }
    /// Asked for a library, a map answers with the main one first. Picked by distance alone, nobody ever asked how far that is.
    @Test func whatTheMapNamesFirstIsAskedAboutInTime() {
        func first(_ minutes: [Double], _ pay: Pay = .foot) -> [Double] { Reach.pick(minutes.map { $0 * minute }, longest: 25, paying: pay, inMapsOrder: true).prefix(2).map { minutes[$0.index] } }
        #expect(first([12, 11, 13, 14, 15]) == [12, 13], "in place of the nearest walk"); #expect(first([19, 11, 13, 14, 15]) == [11, 19], "in place of the one farther out")
        #expect(first([6, 11, 13, 14, 8]) == [11, 6], "short of a walk, right after a real one"); #expect(first([4, 5, 6]) == [4, 6], "where there's no walk at all, before the rest")
        #expect(first([40, 14, 11, 12, 13]) == [11, 14], "too far away, it's the next one's turn"); #expect(first([1, 14, 11, 12, 13]) == [11, 14], "and so it is with one next door")
        for pay in [Pay.foot, .either] { #expect(first([19, 11, 13, 14, 15], pay).contains(19)) }
        #expect(Reach.pick([12, 11, 13, 14, 15].map { $0 * minute }, longest: 25, paying: .foot, inMapsOrder: true).count == 3, "and it's no more questions than before")
    }
    /// A run goes along the same streets, at a pace that leaves breath to talk, so it gets about twice as far.
    @Test func aRunGetsFartherThanAWalkAndNotAsFarAsARide() {
        let far = Way.allCases.map { Reach.meters(in: 20, $0) }; #expect(Way.allCases == [.foot, .run, .bike] && far == far.sorted() && far[1] / far[0] > 1.9 && far[1] / far[0] < 2.2)
        let places = [10.0, 25, 45].map { $0 * minute }; #expect(Reach.pick(places, longest: 25, paying: .foot).map(\.index) == [0]); #expect(Set(Reach.pick(places, longest: 25, paying: .run).map(\.index)) == [0, 1, 2])
        #expect(Reach.pick(places, longest: 25, paying: .run).allSatisfy { $0.way == .run } && Reach.ways(to: 60 * minute, paying: .run) == [.run] && Reach.ways(to: 60 * minute, paying: .foot).isEmpty && Pay.either.ways == [.foot, .bike])
    }
    @Test func theFirstSignsAskForARealWalk() {
        let options = [6, 14, 24].map { Outing(want: dumplings, spot: spot("Place \($0)", $0), leave: at(12), hour: clear().hours[12]) }
        var real = 0
        for seed in 0..<600 as Range<UInt64> { var r = SplitMix(seed); real += Planner.choose(from: options, taste: Taste(), been: [], last: nil, calendar: cal, using: &r)!.minutes == 14 ? 1 : 0 }
        #expect(real > 280, "\(real) of 600")
    }
}

/// After a no the app says what the next sign will be like. These hold it to that, every time and not just usually.
struct NextTimeTests {
    func next(after reason: Taste.Reason, _ options: [(minutes: Int, hour: Int)], seed: UInt64) -> Outing {
        var s = offered(), r = SplitMix(seed)   // 14 minutes at 12:30
        s.add(bread); s.no(reason, now: at(9), calendar: cal); s.look(now: at(9), calendar: cal)
        s.found(.success(options.flatMap { o in [dumplings, bread].map { Outing(want: $0, spot: spot("Place \(o.minutes)", o.minutes), leave: at(o.hour), hour: clear().hours[o.hour]) } }), now: at(9), calendar: cal, using: &r)
        guard case .offer(let o) = s.phase else { fatalError("no offer") }
        return o
    }
    @Test func somethingCloserIsCloser() {
        for seed in 0..<200 as Range<UInt64> {
            #expect(next(after: .tooFar, [(6, 12), (12, 12), (14, 12), (24, 12)], seed: seed).minutes < 14)
            #expect(next(after: .tooFar, [(14, 12), (24, 12)], seed: seed).minutes == 14, "nothing is closer, so the closest there is")
        }
    }
    @Test func aDifferentTimeIsDifferent() {
        for seed in 0..<200 as Range<UInt64> {
            #expect(next(after: .badTime, [(14, 9), (14, 12), (14, 13), (14, 16)], seed: seed).leave != at(12) && next(after: .badTime, [(14, 9), (14, 12), (14, 13), (14, 16)], seed: seed).leave != at(13))
            #expect(next(after: .badTime, [(14, 12)], seed: seed).leave == at(12), "there's only one time")
        }
    }
    @Test func somethingElseIsSomethingElse() { for seed in 0..<200 as Range<UInt64> { #expect(next(after: .notInTheMood, [(14, 12), (6, 9)], seed: seed).want == bread) } }
    @Test func aPromiseIsKeptOnce() {
        var s = offered(), r = SplitMix(1); let far = [Outing(want: dumplings, spot: spot("Far", 24), leave: at(12), hour: clear().hours[12])]
        s.no(.tooFar, now: at(9), calendar: cal); #expect(s.owed != nil)
        s.look(now: at(9), calendar: cal); s.found(.failure(.init(why: .time)), now: at(9), calendar: cal, using: &r); #expect(s.owed != nil, "no sign yet, so it's still owed")
        s.look(now: at(9), calendar: cal); s.found(.success(far), now: at(9), calendar: cal, using: &r); #expect(s.owed == nil)
        s.no(.tooFar, now: at(9), calendar: cal); s.forgetEverything(); #expect(s.owed == nil, "erased with the rest")
    }
}
