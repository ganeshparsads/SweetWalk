import Foundation
import Testing
@testable import SweetWalkCore

/// Whoever helps choose decides the order, and nothing else: every rule holds whatever it says, and what somebody keeps saying no to comes last.
struct AdviceTests {
    private static let wants = [want("dumplings"), want("good bread"), want("the pond", .place), want("bookshops", .place), want("climbing", .place), want("Maya", .person)]
    private static let places = ["Lucky Fold", "Corner Market", "Heron Park", "Second Chapter", "The Wall", "Crumb & Sons"]
    private func stall(_ wants: [Want] = Self.wants, _ now: Date = at(9)) -> Stall {
        var s = Stall(now: at(9, 0, day: 1), secret: secret); s.answerJoys(now: at(9, 0, day: 1)); s.getsHelp = true
        for w in wants { s.add(w) }
        s.look(now: now, calendar: cal); return s
    }
    /// What the real planner finds for everything on the list, on that day.
    private func look(_ s: Stall, _ now: Date, minutes: [Int] = [6, 14, 23]) -> [Outing] {
        let spots = Dictionary(uniqueKeysWithValues: s.wants.enumerated().map { i, w in (w.id, minutes.enumerated().map { spot(Self.places[(i + $0) % Self.places.count], $1) }) })
        return (try? Planner.options(wants: s.wants, spots: spots, sky: clear(from: cal.startOfDay(for: now)), busy: [], latitude: 40.7, longitude: -74, rules: s.rules, now: now, calendar: cal).get()) ?? []
    }
    private func day(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: at(9, 0, day: 2))! }

    // MARK: P18

    /// Any answer at all, however wrong, and whatever they've been promised.
    @Test func noAnswerCanBreakARule() throws {
        for seed in 0..<200 {
            var r = SplitMix(UInt64(seed)), s = stall()
            // A few days of life first, so there's something to break.
            for n in 0..<Int.random(in: 0...4, using: &r) {
                s.look(now: day(n), calendar: cal); s.found(.success(look(s, day(n))), now: day(n), calendar: cal, using: &r)
                if Bool.random(using: &r) { s.yes(now: day(n), calendar: cal); s.changeOfPlan(now: day(n)) } else { s.no(Taste.Reason.allCases.randomElement(using: &r), now: day(n), calendar: cal) }
            }
            if Bool.random(using: &r) { s.avoid(spot(Self.places.randomElement(using: &r)!).key, true) }
            if Bool.random(using: &r) { _ = s.tease(now: day(5), calendar: cal, using: &r) }
            if Int.random(in: 0..<4, using: &r) == 0 { s.enjoy(Joy("Live music", [.init("a record shop", "record store")])!, [.init("a record shop", "record store")]) }
            s.look(now: day(6), calendar: cal)
            let found = look(s, day(6)), (allowed, last) = s.mayGoUp(found, cal), others = Set(allowed.map(\.want.id)).count > 1
            let note = try #require(s.askForHelp(.success(found), now: day(6), calendar: cal, using: &r))
            s.hear(Advice(order: (0..<20).map { _ in Bool.random(using: &r) ? [Int.min, -1, 0, 13, 99, .max].randomElement(using: &r)! : Int.random(in: 1...12, using: &r) }, because: [.kind, .far, .new, .sky]), to: note)
            let pick = try #require(s.pick(.success(found), now: day(6), calendar: cal, using: &r))
            #expect(allowed.contains { $0.id == pick.id } && found.contains { $0.id == pick.id })
            #expect(!s.avoided.contains(pick.spot.key)); if others, let last { #expect(pick.want.id != last) }
            if case .tooFar? = s.owed?.reason { #expect(pick.minutes < s.owed!.minutes || pick.minutes == allowed.map(\.minutes).min()) }
            #expect(pick.minutes <= s.rules.longestWalk && pick.home <= at(20, 0, day: 8) && pick.kind.makesSense(pick.arrive, cal, light: nil) && (pick.why?.count ?? 0) <= 2)
            #expect(!note.places.contains { p in !allowed.contains { Note.Place($0, $0.kind, been: s.been, cal) == p } }, "it's never even asked about a place that can't go up")
        }
    }
    /// The best of what's allowed, when the whole answer is about something that isn't.
    @Test func thePromiseOfSomethingCloserOutranksIt() throws {
        for seed in 0..<60 {
            var s = stall(), r = SplitMix(UInt64(seed)); s.putUp(look(s, day(0)).first { $0.minutes == 14 }!, now: day(0)); s.no(.tooFar, now: day(0), calendar: cal)
            s.look(now: day(1), calendar: cal)
            let found = look(s, day(1)), note = try #require(s.askForHelp(.success(found), now: day(1), calendar: cal, using: &r))
            #expect(note.places.allSatisfy { $0.far == .short })
            s.hear(Advice(order: Array(1...12)), to: note)
            #expect(try #require(s.pick(.success(found), now: day(1), calendar: cal, using: &r)).minutes < 14)
        }
    }
    @Test func numbersThatArentThereAndRepeatsAreLeftOut() throws {
        var s = stall(), r = SplitMix(1); let found = look(s, day(1)), note = try #require(s.askForHelp(.success(found), now: day(1), calendar: cal, using: &r))
        s.hear(Advice(order: [0, 99, 3, 3, -4, .max, .min, 1]), to: note)
        #expect(s.help?.asked?.order == [note.places[2], note.places[0]])
        s.hear(Advice(order: [2]), to: Note(note.about, Array(note.places.reversed()))!); #expect(s.help?.asked?.order == [note.places[2], note.places[0]], "an answer to something else isn't one")
    }
    @Test func wordsNobodyAgreedOnAreLeftOut() throws {
        let odd = try RunnerJSON.decoder.decode(Advice.self, from: Data(#"{"order":[2,1],"because":["Maya","far"]}"#.utf8))
        #expect(odd == Advice(order: [2, 1], because: [.far]))
        #expect(try RunnerJSON.decoder.decode(Advice.self, from: Data(#"{"order":[1]}"#.utf8)) == Advice(order: [1]))
    }

    // MARK: P20

    /// No answer, or an empty one, and the phone picks exactly what it would have picked.
    @Test func withoutAnAnswerItPicksAsItAlwaysDid() throws {
        for seed in 0..<100 {
            func pick(_ change: (inout Stall, [Outing]) -> Void) throws -> UUID {
                var s = stall(); let found = Self.found; change(&s, found)
                var r = SplitMix(UInt64(seed)); let pick = try #require(s.pick(.success(found), now: day(1), calendar: cal, using: &r)); #expect(pick.why == nil); return pick.id
            }
            let alone = try pick { s, _ in s.getsHelp = false }
            #expect(try pick { s, all in var q = SplitMix(7); _ = s.askForHelp(.success(all), now: day(1), calendar: cal, using: &q) } == alone, "no answer")
            #expect(try pick { s, all in var q = SplitMix(7); let note = s.askForHelp(.success(all), now: day(1), calendar: cal, using: &q)!; s.hear(Advice(order: []), to: note) } == alone, "an empty one")
            #expect(try pick { s, all in var q = SplitMix(7); let note = s.askForHelp(.success(all), now: day(0), calendar: cal, using: &q)!; s.hear(Advice(order: [1]), to: note) } == alone, "yesterday's")
        }
    }
    /// The page about who helps never lets anybody think it helped when it didn't.
    @Test func itSaysWhetherAnAnswerCame() throws {
        var s = stall(), r = SplitMix(7); #expect(s.wasHelped(on: day(1), calendar: cal) == nil, "nobody asked yet")
        let note = try #require(s.askForHelp(.success(Self.found), now: day(1), calendar: cal, using: &r)); #expect(s.wasHelped(on: day(1), calendar: cal) == false, "no answer")
        s.hear(Advice(order: []), to: note); #expect(s.wasHelped(on: day(1), calendar: cal) == false, "an empty one")
        s.hear(Advice(order: [1]), to: note); #expect(s.wasHelped(on: day(1), calendar: cal) == true); #expect(s.wasHelped(on: day(2), calendar: cal) == nil, "that was yesterday")
        s.getsHelp = false; #expect(s.wasHelped(on: day(1), calendar: cal) == nil, "off is off")
    }
    private static let found: [Outing] = { let t = AdviceTests(); return t.look(t.stall(), t.day(1)) }()

    // MARK: P19

    /// Half past twelve and three o'clock at one place each: few enough that all of them are in the note, so the advice can really put any of them first.
    private func few(_ s: Stall, _ now: Date) -> [Outing] {
        look(s, now, minutes: [14]).filter { o in let c = cal.dateComponents([.hour, .minute], from: o.leave); return o.company == nil && [[12, 30], [15, 0]].contains([c.hour!, c.minute!]) }
    }
    /// How often its first choice is the one that goes up, over many throws of the dice.
    private func share(_ s: Stall, now: Date, first: (Note.Place) -> Bool, throws n: Int = 300) throws -> Double {
        let found = few(s, now); var hits = 0
        for seed in 0..<n {
            var s = s, r = SplitMix(UInt64(seed) &* 77 &+ 5); s.look(now: now, calendar: cal)
            let note = try #require(s.askForHelp(.success(found), now: now, calendar: cal, using: &r))
            let order = note.places.indices.shuffled(using: &r).sorted { first(note.places[$0]) && !first(note.places[$1]) }.map { $0 + 1 }, best = note.places[order[0] - 1]
            try #require(first(best), "it has to be in the note to be put first")
            s.hear(Advice(order: order), to: note)
            let pick = try #require(s.pick(.success(found), now: now, calendar: cal, using: &r))
            if Note.Place(pick, pick.kind, been: s.been, cal) == best { hits += 1 }
        }
        return Double(hits) / Double(n)
    }
    /// The order it says is the order that goes up, on the daily sign and on what somebody asked for, on the first day and weeks later.
    @Test func itsFirstChoiceIsTheOneThatGoesUp() throws {
        #expect(try share(stall(), now: day(1)) { _ in true } == 1)
        for kind in [Kind.dumplings, .climbing, .water] { #expect(try share(stall(), now: day(1)) { $0.kind == kind } == 1, "\(kind)") }
        var s = stall(), r = SplitMix(3)
        for n in 0..<25 { let now = day(n); s.look(now: now, calendar: cal); s.putUp(few(s, now).randomElement(using: &r)!, now: now); s.yes(now: now, calendar: cal); s.changeOfPlan(now: now) }
        // Whatever was up last is left out, because nothing goes up twice running.
        let last = try #require(s.last.flatMap { id in s.wants.first { $0.id == id } }.map(Kind.of))
        #expect(s.taste.answers == 25); for kind in [Kind.dumplings, .climbing, .water] where kind != last { #expect(try share(s, now: day(27)) { $0.kind == kind } == 1, "\(kind), after 25 answers") }
    }
    /// The next one goes up when the first isn't to be had any more: every place it named is taken away in turn.
    @Test func whenTheFirstFallsAwayTheNextOneGoesUp() throws {
        for seed in 0..<20 {
            var s = stall(), r = SplitMix(UInt64(seed)); let all = few(s, day(1)), note = try #require(s.askForHelp(.success(all), now: day(1), calendar: cal, using: &r)), order = Array(1...note.places.count).shuffled(using: &r)
            s.hear(Advice(order: order), to: note); var left = all
            for n in order {
                guard !left.isEmpty else { break }
                var now = s; let pick = try #require(now.pick(.success(left), now: day(1), calendar: cal, using: &r)), place = Note.Place(pick, pick.kind, been: s.been, cal)
                #expect(place == note.places[n - 1]); left.removeAll { Note.Place($0, $0.kind, been: s.been, cal) == place }
            }
        }
    }
    /// A month of the same advice, and of saying no to it and yes to everything else.
    @Test func afterAMonthOfNoItHardlyEverDoes() throws {
        for kind in [Kind.dumplings, .climbing, .water] {
            var s = stall(), r = SplitMix(11), against = 0, n = 0
            while against < 30 {
                n += 1; let now = day(n % 20); s.look(now: now, calendar: cal)
                let found = few(s, now); s.putUp(found.filter { ($0.kind == kind) == (n % 2 == 0) }.randomElement(using: &r)!, now: now)
                if case .offer(let o) = s.phase, o.kind == kind { s.no([nil, .notInTheMood].randomElement(using: &r)!, now: now, calendar: cal); against += 1 } else { s.yes(now: now, calendar: cal); s.changeOfPlan(now: now) }
            }
            // Something else went up last, so it isn't only kept off because it would be twice running.
            s.look(now: day(22), calendar: cal); s.putUp(few(s, day(22)).first { $0.kind != kind }!, now: day(22)); s.yes(now: day(22), calendar: cal); s.changeOfPlan(now: day(22))
            let share = try share(s, now: day(25)) { $0.kind == kind }
            #expect(share == 0, "\(kind), after 30 times no")
        }
    }
    /// Thirty times no and nothing else, to whatever it put first.
    @Test func thirtyTimesNoAndNothingElse() throws {
        var s = stall(), r = SplitMix(4); let kind = Kind.dumplings
        for n in 0..<30 { let now = day(n % 20); s.look(now: now, calendar: cal); s.putUp(few(s, now).filter { $0.kind == kind }.randomElement(using: &r)!, now: now); s.no(.notInTheMood, now: now, calendar: cal) }
        // Something else went up yesterday, so it isn't only kept off because it would be twice running.
        s.look(now: day(21), calendar: cal); s.putUp(look(s, day(21)).first { $0.kind == .climbing }!, now: day(21)); s.yes(now: day(21), calendar: cal); s.changeOfPlan(now: day(21))
        let share = try share(s, now: day(25)) { $0.kind == kind }
        #expect(share == 0)
    }
    @Test func everyAnswerIsCounted() {
        var t = Taste(); #expect(t.answers == 0); t.learn(["want/a", "time/midday"], yes: true); t.learn(["want/b"], yes: false, because: .tooFar); #expect(t.answers == 2)
        t.forgetEverything(); #expect(t.answers == 0)
    }

    // MARK: Why

    /// The reasons came with the first choice, so when that can't go up any more, they don't go along with the next one.
    @Test func onlyItsFirstChoiceHasAReason() throws {
        for seed in 0..<60 {
            var s = stall(), r = SplitMix(UInt64(seed)); let found = look(s, day(1)), note = try #require(s.askForHelp(.success(found), now: day(1), calendar: cal, using: &r))
            s.hear(Advice(order: Array(1...note.places.count), because: [.far, .new]), to: note)
            let pick = try #require(s.pick(.success(found), now: day(1), calendar: cal, using: &r))
            #expect(Note.Place(pick, pick.kind, been: s.been, cal) == note.places[0] && pick.why == [.far, .new])
            let left = found.filter { Note.Place($0, $0.kind, been: s.been, cal) != note.places[0] }, next = try #require(s.pick(.success(left), now: day(1), calendar: cal, using: &r))
            #expect(Note.Place(next, next.kind, been: s.been, cal) == note.places[1] && next.why == nil)
        }
    }
    /// Our words, and only the ones that are true of this outing.
    @Test func theReasonIsInOurWordsAndTrue() {
        let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), swap = Swap("ordering in", around: 12)
        func line(_ why: [Advice.Because]?, _ minutes: Int = 8, known: Bool = false, company: String? = nil, habit: Swap? = nil) -> String? { var o = outing(minutes: minutes, company: company); o.why = why; return words.advised(o, known: known, habit: habit, now: at(9)) }
        #expect(line([.far, .new]) == "Picked because it's close, and somewhere new.")
        #expect(line([.kind]) == "Picked because it's your kind of thing." && line([.sky, .part]) == "Picked because it's right for the weather, and a good time of day for it.")
        #expect(line([.far, .kind], 24) == "Picked because it's your kind of thing.", "24 minutes isn't close, whatever anybody says")
        #expect(line([.new], known: true) == line([]) && line([.known], known: true) == "Picked because it's somewhere you know.")
        #expect(line([.together], company: "Maya") == "Picked because it's with Maya." && line([.together]) == "Picked with help from a large model.")
        #expect(line([.instead], habit: swap) == "Picked because it's there instead of ordering in." && line([.instead]) == line([]))
        #expect(line(nil) == nil, "and nothing when the phone picked it alone")
        // Nobody could find out when they're open, so nobody knows that it's a good time for it either.
        var guess = outing(minutes: 8); guess.why = [.part, .kind]; guess.card = PlaceCard(day: PlaceCard.Day(of: at(9), cal.timeZone))
        #expect(words.nobodySays(guess, now: at(9)) && words.advised(guess, known: false, now: at(9)) == "Picked because it's your kind of thing.", "\(words.advised(guess, known: false, now: at(9)) ?? "nothing")")
    }
}
