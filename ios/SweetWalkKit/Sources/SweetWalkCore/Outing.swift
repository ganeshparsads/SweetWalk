import Foundation

public struct Spot: Codable, Hashable, Sendable {
    public var name: String
    public var latitude, longitude: Double
    /// One way.
    public var minutes: Int
    @Added public var way: Way = .foot
    /// Its own website, as the map lists it.
    public var site: String?
    /// Where that is, on one line, as the map writes it. It's for their own calendar and goes nowhere else.
    public var address: String?
    /// What the helper knows it by, if it takes orders through Square.
    public var square: String?
    public init(name: String, latitude: Double, longitude: Double, minutes: Int, way: Way = .foot, site: String? = nil, address: String? = nil) {
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines); self.latitude = latitude; self.longitude = longitude; self.minutes = minutes; self.way = way; self.site = site; self.address = address
    }
    public var at: Dot { Dot(latitude, longitude) }
    public var key: String { "\(name)@\((latitude * 1000).rounded() / 1000),\((longitude * 1000).rounded() / 1000)" }
}

public struct Outing: Codable, Hashable, Identifiable, Sendable {
    /// Time allowed at the other end before walking home.
    public static let stay: TimeInterval = 20 * 60

    public var id: UUID
    public var want: Want
    public var company: String?
    public var spot: Spot
    public var leave: Date
    /// The hour they leave in. Nil when nobody knows the weather, and then nothing is said about it.
    public var hour: Sky.Hour?
    /// It ends after sunset. Nil on plans saved before anyone asked.
    public var dark: Bool?
    /// It starts before sunrise. Nil if it doesn't, and on plans saved before anyone asked.
    @ForNow public internal(set) var isBeforeSunrise: Bool?
    /// The streets it takes.
    public var trail: Trail?
    /// What's worth it there, best first.
    @Added public var tips: [Tip] = []
    /// What the advice said for it, if it's the one that was advised.
    @ForNow public var why: [Advice.Because]?
    /// What the forecast had to say about it. Plans from before that was kept don't have one, so it's asked for again.
    @ForNow public var outlook: Sky.Outlook?
    /// Why it isn't quite what was asked for, if it isn't.
    @ForNow public var miss: Miss?
    /// What they said about the pages of the place they opened from here. It's part of the plan, so it goes wherever the plan goes.
    @ForNow public internal(set) var told: [Told]?
    /// What the place says about itself, once anybody has looked that up. Its menu is only what they're after, so a whole one with nothing on it doesn't have that.
    @ForNow public internal(set) var card: PlaceCard?
    /// What they've picked from that menu themselves. It stays that, whatever else there comes closer to what they were after.
    @ForNow var rather: String?
    /// What's on there. Then that's what the walk is for, and it's timed by it.
    @ForNow public internal(set) var showing: Showing?
    /// What else they have on then, and go all the same. It's only when that is, and it stays on this phone.
    @ForNow public internal(set) var over: [DateInterval]?
    /// The minutes are from about where they were, because nobody could ask where they are.
    @ForNow public internal(set) var isRough: Bool?
    /// It goes somewhere on their wish list, and the board says so.
    @ForNow public internal(set) var isListed: Bool?
    /// A guest said yes to it, so nothing has been learned from that yet. It goes into the walk's own record once they're there.
    @ForNow var isUntaught: Bool?
    /// What the helper orders by itself for this walk, as it stood on the card when they said they'd go. Nil when nothing did, and then it asks. See `Permit.swift`.
    @ForNow public internal(set) var stood: Stood?
    /// It was planned for them, and they've never said that they'd go. So nobody asks when it's gone by, and it can be another one when it doesn't fit any more.
    @ForNow public internal(set) var isPlanned: Bool?
    /// Where they typed that they are, when the look that found it started there. The way there starts from the same place, also when the app was closed in between. It stays on this phone.
    @ForNow public internal(set) var from: Whereabouts?
    /// They've said both how far and what for, and it's only one of the two.
    @ForNow public internal(set) var gives: Half?
    /// They've said the earliest they'd leave, and this is why it's later than that there. Nil when it isn't, and when nobody knows why.
    @ForNow public internal(set) var waits: Waits?
    /// They wanted something different, and this is a kind they've never picked.
    @ForNow public internal(set) var isUnpicked: Bool?
    /// Whoever was asked to help choose didn't answer in time, so the phone chose this one by itself.
    @ForNow public internal(set) var isByPhone: Bool?
    /// The coach had it in mind, so it's marked with the coach's shoe wherever it goes from here. It stays on this phone.
    @ForNow public internal(set) var isCoached: Bool?
    /// It's the last of fewer than three, and this is what else was looked into. Nobody looks at it once there's a plan.
    @ForNow public internal(set) var dropped: [Dropped]?
    /// What they called it when they asked, where the kind of place it leads to goes by other words: "live music", and not "a small stage".
    @ForNow public internal(set) var called: String?
    /// It's for right away. Until they've tapped "Let's go" it leaves whenever somebody looks at it.
    @ForNow var isNow: Bool?
    public var goesNow: Bool { isNow == true }
    /// They leave in less than two hours. Before that nobody needs the way there yet.
    public func isSoon(_ now: Date) -> Bool { leave.timeIntervalSince(now) < Planner.soon }
    public func asOf(_ now: Date) -> Outing { guard goesNow, leave < now else { return self }; var o = self; o.leave = now; return o }
    /// The same walk at another time. Whether it's dark by then goes with it. What the forecast said was about the time before, so nothing of that is said until somebody has looked again.
    func moved(to then: Date, _ calendar: Calendar) -> Outing {
        var o = self; o.leave = then; o.isNow = nil; o.waits = nil
        o.goes(by: Daylight.on(then, latitude: spot.latitude, longitude: spot.longitude, calendar: calendar))
        o.hour = nil; o.outlook = .init(asked: .distantPast, mayOrder: outlook?.mayOrder ?? false)
        // What they went over was at the old time.
        o.over = over.map { $0.missed(from: o.leave, to: o.home) }.flatMap { $0.isEmpty ? nil : $0 }
        // It's only for what's on there if they're there when that starts. With a table that can be a while after they've sat down.
        if let show = showing, !show.isAllDay, !(0...7200 ~= show.starts.timeIntervalSince(o.arrive)) { o.showing = nil }
        return o
    }
    /// Whether the sun is up when they leave, and still up when they're home.
    mutating func goes(by light: DateInterval?) { dark = light.map { home > $0.end }; isBeforeSunrise = light.flatMap { leave < $0.start ? true : nil } }
    /// The limits of their own that are all that's in the way of what they asked for. Nil when there's anything else, or nothing.
    public var lift: Lift? { miss?.lifts }
    /// A warning has moved it, and that's theirs to judge. What the service calls extreme isn't. With a limit of their own in the way as well, one tap on that is closer to what they asked for.
    public var mayGoAnyway: Bool { lift == nil && miss?.warned.map { !$0.reasons.contains(where: \.isFinal) } ?? false }
    /// They've said the earliest they'd leave, nothing fits after that on that day, and this is the next one.
    public var isAfterTheirTime: Bool { if case .time(let when?, _)? = miss?.inside { when.earliest != nil } else { false } }

