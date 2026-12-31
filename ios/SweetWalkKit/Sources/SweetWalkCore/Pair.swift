import Foundation

// What gets someone out, and what that takes the place of. Setup asks for the two as a pair, and every later board shows what they were used for.

extension Swap {
    /// What a board paints it with: ordering in goes with the first thing to eat, any other habit with the first pick that isn't, and either goes with whatever's there when that's all.
    public func partner(in picks: [Want]) -> Want? { picks.first { ($0.kind == .food) == (habit == Self.orderingIn) } ?? picks.first }
}

extension Want {
    /// It stands for something to do and every kind of place there is for it, not for one of those places.
    public var isWhole: Bool { joy == id }
}
extension Joy {
    /// The way they said it: LIVE MUSIC, and not A SMALL STAGE.
    public var whole: Want? { Want(words, kind, id: id, joy: id) }
}

extension Stall {
    /// Their list the way they said it. Something to do is one thing here, whatever kinds of it there are.
    public var list: [Want] {
        var seen = Set(passing)
        return wants.compactMap { want in
            if isPassing(want) { return nil }
            guard let joy = want.joy.flatMap({ id in joys.first { $0.id == id } }) else { return want }
            return seen.insert(joy.id).inserted ? joy.whole : nil
        } + joys.compactMap { seen.contains($0.id) ? nil : $0.whole }
    }
    /// The same with what they added last in front, for a board that has room for a few. Something to do is as new as the newest place for it.
    public var newest: [Want] {
        let list = list, turns = wants.enumerated().reduce(into: [UUID: Int]()) { $0[$1.element.joy ?? $1.element.id] = $1.offset }
        return list.enumerated().sorted { a, b in (turns[a.element.id] ?? -1, a.offset) > (turns[b.element.id] ?? -1, b.offset) }.map(\.element)
    }
    /// What to offer from it before a walk: the newest first, and with a friend whoever they'd like to see before all that, because that's who they mean. On their own nobody's among it.
    public func ideas(withFriend: Bool) -> [Want] { let all = newest; return (withFriend ? all.filter { $0.kind == .person } : []) + all.filter { $0.kind != .person } }
    /// What's on it for these words, in whatever language it was put there.
    public func listed(_ words: String) -> Want? {
        let known = Typed.inEnglish(words)
        return list.first { Typed.inEnglish($0.words).caseInsensitiveCompare(known) == .orderedSame }
    }
    /// What they'd call it themselves: LIVE MUSIC, when the walk was to a small stage.
    public func said(for o: Outing) -> String { o.want.joy.flatMap { id in joys.first { $0.id == id }?.words } ?? o.want.words }
    /// What something to do is before anything else, by the first of its places: dancing is a class, though a band plays at another of them.
    func firstOfAll(_ want: Want) -> Kind? { want.isWhole ? joys.first { $0.id == want.joy }?.kinds.first.flatMap { Kind.named(in: $0.search) } : nil }
    /// Whoever asks for climbing gets a wall before a trail to warm up on, however near the trail is. Without any of what they've asked for, or with only what they keep saying no to, what goes with it does as well.
    func itself(_ some: [Outing]) -> [Outing] {
        guard let want = ask?.want, let first = firstOfAll(want) else { return some }
        let refused = Set(goesBy.strong.filter { !$0.isUp }.map(\.id)), its = some.filter { ($0.want.joy != want.joy || !first.isMore(than: $0.kind)) && !refused.contains("want/\($0.want.id)") }
        return its.isEmpty ? some : its
    }
    /// The same walk by the words they've asked for it with. What's looked for goes by the first kind of place there is for them, and that has a name of its own on the list: "live music" was a small stage, and "climbing" a climbing wall.
    /// This is where they get their own words back, whatever it's for and whichever way it comes up. Another kind of the same thing keeps its name, because a record shop isn't live music.
    func calling(_ o: Outing) -> Outing {
        var o = o; o.called = nil
        guard let what = ask?.what, let asked = what.want, let words = what.words, let joy = o.want.joy, joy == asked.joy, o.want.kind != .person, !o.want.hasSameWords(as: words) else { return o }
        // Nobody has said that a festival is on today, or that it's cozy there. Then it's a market, or a café.
        guard !Pastime.isOnADay(words), Want(words, .place)?.isMood != true else { return o }
        let ready = Joy.inEnglish(joys.first { $0.id == joy }?.words ?? words), isFirst = Joy.known(ready)?.first?.search == o.want.search
        guard isFirst || Kind.named(in: ready) == Kind.of(o.want) else { return o }
        // Who comes along is said beside it.
        o.called = o.company == nil ? words : Gist.alone(words); return o
    }
    /// What they picked and what it could take the place of, for a board that paints the two. The habit is the one they picked last.
    public func pair(with habit: String? = nil) -> (words: String, habit: String)? {
        guard let swap = habit.map({ Swap($0) }) ?? habits.last, let want = swap.partner(in: list) else { return nil }
        return (want.words, swap.habit)
    }
}

