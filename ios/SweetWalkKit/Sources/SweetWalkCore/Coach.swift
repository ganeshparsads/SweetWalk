import Foundation

/// The coach. It's off until they turn it on, and only whoever has signed in and said yes to better picks can. Then our server remembers what they went for and what they passed on, learns from that, and says what to go for this week and what's next.
/// `shared/coach.json` has an example of everything that's said, and the server's end is server/coach.mjs and agent/coach.mjs. It never hears which place it was, where they are or what they typed.

/// One time they went, or passed.
public struct Stroll: Codable, Equatable, Identifiable, Sendable {
    public enum Did: String, Codable, Sendable { case went, passed }
    public enum Why: String, Codable, CaseIterable, Sendable { case far, time, mood }
    public var id: UUID, day: String, did: Did, kind: Kind
    /// One way.
    public var minutes: Int
    public var part: Note.Part, known: Note.Known, company: Note.Company, way: Note.Way
    public var sky: Note.Air?, instead: Note.Instead?
    /// Only of one they went on: whether it was worth it, and whether the helper had something ready.
    public var worth, ordered: Bool?
    /// Only of one they passed on.
    public var why: Why?
}
/// What they've said about themselves, as far as it's about how much and what for.
public struct CoachProfile: Codable, Equatable, Sendable {
    public var most, days: Int, joys: [Kind], goals: [Goal]
    /// The goals that say something about which walk it should be. The other two are numbers.
    static let goals: [Goal] = [.scrollLess, .orderLess, .withAFriend, .somewhereNew]
}

/// What a device says to its coach, signed with the key it signs its yeses with. So nobody can say or ask anything for somebody else.
public struct CoachAsk: Codable, Equatable, Sendable {
    public enum Want: String, Codable, Sendable { case hear, forget = "gone" }
    public struct Now: Codable, Equatable, Sendable { public var day: String, part: Note.Part, sky: Note.Air? }
    /// As many as fit in one message, and how far back they go, in days.
    static let most = 12, back = 365
    public var say, key, sig: String
    struct Said: Codable, Equatable {
        var at: Date, coach: Want, now: Now? = nil, profile: CoachProfile? = nil, strolls: [Stroll]? = nil, v = 1
        func text() throws -> String { try String(decoding: RunnerJSON.encoder.encode(self), as: UTF8.self) }
    }
    init(_ said: Said, with pen: any Pen) throws { say = try said.text(); key = pen.key.base64url; sig = try pen.sign(Data(say.utf8)).base64url }
    /// What it says, read from the very text that was signed. Nil if that isn't written the one way there is.
    var said: Said? {
        guard let said = try? RunnerJSON.decoder.decode(Said.self, from: Data(say.utf8)), said.v == 1, let again = try? said.text(), again == say,
              said.coach == .hear ? said.now != nil && (said.strolls?.count).map({ $0 <= Self.most }) == true : said.now == nil && said.strolls == nil && said.profile == nil else { return nil }
        return said
    }
    public var want: Want? { said?.coach }
    public var strolls: Int { said?.strolls?.count ?? 0 }
}

/// What to go for this week, how far along they are, and what's next.
public struct CoachPlan: Codable, Equatable, Sendable {
    public struct Aim: Codable, Equatable, Sendable {
        /// How it came about: they're just beginning, last week went well, it stays, or it's easier this time.
        public enum Turn: String, Codable, CaseIterable, Sendable { case start, up, same, easier }
        public var days, minutes: Int, turn: Turn
    }
    public struct Week: Codable, Equatable, Sendable { public var days, minutes: Int }
    public struct Next: Codable, Equatable, Sendable { public var kind: Kind, part: Note.Part, minutes: Int }
    public enum Because: String, Codable, CaseIterable, Sendable { case kind, part, further, easy, change }
    public var aim: Aim, week: Week, next: Next, because: Because?
}
public struct CoachSays: Decodable, Equatable, Sendable {
    public enum State: String, Decodable, Sendable { case set, gone, full = "enough" }
    public var state: State, plan: CoachPlan?
    private enum Keys: String, CodingKey { case state = "is" }
    public init(_ state: State, plan: CoachPlan? = nil) { self.state = state; self.plan = plan }
    public init(from decoder: any Decoder) throws {
        state = try decoder.container(keyedBy: Keys.self).decode(State.self, forKey: .state); plan = state == .set ? try CoachPlan(from: decoder) : nil
    }
}