    public init(id: UUID = UUID(), want: Want, company: String? = nil, spot: Spot, leave: Date, hour: Sky.Hour?, dark: Bool? = nil) {
        self.id = id; self.want = want; self.company = company; self.spot = spot; self.leave = leave; self.hour = hour; self.dark = dark
    }

    /// Who it's with, whether they're the point or coming along.
    public var friend: String? { company ?? (want.kind == .person ? want.words : nil) }

    public var minutes: Int { spot.minutes }
    public var way: Way { spot.way }
    public var arrive: Date { leave + Double(minutes) * 60 }
    /// When they turn back. That's when what's on is over, if anybody says when that is.
    public var turn: Date { max(arrive + Self.stay, showing.flatMap { $0.isAllDay ? nil : $0.ends ?? $0.starts + Self.stay } ?? arrive) }
    public var home: Date { turn + Double(minutes) * 60 }
    /// How long they're there. It's reckoned between the times the way a clock shows them, so the way there, this and the way back always give the time they read on the board.
    public var minutesThere: Int {
        func onTheClock(_ date: Date) -> Int { Int((date.timeIntervalSince1970 / 60).rounded(.down)) }
        return onTheClock(home) - onTheClock(leave) - 2 * minutes
    }
    /// Nobody says how long what's on takes, so nobody knows when they'd be home.
    public var hasOpenEnd: Bool { showing.map { $0.isAllDay || $0.ends == nil } ?? false }
    /// What it's for, wherever that's read: in their own words when they've asked for it, and otherwise by what's on the list.
    public var words: String { called ?? want.words }
    /// What it's for, which is what its color says. Two walks for food are both honey.
    public var purpose: Purpose { .of(want) }
    public var paint: Paint { purpose.paint }
}

