import Foundation

/// The next walk, worked out at the end of a day, or while nobody's looking. It comes from the same look as any suggestion, and it's nothing at all until they say so.
public struct Next: Codable, Equatable, Sendable {
    public var outing: Outing
    /// What else there was that day, for "Show me others".
    public var others: [Outing]
}

/// What a look for the days ahead came back with, before anybody has picked.
public struct NextLook: Sendable {
    public var answer: Look.Answer, sky: Sky?, asked: Date?, closed: [String: PlaceCard]; var random: SplitMix
    /// What's good on each of the coming days, today first. Only for whoever has their walks planned, and only with a forecast.
    var days: [[Outing]]?
}

extension Stall {
    /// The same look as any other, for the walk after this one. It's one question to the map for each thing, none for what would do instead, and one to the helper.
    /// `free` is when they have something on, if they've let the app see that, and then it can still be about today. Whether the app is open makes no difference: the draw is the day's.
    /// Only a test has longer than `time`.
    public func lookAhead(from here: Dot, known: (sky: Sky, asked: Date)? = nil, free busy: [DateInterval]?, _ scout: some Scout, cards: Cards = Cards(), within time: Duration? = nil, now: Date, calendar: Calendar) async -> NextLook {
        var random = draw(on: now, calendar: calendar); let isPlanned = isPlannedFor(now: now)
        var look = Look(isPlanned ? planningAhead : busy == nil ? lookingAhead : lookingAhead(now: now, calendar: calendar), at: here, known: known, cards: cards, asks: Allowance(1), now: now, calendar: calendar, using: &random)
        look.saved = []   // the way to those would be a question more
        if let time { look.time = time; look.thinks = time; look.glance = time; look.patience = time }
        let answer = await look.run(scout) { false }
        return NextLook(answer: answer, sky: look.sky, asked: look.asked, closed: look.closed, random: random, days: isPlanned ? look.days(free: busy ?? []) : nil)
    }
    public func next(from look: NextLook, free busy: [DateInterval]?, now: Date, calendar: Calendar) -> Next? { var random = look.random; return next(from: look.answer, free: busy, now: now, calendar: calendar, using: &random) }
    /// The best of what a look for the days ahead came back with: on the first good day, close to the hour their habit usually starts, and first of all something a goal still needs this week.
    /// Nil when there's nothing good, or when nobody knows the weather. A day that isn't promised any weather is no promise either.
    /// `free` is for a look that can still come to today, with what they have on: then there has to be a moment to say so before they'd leave.
    public func next(from answer: Look.Answer, free busy: [DateInterval]? = nil, now: Date, calendar: Calendar, using random: inout some RandomNumberGenerator) -> Next? {
        let found = switch answer { case .up(let some, _): some; case .stay(_, _, let after, _, _): after; default: [Outing]() }
        // Today is what a look comes back to when there's nothing after it, or when nobody knows the weather.
        // Nor is anybody told when to leave for something that only has a day, or for a movie theater that nobody knows the times of.
        let ahead = found.filter { $0.showing?.isAllDay != true && !$0.hasNoTimes(calendar) }.filter { o in !calendar.isDate(o.leave, inSameDayAs: now) || o.hour != nil && busy.map { moment(before: o.leave, busy: $0, now: now, calendar: calendar) != nil } ?? false }
        guard let first = ahead.map(\.leave).min() else { return nil }
        // What was found for that day before stays what it is, as long as it's still good. It keeps its name, too, so a yes to it is a yes to this.
        let was = busy == nil ? nil : unasked?.found?.next?.outing, still = was.flatMap { was in ahead.first { Self.name($0) == Self.name(was) && $0.leave == was.leave && calendar.isDate($0.leave, inSameDayAs: first) } }.map { o in var o = o; o.id = was!.id; o.isCoached = was!.isCoached; return o }
        let day = ahead.filter { calendar.isDate($0.leave, inSameDayAs: first) }, mine = day.filter { o in wants.contains { $0.id == o.want.id } }
        let (options, last) = daily.promised(mine.isEmpty ? day : mine, calendar)
        return choice(from: options, beside: options, still: still, besides: last, coachedAt: now, orAtNoon: busy != nil, calendar, using: &random)
    }
    /// One of what's good on a day, close to the hour their habit usually starts, and what else there is beside it. `last` is what the walk before it is for, so it's something else if there is any. `beside` is what the others may come from. The coach has a say `coachedAt` that time, and none in what's planned: that goes by what they like alone.
    func choice(from lead: [Outing], beside all: [Outing], still: Outing? = nil, besides last: UUID?, coachedAt now: Date? = nil, orAtNoon: Bool, _ calendar: Calendar, using random: inout some RandomNumberGenerator) -> Next? {
        guard let first = lead.map(\.leave).min() else { return nil }
        let timely = Planner.fresh(atTheHour(lead, calendar, orAtNoon: orAtNoon), last: last)
        // The one that's closest to done comes first. A goal never beats a limit, because what's past one isn't here.
        let left = goals.map { (goal: $0, left: target(for: $0) - progress(on: $0, now: first, calendar: calendar)) }.filter { $0.left > 0 }.sorted { $0.left < $1.left }.map(\.goal)
        // What they've only just picked was promised first.
        let new = timely.filter { picked.kinds.contains($0.want.id) }, open = new.isEmpty ? timely : new
        let toward = left.lazy.map { goal in open.filter { self.counts($0, toward: goal, calendar) } }.first { !$0.isEmpty } ?? open
        func best(_ some: [Outing]) -> Outing? { choose(from: some, habits: habits, calendar, using: &random) }
        // The coach has a say here too. What was found before it spoke only stays if it would do for the coach, also when that came from the coach: it may have something else in mind today.
        let coach = now.flatMap { coached(timely, now: $0, calendar: calendar) }, kept = still.flatMap { o in coach == nil || coach!.contains { Self.name($0) == Self.name(o) && $0.leave == o.leave } ? o : nil }
        guard var pick = kept ?? best(coach ?? toward) else { return nil }
        if coach?.contains(where: { Self.name($0) == Self.name(pick) && $0.leave == pick.leave }) == true { pick.isCoached = true }
        let rest = lead.count == all.count ? timely : Planner.fresh(atTheHour(all, calendar, orAtNoon: orAtNoon), last: last)
        let others = Planner.others(besides: pick, from: rest, ask: lookingAhead.ask!, goals: left, been: been, calendar, next: best)
        pick.miss = nil   // it isn't instead of anything they asked for
        return Next(outing: pick, others: others)
    }
    /// For each place the time that suits the habit best.
    private func atTheHour(_ options: [Outing], _ calendar: Calendar, orAtNoon: Bool) -> [Outing] {
        Dictionary(grouping: options) { "\($0.want.id) \($0.spot.key) \($0.company ?? "")" }.sorted { $0.key < $1.key }.flatMap { _, times in
            guard !usualHours(for: times[0].want).isEmpty || orAtNoon else { return times }
            let far = times.map { far($0.leave, for: times[0].want, orAtNoon: orAtNoon, calendar) }, least = far.min()
            return zip(times, far).filter { $0.1 == least }.map(\.0)
        }
    }
    /// How many hours a time is from the best one for something: half an hour before the habit usually starts, and rather before than after. At noon something to eat is as good as that, and what takes the place of nothing goes by noon alone.
    /// When both are as near, it's the one that takes the place of the habit.
    func far(_ leave: Date, for want: Want?, orAtNoon: Bool, _ calendar: Calendar) -> Double {
        let c = calendar.dateComponents([.hour, .minute], from: leave), now = Double(c.hour!) + Double(c.minute!) / 60, hours = (want.map(usualHours) ?? []).map(Double.init)
        // Past one of them the next one still counts, and past the last it's over for the day.
        let habit = hours.map { $0 < now ? 24 + now - $0 : abs($0 - now - 0.5) }.min(), noon = abs(now - 12) + 0.01
        guard orAtNoon, hours.isEmpty || want?.kind == .food else { return habit ?? 0 }
        return min(habit ?? noon, noon)
    }
    /// Going at the hour of the habit is what counts toward less of it.
    private func counts(_ o: Outing, toward goal: Goal, _ calendar: Calendar) -> Bool {
        goal.fits(o, been: been) || habits.contains { goal.counts($0.habit) && $0.habit != Swap.orderingIn && $0.isTraded(by: o, calendar: calendar) }
    }
}