/// What the phone keeps of it: whether it's on, what the coach hasn't heard yet, and what it said last.
struct Coaching: Codable, Equatable, Sendable {
    var isOn: Bool
    /// It was turned off, or everything was erased, and the coach hasn't heard that yet. It hears that before anything else.
    var owesBye = false
    var untold: [Stroll] = []
    var told: CoachProfile?
    var plan: CoachPlan?
    /// When it answered last.
    var heard: Date?
    /// The last day they said yes or "Not today" to what it had in mind, or on which nothing near was like that.
    var answered: String?
}

/// The days out they'd aimed for in a week, and on how many of those a walk came from the coach.
public struct Team: Codable, Equatable, Sendable { public var days, coached: Int }

/// "Want a coach for your walks?", on the start board from the second day somebody opens the app. It goes once it's answered, and by itself after a week.
struct CoachPill: Codable, Equatable, Sendable {
    /// The first day the app was opened on, and the first one it was there.
    var first: String, since: String? = nil
    var isDone = false
    static let lasts = 7
}

extension Stall {
    /// It gets to know somebody and has the large model pick, so it asks what everything else like that asks.
    public var isCoached: Bool { letsItPick && coaching?.isOn == true }
    /// Turned on it begins with the walks they have here. Turned off it's all forgotten, here at once and there as soon as our server listens.
    public mutating func getCoached(_ on: Bool, now: Date, calendar: Calendar) {
        guard on != isCoached, letsItPick || !on else { return }
        passCoach()
        // What's up or found and not theirs yet isn't the coach's any more. A plan and a walk they've been on stay marked: that's what happened.
        if !on { unasked?.found?.next?.outing.isCoached = nil; if case .offer(var o) = phase { o.isCoached = nil; phase = .offer(o) } }
        if on { coaching = Coaching(isOn: true, owesBye: coaching?.owesBye == true); beginCoaching(now: now, calendar) } else { coaching = Coaching(isOn: false, owesBye: true) }
    }
    /// They've signed out or taken back their yes, and with that the coach is off. It forgets everything, the same as when they turn it off, and doesn't come back by itself.
    mutating func endsWithTheYes() { if coaching?.isOn == true, !letsItPick { coaching = Coaching(isOn: false, owesBye: true) } }
    private mutating func beginCoaching(now: Date, _ calendar: Calendar) {
        let since = now.addingTimeInterval(-Double(CoachAsk.back - 2) * 86400)
        coaching!.untold = crate.suffix(60).filter { $0.when > since && $0.when <= now }.map { stroll($0, calendar) }
    }
    /// Everything it learned is erased, so the coach forgets it too. It stays on, and begins again.
    mutating func coachForgets() { coachBell?.isOver = true; if let was = coaching { coaching = Coaching(isOn: was.isOn, owesBye: true) } }
    /// The account is gone, and what the coach knew went with it.
    mutating func coachIsGone() { coaching = nil }

    private func stroll(_ s: Slice, _ calendar: Calendar) -> Stroll {
        let out = s.when.addingTimeInterval(-Double(s.minutes) * 60)
        return Stroll(id: s.id, day: Self.key(s.when, calendar), did: .went, kind: kind(of: s), minutes: min(max(s.minutes, 1), 120), part: .init(out, calendar), known: s.wasNew == false ? .known : .new, company: s.with == nil ? .alone : .together, way: s.spot?.way == .bike ? .bike : .foot,
                      sky: s.tempF.flatMap { $0 >= 82 ? .hot : $0 <= 45 ? .cold : nil }, instead: s.tookThePlaceOf.map { Note.Instead(rawValue: $0) ?? .somethingElse }, worth: s.worthIt, ordered: run?.id == s.id && run?.order == .placed ? true : nil)
    }
    /// Nothing is written down for a coach that's off. The same walk said again takes the place of what was said before.
    private mutating func tellCoach(_ one: Stroll) { guard isCoached else { return }; coaching!.untold.removeAll { $0.id == one.id }; coaching!.untold.append(one); coaching!.untold = coaching!.untold.suffix(120) }
    mutating func tellCoach(about id: Outing.ID, _ calendar: Calendar) { if let s = crate.last(where: { $0.id == id }) { tellCoach(stroll(s, calendar)) } }
    /// A place that has closed for good says nothing about them.
    mutating func tellCoach(passed o: Outing, because reason: Taste.Reason?, now: Date, _ calendar: Calendar) {
        guard reason != .gone else { return }
        let why: Stroll.Why? = switch reason { case .tooFar: .far; case .badTime: .time; case .notInTheMood: .mood; default: nil }
        tellCoach(Stroll(id: o.id, day: Self.key(now, calendar), did: .passed, kind: Kind.of(o.want), minutes: min(max(o.minutes, 1), 120), part: .init(o.leave, calendar), known: been.contains(o.spot.key) ? .known : .new, company: o.company == nil && o.want.kind != .person ? .alone : .together, way: o.way == .bike ? .bike : .foot,
                         sky: o.hour.map { .init([$0]) }, instead: nil, worth: nil, ordered: nil, why: why))
    }
    /// They took a no back before the coach had heard it.
    mutating func takesBack(_ id: Outing.ID?) { coaching?.untold.removeAll { $0.id == id && $0.did == .passed } }

