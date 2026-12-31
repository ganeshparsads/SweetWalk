import Foundation
import Synchronization

/// A language the app speaks. English is written in the code, and every other one is a list of the same sentences.
public enum Tongue: String, Codable, CaseIterable, Sendable {
    case english = "en", spanish = "es"
    /// What it calls itself, whichever one the app is in.
    public var name: String { switch self { case .english: "English"; case .spanish: "Español" } }

    /// The language iOS is set to, for the phone or for this app alone, if the app speaks it. The app has no setting of its own.
    public static let phone = Locale.preferredLanguages.lazy.compactMap { Tongue(rawValue: String($0.prefix(2))) }.first ?? .english

    private static let chosen = Mutex<Tongue>(.phone)
    /// For tests, which run side by side and can't share one choice.
    @TaskLocal static var pretend: Tongue?
    public static var current: Tongue {
        get { pretend ?? chosen.withLock { $0 } }
        set { chosen.withLock { $0 = newValue } }
    }
    /// Its words with the phone's own way of writing dates and times.
    public var locale: Locale {
        guard Locale.current.language.languageCode?.identifier != rawValue else { return .current }
        return Locale(identifier: Locale.current.region.map { "\(rawValue)_\($0.identifier)" } ?? rawValue)
    }

    var sentences: [String: String] { switch self { case .english: [:]; case .spanish: Self.spanishSentences } }
    func translate(_ phrase: Phrase) -> String {
        guard let sentence = sentences[phrase.key] else { return phrase.english }
        // One pass, so a place called "%2" can't be mistaken for a gap.
        return sentence.replacing(#/%([1-9])(\.?)/#) { gap in
            let i = Int(gap.1)! - 1, part = i < phrase.parts.count ? phrase.parts[i] : ""
            return part.hasSuffix(".") ? part : part + gap.2
        }
    }
}

/// A sentence with gaps in it. `"Up to \(25) minutes"` is looked up as "Up to % minutes", and a translation can put the gap (%1) anywhere.
public struct Phrase: ExpressibleByStringInterpolation, Sendable {
    public struct StringInterpolation: StringInterpolationProtocol {
        var key = "", english = "", parts: [String] = []
        public init(literalCapacity: Int, interpolationCount: Int) {}
        /// What ends the last gap may have a full stop of its own, as "Crumb & Co." does, and one is enough.
        public mutating func appendLiteral(_ text: String) { key += text; english += text.hasPrefix(".") && parts.last?.hasSuffix(".") == true ? String(text.dropFirst()) : text }
        public mutating func appendInterpolation(_ part: some CustomStringConvertible) { key += "%"; english += part.description; parts.append(part.description) }
    }
    let key, english: String, parts: [String]
    public init(stringLiteral text: String) { key = text; english = text; parts = [] }
    /// A sentence that comes from outside in English, with amounts in it. "At most $25 an order" is looked up as "At most % an order".
    /// A percent sign of its own isn't one of those, so it's looked up as a word.
    init(kept words: String) {
        let number = #/-?\$?\d[\d.,]*\d|-?\$?\d/#, text = words.withHelper
        key = text.replacing("%", with: "percent").replacing(number, with: "%"); english = text; parts = text.matches(of: number).map { String($0.output) }
    }
    public init(stringInterpolation text: StringInterpolation) { key = text.key; english = text.english; parts = text.parts }
}

/// Something the app says, in the language someone picked.
public func say(_ phrase: Phrase) -> String { Tongue.current.translate(phrase) }
/// The same for words that were kept in English, such as a habit or what's wrong with the weather, and for what the runner says. Words nobody translated stay as they are.
public func say(kept words: String) -> String {
    // Warnings come from the US weather service, which names them in English.
    let tail = " in effect"
    return words.hasSuffix(tail) ? say("\(words.dropLast(tail.count)) in effect") : Tongue.current.translate(Phrase(kept: words))
}

extension Sequence<String> {
    /// Several lines as the one thing that somebody hears. One that ends a sentence has its own mark, and only the others get a comma. iOS puts a comma behind each: "home by 1:18., Wet and 55°."
    public var aloud: String {
        reduce(into: "") { all, line in
            guard !line.isEmpty else { return }
            let isOver = all.last { !"\"\u{201D}\u{00BB})".contains($0) }.map { ".!?\u{2026}:;,".contains($0) }
            all += (isOver.map { $0 ? " " : ", " } ?? "") + line
        }
    }
}
extension Sequence<String?> {
    public var aloud: String { compactMap(\.self).aloud }
}

extension String {
    /// The rules, and whatever was written down before, say "runner" for what everybody reads as "your helper".
    var withHelper: String { replacing("Your runner", with: "Your helper").replacing("your runner", with: "your helper").replacing("the runner", with: "your helper") }
}

/// How temperatures are written. Everything inside stays in Fahrenheit, like the forecast.
public enum Degrees: String, Codable, CaseIterable, Sendable {
    case fahrenheit, celsius
    public var letter: String { self == .celsius ? "C" : "F" }
    /// The way iOS writes temperatures. That's a setting of its own there, beside the one for miles.
    public static var phone: Degrees {
        #if canImport(Darwin)
        UnitTemperature(forLocale: .current) == .celsius ? .celsius : .fahrenheit
        #else
        Locale.current.measurementSystem == .us ? .fahrenheit : .celsius
        #endif
    }
    public func write(_ tempF: Double) -> String { "\(whole(tempF))°" }
    func whole(_ tempF: Double) -> Int { Int((self == .celsius ? (tempF - 32) * 5 / 9 : tempF).rounded()) }
}
