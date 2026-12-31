import Foundation

/// Where somebody has typed that they are: a street or a neighborhood, by the name the map has for it. It's for when the phone can't say, or may not.
public struct Whereabouts: Codable, Hashable, Sendable {
    public var name: String, at: Dot
    /// The town goes with it, because there's a Main Street in every one. Nil without a name, or for somewhere that isn't on Earth.
    public init?(_ name: String, town: String? = nil, _ at: Dot) {
        let name = Self.tidy(name) ?? "", town = town.flatMap(Self.tidy)
        guard !name.isEmpty, abs(at.latitude) <= 90, abs(at.longitude) <= 180 else { return nil }
        self.name = [name, town.flatMap { name.localizedCaseInsensitiveContains($0) ? nil : $0 }].compactMap(\.self).joined(separator: ", "); self.at = at
    }
    /// The first step of a way that nobody typed a name for.
    static func setOut(_ at: Dot) -> Whereabouts? { Whereabouts(say("where you set out"), at) }
    /// What the map is asked for: one line, and not a long one. Nil when there's nothing in it to look for.
    public static func tidy(_ text: String) -> String? {
        let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " "), short = Want.short(line.filter { !$0.unicodeScalars.contains { $0.properties.generalCategory == .control || $0.properties.generalCategory == .format } }, most: 100)
        return short.contains { $0.isLetter || $0.isNumber } ? short : nil
    }
}

/// The near end of the way to a place.
public enum WayStart: Equatable, Sendable { case phone, typed(Whereabouts), nobodyKnows }

extension Stall {
    /// Where a look starts from. What they've typed for this one comes first, and then what the phone says. What they've told it to keep is only for when the phone has nothing to say.
    public func start(typed: Whereabouts?, phone: Dot?) -> (at: Dot, around: Whereabouts?)? {
        if let typed { return (typed.at, typed) }
        if let phone { return (phone, nil) }
        return around.map { ($0.at, $0) }
    }
    /// Where a maps app is told that the way to a place starts. If this app may know where the phone is, that's where. If it may not, the maps app mostly may not either, and then it only said "Current Location Not Available". So it's the place they typed for this walk, or else where the streets on its map begin, what they've typed for the look that's up, or what they've told it to keep.
    public func wayStarts(to spot: Spot, typed: Whereabouts?, knowsWhere: Bool) -> WayStart {
        if knowsWhere { return .phone }
        let walk = ([current].compactMap(\.self) + plans).first { $0.spot.key == spot.key }
        return (walk?.from ?? walk?.trail?.dots.first.flatMap(Whereabouts.setOut) ?? typed ?? around).map(WayStart.typed) ?? .nobodyKnows
    }
    /// They've asked for it to be kept, or to be forgotten.
    public mutating func keep(around place: Whereabouts?) { around = place }
}
