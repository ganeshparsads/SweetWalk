import Foundation

/// One of the times to pick from, and what it would mean here and today.
public struct Choice: Equatable, Identifiable, Sendable {
    public var when: Ask.When
    /// Later today and tomorrow are the same ones wherever their slider is, so a finger that's on it keeps it.
    public var id: Ask.When { when.isTomorrow ? .tomorrow : when == .now ? .now : .laterToday }
    /// From when to when they could set off. Nil for right now, and for a day nobody knows anything about.
    public var leave: ClosedRange<Date>?
    /// The same between their appointments, one after another, when those leave less of it than there'd be.
    public var gaps: [ClosedRange<Date>] = []
    /// What picking it says yes to, and it's written on it. They'd be home after dark whenever they set off then, and that isn't how they usually go. Or their calendar has no room for it.
    public var lift: Lift?
    /// For right now: what they have on.
    public var busy: Miss.Hurdle?
    /// For later today and for tomorrow: from when to when the earliest they'd leave can be moved, in minutes since midnight. Nil where there's only one time for it.
    public var earliest: ClosedRange<Int>?
    /// Their calendar has no room for it. It can be picked all the same, because their word is over that.
    public var isFull: Bool { lift?.calendar == true }
    /// Whether that's what they've picked. The clock goes on while they read, so by now today's can begin later than the time they've said.
    public func isPicked(by when: Ask.When?) -> Bool { self.when == when || id == .laterToday && when?.isTomorrow == false && when?.earliest != nil }
}

/// The earliest they'd leave on each of the two days that have a slider, in minutes since midnight, and which of the two is open. Nil is where that day begins for them, or its first gap.
public struct Earliest: Equatable, Sendable {
    public var today: Int?, tomorrow: Int?
    /// Only one is open at a time: `Choice.id`, or nil for neither.
    public var open: Ask.When?
    public init() {}
    /// The slider of that day is on another time.
    public mutating func moves(_ when: Ask.When, to first: Int) { if when.isTomorrow { tomorrow = first } else { today = first } }
    /// What they've gone looking with. Back finds it the way it was.
    public mutating func takes(_ when: Ask.When) {
        switch when {
        case .laterToday, .tonight: open = .laterToday
        case .todayFrom(let first): open = .laterToday; today = first
        case .tomorrowFrom(let first): open = .tomorrow; tomorrow = first
        case .tomorrow, .tomorrowMorning, .tomorrowAfternoon: open = .tomorrow
        case .now, .soon: open = nil
        }
    }
}

