import Foundation

/// What a place says about itself: when it's open, what's on its menu, and what's on there. The helper finds that out before anything is suggested.
/// `shared/cards.json` has all there can be in it, and both sides are held to that.
public struct PlaceCard: Codable, Hashable, Sendable {
    /// There's never more than this of anything. What's over it isn't taken, and then nobody can say any more that it was all there is.
    public enum Most { static let places = 8, days = 8, stretches = 32, dishes = 60, shows = 20, ways = 4, name = 60, url = 300 }
    /// Who says so: the place on its own website, OpenStreetMap, which people keep up together, whoever sells the tickets, Square, where some restaurants take their orders, or Overture's open list of places, which says what has closed.
    public enum Source: String, Codable, Sendable { case site, map, tickets = "Ticketmaster", square, list = "Overture" }
    public struct Hours: Codable, Hashable, Sendable {
        public var by: Source
        /// Every stretch it's open, in order. None at all is a place that's shut on all of these days.
        var open: [Range<Time>]
    }
    /// When it's open on one day, from a restaurant's till at Square. That says nothing about any other day.
    struct Today: Codable, Hashable, Sendable { var day: Day, open: [Range<Time>] }
    public struct Dish: Codable, Hashable, Sendable {
        public var name: String, section: String? = nil, cents: Int? = nil
        /// Something about it has to be chosen first, like a filling. So nobody can have it with one tap.
        var choose: Bool? = nil
    }
    public struct Menu: Codable, Hashable, Sendable {
        /// All of it was read. Only then does something that isn't on it say anything.
        var isWhole: Bool, all: [Dish]
        /// Nil for their own website. From Square it's what they sell today, at today's price.
        var by: Source? = nil
    }
    public struct Show: Codable, Hashable, Sendable {
        public var name: String
        /// When only the day is known, that's its midnight.
        var starts: Time, ends: Time? = nil
        public var isAllDay = false
        /// Why nobody gets in any more.
        public enum Out: String, Codable, Sendable { case sold, off }
        public var state: Out? = nil
        var isOut: Bool { state != nil }
        public var cents: Int? = nil, url: String? = nil
    }
    public struct Program: Codable, Hashable, Sendable {
        public var by: Source
        /// All of these days were read. Only then does a day without anything say that nothing's on.
        var isWhole: Bool, all: [Show]
    }
    /// The number to ask somebody there at: the one on their own pages, or else the one people have put on OpenStreetMap.
    public struct Call: Codable, Hashable, Sendable {
        public var by: Source, number: Number
        /// Their own page says that they take texts.
        public var texts: Bool? = nil
    }

    /// The first of the eight days it's about, and the day somebody last read their pages.
    var day: Day
    public var read: Day
    /// None at all means that nobody says.
    public var hours: Hours?
    /// What their till says about that one day goes before what anybody wrote down about it.
    var today: Today?
    var menu: Menu?
    /// The helper can have an order made there. Only then may anybody offer that.
    var takes: Bool?
    /// And it wants to hear whether this app knows the page of such an order.
    var carts: Bool?
    var on: Program?
    /// Where they take orders, tables and sign-ups.
    var ways: [RunnerNews.Link] = []
    /// Where on their own website the menu is, and all of what's on. What isn't on a card is looked for there, and not from the front page.
    struct Pages: Codable, Hashable, Sendable { var menu: String?, shows: String? }
    var pages: Pages?
    var call: Call?
    /// Whether it's still there at all.
    var still: Still?
    /// Of a place nobody publishes anything about.
    init(day: Day) { self.day = day; read = day }
}

// MARK: - What a clock shows

extension PlaceCard {
    /// A day on the calendar, the way the file writes it: "2026-12-27".
    public struct Day: Codable, Hashable, Comparable, Sendable {
        /// The days since 1970 began.
        let number: Int
        private static let calendar: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; return c }()

