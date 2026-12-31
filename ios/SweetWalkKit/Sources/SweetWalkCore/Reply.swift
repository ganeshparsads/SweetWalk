import Foundation

/// What a word from the app can be answered with, right where it stands and without opening it.
/// None of these is a yes to an order, a table or a price. Whoever carries them out is never handed a pen, so there's nothing they could sign one with.
public enum Reply: String, CaseIterable, Sendable {
    /// "I'm in", to the walk it found.
    case yes
    /// The board that asks when comes up, for the same thing.
    case anotherTime
    case notToday
    /// Something has landed on their plan: the next time that works, the old one all the same, or none at all.
    case later, keep, drop
}
/// What came of one.
public enum Answered: Equatable, Sendable {
    /// Nothing has to be opened for it.
    case done
    case asksWhen(Want?)
    /// The walk it was about has left without them. Nil when nobody knows any more which one that was.
    case tooLate(Date?)
    /// It's about more than the time by now, so the board has to ask.
    case opens
}

extension Stall {
    /// `id` is the walk the word was about, so an answer to an old one never changes a new one.
    public mutating func answer(_ reply: Reply, about id: Outing.ID?, now: Date, calendar: Calendar) -> Answered {
        isHeard(now: now)
        let found = unasked?.found?.next.flatMap { $0.outing.id == id ? $0 : nil }
        switch reply {
        case .yes:
            if let id, planned(id) != nil { return .done }
            guard let found else { return .tooLate(nil) }
            guard found.outing.leave + Self.notice > now else { return .tooLate(found.outing.leave) }
            guard makeRoom(now: now, calendar: calendar) else { return .opens }
            keep(found, now: now, calendar: calendar); return planned(found.outing.id) != nil ? .done : .opens
        case .anotherTime: return .asksWhen(found?.outing.want ?? next)
        case .notToday:
            rest(on: now, calendar: calendar)
            // The sign for today doesn't go up by itself either.
            unasked?.found = nil; if (promisedFor ?? "") <= Self.key(now, calendar) { teased = nil }
            return .done
        case .later, .keep, .drop:
            guard let id, let it = about(id), let plan = it.plan, it.storm?.clash != nil else { return .opens }
            if reply == .keep { on(id) { $0.goAnyway(now: now, calendar: calendar) }; return .done }
            // Whatever is ordered or held goes with it, and nobody lets go of that without having read it.
            guard !it.isArranged(plan) else { return .opens }
            if reply == .drop { if self.plan?.id == id { changeOfPlan(now: now) } else { drop(id, now: now) }; rest(on: plan.leave, calendar: calendar); return .done }
            guard let later = it.later, later.leave > now, it.clashes(with: later, now: now).allSatisfy({ $0.id == id }) else { return .opens }
            on(id) { $0.take(later, now: now) }; return .done
        }
    }
}

// MARK: - In words