extension Stall {
    /// The answers to "When?", the soonest first: right now, later today, and tomorrow. Nowhere else says which.
    /// Right now and tomorrow are always there, because that's their word over the clock. Later today is only there while a short walk still gets them home by their hours.
    /// Later today and tomorrow come with the earliest they'd leave. That's `today` and `earliest` for whoever has said one, and until then where that day begins for them, or the first gap in it. It goes as far as the last short walk that gets them home by their hours, also after dark, and says when it is.
    /// `place` is about where they are, for the light there. Until the phone knows that, nothing is said about the dark, and picking one says yes to nothing.
    /// `busy` is when they have something on, as far as they've let the app see that. The walks they've planned are too, and those it knows by itself.
    public func choices(at place: Dot? = nil, busy theirs: [DateInterval] = [], from earliest: Int? = nil, today: Int? = nil, now: Date, calendar: Calendar) -> [Choice] {
        let busy = theirs + outFor(), dark = Lift(dark: true)
        func around(_ lift: Lift, _ busy: [DateInterval]) -> Planner.Around { self.around(at: place, busy: busy, lift: lift, now: now, calendar: calendar) }
        /// One of the two days with a slider. `from` says what they pick with that time on it. Whether they've moved it makes no difference: it's written there, so nothing goes up that leaves sooner.
        func day(_ day: Planner.Slot, _ said: Int?, _ from: (Int) -> Ask.When) -> Choice? {
            let begins = [Lift(), dark].lazy.compactMap { Planner.windows(day, around($0, busy)).first }.first ?? [Lift(), dark].lazy.compactMap { Planner.window(day, around($0, [])) }.first
            guard let first = begins.map({ calendar.minutes(of: $0.lowerBound) }), let latest = Planner.latest(day, around(dark, [])).map(calendar.minutes) else { return nil }
            let all = first...max(first, latest), then = min(max(said ?? first, first), all.upperBound); guard var it = choice(from(then), around, busy) else { return nil }
            it.earliest = all.lowerBound < all.upperBound ? all : nil; return it
        }
        // Even the shortest walk takes this long.
        let next = busy.missed(from: now, to: now + Planner.closest).first, hurdle = next.map { $0.start > now ? Miss.Hurdle.busy($0.start) : .busyUntil(busy.free(from: now)) }
        let later = day(Planner.meant(.laterToday)[0], today) { .todayFrom($0) }, tomorrow = day(Planner.meant(.tomorrowFrom(0))[0], earliest) { .tomorrowFrom($0) }
        return [Choice(when: .now, lift: hurdle == nil ? nil : Lift(calendar: true), busy: hurdle), later, tomorrow ?? Choice(when: .tomorrow)].compactMap(\.self)
    }
    /// What's left of today after this minute, which is called tonight from three on. Nil once not even a short walk gets them home by their hours.
    /// It isn't what "When?" asks, which has a slider for it. "Another time" goes on to it, and a gap of today is in it.
    public func restOfToday(at place: Dot? = nil, busy: [DateInterval] = [], now: Date, calendar: Calendar) -> Choice? {
        choice(calendar.component(.hour, from: now) < 15 ? .laterToday : .tonight, { around(at: place, busy: $1, lift: $0, now: now, calendar: calendar) }, busy + outFor())
    }
    /// What picking one of these times would mean. Nil when there's no time for a walk in it, whatever they have on.
    private func choice(_ when: Ask.When, _ around: (Lift, [DateInterval]) -> Planner.Around, _ busy: [DateInterval]) -> Choice? {
        let slot = Planner.meant(when)[0], dark = Lift(dark: true)
        // In the light and between their appointments, then between those after dark.
        for lift in [Lift(), dark] {
            let gaps = Planner.windows(slot, around(lift, busy)); guard let first = gaps.first, let last = gaps.last, let all = Planner.window(slot, around(lift, [])) else { continue }
            // What only makes the day begin later is said the way that always is.
            let isWhole = gaps.count == 1 && last.upperBound == all.upperBound
            return Choice(when: when, leave: first.lowerBound...last.upperBound, gaps: isWhole ? [] : gaps, lift: lift == dark ? dark : nil)
        }
        // And with no room at all, as if they had nothing on.
        for lift in [Lift(), dark] { if let all = Planner.window(slot, around(lift, [])) { return Choice(when: when, leave: all, lift: lift.with(Lift(calendar: true))) } }
        return nil
    }
    /// The same question from the first time there is tomorrow, for whoever has said one later than that. Nothing before their time goes up by itself, so it takes a tap.
    public func earlier(at place: Dot? = nil, busy: [DateInterval] = [], now: Date, calendar: Calendar) -> Ask? {
        guard let ask, case .tomorrowFrom(let said)? = ask.when, let first = choices(at: place, busy: busy, now: now, calendar: calendar).last?.earliest?.lowerBound, first < said else { return nil }
        return ask.what.at(.tomorrowFrom(first))
    }
}

// MARK: - In words

