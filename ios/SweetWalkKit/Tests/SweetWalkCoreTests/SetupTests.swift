import Foundation
import Testing
@testable import SweetWalkCore

/// Setup, board by board: the order, the blocks at the top, and where somebody goes on who closed the app halfway.
struct SetupTests {
    @Test(arguments: [true, false], [true, false]) func oneBoardLeadsToTheNextAndBack(goals: Bool, picks: Bool) {
        let all = Setup.order(goals: goals, picks: picks)
        #expect(!all.contains(.door) && !all.contains(.guest), "a copy that can't sign anybody in never asks"); #expect(all.first == .hello && all.last == .ready && Set(all).count == all.count && all.contains(.goals) == goals && all.contains(.better) == picks)
        #expect(all.contains(.instead) && all.firstIndex(of: .instead)! > all.firstIndex(of: .wantsGoal)!, "the pair is always asked, and after the goals")
        for (a, b) in zip(all, all.dropFirst()) { #expect(a.step(1, goals: goals, picks: picks) == b && b.step(-1, goals: goals, picks: picks) == a) }
        #expect(Setup.hello.step(-1, goals: goals, picks: picks) == nil && Setup.ready.step(1, goals: goals, picks: picks) == nil)
        #expect(Setup.Way.allCases.reduce(into: Set()) { $0.formUnion(Setup.order(goals: true, way: $1, picks: true, extras: true)) } == Set(Setup.allCases))
    }
    /// A guest hears what's different before anything else, and can still go back to signing in. Whoever is in sees the large name once, and isn't asked again.
    @Test func whoeverSignsInAndWhoeverDoesnt() {
        let guest = Setup.order(goals: true, way: .guest), member = Setup.order(goals: true, way: .member)
        #expect(guest.starts(with: [.door, .guest, .start]) && !guest.contains(.hello) && member.starts(with: [.door, .hello, .start]) && !member.contains(.guest) && Set(guest).count == guest.count)
        for (a, b) in zip(guest, guest.dropFirst()) { #expect(a.step(1, goals: true, way: .guest) == b && b.step(-1, goals: true, way: .guest) == a) }
        #expect(Setup.hello.step(-1, goals: true, way: .member) == nil && Setup.start.step(-1, goals: true, way: .member) == .hello)
        // Their account can end while one of these is up, and nobody is left on a board that leads nowhere.
        for board in Setup.allCases { for way in Setup.Way.allCases { #expect(board == .ready || board.step(1, goals: false, way: way) != nil, "\(board), \(way)") } }
        var s = blank(); #expect(Setup.goesOn(s, way: .guest) == .door && Setup.goesOn(s, way: .member) == .hello && Setup.goesOn(s, way: .plain) == .hello)
        s.meet(); s.reach(Setup.guest.rawValue); #expect(Setup.goesOn(s, way: .guest) == .guest && Setup.goesOn(s, way: .member) == .hello && Setup.goesOn(s, way: .plain) == .hello)
        s.reach(Setup.out.rawValue); for way in Setup.Way.allCases { #expect(Setup.goesOn(s, way: way) == .out, "whoever was past it isn't sent back") }
    }
    /// Each of them says its own name in both languages. Which of them stand on a board is in WaysInTests.
    @Test func theWaysInAreInOneList() {
        #expect(Member.Through.allCases == [.apple, .google, .facebook, .email], "in the order they're drawn in")
        #expect(Words(calendar: .current, degrees: .fahrenheit).language == "English · °F")
        for through in Member.Through.allCases { for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) { #expect(through.button.contains(through.name) && Words(calendar: .current, degrees: .celsius).hasAccount(through: through).text.contains(through.name)) } } }
    }
    /// The board says what went wrong where that's known, and otherwise what the drawing says. Either way it has the same name.
    @Test func whyItDidntWorkIsSaidWhereItsKnown() {
        let words = Words(calendar: .current, degrees: .fahrenheit); #expect(words.couldNotSignIn().text == "Something went wrong. Please try again.")
        for why in [AccountTrouble.offline, .apple, .helper, .old] { let said = words.couldNotSignIn(why); #expect(said.spoken == "Sign-in not successful" && said.text == words.trouble(why, .join) && said.text != words.couldNotSignIn().text) }
    }
    /// Picking no goal after all is a no, and that may not leave anybody on a board that isn't there any more.
    @Test func aBoardThatsUpIsAlwaysOneOfThem() {
        #expect(Setup.goals.step(1, goals: false) == .instead && Setup.goals.step(-1, goals: false) == .wantsGoal)
        #expect(Setup.better.step(1, goals: false) == .ready && Setup.better.step(-1, goals: false) == .limits)
    }
    /// The budget, Apple Health and the coach are the last thing before the first walk, for whoever isn't a guest. A guest has none of it, and nobody stays on that board once there's nothing on it.
    @Test(arguments: [true, false], [true, false]) func whatsOffUntilTheyWantItComesLast(goals: Bool, picks: Bool) {
        for way in [Setup.Way.plain, .member] {
            let all = Setup.order(goals: goals, way: way, picks: picks, extras: true); #expect(all.suffix(2) == [.extras, .ready] && all.count == Setup.order(goals: goals, way: way, picks: picks).count + 1)
            for (a, b) in zip(all, all.dropFirst()) where a != .door { #expect(a.step(1, goals: goals, way: way, picks: picks, extras: true) == b && (a == .hello || b.step(-1, goals: goals, way: way, picks: picks, extras: true) == a), "\(a), then \(b)") }
        }
        #expect(!Setup.order(goals: goals, way: .guest, picks: picks, extras: true).contains(.extras))
        var s = blank(); s.meet(); s.reach(Setup.extras.rawValue); #expect(Setup.goesOn(s, way: .member, extras: true) == .extras && Setup.goesOn(s, way: .member) == .ready && Setup.goesOn(s, way: .guest, extras: true) == .ready)
    }
    @Test(arguments: [true, false], [(false, false), (true, false), (false, true), (true, true)]) func everyBoardMovesTheBlocks(goals: Bool, more: (picks: Bool, extras: Bool)) {
        let (picks, extras) = more, all = Setup.order(goals: goals, picks: picks, extras: extras), far = all.compactMap { $0.howFar(picks: picks, extras: extras) }
        #expect(all.first!.howFar() == nil && all.last!.howFar() == nil && far.count == all.count - 2, "the first and the last stand by themselves")
        #expect(far.allSatisfy { $0.of == 4 && $0.filled > 0 && $0.filled <= 1 })
        for (a, b) in zip(far, far.dropFirst()) { #expect(Double(b.part) + b.filled > Double(a.part) + a.filled && b.part - a.part <= 1 && (b.part == a.part || a.filled == 1), "\(a), then \(b)") }
        #expect(far.last!.part == far.last!.of && far.last!.filled == 1)
        #expect(HowFar(part: 2, filled: 0.5, of: 4) == HowFar(part: 2, filled: 0.5, of: 4) && (1...4).map(HowFar(part: 2, filled: 0.5, of: 4).share) == [1, 0.5, 0, 0])
    }

    /// Whoever listens hears that they've got on: the boards about how it works are one part, and each says which it is.
    @Test func theBoardsAboutHowItWorksDontSoundTheSame() {
        #expect(Setup.sideBySide.map { $0.howFar()?.spoken } == ["Part 1 of 4, page 1 of 3", "Part 1 of 4, page 2 of 3", "Part 1 of 4, page 3 of 3"])
        #expect(Setup.out.howFar()?.spoken == "Part 2 of 4" && Setup.limits.howFar()?.spoken == "Part 4 of 4"); Tongue.$pretend.withValue(.spanish) { #expect(Setup.walk.howFar()?.spoken == "Parte 1 de 4, página 2 de 3") }
    }
    /// How it works slides under a finger, on and back. A little isn't enough, and there's nothing past either end or on any other board.
    @Test func howItWorksSlidesOnAndBack() {
        #expect(Setup.start.landing(after: -0.2) == .walk && Setup.walk.landing(after: -0.9) == .after && Setup.after.landing(after: 0.3) == .walk && Setup.walk.landing(after: 0.2) == .start)
        #expect(Setup.start.landing(after: 1) == .start && Setup.after.landing(after: -1) == .after && Setup.sideBySide.allSatisfy { $0.landing(after: 0.19) == $0 && $0.landing(after: -0.19) == $0 })
        for board in Setup.allCases where !Setup.sideBySide.contains(board) { #expect(board.landing(after: -1) == board && board.landing(after: 1) == board) }
        for (a, b) in zip(Setup.sideBySide, Setup.sideBySide.dropFirst()) { #expect(b.rawValue == a.rawValue + 1 && a.step(1, goals: false) == b && a.howFar() != b.howFar(), "side by side, one after the other, and the blocks move") }
    }

    /// What each of the first screens had saved when the app was closed on it, by the version before this one.
    private static func file(_ name: String) throws -> Data { try Data(contentsOf: repo.appending(path: "ios/SweetWalkKit/Tests/Fixtures/stall-setup-\(name).json")) }
    @Test(arguments: [("hello", .hello), ("out", .out), ("instead", .instead), ("way", .limits), ("help", .ready)] as [(String, Setup)]) func whoeverStoppedHalfwayGoesOnFromThere(_ name: String, _ board: Setup) throws {
        let s = try JSONDecoder().decode(Stall.self, from: Self.file(name)); #expect(s.isNew)
        #expect(Setup.goesOn(s) == board)
        // Nothing they'd said is asked again, and nothing of it is gone.
        #expect(s.list.map(\.words) == (name == "hello" ? [] : ["dumplings", "Climbing", "tortas ahogadas"]))
        #expect(s.habits.map(\.habit) == (["hello", "out"].contains(name) ? [] : ["ordering in", "biting my nails"]) && s.rules.pay == (["way", "help"].contains(name) ? .bike : .foot))
        // And the rest of the way is there from it.
        let rest = Setup.order(goals: !s.goals.isEmpty).drop { $0 != Setup.goesOn(s) }; #expect(rest.last == .ready && rest.contains(.limits) == (name != "help"))
    }
    /// From before any board was written down, what they'd picked says it.
    @Test func anOlderFileSaysItByWhatsInIt() throws {
        for (name, board) in [("hello", Setup.hello), ("out", .out), ("way", .instead)] {
            var tree = try #require(JSONSerialization.jsonObject(with: Self.file(name)) as? [String: Any]); tree["reached"] = nil
            #expect(Setup.goesOn(try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: tree))) == board)
            // One from a newer version, with a board nobody here has heard of.
            tree["reached"] = 99; #expect(Setup.goesOn(try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: tree))) == board)
        }
    }
    @Test(arguments: Setup.allCases) func closingTheAppKeepsTheBoard(_ board: Setup) throws {
        var s = blank(); s.meet(); s.reach(board.rawValue)
        #expect(Setup.goesOn(try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))) == board)
    }
    /// Whether a large model may help is asked before the last board, and closing the app isn't a way past it. The answer is only asked for once, and never where there's nobody to help.
    @Test func nobodyGetsPastTheQuestionAboutHelp() throws {
        for (name, at) in [("help", 4), ("help", Setup.ready.rawValue), ("help", Setup.better.rawValue)] {
            var tree = try #require(JSONSerialization.jsonObject(with: Self.file(name)) as? [String: Any]); tree["reached"] = at
            var s = try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: tree)); #expect(s.isUnasked)
            #expect(Setup.goesOn(s, way: .plain, picks: true) == .better && Setup.goesOn(s, way: .plain) == .ready, "\(at)")
            for yes in [true, false] { s.getHelp(yes); #expect(Setup.goesOn(s, way: .plain, picks: true) == (at == Setup.better.rawValue ? .better : .ready), "\(at)") }
        }
        var early = blank(); early.meet(); early.reach(Setup.out.rawValue); #expect(Setup.goesOn(early, way: .guest, picks: true) == .out)
    }

    /// Goals have a board of their own now. Whoever says no there isn't given one for a habit they pick on the next.
    @Test func aHabitSetsNoGoalAtSetup() {
        var s = blank(); s.meet(); s.trade(named: ["ordering in", "TV"], calendar: cal); #expect(s.goals.isEmpty && s.habits.map(\.habit) == ["ordering in", "TV"])
        // One they did set brings its habit along, and keeps it when they pass the board with the habits on it.
        s.aim(for: [.scrollLess, .outFiveDays], numbers: [.outFiveDays: 3], calendar: cal); #expect(s.habits.map(\.habit) == ["ordering in", "TV", "scrolling"])
        s.passInstead(calendar: cal); #expect(s.habits.map(\.habit) == ["scrolling"] && s.goals == [.outFiveDays, .scrollLess])
        s.aim(for: [], calendar: cal); s.passInstead(calendar: cal); #expect(s.habits.isEmpty)
    }
    /// The start board asks how many minutes, and what for is up to the app. The first time that's what setup was for.
    @Test func theFirstMinutesTheyGiveGoToThePair() {
        for seed in 0..<40 as Range<UInt64> {
            var s = blank(), r = SplitMix(seed); s.meet(); for w in [want("a park", .place), want("the water", .place), dumplings, bread, want("a view", .place)] { s.add(w) }
            s.trade(named: ["ordering in"], calendar: cal); s.welcome()
            func walks() -> [Outing] { s.wants.enumerated().map { i, w in Outing(want: w, spot: spot("Place \(i)", 9 + i), leave: at(9, 30), hour: clear().hours[9]) } }
            let words = s.pair()!.words; #expect(s.isFirst && words == "dumplings")
            s.look(for: .minutes(25, .soon), now: at(9), calendar: cal); #expect(s.toLookFor(atMost: 4, using: &r)[0] == dumplings, "it's always looked for")
            s.found(.success(walks()), now: at(9), calendar: cal, using: &r); #expect(s.current?.want == dumplings && s.others.count == 2 && !s.isFirst)
        }
        // From then on it's one of the things on their list, like any other.
        var leads = Set<String>()
        for seed in 0..<40 as Range<UInt64> {
            var s = blank(), r = SplitMix(seed); s.meet(); for w in [dumplings, bread, want("a park", .place)] { s.add(w) }; s.trade(named: ["ordering in"], calendar: cal); s.welcome()
            for _ in 0..<2 { s.look(for: .minutes(25, .soon), now: at(9), calendar: cal); s.found(.success(s.wants.map { Outing(want: $0, spot: spot($0.words, 12), leave: at(9, 30), hour: clear().hours[9]) }), now: at(9), calendar: cal, using: &r) }
            leads.insert(s.current!.want.words)
        }
        #expect(leads.count == 3, "\(leads)")
        // Somebody who wants nothing swapped still gets what they picked, and not what most people like.
        for seed in 0..<40 as Range<UInt64> {
            var s = blank(), r = SplitMix(seed); s.meet(); s.add(dumplings); s.welcome(); s.look(for: .minutes(25, .soon), now: at(9), calendar: cal)
            let all = s.toLookFor(atMost: 4, using: &r); #expect(all.count == 4)
            s.found(.success(all.map { Outing(want: $0, spot: spot($0.words, 12), leave: at(9, 30), hour: clear().hours[9]) }), now: at(9), calendar: cal, using: &r); #expect(s.current?.want == dumplings && s.others.count == 2)
        }
        // Something they name is what they get, and the pair still has its turn after that.
        var s = blank(), r = SplitMix(1); s.meet(); s.add(dumplings); s.trade(named: ["ordering in"], calendar: cal); s.welcome()
        s.look(for: .want(bread), now: at(9), calendar: cal); s.found(.success([Outing(want: bread, spot: spot(), leave: at(9, 30), hour: clear().hours[9])]), now: at(9), calendar: cal, using: &r); #expect(s.current?.want == bread && s.isFirst)
    }

}
