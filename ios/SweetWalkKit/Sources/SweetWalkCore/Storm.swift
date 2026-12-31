import Foundation

/// Why nobody's sent out just now, and what's good for a walk after that. If there's a plan, it waits underneath.
struct Storm: Codable, Equatable, Sendable {
    /// The gravest first. None when it isn't about the weather: then something else of theirs is on at that time, or nobody's there at the place they're going to.
    var reasons: [Sky.Reason], rows: [Outing] = [], plan: Outing?
    /// The walk it's about, which says how long a yes to going anyway can last.
    var walk: Date
    /// They were on their way out when it came up.
    var isLeaving = false
    /// For a plan: the first good time for the same thing, which is one of the rows, and what was beside it that's still good at its own time.
    var later: UUID?, others: [Outing]?
    /// What has landed on the plan in their calendar, the first of it first. Only when that is, and it stays on this phone.
    var clash: [DateInterval]?
    /// When they heard about that, or will.
    var told: Date?
    /// Whether every day from the walk to the first of the rows is out because of the weather. If not, there was a day with no time for it either. Nil for a plan, and in files from before.
    var isAllWeather: Bool?
    /// Every good time for the same thing at the same place on that day, the first of them first, for "Choose another time".
    var times: [Outing]?
    /// When the rain begins that's in the way, and when it's dry again, if that's the same day.
    var wet: Spell?
    /// The limits of their own that are in the way of that walk as well: the dark, or the hours they're usually out. Nil when it's only the weather, and in files from before.
    var own: Miss?
    struct Spell: Codable, Equatable, Sendable { var from: Date, dry: Date? }
}

extension Stall {
    /// The plan that's been made, also while the weather is in its way.
    public var plan: Outing? { if case .going(let o) = phase { o } else { storm?.plan } }
    /// What to say on STAY IN.
    public var reasonToStay: Sky.Reason? { storm?.reasons.first }
    /// Better times to go than that, up to two, all of them after it.
    public var goodDays: [Outing] { storm?.rows ?? [] }
    /// It was fine when they said yes to it, and now it isn't. That's news about a plan, and STAY IN is for whoever hasn't got one.
    public var hasTurned: Bool { storm?.plan != nil }
    /// The same thing, once the weather's had time to pass. Off early it can be the plan itself. Nil if it has a time of its own: a table or a spot isn't there later.
    public var later: Outing? { storm.flatMap { s in s.rows.first { $0.id == s.later } } }
    /// Every time there is to pick from instead, on the day of the first of them. None where there's only one, because that has a button of its own.
    public func laterTimes(now: Date) -> [Outing] { let all = (storm?.times ?? []).filter { $0.leave > now }; return all.count > 1 ? all : [] }
    /// Whether a yes to it only moves the plan. An order they've placed themselves stays theirs, and whatever the helper was asked for has to be let go of first.
    public func onlyMoves(to row: Outing) -> Bool {
        guard let plan = storm?.plan, row.spot.key == plan.spot.key, row.want.id == plan.want.id else { return false }
        return !(run.map { $0.id == plan.id && !$0.isOff && $0.isAsked } ?? false) && !plan.done.contains { $0.to != .order }
    }
    /// What else was up when they chose, as far as it's still ahead and in good weather.
    public func otherPlans(now: Date) -> [Outing] { hasTurned ? (storm?.others ?? []).filter { $0.leave > now } : [] }
    /// Whether it's theirs to judge. What the service calls extreme isn't, whatever else is going on.
    public var mayGoAnyway: Bool { storm.map { ($0.clash != nil || !$0.reasons.isEmpty) && !$0.reasons.contains(where: \.isFinal) } ?? false }
    /// Something else of theirs is on when the plan is, and this is the first of it.
    public var landed: DateInterval? { storm?.clash?.first }