        init(number: Int) { self.number = number }
        /// The day it is there at that moment. Somebody whose phone counts the years another way has the same days.
        public init(of date: Date, _ zone: TimeZone) { number = Int(((date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))) / 86400).rounded(.down)) }
        /// Nil unless it's written that way and there is such a day.
        init?(_ text: some StringProtocol) {
            guard let n = numbers(text, "-", [4, 2, 2]) else { return nil }
            let day = DateComponents(year: n[0], month: n[1], day: n[2])
            guard day.isValidDate(in: Self.calendar), let date = Self.calendar.date(from: day) else { return nil }
            number = Int(date.timeIntervalSince1970 / 86400)
        }
        var text: String {
            let c = Self.calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(number) * 86400))
            return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
        }
        public init(from decoder: any Decoder) throws { guard let day = Self(try decoder.singleValueContainer().decode(String.self)) else { throw Unreadable() }; self = day }
        public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(text) }
        public static func < (a: Self, b: Self) -> Bool { a.number < b.number }
        func ahead(_ days: Int) -> Self { Self(number: number + days) }
        /// Its first moment there.
        func starts(_ zone: TimeZone) -> Date { Time(day: self).moments(zone).lowerBound }
    }

    /// What a clock there shows: "2026-12-27T11:00". It says no zone, because whoever can walk there has the same one.
    public struct Time: Codable, Hashable, Comparable, Sendable {
        let day: Day
        /// Since midnight.
        let minute: Int

        init(day: Day, minute: Int = 0) { self.day = day; self.minute = minute }
        init?(_ text: String) {
            let parts = text.split(separator: "T", omittingEmptySubsequences: false)
            guard parts.count == 2, let day = Day(parts[0]), let n = numbers(parts[1], ":", [2, 2]), n[0] < 24, n[1] < 60 else { return nil }
            self.day = day; minute = n[0] * 60 + n[1]
        }
        var text: String { day.text + String(format: "T%02d:%02d", minute / 60, minute % 60) }
        public init(from decoder: any Decoder) throws { guard let time = Self(try decoder.singleValueContainer().decode(String.self)) else { throw Unreadable() }; self = time }
        public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(text) }
        public static func < (a: Self, b: Self) -> Bool { (a.day.number, a.minute) < (b.day.number, b.minute) }

        /// The moment that is. Where the clocks go back an hour comes twice, so then it's two. Where they go forward one is skipped, and it's over as soon as it would begin.
        func moments(_ zone: TimeZone) -> ClosedRange<Date> {
            let shown = Double(day.number) * 86400 + Double(minute) * 60
            func ahead(_ moment: Double) -> Double { Double(zone.secondsFromGMT(for: Date(timeIntervalSince1970: moment))) }
            // By the clocks as they were the day before, and as they are the day after.
            let either = [shown - ahead(shown - 86400), shown - ahead(shown + 86400)].sorted(), real = either.filter { $0 + ahead($0) == shown }
            let jump = real.isEmpty ? stride(from: either[0], through: either[1], by: 60).first { ahead($0) != ahead(either[0]) } ?? either[1] : 0
            return Date(timeIntervalSince1970: real.first ?? jump)...Date(timeIntervalSince1970: real.last ?? jump)
        }
    }
    struct Unreadable: Error {}
}
/// The numbers in "2026-12-27", if each has as many digits as it should and there's nothing else.
private func numbers(_ text: some StringProtocol, _ mark: Character, _ digits: [Int]) -> [Int]? {
    let parts = text.split(separator: mark, omittingEmptySubsequences: false)
    guard parts.map(\.utf8.count) == digits, parts.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }) else { return nil }
    return parts.compactMap { Int($0) }
}

// MARK: - Whether it's open

