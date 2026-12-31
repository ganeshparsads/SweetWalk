import Foundation

/// What someone has said suits them. A goal never beats one of these.
public struct Rules: Codable, Equatable, Sendable {
    public var longestWalk = 25
    public var afterDark = false
    /// Not out of the door before the first of these, and home by the second. In minutes since midnight.
    public private(set) var earliest = 8 * 60, latest = 20 * 60
    public var earliestHour: Int { get { earliest / 60 } set { earliest = newValue * 60 } }
    public var latestHour: Int { get { latest / 60 } set { latest = newValue * 60 } }
    /// The parts of the day somebody picked before they could say from when to when. They go on counting until one of the ends is moved.
    public var parts = Set(PartOfDay.allCases)
    /// From when to when they're out. For whoever picked parts of the day, that's from the start of the first to the end of the last.
    public var out: ClosedRange<Int> {
        get {
            let all = parts.map(\.minutes), first = max(earliest, all.map(\.lowerBound).min() ?? 0), last = min(latest, all.map(\.upperBound).max() ?? 1440)
            return first + Self.hours.apart <= last ? first...last : min(earliest, latest)...max(earliest, latest)
        }
        set { earliest = newValue.lowerBound; latest = newValue.upperBound; parts = Set(PartOfDay.allCases) }
    }
    /// They said morning and evening, and nothing in between.
    public var skipsTheAfternoon: Bool { parts == [.morning, .evening] }
    func first(on day: Date, _ calendar: Calendar) -> Date? { Self.time(earliest, on: day, calendar) }
    func last(on day: Date, _ calendar: Calendar) -> Date? { Self.time(latest, on: day, calendar) }
    /// The same from the first to the last of them, as they've set it.
    func out(on day: Date, _ calendar: Calendar) -> ClosedRange<Date>? { if let first = Self.time(out.lowerBound, on: day, calendar), let last = Self.time(out.upperBound, on: day, calendar), first < last { first...last } else { nil } }
    /// By the clock on the wall, also on a day that's an hour shorter.
    static func time(_ minutes: Int, on day: Date, _ calendar: Calendar) -> Date? { calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) }
    /// Whether they'd ever set off in that part of the day.
    func allows(_ part: Note.Part) -> Bool {
        let hours = part.minutes, last = latest - Int(Planner.closest / 60)
        return max(earliest, hours.lowerBound) < min(last, hours.upperBound) && parts.contains { $0.covers("time/\(part)") }
    }
    public var comfort = Comfort()
    public var pay: Pay = .foot
    /// The amounts on the slider, in cents: every five dollars up to $50, and every ten above that. Swytchcode has a line for each, and shared/runner.json has them too.
    public static let weeks = Array(stride(from: 500, through: 5000, by: 500)) + Array(stride(from: 6000, through: 20_000, by: 1000))
    /// What it is until they've picked another one. Nothing is spent before somebody has said how much.
    static let usualWeek = 0
    /// What practice plays with. No money is in it.
    static let practiceWeek = 1500
    /// Past this in seven days they're told what the week comes to, before they say yes. Swytchcode lets nothing through without that.
    public static let toldPast = 5000
    /// Whether the helper may order anything for them. Nil until they've said, and then it may not either.
    public var ordersAhead: Bool?
    private var spend: Int?
    /// The most it may order for in seven days, once it may.
    public var most: Int { spend ?? Self.usualWeek }
    /// The same as the helper and the rules hear it, so it's nothing for as long as they haven't turned it on. Whoever picks an amount has.
    public var week: Int { get { ordersAhead == true ? most : 0 } set { ordersAhead = newValue > 0; spend = newValue } }
    /// Whether that's a limit somebody can have: nothing at all, or whole dollars from the first step to the last.
    private static func isLimit(_ cents: Int) -> Bool { cents == 0 || cents % 100 == 0 && weeks[0]...weeks[weeks.count - 1] ~= cents }
    /// What was allowed before anybody picked an amount, in copies from before it started at nothing. Whoever had it on there keeps that.
    static let formerWeek = 1500
    /// Parts of the day somebody has just said no to, for the one look that follows. `Stall.limits` fills it in, and it's never saved.
    var spared: Set<Note.Part> = []
    /// Their first and last hour don't count for the walk that's being looked for, because they've said so. That isn't saved here either.
    var anyHour = false
    /// Neither does what's in their calendar, because they've picked a time that's full. That isn't saved either.
    var overCalendar = false
    private enum CodingKeys: String, CodingKey { case longestWalk, afterDark, earliest, latest, parts, comfort, pay, spend, ordersAhead }
    private enum Before: String, CodingKey { case earliestHour, latestHour }
    public init() {}

    /// Older saved files know nothing about the newer limits, and have to open anyway.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self), before = try decoder.container(keyedBy: Before.self), usual = Rules()
        longestWalk = try c.decodeIfPresent(Int.self, forKey: .longestWalk) ?? usual.longestWalk
        afterDark = try c.decodeIfPresent(Bool.self, forKey: .afterDark) ?? usual.afterDark
        earliest = try c.decodeIfPresent(Int.self, forKey: .earliest) ?? before.decodeIfPresent(Int.self, forKey: .earliestHour).map { $0 * 60 } ?? usual.earliest
        latest = try c.decodeIfPresent(Int.self, forKey: .latest) ?? before.decodeIfPresent(Int.self, forKey: .latestHour).map { $0 * 60 } ?? usual.latest
        parts = try c.decodeIfPresent(Set<PartOfDay>.self, forKey: .parts) ?? usual.parts
        comfort = try c.decodeIfPresent(Comfort.self, forKey: .comfort) ?? usual.comfort
        pay = try c.decodeIfPresent(Pay.self, forKey: .pay) ?? usual.pay
        spend = try c.decodeIfPresent(Int.self, forKey: .spend)
        // Older apps ordered for everybody who hadn't picked "Nothing", and nobody had to turn it on. Whoever had picked an amount stays on with it.
        ordersAhead = try c.decodeIfPresent(Bool.self, forKey: .ordersAhead) ?? spend.map { $0 > 0 }
        if let said = spend, !Self.isLimit(said) { ordersAhead = false; spend = nil }
        if ordersAhead == true, spend == nil { spend = Self.formerWeek }
    }
}

