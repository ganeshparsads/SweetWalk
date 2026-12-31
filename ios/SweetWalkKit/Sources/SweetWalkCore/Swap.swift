import Foundation

/// What an outing takes the place of, and when that usually happens. People keep a swap longer than an extra chore,
/// so the sign goes up for the moment the old habit would have started. It can start more than once a day: some order in for lunch and for dinner.
public struct Swap: Codable, Hashable, Sendable {
    /// Finishes the sentence "instead of …". Say it with `said(_:)`.
    public var habit: String
    /// The hours it starts around, the earliest first. There's always one.
    public private(set) var hours: [Int]
    public init(_ habit: String, around hour: Int) { self.init(habit, around: [hour]) }
    public init(_ habit: String, around hours: [Int]) {
        self.habit = Self.inEnglish(habit); self.hours = Array(Set(hours)).sorted()
        if hours.isEmpty { self.hours = [Self.usualHour(for: self.habit)] }
    }
    /// One of the ready ones, or their own words, at the hour it usually starts.
    public init(_ habit: String) { self.init(habit, around: Self.usualHour(for: Self.inEnglish(habit))) }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self), first = try c.decode(Int.self, forKey: .hour)
        self.init(try c.decode(String.self, forKey: .habit), around: [first] + (try c.decodeIfPresent([Int].self, forKey: .more) ?? []))
    }
    /// The first of them stands where the only one used to be, so an app from before that opens the file and knows that one.
    private enum CodingKeys: String, CodingKey { case habit, hour, more }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self); try c.encode(habit, forKey: .habit); try c.encode(hours[0], forKey: .hour)
        if hours.count > 1 { try c.encode(Array(hours.dropFirst()), forKey: .more) }
    }
    /// The ones we know are kept in English, whatever language they were picked in, so they can be compared and said in any.
    static func inEnglish(_ habit: String) -> String {
        habits.first { known in Tongue.allCases.contains { $0.sentences[known] == habit } } ?? (Tongue.allCases.contains { ($0.sentences["screen time"] ?? "screen time").caseInsensitiveCompare(habit) == .orderedSame } ? onAPhone : habit)
    }
    /// What it's called. Scrolling is one kind of screen time, and gaming is another. It's still kept under its first name, so files and notes from before stay good.
    public static func said(_ habit: String) -> String { habit == onAPhone ? SweetWalkCore.say("screen time") : SweetWalkCore.say(kept: habit) }

    /// In the order they're offered.
    public static let orderingIn = "ordering in", onAPhone = "scrolling", habits = [orderingIn, onAPhone, "TV", "staying at my desk", "driving"]
    /// When each of them usually starts.
    public static func usualHour(for habit: String) -> Int {
        switch habit { case "driving": 9; case "staying at my desk": 12; case "ordering in": 18; default: 20 }
    }

    /// The question about when, in words that fit the habit. One they've typed themselves could be anything, so that one gets the plain question.
    public var askedWhen: String {
        switch habit {
        case Self.orderingIn: say("When do you usually order in?")
        case Self.onAPhone: say("When are you usually on a screen?")
        case "TV": say("When do you usually watch TV?")
        case "staying at my desk": say("When are you usually at your desk?")
        case "driving": say("When do you usually drive?")
        default: say("When does that usually start?")
        }
    }

    /// The times of day to pick from for one, by the hour each stands for.
    public enum Moment: Int, CaseIterable, Sendable {
        case morning = 9, lunchtime = 12, afternoon = 15, dinner = 18, evening = 20
        /// For a button.
        public var name: String { switch self { case .morning: say("Morning"); case .lunchtime: say("Lunchtime"); case .afternoon: say("Afternoon"); case .dinner: say("Dinner time"); case .evening: say("Evening") } }
        /// To finish a sentence with.
        public var when: String { switch self { case .morning: say("in the morning"); case .lunchtime: say("around lunchtime"); case .afternoon: say("in the afternoon"); case .dinner: say("around dinner time"); case .evening: say("in the evening") } }
    }
    /// The ones its hours are closest to, the earliest first.
    public var moments: [Moment] { let near = hours.map { hour in Moment.allCases.min { abs($0.rawValue - hour) < abs($1.rawValue - hour) }! }; return Moment.allCases.filter(near.contains) }
    /// The same habit with a tap on one of those: on if it was off, and off if it was on. The last one stays, because it has to start some time.
    public func tapped(_ moment: Moment) -> Swap {
        let on = moments; guard on.contains(moment) else { return Swap(habit, around: hours + [moment.rawValue]) }
        return on.count == 1 ? self : Swap(habit, around: on.filter { $0 != moment }.map(\.rawValue))
    }
    /// For part of the year it's dark by then.
    public var isLate: Bool { hours.contains { $0 >= 17 } }

    /// Hours between an outing and the closest of the habit's usual times.
    public func distance(from leave: Date, calendar: Calendar) -> Double {
        let c = calendar.dateComponents([.hour, .minute], from: leave), then = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
        return hours.map { abs(then - Double($0)) }.min() ?? 24
    }
    /// Close enough in the day to actually take its place.
    public func isTraded(by outing: Outing, calendar: Calendar) -> Bool { distance(from: outing.leave, calendar: calendar) <= 2 }
    /// Scrolling and driving have no hour of their own, and nobody has told us when something they typed happens. The desk, the TV and dinner do.
    var isAnytime: Bool { ![Self.orderingIn, "staying at my desk", "TV"].contains(habit) }

    /// The one of these that going out for something could best take the place of. Something to eat stands in for ordering in, whenever it is.
    /// Of the rest it's the one that usually starts around then, or one that could happen at any time. Nil if there's none: then nobody says there is.
    public static func best(of all: [Swap], for o: Outing, calendar: Calendar) -> Swap? {
        let order = all.first { $0.habit == orderingIn }, rest = all.filter { $0.habit != orderingIn }
        if let order, o.want.kind == .food { return order }
        func close(_ a: Swap, _ b: Swap) -> Bool { a.distance(from: o.leave, calendar: calendar) < b.distance(from: o.leave, calendar: calendar) }
        return rest.filter { $0.isTraded(by: o, calendar: calendar) }.min(by: close) ?? rest.first(where: \.isAnytime) ?? order.flatMap { $0.isTraded(by: o, calendar: calendar) ? $0 : nil }
    }
}