extension PlaceCard {
    enum Opening: Equatable, Sendable { case open(until: Date), shut }
    /// When it's open, as moments and not as what a clock shows. Working that out takes a while, so whoever asks often does it once.
    struct Doors: Sendable {
        let open: [Range<Date>], days: Range<Date>
        /// Whether it's open from when they get there for as long as they stay. Nil after the days anybody has read about.
        func at(_ arrive: Date, for stay: TimeInterval = Outing.stay) -> Opening? {
            if let now = open.first(where: { $0.lowerBound <= arrive && arrive + stay <= $0.upperBound }) { return .open(until: now.upperBound) }
            return days.contains(arrive) ? .shut : nil
        }
        /// When it opens next.
        func next(after now: Date) -> Date? { open.first { $0.lowerBound > now }?.lowerBound }
    }
    /// Nil when nobody says when it's open. Of an hour that comes twice nobody knows which one they mean, so it only counts once both have.
    func doors(_ zone: TimeZone) -> Doors? {
        guard hours != nil || today != nil else { return nil }
        let others = (hours?.open ?? []).filter { $0.lowerBound.day != today?.day }, all = (others + (today?.open ?? [])).sorted { $0.lowerBound < $1.lowerBound }
        let open = all.compactMap { stretch -> Range<Date>? in
            let from = stretch.lowerBound.moments(zone).upperBound, to = stretch.upperBound.moments(zone).lowerBound
            return from < to ? from..<to : nil
        }
        let first = hours == nil ? today!.day : day, days = hours == nil ? 1 : Most.days
        return Doors(open: open, days: first.starts(zone)..<Time(day: first.ahead(days)).moments(zone).upperBound)
    }
    /// Who says whether it's open then. Somebody who's there after midnight is still there on the evening before.
    func says(_ arrive: Date, _ zone: TimeZone) -> Source? {
        let isToday = today.map { today in
            today.day == Day(of: arrive, zone) || today.open.contains { $0.lowerBound.moments(zone).upperBound <= arrive && arrive < $0.upperBound.moments(zone).lowerBound }
        }
        return isToday == true ? still?.state == .away ? .list : .square : hours?.by
    }
}

extension PlaceCard {
    /// What's said there by now. Whatever nobody says any more was still said before, so that stays, with the day it's from and the days it's about.
    func renewed(by new: PlaceCard) -> PlaceCard {
        // A number and the way to a menu don't get old in a day, and they say nothing about when anything else was read.
        var new = new; new.call = new.call ?? call; new.pages = new.pages ?? pages
        // What a till says is about one day. After that it isn't true any more.
        let isSameDay = day == new.day, menu = menu?.by == .square && !isSameDay ? nil : menu, today = isSameDay ? today : nil
        // That it has closed goes for as long as nobody says anything else about it. Closed for now is only about that day.
        let still = still?.state == .away && !isSameDay || new.isConfirmed ? nil : still
        guard hours != nil && new.hours == nil || today != nil && new.today == nil || menu != nil && new.menu == nil || on != nil && new.on == nil || still != nil && new.still == nil else { return new }
        var both = new; both.day = min(day, new.day); both.read = min(read, new.read)
        both.hours = new.hours ?? hours; both.today = new.today ?? today; both.menu = new.menu ?? menu; both.on = new.on ?? on; both.still = new.still ?? still
        if new.menu == nil, menu != nil { both.takes = takes; both.carts = carts }
        return both
    }
}

// MARK: - Asking about places

/// Some places to read up on, and the day it is where they are. What somebody is after isn't in it, and neither is where they are.
public struct CardAsk: Codable, Equatable, Sendable {
    public let day: PlaceCard.Day, places: [RunnerAsk.Trip.Place]
    /// Every ask is sealed at the same length, and this much of one fits. That's more than eight places usually take.
    static let room = 2900

