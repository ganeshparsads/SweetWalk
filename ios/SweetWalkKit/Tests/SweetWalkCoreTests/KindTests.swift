import Foundation
import Testing
@testable import SweetWalkCore

/// `shared/note.json`, which the runner and Cloudflare are tested against too.
struct NoteFile: Decodable {
    struct Most: Decodable { var out, not, suits, doesnt, lately, places, because: Int }
    var kinds, parts, days, skies, far, ways, known, company, instead, because: [String], most: Most
    static let shared = try! JSONDecoder().decode(NoteFile.self, from: Data(contentsOf: repo.appending(path: "shared/note.json")))
}

struct KindTests {
    @Test func theWordsAreTheOnesEverybodyAgreedOn() {
        let file = NoteFile.shared
        #expect(Kind.allCases.map(\.rawValue) == file.kinds)
        #expect(Note.Part.allCases.map(\.rawValue) == file.parts && Note.Day.allCases.map(\.rawValue) == file.days && Note.Air.allCases.map(\.rawValue) == file.skies)
        #expect(Note.Far.allCases.map(\.rawValue) == file.far && Note.Way.allCases.map(\.rawValue) == file.ways && Note.Known.allCases.map(\.rawValue) == file.known && Note.Company.allCases.map(\.rawValue) == file.company)
        #expect(Note.Instead.allCases.map(\.rawValue) == file.instead && Advice.Because.allCases.map(\.rawValue) == file.because)
        #expect(Set(Note.Trait.allCases.map(\.rawValue)) == Set(file.parts + file.far + file.known + file.company + file.ways))
        let ours: [Int] = [Note.most.out, Note.most.not, Note.most.suits, Note.most.doesnt, Note.most.lately, Note.most.places, Note.most.because]
        #expect(ours == [file.most.out, file.most.not, file.most.suits, file.most.doesnt, file.most.lately, file.most.places, file.most.because] as [Int])
        #expect(Set(Swap.habits + ["something else"]) == Set(file.instead), "every habit there's a button for has a word of its own")
    }