/// What keeps somebody from leaving as early as they said they would. Each comes with when that's over.
public enum Waits: Codable, Hashable, Sendable {
    /// They open then.
    case shut(Date)
    case weather(Sky.Reason, Date)
    /// Something in their calendar. It's only when that ends, and it stays on this phone.
    case busy(Date)
    case dark(Date)
}

/// What was asked for isn't to be had, and this is what comes closest to it. The board says which it is, in one line.
public indirect enum Miss: Codable, Hashable, Sendable {
    /// There's none of it within the limit, and there is something like it. In their own words, if those can be said that way.
    case near(String?, within: Int)
    /// They want it somewhere else, and there's no other place for it close by.
    case other(String?)
    /// The same for everything on their list.
    case list(within: Int)
    /// It isn't on their list, and something else on it may be close by too.
    case unlisted
    /// There's nothing at all within the limit. `isOther` says that there is, and they want something else.
    case far(within: Int, isOther: Bool = false)
    /// There's something within the limit, and never a good time for it.
    case unfit(within: Int)
    /// Nothing fits the time they meant. That's today or tomorrow if they didn't say. `isOther` is for somebody who wants another time.
    case time(Ask.When?, isOther: Bool = false)
    /// They've tapped a gap in their day, and nothing fits in that one. What goes up is the closest to it.
    case gap(ClosedRange<Date>)
    /// Nothing can be left for this minute, and this is why. Where nobody knows why, it's `time`.
    case now(Hurdle)
    /// The same for something they named: this is the next good time for it. Nil when nobody knows why, or what to call it.
    case next(String?, Hurdle?)
    /// It's near, and there's never a good time for it, or no other.
    case never(String?, isOther: Bool = false)
    /// They asked for something better, and there's nothing of the kind, so this was up before.
    case again(Taste.Reason)
    /// There's no forecast for the time they meant, so this is for now.
    case unknown(Ask.When)
    /// The map didn't answer about all of it, so nobody can say there's none.
    case unsure
    /// No door there is for it is surely open at the time they meant. Either the places say so themselves, or we don't know of any that is. `next` is when the first of them opens. `isOther` says that this is something else.
    case shut(Sought, Ask.When?, next: Date?, isOther: Bool = false)
    /// The same for what's on: they're there, and nobody plays.
    case quiet(Sought, Ask.When?, next: Date?, isOther: Bool = false)
    /// It is what they asked for, and somebody has said when it's on. Only limits of their own are in the way: they'd be home after dark or past the hour they're usually home by, or they'd set off before the one they usually do. A yes to it is a yes to that, for this walk.
    /// What's inside is why it isn't at the time they meant. Nil when it is.
    case plays(Miss?, isDark: Bool = false, after: Date? = nil, before: Date? = nil)
    /// Only the dark is in the way of what they asked for, and home before that is a limit of their own. What's inside is what's true besides.
    case dark(Miss)
    /// The same early in the day: what there is starts before sunrise, and none of it ends after sunset.
    case beforeSunrise(Miss)
    /// The same for the hour they're usually home by, and for the one they usually don't set off before. With `dark` round it, it's both.
    case late(Date, Miss), early(Date, Miss)
    /// The weather service warns of something, and without that they'd have left at this time, for the same place. This is the first good time after it. The gravest comes first, and what's inside is what's true besides.
    case warned([Sky.Reason], Date, Miss?)
    /// It's somebody they want to see. What's inside is true of the two of them, and it's said about them: there's no such thing as "no Maya".
    case seeing(String, Miss)

    /// What they were after: something they named, if there's a way to say it, what's on their list, or anything at all. `open` is something that has to be open late, or that we couldn't find the hours of. Then it's only about what we know of. `openNear` is that for whoever has named nothing.
    /// `known` is that for what's on at certain hours, by the words they have for it. `ahead` says that we know of none in the next seven days either.
    public enum Sought: Codable, Hashable, Sendable { case it(String?), list, all, open, openNear, known(String?, ahead: Bool = false) }
    /// What keeps somebody in who'd like to go now.
    public enum Hurdle: Codable, Hashable, Sendable {
        /// It gets dark then. Nil if it is.
        case dark(Date?)
        /// Something's in their calendar, from then on or until then.
        case busy(Date), busyUntil(Date)
        /// It's no hour for what they named, before then or after then, or there's nothing to see there in the dark.
        case tooEarly(Date), tooLate(Date), tooDark
    }
    /// Which of their own limits are in the way.
    var lift: Lift {
        switch self {
        case .dark(let miss), .beforeSunrise(let miss): var all = miss.lift; all.dark = true; return all
        case .late(_, let miss), .early(_, let miss): var all = miss.lift; all.hours = true; return all
        case .seeing(_, let miss): return miss.lift
        case .warned(_, _, let miss): return miss?.lift ?? Lift()
        default: return Lift()
        }
    }
    public var lifts: Lift? { lift == Lift() ? nil : lift }
    /// What's true besides those.
    var inside: Miss { switch self { case .dark(let miss), .beforeSunrise(let miss), .late(_, let miss), .early(_, let miss), .seeing(_, let miss): miss.inside; case .warned(_, _, let miss?): miss.inside; default: self } }
    /// The warning that has moved it, with everything else that's in the way then, and when that would have been.
    var warned: (reasons: [Sky.Reason], leave: Date)? { switch self { case .warned(let reasons, let leave, _): (reasons, leave); case .seeing(_, let miss): miss.warned; default: nil } }
}

/// What doesn't count for one walk, because they've just said so: being home before dark, the hours they're usually out, and what's in their calendar.
public struct Lift: Codable, Hashable, Sendable {
    public var dark: Bool, hours: Bool, calendar: Bool
    public init(dark: Bool = false, hours: Bool = false, calendar: Bool = false) { self.dark = dark; self.hours = hours; self.calendar = calendar }
    /// Older files know nothing about the calendar.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        dark = try c.decode(Bool.self, forKey: .dark); hours = try c.decode(Bool.self, forKey: .hours); calendar = try c.decodeIfPresent(Bool.self, forKey: .calendar) ?? false
    }
    func with(_ other: Lift) -> Lift { Lift(dark: dark || other.dark, hours: hours || other.hours, calendar: calendar || other.calendar) }
    func off(_ rules: Rules) -> Rules { var rules = rules; if dark { rules.afterDark = true }; if hours { rules.anyHour = true }; if calendar { rules.overCalendar = true }; return rules }
}

/// Small, fast and repeatable, so every random choice can be tested.
public struct SplitMix: RandomNumberGenerator, Sendable {
    var state: UInt64
    public init(_ seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
