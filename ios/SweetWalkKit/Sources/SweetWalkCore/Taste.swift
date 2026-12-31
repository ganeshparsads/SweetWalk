import Foundation

/// What this phone believes a person will say yes to. The beliefs live on the phone and nowhere else.
/// When the phone asks for help choosing, only the strong ones are in the note, each as one plain word such as "midday" (see `Note`).
///
/// Each belief is a small bell curve: how much something helps, and how sure we are. An answer moves the
/// beliefs that applied. A reason moves only the one it blames, which is why three taps can teach it something.
public struct Taste: Codable, Equatable, Sendable {
    public struct Belief: Codable, Equatable, Sendable {
        public var mean: Double
        public var variance: Double
        public var answers = 0
    }
    /// That a place has closed for good is a reason too, and the only one that says nothing about them.
    public enum Reason: String, Codable, CaseIterable, Sendable { case tooFar, badTime, notInTheMood, gone }

    public private(set) var beliefs: [String: Belief] = [:]
    /// The part of the day the old habit happens in, and the others when there's more than one habit, or one that starts more than once a day. They get a head start, and answers can still overrule it.
    public private(set) var moment: String?
    private var moments: [String]?
    /// How often they've said yes or no. The more they have, the less any advice counts.
    private var said: Int?
    /// A phone from before this was counted knows at least what its best-known belief knows.
    public var answers: Int { said ?? beliefs.values.map(\.answers).max() ?? 0 }
    public init() {}

    public mutating func expect(_ habits: [Swap], calendar: Calendar) {
        let all = habits.flatMap(\.hours).compactMap { calendar.date(bySettingHour: $0, minute: 0, second: 0, of: .now) }.map { Self.time($0, calendar) }
        moment = all.first; moments = Set(all).count > 1 ? Array(Set(all)).sorted() : nil
    }

    static func distance(_ minutes: Int) -> String { "far/\(Note.Far(minutes))" }
    static func time(_ date: Date, _ calendar: Calendar) -> String { "time/\(Note.Part(date, calendar))" }
    public static func features(of outing: Outing, been: Set<String>, calendar: Calendar) -> [String] {
        var f = ["want/\(outing.want.id)", time(outing.leave, calendar), distance(outing.minutes)]
        f.append(outing.company == nil ? "company/alone" : "company/together")
        f.append(been.contains(outing.spot.key) ? "place/known" : "place/new")
        if outing.way == .bike { f.append("way/bike") }   // walking is what happens anyway, so it isn't news
        return f
    }

    /// Before any answers: ten to twenty minutes is the likeliest walk and more is the least likely. Everything else is even.
    /// People say yes to short walks more easily, but a sign that costs nothing doesn't get anyone out.
    static func prior(_ feature: String) -> Belief {
        Belief(mean: ["far/middle": 0.6, "far/long": -0.3][feature] ?? 0, variance: 1)
    }
    public func belief(_ feature: String) -> Belief {
        var start = Self.prior(feature)
        if feature == moment || moments?.contains(feature) == true { start.mean += 1.2 }
        return beliefs[feature] ?? start
    }

    /// How well somewhere should go down, by the same beliefs, when all that's known is what a note says about it.
    func likes(_ place: Note.Place, for want: UUID) -> Double {
        ["want/\(want)", "time/\(place.part)", "far/\(place.far)", "company/\(place.company)", "place/\(place.known)"].reduce(place.way == .bike ? belief("way/bike").mean : 0) { $0 + belief($1).mean }
    }

    /// The chance of a yes, allowing for how unsure we are.
    public func chance(_ features: [String]) -> Double {
        let b = features.map(belief), mean = b.reduce(0) { $0 + $1.mean }, variance = b.reduce(0) { $0 + $1.variance }
        return 1 / (1 + exp(-mean / (1 + .pi * variance / 8).squareRoot()))
    }