    /// As many of these as go into one ask. Nil when there's nothing to ask about.
    public init?(_ spots: [Spot], day: PlaceCard.Day) {
        var places: [RunnerAsk.Trip.Place] = []
        for place in spots.compactMap(RunnerAsk.Trip.Place.init(toRead:)).prefix(PlaceCard.Most.places) {
            guard let size = try? RunnerJSON.encoder.encode(places + [place]).count, size <= Self.room else { break }
            places.append(place)
        }
        guard !places.isEmpty else { return nil }
        self.day = day; self.places = places
    }
    /// The phone only ever writes one, and this is what it's held to: a word too many, and it isn't one.
    public init(from decoder: any Decoder) throws {
        struct Told: Decodable { var day: PlaceCard.Day, places: [[String: String]] }
        let told = try Told(from: decoder), said = try decoder.container(keyedBy: RunnerAsk.Name.self).allKeys.map(\.stringValue)
        places = try told.places.map { one in
            guard let name = one["name"], let area = one["area"], Set(one.keys).isSubset(of: ["name", "site", "area", "square"]), let place = RunnerAsk.Trip.Place(toRead: name, one["site"], area: area, one["square"]), place.name == name, place.site == one["site"], place.square == one["square"] else { throw PlaceCard.Unreadable() }
            return place
        }
        guard Set(said) == ["v", "do", "day", "places"], 1...PlaceCard.Most.places ~= places.count else { throw PlaceCard.Unreadable() }
        day = told.day
    }
}

