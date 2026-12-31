import Foundation
import Testing
@testable import SweetWalkCore

/// Help with choosing, when someone asked and there are three to choose from. Its order says which three and which one leads, among what the rules allow.
struct ThreeTests {
    private static let wants = [want("dumplings"), want("good coffee"), want("the pond", .place), want("bookshops", .place), want("live music", .place), want("Maya", .person)]
    private static let moving = Ask.minutes(25, .laterToday), pond = Ask.want(wants[2]), typed = Ask.want(want("flowers", .place))
    private let now = at(11)

    private func stall(_ ask: Ask, goals: [Goal] = []) -> Stall {
        var s = Stall(now: at(9), secret: secret); s.getsHelp = true
        for w in Self.wants { s.add(w) }
        s.aim(for: goals, calendar: cal); s.look(for: ask, now: now, calendar: cal); return s
    }
    /// What the real planner finds for what the stall wants to look for.
    private func found(_ s: Stall, minutes: [Int] = [6, 14, 23]) -> [Outing] {
        var r = SplitMix(1); let wants = s.toLookFor(atMost: 6, using: &r) + s.wants.filter { $0.kind == .person }, places = ["Lucky Fold", "Corner Market", "Heron Park", "Second Chapter", "The Wall", "Crumb & Sons", "Kite Steps", "Two Scoops"]
        let spots = Dictionary(uniqueKeysWithValues: wants.enumerated().map { i, w in (w.id, minutes.enumerated().map { spot(places[(i + $0) % places.count], $1) }) })
        return (try? Planner.options(wants: wants, spots: spots, sky: clear(), busy: [], latitude: 40.7, longitude: -74, rules: s.rules, ask: s.ask, now: now, calendar: cal).get()) ?? []
    }
    /// What leaves at one time, for three things on the list. That's few enough for all of it to be in the note, which only has room for the ones they'd like best.
    private func few(_ all: [Outing]) -> [Outing] {
        let some = all.filter { ["dumplings", "good coffee", "bookshops"].contains($0.want.words) && $0.company == nil }
        return Dictionary(grouping: some, by: \.leave).values.max { ($0.count, $1[0].leave) < ($1.count, $0[0].leave) } ?? []
    }
    private func up(_ s: Stall) -> [Outing] { s.current.map { [$0] + s.others } ?? [] }
    private func place(_ o: Outing, _ s: Stall) -> Note.Place { Note.Place(o, o.kind, been: s.been, cal) }
    /// Asks, hears an answer, and puts up what comes of it. The note is what was asked.
    private func choose(_ s: inout Stall, _ found: [Outing], seed: UInt64, _ answer: (Note) -> Advice?) throws -> Note {
        var r = SplitMix(seed); let note = try #require(s.askForHelp(.success(found), now: now, calendar: cal, using: &r))
        if let advice = answer(note) { s.hear(advice, to: note) }
        s.found(.success(found), now: now, calendar: cal, using: &r); return note
    }