extension Ask.What {
    /// What for, the way they said it: "live music", when what's looked for is a small stage. It stands wherever the question is said again, until there's an answer.
    public var words: String? { if case .want(let want, _, let said) = self { said ?? want.words } else { nil } }
    /// Something they typed. Their words go along when the wish for it goes by others, and what they tapped goes by its own.
    public static func typed(_ words: String, for want: Want, within most: Int? = nil) -> Self {
        let said = Want.typed(words, want.kind)?.words
        return .want(want, within: most, said: said?.caseInsensitiveCompare(want.words) == .orderedSame ? nil : said)
    }
}

extension Typed {
    /// Everything that's ready to tap, and the kinds of place under it.
    private static let known = prepared.map(\.words) + Joy.written.flatMap { [$0.words] + $0.kinds.map(\.words) } + Venue.allCases.map(\.name)
    /// What was ready to tap, by its English name, whatever language it's in now. Words somebody typed are themselves.
    static func inEnglish(_ words: String) -> String {
        known.first { ready in ready == words || Tongue.allCases.contains { $0.sentences[ready] == words } } ?? words
    }
    /// The same in the language that's spoken now.
    static func again(_ words: String) -> String { let english = inEnglish(words); return known.contains(english) ? say(kept: english) : words }
}

extension Words {
    /// The pair as it's painted: DUMPLINGS, INSTEAD OF, ORDERING IN.
    public func pair(_ words: String, _ habit: String) -> [String] { sign(words) + [say("INSTEAD OF"), Swap.said(habit).uppercased(with: locale)] }
    /// What counts once there's a plan, beside the minutes and under the name of the place: when to leave, and when they're back. It's for its own day, and that can be any of the next few.
    /// Where a show has lost its hour since they said yes, nobody can say when they're back. Nor where nobody has known one.
    public func plan(_ o: Outing, now: Date) -> [String] {
        if isPractice { return [say("\(o.spot.name) isn't a real shop."), whyThere(o.spot.address)] }
        return [now >= o.leave - 15 * 60 ? say("Time to go.") : say("Leave \(when(o.leave, now: now)).")] + (o.showing?.isAllDay == true || o.hasNoTimes(calendar) ? [] : [home(o)])
    }
    /// What it costs, the way a menu says it: $12, or $9.50.
    public func price(_ cents: Int) -> String { cents % 100 == 0 ? budget(cents) : money(cents) }
}

extension Outing {
    /// Who to ask along by name. "A friend" and "a group" are people nobody has named yet.
    public var named: String? { friend.flatMap { [Typed.aFriend, Typed.aGroup].contains(Typed.inEnglish($0)) ? nil : $0 } }
}
extension Typed { static let aFriend = "a friend", aGroup = "a group" }