    /// Puts STAY IN up, with the next good days. `first` is one that has to be among them, and `leads` puts it before the other, whichever is sooner.
    mutating func stay(_ reasons: [Sky.Reason], clash: [DateInterval]? = nil, for walk: Date, after: [Outing], bad: Set<Date>? = nil, first: Outing? = nil, leads: Bool = false, plan: Outing? = nil, isLeaving: Bool = false, now: Date, _ calendar: Calendar, using random: inout some RandomNumberGenerator) {
        let rows = twoGoodDays(after, first, leads: leads, calendar, using: &random)
        settle(.closed(reasons.first.map { .weather($0.words) } ?? (clash == nil ? .shut : .busy)), now)
        storm = Storm(reasons: reasons, rows: rows, plan: plan, walk: walk, isLeaving: isLeaving, clash: clash)
        guard let bad, let first = rows.map(\.leave).min().map({ calendar.startOfDay(for: $0) }) else { return }
        let days = sequence(first: calendar.startOfDay(for: walk)) { calendar.date(byAdding: .day, value: 1, to: $0) }
        storm?.isAllWeather = days.dropFirst().prefix { $0 < first }.allSatisfy(bad.contains)
    }
    /// Whether it's for what they asked for, or, for the first suggestion ever, for the pair from setup.
    private func isAskedFor(_ o: Outing) -> Bool {
        if let want = ask?.want { return o.want.id == want.id || o.want.hasSameWords(as: want) || want.isWhole && o.want.isSameThing(as: want) }
        return isFirst && wants.contains { $0.id == o.want.id }
    }
    /// Which of the better times there are to pick from, and the one that has to be among them. As long as there are two days for what they asked for, it's only those. With one of them that one leads, and something else goes under it.
    /// What takes the place of ordering in is a meal, while there is one: a scoop of ice cream isn't dinner.
    func betterTimes(_ after: [Outing], _ calendar: Calendar, using random: inout some RandomNumberGenerator) -> (all: [Outing], first: Outing?, leads: Bool) {
        let its = after.filter(isAskedFor); guard !its.isEmpty else { return (after, nil, false) }
        let isEnough = Set(its.map { calendar.startOfDay(for: $0.leave) }).count > 1, meals = ask?.want?.isWhole != false && habits.last?.habit == Swap.orderingIn ? its.filter { $0.kind.keeps == .table } : []
        let some = meals.isEmpty ? its : meals, day = some.map(\.leave).min()!
        guard !isEnough || !meals.isEmpty else { return (its, nil, false) }
        return (isEnough ? its : after, choose(from: itself(some.filter { calendar.isDate($0.leave, inSameDayAs: day) }), habits: habits, calendar, using: &random), !isEnough)
    }
    /// The first good day, and then another day and another thing if there is one, or else one of the two. Another kind of the same thing comes before the same one again.
    private func twoGoodDays(_ all: [Outing], _ first: Outing?, leads: Bool, _ calendar: Calendar, using random: inout some RandomNumberGenerator) -> [Outing] {
        func best(_ some: [Outing]) -> Outing? {
            let day = some.map(\.leave).min()
            return choose(from: itself(some.filter { calendar.isDate($0.leave, inSameDayAs: day!) }), habits: habits, calendar, using: &random)
        }
        guard let one = first ?? best(all) else { return [] }
        let otherDays = all.filter { !calendar.isDate($0.leave, inSameDayAs: one.leave) }, otherThings = all.filter { !$0.want.isSameThing(as: one.want) }
        let both = otherDays.filter { o in otherThings.contains { $0.id == o.id } }
        let otherKinds = plan == nil ? otherDays.filter { $0.want.id != one.want.id } : []
        let two = [one] + [best([both, otherThings, otherKinds, otherDays].first { !$0.isEmpty } ?? [])].compactMap(\.self)
        return leads ? two : two.sorted { $0.leave < $1.leave }
    }

