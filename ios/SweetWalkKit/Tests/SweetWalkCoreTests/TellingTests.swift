import Foundation
import Testing
@testable import SweetWalkCore

private extension Telling {
    /// The rows without one of them, and that one.
    struct Rows { var rows: [Row], typed = ""; init(_ all: Telling, but title: String) { rows = all.rows.filter { $0.title != title }; typed = all.rows.first { $0.title == title }?.line ?? "" } }
}

/// The board that asks whether a note may go says what's in it, and can't say less.
struct TellingTests {
    /// Somebody with a few weeks behind them, another one for every seed, who hasn't been asked yet.
    private func somebody(_ seed: Int) -> Stall {
        var s = NoteTests.telling().stall, r = SplitMix(UInt64(seed)); s.getsHelp = nil
        if seed % 4 == 1 { s.trade([Swap("TV"), Swap("ordering in")], calendar: cal) }; if seed % 4 == 2 { s.trade([], calendar: cal) }
        for day in 2..<(2 + seed % 10) {
            let now = at(8, 0, day: day), minutes = [7, 14, 23].randomElement(using: &r)!, o = Outing(want: s.wants.randomElement(using: &r)!, spot: spot("Place \(minutes)", minutes), leave: at([9, 12, 15, 19].randomElement(using: &r)!, 0, day: day), hour: clear().hours[12])
            s.look(now: now, calendar: cal); s.putUp(o, now: now)
            if Bool.random(using: &r) { s.yes(now: now, calendar: cal); s.changeOfPlan(now: now) } else { s.no([.tooFar, .badTime, .notInTheMood, nil].randomElement(using: &r)!, now: now, calendar: cal) }
        }
        return s
    }
    /// Two of them are as close as it gets, so there's still something to choose for somebody who was promised something closer.
    private func ways(to want: Want, on day: Int) -> [Outing] { [(5, 13), (5, 16), (17, 13), (23, 16)].map { Outing(want: want, spot: spot("Place \($0)", $0), leave: at($1, 0, day: day), hour: clear().hours[13]) } }