extension Words {
    /// "Tomorrow at 5:30, before ordering in: dumplings at Lucky Fold."
    public func next(_ o: Outing, _ habits: [Swap], now: Date) -> String {
        let when = when(o.leave, now: now).capitalizedFirst, what = title(o).caseInsensitiveCompare(o.spot.name) == .orderedSame ? o.spot.name : say("\(title(o)) at \(o.spot.name)")
        // Only these two start at an hour that something can be before. With several, it's the one that comes next.
        let leave = calendar.dateComponents([.hour, .minute], from: o.leave)
        let habit = Swap.best(of: habits.filter { [Swap.orderingIn, "TV"].contains($0.habit) }, for: o, calendar: calendar).flatMap { habit in
            habit.hours.contains(where: leave.isShortlyBefore) ? habit.habit : nil
        }
        return habit.map { say("\(when), before \(Swap.said($0)): \(what).") } ?? say("\(when): \(what).")
    }
    /// How far that is, and what isn't as usual about it.
    public func nextInShort(_ o: Outing, now: Date) -> String { [say("\(o.minutes) minutes \(o.way.how)."), says(o, now: now)].compactMap(\.self).joined(separator: " ") }
}
private extension DateComponents {
    /// In the two hours before it, which is as far off as a walk can still take its place.
    func isShortlyBefore(_ hour: Int) -> Bool { (hour * 60 - 120...hour * 60).contains(self.hour! * 60 + minute!) }
}
