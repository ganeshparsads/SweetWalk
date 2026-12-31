import Foundation

/// All a phone says when it asks for help choosing: what gets somebody out, in words that are the same for everybody, and the kinds of place it could send them.
/// Every word in it is a case of an enum, and what somebody typed only gets in as a `Wish`, without names, numbers and addresses. `shared/note.json` has the same words,
/// and the phone, the runner and Cloudflare are all tested against it. Which place is which stays on the phone, and so does what it's called.
public struct Note: Equatable, Sendable {
    public enum Part: String, Codable, CaseIterable, Sendable {
        case morning, midday, afternoon, evening
        public init(_ date: Date, _ calendar: Calendar) { self = switch calendar.component(.hour, from: date) { case ..<11: .morning; case ..<14: .midday; case ..<17: .afternoon; default: .evening } }
        /// The same, in minutes since midnight.
        var minutes: ClosedRange<Int> { switch self { case .morning: 0...660; case .midday: 660...840; case .afternoon: 840...1020; case .evening: 1020...1440 } }
    }
    public enum Day: String, Codable, CaseIterable, Sendable { case weekday, weekend }
    public enum Air: String, Codable, CaseIterable, Sendable {
        case dry, damp, hot, cold
        /// How it is over all the hours they could go. From the same chance of rain on, a sign stops saying it's dry.
        init(_ hours: [Sky.Hour]) {
            func mean(_ all: [Double]) -> Double { all.isEmpty ? 0 : all.reduce(0, +) / Double(all.count) }
            let warm = mean(hours.compactMap(\.tempF)), rain = mean(hours.map { $0.rainPct ?? 100 })
            self = rain > 20 ? .damp : warm >= 82 ? .hot : warm <= 45 ? .cold : .dry
        }
    }
    public enum Far: String, Codable, CaseIterable, Sendable { case short, middle, long; public init(_ minutes: Int) { self = minutes <= 10 ? .short : minutes <= 20 ? .middle : .long } }
    /// On the server and to the large model a run is on foot, like a walk. Nobody there needs to know more, and nothing else would be taken.
    public enum Way: String, Codable, CaseIterable, Sendable { case foot, bike }
    public enum Known: String, Codable, CaseIterable, Sendable { case new, known }
    public enum Company: String, Codable, CaseIterable, Sendable { case alone, together }
    /// How long it's still open once they get there. An hour that's written down would say more about the place than anybody needs.
    public enum Till: String, Codable, CaseIterable, Sendable {
        case soon, later, late
        init(_ left: TimeInterval) { self = left <= 75 * 60 ? .soon : left < 5 * 3600 ? .later : .late }
    }
    /// Whether the place says itself that it's open then, or nobody knows.
    public enum Sure: String, Codable, CaseIterable, Sendable { case confirmed, unconfirmed }
    /// The habit a sign takes the place of: of several, the one that's closest in the day. One they typed themselves is only ever "something else".
    public enum Instead: String, Codable, CaseIterable, Sendable {
        case orderingIn = "ordering in", driving, scrolling, stayingAtMyDesk = "staying at my desk", tv = "TV", somethingElse = "something else"
        init(_ swap: Swap) { self = Self(rawValue: swap.habit) ?? .somethingElse }
    }
    /// Something about an outing that suits them, or doesnt. These are the ends of what `Taste` calls its beliefs.
    public enum Trait: String, Codable, CaseIterable, Sendable { case morning, midday, afternoon, evening, short, middle, long, new, known, alone, together, foot, bike }

