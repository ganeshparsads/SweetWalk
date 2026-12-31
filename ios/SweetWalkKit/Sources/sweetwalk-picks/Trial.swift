import SweetWalkCore
import Foundation

/// A week in the life of made-up people, with the real planner, the real learning and the real steps of a day.
///
/// This shows whether the help works: that the questions are ones it can answer, that the answers change what goes up, and that they do some good
/// for people who are the way we made them up. It can't show that real people like it. We decided what these people like, and a model that
/// thinks like us does well here. Only somebody standing in front of a real sign can tell.
struct Trial {
    enum Arm: String, CaseIterable, Codable {
        /// Any outing at all, at any hour.
        case random
        /// The phone alone, the way it was before it knew that bands don't play at nine in the morning.
        case before
        /// The phone alone.
        case picker
        /// The phone, with help.
        case advice
    }
    struct Score: Codable, Equatable { var offered = 0, yes = 0 }
    struct Tally: Codable, Equatable { var days1to3 = Score(), days4to7 = Score(), senselessHours = 0, wentWithTheAdvice = 0 }
    struct Summary: Codable, Equatable { var people: Int, seed: UInt64, asked = 0, answered = 0; var arms: [String: Tally] }

    static let days = 7
    var people: Int, seed: UInt64

    /// `help` gets a day's questions at once, exactly as they'd be sent, and gives back an answer for each, or nothing.
    func play(_ help: (_ day: Int, _ asks: [String]) -> [String?]) -> Summary {
        var summary = Summary(people: people, seed: seed, arms: [:])
        let crowd = (0..<people).map { Person(seed &* 1_000_003 &+ UInt64($0)) }
        for arm in Arm.allCases {
            var tally = Tally(), stalls = crowd.map { $0.stall(gettingHelp: arm == .advice) }
            for day in 1...Self.days {
                // Everybody looks, then everybody's question is answered, then everybody chooses.
                let found = crowd.indices.map { i in crowd[i].look(on: day, stall: &stalls[i], atAnyHour: arm == .random || arm == .before) }
                if arm == .advice {
                    let notes = crowd.indices.map { i in var dice = crowd[i].luck(day, 3); return stalls[i].askForHelp(found[i], now: crowd[i].morning(day), calendar: Person.calendar, using: &dice) }
                    let asking = crowd.indices.filter { notes[$0] != nil }, answers = help(day, asking.map { notes[$0]!.json })
                    summary.asked += asking.count
                    for (i, answer) in zip(asking, answers) {
                        guard let answer, let advice = try? RunnerJSON.decoder.decode(Advice.self, from: Data(answer.utf8)) else { continue }
                        summary.answered += 1; stalls[i].hear(advice, to: notes[i]!)
                    }
                }
                for i in crowd.indices {
                    guard let (o, yes) = crowd[i].day(day, found[i], stall: &stalls[i], atRandom: arm == .random) else { continue }
                    let score = Score(offered: 1, yes: yes ? 1 : 0), old = day <= 3 ? tally.days1to3 : tally.days4to7, new = Score(offered: old.offered + score.offered, yes: old.yes + score.yes)
                    if day <= 3 { tally.days1to3 = new } else { tally.days4to7 = new }
                    if !Person.makesSense(o) { tally.senselessHours += 1 }
                    if o.why != nil { tally.wentWithTheAdvice += 1 }
                }
            }
            summary.arms[arm.rawValue] = tally
        }
        return summary
    }
}

/// Somebody we made up: a list, the places around them, and what they'd really say yes to, which nothing here is ever told.
struct Person {
    static let calendar: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/Los_Angeles")!; return c }()
    /// A Thursday in May, so there's a weekend in it, and it's light until eight.
    private static let start = calendar.date(from: DateComponents(year: 2026, month: 5, day: 14))!
    private static let latitude = 45.52, longitude = -122.68
    private static let food = ["dumplings", "good bread", "coffee", "tacos", "ice cream", "pho", "a salad", "lemons, basil, pasta", "bubble tea", "a sandwich", "curry", "Mum's lasagna"]
    private static let places = ["the pond", "a bookshop", "the movies", "a museum", "live music", "a park bench", "the library", "a dog park", "record shops", "the river", "somewhere new", "a flea market"]

    let seed: UInt64
    let wants: [Want], spots: [UUID: [Spot]]
    private let kinds: [Kind: Double], parts: [Note.Part: Double], far: [Note.Far: Double], new: Double

