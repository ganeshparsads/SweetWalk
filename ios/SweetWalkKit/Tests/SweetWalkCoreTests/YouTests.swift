import Foundation
import Testing
@testable import SweetWalkCore

/// What's on their page and behind it.
struct GoalTileTests {
    @Test func everyGoalIsASignOfItsOwn() {
        for goal in Goal.allCases { #expect((1...2).contains(goal.sign.count) && goal.sign.allSatisfy { $0 == $0.uppercased() && $0.count <= 11 }, "\(goal)") }
        #expect(Goal.allCases.count.isMultiple(of: 2) && Goal.allCases.allSatisfy { $0.sign.count == 2 }, "two to a row, and all as tall")
        #expect(Goal.allCases.map(\.paint) == Paint.goalRows.flatMap { [$0, $0] } && Goal.allCases.allSatisfy { $0.paint.contrast >= 4.5 && $0.paint.ground != Paint.page.ground }, "a shade to a row, and none is the page's")
        Tongue.$pretend.withValue(.spanish) { for goal in Goal.allCases { #expect(goal.sign.count == 2 && goal.sign.allSatisfy { $0 == $0.uppercased() }, "\(goal)") } }
    }
}

/// Every row on their page says what's set behind it.
struct RowTests {
    private let w = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    @Test func whatSuitsThem() {
        var rules = Rules(); rules.pay = .either; rules.longestWalk = 25; #expect(w.suits(rules) == "Any, up to 25 minutes")
        rules.pay = .bike; rules.longestWalk = 40; #expect(w.suits(rules) == "Bike, up to 40 minutes")
    }
    /// The words over the minutes and the number under them are one sentence, and it goes by how they get there.
    @Test func theMinutesEndASentence() {
        #expect(Pay.allCases.map(\.goesFor) == ["Walk for up to", "Run for up to", "Bike for up to", "Go for up to"])
        #expect(Tongue.$pretend.withValue(.spanish) { Pay.allCases.map(\.goesFor) } == ["Caminar hasta", "Correr hasta", "Ir en bici hasta", "Salir hasta"])
    }
    /// Whoever runs or bikes doesn't read about walks on the pages that setup began with. Whoever goes either way walks too.
    @Test func setupsOwnWordsFitHowTheyGo() {
        let said = Pay.allCases.map { [$0.kind.name, $0.insteadOfWhat, w.instead([], paying: $0)] }, walk = ["My kind of walk", "What could a walk take the place of?", "Let a walk take the place of a habit"]
        #expect(said == [walk, ["My kind of run", "What could a run take the place of?", "Let a run take the place of a habit"], ["My kind of biking", "What could biking take the place of?", "Let biking take the place of a habit"], walk])
        for tongue in Tongue.allCases { Tongue.$pretend.withValue(tongue) { for pay in Pay.allCases {
            #expect(pay.kind.sign.joined(separator: " ").lowercased() == pay.kind.name.lowercased(), "the letters say what it's called")
            if [.run, .bike].contains(pay) { for words in [pay.kind.name, pay.insteadOfWhat, w.instead([], paying: pay)] { #expect(!["walk", "paseo", "caminar"].contains { words.lowercased().contains($0) }, "\(words)") } }
        } } }
    }
    @Test func theFirstFewThingsOnTheirList() {
        var s = blank(); #expect(w.list(s) == "Say what you'd go out for")
        s.add(dumplings); #expect(w.list(s) == "Dumplings")
        s.add(want("Maya", .person)); let kinds = Joy.ready[2].kinds; s.enjoy(Joy("Live music", kinds)!, kinds); #expect(w.list(s) == "Dumplings, Maya, live music", "somebody's name keeps its capital")
        s.add(bread); #expect(w.list(s) == "Dumplings, Maya, live music and more", "it's a line, so not all of them, and nobody counts")
    }
    @Test func whatAWalkTakesThePlaceOfAndWhen() {
        #expect(w.instead([]) == "Let a walk take the place of a habit")
        let whens = [(9, "in the morning"), (12, "around lunchtime"), (15, "in the afternoon"), (18, "around dinner time"), (20, "in the evening"), (23, "in the evening"), (0, "in the morning")]
        for (hour, when) in whens { #expect(w.instead([Swap("ordering in", around: hour)]) == "Ordering in, \(when)") }
        #expect(w.instead([Swap("ordering in"), Swap("TV"), Swap("biting my nails")]) == "Ordering in, TV, biting my nails")
    }
    @Test func whereTheyHaveBeen() {
        var s = blank(); func line() -> String { w.placesSoFar(s.places(calendar: cal).count) }
        #expect(line() == "Nowhere yet"); goOut(&s, on: 12); #expect(line() == "1 so far")
        goOut(&s, "a book", to: "Second Chapter", Dot(40.72, -74), on: 13); #expect(line() == "2 so far")
        #expect(w.met(s.places(calendar: cal)[0]) == "Met once. The last time was for a book.")
        for day in 14...16 { goOut(&s, on: day) }; #expect(line() == "2 so far")
        #expect(w.met(s.places(calendar: cal)[0]) == "A regular, 4 times so far. The last time was for dumplings.")
    }
    /// The tile says how many are close only once the phone has said where it is.
    @Test func whereTheyWantToGo() {
        var s = blank(); let here = Dot(40.71, -74); #expect(w.wantToGo(s, near: here) == "Add a place")
        s.putBack(SavedPlace("Close by", latitude: 40.712, longitude: -74, added: at(9))!, at: 0); #expect(w.wantToGo(s, near: nil) == "1 saved" && w.wantToGo(s, near: here) == "1 saved, 1 close by")
        s.putBack(SavedPlace("Far away", latitude: 40.9, longitude: -74, added: at(9))!, at: 1); #expect(w.wantToGo(s, near: here) == "2 saved, 1 close by" && w.wantToGo(s, near: Dot(41.5, -74)) == "2 saved, none close by")
    }
    /// The week says how long it has gone on, and nothing before the first day. A goal goes on counting past what they aimed for.
    @Test func howLongAndHowFar() {
        var s = blank(); func long(_ day: Int) -> String? { w.inARow(s.streak(now: at(20, 0, day: day), calendar: cal)) }
        #expect(long(12) == nil); goOut(&s, on: 12); #expect(long(12) == "Day one"); goOut(&s, on: 13); #expect(long(13) == "2 days in a row")
        #expect(w.done(2, of: 5, for: .outFiveDays) == "2 of 5 days this week" && w.done(70, of: 90, for: .minutesOut) == "70 of 90 minutes this week" && w.done(1, of: 2, for: .orderLess) == "1 of 2 walks this week" && w.done(5, of: 5, for: .outFiveDays) == "Done this week" && w.done(1, of: 1, for: .somewhereNew) == "Done this week")
    }
    /// The line through the week ties the days of the streak together. A pass and the weather keep it going, a missed day ends it, and today is only on it once they've been out.
    @Test func theLineTiesTheDaysOfTheStreak() {
        func run(_ outs: [Int], stayed: [Int] = [], now: Int) -> [Int]? {
            func key(_ day: Int) -> String { Stall.key(at(12, 0, day: day), cal) }
            let streak = Streak(outs: Set(outs.map(key)), stayedIn: Set(stayed.map(key)), first: (outs + stayed).min().map { at(12, 0, day: $0) }, now: at(20, 0, day: now), calendar: cal)
            return streak.run(in: Week.days(of: at(20, 0, day: now), calendar: cal), cal).map { [$0.days.lowerBound, $0.days.upperBound, $0.isOlder ? 1 : 0] }
        }
        // The 11th of May 2026 is a Monday.
        #expect(run([], now: 13) == nil); #expect(run([11], now: 11) == [0, 0, 0]); #expect(run([11, 12, 13], now: 13) == [0, 2, 0] && run([11, 12, 13], now: 14) == [0, 2, 0], "today isn't over")
        #expect(run([9, 10, 11, 12], now: 12) == [0, 1, 1], "it comes in from the week before"); #expect(run([9, 10], now: 11) == nil, "nothing to tie yet, on a Monday")
        #expect(run([11, 13], now: 13) == [0, 2, 0], "a pass covered one"); #expect(run([11, 14], stayed: [12, 13], now: 14) == [0, 3, 0], "and the weather two")
        #expect(run([11, 14, 15], now: 15) == [3, 4, 0], "one pass isn't enough for two days, so it's a new one")
    }
    /// What they call themselves is tidied, kept short, and gone when there's nothing left of it.
    @Test func whatTheyAreCalled() {
        var s = blank(); s.call(me: "  Sam \n Rivera "); #expect(s.myName == "Sam Rivera"); s.call(me: String(repeating: "a", count: 50)); #expect(s.myName?.count == Stall.longestName); s.call(me: "  "); #expect(s.myName == nil)
    }
    @Test func whatTheirHelperMaySpend() {
        var rules = Rules(); rules.week = 2500; #expect(w.helps(rules) == "Orders ahead, up to $25 a week. It asks you before every order.")
        Tongue.$pretend.withValue(.spanish) { #expect(Words(calendar: cal, locale: Locale(identifier: "es_US")).helps(rules).hasSuffix("Te pregunta antes de cada pedido.")) }
        for off in [false, nil] { rules.ordersAhead = off; #expect(w.helps(rules) == "Looks places up. Ordering ahead is off.") }
    }
    @Test func inSpanishToo() {
        Tongue.$pretend.withValue(.spanish) {
            let w = Words(calendar: cal, locale: Locale(identifier: "es_US")); #expect(w.instead([Swap("ordering in", around: 12)]) == "Pedir a domicilio, al mediodía"); #expect(w.suits(Rules()).contains("hasta"))
        }
    }
    /// It was called a runner before, and what it was told then is still in the file.
    @Test func oldLinesSayWhoReadThemInTodaysWords() {
        func reader(_ to: String) -> String { ReceiptLine(at: at(9), to: to, sent: "x").to }
        #expect(reader("Your runner") == "Your helper" && reader("Adaption, through your runner") == "Adaption, through your helper" && reader("Apple Maps") == "Apple Maps" && reader("Tu ayudante") == "Tu ayudante")
    }
}

/// When a habit usually starts is theirs to say, and it stays said.
struct HourTests {
    @Test func anHourStaysWhereTheySetIt() {
        var s = offered(); s.trade([Swap("ordering in", around: 12), Swap("scrolling")], calendar: cal)
        s.trade(named: ["ordering in", "scrolling", "TV"], calendar: cal); #expect(s.habits == [Swap("ordering in", around: 12), Swap("scrolling", around: 20), Swap("TV", around: 20)])
        s.trade(named: ["TV", "Ordering in"], calendar: cal); #expect(s.habits.contains(Swap("ordering in", around: 12)) && s.habits.count == 2, "\(s.habits)")
        // The goal has an hour of its own, and it's not the one they said.
        s.aim(for: [.orderLess], calendar: cal); s.trade(named: ["ordering in"], calendar: cal); #expect(s.habits == [Swap("ordering in", around: 12)] && s.goals == [.orderLess])
    }
    @Test func aNewHourCountsForTheNextSuggestion() {
        var s = offered(); s.trade(named: ["staying at my desk", "TV"], calendar: cal); func start(_ part: String) -> Double { s.taste.belief("time/\(part)").mean }
        #expect(start("evening") > start("afternoon")); s.expect("TV", around: [Swap.Moment.afternoon.rawValue], calendar: cal)
        #expect(s.habits == [Swap("staying at my desk", around: 12), Swap("TV", around: 15)] && start("afternoon") > start("evening"))
    }
    @Test func everyReadyHabitStartsAtOneOfTheTimesTheyCanPick() {
        for habit in Swap.habits { let one = Swap(habit); #expect(one.moments.map(\.rawValue) == one.hours, "\(habit)") }
        #expect(Swap.Moment.allCases.map(\.rawValue) == Swap.Moment.allCases.map(\.rawValue).sorted() && Swap.Moment.allCases.filter { Swap("TV", around: $0.rawValue).isLate } == [.dinner, .evening])
    }
}

struct StickerTests {
    private func all(_ s: Stall, _ degrees: Degrees = .fahrenheit) -> [Sticker] { s.stickers(calendar: cal, degrees: degrees) }
    private func labels(_ s: Stall) -> [String] { all(s).map(\.label) }

    @Test func eachIsForSomethingThatHappened() {
        var s = blank(); #expect(labels(s).isEmpty)
        goOut(&s, on: 12); #expect(labels(s) == ["DAY ONE"])
        goOut(&s, on: 13, with: "Maya"); #expect(labels(s) == ["DAY ONE", "TWO FOR ONE"])
        goOut(&s, on: 14, with: "maya"); #expect(labels(s).count == 2, "one for each person, not for each time")
        goOut(&s, on: 18, hour: 8); #expect(labels(s).suffix(2) == ["FIRST PICK", "THE USUAL"])
        goOut(&s, on: 19, way: .bike, tempF: 31); #expect(labels(s).suffix(2) == ["BIKE RIDE", "COLD SNAP"])
        goOut(&s, "a heron", to: "Heron Pond", Dot(40.72, -74), on: 20, hour: 19, tips: [heron]); #expect(labels(s).suffix(2) == ["GOLDEN", "GREAT BLUE HERON"], "sunset is about 8:10")
        goOut(&s, "a cannoli", to: "Crumb & Sons", Dot(39.95, -75.16), on: 21); #expect(labels(s).last == "IMPORTED")
        goOut(&s, "a cone", to: "Two Scoops", Dot(40.73, -74), on: 2, month: 6); #expect(labels(s).last == "SUMMER CROP")
        goOut(&s, "a book", to: "Second Chapter", Dot(40.74, -74), on: 3, month: 6); #expect(labels(s).last == "LOCAL", "five places")
    }
    @Test func onlyWhatTheySaidHappened() {
        var s = blank(); s.trade([Swap("ordering in", around: 12)], calendar: cal); goOut(&s, on: 12)
        #expect(labels(s) == ["DAY ONE", "FAIR TRADE"] && all(s)[1].story == "Dumplings, instead of ordering in.")
        var no = offered(); no.trade([Swap("ordering in", around: 12)], calendar: cal); no.yes(now: at(9), calendar: cal); no.setOff(now: at(12)); no.arrive(now: at(12, 14), calendar: cal)
        no.rate(true, now: at(12, 15), calendar: cal); no.tookItsPlace(false, now: at(12, 16)); #expect(labels(no) == ["DAY ONE"])
        var unseen = blank(); goOut(&unseen, on: 12, tips: [heron], sees: false); #expect(labels(unseen) == ["DAY ONE"], "it was there, and they didn't find it")
    }
    @Test func nobodyEverLosesOne() {
        var random = SplitMix(5)
        for _ in 0..<20 {
            var s = blank(), before: [String] = []
            for day in 0..<25 {
                let far = Int.random(in: 0..<9, using: &random) == 0, place = Int.random(in: 0..<7, using: &random)
                goOut(&s, ["soup", "a book", "bread"].randomElement(using: &random)!, to: "Place \(place)", Dot(far ? 39.9 : 40.7 + Double(place) / 100, -74), on: 12 + day % 19, month: 5 + day / 19 * 3, hour: [8, 12, 19].randomElement(using: &random)!, way: Bool.random(using: &random) ? .foot : .bike, with: [nil, "Sam", "Maya"].randomElement(using: &random)!, tempF: Double.random(in: 25...80, using: &random), tips: [heron])
                let now = all(s).map(\.id); #expect(Array(now.prefix(before.count)) == before && Set(now).count == now.count, "a new one comes last, and the others stay as they were"); before = now
            }
            #expect(before.count > 8)
        }
    }
    @Test func aLabelReadsLikeOne() {
        var s = blank(); goOut(&s, on: 9, month: 7, minutes: 18, tempF: 31); let label = all(s)[0]
        #expect(label.number(cal) == "0709" && label.minutes == 18 && label.walk == s.crate[0].id && label.story == "The first thing you went out for: dumplings.")
        #expect(all(s)[1].story == "31°, and you went for dumplings." && all(s, .celsius)[1].story == "-1°, and you went for dumplings.", "in the degrees they've picked")
        var two = blank(); goOut(&two, "Maya", on: 12, with: "Maya"); #expect(all(two).map(\.story) == ["The first thing you went out for: a walk with Maya.", "You and Maya, at Lucky Fold."])
    }
    @Test func theyAreTheSameOnesInSpanish() {
        var s = blank(); for day in 12...15 { goOut(&s, on: day, with: "Maya") }; let english = all(s)
        Tongue.$pretend.withValue(.spanish) { let spanish = all(s); #expect(spanish.map(\.id) == english.map(\.id) && spanish.map(\.label) == ["DÍA UNO", "DOS POR UNO", "LO DE SIEMPRE"]) }
    }
}