    var coachProfile: CoachProfile {
        let vague: Set<Kind> = [.somewhere, .somethingToEat, .seeingSomeone], all = (joys.map(Kind.of) + wants.map(Kind.of)).reduce(into: [Kind]()) { if !vague.contains($1), !$0.contains($1) { $0.append($1) } }
        return CoachProfile(most: min(max(rules.longestWalk, 5), 60), days: min(max(target(for: .outFiveDays), 1), 7), joys: Array(all.prefix(8)), goals: CoachProfile.goals.filter(goals.contains))
    }
    /// What there is to say to the coach now: that it's over, what it hasn't heard, or once in each part of a day, what's next.
    func dueToCoach(now: Date, calendar: Calendar) -> CoachAsk.Want? {
        guard let coaching else { return nil }; if coaching.owesBye { return .forget }; guard coaching.isOn else { return nil }
        let isFresh = coaching.heard.map { calendar.isDate($0, inSameDayAs: now) && Note.Part($0, calendar) == Note.Part(now, calendar) } ?? false
        return !isFresh || !coaching.untold.isEmpty || coaching.told != coachProfile ? .hear : nil
    }
    /// The next message, and what's in it. Nil when there's nothing to say, or no key to sign it with.
    public mutating func toCoach(pens: any Pens, now: Date, calendar: Calendar) -> CoachAsk? {
        endsWithTheYes()
        guard let want = dueToCoach(now: now, calendar: calendar) else { return nil }
        if want == .forget {
            // With another key by now it can't be said any more. Then nobody can add to what's there either, and it goes by itself.
            guard let saved = purse?.pen, let pen = try? pens.pen(from: saved) else { coaching = isCoached ? Coaching(isOn: true) : nil; return isCoached ? toCoach(pens: pens, now: now, calendar: calendar) : nil }
            return try? CoachAsk(.init(at: now, coach: .forget), with: pen)
        }
        guard let pen = try? pen(from: pens, now: now) else { return nil }
        let sky = help.flatMap { calendar.isDate($0.day, inSameDayAs: now) ? $0.sky : nil }
        return try? CoachAsk(.init(at: now, coach: .hear, now: .init(day: Self.key(now, calendar), part: .init(now, calendar), sky: sky), profile: coachProfile, strolls: Array(coaching!.untold.prefix(CoachAsk.most))), with: pen)
    }
    /// What came back. Only what was in that message is told now: they may have done something since.
    public mutating func hear(_ said: CoachSays, to ask: CoachAsk, now: Date) {
        guard coaching != nil, let sent = ask.said else { return }
        switch (sent.coach, said.state) {
        case (.forget, .gone): if isCoached { coaching!.owesBye = false } else { coaching = nil }
        case (.hear, .set) where isCoached && !coaching!.owesBye:
            let told = sent.strolls ?? []; coaching!.untold.removeAll { told.contains($0) }; coaching!.told = sent.profile; coaching!.plan = said.plan; coaching!.heard = now
        case (.hear, .full) where isCoached: coaching!.heard = now
        default: break
        }
    }
    /// What it says today. Yesterday's is over.
    public func coachPlan(now: Date, calendar: Calendar) -> CoachPlan? { coaching.flatMap { c in isCoached && c.heard.map { calendar.isDate($0, inSameDayAs: now) } == true ? c.plan : nil } }
    /// Whether it has something in mind for today that they haven't answered.
    public func hasWordFromCoach(now: Date, calendar: Calendar) -> Bool { coachPlan(now: now, calendar: calendar) != nil && coaching?.answered != Self.key(now, calendar) }
    mutating func coachIsAnswered(_ day: Date, _ calendar: Calendar) { if isCoached, coaching?.plan != nil { coaching!.answered = Self.key(day, calendar) } }