    /// The first three it named that differ in the way that matters go up, in its order. For both ways in.
    @Test(arguments: [moving, pond, typed]) func itsOrderIsTheThreeAndTheLead(_ ask: Ask) throws {
        for seed in 0..<60 as Range<UInt64> {
            var s = stall(ask), r = SplitMix(seed ^ 0xABC); let all = found(s), order = Array(1...12).shuffled(using: &r)
            let note = try choose(&s, all, seed: seed) { note in Advice(order: order.filter { $0 <= note.places.count }, because: [.kind, .far]) }
            let ranked = order.filter { $0 <= note.places.count }.map { note.places[$0 - 1] }, three = up(s)
            #expect(three.count == 3 && place(three[0], s) == ranked[0] && three[0].why == [.kind, .far], "the lead is its first choice")
            // Each of the others is the best it named among those that are different enough from the ones before.
            func rank(_ o: Outing) -> Int { ranked.firstIndex(of: place(o, s)) ?? 99 }
            for (n, o) in three.enumerated().dropFirst() {
                let before = three.prefix(n), some = all.filter { isDifferent($0, before, ask) }, ideas = some.filter { c in !before.contains { isSameIdea($0, c, s) } }
                let better = (ideas.isEmpty ? some : ideas).filter { rank($0) < rank(o) }; #expect(ideas.isEmpty || !before.contains { isSameIdea($0, o, s) }, "seed \(seed): \(n) is more of the same")
                #expect(better.isEmpty, "seed \(seed): \(n) should have been \(better.first.map { "\(place($0, s))" } ?? "")"); #expect(o.why == nil, "it only gave a reason for its first")
            }
        }
    }
    private func isDifferent(_ o: Outing, _ others: some Sequence<Outing>, _ ask: Ask) -> Bool {
        if case .minutes = ask { return !others.contains { $0.want.id == o.want.id } }
        return o.company != nil ? !others.contains { $0.company != nil } : !others.contains { $0.company == nil && $0.spot.key == o.spot.key }
    }
    /// The same kind of place, about as far, in the same part of the day, and nobody else along either. Or it's the same place under other words.
    private func isSameIdea(_ a: Outing, _ b: Outing, _ s: Stall) -> Bool {
        var describer = Describer(been: s.been, isWhole: true, cal); let one = describer.place(a), other = describer.place(b)
        return one.isSameIdea(as: other) || a.spot.key == b.spot.key && (a.company == nil) == (b.company == nil)
    }
    /// Without an answer in time it's the phone's own three, and the first of them says so.
    @Test(arguments: [moving, pond]) func whenNothingComesInTimeThePhonesOwnOrderStands(_ ask: Ask) throws {
        for seed in 0..<40 as Range<UInt64> {
            func three(_ change: (inout Stall, [Outing]) throws -> Void) throws -> [UUID] {
                var s = stall(ask), r = SplitMix(seed); try change(&s, Self.kept[ask]!); s.found(.success(Self.kept[ask]!), now: now, calendar: cal, using: &r)
                #expect(up(s).map(\.isByPhone) == [s.getsHelp == true ? true : nil, nil, nil])
                #expect(up(s).allSatisfy { $0.why == nil } && s.wasHelped(on: now, calendar: cal) != true); return up(s).map(\.id)
            }
            let alone = try three { s, _ in s.getsHelp = false }; #expect(alone.count == 3)
            #expect(try three { s, all in var q = SplitMix(9); _ = try #require(s.askForHelp(.success(all), now: now, calendar: cal, using: &q)) } == alone, "no answer")
            #expect(try three { s, all in var q = SplitMix(9); let note = try #require(s.askForHelp(.success(all), now: now, calendar: cal, using: &q)); s.hear(Advice(order: []), to: note) } == alone, "an empty one")
            // One that comes when the three are up changes nothing that's up.
            var late = stall(ask), r = SplitMix(seed), q = SplitMix(9); let note = try #require(late.askForHelp(.success(Self.kept[ask]!), now: now, calendar: cal, using: &q))
            late.found(.success(Self.kept[ask]!), now: now, calendar: cal, using: &r); let before = up(late); late.hear(Advice(order: [3, 2, 1], because: [.kind]), to: note); #expect(up(late) == before && before.map(\.id) == alone)
        }
    }
    private static let kept: [Ask: [Outing]] = { let t = ThreeTests(); return Dictionary(uniqueKeysWithValues: [moving, pond].map { ($0, t.found(t.stall($0))) }) }()