    func luck(_ day: Int, _ what: UInt64) -> SplitMix { SplitMix(seed &* 7919 &+ UInt64(day) &* 104_729 &+ what &* 15_485_863) }
    init(_ seed: UInt64) {
        var r = SplitMix(seed)
        // Ids are random, and what's drawn depends on their order. So here they come from the seed, and the same seed is always the same person.
        func id() -> UUID { let a = r.next(), b = r.next(); return UUID(uuidString: String(format: "%08X-%04X-4%03X-A%03X-%012llX", UInt32(truncatingIfNeeded: a), UInt32(a >> 32) & 0xFFFF, UInt32(a >> 48) & 0xFFF, UInt32(b >> 52) & 0xFFF, b & 0xFFFF_FFFF_FFFF))! }
        func bell() -> Double { (0..<12).reduce(-6) { sum, _ in sum + Double.random(in: 0..<1, using: &r) } }
        var wants = Self.food.shuffled(using: &r).prefix(3).map { Want($0, .food, id: id())! } + Self.places.shuffled(using: &r).prefix(2).map { Want($0, .place, id: id())! }
        // What a joy opens into goes on the list like anything else.
        let joy = Joy.ready.randomElement(using: &r)!, which = id()
        wants += joy.kinds.map { Want($0.words, .place, id: id(), joy: which, search: $0.search)! }
        var spots: [UUID: [Spot]] = [:]
        for want in wants {
            spots[want.id] = (0..<3).map { n in
                let minutes = Int.random(in: 5...25, using: &r), turn = Double.random(in: 0..<2 * .pi, using: &r), away = Double(minutes) * 0.0007
                return Spot(name: "\(want.words) \(n)", latitude: Self.latitude + away * sin(turn), longitude: Self.longitude + away * cos(turn), minutes: minutes)
            }
        }
        self.seed = seed; self.wants = wants; self.spots = spots
        // They like some of what's on their own list better than the rest, and what they went out of their way to name a little more.
        let loved = Set(wants.filter { $0.joy != nil }.map(Kind.of))
        kinds = Dictionary(uniqueKeysWithValues: Kind.allCases.map { ($0, bell() + (loved.contains($0) ? 0.5 : 0)) })
        let best = Note.Part.allCases.shuffled(using: &r); parts = [best[0]: 1.2, best[1]: 0.3, best[2]: -0.3, best[3]: -1.2]
        let easy = Double.random(in: 0.2...1.2, using: &r); far = [.short: easy, .middle: 0.3, .long: -easy]
        new = bell() * 0.5
    }

    func morning(_ day: Int) -> Date { var r = luck(day, 1); return Self.start + Double(day - 1) * 86400 + Double.random(in: 8...16, using: &r) * 3600 }
    private func sky(_ day: Int) -> Sky {
        var r = luck(day, 2); let warm = [38.0, 52, 61, 70, 86].randomElement(using: &r)!, rain = [0.0, 5, 10, 30, 40].randomElement(using: &r)!, first = Self.start + Double(day - 1) * 86400
        return Sky(hours: (0..<48).map { .init(start: first + Double($0) * 3600, end: first + Double($0 + 1) * 3600, tempF: warm, windMph: 5, rainPct: rain) }, alerts: [])
    }
    func stall(gettingHelp: Bool) -> Stall {
        var s = Stall(now: Self.start, secret: seed); s.answerJoys(now: Self.start); s.getsHelp = gettingHelp
        for want in wants { s.add(want) }
        return s
    }
    static func makesSense(_ o: Outing) -> Bool { o.kind.makesSense(o.arrive, calendar, light: Daylight.on(o.leave, latitude: latitude, longitude: longitude, calendar: calendar)) }

    func look(on day: Int, stall s: inout Stall, atAnyHour: Bool) -> Result<[Outing], Planner.NothingError> {
        var r = luck(day, 4); let now = morning(day)
        // Every day has a sign here. Whether signs do anything at all is another question.
        s.look(now: now, calendar: Self.calendar)
        return Planner.possible(wants: s.toLookFor(atMost: 4, using: &r), spots: spots, sky: sky(day), busy: [], latitude: Self.latitude, longitude: Self.longitude, rules: s.rules, now: now, calendar: Self.calendar, atAnyHour: atAnyHour)
    }
    /// What goes up, and what they say to it. Nil on a day with nothing to offer.
    func day(_ day: Int, _ found: Result<[Outing], Planner.NothingError>, stall s: inout Stall, atRandom: Bool) -> (Outing, yes: Bool)? {
        var r = luck(day, 5), choice = luck(day, 6); let now = morning(day)
        let mood = Double.random(in: 0..<1, using: &r), says = Double.random(in: 0..<1, using: &r)
        if atRandom, case .success(let all) = found { if let any = all.randomElement(using: &choice) { s.putUp(any, now: now) } } else { s.found(found, now: now, calendar: Self.calendar, using: &choice) }
        guard let o = s.current else { return nil }
        let likes = [kinds[o.kind]!, parts[Note.Part(o.leave, Self.calendar)]!, far[Note.Far(o.minutes)]!, s.hasBeen(to: o.spot) ? 0 : new]
        // The band isn't there in the morning, however much they like the band.
        let yes = Self.makesSense(o) && mood < 1 / (1 + exp(-(likes.reduce(0, +) + weather(o))))
        if yes { s.yes(now: now, calendar: Self.calendar); s.setOff(now: o.leave); s.arrive(now: o.arrive, calendar: Self.calendar); s.rate(true, now: o.arrive, calendar: Self.calendar) }
        else {
            let least = likes.prefix(3).min()!, why: Taste.Reason = !Self.makesSense(o) || least == likes[1] ? .badTime : least == likes[2] ? .tooFar : .notInTheMood
            s.no(says < 0.6 ? why : nil, now: now, calendar: Self.calendar)
        }
        return (o, yes)
    }
    /// The same for everybody: something cold when it's hot, and something hot, or a roof, when it isn't. It's our own idea of common sense.
    private func weather(_ o: Outing) -> Double {
        let warm = o.hour?.tempF ?? 60, isHot = warm >= 82, isBad = warm <= 45 || (o.hour?.rainPct ?? 0) > 20
        return switch o.kind {
        case .iceCream, .swimming, .water, .beach, .tea: isHot ? 0.8 : isBad ? -0.8 : 0
        case .soup, .noodles, .dumplings, .curry, .museum, .library, .bookshop, .movies, .coffee: isHot ? -0.4 : isBad ? 0.8 : 0
        case .park, .trail, .garden, .view, .dogPark, .ballGames, .market, .playground: isHot || isBad ? -0.8 : 0.4
        default: 0
        }
    }
}