    /// Whether to say that there is a coach.
    public func offersCoach(now: Date, calendar: Calendar) -> Bool {
        guard letsItPick, !isCoached, isPractice != true, !isNew, let pill = coachPill, !pill.isDone, let since = pill.since else { return false }
        let ends = calendar.date(byAdding: .day, value: -CoachPill.lasts, to: now).map { Self.key($0, calendar) } ?? ""
        return since > ends
    }
    /// "No thanks", or they've been to its page.
    public mutating func passCoach() { var pill = coachPill ?? CoachPill(first: openedOn ?? ""); pill.isDone = true; coachPill = pill }
    /// The app was opened. Whoever had it before there was a coach has had their first day.
    mutating func remindsOfCoach(_ today: String, before: String?) {
        var pill = coachPill ?? CoachPill(first: before ?? today)
        if pill.since == nil, letsItPick, today > pill.first, !isNew { pill.since = today }
        coachPill = pill
    }

    /// The days they've been out this week, how many they aim for, and on how many a walk came from the coach. Nil without that goal.
    public func withCoach(now: Date, calendar: Calendar) -> (done: Int, of: Int, coached: Int)? {
        guard goals.contains(.outFiveDays) else { return nil }
        let walks = week(now: now, calendar: calendar)
        let done = progress(on: .outFiveDays, now: now, calendar: calendar)
        return (done, target(for: .outFiveDays), min(done, Goal.outFiveDays.done(in: walks.filter { $0.isCoached == true }, calendar: calendar)))
    }
    /// The walk that's just over got them there. It's kept with that walk, because they can aim for something else later, and then this was still true.
    func teamedUp(now: Date, _ calendar: Calendar) -> Team? {
        guard let week = withCoach(now: now, calendar: calendar), week.done == week.of, week.coached > 0, !crate.contains(where: { $0.team != nil }) else { return nil }
        return Team(days: Goal.outFiveDays.done(in: self.week(now: now, calendar: calendar), calendar: calendar), coached: week.coached)
    }

    /// Among what may go up, what the coach has in mind: that kind of place and no further than it says, or else anything that isn't further. A movie theater that nobody knows the times of is never its idea. It only narrows what the phone allows anyway. Nil when it has nothing to say.
    func coached(_ options: [Outing], now: Date, calendar: Calendar) -> [Outing]? {
        guard let next = coachPlan(now: now, calendar: calendar)?.next else { return nil }
        let near = options.filter { $0.minutes <= next.minutes + 3 && !$0.hasNoTimes(calendar) }, same = near.filter { Kind.of($0.want) == next.kind }
        return !same.isEmpty ? same : near.isEmpty ? nil : near
    }
}

extension Words {
    /// Why the coach had this one in mind, for as long as that's true of it. How much it aims for in a week is never said: the only number for that is their own goal.
    public func coach(_ plan: CoachPlan?, on o: Outing) -> String? {
        guard let plan, let because = plan.because, o.isCoached == true else { return nil }
        let isSame = Kind.of(o.want) == plan.next.kind
        switch because {
        case .kind, .change: guard isSame else { return nil }
        case .part: guard o.part(calendar) == plan.next.part else { return nil }
        case .further: guard isSame, o.minutes >= plan.next.minutes - 3 else { return nil }
        case .easy: break
        }
        return switch because { case .kind: say("It's something that gets you out."); case .part: say("That's your time of day."); case .further: say("A little further than lately."); case .easy: say("A short one, for an easy day."); case .change: say("Something you haven't had in a while.") }
    }
    /// "3 of 5 days this week, 2 with coach."
    public func withCoach(_ week: (done: Int, of: Int, coached: Int)) -> String { say("\(week.done) of \(week.of) days this week, \(week.coached) with coach") }
}
