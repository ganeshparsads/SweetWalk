import Foundation

/// The forecast for one area, from the US National Weather Service.
public struct Sky: Codable, Hashable, Sendable {
    public struct Alert: Codable, Hashable, Sendable {
        public var event: String
        public var severity: String?
        public var from, until: Date?
        /// What the service put over it, if that's short enough for a board. It's kept as it came, and nobody but `words` gets to see it.
        private var headline: String?
        /// What it's called wherever somebody reads it: the service's own words, or else its name for it, and always in normal letters. That holds for what comes in now and for what an older version has saved.
        public var words: String { (headline ?? event).inNormalLetters }
        public init(event: String, severity: String?, from: Date? = nil, until: Date? = nil, headline: String? = nil) { self.event = event; self.severity = severity; self.from = from; self.until = until; self.headline = headline }
    }
    public struct Hour: Codable, Hashable, Sendable {
        public var start, end: Date
        public var tempF, windMph, rainPct: Double?
        public init(start: Date, end: Date, tempF: Double?, windMph: Double?, rainPct: Double?) { self.start = start; self.end = end; self.tempF = tempF; self.windMph = windMph; self.rainPct = rainPct }
    }
    public var hours: [Hour]
    public var alerts: [Alert]
    public init(hours: [Hour], alerts: [Alert]) { self.hours = hours; self.alerts = alerts }

    /// The same limits as `server/weather.mjs`. `shared/weather-cases.json` keeps the two in step.
    public static let limits = (minF: 20.0, maxF: 95.0, maxWindMph: 25.0, maxRainPct: 50.0)

    /// For boats, swimmers, crops and campfires. They say nothing about a walk down the street, and any alert that isn't here does.
    public static let elsewhere: Set<String> = [
        "Small Craft Advisory", "Gale Warning", "Gale Watch", "Storm Warning", "Storm Watch", "Hurricane Force Wind Warning",
        "Hurricane Force Wind Watch", "Hazardous Seas Warning", "Hazardous Seas Watch", "Heavy Freezing Spray Warning", "Heavy Freezing Spray Watch", "Freezing Spray Advisory",
        "Special Marine Warning", "Marine Weather Statement", "Low Water Advisory", "Brisk Wind Advisory", "Lake Wind Advisory", "Rip Current Statement",
        "Beach Hazards Statement", "Freeze Warning", "Freeze Watch", "Frost Advisory", "Fire Weather Watch", "Red Flag Warning",
    ]

    /// Why the runner orders nothing. Anything unknown counts as a reason. `comfort` can add reasons, and only ever takes away the one about rain.
    /// Whether a person may be sent out is another question, and theirs to answer: see `judge` in Weather.swift.
    public static func objections(alerts: [Alert]?, tempF: Double?, windMph: Double?, rainPct: Double?, comfort: Comfort = Comfort()) -> [String] {
        guard let alerts, let tempF, let windMph, let rainPct, [tempF, windMph, rainPct].allSatisfy(\.isFinite) else { return ["The forecast is incomplete"] }
        var reasons = alerts.filter { $0.severity != "Minor" && !elsewhere.contains($0.event) }.map { "\($0.event) in effect" }
        if tempF < limits.minF { reasons.append("It's too cold") } else if tempF < Double(comfort.coldest) { reasons.append("It's colder than you like") }
        if tempF > limits.maxF { reasons.append("It's too hot") } else if tempF > Double(comfort.hottest) { reasons.append("It's hotter than you like") }
        if windMph > limits.maxWindMph { reasons.append("It's too windy") }
        if rainPct > limits.maxRainPct, !comfort.rainIsFine { reasons.append("Rain is likely") }
        return reasons
    }

    /// Checks every hour from the door and back.
    public func objections(from start: Date, to end: Date, comfort: Comfort = Comfort()) -> [String] {
        let during = hours.filter { $0.start < end && $0.end > start }
        guard let first = during.first, first.start <= start, during.last!.end >= end else { return ["The forecast doesn't reach that far"] }
        let active = alerts.filter { ($0.from ?? .distantPast) < end && ($0.until ?? .distantFuture) > start }
        var seen = Set<String>()
        return during.flatMap { Self.objections(alerts: active, tempF: $0.tempF, windMph: $0.windMph, rainPct: $0.rainPct, comfort: comfort) }.filter { seen.insert($0).inserted }
    }

    public func hour(at date: Date) -> Hour? { hours.first { $0.start <= date && $0.end > date } }

    public static func parse(alerts: Data, hourly: Data) throws -> Sky {
        struct Alerts: Decodable {
            struct Feature: Decodable {
                struct Parameters: Codable, Equatable { var NWSheadline: [String]? }
                struct Properties: Decodable { var event: String; var severity: String?; var onset, effective, ends, expires: Date?; @ForNow var parameters: Parameters? }
                var properties: Properties
            }
            var features: [Feature]
        }
        struct Hourly: Decodable {
            struct Properties: Decodable { var periods: [Period] }
            struct Period: Decodable { struct Value: Decodable { var value: Double? }; var startTime, endTime: Date; var temperature: Double?; var temperatureUnit, windSpeed: String?; var probabilityOfPrecipitation: Value? }
            var properties: Properties
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let a = try decoder.decode(Alerts.self, from: alerts), h = try decoder.decode(Hourly.self, from: hourly)
        return Sky(
            hours: h.properties.periods.map { p in
                let wind = (p.windSpeed ?? "").split(whereSeparator: { !$0.isNumber }).compactMap { Double($0) }.max()
                return Hour(start: p.startTime, end: p.endTime, tempF: p.temperature.map { p.temperatureUnit == "C" ? $0 * 9 / 5 + 32 : $0 }, windMph: wind, rainPct: p.probabilityOfPrecipitation?.value)
            },
            alerts: a.features.map { Alert(event: $0.properties.event, severity: $0.properties.severity, from: $0.properties.onset ?? $0.properties.effective, until: $0.properties.ends ?? $0.properties.expires, headline: headline($0.properties.parameters?.NWSheadline?.first)) }
        )
    }
}

public enum Daylight {
    /// Sunrise to sunset, by the standard sunrise equation. Nil where the sun doesn't rise or set that day.
    public static func on(_ day: Date, latitude: Double, longitude: Double, calendar: Calendar) -> DateInterval? {
        func s(_ d: Double) -> Double { sin(d * .pi / 180) }
        func c(_ d: Double) -> Double { cos(d * .pi / 180) }
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        let j = (noon.timeIntervalSince1970 / 86400 + 2440587.5 - 2451545 + 0.0008).rounded() - longitude / 360
        let m = (357.5291 + 0.98560028 * j).truncatingRemainder(dividingBy: 360)
        let l = m + 1.9148 * s(m) + 0.02 * s(2 * m) + 0.0003 * s(3 * m) + 282.9372
        let transit = 2451545 + j + 0.0053 * s(m) - 0.0069 * s(2 * l)
        let tilt = asin(s(l) * s(23.4397)) * 180 / .pi
        let x = (s(-0.833) - s(latitude) * s(tilt)) / (c(latitude) * c(tilt))
        guard abs(x) <= 1 else { return nil }
        let half = acos(x) * 180 / .pi / 360
        func date(_ julian: Double) -> Date { Date(timeIntervalSince1970: (julian - 2440587.5) * 86400) }
        return DateInterval(start: date(transit - half), end: date(transit + half))
    }
}