    /// They've seen what's going on out there and go anyway. That's good for these reasons, until each of them ends or the day does. It changes no limit, and it says nothing about them.
    /// With a limit of their own in the way as well, that's lifted for this walk too. With something else on at that time it's "Keep 5:00", and good for just that.
    public mutating func goAnyway(now: Date, calendar: Calendar) {
        if let storm, let clash = storm.clash, var plan = storm.plan { plan.over = (plan.over ?? []) + clash; settle(.going(plan), now); alternatives = storm.others; return }
        guard mayGoAnyway, let storm, case .closed(.weather) = phase else { return }
        setAside(storm.reasons, for: storm.walk, now: now, calendar)
        guard var plan = storm.plan else { if let own = storm.own?.lifts { lift(own, now: now, calendar: calendar) } else { again(now: now) }; return }
        plan.outlook = .init(asked: plan.outlook?.asked ?? now, news: plan.outlook?.news, despite: storm.reasons)
        settle(.going(plan), now); callOffInThis()
        alternatives = storm.others
    }
    /// The same on a suggestion that a warning has moved. That one is looked for once more, for the time they'd have left at without it, and leads.
    public mutating func goAnyway(with o: Outing, now: Date, calendar: Calendar) {
        guard case .offer = phase, o.mayGoAnyway, let warned = o.miss?.warned else { return }
        setAside(warned.reasons, for: warned.leave, now: now, calendar); onceMore(with: o, now: now, calendar: calendar)
    }
    /// Until each of them ends, or the day of that walk does. What they've said about tomorrow is still good after they've said it about tonight.
    mutating func setAside(_ reasons: [Sky.Reason], for walk: Date, now: Date, _ calendar: Calendar) {
        guard let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: walk)) else { return }
        let said = asides; asides.removeAll { reasons.contains($0.reason) }
        asides += reasons.map { reason in
            let end: Date? = if case .warning(let alert) = reason { alert.until } else { nil }
            return Aside(reason: reason, said: now, until: ([min(end ?? midnight, midnight)] + said.filter { $0.reason == reason }.map(\.until)).max()!)
        }
    }
    /// They've said "Go anyway" to it, and that's still good at that time.
    func isSetAside(_ reason: Sky.Reason, leaving: Date) -> Bool { asides.contains { $0.covers(reason, leaving: leaving) } }
    /// What STAY IN is about: the things they haven't answered yet, and then the rest, each once and the gravest first.
    func inTheWay(_ reasons: [(reason: Sky.Reason, leave: Date)]) -> [Sky.Reason] {
        let new = Sky.Reason.once(reasons.filter { !isSetAside($0.reason, leaving: $0.leave) }.map(\.reason))
        return new + Sky.Reason.once(reasons.map(\.reason)).filter { !new.contains($0) }
    }
    /// The runner's own rule won't have it, so what it was asked is called off, the way a change of plan does it.
    /// Not with a table held: that would go back too, and it has nothing to do with the weather. Then the rule itself says no when they set off.
    private mutating func callOffInThis() { if let run, run.isWanted, !run.isOff, !run.mayHaveSeat, run.id == plan?.id { callOff() } }
    /// Nobody knows the weather, and they've looked out of the window. That's good for a walk that starts soon.
    public mutating func looksFine(now: Date) { if phase == .closed(.noForecast), ask?.when?.earliest == nil { saidFine = now; again(now: now) } }
    func saysFine(_ now: Date) -> Bool { saidFine.map { now >= $0 && now.timeIntervalSince($0) < Planner.soon } ?? false }
    /// The same look once more, with everything that was asked for it.
    public mutating func again(now: Date) { settle(.looking, now) }

    /// One of the good days goes up as the suggestion, and the other one beside it. A plan is only let go of for something else, and that says nothing about it.
    /// When only the time is in the way it's still the plan they've said yes to, so it moves and nobody's asked again: the button says "I'll go at 3:30". Once anything is arranged for it, that has to be let go of first, and then they are.
    public mutating func take(_ row: Outing, now: Date) {
        guard let storm, (storm.rows + (storm.times ?? [])).contains(where: { $0.id == row.id }) else { return }
        if let plan = storm.plan, plan.id == row.id { settle(.going(plan), now); alternatives = storm.others; return }
        if let plan = storm.plan, storm.clash != nil ? row.id == storm.later && !isArranged(plan) : onlyMoves(to: row), clashes(with: row, now: now).allSatisfy({ $0.id == plan.id }) {
            var moved = row; moved.id = plan.id; moved.tips = plan.tips; moved.told = plan.told; moved.isRough = plan.isRough; moved.isCoached = plan.isCoached
            settle(.going(moved), now); alternatives = storm.others; return
        }
        turnTo(row, beside: storm.rows.filter { $0.id != row.id && $0.id != storm.plan?.id }, now)
    }
    /// Back to what they didn't pick, for as long as there is any.
    public mutating func seeOthers(now: Date) {
        let all = otherPlans(now: now)
        if let first = all.first { turnTo(first, beside: Array(all.dropFirst()), now) }
    }
    private mutating func turnTo(_ next: Outing, beside: [Outing], _ now: Date) {
        if storm?.plan != nil { callOff() }
        settle(.looking, now); alternatives = beside
        putUp(next, now: now)
    }

    /// Whether the forecast a plan was made with is too old to go by: after an hour, and after ten minutes once it's an hour or less until they leave. One without a forecast is for now, and there's a window for that.
    public func isStale(now: Date) -> Bool { plan.map { ($0.hour != nil || $0.outlook != nil) && now.timeIntervalSince($0.outlook?.asked ?? .distantPast) >= ($0.leave.timeIntervalSince(now) <= 3600 ? 600 : 3600) } ?? false }
    /// The plan again, with what the forecast and the place itself say now. If the weather's turned, or if nobody's there then, that comes up over it. Once that's over, the plan does.
    /// `leaving` is for somebody who's off at another time than they'd said. Nobody is asked twice about what they've said "Go anyway" to, and what nobody knows changes nothing.
    public mutating func check(_ sky: Sky?, asked: Date, cards: [String: PlaceCard] = [:], leaving: Date? = nil, busy: [DateInterval], at: Dot, now: Date, calendar: Calendar, using random: inout some RandomNumberGenerator) {
        hear(cards, now: now); guard let was = plan else { return }
        let says = deck(cards, calendar.timeZone), beside = beside.map { heard($0, says, now, calendar) }; var o = heard(was, says, now, calendar)
        let start = leaving ?? o.leave, isShut = hitch(o, leaving: leaving, calendar) != nil, weighed = sky.flatMap { weigh($0, o, leaving: leaving) }
        // Whoever is about to leave knows what they have on. And a door that's shut or the weather comes first, because another time for either is one when they're free as well.
        let isWet = !isShut && weighed?.isInTheWay == true, clash = leaving == nil && !isShut && !isWet ? landed(on: o, in: busy) : [], isBusy = !clash.isEmpty
        guard isShut || isWet || isBusy else {
            // Under the weather it stays until somebody knows better.
            if weighed == nil, storm?.reasons.isEmpty == false { storm!.plan = o; return }
            // A plan for later isn't changed by what it's like now.
            if leaving == nil, let sky, let judged = weighed?.judged {
                o.hour = sky.hour(at: o.leave) ?? o.hour
                o.outlook = .init(asked: asked, news: judged.news, despite: judged.reasons, mayOrder: judged.reasons.isEmpty && sky.objections(from: o.leave, to: o.home).isEmpty)
            }
            if case .going = phase { phase = .going(o) } else { settle(.going(o), now); alternatives = beside }
            if weighed != nil, o.outlook?.mayOrder == false { callOffInThis() }
            return
        }
        // The same thing, and what was beside it, on the days that are good for it. The map isn't asked again.
        let all = [o] + beside, wants = all.map(\.want).reduce(into: [Want]()) { some, want in if want.kind != .person || want == o.want, !some.contains(where: { $0.id == want.id }) { some.append(want) } }
        var limits = rules; limits.longestWalk = max(limits.longestWalk, all.map(\.minutes).max()!)
        // Another walk of theirs is no news, and another time for this one keeps clear of it.
        let busy = busy + outFor(besides: [o.id]); var around = Planner.Around(sky: sky, busy: busy, at: at, rules: limits, now: now, calendar: calendar)
        // What each of them says about itself. The menu they had was only what somebody was after there, so it goes back to that and to nothing else.
        around.cards = deck(Dictionary(all.compactMap { one in one.card.map { card in var card = card; card.menu = nil; return (one.spot.key, card) } }) { a, _ in a }, calendar.timeZone)
        // A place that shuts early can still be good before that, and so can a day with something in the middle of it.
        let first = isShut || isBusy ? now : start, good = sky.map { sky in
            Planner.chances((0...Planner.farthest).map { ($0, .all) }, wants, Dictionary(wants.map { want in (want.id, all.filter { $0.want.id == want.id && closing($0.spot.key, $0.card, now) == nil }.map(\.spot)) }) { a, _ in a }, around).joined()
                .filter { $0.isFine && $0.outing.leave > first }.map { chance -> Outing in
                    var good = chance.outing; let there = all.filter { $0.spot == chance.outing.spot }, same = there.first { $0.want.id == chance.outing.want.id }
                    good.company = good.want.id == o.want.id ? o.company : nil; good.trail = there.first?.trail; good.card?.menu = same?.card?.menu; good.rather = same?.rather
                    good.outlook = .init(asked: asked, news: chance.news, mayOrder: sky.objections(from: good.leave, to: good.home).isEmpty); return good
                }
        } ?? []
        // What was beside it was dry and open this morning as well. Only what still is can be picked again, so what nobody knows can't. A door that's shut says nothing about the weather, though.
        let still = beside.compactMap { other -> Outing? in
            guard other.leave > now, busy.areFree(from: other.leave, to: other.home), hitch(other, calendar) == nil else { return nil }
            guard let sky else { return other }
            guard let (judged, _, isWet) = weigh(sky, other, leaving: nil), !isWet else { return nil }
            var other = other; other.hour = sky.hour(at: other.leave) ?? other.hour
            other.outlook = .init(asked: asked, news: judged.news, despite: judged.reasons, mayOrder: judged.reasons.isEmpty && sky.objections(from: other.leave, to: other.home).isEmpty); return other
        }
        let isDry = sky.flatMap { $0.judge(from: o.leave, to: o.home, comfort: rules.comfort) }.map { $0.reasons.allSatisfy { isSetAside($0, leaving: o.leave) } } ?? isShut
        let isLater = leaving != nil && isDry && o.leave > now && hitch(o, calendar) == nil
        let same = good.filter { $0.want.id == o.want.id }, there = same.filter { $0.spot.key == o.spot.key }
        let later = hasItsTime(o) && !(isShut && isLater) ? nil : isLater ? o : isBusy ? nearest(there.isEmpty ? same : there, to: o, calendar) : (there.isEmpty ? same : there).min { $0.leave < $1.leave }
        // Off early, the plan is still for its own time, and nothing's been said about that.
        if leaving == nil, sky != nil { o.outlook?.asked = asked }
        // Whoever has heard about it isn't told again each time somebody looks.
        let isTheSame = storm.map { isBusy ? $0.clash == clash : $0.clash == nil && $0.reasons.isEmpty == isShut } ?? false, told = isTheSame ? storm?.told : nil
        stay(isWet ? inTheWay(weighed!.judged.reasons.map { ($0, start) }) : [], clash: isBusy ? clash : nil, for: start, after: later == nil ? [] : good, first: later, plan: o, isLeaving: leaving != nil, now: now, calendar, using: &random)
        storm?.later = later?.id; storm?.others = still; storm?.told = told
        if let later, !isLater, !isBusy { storm?.times = there.filter { calendar.isDate($0.leave, inSameDayAs: later.leave) }.sorted { $0.leave < $1.leave }.reduce(into: []) { some, one in if some.last?.leave != one.leave { some.append(one) } }.evenly(6) }
        if isWet, let sky { storm?.wet = Self.spell(sky, from: start, to: start + o.home.timeIntervalSince(o.leave), calendar) }
    }
    /// The rain that's in the way of a walk, from its first wet hour until the next dry one that day.
    private static func spell(_ sky: Sky, from start: Date, to end: Date, _ calendar: Calendar) -> Storm.Spell? {
        func isWet(_ hour: Sky.Hour) -> Bool { (hour.rainPct ?? 0) > Sky.limits.maxRainPct }
        guard let first = sky.hours.first(where: { $0.start < end && $0.end > start && isWet($0) }) else { return nil }
        let dry = sky.hours.first { $0.start > first.start && !isWet($0) }?.start
        return Storm.Spell(from: first.start, dry: dry.flatMap { calendar.isDate($0, inSameDayAs: start) ? $0 : nil })
    }
    /// Whether nobody has heard yet when they're open where the plan goes. A forecast that's still good is no reason to leave that open.
    public var isUnread: Bool { plan.map { $0.card == nil && $0.hasDoor } ?? false }
    /// What was up beside the plan when they chose.
    public var beside: [Outing] { storm?.others ?? others }
    /// The same walk with what the place says about itself by now. One to something that's on goes by when that starts, the way it goes by a table, and the table counts for more.
    private func heard(_ o: Outing, _ says: Deck, _ now: Date, _ calendar: Calendar) -> Outing {
        guard let card = says.card(o.spot, for: o.want) else { return o }
        var new = o; new.card = o.card?.renewed(by: card) ?? card
        if let rather = o.rather, let menu = says[o.spot]?.card.menu { if let its = menu.all.first(where: { $0.name == rather }) { new.card!.menu = .init(isWhole: false, all: [its], by: menu.by) } else { new.rather = nil } }
        guard let was = o.showing, let show = says.again(was, o.spot) else { return new }
        new.showing = show
        let leave = says.arrival(for: show, o.spot) - Double(o.minutes) * 60
        return show.isAllDay || show.starts == was.starts || leave <= now || hasItsTime(o) ? new : new.moved(to: leave, calendar)
    }
    /// What's in the way at the place itself: it's shut when they'd get there, it has closed for good, or what they go for was called off.
    enum Hitch: Equatable, Sendable { case shut, gone, off }
    /// Whoever has a table or an order there knows better than any page that they're open then. And whoever sets off when it suits them can wait at a door for ten minutes, but nobody's told to.
    func hitch(_ o: Outing, leaving: Date? = nil, _ calendar: Calendar) -> Hitch? {
        if closing(o.spot.key, o.card, o.leave) != nil, !isExpected(o) { return .gone }
        if o.showing?.state == .off { return .off }
        let then = leaving ?? o.leave, arrive = then + Double(o.minutes) * 60
        guard let doors = o.card?.doors(calendar.timeZone), !(isExpected(o) && abs(then.timeIntervalSince(o.leave)) < 1800) else { return nil }
        func isShut(_ then: Date) -> Bool { doors.at(then) == .shut && o.showing?.opensTheDoor(then) != true }
        return isShut(arrive) && (leaving == nil || isShut(arrive + 600)) ? .shut : nil
    }
    /// They have a table, a ticket or an order there.
    public func isExpected(_ o: Outing) -> Bool { !o.done.isEmpty || run.map { $0.id == o.id && !$0.isOff && ($0.booking == .booked || $0.order == .placed) } ?? false }
    /// Whether nobody's there if they leave for it then, as far as the place itself has said, back then or by now.
    public func isShut(_ o: Outing, leaving: Date? = nil, cards: [String: PlaceCard] = [:], now: Date, _ calendar: Calendar) -> Bool { hitch(heard(o, deck(cards, calendar.timeZone), now, calendar), leaving: leaving, calendar) != nil }
    /// What has landed on the plan since they said yes to it: whatever they'd be out for by now. Being back a little late for something isn't worth a word.
    public func clash(in busy: [DateInterval]) -> DateInterval? { plan.flatMap { landed(on: $0, in: busy).first } }
    /// The plan's own event isn't that, whoever put it there, nor is that of another walk. Neither is what they've said they'd go over.
    func landed(on o: Outing, in busy: [DateInterval]) -> [DateInterval] {
        func isSame(_ a: DateInterval, _ from: Date, _ to: Date) -> Bool { abs(a.start.timeIntervalSince(from)) < 60 && abs(a.end.timeIntervalSince(to)) < 60 }
        let own = allNoted.filter { $0.whose != .out }.map(\.entry)
        return busy.during(o.leave, o.home).filter { event in !own.contains { isSame(event, $0.from, $0.to) } && !(o.over ?? []).contains { isSame(event, $0.start, $0.end) } }
    }
    /// The time closest to the plan's own: later that day, or else earlier, or else the first on another one.
    private func nearest(_ times: [Outing], to plan: Outing, _ calendar: Calendar) -> Outing? {
        let that = times.filter { calendar.isDate($0.leave, inSameDayAs: plan.leave) }
        return that.filter { $0.leave > plan.leave }.min { $0.leave < $1.leave } ?? that.max { $0.leave < $1.leave } ?? times.min { $0.leave < $1.leave }
    }
    /// Something was asked for, ordered or held for it, by the helper or by themselves. No tap that doesn't show it may let go of that.
    public func isArranged(_ o: Outing) -> Bool { !o.done.isEmpty || o.asked != nil || run.map { $0.id == o.id && !$0.isOff && $0.isAsked } ?? false }
    /// Whether there's a table or a spot for it, by the helper or by themselves, or a friend who's there at that time. That's for then and not for later.
    private func hasItsTime(_ o: Outing) -> Bool { mate(on: o)?.isTheirs == true || o.asked != nil || o.done.contains { $0.to != .order } || run.map { $0.id == o.id && !$0.isOff && $0.mayHaveSeat } ?? false }
    private func weigh(_ sky: Sky, _ o: Outing, leaving: Date?) -> (judged: (reasons: [Sky.Reason], news: Sky.Alert?), start: Date, isInTheWay: Bool)? {
        let start = leaving ?? o.leave
        return sky.judge(from: start, to: start + o.home.timeIntervalSince(o.leave), comfort: rules.comfort).map { judged in (judged, start, !judged.reasons.allSatisfy { isSetAside($0, leaving: start) }) }
    }
    /// Whether the weather has something against leaving for it at that time that they haven't said "Go anyway" to. What nobody knows isn't in the way.
    public func isInTheWay(_ sky: Sky, of o: Outing, leaving: Date) -> Bool { weigh(sky, o, leaving: leaving)?.isInTheWay ?? false }
    /// They're off well before their time. What the runner is asked for is for now then, so its rule has to hold for now.
    public mutating func leaves(in sky: Sky, now: Date) {
        guard case .going(var o) = phase, !sky.objections(from: now, to: now + o.home.timeIntervalSince(o.leave)).isEmpty else { return }
        o.outlook?.mayOrder = false; phase = .going(o); callOffInThis()
    }
    /// They were about to leave when it came up.
    public var wasLeaving: Bool { storm?.isLeaving ?? false }
}
private extension Array {
    /// As many of them as there's room for, the first one always among them and the others spread over what's left.
    func evenly(_ most: Int) -> [Element] { count <= most ? self : (0..<most).map { self[$0 * (count - 1) / (most - 1)] } }
}