extension Words {
    /// One button under a word: what a tap on it answers, and what stands on it. iOS cuts off what's long. `opens` is when the answer is given on a board.
    public struct Answer: Equatable, Sendable {
        public var reply: Reply, words: String, opens = false
    }
    /// "Dumplings at 12:10?" and under that how long they're free, how far it is and that it stays dry. When any of that was a while ago it only says when they're free.
    public func note(_ up: HeadsUp) -> Note {
        let notToday = Answer(reply: .notToday, words: say("Not today")), open = say("Open me and I'll find something.")
        var note: Note
        switch up.about {
        case .walk(let o, let gap, let isDry):
            note = Note(title: say("\(o.words.capitalizedFirst) \(at(o.leave))?"), body: "\(gap.to.map { say("You're free until \(clock($0)).") } ?? free(gap, at: up.at)) \(there(o, isDry))")
            note.about = o.id; if o.isCoached == true { note.subtitle = say("Suggestion from coach") }
            note.answers = [Answer(reply: .yes, words: say("I'm in")), Answer(reply: .anotherTime, words: say("Another time"), opens: true)]
        case .free(let gap, let want): note = Note(title: want.map { say("\($0.words.capitalizedFirst)?") } ?? say("Want to get out today?"), body: "\(free(gap, at: up.at)) \(open)")
        case .want(let want): note = teaser(want)
        case .day: note = Note(title: say("Want to get out today?"), body: open)
        }
        note.answers.append(notToday); return note
    }
    /// "You're free until 2." Whoever has only just come out of something hears from when, too.
    func free(_ gap: Gap, at then: Date) -> String {
        guard let to = gap.to else { return say("Nothing else is on today.") }
        guard let from = gap.from, from > then - 600 else { return say("You're free until \(clock(to)).") }
        return say("You're free from \(clock(from)) to \(clock(to)).")
    }
    /// Minutes from about where they were are only about right, so then it says that.
    private func there(_ o: Outing, _ isDry: Bool) -> String {
        let place = o.spot.name, about = max(5, (o.minutes + 2) / 5 * 5)
        if isDry { return o.isRough == true ? say("\(place) is about \(about) minutes away, and it stays dry.") : say("\(place) is \(o.minutes) minutes away, and it stays dry.") }
        let far = o.isRough == true ? say("\(place) is about \(about) minutes away.") : say("\(place) is \(o.minutes) minutes away.")
        return [far, out(o)].compactMap(\.self).joined(separator: " ")
    }
    /// The answer came after the walk would have left.
    public func tooLate(_ leave: Date?) -> Note {
        Note(title: leave.map { say("It's past \(clock($0)) now") } ?? say("That one's gone by now"), body: say("Open me and I'll find something."))
    }

    /// "Something's at 5 now." When it had begun before they'd leave, it's until when.
    func landed(_ event: DateInterval, on o: Outing) -> String {
        if event.start >= o.leave { return say("Something's at \(clock(event.start)) now.") }
        return calendar.isDate(event.end, inSameDayAs: o.leave) ? say("You're busy until \(clock(event.end)) now.") : say("You're busy all through it now.")
    }
    /// "6:15 works too."
    func worksToo(_ o: Outing, insteadOf plan: Outing, now: Date) -> String {
        let isSameDay = calendar.isDate(o.leave, inSameDayAs: plan.leave), then = !isSameDay ? when(o.leave, now: now) : Tongue.current == .spanish ? at(o.leave) : clock(o.leave)
        return say("\(then.capitalizedFirst) works too.")
    }
    /// The word about what's in the way of the plan by now, for whoever hasn't got the app open: something of theirs, a door that's shut, or the weather.
    /// With something ordered or held the answers that let go of it are given on the board, where it says so. For a door or the weather they all are.
    public func clashed(_ s: Stall, now: Date) -> Note? {
        guard let plan = s.plan, let turned = turned(s, now: now) else { return nil }
        let later = s.later, isArranged = s.isArranged(plan), works = s.landed == nil ? later.map { worksToo($0, insteadOf: plan, now: now) } : nil
        // On a locked phone there's room for one sentence about the rain. When it starts and when it's dry again are on the board.
        let what = s.storm?.reasons.first?.isRain == true ? say("Rain is likely before you're home.") : turned.text
        var note = Note(title: say("\(plan.words.capitalizedFirst) \(when(plan.leave, now: now))?"), body: [what, later == nil ? turned.means : works].compactMap(\.self).joined(separator: " "))
        note.about = plan.id; guard s.landed != nil else { return note }
        let other = later.map { Answer(reply: .later, words: calendar.isDate($0.leave, inSameDayAs: plan.leave) ? time($0.leave) : when($0.leave, now: now).capitalizedFirst, opens: isArranged) }
        note.answers = [other, Answer(reply: .keep, words: say("Keep \(Tongue.current == .spanish ? at(plan.leave) : time(plan.leave))")), Answer(reply: .drop, words: say("Drop it"), opens: isArranged)].compactMap(\.self)
        return note
    }
}

extension Stall {
    /// When they hear about what's in the way of the plan: at once, unless they're in the middle of something or it's out of their hours. Nil when they have already, and when there's nothing.
    /// Weather that's hours away can still pass, and `Words.warning` has a quiet word for that.
    public func newsRings(busy: [DateInterval], now: Date, calendar: Calendar) -> Date? {
        guard let plan, let storm, storm.reasons.isEmpty || plan.leave.timeIntervalSince(now) < 7200, storm.told.map({ $0 > now }) ?? true else { return nil }
        let days = [now, calendar.date(byAdding: .day, value: 1, to: now)].compactMap(\.self)
        let hours = days.compactMap { day -> ClosedRange<Date>? in
            guard let first = rules.first(on: day, calendar), let last = rules.last(on: day, calendar), first <= last else { return nil }
            return first...last
        }
        let soon = now + 5, times = hours.compactMap { hours -> Date? in let then = busy.free(from: max(soon, hours.lowerBound)); return then <= hours.upperBound ? then : nil }
        // Better in the middle of something than too late to do anything about it.
        return times.min().flatMap { $0 < plan.leave - Self.ahead ? $0 : nil } ?? (soon < plan.leave ? soon : nil)
    }
    /// They've seen it on the board, or a word about it is set for then.
    public mutating func newsIsTold(at then: Date) { if hasTurned { storm!.told = then } }
}
