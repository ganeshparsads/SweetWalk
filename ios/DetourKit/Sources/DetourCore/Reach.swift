import Foundation

/// Which of the places a search found to ask about. The closest is rarely the best offer, because the walk is the point.
public enum Reach {
    /// Ten minutes there is a walk. Less than that is hardly worth a sign.
    public static let aWalk = 10.0
    /// How much longer than the straight line a way is taken to be, as long as nobody has asked the map.
    static let roundabout = 1.4
    /// Farther than this is no answer to anything they asked for, however little there is around.
    public static let farthest = 40
    /// Only for a movie, and only when the map has no theater any nearer: then they hear where the nearest one is.
    static let movies = 60
    /// For whoever goes farther than that themselves, it's as far as they go.
    static func farthest(for rules: Rules) -> Int { max(farthest, rules.longestWalk) }
    /// For whoever has said both how far and what for it goes a quarter past that, so there's something to show where little is both.
    static func farthest(for rules: Rules, isBoth: Bool) -> Int { max(farthest(for: rules), isBoth ? rules.longestWalk * 5 / 4 : 0) }
    /// "A bit farther" than they said, for something they've asked for: twice as far, and never more than ten minutes on top or past what's the farthest for anything.
    static func aBit(past minutes: Int, upTo farthest: Int) -> Int { min(minutes + min(minutes, 10), farthest) }
    public static func meters(in minutes: Int, _ way: Way = .foot) -> Double { Double(minutes) * way.metersPerMinute }

    /// Up to three of them, given how far each is in a straight line: the first that's a real walk, one farther out,
    /// and one just short of a walk for people who say "too far". Where there's nothing like that, the next best.
    /// Whoever goes farther than most wants to get somewhere, so for them the third is about as far as they go.
    /// What a map answers first is what most people mean, such as the main library. With `inMapsOrder` it's always one of the first two, because the third often isn't asked about.
    public static func pick(_ meters: [Double], longest: Int, _ way: Way = .foot, inMapsOrder: Bool = false) -> [Int] {
        let near = meters.indices.filter { meters[$0] < Self.meters(in: longest, way) }.sorted { meters[$0] < meters[$1] }
        let walks = near.filter { meters[$0] >= aWalk * way.metersPerMinute }, short = Array(near.filter { !walks.contains($0) }.reversed())
        let third = longest > farthest ? walks.last { meters[$0] <= 0.9 * Self.meters(in: longest, way) } : short.first
        var best = [walks.first, walks.isEmpty ? nil : walks[walks.count / 2], third].compactMap(\.self)
        if inMapsOrder, let known = near.filter({ meters[$0] >= Self.meters(in: 3, way) }).min(), !best.prefix(2).contains(known) {
            // It stands in for the walk that's most like it, the first one or the one farther out. Short of a walk, it's asked about right after the first.
            if walks.contains(known) { best[meters[known] < meters[best[1]] ? 0 : 1] = known } else { best.insert(known, at: min(1, walks.count)) }
        }
        var picked: [Int] = []
        for i in best + walks + short where !picked.contains(i) && picked.count < 3 { picked.append(i) }
        return picked
    }
    /// For someone who pays either way: two on foot, then up to two that are too far to walk.
    public static func pick(_ meters: [Double], longest: Int, paying pay: Pay, inMapsOrder: Bool = false) -> [(index: Int, way: Way)] {
        guard pay == .either else { let way = pay.ways[0]; return pick(meters, longest: longest, way, inMapsOrder: inMapsOrder).map { ($0, way) } }
        let feet = pick(meters, longest: longest, Way.foot, inMapsOrder: inMapsOrder).prefix(2), tooFarToWalk = meters.map { $0 < Self.meters(in: longest) ? .infinity : $0 }
        let wheels = pick(tooFarToWalk, longest: longest, Way.bike, inMapsOrder: inMapsOrder).prefix(4 - max(feet.count, 1))
        return feet.map { ($0, Way.foot) } + wheels.map { ($0, Way.bike) }
    }
}