    /// One step of Bayesian logistic regression with independent beliefs.
    public mutating func learn(_ features: [String], yes: Bool, because reason: Reason? = nil) {
        let p = chance(features)
        if reason != .gone { said = answers + 1 }
        let blamed: [String] = switch reason {
        case .tooFar: features.filter { $0.hasPrefix("far/") }
        case .badTime: features.filter { $0.hasPrefix("time/") }
        case .notInTheMood: features.filter { $0.hasPrefix("want/") }
        case .gone: []
        case nil: features
        }
        for feature in blamed {
            var b = belief(feature)
            // Naming the reason is stronger evidence than a plain no, so it counts double.
            let weight = reason == nil ? 1.0 : 2
            b.variance = 1 / (1 / b.variance + weight * max(p * (1 - p), 0.05))
            b.mean += b.variance * weight * ((yes ? 1 : 0) - p)
            b.answers += 1
            beliefs[feature] = b
        }
    }

    /// Draws one plausible version of the person and scores against it. Unsure beliefs vary more, so they get tried.
    public func draw(using random: inout some RandomNumberGenerator, for features: Set<String>) -> [String: Double] {
        var drawn: [String: Double] = [:]
        for feature in features.sorted() {   // sorted so a fixed seed always gives the same draw
            let b = belief(feature), u = Double.random(in: Double.ulpOfOne..<1, using: &random), v = Double.random(in: 0..<1, using: &random)
            drawn[feature] = b.mean + (b.variance * -2 * log(u)).squareRoot() * cos(2 * .pi * v)
        }
        return drawn
    }

    public mutating func forget(_ feature: String) { beliefs[feature] = nil }
    public mutating func forgetEverything() { beliefs = [:]; said = nil }

    public struct Opinion: Equatable, Identifiable, Sendable {
        public var id: String
        public var words: String
    }
    /// Beliefs strong enough to say out loud: at least two answers, and four chances in five of being right.
    /// A preference between two things also needs answers about both. Nobody likes going alone if they were never offered company.
    var strong: [(id: String, isUp: Bool)] {
        let single = beliefs.compactMap { key, b -> (id: String, isUp: Bool)? in
            guard b.answers >= 2, abs(b.mean) > 0.84 * b.variance.squareRoot() else { return nil }
            return key.hasPrefix("company/") || key.hasPrefix("place/") ? nil : (key, b.mean > 0)
        }
        let either = [("company/together", "company/alone"), ("place/new", "place/known")].compactMap { one, other -> (id: String, isUp: Bool)? in
            let a = belief(one), b = belief(other), gap = a.mean - b.mean
            guard a.answers >= 2, b.answers >= 2, abs(gap) > 0.84 * (a.variance + b.variance).squareRoot() else { return nil }
            return (gap > 0 ? one : other, true)
        }
        return (single + either).sorted { (abs(belief($0.id).mean), $0.id) > (abs(belief($1.id).mean), $1.id) }
    }
    /// The same, in words.
    public func opinions(wants: [Want]) -> [Opinion] {
        strong.compactMap { key, up in
            let parts = key.split(separator: "/", maxSplits: 1).map(String.init)
            let words: String? = switch (parts[0], parts[1], up) {
            case ("want", let id, _): wants.first { $0.id.uuidString == id }.map { up ? $0.kind == .person ? say("You'll go out with \($0.words).") : say("You'll go out for \($0.words).") : say("\($0.words.capitalizedFirst) won't get you out.") }
            case ("time", "midday", let good): good ? say("Midday suits you.") : say("Midday is a bad time.")
            case ("time", "morning", let good): good ? say("Mornings suit you.") : say("Mornings are a bad time.")
            case ("time", "afternoon", let good): good ? say("Afternoons suit you.") : say("Afternoons are a bad time.")
            case ("time", _, let good): good ? say("Evenings suit you.") : say("Evenings are a bad time.")
            case ("far", "short", let good): good ? say("You like it close: ten minutes or less.") : say("Ten minutes is hardly worth your coat.")
            case ("far", "middle", let good): good ? say("Ten to twenty minutes is about right.") : say("Ten to twenty minutes is a stretch.")
            case ("far", _, let good): good ? say("You'll go more than twenty minutes.") : say("More than twenty minutes is too far.")
            case ("way", _, let good): good ? say("You like going by bike.") : say("You'd rather walk than bike.")
            case ("company", let who, _): who == "together" ? say("You'd rather go with someone.") : say("You'd rather go alone.")
            case ("place", let which, _): which == "new" ? say("You like somewhere new.") : say("You like places you know.")
            default: nil
            }
            return words.map { Opinion(id: key, words: $0) }
        }
    }
}

extension String {
    public var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
    public var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