    /// What the board says before they answer is what goes after a yes to it, for the very same ask. Only the weather has to be looked up in between.
    @Test func whatTheBoardSaysIsWhatGoes() throws {
        var titles: Set<String> = []
        for seed in 0..<40 { for ask in [Ask.minutes(25, .soon), .minutes(10, .tomorrow), .minutes(10, .tomorrowMorning), .want(dumplings, .tomorrowAfternoon), .want(dumplings, .tomorrowFrom(540)), .want(dumplings), .want(want("a bookshop", .place)), .want(want("Zebulon's cave", .place)), .want(want("Maya", .person))] {
            var s = somebody(seed), r = SplitMix(UInt64(seed)); let now = at([9, 12, 15, 18][seed % 4]), day = ask.when?.isTomorrow == true ? 13 : 12
            let asked = s.telling(for: ask, now: now, calendar: cal)
            // They say yes, and the app looks for what they asked for.
            s.getHelp(true); var thing = dumplings; if let want = ask.want { s.add(want); thing = want }
            s.look(for: ask, now: now, calendar: cal)
            let note = try #require(s.askForHelp(.success(ways(to: s.wants.first { $0.words == thing.words } ?? thing, on: day)), now: now, calendar: cal, using: &r)), went = Telling(note.about)
            // Their own words go by themselves first, to be read. The board says those too.
            let typed = "What you typed", board = Telling.Rows(asked, but: typed), sent = Telling.Rows(went, but: typed); #expect(sent.typed.isEmpty || board.typed.contains(sent.typed))
            #expect(board.rows.map(\.title) == sent.rows.map(\.title), "\(seed), \(ask)")
            for (said, went) in zip(board.rows, sent.rows) where said != went {
                #expect(said.title == "The day" && said.line.hasSuffix(", and the weather in one word") && went.line == said.line.replacing(", and the weather in one word", with: ", dry"), "\(seed), \(ask): \(said) became \(went)")
            }
            titles.formUnion(sent.rows.map(\.title))
        } }
        #expect(titles.isSuperset(of: ["What gets you out", "What doesn't", "What it's instead of", "Suits you", "Doesn't suit you", "Lately", "The day"]), "all of it came up: \(titles)")
    }
    /// Nobody can say yes to what they weren't told. Somebody new hasn't got a word in most of these yet, so the board says that they can come. Something new in a note needs its words here, or this goes red.
    @Test func everythingANoteCanSayIsOnTheBoard() {
        let says = ["day": "weekday", "part": "part of the day", "sky": "the weather in one word", "instead": "What it's instead of", "out": "What gets you out", "not": "what won't get you out", "suits": "Which of those suit you", "doesnt": "which don't",
                    "lately": "what did lately", "kind": "Kinds of places near you", "far": "near or far", "known": "new to you or not", "company": "alone or with someone", "way": "on foot or by bike", "wishes": "anything you type that a map wouldn't know", "spot": "Kinds of places near you", "till": "how long it's open", "sure": "if that's sure"]
        let place = Note.Place(kind: .park, far: .short, part: .midday, known: .new, company: .alone, way: .foot), about = Note.About(day: .weekday, part: .midday, sky: .dry)
        #expect(Set([Mirror(reflecting: about), Mirror(reflecting: place)].flatMap { $0.children.compactMap(\.label) }) == Set(says.keys))
        let board = Stall(now: at(9), secret: secret).telling(for: .minutes(25, .soon), now: at(9), calendar: cal).rows.map { "\($0.title): \($0.line)" }.joined(separator: "\n")
        for (field, words) in says { #expect(board.contains(words), "\(field)") }
    }
    /// Setup ends with this. The things they've just picked are on it in the note's own words, and so is one of the habits, the one that's closest in the day.
    @Test func rightAfterSetup() {
        var s = Stall(now: at(16), secret: secret); for one in Typed.prepared.prefix(5) { s.add(want(one.words, one.typed.kind)) }
        s.enjoy(Joy("Live music", Joy.ready[2].kinds)!, Joy.ready[2].kinds); s.trade([Swap("scrolling"), Swap("ordering in")], calendar: cal)
        let rows = s.telling(for: .minutes(25, .soon), now: at(16), calendar: cal).rows
        #expect(rows.map(\.title) == ["What gets you out", "What it's instead of", "The day", "The choices", "Later on"])
        #expect(rows.prefix(3).map(\.line) == ["Coffee, dumplings, ice cream, park, live music, record shop, seeing someone", "Ordering in", "A weekday afternoon, and the weather in one word"], "\(rows)")
    }
    /// What they typed is on it the way it would go. Names, numbers and addresses aren't, because they don't.
    @Test func namesAndAddressesArentOnTheBoardEither() {
        // "Zebulon" by itself could be anything, so it would go. The board says so, and then it's theirs to say no.
        let s = NoteTests.telling().stall, typed = s.telling(for: nil, now: at(9), calendar: cal).rows.first { $0.title == "What you typed" }?.line ?? ""; for word in ["mum's lasagna", "zebulon"] { #expect(typed.contains("\u{201C}\(word)\u{201D}"), "\(typed)") }
        for ask in [Ask.minutes(25, .soon), .want(want("17 Quince Lane", .place)), .want(want("Wilhelmina", .person))] {
            let rows = s.telling(for: ask, now: at(9), calendar: cal).rows, said = rows.map(\.line).joined(separator: " ").lowercased()
            for word in ["quince", "lane", "heron", "lucky", "wilhelmina", "quagmire", "nail", "biting"] { #expect(!said.contains(word), "\(word)") }
            #expect(rows.contains { $0.title == "What it's instead of" && $0.line == "Something else" })
        }
    }
    /// Whatever kind of place it is and whatever suits them, it's said in words that somebody would use. "Bird watching" is none of the kinds, and the board called it "somewhere".
    @Test func noWordOutOfTheCodeIsOnTheBoard() {
        // These mean something to a program and nothing to whoever reads them, in one language and in the other.
        let codes: Set = ["somewhere", "short", "middle", "long", "new", "known", "together", "foot", "bike", "damp", "water", "view", "algún lugar", "cerca", "ni cerca ni lejos", "lejos", "nuevo", "conocido"]
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) {
            for kind in Kind.allCases {
                let rows = Telling(.init(day: .weekday, part: .midday, sky: .dry, out: [kind], not: [kind], lately: [kind])).rows, said = rows.filter { [say("What gets you out"), say("What doesn't"), say("Lately")].contains($0.title) }
                #expect(said.count == 3 && said.allSatisfy { !codes.contains($0.line.lowercased()) }, "\(kind), \(tongue): \(said.map(\.line))")
            }
            let words = Kind.inWords([.somewhere, .park, .trail]) + Note.Trait.allCases.map(\.inWords); #expect(codes.isDisjoint(with: words) && words[2] == say("something else"), "\(words)")
        } }
    }
    @Test func theBoardIsInTheirLanguage() {
        let full = Note.About(day: .weekday, part: .midday, sky: .dry, instead: .tv, out: [.coffee], not: [.shop], suits: Note.Trait.allCases, doesnt: [.long], lately: [.park]), english = Telling(full).rows
        let spanish = Tongue.$pretend.withValue(.spanish) { Telling(full).rows }; #expect(english.count == 9 && spanish.count == 9)
        for (a, b) in zip(english, spanish) { #expect(a.title != b.title && a.line != b.line, "\(a)") }
        #expect(!Telling(full).rows[3].line.contains("short") && !Telling(full).rows[3].line.contains("middle"), "words between programs aren't plain ones")
        var days: Set<String> = []
        for day in Note.Day.allCases { for part in Note.Part.allCases { for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) { _ = days.insert(Telling(.init(day: day, part: part, sky: .dry), isLookedUp: false).rows[2].line) } } } }
        #expect(days.count == Note.Day.allCases.count * Note.Part.allCases.count * 2, "each has its own words, in both")
    }
}