    @Test(arguments: [
        ("dumplings", .food, .dumplings), ("Good bread", .food, .bakery), ("lemons", .food, .groceries), ("a hot dog", .food, .burgers), ("Ice Cream", .food, .iceCream), ("phở", .food, .noodles), ("tacos", .food, .tacos), ("sandwiches", .food, .sandwiches),
        ("the pond", .place, .water), ("a dog park", .place, .dogPark), ("the movies", .place, .movies), ("live music", .place, .liveMusic), ("bookstores", .place, .bookshop), ("a gallery", .place, .art), ("climbing", .place, .climbing), ("the farmers' market", .food, .farmersMarket),
        ("Maya", .person, .seeingSomeone), ("Baker", .person, .seeingSomeone),
    ] as [(String, Want.Kind, Kind)]) func whatSomebodyTypesHasAKind(_ words: String, _ kind: Want.Kind, _ expected: Kind) { #expect(Kind.of(want(words, kind)) == expected) }

    /// What isn't on our own list says nothing about itself, however it's written.
    @Test(arguments: ["Zebulon", "17 Quince Lane", "Mum's lasagna", "zzz 555-0100", "sam@home.example", "Dr. Okonkwo", "Зебулон", "日本"]) func anythingElseIsJustSomething(_ words: String) {
        #expect(Kind.of(want(words, .food)) == .somethingToEat && Kind.of(want(words, .place)) == .somewhere && Kind.of(want(words, .person)) == .seeingSomeone && Kind.of(Joy(words, [])!) == .somewhere)
    }
    @Test func whatAJoyOpensIntoHasAKind() {
        for joy in Joy.ready { for kind in joy.kinds { #expect(Kind.of(Want(kind.words, .place, joy: UUID(), search: kind.search)!) != .seeingSomeone) } }
        let vague = Joy.ready.flatMap(\.kinds).filter { Kind.of(Want($0.words, .place, joy: UUID(), search: $0.search)!) == .somewhere }
        #expect(vague.map(\.search) == ["spa"], "any other would tell whoever helps nothing: \(vague.map(\.words))")
    }

    // MARK: Hours

    private func options(_ wants: [Want], now: Date, month: Int = 5, change: (inout Rules) -> Void = { _ in }) -> [Outing] {
        var rules = Rules(); change(&rules)
        let spots = Dictionary(uniqueKeysWithValues: wants.map { ($0.id, [spot("Lucky Fold", 8), spot("Heron Park", 19)]) })
        return (try? Planner.options(wants: wants, spots: spots, sky: clear(from: at(0, 0, month: month), hours: 72), busy: [], latitude: 40.7, longitude: -74, rules: rules, now: now, calendar: cal).get()) ?? []
    }
    private func hour(_ o: Outing) -> Double { let c = cal.dateComponents([.hour, .minute], from: o.arrive); return Double(c.hour!) + Double(c.minute!) / 60 }

    /// A comic shop nobody knew the hours of was up for ten, and it opens at eleven. Most do. The numbers are counted, and `Kind.swift` says among what.
    @Test func whereNobodyKnowsTheHoursItGoesByWhenMostAreOpen() {
        // The 11th of May 2026 is a Monday.
        func isFine(_ kind: Kind, _ hour: Int, _ minute: Int = 0, on day: Int) -> Bool { kind.makesSense(at(hour, minute, day: day, month: 5), cal, light: nil) }
        let monday = 11, saturday = 16, sunday = 17
        for kind in [Kind.bookshop, .shop, .recordShop, .chocolate, .pottery] {
            #expect(!isFine(kind, 10, on: monday) && isFine(kind, 11, on: monday) && isFine(kind, 11, on: saturday) && !isFine(kind, 11, on: sunday) && isFine(kind, 12, on: sunday), "\(kind)")
            #expect(isFine(kind, 16, 40, on: monday) && !isFine(kind, 17, on: monday), "\(kind) closes")
        }
        for (kind, day, first, last) in [(Kind.library, monday, 10, 17), (.library, sunday, 13, 17), (.museum, saturday, 10, 16), (.museum, sunday, 12, 16), (.art, monday, 12, 16), (.coffee, monday, 9, 15), (.coffee, sunday, 10, 15), (.bakery, monday, 8, 14), (.bakery, saturday, 9, 14), (.tea, monday, 12, 17), (.sandwiches, monday, 11, 16),
            (.pizza, saturday, 11, 21), (.pizza, sunday, 12, 20), (.tacos, monday, 11, 21), (.burgers, sunday, 11, 20), (.iceCream, monday, 14, 21), (.iceCream, saturday, 13, 21), (.iceCream, sunday, 13, 20), (.groceries, monday, 9, 19), (.noodles, saturday, 12, 20), (.sushi, sunday, 16, 21)] {
            #expect(!isFine(kind, first - 1, 45, on: day) && isFine(kind, first, on: day) && isFine(kind, last - 1, 40, on: day) && !isFine(kind, last - 1, 45, on: day), "\(kind) from \(first) to \(last)")
        }
    }
    /// Many who cook close after lunch. In between it's early for dinner, and only after dinner it's late.
    @Test func betweenLunchAndDinnerItIsEarly() {
        func says(_ hour: Int) -> Miss.Hurdle? { Kind.sushi.wrongHour(at(hour, 0, day: 11, month: 5), cal, light: nil) }
        #expect(says(11) == .tooEarly(at(12, 0, day: 11, month: 5)) && says(12) == nil && says(15) == .tooEarly(at(17, 0, day: 11, month: 5)) && says(18) == nil && says(21) == .tooLate(at(21, 0, day: 11, month: 5)))
        #expect(!Kind.somethingToEat.makesSense(at(9, 0, day: 11, month: 5), cal, light: nil), "in the morning one in four that has food is open")
        for kind in Kind.allCases { for day in Kind.Day.allCases { for some in kind.hours(on: day) ?? [] { #expect(some.upperBound - some.lowerBound >= 2, "\(kind) on a \(day)") } } }
    }
    /// What a friend saw on a sign: live music, at nine in the morning.
    @Test func neverLiveMusicInTheMorning() {
        for h in 0..<24 {
            let found = options([want("live music", .place)], now: at(h))
            #expect(!found.isEmpty && found.allSatisfy { hour($0) >= 16 }, "at \(h) o'clock")
        }
    }
    @Test func nothingAtAnHourThatMakesNoSense() {
        let words = ["dumplings", "good bread", "coffee", "breakfast", "ice cream", "lemons"].map { want($0) } + ["live music", "the movies", "a museum", "the pond", "a dog park", "climbing", "a library", "theater", "tennis", "a flea market"].map { want($0, .place) }
        for month in [1, 5, 12] { for h in [0, 7, 11, 15, 19, 22] { for dark in [false, true] {
            for o in options(words, now: at(h, 0, month: month), month: month, change: { $0.afterDark = dark; $0.earliestHour = 6; $0.latestHour = 23 }) {
                let light = Daylight.on(o.leave, latitude: 40.7, longitude: -74, calendar: cal)
                #expect(o.kind.makesSense(o.arrive, cal, light: light), "\(o.want.words) at \(hour(o)) in month \(month)")
                if o.kind.needsLight { #expect(o.arrive >= light!.start && o.arrive + Outing.stay <= light!.end) }
            }
        } } }
    }
    /// Maya is met at a park, and a park needs light for the two of them as well. A friend without a name is met at a café, and that has lamps.
    @Test func aParkForSomebodyNeedsLightToo() throws {
        let maya = want("Maya", .person); #expect(maya.needsLight && !maya.hasDoor && !Stall.anyFriend.needsLight && Stall.anyFriend.hasDoor && want("the pond", .place).needsLight && !want("live music", .place).needsLight)
        for month in [1, 5, 12] {
            var found = 0
            for h in [0, 7, 11, 15, 19, 22] { for o in options([maya], now: at(h, 0, month: month), month: month, change: { $0.afterDark = true; $0.earliestHour = 6; $0.latestHour = 23 }) {
                let light = try #require(Daylight.on(o.leave, latitude: 40.7, longitude: -74, calendar: cal)); found += 1
                #expect(o.arrive >= light.start && o.arrive + Outing.stay <= light.end, "at \(hour(o)) in month \(month)")
            } }
            #expect(found > 20, "\(found) in month \(month)")
        }
    }
    /// A walk can start in the dark as well as end in it. The board says so, and by bike either one takes lights.
    @Test func whatStartsBeforeSunriseSaysSo() throws {
        let words = Words(calendar: cal, locale: Locale(identifier: "en_US")); var starts = 0, ends = 0
        for month in [1, 5, 12] { for o in options([want("yoga", .place)], now: at(5, 0, month: month), month: month, change: { $0.afterDark = true; $0.earliestHour = 6; $0.latestHour = 23 }) {
            let light = try #require(Daylight.on(o.leave, latitude: 40.7, longitude: -74, calendar: cal)), isEarly = o.leave < light.start, isLate = o.home > light.end; starts += isEarly ? 1 : 0; ends += isLate ? 1 : 0
            #expect((o.isBeforeSunrise == true) == isEarly && (o.dark == true) == isLate, "\(o.leave) to \(o.home)")
            var ride = o; ride.spot.way = .bike; let facts = words.facts(o, now: at(5, 0, month: month)), byBike = words.facts(ride, now: at(5, 0, month: month))
            #expect(facts.contains { $0.hasSuffix("It's dark when you leave.") } == isEarly && facts.contains { $0.hasSuffix(", after dark.") } == isLate, "\(facts)"); #expect(byBike.contains("Bring your bike lights.") == (isEarly || isLate), "\(byBike)")
            #expect(words.inTheDark(o) == (isLate ? "It'll be dark on the way back, so bring a light." : isEarly ? "It's dark when you leave, so bring a light." : nil))
            #expect(o.moved(to: at(12, 0, month: month), cal).isBeforeSunrise == nil && o.moved(to: at(5, 30, month: month), cal).isBeforeSunrise == true)
        } }
        #expect(starts > 0 && ends > 0, "\(starts) start in the dark, and \(ends) end in it")
    }
    /// In December it's dark before the band starts. Saying so is better than sending them in the morning, and the board has a button for it.
    @Test func whenNoHourMakesSenseItSaysThereIsNoTime() {
        let music = want("live music", .place)
        let result = Planner.options(wants: [music], spots: [music.id: [spot()]], sky: clear(from: at(0, 0, month: 12), hours: 72), busy: [], latitude: 40.7, longitude: -74, rules: Rules(), now: at(9, 0, month: 12), calendar: cal)
        #expect(result == .failure(.init(why: .time)))
        #expect(!options([music], now: at(9, 0, month: 12), month: 12) { $0.afterDark = true }.isEmpty)
    }
    /// Someone who names one place knows when it's open.
    @Test func aPlaceTheyNamedKeepsItsHours() {
        let cafe = want("the Small Hours jazz bar", .place)
        #expect(cafe.isOnePlace && !want("live music", .place).isOnePlace && !want("dumplings").isOnePlace)
        let music = options([cafe], now: at(9, 0, month: 12), month: 12)
        #expect(!music.isEmpty, "it's all the day has for it")
        let summer = options([cafe], now: at(9))
        #expect(Kind.of(cafe) == .liveMusic && !summer.isEmpty && summer.allSatisfy { hour($0) >= 16 }, "but the usual hours come first when there are any")
    }
}
