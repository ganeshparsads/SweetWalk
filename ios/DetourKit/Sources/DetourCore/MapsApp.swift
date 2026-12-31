import Foundation

/// The apps a place can open in. Apple's is on every phone. The others are only offered where they're installed, and only for a place that OpenStreetMap knows too.
public enum MapsApp: String, Codable, CaseIterable, Sendable {
    case apple, google, waze

    public var name: String { switch self { case .apple: say("Apple Maps"); case .google: "Google Maps"; case .waze: "Waze" } }
    /// What iOS is asked, to find out whether it's there. The same names are in `ios/project.yml`, because iOS answers about no others.
    public var scheme: String? { switch self { case .apple: nil; case .google: "comgooglemaps"; case .waze: "waze" } }
    /// The place itself: its name, looked for right where it is. A point alone would only get a pin. `door` is where the app begins, which `Outside` knows, because every address is in there.
    public func link(to name: String, at: Dot, from door: URL) -> URL? {
        guard var link = URLComponents(url: door, resolvingAgainstBaseURL: false) else { return nil }
        let here = "\(at.latitude),\(at.longitude)"
        link.queryItems = switch self {
        case .apple: [URLQueryItem(name: "q", value: name), URLQueryItem(name: "sll", value: here), URLQueryItem(name: "z", value: "17")]
        case .google: [URLQueryItem(name: "q", value: name), URLQueryItem(name: "center", value: here), URLQueryItem(name: "zoom", value: "17")]
        case .waze: [URLQueryItem(name: "q", value: name), URLQueryItem(name: "ll", value: here), URLQueryItem(name: "navigate", value: "no")]
        }
        // A plus sign in a link stands for a space, so one in a name is written out.
        link.percentEncodedQuery = link.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return link.url
    }
    /// The way to a point in Google Maps or Waze. Google is told to walk or to cycle, and to start from `start` if there is one, or else from where the phone is. Waze has no walking, so it's only told where to go, from where it is. Apple Maps is asked another way, in `Outside`, so this is nil for it.
    public func way(to at: Dot, from start: Dot?, by way: Way, door: URL) -> URL? {
        guard self != .apple, var link = URLComponents(url: door, resolvingAgainstBaseURL: false) else { return nil }
        func dot(_ it: Dot) -> String { "\(it.latitude),\(it.longitude)" }
        link.queryItems = switch self {
        case .apple: []
        case .google: (start.map { [URLQueryItem(name: "saddr", value: dot($0))] } ?? []) + [URLQueryItem(name: "daddr", value: dot(at)), URLQueryItem(name: "directionsmode", value: way == .bike ? "bicycling" : "walking")]
        case .waze: [URLQueryItem(name: "ll", value: dot(at)), URLQueryItem(name: "navigate", value: "yes")]
        }
        return link.url
    }
}

extension Ground {
    /// The same place as OpenStreetMap has it: the same name, close by. Apple wants a place from its map shown on no other, so this is all that ever goes to another app, and Apple's own name and point never do.
    public static func same(_ name: String, at: Dot, on grounds: [Ground], within meters: Double = 150) -> Thing? {
        let key = Sights.Story.key(name); guard key.count > 1 else { return nil }
        let all = grounds.flatMap(\.named).filter { $0.name.map(Sights.Story.key) == key }.map { (thing: $0, away: at.meters(to: $0.at)) }
        return all.filter { $0.away <= meters }.min { $0.away < $1.away }?.thing
    }
}