    public struct About: Codable, Equatable, Sendable {
        public var day: Day, part: Part, sky: Air, instead: Instead?
        public var out, not: [Kind], suits, doesnt: [Trait], lately: [Kind]
        /// What they typed that these places were found for. Only what has been read, so nothing in here goes for the first time.
        public var wishes: [Wish]?
        public init(day: Day, part: Part, sky: Air, instead: Instead? = nil, out: [Kind] = [], not: [Kind] = [], suits: [Trait] = [], doesnt: [Trait] = [], lately: [Kind] = [], wishes: [Wish]? = nil) {
            self.day = day; self.part = part; self.sky = sky; self.instead = instead; self.out = out; self.not = not; self.suits = suits; self.doesnt = doesnt; self.lately = lately; self.wishes = wishes
        }
    }
    /// Somewhere they could go, without saying where.
    public struct Place: Codable, Hashable, Sendable {
        public var kind: Kind, far: Far, part: Part, known: Known, company: Company, way: Note.Way
        /// The kind once more, as closely as the list of places has it: an antique shop, and not just a shop.
        public var spot: Venue?
        /// Both are nil where there's no door, and in a note for somebody who only said yes to the first, shorter one.
        public var till: Till?, sure: Sure?
        public init(kind: Kind, far: Far, part: Part, known: Known, company: Company, way: Note.Way, spot: Venue? = nil, till: Till? = nil, sure: Sure? = nil) {
            self.kind = kind; self.far = far; self.part = part; self.known = known; self.company = company; self.way = way; self.spot = spot; self.till = till; self.sure = sure
        }
        init(_ o: Outing, _ kind: Kind, been: Set<String>, _ calendar: Calendar) {
            self.init(kind: kind, far: Far(o.minutes), part: Part(o.leave, calendar), known: been.contains(o.spot.key) ? .known : .new, company: o.company == nil && o.want.kind != .person ? .alone : .together, way: o.way == .bike ? .bike : .foot)
        }
        /// The way the first, shorter note said it.
        var short: Self { var it = self; (it.spot, it.till, it.sure) = (nil, nil, nil); return it }
        /// Always the same order, whatever the phone thinks of them.
        var name: String { [kind.rawValue, far.rawValue, part.rawValue, known.rawValue, company.rawValue, way.rawValue, spot?.search ?? "", till?.rawValue ?? "", sure?.rawValue ?? ""].joined(separator: "|") }
    }

    public static let most = (out: 8, not: 8, suits: 6, doesnt: 6, lately: 3, places: 12, because: Advice.most, wishes: 3)
    public let about: About, places: [Place]
    /// Nil for anything the other end would refuse: one place is nothing to choose from, and neither is the same one twice.
    public init?(_ about: About, _ places: [Place]) {
        let most = Self.most
        guard (2...most.places).contains(places.count), Set(places).count == places.count, about.out.count <= most.out, about.not.count <= most.not,
              about.suits.count <= most.suits, about.doesnt.count <= most.doesnt, about.lately.count <= most.lately,
              about.wishes.map({ (1...most.wishes).contains($0.count) && Set($0).count == $0.count }) ?? true else { return nil }
        self.about = about; self.places = places
    }
    /// The message, exactly as it goes.
    public var json: String { String(decoding: (try? RunnerJSON.encoder.encode(RunnerAsk.choose(self))) ?? Data(), as: UTF8.self) }
    /// The same, with each place on a line of its own, so it can be read. Put together again, it's the message to the letter.
    public var lines: [String] {
        let parts = json.components(separatedBy: "},{"), last = parts.count - 1
        return parts.enumerated().map { ($0 == 0 ? "" : "{") + $1 + ($0 == last ? "" : "},") }
    }
}

extension Note: Codable {
    private enum Keys: String, CodingKey { case about = "note", places }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let note = Self(try c.decode(About.self, forKey: .about), try c.decode([Place].self, forKey: .places)) else { throw DecodingError.dataCorruptedError(forKey: .places, in: c, debugDescription: "Too few or too many") }
        self = note
    }
    public func encode(to encoder: any Encoder) throws { var c = encoder.container(keyedBy: Keys.self); try c.encode(about, forKey: .about); try c.encode(places, forKey: .places) }
}

/// What comes back: the numbers of the places, best first, counted from 1, and up to two words about the first. It's advice. The phone decides.
public struct Advice: Codable, Equatable, Sendable {
    public enum Because: String, Codable, CaseIterable, Sendable { case kind, part, far, sky, new, known, together, instead }
    /// Reasons it may give.
    static let most = 2
    public var order: [Int]
    public var because: [Because]
    public init(order: [Int], because: [Because] = []) { self.order = order; self.because = because }
    private enum Keys: String, CodingKey { case order, because }
    /// A word nobody agreed on is left out. The order is still good.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        order = try c.decode([Int].self, forKey: .order); because = (try? c.decode([String].self, forKey: .because))?.compactMap(Because.init) ?? []
    }
}

/// Describes outings the way a note does. Working out when a door closes takes a while, so that's done once for each.
struct Describer {
    let been: Set<String>, isWhole: Bool, calendar: Calendar
    private var kinds: [String: (kind: Kind, spot: Venue?)] = [:], doors: [String: PlaceCard.Doors?] = [:]
    init(been: Set<String>, isWhole: Bool, _ calendar: Calendar) { self.been = been; self.isWhole = isWhole; self.calendar = calendar }
    mutating func place(_ o: Outing) -> Note.Place {
        // The same words can lead to more than one kind of place.
        let name = "\(o.want.id) \(o.want.search ?? "")", its = kinds[name] ?? (Kind.of(o.want), o.want.kind == .person ? nil : Venue(search: Lookup.rules(for: o.want).query)); kinds[name] = its
        var place = Note.Place(o, its.kind, been: been, calendar)
        guard isWhole else { return place }
        place.spot = its.spot
        guard o.hasDoor else { return place }
        let door = doors[o.spot.key] ?? o.card?.doors(calendar.timeZone); doors[o.spot.key] = door
        // On a holiday nobody can say so, whatever they do on other days.
        if case .open(let until)? = door?.at(o.arrive), Holiday.on(o.arrive, calendar) == nil { place.till = .init(until.timeIntervalSince(o.arrive)); place.sure = .confirmed } else { place.sure = o.showing == nil ? .unconfirmed : .confirmed }
        return place
    }
}

