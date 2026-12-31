import Foundation
import Testing
@testable import SweetWalkCore

func bytes(_ note: Note) -> String { String(decoding: try! RunnerJSON.encoder.encode(RunnerAsk.choose(note)), as: UTF8.self) }

/// What leaves the phone when it asks for help choosing.
struct NoteTests {
    private let file = try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "shared/note.json"))) as! [String: Any]
    private func plain(_ message: Any) throws -> Data { try JSONSerialization.data(withJSONObject: message, options: [.sortedKeys, .withoutEscapingSlashes]) }

    @Test func bothSidesWriteTheSameNote() throws {
        for ask in file["asks"] as! [Any] {
            let sent = try plain(ask), read = try RunnerJSON.decoder.decode(RunnerAsk.self, from: sent)
            guard case .choose(let note) = read else { Issue.record("not a question about choosing"); continue }
            #expect(bytes(note) == String(decoding: sent, as: UTF8.self))
        }
        for answer in file["answers"] as! [Any] {
            let sent = try plain(answer)
            #expect(String(decoding: try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(Advice.self, from: sent)), as: UTF8.self) == String(decoding: sent, as: UTF8.self))
        }
    }
    /// The other end refuses these. This end has no way to write one: it doesn't read, or what it can't say is gone.
    @Test func thePhoneCantWriteWhatTheOtherEndRefuses() throws {
        let refused = file["refused"] as! [[String: Any]]
        #expect(refused.count >= 5)
        for bad in refused {
            let sent = try plain(bad["ask"]!), written = (try? RunnerJSON.decoder.decode(RunnerAsk.self, from: sent)).flatMap { try? RunnerJSON.encoder.encode($0) }
            #expect(written != sent, "\(bad["why"]!)")
        }
        let o = Note.Place(kind: .park, far: .short, part: .midday, known: .new, company: .alone, way: .foot), about = Note.About(day: .weekday, part: .midday, sky: .dry)
        #expect(Note(about, [o]) == nil && Note(about, [o, o]) == nil)
        #expect(Note(about, Kind.allCases.prefix(13).map { var p = o; p.kind = $0; return p }) == nil)
        #expect(Note(about, Kind.allCases.prefix(12).map { var p = o; p.kind = $0; return p }) != nil)
    }
    /// A joy somebody types is worked out on the phone. There's no message left that could carry it.
    @Test func whatYouTypeAsAJoyHasNoMessage() {
        #expect(throws: (any Error).self) { try RunnerJSON.decoder.decode(RunnerAsk.self, from: Data(#"{"v":1,"do":"open","joy":"Pinball"}"#.utf8)) }
    }

    // MARK: From a stall

    /// Everything about this phone is unusual, so anything that got out would show.
    static func telling(now: Date = at(9)) -> (stall: Stall, found: [Outing]) {
        var s = Stall(now: at(9, 0, day: 1), secret: secret), r = SplitMix(5)
        s.answerJoys(now: at(9, 0, day: 1)); s.getsHelp = true
        let wants = [want("Zebulon", .place), want("Mum's lasagna"), want("17 Quince Lane", .place), want("dumplings"), want("climbing", .place), want("Wilhelmina", .person)]
        for w in wants { s.add(w) }
        s.enjoy(Joy("Fluglehorn duets", [.init("the Quagmire Room", "Quagmire Room")])!, [.init("the Quagmire Room", "Quagmire Room")])
        s.trade([Swap("biting my nails", around: 12)], calendar: cal); s.rules.week = 4321
        for day in 2...4 {
            let o = Outing(want: wants[0], company: "Wilhelmina", spot: spot("Heron Park", 13), leave: at(12, 30, day: day), hour: clear().hours[12])
            s.look(now: at(9, 0, day: day), calendar: cal); s.putUp(o, now: at(9, 0, day: day)); s.yes(now: at(9, 0, day: day), calendar: cal)
            s.setOff(now: at(12, 30, day: day)); s.arrive(now: at(12, 43, day: day), calendar: cal); s.rate(true, now: at(12, 44, day: day), calendar: cal); s.tookItsPlace(true, now: at(12, 45, day: day))
        }
        s.look(now: now, calendar: cal)
        let spots = Dictionary(uniqueKeysWithValues: s.wants.map { ($0.id, [spot("Heron Park", 13), spot("Lucky Fold", 7, site: "https://luckyfold.example")]) })
        let found = try! Planner.options(wants: s.wants, spots: spots, sky: clear(from: at(0, 0, day: 12)), busy: [], latitude: 40.7, longitude: -74, rules: s.rules, now: now, calendar: cal).get()
        _ = s.toLookFor(atMost: 3, using: &r)
        return (s, found)
    }
    /// Something found, asked about and answered.
    static func fill(_ s: inout Stall) -> Note? {
        var r = SplitMix(1); let (t, found) = telling(); s.help = t.help
        s.remember(found, calendar: cal, using: &r)
        guard let note = s.nextNote(now: at(9), calendar: cal) else { return nil }
        s.help!.asked = .init(at: at(9), note: note, seen: Set(note.places), advice: Advice(order: [2, 1], because: [.far])); return note
    }
    @Test func noNameNoWordsAndNoNumbers() throws {
        var (s, found) = Self.telling(), r = SplitMix(9)
        let note = try #require(s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r)), sent = bytes(note), lower = sent.lowercased()
        for word in ["zebulon", "quince", "lane", "mum", "lasagna", "heron", "lucky", "fold", "wilhelmina", "flug", "horn", "duet", "quagmire", "nail", "biting", "example", "http", "2026", "4321"] { #expect(!lower.contains(word), "\(word) got out") }
        #expect(sent.replacing(#""v":1"#, with: "").allSatisfy { !$0.isNumber }, "a number got out: \(sent)")
        // Every word in it is one of the agreed ones, or the name of a field.
        let f = NoteFile.shared, agreed = Set(f.kinds + f.parts + f.days + f.skies + f.far + f.ways + f.known + f.company + f.instead), fields: Set = ["v", "do", "choose", "note", "places", "day", "part", "sky", "instead", "out", "not", "suits", "doesnt", "lately", "kind", "far", "known", "company", "way"]
        for word in sent.split(separator: "\"").enumerated().filter({ !$0.offset.isMultiple(of: 2) }).map({ String($0.element) }) { #expect(agreed.contains(word) || fields.contains(word), "\(word) isn't on the list") }
        #expect(note.about.instead == .somethingElse, "a habit in their own words is only something else")
        #expect(note.about.out.contains(.dumplings) && note.about.out.contains(.climbing) && note.about.lately == [.somewhere])
    }
    @Test func theSamePlacesAreSaidOnceAndShuffled() throws {
        let (s, found) = Self.telling()
        var orders: Set<[Note.Place]> = [], same: Set<Set<Note.Place>> = []
        for seed in 0..<40 {
            var s = s, r = SplitMix(UInt64(seed)); let note = try #require(s.askForHelp(.success(found.shuffled(using: &r)), now: at(9), calendar: cal, using: &r))
            #expect(Set(note.places).count == note.places.count && note.places.count == Note.most.places)
            orders.insert(note.places); same.insert(Set(note.places))
        }
        #expect(same.count == 1, "which places go doesn't depend on luck"); #expect(orders.count > 35, "but the order they're in does")
    }
    /// The next ask of the same phone, about the same places, is in another order too, so the two can't be matched by it.
    @Test func theOrderIsThrownAgainForEachAsk() throws {
        var (s, found) = Self.telling(), r = SplitMix(9), orders: Set<[Note.Place]> = []
        for day in 12...21 {
            s.look(now: at(9, 0, day: day), calendar: cal)
            let later = found.map { o in var o = o; o.leave = cal.date(byAdding: .day, value: day - 12, to: o.leave)!; return o }
            orders.insert(try #require(s.askForHelp(.success(later), now: at(9, 0, day: day), calendar: cal, using: &r)).places)
        }
        #expect(orders.count == 10)
    }
    @Test func theOnesThePhoneLikesBestGo() throws {
        var (s, found) = Self.telling(), r = SplitMix(9)
        s.getHelp(true); s.remember(found, calendar: cal, using: &r)
        let sent = Set(try #require(s.nextNote(now: at(9), calendar: cal)).places), all = Planner.fresh(s.help!.seen, last: s.wants[0].id)
        func liked(_ p: Help.Seen) -> Double { s.taste.likes(p.place, for: p.wantID) }
        #expect(all.count > Note.most.places)
        let least = Dictionary(grouping: all.filter { sent.contains($0.place) }, by: \.place).values.map { $0.map(liked).max()! }.min()!
        #expect(least >= all.filter { !sent.contains($0.place) }.map(liked).max()!)
    }

    // MARK: Shown before it's sent, and the switch

    @Test func whatsShownIsWhatsSent() throws {
        for seed in 0..<20 {
            var (s, found) = Self.telling(), r = SplitMix(UInt64(seed))
            s.remember(found, calendar: cal, using: &r)
            let shown = try #require(s.nextNote(now: at(9), calendar: cal))
            #expect(s.nextNote(now: at(9), calendar: cal) == shown, "looking again doesn't change it")
            s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s))   // Quit, and come back.
            let sent = try #require(s.askForHelp(.success(found.shuffled(using: &r)), now: at(9), calendar: cal, using: &r))
            #expect(bytes(sent) == bytes(shown))
        }
    }
    /// Once a sign is up, the next look leaves that out, or keeps a promise. The page already says so.
    @Test func whatsShownIsWhatsSentWhileASignIsUp() throws {
        for (seed, why) in [nil, .tooFar, .badTime, .notInTheMood].flatMap({ why in (0..<12).map { ($0, why as Taste.Reason?) } }) {
            var (s, found) = Self.telling(), r = SplitMix(UInt64(seed)); s.getHelp(false)
            #expect(s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r) == nil); s.found(.success(found), now: at(9), calendar: cal, using: &r)
            let up = try #require(s.current?.want.id); if seed % 3 > 0 { s.no(why, now: at(9), calendar: cal) }
            let shown = try #require(s.nextNote(now: at(9), calendar: cal)); s.getHelp(true)
            s.look(now: at(9), calendar: cal)
            var describer = Describer(been: s.been, isWhole: true, cal)
            let sent = try #require(s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r)), may = Planner.fresh(s.mayGoUp(found, cal).options, last: s.mayGoUp(found, cal).last)
            #expect(bytes(sent) == bytes(shown), "after \(why.map { "\($0)" } ?? "nothing")")
            let could = may.map { describer.place($0) }; #expect(!may.contains { $0.want.id == up } && sent.places.allSatisfy(could.contains), "and all of it could go up")
        }
    }
    /// Whoever hasn't said yes reads all of what would go if they did, and turning it on changes no letter of it. For a while the page left out until when a place is open and whether that's sure, and both went right after the yes.
    /// Whoever said yes when a note had less in it reads the shorter one, because that's the one that goes, and the longer one as soon as they've said yes to that.
    @Test(arguments: [nil, false, true] as [Bool?]) func whatTheyReadBeforeAYesIsWhatGoesAfterIt(_ answer: Bool?) throws {
        var (s, found) = Self.telling(), r = SplitMix(3); s.getsHelp = answer; s.remember(found, calendar: cal, using: &r)
        func says(_ note: Note) -> Bool { note.places.contains { $0.spot != nil } && note.places.contains { $0.sure != nil } }
        let read = try #require(s.nextNote(now: at(9), calendar: cal)); #expect(says(read) == (answer != true), "\(bytes(read))")
        let before = s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r); #expect(before == (answer == true ? read : nil), "nothing goes that they haven't said yes to")
        s.getHelp(true); let shown = try #require(s.nextNote(now: at(9), calendar: cal)); #expect(says(shown) && (answer == true || shown == read), "\(bytes(shown))")
        let sent = try #require(s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r)); #expect(bytes(sent) == bytes(shown))
    }
    /// A place on each line, for reading. Together it's still the message.
    @Test func theLinesAreTheMessage() throws {
        let (s, found) = Self.telling(); var t = s, r = SplitMix(1); let note = try #require(t.askForHelp(.success(found), now: at(9), calendar: cal, using: &r))
        #expect(note.lines.joined() == bytes(note) && note.json == bytes(note) && note.lines.count == note.places.count)
    }
    /// Not answered yet is as good as a no: whichever way they look, nothing is asked until it's a yes.
    @Test(arguments: [nil, false] as [Bool?]) func nothingIsEverAskedWithoutAYes(_ answer: Bool?) throws {
        #expect(Stall(now: at(9), secret: 1).getsHelp == nil, "nobody has answered for them")
        var (s, found) = Self.telling(), r = SplitMix(9); s.getsHelp = answer
        for day in 12...40 { for ask in [nil, Ask.minutes(25, .soon), .want(dumplings)] {
            let now = cal.date(byAdding: .day, value: day - 12, to: at(9))!
            s.look(for: ask, now: now, calendar: cal)
            #expect(s.askForHelp(.success(found), now: now, calendar: cal, using: &r) == nil)
        } }
        s.look(now: at(9), calendar: cal)
        #expect(s.help?.asked == nil && s.nextNote(now: at(9), calendar: cal) != nil, "it can still be read, to decide")
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(s.getsHelp == answer, "an answer is kept, and so is none")
        s.forgetEverything(); #expect(s.getsHelp == answer, "forgetting everything doesn't answer it"); #expect(s.help == nil)
        s.getsHelp = true; s.look(now: at(9), calendar: cal); #expect(s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r) != nil, "and a yes does it")
    }
    /// Whoever was past setup before anybody asked gets the sentence on the start board, once. An answer ends that, and so does going on without one, which is no yes. A no is never brought up again.
    @Test func whoeverNeverSaidIsAskedOnce() throws {
        func kept(_ s: Stall) throws -> Stall { try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) }
        var s = Stall(now: at(9), secret: 1); s.meet(); #expect(!s.mayBeAskedOnce, "setup asks on its last board"); s.welcome(); #expect(s.mayBeAskedOnce && !s.mayRead)
        for yes in [true, false] { var said = s; said.getHelp(yes); said = try kept(said); #expect(!said.mayBeAskedOnce && said.getsHelp == yes) }
        var before = s; before.getsHelp = true; #expect(!before.mayBeAskedOnce, "a yes to less was an answer too")
        s.passHelp(); s = try kept(s); #expect(!s.mayBeAskedOnce && s.isUnasked && !s.mayRead); s.forgetEverything(); #expect(!s.mayBeAskedOnce && s.isUnasked)
    }
    @Test func theSameListIsAskedAboutOnceADay() throws {
        var (s, found) = Self.telling(), r = SplitMix(9)
        let food = found.filter { $0.want.kind == .food }, first = try #require(s.askForHelp(.success(food), now: at(9), calendar: cal, using: &r))
        #expect(s.askForHelp(.success(food), now: at(9, 5), calendar: cal, using: &r) == nil, "not even when nobody answered")
        s.hear(Advice(order: [2]), to: first)
        #expect(s.askForHelp(.success(Array(food.dropLast(3))), now: at(9, 6), calendar: cal, using: &r) == nil && s.help?.asked?.order == [first.places[1]], "what it said still counts")
        #expect(s.askForHelp(.success(found), now: at(9, 7), calendar: cal, using: &r) != nil, "but new places are a new question")
        s.look(now: at(9, 0, day: 13), calendar: cal)
        #expect(s.askForHelp(.success(found), now: at(9, 0, day: 13), calendar: cal, using: &r) != nil)
    }
    @Test func nothingToChooseFromIsNotAQuestion() {
        var (s, found) = Self.telling(), r = SplitMix(9)
        let one = [found[0]]
        #expect(s.askForHelp(.success(one), now: at(9), calendar: cal, using: &r) == nil)
        #expect(s.askForHelp(.failure(.init(why: .nearby)), now: at(9), calendar: cal, using: &r) == nil)
        _ = s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r)
        for o in found { s.avoid(o.spot.key, true) }
        #expect(s.askForHelp(.success(found), now: at(9, 0, day: 13), calendar: cal, using: &r) == nil, "nor is a list with nothing left on it")
        #expect(s.nextNote(now: at(9, 0, day: 13), calendar: cal) == nil)
    }

    // MARK: What it says

    @Test func strongBeliefsAreInItAndWeakOnesArent() throws {
        var s = Stall(now: at(9, 0, day: 1), secret: secret), r = SplitMix(1)
        s.answerJoys(now: at(9, 0, day: 1)); s.getsHelp = true
        let books = want("bookshops", .place), shops = want("shops", .place)
        for w in [dumplings, books, shops] { s.add(w) }
        func sign(_ w: Want, _ day: Int, _ h: Int, _ minutes: Int, _ yes: Bool, _ why: Taste.Reason? = nil) {
            s.look(now: at(8, 0, day: day), calendar: cal); s.putUp(Outing(want: w, spot: spot("Lucky Fold", minutes), leave: at(h, 0, day: day), hour: clear().hours[12]), now: at(8, 0, day: day))
            if yes { s.yes(now: at(8, 0, day: day), calendar: cal); s.changeOfPlan(now: at(8, 1, day: day)) } else { s.no(why, now: at(8, 0, day: day), calendar: cal) }
        }
        let found = [dumplings, books, shops].flatMap { w in [Outing(want: w, spot: spot("Corner Market", 8), leave: at(12, 0, day: 20), hour: clear().hours[12]), Outing(want: w, spot: spot("Corner Market", 8), leave: at(15, 0, day: 20), hour: clear().hours[12])] }
        func about(_ day: Int) throws -> Note.About { var c = s; c.look(now: at(9, 0, day: day), calendar: cal); return try #require(c.askForHelp(.success(found), now: at(9, 0, day: day), calendar: cal, using: &r)).about }
        #expect(try about(20).suits.isEmpty && about(20).doesnt.isEmpty && about(20).not.isEmpty)
        for day in 2...5 { sign(shops, day, 12, 14, false, .notInTheMood); sign(dumplings, day, 12, 23, false, .tooFar) }
        for day in 6...15 { sign(dumplings, day, 12, 14, true) }
        let told = try about(20)
        #expect(told.not == [.shop] && Set(told.out) == [.dumplings, .bookshop], "\(told)")
        #expect(told.suits.contains(.midday) && told.doesnt == [.long])
        // The same bar as the page that says what the phone thinks.
        let said = Set(s.taste.opinions(wants: s.wants).map(\.id).filter { !$0.hasPrefix("want/") }.map { String($0.split(separator: "/")[1]) })
        #expect(Set((told.suits + told.doesnt).map(\.rawValue)) == said)
    }
    /// The words are in the order everybody's are, so the order says nothing more about one person than the words do.
    @Test func theOrderOfTheWordsSaysNothing() throws {
        var (s, found) = Self.telling(), r = SplitMix(2)
        let about = try #require(s.askForHelp(.success(found), now: at(9), calendar: cal, using: &r)).about
        func listed<W: CaseIterable & Equatable>(_ words: [W]) -> Bool { W.allCases.filter(words.contains) == words }
        #expect(listed(about.out) && listed(about.not) && listed(about.suits) && listed(about.doesnt))
    }
    @Test func theDayAndTheSky() throws {
        func note(_ day: Int, _ change: @escaping (inout Sky.Hour) -> Void) throws -> Note.About {
            var (s, found) = Self.telling(), r = SplitMix(2); s.look(now: at(9, 0, day: day), calendar: cal)
            found = found.map { o in var o = o; o.leave = cal.date(byAdding: .day, value: day - 12, to: o.leave)!; change(&o.hour!); return o }
            return try #require(s.askForHelp(.success(found), now: at(9, 0, day: day), calendar: cal, using: &r)).about
        }
        #expect(try note(12) { _ in }.day == .weekday && note(16) { _ in }.day == .weekend && note(12) { _ in }.part == .morning)
        #expect(try note(12) { _ in }.sky == .dry && note(12) { $0.rainPct = 40 }.sky == .damp && note(12) { $0.tempF = 90 }.sky == .hot && note(12) { $0.tempF = 38 }.sky == .cold)
    }
}