    /// A goal that still needs a walk gets one of the three if anything fits it, whoever put the three in order.
    @Test func aGoalStillGetsOneOfTheThree() throws {
        for seed in 0..<60 as Range<UInt64> {
            var s = stall(Self.moving, goals: [.withAFriend]); let all = found(s)
            // It puts everything with somebody last.
            _ = try choose(&s, all, seed: seed) { note in Advice(order: note.places.indices.sorted { note.places[$0].company == .alone && note.places[$1].company == .together }.map { $0 + 1 }) }
            let three = up(s); #expect(three.count == 3 && three.contains { s.goal(metBy: $0, now: now, calendar: cal) == .withAFriend }, "seed \(seed)"); #expect(three[0].company == nil, "but the lead is still its own")
        }
    }
    @Test func whatWasOwedIsKept() throws {
        for seed in 0..<40 as Range<UInt64> {
            var s = stall(Self.moving), r = SplitMix(seed); s.found(.success(found(s, minutes: [14])), now: now, calendar: cal, using: &r); s.no(.tooFar, now: now, calendar: cal)
            // Another question, so what was up already may come up again. The promise isn't about the question.
            s.look(for: .minutes(24, .laterToday), now: now, calendar: cal)
            let all = few(found(s)); #expect(all.count <= Note.most.places && all.contains { $0.minutes > 20 }, "there's something far to choose")
            // It would send them as far as it can.
            let note = try choose(&s, all, seed: seed) { note in Advice(order: note.places.indices.sorted { note.places[$0].far == .long && note.places[$1].far != .long }.map { $0 + 1 }) }
            #expect(note.places.allSatisfy { $0.far == .short } && up(s).allSatisfy { $0.minutes < 14 } && !up(s).isEmpty)
        }
    }
    /// "Show me others" shows others, also when it would rather say the same again.
    @Test func othersAreOthers() throws {
        for seed in 0..<40 as Range<UInt64> {
            var s = stall(Self.moving), seen: Set<String> = []
            for round in 0..<3 {
                s.look(for: Self.moving, now: now, calendar: cal); let all = found(s); var r = SplitMix(seed &+ UInt64(round))
                if let note = s.askForHelp(.success(all), now: now, calendar: cal, using: &r) { s.hear(Advice(order: Array(1...note.places.count)), to: note) }
                s.found(.success(all), now: now, calendar: cal, using: &r)
                let names = up(s).map { "\($0.want.words) \($0.spot.key) \($0.company ?? "")" }; #expect(!names.isEmpty && seen.isDisjoint(with: names), "round \(round)"); seen.formUnion(names)
            }
        }
    }
    /// Whatever it answers, all three keep every rule. And what they always say no to doesn't lead because a model thinks it should.
    @Test func noAnswerCanBreakARule() throws {
        for seed in 0..<200 as Range<UInt64> {
            var r = SplitMix(seed), s = stall([Self.moving, Self.pond, Self.typed].randomElement(using: &r)!, goals: Array(Goal.allCases.shuffled(using: &r).prefix(3)))
            if Bool.random(using: &r) { s.avoid(spot(["Heron Park", "Lucky Fold"].randomElement(using: &r)!).key, true) }
            let all = found(s), note = try choose(&s, all, seed: seed) { _ in Advice(order: (0..<20).map { _ in [Int.min, -1, 0, 1, 2, 5, 9, 12, 13, .max].randomElement(using: &r)! }, because: [.new]) }
            let three = up(s); #expect((1...3).contains(three.count) && Set(three.map(\.id)).count == three.count)
            for o in three { #expect(all.contains { $0.id == o.id } && !s.avoided.contains(o.spot.key) && o.minutes <= 25 && (o.kind.makesSense(o.arrive, cal, light: nil) || o.want.isOnePlace)) }
            #expect(!note.places.contains { p in !all.contains { place($0, s) == p && !s.avoided.contains($0.spot.key) } })
        }
        var no = stall(Self.moving)
        for _ in 0..<12 { no.look(for: Self.moving, now: now, calendar: cal); no.putUp(found(no).first { $0.want.words == "dumplings" }!, now: now); no.no(.notInTheMood, now: now, calendar: cal) }
        no.look(for: .minutes(15, .laterToday), now: now, calendar: cal); let all = few(found(no))
        let note = try choose(&no, all, seed: 1) { note in Advice(order: note.places.indices.sorted { note.places[$0].kind == .dumplings && note.places[$1].kind != .dumplings }.map { $0 + 1 }) }
        #expect(note.places.contains { $0.kind == .dumplings }, "it was there to be put first")
        #expect(up(no)[0].want.words != "dumplings", "twelve times no is an answer too")
    }
    /// What somebody typed is asked about as a kind of thing, or not at all.
    @Test func whatTheyTypedNeverGoes() throws {
        for words in ["Mum's lasagna", "Zebulon", "17 Quince Lane", "archery"] {
            var s = stall(.want(want(words, words.contains("lasagna") ? .food : .place))); let all = found(s)
            let note = try choose(&s, all, seed: 4) { _ in nil }
            for word in words.lowercased().split(separator: " ") { #expect(!note.json.lowercased().contains(word)) }
            #expect(note.places.allSatisfy { [.somewhere, .somethingToEat].contains($0.kind) })
        }
        var known = stall(Self.typed); #expect(try choose(&known, found(known), seed: 4) { _ in nil }.places.allSatisfy { $0.kind == .flowers })
    }
}