/// What the phone found the last time it looked, for its next question about choosing, and what it was told the last time it asked.
struct Help: Codable, Equatable, Sendable {
    /// One kind of place for one want, and the nearest of them. It's as much as the rules about what may go up need to know.
    struct Seen: Codable, Equatable, Sendable, Offerable { var place: Note.Place, wantID: UUID, minutes: Int; func part(_: Calendar) -> Note.Part { place.part } }
    fileprivate struct Pair: Hashable { var place: Note.Place, want: UUID }
    struct Asked: Codable, Equatable, Sendable {
        var at: Date, note: Note
        /// Everything that was found then. It can be more than fits in a note.
        var seen: Set<Note.Place>
        var advice: Advice?
        /// The places it put in order, best first. Numbers that aren't in the note, and ones that come twice, are left out.
        var order: [Note.Place] {
            (advice?.order ?? []).reduce(into: []) { all, n in if (1...note.places.count).contains(n), !all.contains(note.places[n - 1]) { all.append(note.places[n - 1]) } }
        }
    }
    /// Shuffles the places. It's thrown again after each ask, so the order says nothing and two notes can't be matched by it.
    var dice: UInt64
    /// The day those outings were on, and how the sky was.
    var day: Date, sky: Note.Air
    var seen: [Seen]
    var asked: Asked?
}

extension Stall {
    /// Keeps what a look found, described the way a note does, with all that one can say. How much of that goes is decided when it's written, because they can change their mind before then. Nowhere they avoid is in it, and nothing that has closed for good.
    mutating func remember(_ found: [Outing], calendar: Calendar, using random: inout some RandomNumberGenerator) {
        let options = found.filter { [offLimits] in !offLimits.contains($0.spot.key) }; var describer = Describer(been: been, isWhole: true, calendar)
        guard let first = options.map(\.leave).min() else { help?.seen = []; return }
        var nearest: [Help.Pair: Int] = [:]
        for o in options { let p = Help.Pair(place: describer.place(o), want: o.want.id); nearest[p] = min(nearest[p] ?? .max, o.minutes) }
        help = Help(dice: help?.dice ?? random.next(), day: calendar.startOfDay(for: first), sky: .init(options.compactMap(\.hour)),
                    seen: nearest.map { .init(place: $0.place, wantID: $0.want, minutes: $1) }.sorted { ($0.place.name, $0.wantID.uuidString) < ($1.place.name, $1.wantID.uuidString) }, asked: help?.asked)
    }