extension Stall {
    /// By name, the way there are chips for them. One that's there already keeps the hour they gave it.
    public mutating func trade(named names: [String], calendar: Calendar) {
        let had = habits
        trade(names.map { name in let new = Swap(name); return had.first { $0.habit.caseInsensitiveCompare(new.habit) == .orderedSame } ?? new }, calendar: calendar)
    }
    /// When one of them usually starts: at one time, or at several.
    public mutating func expect(_ habit: String, around hours: [Int], calendar: Calendar) {
        trade(habits.map { $0.habit == habit ? Swap(habit, around: hours) : $0 }, calendar: calendar)
    }
}

// MARK: - The ones that came true

/// What somebody went out for instead of what, and how many times it really was instead.
public struct Traded: Equatable, Sendable { public var words, habit: String, isWith: Bool, times: Int }

extension Stall {
    /// What happened most comes first, and then what happened last. A walk that didn't take the place of anything isn't counted against anybody, here or anywhere.
    public var traded: [Traded] {
        crate.reversed().reduce(into: [Traded]()) { all, walk in
            guard walk.tookItsPlace == true, let habit = walk.insteadOf else { return }
            if let i = all.firstIndex(where: { $0.habit == habit && $0.words.caseInsensitiveCompare(walk.words) == .orderedSame }) { all[i].times += 1 }
            else { all.append(Traded(words: walk.words, habit: habit, isWith: walk.with == walk.words, times: 1)) }
        }.sorted { $0.times > $1.times }
    }
}
extension Words {
    /// "Dumplings instead of ordering in, twice. Live music instead of TV."
    public func traded(_ s: Stall, atMost most: Int = 3) -> String {
        s.traded.prefix(most).map { one in
            let what = (one.isWith ? say("a walk with \(one.words)") : one.words).capitalizedFirst, habit = Swap.said(one.habit)
            return switch one.times { case 1: say("\(what) instead of \(habit)."); case 2: say("\(what) instead of \(habit), twice."); default: say("\(what) instead of \(habit), \(one.times) times.") }
        }.joined(separator: " ")
    }
}
