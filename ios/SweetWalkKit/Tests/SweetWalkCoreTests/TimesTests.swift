import Foundation
import Testing
@testable import SweetWalkCore

/// The times to pick from when the weather is in the way of a plan, and what's said about the rain.
struct TimesTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))

    private func turned(_ rain: @escaping (Date) -> Bool) -> Stall {
        var s = somebody(), r = SplitMix(2); let dumplings = s.wants[0]; s.look(for: .want(dumplings), now: at(9), calendar: cal)
        var o = Outing(want: dumplings, spot: spot(site: "https://luckyfold.example"), leave: at(12, 30), hour: clear().hours[12]).toAnOpenDoor; o.outlook = .init(asked: at(9), mayOrder: true)
        s.putUp(o, now: at(9)); s.yes(now: at(9), calendar: cal)
        s.check(clear(from: at(0), hours: 156) { $0.rainPct = rain($0.start) ? 80 : 0 }, asked: at(11), busy: [], at: home, now: at(11), calendar: cal, using: &r); return s
    }
    /// Only dry times on the same day at the same place, in order, and one of them moves the plan at once.
    @Test func theOtherTimesAreAllGoodOnes() throws {
        var s = turned { $0 >= at(12) && $0 < at(15) }; let plan = try #require(s.plan), all = s.laterTimes(now: at(11))
        #expect(all.count > 1 && all.count <= 6 && all == all.sorted { $0.leave < $1.leave } && all.allSatisfy { cal.isDate($0.leave, inSameDayAs: plan.leave) && $0.spot.key == plan.spot.key && ($0.home <= at(12) || $0.leave >= at(15)) }, "\(all.map(\.leave))")
        #expect(s.laterTimes(now: at(23)).isEmpty); s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(s.laterTimes(now: at(11)) == all)
        let last = try #require(all.last); s.take(last, now: at(11)); #expect(s.plan?.id == plan.id && s.plan?.leave == last.leave && !s.hasTurned)
    }
    /// It says when the rain begins and when it's over, as far as anybody knows.
    @Test func theRainHasABeginningAndAnEnd() {
        #expect(words.turned(turned { $0 >= at(12) && $0 < at(15) }, now: at(11))?.text == "Rain is likely when you'd leave. It's dry again at 3:00.")
        #expect(words.turned(turned { $0 >= at(13) && $0 < at(15) }, now: at(11))?.text.hasPrefix("It starts around 1") != false)
        #expect(words.turned(turned { $0 >= at(12) }, now: at(11))?.text == "Rain is likely when you'd leave.", "not dry again today")
    }
}