    /// What was found, in no more words than their yes is for.
    private func seen(in help: Help) -> [Help.Seen] { getsShortNote ? help.seen.map { var it = $0; it.place = it.place.short; return it } : help.seen }
    /// The next message, for showing before it goes and for sending. There's one way to make it, so what's shown is what's sent.
    /// With help turned off it's the one that would go if they turned it on.
    /// Only what could really go up is in it: nothing that breaks a promise. Places that sound the same are said once.
    /// Nil before the phone has looked round once, or when there's only one kind of place to go.
    public func nextNote(now: Date, calendar: Calendar) -> Note? {
        guard let help else { return nil }
        let (all, last) = promised(seen(in: help), calendar)
        let liked = Dictionary(Planner.fresh(all, last: last).map { ($0.place, goesBy.likes($0.place, for: $0.wantID)) }, uniquingKeysWith: max)
        let best = liked.sorted { ($0.value, $1.key.name) > ($1.value, $0.key.name) }.prefix(Note.most.places).map(\.key)
        var dice = SplitMix(help.dice); let day = max(help.day, calendar.startOfDay(for: now))
        let told = Set(best), wishes = Set(all.filter { told.contains($0.place) }.compactMap { wish(for: $0.wantID) }).sorted { $0.words < $1.words }.prefix(Note.most.wishes)
        return Note(about(day, now: max(now, day), help.sky, wishes: getsShortNote || wishes.isEmpty ? nil : Array(wishes), calendar), best.shuffled(using: &dice))
    }
    /// The words that led there, if somebody had to read them. They've gone once already, so they may go again.
    private func wish(for id: UUID) -> Wish? { (wants.first { $0.id == id } ?? ask?.want.flatMap { $0.id == id ? $0 : nil })?.means?.wish }
    /// The note for what was just found, if there's something to ask. Never twice on a day about the same places, and never before they've said yes to it.
    public mutating func askForHelp(_ found: Result<[Outing], Planner.NothingError>, now: Date, calendar: Calendar, using random: inout some RandomNumberGenerator) -> Note? {
        // It asks what suits the sky, so without a forecast there's nothing to ask.
        guard phase == .looking, case .success(let options) = found, options.allSatisfy({ $0.hour != nil }) else { return nil }
        // The wish list stays on the phone, and what's on it comes first whatever anybody else thinks of it.
        let others = options.filter { o in !wishes.contains { $0.id == o.want.id } }; guard !others.isEmpty else { return nil }
        // What "Show me others" has already shown isn't asked about again.
        remember(ask == nil ? others : mayGoUp(others, calendar).options, calendar: calendar, using: &random)
        guard letsItPick, let note = nextNote(now: now, calendar: calendar) else { return nil }
        let seen = Set(self.seen(in: help!).map(\.place))
        if let asked = asked(on: now, calendar), seen.isSubset(of: asked.seen), asked.note.about.wishes == note.about.wishes { return nil }
        help!.asked = .init(at: now, note: note, seen: seen); help!.dice = random.next()
        return note
    }
    /// The answer to that note. One that comes too late for this sign is still good for the next one today.
    public mutating func hear(_ advice: Advice, to note: Note) { if help?.asked?.note == note { help!.asked!.advice = advice } }
    /// Whether today's note got an answer. Nil when nobody was asked today.
    public func wasHelped(on day: Date, calendar: Calendar) -> Bool? { asked(on: day, calendar).map { !($0.advice?.order ?? []).isEmpty } }
    func asked(on day: Date, _ calendar: Calendar) -> Help.Asked? { help?.asked.flatMap { letsItPick && calendar.isDate($0.at, inSameDayAs: day) ? $0 : nil } }

    /// Who's asking, in words from the list only. Each list is in the order the words have there, because the phone's own order would say more than the words do.
    func about(_ day: Date, now: Date, _ sky: Note.Air, wishes: [Wish]? = nil, _ calendar: Calendar) -> Note.About {
        func listed<W: CaseIterable & Hashable>(_ words: [W], most: Int) -> [W] { var some = Set<W>(); for word in words where some.count < most { some.insert(word) }; return W.allCases.filter(some.contains) }
        let taste = goesBy, strong = taste.strong, kinds = Dictionary(wants.map { ($0.id.uuidString, Kind.of($0)) }) { a, _ in a }
        func isNo(_ want: String) -> Bool { strong.contains { $0.id == "want/\(want)" && !$0.isUp } }
        // Something they never go for counts only if there's nothing else of that kind on their list.
        let not = Set(kinds.filter { isNo($0.key) }.values).subtracting(kinds.filter { !isNo($0.key) }.values)
        let liked = wants.sorted { taste.belief("want/\($0.id)").mean > taste.belief("want/\($1.id)").mean }.map { kinds[$0.id.uuidString]! } + joys.map(Kind.of)
        let out = liked.filter { !not.contains($0) }, vague: Set<Kind> = [.somewhere, .somethingToEat]
        func traits(_ isUp: Bool) -> [Note.Trait] { listed(strong.filter { $0.isUp == isUp }.compactMap { Note.Trait(rawValue: String($0.id.split(separator: "/")[1])) }, most: Note.most.suits) }
        return .init(day: calendar.isDateInWeekend(day) ? .weekend : .weekday, part: .init(now, calendar), sky: sky, instead: habits.min { $0.distance(from: now, calendar: calendar) < $1.distance(from: now, calendar: calendar) }.map(Note.Instead.init),
                     out: listed(out.filter { !vague.contains($0) } + out.filter(vague.contains), most: Note.most.out), not: listed(not.sorted { $0.rawValue < $1.rawValue }, most: Note.most.not),
                     suits: traits(true), doesnt: traits(false), lately: lately, wishes: wishes)
    }
    /// What a walk was for, in words from the list.
    func kind(of slice: Slice) -> Kind {
        if let want = wants.first(where: { $0.words == slice.words }) { return Kind.of(want) }
        return slice.with == slice.words ? .seeingSomeone : Kind.named(in: slice.words) ?? .somewhere
    }
    /// The last three outings, newest first.
    private var lately: [Kind] {
        crate.suffix(Note.most.lately).reversed().map(kind).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }
}
