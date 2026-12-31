import Foundation

/// The word someone picks for a walk once it's done. Friends see it, and it goes on the poster.
public enum Shout: String, Codable, CaseIterable, Sendable {
    case sweet, neededThat, worthIt, soggy

    /// As it's painted: one entry for each line.
    public var lines: [String] {
        switch self { case .sweet: [say("SWEET!")]; case .neededThat: [say("NEEDED"), say("THAT")]; case .worthIt: [say("WORTH"), say("IT!")]; case .soggy: [say("SOGGY")] }
    }
    public var name: String {
        switch self { case .sweet: say("Sweet!"); case .neededThat: say("Needed that"); case .worthIt: say("Worth it!"); case .soggy: say("Soggy") }
    }
    /// What the word teaches the phone. A soggy walk wasn't worth going out for.
    public var wasWorthIt: Bool { self != .soggy }
}
