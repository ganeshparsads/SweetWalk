import Foundation

/// A note in plain words, for whoever is asked whether it may go. The board that asks and the note itself are made from the same `Note.About`,
/// so the board can't say less than what's sent. `TellingTests` compares the two, and checks that everything a note can have in it has its words here.
public struct Telling: Equatable, Sendable {
    public struct Row: Equatable, Identifiable, Sendable { public let title, line: String; public var id: String { title } }
    public let rows: [Row]

    /// Until somebody has looked, nobody knows the weather, and the row about the day only says that it goes along. `typed` is what goes by itself, so it can be read.
    init(_ about: Note.About, isLookedUp: Bool = true, typed: [Wish] = []) {
        func list(_ words: [String]) -> String { words.joined(separator: ", ").capitalizedFirst }
        func kinds(_ all: [Kind]) -> String { list(Kind.inWords(all)) }
        func traits(_ all: [Note.Trait]) -> String { list(all.map(\.inWords)) }
        let day = about.day.with(about.part), nothing = say("Nothing yet")
        let words = (typed + (about.wishes ?? [])).reduce(into: [String]()) { if !$0.contains($1.words) { $0.append($1.words) } }
        rows = [
            Row(title: say("What you typed"), line: words.map { "\u{201C}\($0)\u{201D}" }.joined(separator: ", ")),
            Row(title: say("What gets you out"), line: about.out.isEmpty ? nothing : kinds(about.out)), Row(title: say("What doesn't"), line: kinds(about.not)),
            Row(title: say("What it's instead of"), line: about.instead.map { Swap.said($0.rawValue).capitalizedFirst } ?? nothing),
            Row(title: say("Suits you"), line: traits(about.suits)), Row(title: say("Doesn't suit you"), line: traits(about.doesnt)), Row(title: say("Lately"), line: kinds(about.lately)),
            Row(title: say("The day"), line: isLookedUp ? "\(day), \(say(kept: about.sky.rawValue))" : say("\(day), and the weather in one word")),
            Row(title: say("The choices"), line: say("Kinds of places near you, and for each: near or far, what part of the day, new to you or not, alone or with someone, on foot or by bike, how long it's open, and if that's sure")),
            // A yes is for the ones after this too, so what they can also say is told now.
            Row(title: say("Later on"), line: say("Which of those suit you and which don't, what won't get you out, what did lately, and anything you type that a map wouldn't know, such as \u{201C}something weird\u{201D}")),
        ].filter { !$0.line.isEmpty }
    }
}

extension Stall {
    /// What a note would say if they asked for this now, and what of their own words may go along or be read first. What was asked for is on their list by the time it goes, so it's in here too.
    /// `names` are people they know. They're cut here the way they are before anything goes.
    public func telling(for ask: Ask?, besides names: [String] = [], now: Date, calendar: Calendar) -> Telling {
        var asked = self; if let want = ask?.want { asked.add(want) }
        let today = calendar.startOfDay(for: now), day = ask?.when?.isTomorrow == true ? calendar.date(byAdding: .day, value: 1, to: today) ?? today : today
        return Telling(asked.about(day, now: max(now, day), .dry, calendar), isLookedUp: false, typed: asked.unread(besides: names).map(\.wish) + asked.wants.compactMap { $0.means?.wish })
    }
}

private extension Note.Day {
    func with(_ part: Note.Part) -> String {
        switch (self, part) {
        case (.weekday, .morning): say("A weekday morning"); case (.weekday, .midday): say("Midday on a weekday"); case (.weekday, .afternoon): say("A weekday afternoon"); case (.weekday, .evening): say("A weekday evening")
        case (.weekend, .morning): say("A weekend morning"); case (.weekend, .midday): say("Midday on a weekend"); case (.weekend, .afternoon): say("A weekend afternoon"); case (.weekend, .evening): say("A weekend evening")
        }
    }
}
extension Kind {
    /// What the kinds in a note are called wherever a person reads them. "Somewhere" is only a word between programs, for what none of the others fits, so that one comes last.
    public static func inWords(_ all: [Kind]) -> [String] { (all.filter { $0 != .somewhere } + all.filter { $0 == .somewhere }).map(\.inWords) }
    var inWords: String {
        switch self { case .somewhere: say("something else"); case .water: say("the water"); case .view: say("a good view"); default: say(kept: rawValue) }
    }
}
extension Note.Trait {
    /// "Short" is a word between programs. This is what it means, the way `Note.Far` counts.
    public var inWords: String {
        switch self {
        case .morning, .midday, .afternoon, .evening, .alone: say(kept: rawValue)
        case .short: say("ten minutes or less"); case .middle: say("ten to twenty minutes"); case .long: say("more than twenty minutes")
        case .new: say("somewhere new"); case .known: say("somewhere you know"); case .together: say("with someone"); case .foot: say("on foot"); case .bike: say("by bike")
        }
    }
}