extension RunnerAsk.Trip.Place {
    init?(toRead spot: Spot) { self.init(toRead: spot.name, spot.site, area: spot.at.area, spot.square) }
    /// As much of a place as it takes to find its hours. Nil without a name, or when it says more than about where it is.
    init?(toRead name: String, _ site: String?, area: String, _ square: String? = nil) {
        var short = name.split { $0.isWhitespace || $0.unicodeScalars.contains { $0.properties.generalCategory == .control } }.joined(separator: " ")
        while short.utf16.count > PlaceCard.Most.name { short.removeLast() }
        guard !short.isEmpty, Dot.isArea(area) else { return nil }
        self.init(name: short, site: site.flatMap(Self.bare), area: area)
        self.square = square.flatMap { Seller.isWord($0) ? $0 : nil }
    }
    /// A website up to its `?` or `#`: what comes after that can be about whoever opens it. The map lists some without their https.
    /// Nil when it isn't one, or has a name nobody could look up. The helper takes all of an ask or nothing, so one of those would leave the other seven without an answer.
    private static func bare(_ site: String) -> String? {
        guard var parts = URLComponents(string: site.contains("//") ? site : "//\(site)"), ["http", "https", nil].contains(parts.scheme?.lowercased()), parts.host?.wholeMatch(of: #/[\p{L}\p{M}\p{N}._-]+\.\p{L}[\p{L}\p{M}\p{N}-]*/#) != nil, parts.user == nil, parts.password == nil, parts.port == nil else { return nil }
        parts.scheme = parts.scheme ?? "https"; parts.query = nil; parts.fragment = nil; if parts.path.isEmpty { parts.path = "/" }
        return parts.string.flatMap { $0.utf16.count <= PlaceCard.Most.url ? $0 : nil }
    }
}
extension Dot {
    /// Rounded to about a kilometer, which is all the helper ever learns about where something is.
    var area: String { [latitude, longitude].map { String(format: "%.2f", $0) }.joined(separator: ",") }
    static func isArea(_ text: String) -> Bool { text.wholeMatch(of: #/-?[0-9]{1,2}(\.[0-9]{1,2})?,-?[0-9]{1,3}(\.[0-9]{1,2})?/#) != nil }
}

// MARK: - What comes back

/// What the helper answers, as it came. It was read off strangers' pages, so `cards` looks at all of it once more, and what doesn't hold up is left out.
public struct CardNews: Decodable, Sendable {
    fileprivate struct Hours: Codable, Equatable, Sendable { var by: String, open: [[String]] }
    fileprivate struct Dish: Codable, Equatable, Sendable { var name: String, `in`: String?, cents: Int?, choose: Bool? }
    fileprivate struct Show: Codable, Equatable, Sendable { var name, starts: String, ends: String?, cents: Int?, url: String?, allDay: Bool?, state: String? }
    fileprivate struct Menu: Codable, Equatable, Sendable { var whole: Bool?, by: String?, all: [ForNow<Dish>] }
    fileprivate struct Program: Codable, Equatable, Sendable { var whole: Bool?, by: String, all: [ForNow<Show>] }
    fileprivate struct Still: Codable, Equatable, Sendable { var `is`: String, by: String, at: [String]? }
    fileprivate struct Call: Codable, Equatable, Sendable { var by: String, number: [String], texts: Bool? }
    fileprivate struct Card: Decodable, Sendable {
        var read: String
        @ForNow var hours: Hours?
        @ForNow var today: [[String]]?
        @ForNow var menu: Menu?
        @ForNow var takes: Bool?
        @ForNow var carts: Bool?
        @ForNow var on: Program?
        @ForNow var ways: [ForNow<RunnerNews.Link>]?
        @ForNow var pages: PlaceCard.Pages?
        @ForNow var call: Call?
        @ForNow var still: Still?
    }
    /// There's nothing about that place, or there's something nobody can read, which isn't the same.
    private enum Told: Decodable, Sendable {
        case nothing, garbled, card(Card)
        init(from decoder: any Decoder) throws {
            if (try? decoder.singleValueContainer().decodeNil()) == true { self = .nothing } else { self = (try? Card(from: decoder)).map(Told.card) ?? .garbled }
        }
    }
    private var cards: [Told], more: Bool?
    /// Some haven't been read yet. The same ask a few seconds later can know more.
    public var isMore: Bool { more == true }

    /// One for each place, in the order they were asked about, or nil for one that nobody knows anything about yet. None at all if it isn't an answer to this.
    func cards(for ask: CardAsk) -> [PlaceCard?] {
        guard cards.count == ask.places.count else { return ask.places.map { _ in nil } }
        return cards.map { switch $0 { case .nothing: isMore ? nil : PlaceCard(day: ask.day); case .garbled: nil; case .card(let card): PlaceCard(card, ask.day) } }
    }
}

private extension PlaceCard {
    init?(_ told: CardNews.Card, _ day: Day) {
        guard let read = Day(told.read) else { return nil }
        self.init(day: day)
        // The helper can be a day ahead of them, and nobody has read anything tomorrow.
        self.read = min(read, day)
        hours = told.hours.flatMap { Hours($0, day) }; today = told.today.flatMap { Today($0, day) }; menu = told.menu.flatMap(Menu.init); on = told.on.flatMap { Program($0, day) }
        still = told.still.flatMap { Still($0.is, by: $0.by, at: $0.at) }
        ways = (told.ways ?? []).prefix(Most.ways).compactMap(\.wrappedValue).filter { $0.url.utf16.count <= Most.url }
        pages = told.pages
        call = told.call.flatMap(Call.init)
        // An order goes by the menu it's from, so without that one there's nothing to take.
        takes = told.takes == true && menu?.by == .square ? true : nil; carts = takes == true && told.carts == true ? true : nil
    }
    /// On one line, short, and without any way to reach somebody. Nil for a name that can't go on a board.
    static func name(_ text: String) -> String? {
        guard text.utf16.count <= Most.name, !text.contains(where: { $0.isNewline || "<>".contains($0) }), !text.contains(#/&#?\w+;/#) else { return nil }
        return Backed.line(text, atMost: Most.name)
    }
}
private extension PlaceCard.Hours {
    /// Either all of it adds up, or nobody knows. With a stretch left out it would be shut on a day when it's open.
    init?(_ told: CardNews.Hours, _ day: PlaceCard.Day) {
        guard let by = PlaceCard.Source(rawValue: told.by), [.site, .map].contains(by), told.open.count <= PlaceCard.Most.stretches, let open = Self.stretches(told.open, from: day.ahead(-1), to: day.ahead(PlaceCard.Most.days)) else { return nil }
        self.by = by; self.open = open
    }
    /// In order and apart from each other, or nothing.
    static func stretches(_ told: [[String]], from first: PlaceCard.Day, to last: PlaceCard.Day) -> [Range<PlaceCard.Time>]? {
        let all = told.map { $0.compactMap(PlaceCard.Time.init) }
        guard zip(told, all).allSatisfy({ $0.count == 2 && $1.count == 2 && $1[0] < $1[1] && $1[0].day >= first && $1[1].day <= last }), zip(all, all.dropFirst()).allSatisfy({ $0[1] < $1[0] }) else { return nil }
        return all.map { $0[0]..<$0[1] }
    }
}
private extension PlaceCard.Call {
    /// Only their own page can say that they take texts.
    init?(_ told: CardNews.Call) {
        guard let by = PlaceCard.Source(rawValue: told.by), [.site, .map].contains(by), let number = Number(told.number) else { return nil }
        self.by = by; self.number = number; texts = told.texts == true && by == .site ? true : nil
    }
}
private extension PlaceCard.Today {
    /// Each stretch begins on that day, and the last one can go on past midnight.
    init?(_ told: [[String]], _ day: PlaceCard.Day) {
        guard told.count <= PlaceCard.Most.stretches, let open = PlaceCard.Hours.stretches(told, from: day, to: day.ahead(1)), open.allSatisfy({ $0.lowerBound.day == day }) else { return nil }
        self.day = day; self.open = open
    }
}
private extension PlaceCard.Dish {
    init?(_ told: CardNews.Dish) {
        guard let name = PlaceCard.name(told.name) else { return nil }
        let section = told.in.flatMap(PlaceCard.name)
        guard section != nil || told.in == nil else { return nil }
        // Nothing on a menu is free, or a thousand dollars. Then it's some other number.
        self.name = name; self.section = section; cents = told.cents.flatMap { 1..<100_000 ~= $0 ? $0 : nil }; choose = told.choose == true ? true : nil
    }
}
private extension PlaceCard.Menu {
    init?(_ told: CardNews.Menu) {
        all = told.all.prefix(PlaceCard.Most.dishes).compactMap { $0.wrappedValue.flatMap(PlaceCard.Dish.init) }
        isWhole = told.whole == true && all.count == told.all.count; by = told.by == PlaceCard.Source.square.rawValue ? .square : nil
        guard !all.isEmpty else { return nil }
    }
}
private extension PlaceCard.Show {
    init?(_ told: CardNews.Show, _ day: PlaceCard.Day) {
        let isAllDay = told.allDay == true, starts = isAllDay ? PlaceCard.Day(told.starts).map { PlaceCard.Time(day: $0) } : PlaceCard.Time(told.starts)
        guard let name = PlaceCard.name(told.name), let starts, day..<day.ahead(PlaceCard.Most.days) ~= starts.day else { return nil }
        self.name = name; self.starts = starts; self.isAllDay = isAllDay
        // Something that's over before it begins has an end nobody knows.
        ends = isAllDay ? nil : told.ends.flatMap(PlaceCard.Time.init).flatMap { starts < $0 && $0.day <= starts.day.ahead(1) ? $0 : nil }
        // Whatever else they say about it, it isn't that anybody can walk in.
        state = told.state.map { Out(rawValue: $0) ?? .off }
        cents = told.cents.flatMap { 0..<1_000_000 ~= $0 ? $0 : nil }; url = told.url.flatMap { $0.utf16.count <= PlaceCard.Most.url ? $0 : nil }
    }
}
private extension PlaceCard.Program {
    init?(_ told: CardNews.Program, _ day: PlaceCard.Day) {
        guard let by = PlaceCard.Source(rawValue: told.by), [.site, .tickets].contains(by) else { return nil }
        self.by = by; all = told.all.prefix(PlaceCard.Most.shows).compactMap { $0.wrappedValue.flatMap { PlaceCard.Show($0, day) } }.sorted { $0.starts < $1.starts }
        isWhole = told.whole == true && all.count == told.all.count
    }
}