extension Words {
    /// What stands on it. The earliest they'd leave stands under that by itself.
    public func name(_ when: Ask.When) -> String { switch when { case .now: say("Right now"); case .laterToday: say("Later today"); case .tonight: say("Tonight"); case .tomorrow, .tomorrowFrom: say("Tomorrow"); case .tomorrowMorning: say("Tomorrow morning"); case .tomorrowAfternoon: say("Tomorrow afternoon"); case .soon, .todayFrom: inWords(when).capitalizedFirst } }
    /// The same in the middle of a sentence: "tomorrow from 9:00". It's only here, so nobody can leave out the time they've said.
    public func inWords(_ when: Ask.When) -> String {
        switch when { case .now: say("right now"); case .laterToday: say("later today"); case .tonight: say("tonight"); case .tomorrow: say("tomorrow"); case .tomorrowMorning: say("tomorrow morning"); case .tomorrowAfternoon: say("tomorrow afternoon"); case .soon: say("in the next two hours")
        case .tomorrowFrom(let first): from(first) { say("tomorrow from \($0)") } one: { say("tomorrow from one \($0)") }
        case .todayFrom(let first): from(first) { say("today from \($0)") } one: { say("today from one \($0)") } }
    }
    /// Spanish says "desde la 1:00" and "desde las 2:00".
    private func from(_ minutes: Int, _ any: (String) -> String, one: (String) -> String) -> String { let then = moment(minutes); return isOne(then) && Tongue.current == .spanish ? one(time(then)) : any(time(then)) }
    /// "9:00 AM at the earliest", or "9:00" where hours go up to 24. The number is the larger part of it.
    public func earliest(_ minutes: Int) -> (time: String, means: String) { (hour(minutes), say("at the earliest")) }
    /// What brings up something before the time they've said, when nothing fits after it.
    public var earlier: String { say("Earlier tomorrow") }
    /// What a choice means: from when to when they'd set off, and under that what it's like out then, as far as anybody has said. That last line has its place on the board before anybody knows it.
    public struct Meaning: Equatable, Sendable {
        public var name, leave: String, sky: String?
        /// What the weather service warns of at that time, and until when. It comes before anything else about it.
        public var warning: String?
        /// "Tonight. Leave between 5 and 7:30. Rain from 6."
        public var spoken: String { spoken(from: nil) }
        /// "Tomorrow. 9 AM at the earliest. Coastal flood warning until 12 PM. Leave between 9 and 7:30."
        fileprivate func spoken(from first: String?) -> String { [name, first, warning, leave, sky].compactMap(\.self).filter { !$0.isEmpty }.map { say("\($0).") }.joined(separator: " ") }
    }
    /// The same for whichever has a slider, with the earliest they'd leave.
    public func spoken(_ means: Meaning, from first: Int) -> String { let says = earliest(first); return means.spoken(from: "\(says.time) \(says.means)") }
    /// `longest` is the minutes the longest walk they may get takes to get there.
    public func meaning(_ choice: Choice, _ sky: Sky?, _ comfort: Comfort, longest: Int, now: Date) -> Meaning {
        let known = [choice.lift?.dark == true ? say("After dark") : nil, sky.flatMap { out(choice, $0, comfort, longest, now) }].compactMap(\.self)
        return Meaning(name: name(choice.id), leave: leave(choice), sky: known.count == 2 ? say("\(known[0]). \(known[1])") : known.first, warning: sky.flatMap { warning(choice, $0, longest, now) })
    }
    /// From when to when they'd be out for each stretch they could set off in. Whoever leaves right now can't wait for a better hour, so that one lasts until they're home from the longest walk they may get. Nil for a day nobody knows anything about.
    private func outings(_ choice: Choice, _ longest: Int, _ now: Date) -> [Range<Date>]? {
        guard choice.when != .now else { return [now..<now + Double(longest) * 120 + Outing.stay] }
        guard let leave = choice.leave else { return nil }
        return (choice.gaps.isEmpty ? [leave] : choice.gaps).map { $0.lowerBound..<max($0.lowerBound + Planner.shortest, $0.upperBound + Planner.closest) }
    }
    /// The gravest that the service warns of while they could be out, whatever they've said "Go anyway" to. While they're busy it can warn of what it likes.
    private func warning(_ choice: Choice, _ sky: Sky, _ longest: Int, _ now: Date) -> String? {
        guard let outings = outings(choice, longest, now), let first = outings.first else { return nil }
        return Sky.Reason.once(outings.flatMap { sky.warnings(from: $0.lowerBound, to: $0.upperBound) }.map(Sky.Reason.warning)).first.flatMap { if case .warning(let alert) = $0 { warns(of: alert, from: first.lowerBound, now: now) } else { nil } }
    }
    private func leave(_ choice: Choice) -> String {
        if let busy = choice.busy.flatMap(hurdle) { return busy.capitalizedFirst }
        if choice.when == .now { return say("Leave in a minute") }
        guard let leave = choice.leave else { return "" }
        if choice.isFull { return say("No gap in your calendar") }
        if choice.gaps.count > 1 { return between(choice.gaps) }
        return self.leave(between: leave)
    }
    func leave(between leave: ClosedRange<Date>) -> String { leave.lowerBound == leave.upperBound ? say("Leave at \(clock(leave.lowerBound))") : say("Leave between \(clock(leave.lowerBound)) and \(clock(leave.upperBound))") }
    /// "Leave between 12 and 12:30, or between 5 and 7:30". With more than two of them it says that there are more, because nobody reads a timetable.
    private func between(_ gaps: [ClosedRange<Date>]) -> String {
        let all = gaps.prefix(2).map(within)
        return gaps.count > 2 ? say("Leave \(all[0]), \(all[1]) or later") : say("Leave \(all[0]), or \(all[1])")
    }
    /// "between 5 and 7:30", or "at 5".
    func within(_ gap: ClosedRange<Date>) -> String { gap.lowerBound == gap.upperBound ? at(gap.lowerBound) : say("between \(clock(gap.lowerBound)) and \(clock(gap.upperBound))") }
    /// Whether hours go up to 24 here, the way the phone is set. Then nobody needs to be told that eight is in the morning.
    var is24: Bool { [.zeroToTwentyThree, .oneToTwentyFour].contains(locale.hourCycle) }
    /// "5" and "7:30", or "17:00" where hours go up to 24. Spanish wants its article: "las 5", and "la 1:30".
    func clock(_ date: Date) -> String { Tongue.current == .spanish ? (isOne(date) ? "la " : "las ") + mark(date) : mark(date) }
    /// The same by itself, the way it stands beside a day.
    public func mark(_ date: Date) -> String { let all = time(date); return !is24 && all.hasSuffix(":00") ? String(all.dropLast(3)) : all }
    /// What it's like out, from when they could set off until they'd be home from the last one. Nothing about a time the forecast doesn't reach. What the service warns of is said before this.
    private func out(_ choice: Choice, _ sky: Sky, _ comfort: Comfort, _ longest: Int, _ now: Date) -> String? {
        let walk = choice.when == .now ? Double(longest) * 120 + Outing.stay : Planner.shortest
        let from = choice.leave?.lowerBound ?? now, last = choice.leave?.upperBound ?? now, gaps = choice.gaps.isEmpty ? [from...last] : choice.gaps
        // While they're busy it can rain as it likes.
        guard let outings = outings(choice, longest, now) else { return nil }
        let hours = sky.hours.filter { hour in outings.contains { hour.start < $0.upperBound && hour.end > $0.lowerBound } }
        guard let start = hours.first, start.start <= from, hours.last!.end > last else { return nil }
        // One of the limits that's there all the time is what they'd hear about it afterwards.
        let times = gaps.flatMap { stride(from: $0.lowerBound, through: $0.upperBound, by: 1800) }.map { sky.judge(from: $0, to: $0 + walk, comfort: comfort)?.reasons.filter { !$0.isWarning } ?? [] }
        if let reason = times.first?.first, !reason.isRain, times.allSatisfy({ all in all.contains { $0.isSame(as: reason) } }) { return say(kept: reason.words) }
        let isWet = hours.map { ($0.rainPct ?? 0) > Sky.limits.maxRainPct }
        if isWet[0], let dry = isWet.firstIndex(of: false) { return say("Rain until \(clock(hours[dry].start))") }
        if !isWet[0], let wet = isWet.firstIndex(of: true) { return say("Rain from \(clock(hours[wet].start))") }
        let temps = hours.compactMap(\.tempF); guard let warmest = temps.max(), let first = start.tempF ?? temps.first else { return isWet[0] ? say("Rain") : nil }
        // Over a whole day it's as warm as it gets.
        let isLong = last.timeIntervalSince(from) > 4 * 3600, warm = isLong ? say("up to \(degrees.write(warmest))") : degrees.write(first)
        guard !hours.contains(where: { $0.rainPct == nil }) else { return warm.capitalizedFirst }
        return isWet[0] ? say("Rain, \(warm)") : hours.contains { ($0.rainPct ?? 0) > Self.dry } ? say("Mostly dry, \(warm)") : say("Dry, \(warm)")
    }
}
