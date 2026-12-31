import Foundation

// Somebody to see isn't something to find. Whatever didn't fit, these sentences are about the two of them.

extension Words {
    /// What stands above the lead when they asked for somebody.
    func about(_ who: String, _ miss: Miss) -> String {
        guard let own = ownLimits(miss) else { return besides(who, miss) }
        let wouldBe = wouldBe(miss, own)
        switch miss.inside {
        case .now, .next, .time(.now, false): return next(who, own.map(\.now))
        case .never: return say("With \(who) \(wouldBe). This is the next best time and place.")
        case .time: return say("With \(who) \(wouldBe). This is the next one.")
        case let miss: return besides(who, miss)
        }
    }
    /// Every way it can be not quite what they asked for.
    func besides(_ who: String, _ miss: Miss) -> String {
        switch miss {
        case .near(_, let most), .list(let most): say("Nowhere good to go with \(who) within \(most) minutes. This is close by.")
        case .other: say("Nowhere else to go with \(who) nearby. This is close by.")
        case .unlisted: say("This isn't on your list. It's close by, and you can go with \(who).")
        case .far(let most, false): say("Nowhere to go with \(who) within \(most) minutes. This is the closest.")
        case .far(let most, true): say("Nowhere else to go with \(who) within \(most) minutes. This is the closest.")
        case .unfit(let most): say("Nowhere within \(most) minutes fits you and \(who). This is the closest.")
        case .time(let half?, false) where half.isHalf: say("No good time to see \(who) \(inWords(half)). This is the closest time.")
        case .time(let half?, true) where half.isHalf: say("No other time to see \(who) \(inWords(half)). This is the closest time.")
        case .time(let when, false): say("No good time to see \(who) \(span(when)). This is the next one.")
        case .time(let when, true): say("No other time to see \(who) \(span(when)). This is the next one.")
        case .gap(let gap): say("No good time to see \(who) \(within(gap)). This is the closest time.")
        case .next(_, .tooEarly(let then)?), .now(.tooEarly(let then)): say("Before \(clock(then)) is early to go out with \(who), so this is the next good time.")
        case .next(_, .tooLate(let then)?), .now(.tooLate(let then)): say("After \(clock(then)) is late to go out with \(who), so this is the next good time.")
        case .now(let why), .next(_, let why?): next(who, [hurdle(why)].compactMap(\.self))
        case .next(_, nil): next(who, [])
        case .never(_, false): say("No good time to go there with \(who). You could go here instead.")
        case .never(_, true): say("No other time to go there with \(who). You could go here instead.")
        case .again(.tooFar): say("There's nowhere closer to go with \(who).")
        case .again(.badTime): say("There's no other time to see \(who).")
        case .again(.notInTheMood), .again(.gone): say("There's nowhere else to go with \(who).")
        case .unknown(let when): say("No forecast for \(when == .laterToday ? say("later") : inWords(when)). You could see \(who) now.")
        case .unsure: say("The map only answered part of it. You could go here with \(who).")
        case .shut(_, let when, _, let isOther): "\(say("There's nowhere open near you to go with \(who) \(when.map(inWords) ?? say("today and tomorrow")).")) \(isOther ? say("This is close by.") : say("This is the next good time."))"
        case .quiet(_, let when, _, let isOther): "\(say("Nothing's on near you to see with \(who) \(span(when)).")) \(isOther ? say("This is close by.") : say("This is the next one."))"
        case .plays(let why, _, _, _): [why.map { besides(who, $0) } ?? next(who, []), beyond(miss)].compactMap(\.self).joined(separator: " ")
        case .dark(let miss), .beforeSunrise(let miss), .late(_, let miss), .early(_, let miss), .seeing(_, let miss): besides(who, miss)
        case .warned(_, _, let miss): miss.map { besides(who, $0) } ?? next(who, [])
        }
    }
    /// What it says under NOTHING FITS.
    func nothingFits(_ who: String, _ s: Stall, now: Date) -> String {
        let span = span(s.ask?.when)
        switch s.nothingFits?.inside {
        case .shut(_, let when, let next, _)?: return [say("There's nowhere open near you to go with \(who) \(when.map(inWords) ?? say("today and tomorrow"))."), next.map { say("The first one opens \(self.when($0, now: now)).") }].compactMap(\.self).joined(separator: " ")
        case .quiet(_, let when, let next, _)?: return [say("Nothing's on near you to see with \(who) \(self.span(when))."), next.map { say("The next one starts \(self.when($0, now: now)).") }].compactMap(\.self).joined(separator: " ")
        default: break
        }
        guard let miss = s.nothingFits, let own = ownLimits(miss) else { return s.limits.afterDark ? say("There's no good time to see \(who) \(span).") : say("There's no good time to see \(who) \(span) that gets you home before dark.") }
        return s.ask?.isNow == true ? say("\(joined(own.map(\.now)).capitalizedFirst), so it's no time to see \(who) right now.") : say("With \(who) \(wouldBe(miss, own)), so there's no good time \(span).")
    }
    /// "Dumplings", and for somebody to see "See Maya".
    func heading(_ want: Want) -> String { want.kind == .person ? say("See \(want.words)") : want.words.capitalizedFirst }
    func heading(_ o: Outing) -> String { o.want.kind == .person ? heading(o.want) : o.words.capitalizedFirst }

    private func span(_ when: Ask.When?) -> String { when.map(inWords) ?? say("today or tomorrow") }
    private func next(_ who: String, _ why: [String]) -> String {
        why.isEmpty ? say("This is the next good time to see \(who).") : say("\(joined(why).capitalizedFirst), so this is the next good time to see \(who).")
    }
}