/// What the rules about what may go up need to know: of an outing, or of what a note says about one.
protocol Offerable { var wantID: UUID { get }; var minutes: Int { get }; func part(_ calendar: Calendar) -> Note.Part }
extension Outing: Offerable { var wantID: UUID { want.id }; func part(_ calendar: Calendar) -> Note.Part { Note.Part(leave, calendar) } }

public enum Planner {
    public enum Nothing: Equatable, Sendable { case nearby, time, weather(String) }
    /// "Soon" is within this long.
    static let soon: TimeInterval = 2 * 3600
    /// "Later today" starts after this long, so it's never the same as going now.
    static let later: TimeInterval = 45 * 60
    /// "Tonight" starts at this hour.
    static let evening = 17
    /// A day's two halves meet where the morning ends for whoever has said which parts of the day they like.
    static let noon = PartOfDay.morning.minutes.upperBound / 60

    /// `close` is when they'd want to be home.
    private struct Hours { var open, close: Date; var light: DateInterval? }
    /// When someone could be out on a day, before anything asks for less. Nil if the sun never rises and they stay in after dark.
    private static func hours(on day: Date, latitude: Double, longitude: Double, rules: Rules, from first: Date, calendar: Calendar, isNow: Bool = false) -> Hours? {
        guard var open = rules.first(on: day, calendar), var close = rules.last(on: day, calendar) else { return nil }
        // Home as late as it gets, and off this minute however early that is. When else to set off is up to `times`.
        if rules.anyHour { close += 86400; if isNow { open = first } }
        let light = Daylight.on(day, latitude: latitude, longitude: longitude, calendar: calendar)
        if !rules.afterDark {
            guard let light else { return nil }
            open = max(open, light.start); close = min(close, light.end)
        }
        return Hours(open: max(open, first), close: close, light: light)
    }
    /// Nobody's told to be out of the door sooner than this, unless they want to go now.
    private static let notice: TimeInterval = 15 * 60
    static func round(_ date: Date, up step: TimeInterval) -> Date { Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / step).rounded(.up) * step) }

    /// Every outing that could happen today, or tomorrow if today has none left. An ask can narrow that down to one or the other.
    /// Nothing at an hour that makes no sense for it, such as live music in the morning.
    /// Someone who named one place knows when it's open. If their day has none of the usual hours for it, they're offered the ones it has.
    public static func options(wants: [Want], spots: [UUID: [Spot]], sky: Sky, busy: [DateInterval], latitude: Double, longitude: Double,
                               rules: Rules, ask: Ask? = nil, now: Date, calendar: Calendar) -> Result<[Outing], NothingError> {
        possible(wants: wants, spots: spots, sky: sky, busy: busy, latitude: latitude, longitude: longitude, rules: rules, ask: ask, now: now, calendar: calendar, atAnyHour: false)
    }
    /// For places that are made up, in `sweetwalk-picks` and in tests. Nobody says when those are open, so they are at the usual hours. A look never comes through here.
    /// `atAnyHour` leaves the sense out. That's only for finding out what it's worth, in `sweetwalk-picks`.
    public static func possible(wants: [Want], spots: [UUID: [Spot]], sky: Sky, busy: [DateInterval], latitude: Double, longitude: Double,
                                rules usual: Rules, ask: Ask? = nil, now: Date, calendar: Calendar, atAnyHour: Bool) -> Result<[Outing], NothingError> {
        let rules = ask?.rules(usual) ?? usual, near = spots.mapValues { inReach($0, rules) }
        guard !reachable(wants, near).isEmpty else { return .failure(.init(why: .nearby)) }
        let around = Around(sky: sky, busy: busy, at: Dot(latitude, longitude), rules: rules, now: now, calendar: calendar, mayGuess: true)
        let days = chances(meant(ask?.when), wants, near, around, atAnyHour: atAnyHour)
        if let good = days.lazy.map({ $0.filter(\.isFine) }).first(where: { !$0.isEmpty }) { return .success(good.map(\.outing)) }
        return .failure(.init(why: days.joined().first { !$0.reasons.isEmpty }.map { .weather($0.reasons[0].words) } ?? .time))
    }

    /// Everything but the places that decides whether and when somebody can go.
    struct Around: Sendable {
        /// Nil when nobody knows. Then it's up to them, for what starts soon.
        var sky: Sky?
        var busy: [DateInterval], at: Dot, rules: Rules, now: Date, calendar: Calendar
        /// What the places say about themselves, as far as anybody knows by now.
        var cards = Deck()
        /// Also behind doors that nobody has said anything about. That's only for finding out whether it's worth asking about them, and never for what goes up.
        var mayGuess = false
    }
    /// A walk that could happen, and what the weather has against it.
    struct Chance: Sendable { var outing: Outing, reasons: [Sky.Reason], news: Sky.Alert?, makesSense: Bool; var isFine: Bool { reasons.isEmpty } }
    /// All of a day, what starts within two hours, what starts later than right away, what starts in the evening, this minute and no other, one half of a day, or what's left of it from a time on, in minutes since midnight. The evening belongs to the second half.
    enum Part: Equatable { case all, soon, later, tonight, now, beforeNoon, fromNoon, from(Int) }
    typealias Slot = (ahead: Int, part: Part)
    /// When they meant.
    static func meant(_ when: Ask.When?) -> [Slot] { switch when { case nil: [(0, .all), (1, .all)]; case .soon: [(0, .soon)]; case .laterToday: [(0, .later)]; case .tonight: [(0, .tonight)]; case .tomorrow: [(1, .all)]; case .tomorrowMorning: [(1, .beforeNoon)]; case .tomorrowAfternoon: [(1, .fromNoon)]; case .now: [(0, .now)]; case .tomorrowFrom(let first): [(1, .from(first))]; case .todayFrom(let first): [(0, .from(first))] } }
    /// Everything after that, as far as the forecast goes, and last what's sooner than they said. After one half of a day comes the other.
    /// Whoever has said the earliest they'd leave never gets anything before that, so there it's only the days that come after.
    static func after(_ when: Ask.When?) -> [Slot] {
        func days(from first: Int) -> [Slot] { (first...farthest).map { ($0, .all) } }
        return switch when { case nil: days(from: 2); case .soon: [(0, .later)] + days(from: 1); case .laterToday, .tonight: days(from: 1) + [(0, .soon), (0, .all)]; case .tomorrow: days(from: 2) + [(0, .all)]; case .tomorrowMorning: [(1, .fromNoon)] + days(from: 2) + [(0, .all)]; case .tomorrowAfternoon: [(1, .beforeNoon)] + days(from: 2) + [(0, .all)]; case .now: [(0, .soon), (0, .later)] + days(from: 1); case .tomorrowFrom: days(from: 2); case .todayFrom: days(from: 1) }
    }
    static let farthest = 6
    /// All of that, for whoever keeps a calendar.
    public static func span(from now: Date) -> DateInterval { DateInterval(start: now, duration: Double(farthest + 1) * 86400) }

    /// Where there is to go. Somebody to see is the point of a walk only when there's nothing else on it.
    private static func reachable(_ wants: [Want], _ near: [UUID: [Spot]]) -> [(Want, Spot)] {
        let people = wants.count { $0.kind == .person }
        return wants.filter { $0.kind != .person || people == wants.count }.flatMap { want in (near[want.id] ?? []).map { (want, $0) } }
    }
    /// From when to when somebody could set off in one of these, and each time in between that's worth offering.
    private struct Times { var day: Date, hours: Hours, open, last: Date, leaves: [Date]; var isTheirs: (Date) -> Bool }
    private static func times(_ slot: Slot, _ around: Around) -> Times? {
        let (ahead, part) = slot, rules = around.rules, calendar = around.calendar, now = around.now
        guard let day = calendar.date(byAdding: .day, value: ahead, to: now), let hours = hours(on: day, latitude: around.at.latitude, longitude: around.at.longitude, rules: rules, from: part == .now ? now : now + notice, calendar: calendar, isNow: part == .now) else { return nil }
        if part == .now { return Times(day: day, hours: hours, open: hours.open, last: hours.close, leaves: [now]) { _ in true } }
        var open = hours.open, last = part == .soon ? min(hours.close, now + soon) : hours.close
        if part == .later { open = max(open, now + later) }
        if part == .tonight, let evening = calendar.date(bySettingHour: evening, minute: 0, second: 0, of: day) { open = max(open, evening) }
        if case .from(let earliest) = part, let first = Rules.time(earliest, on: day, calendar) { open = max(open, first) }
        let isHalf = part == .beforeNoon || part == .fromNoon
        if isHalf, let noon = calendar.date(bySettingHour: noon, minute: 0, second: 0, of: day) { if part == .fromNoon { open = max(open, noon) } else { last = min(last, noon) } }
        // Home later than they usually are, and still off before that.
        if rules.anyHour, let late = rules.last(on: day, calendar) { last = min(last, late) }
        let step: TimeInterval = part == .all || isHalf ? 1800 : 900, steps = Array(stride(from: round(open, up: step), to: last, by: step))
        // Whoever comes from something else needs ten minutes until they're out of the door, and that's a good time too.
        let after = around.busy.map { round($0.end + [DateInterval].spare, up: 300) }.filter { open <= $0 && $0 < last }, all = after.isEmpty ? steps : Set(steps + after).sorted()
        // Someone who asks for "soon" means now, whatever part of the day they usually like, and tonight is tonight. Later today is one of those parts, unless there's none of them left.
        func isUsual(_ leave: Date) -> Bool { rules.parts.contains(.of(leave, calendar)) }
        let isRest = if case .from = part { ahead == 0 } else { part == .later }, isAsked = part == .soon || part == .tonight || isRest && !all.contains { isUsual($0) && $0 + shortest <= hours.close }
        return Times(day: day, hours: hours, open: open, last: last, leaves: isAsked ? all : all.filter(isUsual)) { isAsked || isUsual($0) }
    }
    /// What a short walk takes, there and back.
    static let shortest = Reach.aWalk * 120 + Outing.stay
    /// Just round the corner is a walk too, and that one can wait the longest.
    static let closest = Double(Stall.fewest) * 120 + Outing.stay
    /// The first and the last time to set off in one of these and be home by their hours. Nil when it's too late for even a short walk.
    static func window(_ slot: Slot, _ around: Around) -> ClosedRange<Date>? {
        guard let times = times(slot, around), let first = times.leaves.first(where: { $0 + shortest <= times.hours.close }) else { return nil }
        return first...(times.leaves.last { $0 + closest <= times.hours.close } ?? first)
    }
    /// The last time to set off in one of these with a short walk that still gets them home by their hours.
    static func latest(_ slot: Slot, _ around: Around) -> Date? { times(slot, around).flatMap { times in times.leaves.last { $0 + shortest <= times.hours.close } } }
    /// The same between their appointments, a stretch for each time there's room. None when there isn't any.
    static func windows(_ slot: Slot, _ around: Around) -> [ClosedRange<Date>] {
        guard let times = times(slot, around) else { return [] }
        func fits(_ leave: Date, _ walk: TimeInterval) -> Bool { leave + walk <= times.hours.close && around.busy.areFree(from: leave, to: leave + walk) }
        // Whatever they have on takes at least one of these times away, because even the shortest walk is longer than the steps are.
        let stretches = times.leaves.split { !fits($0, closest) }
        return stretches.compactMap { stretch in stretch.first { fits($0, shortest) }.map { $0...stretch.last! } }
    }

    /// Somewhere to go for something, with what it says about itself.
    private struct Place { let want: Want, spot: Spot, kind: Kind, hasDoor, isOnePlace: Bool, card: PlaceCard?, doors: PlaceCard.Doors? }

    /// What could happen in each of these. Only the light, the calendar, a door that nobody says is open, the hour and their own hours can keep something out of it. What the weather says about each is for others to judge.
    /// Every suggestion there is comes out of here, whichever way somebody asked for it, so this is the one place that decides about doors.
    static func chances(_ slots: [Slot], _ wants: [Want], _ near: [UUID: [Spot]], _ around: Around, atAnyHour: Bool = false) -> [[Chance]] {
        let people = wants.filter { $0.kind == .person }, rules = around.rules, calendar = around.calendar, now = around.now, busy = around.busy
        // Nobody is sent to a place that has closed for good.
        let reachable = reachable(wants, near).filter { around.cards[$0.1]?.card.isGone != true }
        let kinds = Dictionary(reachable.map { ($0.0.id, $0.0) }) { a, _ in a }.mapValues { (kind: $0.hoursLike, hasDoor: $0.hasDoor, isOnePlace: $0.isOnePlace) }
        let places = reachable.map { want, spot in Place(want: want, spot: spot, kind: kinds[want.id]!.kind, hasDoor: kinds[want.id]!.hasDoor, isOnePlace: kinds[want.id]!.isOnePlace || want.names(spot), card: around.cards.card(spot, for: want), doors: around.cards[spot]?.doors) }

        let days = slots.map { slot -> [Chance] in
            guard let times = times(slot, around) else { return [] }
            let part = slot.part, hours = times.hours, open = times.open, last = times.last
            let bills = places.map { $0.kind.hasShows ? around.cards.bill($0.spot, on: times.day, for: $0.kind) : .unsaid }
            var found: [Chance] = []
            func consider(_ place: Place, _ leave: Date, homeBy close: Date, _ showing: Showing? = nil) {
                guard !rules.spared.contains(Note.Part(leave, calendar)), times.isTheirs(leave) else { return }
                let want = place.want
                var outing = Outing(want: want, spot: place.spot, leave: leave, hour: around.sky?.hour(at: leave)); if part == .now { outing.isNow = true }
                outing.card = place.card; outing.showing = showing
                // Nobody is sent to a door unless somebody says that it's open, from when they get there for as long as they stay. Whoever plays there can say so, too.
                // On a holiday the hours of an ordinary week prove nothing. A park has no door, and whoever named one place knows best when it's open.
                // Hardly any movie theater says when it's open, and it is while films run. So one that nobody knows about comes up at the hours those usually do, and its card says that nobody knows.
                let opening = place.doors?.at(outing.arrive), isSaid = opening != nil && Holiday.on(outing.arrive, calendar) == nil
                let isOpen = opening != .shut && (isSaid || !place.hasDoor || place.isOnePlace || place.kind == .movies || around.mayGuess)
                guard isOpen || showing?.opensTheDoor(outing.arrive) == true else { return }
                outing.goes(by: hours.light)
                guard outing.home <= close else { return }
                // What they've said yes to going over isn't news later on.
                if rules.overCalendar { let over = busy.missed(from: leave, to: outing.home); outing.over = over.isEmpty ? nil : over } else { guard busy.areFree(from: leave, to: outing.home) else { return } }
                // A sunset is timed by the sun and a show by whoever plays, so those always make sense. That a bar is open at noon says nothing about a band.
                let isSure = showing?.isAllDay == false || opening != nil && !place.kind.hasShows
                let makesSense = atAnyHour || want.isSunset || place.kind.makesSense(outing.arrive, calendar, light: hours.light, isOpen: isSure)
                guard makesSense || place.isOnePlace else { return }
                var chance = Chance(outing: outing, reasons: [], news: nil, makesSense: makesSense)
                if let sky = around.sky {
                    // As far as nobody knows the weather, nobody's sent.
                    guard outing.hour != nil, let judged = sky.judge(from: leave, to: outing.home, comfort: rules.comfort) else { return }
                    chance.reasons = judged.reasons; chance.news = judged.news
                }
                found.append(chance)
                // Whoever's in this has been named or asked for, so they can come along on any of them, this minute as well.
                if want.kind != .person { found += people.map { who in var with = chance; with.outing.id = UUID(); with.outing.company = who.words; return with } }
            }
            if part == .now {
                guard open == now else { return [] }
                for (place, bill) in zip(places, bills) {
                    let arrive = now + Double(place.spot.minutes) * 60
                    guard place.want.isSunset else {
                        switch bill {
                        case .unsaid: consider(place, now, homeBy: hours.close)
                        case .sometime(let show): consider(place, now, homeBy: hours.close, show)
                        // It has to start while they're there, and not before that.
                        case .at(let shows): if let show = shows.first(where: { 0...Outing.stay ~= $0.starts.timeIntervalSince(arrive) }) { consider(place, now, homeBy: hours.close, show) }
                        }
                        continue
                    }
                    // The sun doesn't wait, so it has to go down while they're there.
                    guard rules.afterDark, let sunset = hours.light?.end, 0...Outing.stay ~= sunset.timeIntervalSince(arrive) else { continue }
                    consider(place, now, homeBy: max(hours.close, sunset + 5400))
                }
                return found
            }
            for leave in times.leaves {
                for (place, bill) in zip(places, bills) where !place.want.isSunset {
                    switch bill { case .unsaid: consider(place, leave, homeBy: hours.close); case .sometime(let show): consider(place, leave, homeBy: hours.close, show); case .at: continue }
                }
            }
            // A show starts when it starts, so the time to leave is worked out from that.
            for (place, bill) in zip(places, bills) {
                guard case .at(let shows) = bill else { continue }
                for show in shows {
                    let leave = around.cards.arrival(for: show, place.spot) - Double(place.spot.minutes) * 60
                    if leave >= open, leave < last { consider(place, leave, homeBy: hours.close, show) }
                }
            }
            // There ten minutes before the sun goes down, so always home after it.
            if rules.afterDark, let sunset = hours.light?.end {
                for place in places where place.want.isSunset {
                    let leave = round(sunset - Double(place.spot.minutes) * 60 - 15 * 60, up: 300)
                    if leave >= open, part != .soon || leave < now + soon, part != .beforeNoon || leave < last { consider(place, leave, homeBy: max(hours.close, sunset + 5400)) }
                }
            }
            return found
        }
        let sensible = Set(days.joined().filter(\.makesSense).map(\.outing.want.id))
        return days.map { $0.filter { $0.makesSense || !sensible.contains($0.outing.want.id) } }
    }
    /// Not round the corner, and not past their longest walk.
    public static func inReach(_ spots: [Spot], _ rules: Rules) -> [Spot] { spots.filter { $0.minutes >= 3 && $0.minutes <= rules.longestWalk } }
    public struct NothingError: Error, Equatable { public var why: Nothing; public init(why: Nothing) { self.why = why } }

    /// Whether the weather alone keeps someone in for what's left of today, even on the shortest walk. That day is free.
    public static func staysIn(sky: Sky, latitude: Double, longitude: Double, rules: Rules, now: Date, calendar: Calendar) -> Bool {
        guard let hours = hours(on: now, latitude: latitude, longitude: longitude, rules: rules, from: now + notice, calendar: calendar) else { return false }
        var leave = round(hours.open, up: 1800), stopped = false
        while leave + shortest <= hours.close {
            // Not knowing isn't bad weather, and neither is news.
            guard let judged = sky.judge(from: leave, to: leave + shortest, comfort: rules.comfort), !judged.reasons.isEmpty else { return false }
            stopped = true; leave += 1800
        }
        return stopped
    }

    /// The same thing is never offered two days running when there's anything else.
    static func fresh<O: Offerable>(_ options: [O], last: UUID?) -> [O] { let fresh = options.filter { $0.wantID != last }; return fresh.isEmpty ? options : fresh }

    /// Up to two more to choose from beside the first pick, each different in the way that matters for what was asked. `among` leaves out what doesn't go beside it, and `next` takes the best of what's left.
    static func others(besides pick: Outing, from options: [Outing], ask: Ask, goals: [Goal], been: Set<String>, _ calendar: Calendar, among: ([Outing]) -> [Outing] = { $0 }, next: ([Outing]) -> Outing?) -> [Outing] {
        var chosen = [pick]
        // After "in the mood for", what tells them apart is the way there. That goes for one thing. Beside something else, it's what they are.
        let isAboutTheWay = if case .want = ask { (chosen + options).allSatisfy { $0.want.isSameThing(as: pick.want) } } else { false }
        // Where somebody comes along on every one of them, that doesn't tell them apart either.
        let isForTwo = options.allSatisfy { $0.company != nil }
        func isDifferent(_ o: Outing) -> Bool {
            guard isAboutTheWay else { return !chosen.contains { $0.want.id == o.want.id } }
            if isForTwo { return !chosen.contains { $0.spot.key == o.spot.key } }
            return o.company != nil ? !chosen.contains { $0.company != nil } : !chosen.contains { $0.company == nil && $0.spot.key == o.spot.key }
        }
        // Two with the same words are one thing to whoever reads the board, so they aren't both on it while there's anything else. A joy such as "Books & art" has several kinds in it, and two libraries wait until every other kind is up.
        // Three plans are three ideas, too. More of the same, about as far and in the same part of the day, waits until there's nothing else, and so does the same place under other words.
        var describer = Describer(been: been, isWhole: true, calendar); let places = Dictionary(([pick] + options).map { ($0.id, describer.place($0)) }) { a, _ in a }
        func isSameIdea(_ a: Outing, _ b: Outing) -> Bool { places[a.id]!.company == places[b.id]!.company && a.spot.key == b.spot.key || places[a.id]!.isSameIdea(as: places[b.id]!) }
        func another(_ options: [Outing]) -> Outing? {
            let left = options.filter(isDifferent), new = left.filter { o in !chosen.contains { $0.want.hasSameWords(as: o.want) } }
            let some = among(new.isEmpty ? left : new), ideas = some.filter { o in !chosen.contains { isSameIdea($0, o) } }
            // Between movie theaters it's how much is known about them that counts, and not how far they are.
            return next(ideas.isEmpty || some.allSatisfy { $0.kind == .movies } ? some : ideas)
        }
        while chosen.count < 3, let one = another(options) { chosen.append(one) }
        // Goals nudge. If none of the three meets one and something could, it takes the last place.
        func fits(_ o: Outing) -> Bool { goals.contains { $0.fits(o, been: been) } }
        if !goals.isEmpty, !chosen.contains(where: fits) {
            let all = chosen; chosen = Array(all.prefix(2))
            if let nudged = another(options.filter(fits)) { chosen.append(nudged) } else { chosen = all }
        }
        // Whoever goes either way sees one of each, if there is one. It takes the last place that no goal needs.
        let all = chosen
        for spare in all.indices.dropFirst().reversed() where Set(chosen.map(\.way)).count == 1 && (!fits(all[spare]) || all.indices.contains { $0 != spare && fits(all[$0]) }) {
            chosen = all; chosen.remove(at: spare)
            if let other = another(options.filter { $0.way != pick.way }) { chosen.append(other) } else { chosen = all }
        }
        return Array(chosen.dropFirst())
    }

    /// Picks one.
    public static func choose(from options: [Outing], taste: Taste, been: Set<String>, last: UUID?, habits: [Swap] = [], calendar: Calendar, using random: inout some RandomNumberGenerator) -> Outing? {
        let options = surest(fresh(options, last: last), calendar)
        let features = options.map { Taste.features(of: $0, been: been, calendar: calendar) }
        let mood = taste.draw(using: &random, for: Set(features.joined()))
        let scores = zip(options, features).map { o, f in f.reduce(o.hasDoor && Holiday.on(o.arrive, calendar) != nil ? -Holiday.lean : 0) { $0 + mood[$1]! } }
        guard let best = scores.max() else { return nil }
        // Equal scores are common (12:00 or 12:30). Take the one closest to a habit it could replace, or any of them.
        let equal = zip(options, scores).filter { $0.1 >= best - 1e-9 }.map(\.0)
        func far(_ o: Outing) -> Double { habits.map { $0.distance(from: o.leave, calendar: calendar) }.min() ?? 0 }
        let closest = equal.map(far).min(), good = equal.filter { far($0) == closest }, ready = good.filter { $0.sale != nil }
        // Where everything else is as good, the helper can do something for them at one that takes orders.
        return (ready.isEmpty ? good : ready).randomElement(using: &random)
    }
}
