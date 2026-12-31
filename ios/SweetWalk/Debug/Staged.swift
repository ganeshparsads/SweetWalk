#if DEBUG
import CryptoKit
import SweetWalkCore
import Foundation
import SwiftUI
import QuartzCore
import Synchronization

/// Made-up places and weather, for tests and screenshots. Never part of a release build.
/// Start the app with `-staged offer` (or any name in `scenes`), and `-speed 60` to pass a minute every second.
/// `-page you` (or any name in `pages`) opens a page over it, and `-way bike` (or `run`, or `foot`) is what somebody said to "Walking, running or biking?"
/// `-at 0.4` holds the board's own moment still that far through: a pick being painted on `out` and `instead`, the rays setting off on `ready`, a suggestion going up on `offer`, the rays on `going`, the word on `paid`, and what came true on `swapped`.
/// It's always 11:05 there. `-ago 7` makes it seven minutes before the real time instead, for the lock screen, which only knows the real time.
/// The places are invented. The streets between them are Portland's, from the middle of downtown. `-dark` turns the boards about places round, to see Apple's map on a dark one.
/// `-runner plain` sends a runner ahead to Lucky Fold, `-runner hostile` after somebody has got into its website, `-runner silent` doesn't answer.
/// It takes no order without a signed yes to exactly that. `dearer` has the price go up on the way, `unsure` loses the shop's answer, `sorry` and `overweek` get a no, `toolate` can't cancel, `gone` stops answering once they've left, and `old` doesn't know what a yes is,
/// It holds a table for whoever goes `-with Maya`. With `taken` the first time they pick is gone, `unsure` doesn't know if it's held, and `toolate` can't give it back. `late` has one for eleven at night, and `night` one evening to hold a spot at,
/// `square` is a shop that's paid on Square's page. `StandInPage` comes up in place of that, with a button for paying on it. `square-late` and so on is how that ends, by the names in `shared/runner.json`, and `square-open` can't tell while the page is still up. `square-theirs` is a real restaurant, where nobody ever hears whether it was paid.
/// and with `site`, `toast`, `resy` and `luma` all it found is a page where they can do it themselves. `StandInPage` comes up in place of that page. `-nosite` is a shop without a website, and
/// With `call` there's nothing to book on and a number to ask at, and with `text` they take texts there. `-nocalls` is a device that can do neither.
/// `-runner real` is the one this copy was given the address of, if it has one. Use them with `-want dumplings`.
/// The first two also have somebody who's good at choosing, and in these scenes they've been told yes. `-unasked` is before anybody said yes or no.
/// `-calendar closed` is somebody who hasn't let the app read theirs, and `-calendar open` somebody who has. It's one in memory, and `StandInEvent` comes up in place of Apple's sheet.
/// `-calendar unasked` is before anybody asked, with a yes to whatever iOS asks then, and `refuses` with a no. `only-calendar` and `only-notices` say yes to that one alone. On `refused` they've said that no already, and with `yes` it may do all it wants to: see when they're busy, tell them, and look while it's closed. See `StandInPhone`.
/// `-rhythm 3` is somebody who has their walks planned three times a week, and `-rhythm day` every day. `-shop new` is a copy that sells the plan for that, with three free days first, `used` the same for somebody who has had theirs, `play` one from TestFlight and `silent` one that Apple doesn't answer.
/// With `free`, `paid`, `canceled`, `grace`, `declined`, `over`, `refunded` or `family` that's what they have. It's a shop in memory, see `Kiosk`, and nobody is ever charged by it.
/// `-health unasked` is a copy that can put walks into Apple Health, before anybody asked, with a yes to iOS's sheet, and `refuses` with a no to it. With `yes` or `refused` iOS has been told that already. It's one in memory, see `Logbook`. These four also work without `-staged`, on the real map.
/// The question about it comes up after the next walk that's finished. With `-health real` it's the simulator's own Health, in a copy that's signed for it, and iOS's own sheet.
/// `-shows both` has steps and calories turned on, and `steps` or `calories` only that one.
/// `-account out` is a copy that can sign somebody in, and any other name in `PretendAccount` is how that ends, or how it stands with somebody who is. `-ways apple,email` is a server that has only those.
/// `-sky rain`, `wind` or `extreme` is on any plan: the weather turns until three, and two others were up beside it. With `early` it only rains now, and the plan is fine. With `late` the forecast is fine and takes seven seconds. With `showers` it rains from two till four, and `storm` is a tornado then: that's for a table at a quarter past.
/// `-busy 13.5` is something in their calendar at half past one, for an hour, and `-busy 11-13,15-17` is two things.
/// With `-signal 4` there's no signal, and it comes back by itself once NO SIGNAL has been up for four seconds.
/// With `-nowhere` the map finds nothing from then on, so there's no next walk after "Not today" or at the end of one.
/// `-few` has four things on their list, and this town has a place for each. The others also like music and climbing, so on some days half of what is looked for is nowhere to be found.
/// `-wishes` has two places on Want to go: a bookshop they haven't got to yet, and the pond, where they've been.
/// `-friends invited` (or any other town in `StandIn`) is who's there on the pages about friends, and `-nofriends` is a copy without them. `-link sams` is a friend's link that has opened the app, and `-link own` their own.
/// On `-friends asked` Maya's question comes up over the start by itself. With `-friends eager` whoever is asked along is in right away, with `busy` nobody can, and with `-far` it's too far to walk to where a friend is.
/// `-along` is somebody who has said that it's with a friend. Without it, it's just them.
/// The scene `together` is a plan that Maya was asked along to.
/// The scene `helped` is a sign they put first, and `alone` is one where no answer came.
/// `-practice tricks` opens a board of practice over all of that. See `Staged.practices`.
/// `close-by`, `bit-farther`, `next-time`, `after-dark`, `heads-up`, `stay-in`, `went-anyway`, `look-outside`, `not-now`, `late` and `wet-evening` are found the way the app finds everything, in a town of their own. See `Elsewhere`.
/// So are `all-known`, `nobody-knows`, `without-it`, `all-shut`, `open-instead`, `show-tonight`, `show-next`, `show-day`, `no-times`, `shut-after-all` and `gone-after-all`. In those a helper has read up on when the places are open, what's on their menu and what's on there.
struct PretendWorld: World, Collector, Runner {
    var trouble: Trouble?
    var rain = false
    /// What the weather does to a plan that was made two hours ago. See `-sky`.
    var turns: String?
    /// What else is on that day, and whether they let anybody see that.
    var on: [DateInterval] = [], phone: StandInPhone?
    var empty = false
    var slow = false
    /// There's something, and reading up on it takes as long as anybody lets it.
    var reads = false
    /// How many seconds the streets and what's worth it there take.
    var late = 0.0
    var isOpen = false
    var runs: String?
    /// By how much the clock in a scene is ahead of the one on the wall. It's five past eleven here, and Square's page is only open for ten real minutes.
    var ahead: TimeInterval = 0
    /// No friend is close enough to walk to.
    var isFar = false
    /// See `-nocalls`.
    var cantCall = false
    /// After how many seconds a signal that isn't there comes back. See `-signal`.
    var signal: Double?
    private var isCut: Bool { signal != nil && !memory.hasSignal.withLock(\.self) }
    func reconnections() -> AsyncStream<Void> {
        AsyncStream { out in
            guard let signal else { return out.finish() }
            Task { try? await Task.sleep(for: .seconds(signal)); memory.hasSignal.withLock { $0 = true }; out.yield(); out.finish() }
        }
    }
    var memory = Memory()
    var elsewhere: Staged.Elsewhere?
    var person: PretendAccount?
    let print: @MainActor @Sendable (ReceiptLine) -> Void

    struct Somewhere: Sendable {
        var word, query, name: String
        var minutes: Int
        var way = Way.foot
        /// The streets there, in hundred-thousandths of a degree north of 45 and west of 122.
        var streets: String
        var trail: Trail { Trail(streets.split(separator: " ").map { let p = $0.split(separator: ",").map { Double($0)! / 100_000 }; return Dot(45 + p[0], -122 - p[1]) })! }
        var spot: Spot { let at = trail.dots.last!; return Spot(name: name, latitude: at.latitude, longitude: at.longitude, minutes: minutes, way: way, site: "\(name.lowercased().filter(\.isLetter)).example") }
    }
    static let places: [Somewhere] = [
        .init(word: "dumpling", query: "dumplings", name: "Lucky Fold", minutes: 14, streets: "51893,67924 51934,67961 52001,68212 52195,68109 52620,68123"),
        .init(word: "lemon", query: "grocery store", name: "Corner Market", minutes: 18, streets: "51893,67924 51907,67868 52301,67646 52312,67061 52303,66553"),
        .init(word: "bread", query: "bakery", name: "Crumb & Sons", minutes: 11, streets: "51891,67931 51872,67997 51268,68321 51283,68378"),
        .init(word: "ice cream", query: "ice cream", name: "Two Scoops", minutes: 21, streets: "51893,67924 51934,67961 52300,69332 52436,69334 52436,69357 52459,69357"),
        .init(word: "bookshop", query: "bookshop", name: "Second Chapter", minutes: 16, streets: "51893,67924 51907,67868 52306,67646 52520,67651 52527,67279"),
        .init(word: "park", query: "park", name: "Heron Park", minutes: 24, streets: "51891,67931 51868,67999 51989,68450 51856,68522 51990,69022 52000,69150 52099,69510 52110,69540 52128,69540 52130,69821 52080,69821"),
        // Parks come in twos, so there's a long way and a quick way.
        .init(word: "kite", query: "park", name: "Kite Hill", minutes: 11, streets: "51891,67931 51868,67999 51989,68450 51856,68522 51990,69022"),
        .init(word: "pond", query: "pond", name: "Heron Pond", minutes: 24, streets: "51893,67924 51842,67902 51677,67285 51280,67507 51275,67488 51211,67501 51194,67488 51165,67385 51127,67396 51035,67383 50922,67300 50902,67247 50851,67233"),
        .init(word: "coffee", query: "coffee", name: "Slow Pour", minutes: 9, streets: "51893,67924 51907,67868 52306,67646 52306,67240"),
        .init(word: "climbing", query: "climbing gym", name: "The Wall", minutes: 11, way: .bike, streets: "51893,67924 51907,67868 52239,67683 52259,67746 52661,67758 52656,68022 52869,68030 52860,68536 53120,68545"),
        .init(word: "stage", query: "live music venue", name: "Small Hours", minutes: 12, way: .bike, streets: "51893,67924 51842,67902 51787,67691 51919,67620 51868,67431 51853,67283 51836,67263 51825,67171 51727,66805 51690,66738 51623,66659 51620,66583 51867,66579 51935,66539 51936,65778 52079,65649 52077,65464 52030,65464"),
        // The same pond from its near side, where the trail comes to it.
        .init(word: "bird", query: "trail", name: "Heron Pond", minutes: 14, streets: "51893,67924 51842,67902 51677,67285 51280,67507"),
    ]
    func here() async throws -> Here {
        if slow { try await Task.sleep(for: .seconds(20)) }
        if trouble == .noLocation { throw Trouble.noLocation }
        // It doesn't know the first time, and after that it does.
        if trouble == .noFix, memory.fixes.withLock({ $0 += 1; return $0 }) == 1 { throw Trouble.noFix }
        return Here(latitude: 45.51893, longitude: -122.67924)
    }
    /// The map here knows one street.
    func place(called words: String) async throws -> Whereabouts? {
        await print(ReceiptLine(at: Staged.opening, to: "Apple Maps", sent: "Asked where a place is that you typed"))
        return words.localizedCaseInsensitiveContains("elm") ? Whereabouts("Elm Street", town: "Riverside", Dot(45.51893, -122.67924)) : nil
    }
    func spots(for search: Lookup, near here: Here, rules: Rules) async throws -> [Spot] {
        if trouble == .offline || isCut { throw Trouble.offline }
        await print(ReceiptLine(at: Staged.opening, to: "Apple Maps", sent: "Looked for \u{201C}\(search.query)\u{201D} near you"))
        if empty { return [] }
        // Live music from their list is looked for in other words than the same thing typed. It's one stage all the same.
        if let elsewhere { let stage = Lookup.rules(for: Staged.Elsewhere.stage).query; return elsewhere.places.filter { $0.query == search.query || $0.query == stage && search.query == "live music venue" }.map(\.spot) }
        // By its name there's one of each, with an address. Nobody has heard of a Nowhere.
        if search.isNamed, let one = Self.places.first(where: { $0.name.localizedCaseInsensitiveCompare(search.query) == .orderedSame }) { var spot = one.spot; spot.address = "\(one.minutes) Elm Street"; return [spot] }
        if search.query == "Nowhere" { return [] }
        let asked = ["bouldering": "climbing gym", "hiking trail": "trail"][search.query] ?? search.query, known = Self.places.filter { $0.query == asked || $0.word == "bookshop" && asked.contains("book") }, near = known.filter { rules.pay != .foot || $0.way == .foot }
        // Anything else is at the market, or at the bakery when that's too far. Somebody who only rides gets there by bike, wherever it is.
        return (near.isEmpty ? [Self.places[rules.longestWalk < 18 ? 2 : 1]] : near).map { var spot = $0.spot; if rules.pay == .bike { spot.way = .bike } else if rules.pay == .run { spot.way = .run; spot.minutes = max(1, spot.minutes / 2) }; return spot }
    }
    func sky(over here: Here) async throws -> Sky {
        if isCut { throw Trouble.offline }
        await print(ReceiptLine(at: Staged.opening, to: "US weather service", sent: "Asked for the forecast around \(Outside.area(here))"))
        // One that takes its time, for whoever has something else to read meanwhile.
        if turns == "late" { try? await Task.sleep(for: .seconds(7)) }
        if let elsewhere { return try elsewhere.sky() }
        let start = Staged.morning, three = start + 15 * 3600, two = start + 14 * 3600
        let alerts = turns == "wind" ? [Sky.Alert(event: "Wind Advisory", severity: "Moderate", from: start, until: three, headline: "WIND ADVISORY REMAINS IN EFFECT UNTIL 3 PM THIS AFTERNOON")] : turns == "extreme" || turns == "storm" ? [Sky.Alert(event: "Tornado Warning", severity: "Extreme", from: turns == "storm" ? two : start, until: turns == "storm" ? two + 7200 : three, headline: nil)] : []
        let wet = turns == "rain" ? 11..<15 : turns == "early" ? 11..<12 : turns == "showers" ? 14..<16 : 0..<0
        // As far ahead as the real one goes, because walks can be planned for all of that.
        return Sky(hours: (0..<156).map { Sky.Hour(start: start + Double($0) * 3600, end: start + Double($0 + 1) * 3600, tempF: 61, windMph: 5, rainPct: rain || wet.contains($0) ? 90 : 5) }, alerts: alerts)
    }
    /// The one place a friend has asked them to, on whatever streets lead to one of that name here.
    func way(to place: SweetWalkCore.Somewhere, from here: Here, rules: Rules) async -> Spot? {
        await print(ReceiptLine(at: Staged.opening, to: "Apple Maps", sent: "Asked how long it takes to get to \(place.name)"))
        guard !isFar else { return nil }
        return Spot(name: place.name, latitude: place.at.latitude, longitude: place.at.longitude, minutes: Self.places.first { $0.name == place.name }?.minutes ?? 16, site: place.site, address: place.address)
    }
    func busy(_ span: DateInterval) async -> [DateInterval] { phone.map { $0.saidToCalendar != .yes } == true ? [] : elsewhere?.busy ?? on }
    func trail(from here: Here, to spot: Spot) async -> Trail? { if late > 0 { try? await Task.sleep(for: .seconds(late)) }; return (elsewhere?.places ?? Self.places).first { $0.name == spot.name && $0.minutes == spot.minutes }?.trail }
    func tips(for outing: Outing) -> AsyncStream<[Tip]> { reads ? AsyncStream { out in Task { try? await Task.sleep(for: .seconds(20)); out.finish() } } : AsyncStream { out in guard late > 0 else { out.yield(tips(at: outing.spot.name)); return out.finish() }; Task { try? await Task.sleep(for: .seconds(late)); out.yield(tips(at: outing.spot.name)); out.finish() } } }
    /// Where the places say something about themselves, that's all that's from them.
    private func tips(at name: String) -> [Tip] { elsewhere?.scene == "nobody-knows" ? [] : Staged.tips(at: name).filter { $0.source != .theirs || !Staged.Elsewhere.told.contains(elsewhere?.scene ?? "") } }
    /// Apple's map is a real one here too, wherever there's a net.
    @MainActor func unfold(around place: String?) { print(ReceiptLine(at: Staged.opening, to: "Apple Maps", sent: Outside.unfolding(around: place))) }
    func send(_ answer: PrivateAnswer) async {}
    /// Nothing here is a real page, so none is ever opened.
    @MainActor func open(_ page: Page) { StandInPage.open(page.url) }
    /// Nobody is ever called from here. `-nocalls` is a device that couldn't.
    @MainActor var reach: (calls: Bool, texts: Bool) { (!cantCall, !cantCall) }
    @MainActor func ask(at page: Page, _ words: String) async -> Bool { await StandInPage.ask(at: page, words) }
    @MainActor func open(_ origin: Origin) { StandInPage.open(origin.url) }
    @MainActor func pay(on page: Checkout) async {
        if runs == "real" { return await Outside(print: print).pay(on: page) }
        print(ReceiptLine(at: Staged.opening, to: "Square", sent: Outside.toSquare))
        await StandInPage.pay(on: page) { said in memory.till.withLock { $0.said = said } }
    }
    var hasRunner: Bool { runs != nil }
    /// The real helper orders nothing when it's likely to rain. With `-dry` the walk is somewhere it hardly ever does, and the helper looks at the real weather there.
    private func somewhereDry(_ ask: RunnerAsk) -> RunnerAsk {
        guard ProcessInfo.processInfo.arguments.contains("-dry"), case .go(var trip) = ask else { return ask }
        trip.place.area = "32.72,-117.16"; return .go(trip)
    }
    /// The real helper isn't asked about places that don't exist. That would be a live search each time.
    func cards(_ ask: CardAsk) async -> CardNews? {
        guard let elsewhere, Staged.Elsewhere.told.contains(elsewhere.scene) else { return Staged.usual(ask, isSold: runs == "square-theirs") }
        await print(ReceiptLine(at: Staged.opening, to: "Your helper", sent: Outside.line(for: .cards(ask))))
        try? await Task.sleep(for: .seconds(0.6))
        return elsewhere.cards(ask)
    }
    func tell(_ ask: RunnerAsk) async -> RunnerNews? {
        if runs == "real" { return await Outside(print: print).ask(somewhereDry(ask)) }
        await print(ReceiptLine(at: Staged.opening, to: "Your helper", sent: Outside.line(for: ask)))
        try? await Task.sleep(for: .seconds(runs == "silent" ? 1 : runs == "gone" ? 0.1 : 0.6))
        return runs.flatMap { runs in memory.till.withLock { Staged.heard(ask, on: runs, &$0) } }
    }
    func pay(_ trip: UUID) async -> RunnerPay? {
        if runs == "real" { return await Outside(print: print).ask(.pay(trip)).map { ($0 as RunnerPay).moved(by: ahead) } }
        await print(ReceiptLine(at: Staged.opening, to: "Your helper", sent: Outside.line(for: .pay(trip))))
        try? await Task.sleep(for: .seconds(0.3))
        return runs.flatMap { runs in memory.till.withLock { Staged.paying(trip, on: runs, &$0) } }
    }
    /// What it has been told so far, from the steps that led up to the scene on.
    final class Memory: Sendable { let till: Mutex<Staged.Till>, fixes = Mutex(0), hasSignal = Mutex(false); init(_ till: Staged.Till = .init()) { self.till = Mutex(till) } }
    /// The real one takes the yes this phone really signs, in its chip if it has one.
    var pens: any Pens { runs == "real" ? PhonePens() : Staged.pens }
    func meaning(of wish: Wish, for goal: Wish.For) async -> Meaning? {
        let ask = RunnerAsk.wish(wish, goal)
        guard let runs else { return nil }
        if runs == "real" { return await Outside(print: print).ask(ask) }
        await print(ReceiptLine(at: Staged.opening, to: Outside.reader(of: ask), sent: Outside.line(for: ask)))
        try? await Task.sleep(for: .seconds(runs == "silent" ? 6 : 0.6))
        return runs == "silent" ? nil : Meaning(places: [.antiqueShop, .arcade, .bookshop], food: ["ramen"])
    }
    func advice(on note: Note) async -> Advice? {
        let ask = RunnerAsk.choose(note)
        guard let runs else { return nil }
        if runs == "real" { return await Outside(print: print).ask(ask) }
        await print(ReceiptLine(at: Staged.opening, to: Outside.reader(of: ask), sent: Outside.line(for: ask)))
        try? await Task.sleep(for: .seconds(runs == "silent" ? 6 : 0.6))
        return runs == "silent" ? nil : Staged.advice(on: note)
    }
    func rules() async -> RunnerRules? { if runs == "real" { await Outside(print: print).ask(.rules) } else if runs == "silent" { nil } else { Staged.trips?.rules } }
}

extension RunnerPay {
    /// The same at another time of day.
    func moved(by later: TimeInterval) -> RunnerPay { var pay = self; pay.until = until.map { $0 + later }; pay.ready = ready.map { $0 + later }; return pay }
}

/// Their real calendar, with somebody watching. After each thing it does it looks that one event up again and writes down what's there now, and it says nothing about any other.
/// What it has put in is on a list until it's out again, so a walk that breaks off halfway leaves nothing behind that `clear` can't find.
struct Witness: Diary {
    private struct Mine: Codable { var name: String, entry: Entry }
    private static let list = URL.documentsDirectory.appending(path: "calendar.json"), book = URL.documentsDirectory.appending(path: "calendar.txt")
    private let phone = OnPhone()
    private var mine: [Mine] {
        get { (try? JSONDecoder().decode([Mine].self, from: Data(contentsOf: Self.list))) ?? [] }
        nonmutating set { try? JSONEncoder().encode(newValue).write(to: Self.list, options: .atomic) }
    }
    var isOpen: Bool { phone.isOpen }
    /// iOS asks them, as it does in the app.
    func ask() async -> Bool { let may = await phone.askForCalendar(); writeDown("asked: \(may ? "yes" : "no")"); return may }
    func find(_ name: String, like written: Entry) async -> (name: String, entry: Entry)? { await phone.find(name, like: written) }
    func write(_ entry: Entry, over name: String?) async -> String? {
        let new = await phone.write(entry, over: name)
        if let new { mine = mine.filter { $0.name != name && $0.name != new } + [Mine(name: new, entry: entry)] }
        await look(new == nil ? "not written" : name == nil ? "put in" : new == name ? "moved, the same event" : "moved, by another name", new, entry); return new
    }
    func remove(_ name: String) async -> Bool {
        let was = mine.first { $0.name == name }, did = await phone.remove(name)
        if did { mine.removeAll { $0.name == name } }
        if let was { await look(did ? "taken out" : "not taken out", name, was.entry) }; return did
    }
    @MainActor func offer(_ entry: Entry) async -> Bool { await phone.offer(entry) }
    /// Takes out whatever is still on the list, as long as it looks the way it was written.
    func clear() async {
        for it in mine { if let now = await phone.find(it.name, like: it.entry), now.entry.isStill(it.entry) { writeDown("left behind, and \(await phone.remove(now.name) ? "taken out" : "still there")") } }
        var left: [Mine] = []; for it in mine where await phone.find(it.name, like: it.entry) != nil { left.append(it) }
        mine = left; writeDown("left in there: \(left.count)")
    }
    private func look(_ did: String, _ name: String?, _ entry: Entry) async {
        let now = if let name { await phone.find(name, like: entry)?.entry } else { nil as Entry? }
        writeDown("\(did): \(entry.title), \(entry.from.formatted(.iso8601)). In there now: \(now.map { "\($0.title), \($0.from.formatted(.iso8601)) to \($0.to.formatted(.iso8601)), \($0.isStill(entry) ? "as written" : "something else")" } ?? "nothing")")
    }
    private func writeDown(_ line: String) { try? ((try? String(contentsOf: Self.book, encoding: .utf8)) ?? "").appending(line + "\n").write(to: Self.book, atomically: true, encoding: .utf8) }
}

/// What iOS says and does, made up: what somebody lets the app do and what they say when it asks, what's set to ring and when, and when it would like to be woken. Staged boards and tests have this one, so none of them ever asks a person anything or opens a real calendar.
final class StandInPhone: Agenda, Bell, Alarm {
    struct Ring: Equatable { var note: Words.Note, at: Date }
    private struct Kept {
        var lets: Lets
        var wakes: Date?
        var isThrough = true
        var isStuck = false
        var isBehind = false, holdsOne = false, isHolding = false
        var bells = 0, names = 0
        var rings: [OnPhone.Kind: Ring] = [:], asked: [String] = [], listening: [AsyncStream<Void>.Continuation] = []
    }
    private let kept: Mutex<Kept>, agrees: Set<Ask>, diary: Jotter?
    /// What iOS can ask about here.
    enum Ask: String, CaseIterable { case calendar, notices }
    /// A yes to the calendar opens this one.
    convenience init(_ lets: Lets = Lets(calendar: .yes, notices: .yes), agrees: Bool = true, diary: Jotter? = nil) { self.init(lets, to: agrees ? Set(Ask.allCases) : [], diary: diary) }
    /// Whoever says yes to one of them and no to the other.
    init(_ lets: Lets, to agrees: Set<Ask>, diary: Jotter? = nil) { kept = Mutex(Kept(lets: lets)); self.agrees = agrees; self.diary = diary; diary?.isOpen = lets.calendar == .yes }
    /// By the name a staged board is started with.
    convenience init?(_ name: String?, _ diary: Jotter?) {
        let all = Set(Ask.allCases), known: [String: (Lets, Set<Ask>)] = ["unasked": (Lets(), all), "refuses": (Lets(), []), "only-calendar": (Lets(), [.calendar]), "only-notices": (Lets(), [.notices]), "refused": (Lets(calendar: .no), all), "yes": (Lets(calendar: .yes, notices: .yes), all), "allowed": (Lets(calendar: .yes, notices: .yes), all)]
        guard let (lets, agrees) = known[name ?? ""] else { return nil }
        self.init(lets, to: agrees, diary: diary)
    }
    var lets: Lets { get { kept.withLock { $0.lets } } set { kept.withLock { $0.lets = newValue }; diary?.isOpen = newValue.calendar == .yes } }
    var rings: [OnPhone.Kind: Ring] { kept.withLock { $0.rings } }
    var wakes: Date? { kept.withLock { $0.wakes } }
    /// What iOS has asked them, in that order.
    var asked: [String] { kept.withLock { $0.asked } }

    var saidToCalendar: Lets.Leave { kept.withLock { $0.isBehind ? .unasked : $0.lets.calendar } }
    /// From here on its record says that nobody has asked about the calendar, whatever they answer.
    func fallBehind() { kept.withLock { $0.isBehind = true } }
    func askForCalendar() async -> Bool { if lets.calendar == .unasked { kept.withLock { $0.asked.append("calendar") }; lets.calendar = agrees.contains(.calendar) ? .yes : .no }; return lets.calendar == .yes }
    func changes() -> AsyncStream<Void> { AsyncStream { word in kept.withLock { $0.listening.append(word) } } }
    /// Something in their calendar isn't what it was.
    func change() { kept.withLock { $0.listening }.forEach { $0.yield() } }
    var isHeard: Bool { kept.withLock { !$0.listening.isEmpty } }

    func saidToNotices() async -> Lets.Leave {
        if kept.withLock({ let holds = $0.holdsOne; $0.holdsOne = false; $0.isHolding = holds; return holds }) { while isHolding { try? await Task.sleep(for: .milliseconds(5)) } }
        return lets.notices
    }
    /// Whoever asks next about notices waits until it's let go. Nobody else does.
    func holdOne() { kept.withLock { $0.holdsOne = true } }
    func letGo() { kept.withLock { $0.isHolding = false } }
    var isHolding: Bool { kept.withLock { $0.isHolding } }
    func mayNotify() async -> Bool { lets.notices == .yes }
    func askToNotify() async -> Bool { if lets.notices == .unasked { kept.withLock { $0.asked.append("notices") }; lets.notices = agrees.contains(.notices) ? .yes : .no }; return lets.notices == .yes }
    /// How often it was said that friends' phones may ring this one.
    var bells: Int { kept.withLock { $0.bells } }
    func letsFriendsRing() { kept.withLock { $0.bells += 1 } }
    /// And how often Apple was asked what it calls this phone for the coach alone.
    var names: Int { kept.withLock { $0.names } }
    func asksItsName() { kept.withLock { $0.names += 1 } }
    func notify(_ kind: OnPhone.Kind, _ note: Words.Note, at date: Date) { kept.withLock { $0.rings[kind] = Ring(note: note, at: date); $0.isThrough = false } }
    func cancel(_ kinds: OnPhone.Kind...) { kept.withLock { for kind in kinds { $0.rings[kind] = nil }; $0.isThrough = false } }
    /// Nothing it was told is still waiting for its turn, so the app can be put away.
    var isThrough: Bool { kept.withLock { $0.isThrough } }
    func through() async { if kept.withLock({ $0.isStuck }) { try? await Task.sleep(for: .seconds(30)) }; kept.withLock { $0.isThrough = true } }
    /// From here on iOS doesn't answer.
    func getStuck() { kept.withLock { $0.isStuck = true } }

    @MainActor var mayWake: Bool { lets.background }
    func wake(at date: Date?) { kept.withLock { $0.wakes = date; $0.isThrough = false } }
}

/// `-frames walk` counts the pictures that came later than they were due, in `Documents/frames-walk.txt`: the second, how many, the milliseconds missed, the longest, and when each one was.
/// It sees whatever holds up the app itself, and nothing of what the graphics chip does late.
@MainActor final class Frames: NSObject {
    static let shared = Frames()
    private var link: CADisplayLink?, name = "", began = 0.0, due = 0.0, second = 0, late = 0, missed = 0.0, worst = 0.0, when = "", lines: [String] = []
    func start(_ name: String) {
        guard link == nil else { return }
        let new = CADisplayLink(target: self, selector: #selector(tick)); new.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120); new.add(to: .main, forMode: .common); (link, self.name) = (new, name)
    }
    @objc private func tick(_ link: CADisplayLink) {
        if began == 0 { began = link.timestamp } else if link.timestamp > due + link.duration / 2 { let by = link.timestamp - due; late += 1; missed += by; worst = max(worst, by); when += String(format: " %.2f:%d", Date.now.timeIntervalSince1970.truncatingRemainder(dividingBy: 1000), Int(by * 1000)) }
        due = link.targetTimestamp; let now = Int(link.timestamp - began); guard now > second else { return }
        lines.append("\(second) \(late) \(Int(missed * 1000)) \(Int(worst * 1000))\(when)"); (second, late, missed, worst, when) = (now, 0, 0, 0, "")
        let text = lines.joined(separator: "\n"), at = URL.documentsDirectory.appending(path: "frames-\(name).txt"); Task.detached(priority: .background) { try? text.write(to: at, atomically: true, encoding: .utf8) }
    }
}

/// What the real runner says on the same trip, word for word. `test/trips.test.mjs` keeps the file true to it.
struct Trips: Decodable {
    struct Step: Decodable { struct Line: Decodable { var ask: RunnerAsk, hears: RunnerNews }; var does: String, at: Date, says: [Line] }
    var rules: RunnerRules, plain, hostile, table: [Step]
}

enum Staged {
    static let scenes = ["first", "asking", "start", "now", "bare", "offer", "helped", "alone", "results", "better", "closer", "ways", "lemons", "going", "two", "together", "early", "waiting", "overweek", "walking", "soon", "cancel", "toolate", "calledoff", "dropped", "cancelled", "unsigned", "refused", "soldout", "dearer", "unsure", "noword", "nearly", "counter", "paid", "swapped", "weather", "declined", "nearby", "nothing", "location", "lost", "looking", "found", "typed"] + Array(ahead.keys).sorted() + Array(square.keys).sorted() + Array(theirs.keys).sorted() + Elsewhere.scenes + setup.keys.sorted()
    /// Halfway through the first screens, on this one. Nothing has been picked on "tiles", and whoever is on "skipped" passed them. On "named" a goal has said what a walk should take the place of.
    static let setup: [String: Setup] = ["how": .start, "how2": .walk, "how3": .after, "tiles": .out, "out": .out, "wantsgoal": .wantsGoal, "pickgoal": .goals, "skipped": .instead, "instead": .instead, "named": .instead, "kind": .limits, "ready": .ready, "door": .door, "guest": .guest, "picks": .better, "extras": .extras]
    /// These are about signing in, so there's an account on them without asking for one.
    static let doors: Set = ["door", "guest"]
    /// These are about an order, so there's a runner on them without asking for one: this kind.
    static let orders = ["picks": "plain", "extras": "plain", "overweek": "overweek", "cancel": "plain", "toolate": "toolate", "dropped": "plain", "cancelled": "plain", "unsigned": "plain", "refused": "sorry", "soldout": "soldout", "dearer": "dearer", "unsure": "unsure", "noword": "gone", "nearly": "plain", "counter": "plain"].merging(ahead.mapValues(\.runner)) { a, _ in a }.merging(square.mapValues(\.runner)) { a, _ in a }.merging(theirs.mapValues { _ in "square-theirs" }) { a, _ in a }
    /// On the way to a shop that's paid at Square, by the board that's up. `isOff` is after a change of plan.
    static let square: [String: (runner: String, isOff: Bool)] = [
        "onemoment": ("square-asking", false), "topay": ("square", false), "allpaid": ("square-paid", false), "timesup": ("square-late", false), "notsold": ("square-refused", false), "notsure": ("square-unsure", false), "stillopen": ("square-open", false),
        "nothingbought": ("square-off", true), "moneyback": ("square-back", true), "stillyours": ("square-kept", true), "stuck": ("square-owed", true), "canttell": ("square-unsure", true),
    ]
    /// On the way to a real restaurant that sells through Square, by the board that's up: whether they've opened its page, whether they'd rather not say what they did there and its time is over, and whether they've changed their plan since.
    static let theirs: [String: (isOpened: Bool, isOver: Bool, isOff: Bool)] = ["theirpage": (false, false, false), "sayso": (true, false, false), "askfirst": (true, true, false), "ifyoupaid": (true, true, true)]
    /// Something to do ahead, by the kind of helper that found it, and how far they are with it. `then` is what they said about the page they were on, or about the call, and `waits` is when nobody there could say yet.
    struct Step { var runner: String, company: String? = nil, isEvent = false, opened: RunnerNews.Link.To? = nil, then: Bool? = nil, waits = false, holds = false, isOut = false, isOff = false, isOrdered = false }
    static let ahead: [String: Step] = [
        "didyou": .init(runner: "site", opened: .order), "ordered": .init(runner: "site", opened: .order, then: true), "pickup": .init(runner: "site", opened: .order, then: true, isOut: true), "onlythey": .init(runner: "site", opened: .order, then: true), "stillon": .init(runner: "site", opened: .order, then: true, isOff: true),
        "gotatable": .init(runner: "resy", company: "Maya", opened: .table), "booked": .init(runner: "resy", company: "Maya", opened: .table, then: true), "gotaspot": .init(runner: "luma", isEvent: true, opened: .spot), "signedup": .init(runner: "luma", isEvent: true, opened: .spot, then: true),
        "byphone": .init(runner: "call", company: "Maya"), "theysaid": .init(runner: "call", company: "Maya", opened: .table), "noanswer": .init(runner: "call", company: "Maya", opened: .table, waits: true), "calloff": .init(runner: "call", company: "Maya", opened: .table, then: true),
        "held": .init(runner: "plain", company: "Maya", holds: true), "taken": .init(runner: "taken", company: "Maya", holds: true), "askthem": .init(runner: "unsure", company: "Maya", holds: true), "yourtable": .init(runner: "plain", company: "Maya", holds: true, isOut: true), "yourspot": .init(runner: "night", isEvent: true, holds: true),
        // Their order was first, and the table is so late that the yes to it doesn't last until then.
        "lapsed": .init(runner: "late", company: "Maya", holds: true, isOrdered: true),
        "givenback": .init(runner: "plain", company: "Maya", holds: true, isOff: true), "stillheld": .init(runner: "toolate", company: "Maya", holds: true, isOff: true),
    ]
    /// Ordinary keys, so nothing that's made up touches the chip.
    static var pens: PhonePens { PhonePens(hasChip: false) }
    /// The ones a guest gets to, in a copy that can sign somebody in: `-account out`.
    static let signing: Set = ["signin", "betterplans", "signinhelper", "signinfriends", "stored"]
    static let pages: [String: RootView.Page] = ["budget": .budget, "never": .never, "bring": .bring, "picks": .picks, "account": .account, "deleteaccount": .deleteAccount, "when": .when(.minutes(25)), "whenfor": .when(.want(dumplings)), "whenboth": .when(.want(dumplings, within: 60)), "change": .when(.minutes(25), changes: true), "mood": .mood(nil), "friends": .friends, "people": .people, "friend": .friend("a1"), "letgo": .letGo(Friend(id: "a1", name: "Maya", picture: 2)), "addfriend": .addFriend, "me": .me(.add), "you": .you, "editme": .editMe, "settings": .settings, "month": .calendar(), "calendar": .calendar(), "walks": .walks, "goals": .goals, "limits": .limits, "practice": .practice, "privacy": .privacy, "receipt": .receipt, "errands": .errands, "places": .places, "wishes": .wishes, "joys": .joys, "insteadof": .insteadOf, "planned": .planned, "rhythm": .rhythm, "yestoall": .yesToAll, "plus": .plus, "helper": .helper, "advance": .advance, "hold": .hold, "lastlook": .lastLook, "labels": .labels, "gets": .gets, "coach": .coach, "coachkeeps": .coachKeeps, "walked": .walked, "tohealth": .toHealth, "healthhelp": .healthHelp, "signin": .signIn(.you), "betterplans": .signIn(.plans), "signinhelper": .signIn(.helper), "signinfriends": .signIn(.friends), "stored": .stored]
    /// The page asked for with `-page`. `share` opens the newest walk, `place` the place they know best or the one they went to for what's asked for with `-want`, and `newlabels` ends the walk of "paid" with something found there.
    @MainActor static func page(_ arguments: [String], _ model: StallModel) -> [RootView.Page] {
        // A friend's link always leads there, see `befriend` in RootView.swift.
        guard let i = arguments.firstIndex(of: "-page"), i + 1 < arguments.count else { return arguments.contains("-practice") ? [.practice] : arguments.contains("-link") ? [.friends] : [] }
        switch arguments[i + 1] {
        case "newlabels":
            if case .paid(let o) = model.stall.phase { for tip in o.tips where tip.kind == .art { model.saw(tip, true) }; model.say(.sweet) }
            return [.you]
        case "share": return model.stall.crate.last.map { [.share($0.id)] } ?? []
        case "place": return (value("-want", arguments).flatMap { want in model.places.first { $0.usual.contains(want) } } ?? model.places.max { $0.visits.count < $1.visits.count }).map { [.places, .place($0.id)] } ?? []
        case "start": return [.start]
        case let name: return pages[name].map { [$0] } ?? []
        }
    }
    private static func value(_ name: String, _ arguments: [String]) -> String? { arguments.firstIndex(of: name).flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil } }
    /// Test copies can open straight on a page or on the back of the card, which `-turned 0.25` stops a quarter of the way round, or hold a moment still for a picture of it. A real one always starts on today's board.
    @MainActor static func root(_ model: StallModel, _ arguments: [String]) -> some View { RootView(model: model, pages: page(arguments, model), at: at(arguments), asksBetter: value("-staged", arguments) == "better", isTurned: arguments.contains("-turned"), stopsAt: value("-turned", arguments).flatMap(Double.init), craving: craving(value("-craving", arguments)), tile: Lure.allCases.first { "\($0)" == value("-tile", arguments) }, practice: practice(arguments, model)) }
    /// Halfway through typing on the start screen. A dot stands for a space.
    private static func craving(_ words: String?) -> Draft { var it = Draft(); if let words { it.words = words.replacing(".", with: " ") }; return it }
    /// How far through its moment the board stands still.
    static func at(_ arguments: [String]) -> Double? { value("-at", arguments).flatMap(Double.init).map { min(1, max(0, $0)) } }
    static let calendar = Calendar.current
    static var morning: Date { calendar.startOfDay(for: .now) }
    /// Every staged scene starts at five past eleven.
    static var opening: Date { morning + 11 * 3600 + 5 * 60 }
    /// What Apple says somebody is called who signs in.
    static let signsIn = "Sam"
    static let lemons = Want("lemons, basil, pasta", .food)!, dumplings = Want("dumplings", .food)!, maya = Want("Maya", .person)!, pond = Want("the pond", .place)!, bread = Want("good bread", .food)!
    static let climbing = ready("Climbing"), music = ready("Live music")
    /// They're called what they are in the language the phone is in.
    private static func ready(_ words: String) -> Joy { let it = Joy.ready.first { $0.words == say(kept: words) }!; return Joy(it.words, it.kinds)! }

    static func tips(at name: String) -> [Tip] {
        let seen = opening - 26 * 3600, tonight = morning + 86399
        return [
            "Corner Market": [Tip(.taste, "Meyer lemons", "The first Meyer lemons are in.", from: .theirs, asOf: opening - 3600, until: tonight, quote: "The first Meyer lemons are in"), Tip(.art, "mural", "There's a mural round the corner.", from: .map, asOf: opening, until: tonight)],
            "Heron Pond": [Tip(.alive, "great blue heron", "A great blue heron was here yesterday.", from: .sightings, asOf: seen, until: tonight, page: address("www.inaturalist.org", "/observations/4711")), Tip(.view, "sunset", "The sun goes down over the water at 4:30.", from: .sun, asOf: opening, until: tonight)],
            "Lucky Fold": [Tip(.taste, "chili crisp wontons", "Chili crisp wontons, on until they run out.", from: .theirs, asOf: opening - 3600, until: tonight, quote: "chili crisp wontons, on until they run out"), Tip(.play, "chess tables", "There are chess tables outside.", from: .map, asOf: opening, until: tonight)],
            "The Wall": [Tip(.on, "beginners' hour", "Beginners' hour starts at one.", from: .theirs, asOf: opening - 3600, until: tonight, quote: "Beginners' hour starts at one"), Tip(.art, "Fern Fountain", "Fern Fountain is a 1920 bronze fountain.", from: .encyclopedia, asOf: opening, until: tonight, page: address("en.wikipedia.org", "/wiki/Fern_Fountain"))],
            // Still there tomorrow, for a plan that's for another day.
            "Heron Hill": [Tip(.view, "lookout", "There's a lookout at the top.", from: .map, asOf: opening, until: tonight + 30 * 86400), Tip(.play, "chess tables", "There are chess tables up there.", from: .map, asOf: opening, until: tonight + 30 * 86400)],
        ][name] ?? []
    }

    /// What both sides are held to. A simulator reads it where it is. On a real phone the copy for testing has it inside.
    static func shared(_ name: String) -> URL {
        let there = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../shared/\(name)").standardizedFileURL
        return FileManager.default.isReadableFile(atPath: there.path) ? there : Bundle.main.bundleURL.appending(path: name)
    }
    static let trips = try? RunnerJSON.decoder.decode(Trips.self, from: Data(contentsOf: shared("trips.json")))
    /// What the stand-in remembers: that the shop asks more for it now, that somebody else has the first time they picked, that it stopped answering, what it took a yes for on each trip, and the dish it was sent for at a real restaurant.
    struct Till { var isDearer = false, isGone = false, isAway = false, taken: [UUID: Yes] = [:], held: [UUID: RunnerNews.Booking] = [:], dish: [UUID: String] = [:], said: RunnerPay.State?, looked = 0, isOff = false }
    private static func link(_ to: RunnerNews.Link.To, _ host: String, _ path: String, by: String? = nil) -> RunnerNews.Link { .init(to: to, url: address(host, path), by: by) }
    private static func address(_ host: String, _ path: String) -> String { var parts = URLComponents(); parts.scheme = "https"; parts.host = host; parts.path = path; return parts.string! }
    /// What there is at a place besides what's in the file: a page of its own or on a service, or one evening.
    private static let found: [String: (links: [RunnerNews.Link], what: String?)] = [
        "site": ([link(.order, "luckyfold.example", "/order")], nil), "toast": ([link(.order, "www.toasttab.com", "/lucky-fold", by: "Toast")], nil),
        "resy": ([link(.table, "resy.com", "/cities/anywhere/venues/lucky-fold", by: "Resy")], nil), "luma": ([link(.spot, "luma.com", "/open-mic", by: "Luma")], nil), "night": ([], "open mic"), "reads": ([], nil),
        // Nothing to book on, and a number: one that's called, and one that takes texts.
        "call": ([], nil), "text": ([], nil),
    ]
    /// Whether that's really their yes to this on this trip, from the phone the purse belongs to.
    static func isGood(_ yes: Yes, for trip: RunnerAsk.Trip) -> Bool {
        func bytes(_ text: String) -> Data? { let plain = text.replacing("-", with: "+").replacing("_", with: "/"); return Data(base64Encoded: plain + String(repeating: "=", count: (4 - plain.count % 4) % 4)) }
        guard let key = bytes(yes.key), let sig = bytes(yes.sig).flatMap({ try? P256.Signing.ECDSASignature(rawRepresentation: $0) }), let deal = yes.deal,
              (try? P256.Signing.PublicKey(x963Representation: key))?.isValidSignature(sig, for: Data(yes.say.utf8)) == true else { return false }
        let purse = Array(SHA256.hash(data: key).prefix(16)).withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
        return purse == trip.purse && deal.trip == trip.trip && deal.items == trip.items && (trip.place.square.map { deal.shop == "square:\($0)" } ?? trip.place.site?.contains(deal.shop)) == true
    }
    /// The answer in the file, moved to this outing and to today. What the file has no trip for goes by the kind of runner.
    static func heard(_ ask: RunnerAsk, on trip: String, _ till: inout Till) -> RunnerNews? {
        guard let trips, !["silent", "real"].contains(trip) else { return nil }
        let steps = trip == "hostile" ? trips.hostile : trips.plain, found = found[trip]; var yes: Yes?
        // The plan has moved to go with its table, and there's nothing else new.
        if case .go(let t) = ask, t.yes == nil, till.held[t.trip] != nil { return heard(.news(t.trip), on: trip, &till) }
        func no(_ rule: String?, _ why: String, _ news: inout RunnerNews) { news.order.state = .refused; news.errands.append(SweetWalkCore.Errand(at: steps[0].at, did: "Order dumplings for $9.50", ok: false, rule: rule, why: why)) }
        switch ask {
        case .go(let t) where !t.items.isEmpty || t.yes != nil: if trip == "old" { return nil }; yes = t.yes.flatMap { isGood($0, for: t) ? $0 : nil }
        case .off, .stop: if trip == "gone" { return nil }
        default: break
        }
        /// How many of it they've said yes to, or are asking for.
        func many(_ id: UUID) -> Int { if case .go(let t) = ask, !t.items.isEmpty { t.items.count } else { till.taken[id]?.deal?.items.count ?? 1 } }
        let table: (what: String, starts: Date, party: Int)? = if case .go(let t) = ask, case .book(let what, let starts, let party)? = t.yes?.deal?.what { (what, starts, party) } else { nil }
        func same(_ other: RunnerAsk) -> Bool {
            switch (ask, other) { case (.go(let a), .go(let b)): a.items.isEmpty == b.items.isEmpty; case (.news, .news), (.off, .off), (.stop, .stop): true; default: false }
        }
        // This one goes quiet right when it's asked for a table.
        if case .stop = ask { till.isOff = true }
        if trip == "gone", table != nil { till.isAway = true }; if till.isAway { return nil }
        guard var news = (table != nil ? trips.table.first { $0.does == "holdIt" }?.says.first : steps.flatMap(\.says).first { same($0.ask) })?.hears else { return nil }
        let later = opening.timeIntervalSince(steps[0].at)
        if let times = news.booking?.times { news.booking!.times = times.map { $0 + later } }
        if trip == "late", news.booking != nil { news.booking!.times = [morning + 12.75 * 3600, morning + 23 * 3600] }
        // This one only reads up on places, and what's in the file is Lucky Fold's.
        if trip == "reads" { news.tips = [] }
        if let found, news.state == .back { news.order = .init(state: .none); news.links = found.links; news.booking = found.what.map { .init(state: .none, what: $0, times: [morning + 13 * 3600]) } }
        switch ask {
        case .go(let t):
            news.trip = t.trip; till.dish[t.trip] = t.place.dish
            if !t.items.isEmpty {
                let price = (till.isDearer ? 1050 : t.place.dish == friedRice.name ? friedRice.cents : news.order.cents) * t.items.count
                if yes == nil { no("r9-your-yes", "Not without your yes", &news) } else if yes!.deal!.cents != price { news.order.state = .changed } else if trip == "overweek" { no("r3-own-week", "More than you let it spend in a week", &news) }
                else if let had = till.taken[t.trip], had != yes { no("r3-one-order", "One order a trip", &news) } else { till.taken[t.trip] = yes }
                news.order.cents = price
            }
            if let table {
                let isGone = trip == "taken" && !till.isGone; till.isGone = true
                if yes == nil || isGone {
                    news.booking = .init(state: .refused, what: table.what, times: [morning + 13.25 * 3600, morning + 14.25 * 3600].filter { $0 != table.starts }, starts: table.starts, party: table.party)
                    news.errands.append(SweetWalkCore.Errand(at: steps[0].at, did: "Hold a table for \(table.party)", ok: false, rule: isGone ? "r3-still-free" : "r9-your-yes", why: isGone ? "That time is taken" : "Not without your yes"))
                } else { till.held[t.trip] = .init(state: trip == "unsure" ? .unsure : .booked, what: table.what, starts: table.starts, party: table.party, number: trip == "unsure" ? nil : "T7") }
            }
        case .off(let id):
            news.trip = id
            switch trip {
            case "dearer" where !till.isDearer: let all = many(id); till.isDearer = true; till.taken[id] = nil; news.order = .init(state: .changed, items: Array(repeating: news.order.items[0], count: all), cents: 1050 * all)
            case "dearer": news.order.cents = 1050
            case "unsure": news.order.state = .unsure
            case "sorry": no("r1-weather-still-ok", "The weather changed. Pick another time", &news)
            case "soldout": no("r3-known-price", "No order without a price", &news)
            // It's agreed, and nobody has bought anything yet.
            case _ where trip.hasPrefix("square"): news.order.state = .unpaid; news.order.ready = nil; news.errands.removeAll { $0.did.hasPrefix("Order") }
            default: break
            }
        case .stop(let id):
            news.trip = id; if trip == "toolate" { news.order.state = .placed }
            if trip.hasPrefix("square") { news.order.state = switch ending(on: trip, till) { case .back, .owed: .cancelled; case .kept: .placed; case .unsure: .unsure; default: .refused } }
            if let held = till.held[id] { if trip != "toolate" { till.held[id]!.state = held.state == .booked ? .cancelled : held.state } }
        case .news(let id): news.trip = id; if till.taken[id] != nil { news.order.state = .waiting }
        case .rules, .choose, .wish, .pay, .cards, .sellers, .practice, .trick, .me, .ways, .coach, .permit, .call, .hang: return nil
        }
        if trip.hasPrefix("square") { news.order.pay = true }
        // Two of it cost twice as much. A yes and a new price have said so already.
        let all = many(news.trip); if all > 1, news.order.items.count == 1 { news.order.items = Array(repeating: news.order.items[0], count: all); if case .go = ask {} else { news.order.cents *= all } }
        // What's in the file is Lucky Fold's dumplings. Our server goes on calling it what it's called on the menu, in every answer.
        if let dish = till.dish[news.trip], !news.order.items.isEmpty { news.order.items = news.order.items.map { _ in dish } }
        // The other thing on their menu has a price of its own.
        if till.dish[news.trip] == friedRice.name, news.order.state != .changed { news.order.cents = friedRice.cents * all }
        // And this has sold out since the menu was read, so there's no price for it.
        if till.dish[news.trip] == wontons.name { news.order = .init(state: .none) }
        // Whoever only had a table never had an order.
        if let held = till.held[news.trip] { news.booking = held; if till.taken[news.trip] == nil, [.waiting, .placed, .cancelled].contains(news.order.state) { news.order = .init(state: .none, items: news.order.items, cents: news.order.cents) } }
        if news.order.state == .placed, news.order.number == nil { news.order.number = "D42" }
        for i in news.errands.indices { news.errands[i].at += later }
        for i in news.tips.indices { news.tips[i].asOf += later; news.tips[i].until += later }
        news.order.ready = news.order.ready.map { $0 + later }
        return news
    }

    /// Every way that paying at Square can stand, from the examples both sides are held to.
    static let examples: [RunnerPay] = {
        struct File: Decodable { struct Paying: Decodable { var pay: [RunnerPay] }; var paying: Paying }
        return (try? RunnerJSON.decoder.decode(File.self, from: Data(contentsOf: shared("runner.json"))))?.paying.pay ?? []
    }()
    /// And at a real restaurant.
    private static let theirExamples: [RunnerPay] = {
        struct File: Decodable { var pay: [RunnerPay] }
        return (try? RunnerJSON.decoder.decode(File.self, from: Data(contentsOf: shared("sellers.json"))))?.pay ?? []
    }()
    /// What the name of the runner says about paying: `square-late` is `late`.
    private static func named(_ kind: String) -> RunnerPay.State? { kind.split(separator: "-").last.flatMap { RunnerPay.State(rawValue: String($0)) } }
    /// What came of calling it off. Whatever was paid goes back, unless the runner's name says something else.
    private static func ending(on kind: String, _ till: Till) -> RunnerPay.State { if let named = named(kind), [.back, .kept, .owed, .unsure].contains(named) { named } else { till.said == .paid || named(kind) == .paid ? .back : till.said ?? .off } }
    /// How it stands at Square. The page takes a moment to come, and then it's up to whoever is on it.
    static func paying(_ trip: UUID, on kind: String, _ till: inout Till) -> RunnerPay? {
        guard kind.hasPrefix("square") else { return nil }
        till.looked += 1; let named = named(kind), isAlone = kind == "square" && till.taken[trip]?.under != nil
        if named == .theirs { var pay = theirExamples.last { $0.state == (till.looked == 1 ? .asking : .unpaid) }; pay?.trip = trip; return pay?.moved(by: opening.timeIntervalSince(steps(at: "2026-12-27T20:30:00Z"))) }
        let state: RunnerPay.State = if till.isOff { ending(on: kind, till) } else if let said = till.said { said } else if let named, [.back, .kept, .owed].contains(named) { .paid } else if kind == "square-open" { .unsure } else if let named, named != .off { named } else { till.looked == 1 ? .asking : isAlone ? .paid : .unpaid }
        guard var pay = examples.last(where: { $0.state == state && $0.test == (isAlone && [.asking, .paid].contains(state) ? true : nil) && ($0.link != nil || state != .unsure || kind != "square-open" || till.isOff) }) else { return nil }
        if state == .unsure, kind != "square-open" || till.isOff { pay.link = nil; pay.until = nil }
        // They set off at half past eight in the file, and it's eleven here.
        let later = opening.timeIntervalSince(steps(at: "2026-12-23T20:30:00Z")); pay.trip = trip
        return pay.moved(by: later)
    }
    private static func steps(at time: String) -> Date { (try? Date(time, strategy: .iso8601)) ?? opening }

    /// Food at midday first, then whatever's near.
    static func advice(on note: Note) -> Advice {
        func good(_ p: Note.Place) -> Int { (p.kind.isFood && p.part == .midday ? 0 : 4) + (p.far == .short ? 0 : p.far == .middle ? 1 : 2) }
        return Advice(order: note.places.indices.sorted { (good(note.places[$0]), $0) < (good(note.places[$1]), $1) }.map { $0 + 1 }, because: [.kind, .part])
    }

    @MainActor static func model(_ arguments: [String], tongue: Tongue = .phone, degrees: Degrees = .phone) -> StallModel? {
        func value(_ name: String) -> String? { Self.value(name, arguments) }
        guard let scene = value("-staged") else { return nil }
        let person = (value("-account") ?? (doors.contains(scene) ? "out" : nil)).map { PretendAccount($0, ways: value("-ways")) }, runs = value("-runner") ?? orders[scene] ?? (Elsewhere.told.contains(scene) ? "reads" : person?.runs)
        let speed = value("-speed").flatMap(Double.init) ?? 1, launch = Date.now, start = value("-ago").flatMap(Double.init).map { launch - $0 * 60 } ?? (Elsewhere(scene)?.opening ?? opening)
        let wall = Want("a climbing wall", .place, joy: climbing.id, search: "climbing gym")!
        let pick = [lemons, dumplings, maya, pond, bread, wall].first { want in value("-want").map { want.words.contains($0) } ?? false } ?? (ahead[scene]?.isEvent == true || value("-want") == "music" ? music.want(for: music.kinds[0])! : orders[scene] != nil ? dumplings : lemons)
        let company = value("-with") ?? ahead[scene]?.company
        let trouble: Trouble? = scene == "location" ? .noLocation : scene == "lost" ? .noFix : nil
        // `-keep` saves like the real app does, so a test can quit and come back.
        let vault = value("-keep").map { Vault(url: URL.temporaryDirectory.appending(path: "\($0).json")) }
        let kept = vault?.load(); var till = Till(), stall = kept ?? stall(scene, start, pick, company, runs: runs, isAsked: !arguments.contains("-unasked"), hasSite: !arguments.contains("-nosite"), turns: value("-sky"), &till)
        if stall.run?.hasNewPrice == true { till.isDearer = true }
        let memory = PretendWorld.Memory(till)
        if let way = value("-way").flatMap(Pay.init(rawValue:)) { stall.rules.pay = way }
        // `-ahead off` is somebody who has turned ordering ahead off, and `-ahead new` somebody who hasn't said yet. The others who have been here for a while have it on.
        if let ahead = value("-ahead") { if ahead == "on" { stall.rules.week = 1500 } else { stall.rules.ordersAhead = ahead == "off" ? false : nil } }
        if let most = value("-week").flatMap({ Int($0) }) { stall.rules.week = most * 100 }
        // `-spent 50` is somebody whose helper has ordered for that much this week.
        if let spent = value("-spent").flatMap({ Int($0) }) { stall.spend(cents: spent * 100, at: start - 86400) }
        // Only with `-peek` it's the first suggestion ever, which turns a little by itself, and so does its back.
        if !arguments.contains("-peek") { stall.showItsBack(); stall.showTheWayBack() }
        if arguments.contains("-few") { for want in stall.wants where want.joy != nil { stall.remove(want.id) } }
        if arguments.contains("-wishes") { for name in ["Two Scoops", "Heron Pond"] { if let place = PretendWorld.places.first(where: { $0.name == name }) { stall.save(SavedPlace(place.spot, added: start)) } } }
        if arguments.contains("-along") { stall.go(withFriend: true) }
        // Whoever isn't signed in with `-account` is a guest. They've read the one word about it that comes up by itself, unless they're `-unasked`.
        if person != nil, !arguments.contains("-unasked") { stall.passSignIn() }
        if person?.hasGoogle == true { stall.cameThrough(.google) }
        // Whoever practices has said yes to who reads a trick of their own. `-unasked` is before that.
        if value("-practice") != nil, !arguments.contains("-unasked") { stall.getHelp(true) }
        // With `-calendar yes` they've also said which reminders they want. `allowed` is whoever has told iOS yes and hasn't said that yet.
        if value("-calendar") == "yes", stall.reminds == nil { stall.remind(Reminds(before: true, there: true)) }
        if let often = value("-rhythm") { stall.setRhythm(Rhythm(times: Int(often)), now: start, calendar: calendar) }
        for figure in Figure.allCases where [figure.rawValue, "both"].contains(value("-shows")) { stall.show(figure, true) }
        // Whoever's been here for weeks has left the question about Health twice, so a scene opens on its own board and the question is on Profile. After their next walk it comes up.
        if value("-health") != nil, kept == nil, stall.plan == nil { switch stall.phase { case .walking, .paid, .asking: break; default: for _ in 0..<2 { stall.cameUp(.health, byItself: true) } } }
        let own = value("-calendar"), jotter = own.map { Jotter(isOpen: $0 == "open", sheet: StandInEvent.offer) }, phone = StandInPhone(own, jotter)
        let model = StallModel(stall: stall, vault: vault, crew: crew(arguments, start), health: health(arguments), shop: shop(value("-shop"), start), tongue: tongue, degrees: degrees, clock: { start + Date.now.timeIntervalSince(launch) * speed }) { PretendWorld(trouble: trouble, rain: scene == "weather", turns: value("-sky"), on: busy(value("-busy"), on: morning), phone: phone, empty: scene == "nearby" || arguments.contains("-nowhere"), slow: scene == "looking", reads: scene == "found", late: value("-late").flatMap(Double.init) ?? 0, isOpen: arguments.contains("-answers"), runs: runs, ahead: start.timeIntervalSince(launch), isFar: arguments.contains("-far"), cantCall: arguments.contains("-nocalls"), signal: value("-signal").flatMap(Double.init), memory: memory, elsewhere: Elsewhere(scene), person: person, print: $0) }
        person?.begin(model);
        // `-maps google,waze` acts as if those apps for maps were on the phone too, so Show the way asks which.
        model.stagedMaps = value("-maps")?.split(separator: ",").compactMap { MapsApp(rawValue: String($0)) }.filter { $0 != .apple }
        // Their real calendar only for whoever asks for it by name, on a phone, and that takes the same permission as in the app.
        model.diary = own == "phone" ? Witness() : jotter; (model.agenda, model.bell, model.alarm) = (phone, phone, phone)
        // With `-cheer` the color of a walk fills the screen after it, as it does in the app.
        model.isCheerful = arguments.contains("-cheer")
        if let name = value("-frames") { Frames.shared.start(name) }
        // `-stutter` holds everything up on purpose, so a measurement that finds nothing can show that it would have.
        if arguments.contains("-stutter") { Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in Thread.sleep(forTimeInterval: 0.1) } }
        // `-clear` takes out what an earlier walk may have left behind, and does nothing else in there.
        if let own = model.diary as? Witness { Task { if arguments.contains("-clear") { await own.clear() } else if !own.isOpen, await own.ask() { _ = await model.askForCalendar() } } }
        if ["cancel", "onlythey", "calloff"].contains(scene) { model.changeOfPlan() }
        // After "paid", once they're done and the next walk has been worked out.
        if scene == "soon" { Task { await model.wake(); for _ in 0..<100 where model.worked == nil { try? await Task.sleep(for: .milliseconds(50)) }; model.say(.sweet); model.doneAsking() } }
        // `-link sams` is a friend's link that has opened it, and `-link own` the one they'd give away themselves.
        if let whose = value("-link"), let book = model.circle {
            var link = URLComponents(); (link.scheme, link.host, link.fragment) = ("sweetwalk", "friend", whose); let theirs = link.url!
            // A guest's waits until they've signed in, as it does in the app.
            if model.stall.isHeldBack { model.invitation = theirs } else { Task { if whose == "own" { await book.getLink() }; await book.open(whose == "own" ? book.link ?? theirs : theirs) } }
        }
        // Nobody wants to wait long to see that nobody answers.
        if ["gone", "old"].contains(runs) { model.moment = .seconds(0.05) }
        // Long enough to be seen by a test that has to start the app first.
        if scene == "found" { model.patience = .seconds(6) }
        return model
    }

    /// See `-health`. What nobody has walked is never put into the Health of a phone, only into a simulator's.
    static func health(_ arguments: [String]) -> (any Health)? {
        if value("-health", arguments) == "real", ProcessInfo.processInfo.environment["SIMULATOR_UDID"] != nil { return AppleHealth.mine }
        return Logbook(value("-health", arguments))
    }
    /// "13.5" is an hour from half past one on, and "11-13" is two from eleven.
    private static func shop(_ said: String?, _ now: Date) -> Kiosk? {
        guard let said else { return nil }
        func plus(_ state: Plus.State = .on, _ days: Double = 20, renews: Bool = true, isFree: Bool = false, isShared: Bool = false) -> Plus { Plus(state, until: now + days * 86400, renews: renews, isTrial: isFree, isShared: isShared, heard: now, price: Kiosk.month.price) }
        let used = PlusOffer(Kiosk.month.price, free: nil), after = plus(.on, 3, isFree: true)
        let has: Plus? = switch said { case "free": after; case "paid": plus(); case "canceled": plus(renews: false); case "grace": plus(.grace, 6); case "declined": plus(.declined, -1); case "over": plus(.over, -1, renews: false); case "refunded": plus(.refunded); case "family": plus(isShared: true); default: nil }
        return Kiosk(said == "silent" ? nil : has.map(PlusNews.plus) ?? .nothing, offered: said == "silent" ? nil : has != nil || said == "used" ? used : Kiosk.month, after: said == "used" || has != nil ? plus(.on, 30) : after, restores: has.map(PlusNews.plus) ?? .nothing, isPlay: said == "play")
    }
    static func busy(_ said: String?, on morning: Date) -> [DateInterval] {
        (said ?? "").split(separator: ",").compactMap { one in
            let ends = one.split(separator: "-").compactMap { Double($0) }; guard let from = ends.first else { return nil }
            return DateInterval(start: morning + from * 3600, end: morning + (ends.count > 1 ? ends[1] : from + 1) * 3600)
        }
    }

    /// Four made-up friends, unless it says something else: `-friends nobody`, or any other town in StandIn.swift. With `-nofriends` it's what people get, which is none at all.
    static func crew(_ arguments: [String], _ now: Date) -> (any Crew)? {
        arguments.contains("-nofriends") ? Friends.crew(in: .released) : StandIn(value("-friends", arguments).flatMap(StandIn.Town.init) ?? .all, now: now, calendar: calendar, takes: .milliseconds(200), meet: now == opening ? morning + 12.75 * 3600 : now + 4500)
    }

    private static func outing(_ w: Want, _ day: Date, _ hour: Double = 12.5, _ who: String? = nil) -> Outing {
        let place = PretendWorld.places.first { $0.query == w.search } ?? PretendWorld.places.first { w.words.contains($0.word) } ?? PretendWorld.places[5], leave = calendar.startOfDay(for: day) + hour * 3600
        var o = Outing(want: w, company: who, spot: place.spot, leave: leave, hour: Sky.Hour(start: leave, end: leave + 3600, tempF: 61, windMph: 5, rainPct: 5))
        o.outlook = .init(asked: day, mayOrder: true)
        o.trail = place.trail; o.tips = tips(at: place.name)
        return o.hasDoor ? with(usual(from: day), o, day) : o
    }

    /// What every made-up place with a door says about itself, unless a board is about that: open from seven in the morning until ten at night. A stage opens at five and has music until late. Whoever says nothing isn't suggested.
    private static func usual(from first: Date, isStage: Bool = false) -> [String: Any] {
        func clock(_ day: Int, _ hour: Double) -> String { String((calendar.date(byAdding: .day, value: day, to: calendar.startOfDay(for: first))! + hour * 3600).formatted(Date.ISO8601FormatStyle(timeZone: .current)).prefix(16)) }
        return ["hours": ["by": "site", "open": (0..<8).map { [clock($0, isStage ? 17 : 7), clock($0, isStage ? 23.5 : 22)] }]]
    }
    static func usual(_ ask: CardAsk, isSold: Bool = false) -> CardNews? {
        let day = day(opening)
        return (try? JSONSerialization.data(withJSONObject: ["cards": ask.places.map { usual(from: opening, isStage: $0.name == "The Cellar").merging(["read": day]) { $1 }.merging(isSold && $0.name == "Lucky Fold" ? onTheirMenu : [:]) { $1 } }])).flatMap { try? RunnerJSON.decoder.decode(CardNews.self, from: $0) }
    }
    private static func day(_ date: Date) -> String { date.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day()) }
    /// Only a look can put a card on a walk, so one that's made here is read the way a saved one is.
    private static func with(_ card: [String: Any], _ o: Outing, _ now: Date) -> Outing {
        let day = day(now), card = card.merging(["day": day, "read": day, "ways": [Any]()]) { mine, _ in mine }
        guard let plain = try? RunnerJSON.encoder.encode(o), var all = try? JSONSerialization.jsonObject(with: plain) as? [String: Any] else { return o }
        all["card"] = card
        return (try? JSONSerialization.data(withJSONObject: all)).flatMap { try? RunnerJSON.decoder.decode(Outing.self, from: $0) } ?? o
    }

    /// The same place, as a real restaurant that sells through Square: with today's menu from there, and no website of its own.
    private static func sold(_ o: Outing, _ now: Date) -> Outing {
        var o = o; o.spot.site = nil; o.spot.square = "mAdeUp_-test0001"
        return with(["menu": ["isWhole": true, "by": "square", "all": [["name": "Pork dumplings", "cents": 950]]] as [String: Any], "takes": true], o, now)
    }
    private static let friedRice = (name: "Fried rice", cents: 1100), wontons = (name: "Chili crisp wontons", cents: 1050)
    /// All of that menu, the way the helper reads it out.
    private static var onTheirMenu: [String: Any] { ["menu": ["whole": true, "by": "square", "all": [["name": "Pork dumplings", "in": "Dumplings", "cents": 950], ["name": friedRice.name, "in": "Rice", "cents": friedRice.cents], ["name": wontons.name, "in": "Dumplings", "cents": wontons.cents], ["name": "Whole duck", "in": "Mains", "cents": 4800]]] as [String: Any], "takes": true] }

    /// Everything there was to choose from on that day.
    private static func choices(_ day: Date) -> [Outing] { [lemons, dumplings, pond, bread].flatMap { w in [12.5, 15].map { outing(w, day, $0) } } }

    /// Reached through the same steps a person takes, so a staged screen can't show a state the app never gets into.
    private static func stall(_ scene: String, _ now: Date, _ want: Want, _ company: String?, runs: String?, isAsked: Bool, hasSite: Bool, turns: String?, _ till: inout Till) -> Stall {
        var random = SplitMix(7)
        func talk(_ s: inout Stall) {
            var looks = 0
            while let runs, let next = s.toSay {
                // It would be asked again every two seconds. Here twice is enough to see a page come.
                if case .pay(let trip) = next { looks += 1; guard looks < 3, let told = paying(trip, on: runs, &till) else { return }; s.hear(told); continue }
                let ask = s.withPurse(next, now: now); guard let news = heard(ask, on: runs, &till) else { return }; s.print(ReceiptLine(at: now, to: "Your helper", sent: Outside.line(for: ask))); s.hear(news, to: ask, now: now, calendar: calendar) }
        }
        /// The tap on the price.
        func order(_ s: inout Stall, with pens: any Pens = pens) { if let deal = s.deal { s.haveItReady(deal, pens: pens, now: now) }; talk(&s) }
        func say(_ s: inout Stall, _ shout: Shout, _ then: Date) { s.say(shout, now: then, calendar: calendar) }
        if let elsewhere = Elsewhere(scene) { return elsewhere.stall(now) }
        if scene == "first" || scene == "asking" {
            var s = Stall(now: now, secret: 7)
            guard scene == "asking" else { return s }
            s.welcome(); s.add(dumplings); s.look(now: now, calendar: calendar); s.found(.success([outing(dumplings, now)]), now: now, calendar: calendar, using: &random)
            s.yes(now: now, calendar: calendar); s.setOff(now: now); s.arrive(now: now, calendar: calendar); say(&s, .sweet, now)
            return s
        }
        // The first morning of somebody who typed what gets them out.
        if scene == "typed" {
            var s = Stall(now: now, secret: 7); let birds = Joy("Bird watching", Joy.known("bird watching")!)!
            s.welcome(); s.answerJoys(now: now); s.enjoy(birds, birds.kinds); s.add(dumplings); s.trade([Swap("scrolling")], calendar: calendar); s.look(now: now, calendar: calendar)
            // The pond or the park, whichever comes up. The pond has the heron.
            for _ in 0..<400 { var today = s; today.found(.success(s.wants.map { outing($0, now) }), now: now, calendar: calendar, using: &random); if today.current?.spot.name == "Heron Pond" { return today } }
        }
        if let halfway = setup[scene] {
            var s = Stall(now: now, secret: 7); s.meet(); s.reach(halfway.rawValue)
            if ["tiles", "skipped"].contains(scene) || scene.hasPrefix("how") { return s }
            s.add(dumplings); s.enjoy(music, music.kinds)
            if scene == "instead" { s.trade([Swap(Swap.orderingIn)], calendar: calendar) } else if ![.out, .wantsGoal, .goals].contains(halfway) { s.aim(for: [.orderLess], calendar: calendar) }
            return s
        }
        // Somebody with one thing on their list, and there's one place for it. With `-want` it's another.
        if scene == "lemons" { var s = Stall(now: now, secret: 7); s.welcome(); s.answerJoys(now: now); s.add(want); s.look(now: now, calendar: calendar); return s }
        // Somebody who skipped every question.
        if scene == "bare" { var s = Stall(now: now, secret: 7); s.welcome(); s.answerJoys(now: now); return s }
        var s = Stall(now: now - 40 * 86400, secret: 7)
        for w in [lemons, dumplings, maya, pond, bread] { s.add(w) }
        s.welcome()
        if runs != nil, isAsked { s.getHelp(true) }
        for joy in [climbing, music] { s.enjoy(joy, joy.kinds) }
        // They thought of dumplings again last, so that's the first thing the start board offers.
        s.remove(dumplings.id); s.add(dumplings)
        s.answerJoys(now: now - 39 * 86400); s.rules.pay = .either; s.rules.week = 1500
        s.aim(for: [.outFiveDays, .orderLess, .withAFriend], numbers: [.outFiveDays: 5], calendar: calendar)
        s.trade([Swap("ordering in", around: 12), Swap("scrolling"), Swap("TV")], calendar: calendar)
        let wall = s.wants.first { $0.search == "climbing gym" }!, book = Want("a used bookshop", .place)!
        // The last few weeks: out most days, one the weather took, one a pass covered, one no, and up to yesterday twelve in a row.
        let past: [(Want, Double, String?)] = [(bread, 12.5, nil), (dumplings, 12.5, nil), (pond, 15, nil), (lemons, 12.5, nil), (wall, 12.5, nil), (dumplings, 15, "Maya"), (book, 15, "Sam")]
        for back in stride(from: 26, through: 1, by: -1) {
            let i = 26 - back, (w, hour, who) = past[i % past.count], day = calendar.startOfDay(for: now) - Double(back) * 86400 + hour * 3600
            if back == 9 { s.stayIn(on: day, calendar: calendar); continue }
            if [15, 16].contains(back) || back == 7 && scene != "two" { continue }
            let o = outing(w, day, hour, who)
            s.look(now: day, calendar: calendar)
            if back == 1 { _ = s.askForHelp(.success(choices(day)), now: day, calendar: calendar, using: &random) }
            s.found(.success([o]), now: day, calendar: calendar, using: &random)
            if back == 23 { s.no(.tooFar, now: day, calendar: calendar); continue }
            s.yes(now: day, calendar: calendar)
            // One they had planned and didn't get to.
            if back == 7 { s.wake(now: day + 4 * 3600, calendar: calendar); continue }
            s.setOff(now: day); s.arrive(now: day + Double(o.minutes) * 60, calendar: calendar)
            if w == pond, let heron = o.tips.first { s.saw(heron, true) }
            say(&s, [.sweet, .neededThat, .worthIt, .sweet, .soggy][i % 5], day + 3600); s.tookItsPlace(i % 4 != 1, now: day + 3600)
        }
        for line in [("Apple Maps", "Looked for \u{201C}bookshop\u{201D} near you"), ("Apple Maps", "Asked how long it takes to get to 3 of them"), ("US weather service", "Asked for the forecast around 45.52,-122.68")] { s.print(ReceiptLine(at: now, to: line.0, sent: line.1)) }
        if scene == "start" { return s }
        if scene == "now" { s.look(for: .minutes(s.rules.longestWalk, .now), now: now, calendar: calendar); return s }
        if scene == "results" { s.look(for: .minutes(25, .soon), now: now, calendar: calendar); return s }
        if scene == "ways" { s.look(for: .want(Want("a park", .place)!), now: now, calendar: calendar); return s }
        if scene == "nothing" { s.look(for: .minutes(25, .soon), now: now, calendar: calendar); s.found(.failure(.init(why: .time)), now: now, calendar: calendar, using: &random); return s }
        if ["location", "lost", "weather"].contains(scene) { s.look(now: now, calendar: calendar); return s }
        s.look(now: now, calendar: calendar)
        if ["looking", "found"].contains(scene) { return s }
        if scene == "nearby" { s.found(.failure(.init(why: .nearby)), now: now, calendar: calendar, using: &random); return s }
        if scene == "helped" || scene == "alone" {
            let found = choices(now)
            if let note = s.askForHelp(.success(found), now: now, calendar: calendar, using: &random) {
                s.print(ReceiptLine(at: now, to: Outside.reader(of: .choose(note)), sent: Outside.line(for: .choose(note))))
                if scene == "helped" { s.hear(advice(on: note), to: note) }
            }
            // After a month of answers the advice doesn't always win. This is one of the days it does.
            for _ in 0..<400 { var today = s; today.found(.success(found), now: now, calendar: calendar, using: &random); if (today.current?.why != nil) == (scene == "helped") { return today } }
        }
        // At the real time, 12:30 may be long gone, and the app rightly moves on to the next day. So then it's an hour from now.
        // In "early" it's for tomorrow noon, which is too far off for a yes to an order.
        let hour = scene == "early" ? 36.5 : now == opening ? 12.5 : now.timeIntervalSince(calendar.startOfDay(for: now)) / 3600 + 1
        var o = outing(want.words == wall.words ? wall : want, now, hour, company); if !hasSite { o.spot.site = nil }
        if runs == "square-theirs" { o = sold(o, now) }
        if ["call", "text"].contains(runs) { o = with(usual(from: now).merging(["call": ["by": "site", "number": ["503", "555", "0142"], "texts": runs == "text"] as [String: Any]]) { $1 }, o, now) }
        if turns == nil { s.found(.success([o]), now: now, calendar: calendar, using: &random) } else {
            o.outlook?.asked = now - 7200
            if let up = s.pick(.up([o], beside: [[outing(bread, now, 12.75)], [outing(pond, now, 16)]]), now: now, calendar: calendar, using: &random) { s.putUp(up, now: now) }
        }
        if runs != nil { s.sendRunner(); talk(&s) }
        if scene == "offer" || scene == "better" { return s }
        if scene == "closer" { s.better(.tooFar, now: now, calendar: calendar); return s }
        if scene == "declined" { s.no(nil, now: now, calendar: calendar); return s }
        s.yes(now: now, calendar: calendar); if ["going", "early"].contains(scene) { return s }
        // Something for later on as well.
        if scene == "two" { s.look(for: .want(bread), now: now, calendar: calendar); s.found(.success([outing(bread, now, hour + 5.5)]), now: now, calendar: calendar, using: &random); s.yes(now: now, calendar: calendar); return s }
        if scene == "together" { s.ask(Friend(id: "a1", name: "Maya", picture: 2), now: now, calendar: calendar); return s }
        if let step = ahead[scene] {
            if let to = step.opened, let link = s.run?.news?.links?.first(where: { $0.to == to }), let page = Page(link, for: o.spot) { s.opens(page); if let did = step.then { s.tells(to, did) } }
            else if let to = step.opened, case .ask(let page, let seat)? = s.ahead(now: now) { s.opens(page); if step.waits { s.waits(for: to) }; if step.then == true { s.has(to, seat, now: now, calendar) } }
            if step.isOrdered { order(&s) }
            if step.holds, let open = s.openings(now: now) { s.hold(open.deal(at: step.isOrdered ? open.times.last! : open.first(from: o.arrive), for: company == nil ? 1 : 2), pens: pens, now: now); talk(&s) }
            if step.isOut { s.setOff(now: now - value(ofWalk: Double(o.minutes)) * 60); talk(&s) }
            if step.isOff { s.changeOfPlan(now: now); talk(&s) }
            return s
        }
        if scene == "unsigned" { order(&s, with: NoPens()); return s }
        if let square = square[scene] { order(&s); s.setOff(now: now); talk(&s); if square.isOff { s.changeOfPlan(now: now); talk(&s) }; return s }
        if let theirs = theirs[scene] {
            order(&s); s.setOff(now: now); talk(&s); if theirs.isOpened, let page = s.run?.checkout(now: now) { s.opens(page) }
            if theirs.isOver, let trip = s.run?.id { s.tells(.order, nil); s.hear(RunnerPay(trip: trip, state: .late, cents: 950)) }
            if theirs.isOff { s.changeOfPlan(now: now); talk(&s) }; return s
        }
        order(&s); if ["waiting", "overweek"].contains(scene) { return s }
        if scene == "dropped" { s.changeOfPlan(now: now); talk(&s); return s }
        // Whoever is there by now has been under way for as long as it takes.
        s.setOff(now: now - (["paid", "soon", "swapped", "counter"].contains(scene) ? Double(o.minutes) : scene == "nearly" ? Double(o.minutes) - 1 : value(ofWalk: Double(o.minutes))) * 60); talk(&s); if ["walking", "cancel", "dearer", "refused", "soldout", "unsure", "noword", "nearly"].contains(scene) { return s }
        if ["calledoff", "toolate", "cancelled"].contains(scene) { s.changeOfPlan(now: now); talk(&s); return s }
        s.arrive(now: now, calendar: calendar); if scene == "counter" { return s }
        // They've had what was waiting for them, and now it's about the walk.
        s.hasIt(true, now: now, calendar: calendar); if ["paid", "soon"].contains(scene) { return s }
        // "swapped"
        s.pick(.sweet); s.tookItsPlace(true, now: now)
        return s
    }
    /// A phone that can't sign.
    private struct NoPens: Pens { struct No: Error {}; func new() throws -> any SweetWalkCore.Pen { throw No() }; func pen(from saved: Data) throws -> any SweetWalkCore.Pen { throw No() } }
    /// Staged walks start a third of the way in, unless `-fresh` asks for the beginning.
    private static func value(ofWalk minutes: Double) -> Double { ProcessInfo.processInfo.arguments.contains("-fresh") ? 0 : (minutes * 0.39).rounded() }
}

extension Staged {
    /// Twelve past three on the first day of somebody who wants dumplings instead of ordering in, when things aren't quite what they asked for. This town has a sky and a calendar of its own.
    /// It rains tomorrow. The day after is free around eleven, and the one after that in the afternoon.
    /// `after-dark` starts at twenty past nine instead, when it's dark on every day of the year. On `not-now` somebody wants to go now and is busy in twenty minutes.
    /// `late` is the start board at seventeen past nine, dark and past the hour they want to be home by. `wet-evening` is the one at ten past four, and it rains from six.
    /// On the three with a flood the coast is under a warning from six until noon: `flood` is ten past nine that morning, `flood-night` nine minutes to three before it, and `flood-tomorrow` the afternoon before.
    /// In the ones in `told` the places say something about themselves, or don't. On `all-shut` somebody wants dumplings right now, and on `open-instead` good coffee is on their list too. On `shut-after-all` and `gone-after-all` it's news about a plan from this morning. On `two-fit` somebody typed something that means three kinds of place, and one of them is shut.
    /// On `show-next` somebody has typed "live music" for right now. They're home by eight, before it's dark, and the next one plays tomorrow evening. On `show-day` nobody says at what time tomorrow. On `no-times` somebody has typed "movies", and nobody knows what the theater near them shows or when it's open.
    struct Elsewhere: Sendable {
        static let scenes = ["close-by", "bit-farther", "next-time", "after-dark", "heads-up", "stay-in", "went-anyway", "look-outside", "not-now", "next-walk", "late", "wet-evening", "flood", "flood-night", "flood-tomorrow"] + told
        static let told = ["all-known", "nobody-knows", "without-it", "all-shut", "open-instead", "show-tonight", "show-next", "show-day", "no-times", "shut-after-all", "gone-after-all", "two-fit"]
        private var isFlood: Bool { scene.hasPrefix("flood") }
        private var isUp: Bool { scene == "late" || scene == "wet-evening" || isFlood }
        private var isNext: Bool { scene == "show-next" || scene == "show-day" }
        var opening: Date {
            let (hour, minute) = switch scene { case "after-dark": (21, 20); case "late": (21, 17); case "wet-evening": (16, 10); case "flood": (9, 10); case "flood-night": (2, 51); default: (15, 12) }
            return morning + Double(hour * 3600 + minute * 60)
        }
        static let coffee = Want("good coffee", .food)!, stage = Want("live music", .place)!, movies = Want("movies", .place)!, view = Want("the view at sunset", .place)!
        /// Somebody typed this for Lucky Fold. A place they ask for by name comes up although nobody knows its hours.
        static let typed = Want("the Lucky Fold", .place)!
        static let odd = Want("something weird", .place)!
        static var slick: Sky.Alert { .init(event: "Special Weather Statement", severity: "Moderate", from: morning, until: at(1, 10), headline: "SLICK SPOTS DEVELOPING LATE TONIGHT INTO TOMORROW MORNING") }
        static var windy: Sky.Alert { .init(event: "Wind Advisory", severity: "Moderate", from: morning, until: at(0, 18), headline: "WIND ADVISORY REMAINS IN EFFECT UNTIL 6 PM THIS EVENING") }
        static func flood(on day: Int) -> Sky.Alert { .init(event: "Coastal Flood Warning", severity: "Severe", from: at(day, 6), until: at(day, 12), headline: "COASTAL FLOOD WARNING IN EFFECT FROM 6 AM TO NOON") }
        private static func at(_ day: Int, _ hour: Double) -> Date { calendar.date(byAdding: .day, value: day, to: morning)! + hour * 3600 }

        let scene: String
        init?(_ scene: String) { guard Self.scenes.contains(scene) else { return nil }; self.scene = scene }

        var places: [PretendWorld.Somewhere] {
            /// Down the same streets as one everybody knows.
            func place(_ query: String, _ name: String, _ minutes: Int, like other: String) -> PretendWorld.Somewhere { var it = PretendWorld.places.first { $0.name == other }!; it.query = query; it.name = name; it.minutes = minutes; return it }
            func query(_ want: Want) -> String { Lookup.rules(for: want).query }
            return switch scene {
            // They've said 25 minutes. Up to ten more is a bit farther, and then what they asked for comes first.
            case "close-by", "bit-farther": [place(query(dumplings), "Lucky Fold", scene == "close-by" ? 38 : 34, like: "Lucky Fold"), place("noodles", "Elm Street Noodles", 14, like: "Second Chapter"), place("park", "Heron Park", 9, like: "Kite Hill")]
            case "next-time": [place(query(bread), "Crumb & Sons", 9, like: "Crumb & Sons"), place(query(Self.coffee), "Small Hours", 12, like: "Slow Pour")]
            case "next-walk": [place(query(dumplings), "Lucky Fold", 18, like: "Lucky Fold"), place(query(bread), "Crumb & Sons", 9, like: "Crumb & Sons"), place(query(Self.coffee), "Small Hours", 12, like: "Slow Pour")]
            case "after-dark": [place(query(dumplings), "Lucky Fold", 14, like: "Lucky Fold"), place(query(Self.stage), "The Cellar", 12, like: "Second Chapter")]
            case "all-known", "without-it", "shut-after-all", "gone-after-all": [place(query(dumplings), "Lucky Fold", 18, like: "Lucky Fold")]
            case "nobody-knows": [place(query(Self.typed), "Lucky Fold", 18, like: "Lucky Fold")]
            case "all-shut", "open-instead": [place(query(dumplings), "Lucky Fold", 18, like: "Lucky Fold"), place(query(dumplings), "Elm Street Noodles", 14, like: "Second Chapter")] + (scene == "all-shut" ? [] : [place(query(Self.coffee), "Slow Pour", 9, like: "Slow Pour")])
            case "show-tonight": [place(query(Self.stage), "The Cellar", 12, like: "Second Chapter")]
            case "show-next", "show-day": [place(query(Self.stage), "The Cellar", 12, like: "Second Chapter"), place("park", "Heron Park", 9, like: "Kite Hill"), place("record store", "Corner Market", 14, like: "Slow Pour")]
            case "no-times": [place(query(Self.movies), "The Lantern", 12, like: "Second Chapter"), place("park", "Heron Park", 9, like: "Kite Hill")]
            case "two-fit": [place(Venue.comicShop.search, "Second Chapter", 14, like: "Second Chapter"), place(Venue.arcade.search, "Two Scoops", 9, like: "Slow Pour"), place(Venue.museum.search, "The Cellar", 12, like: "Lucky Fold")]
            default: [place(query(dumplings), "Lucky Fold", 18, like: "Lucky Fold"), place(query(Self.view), "Heron Hill", 24, like: "Heron Park")] + (scene == "stay-in" ? [] : [place(query(Self.stage), "Small Hours", 12, like: "Small Hours")])
            }
        }
        /// What the places say about themselves, in the form both sides have agreed on. One that isn't here says nothing.
        private var said: [String: [String: Any]] {
            func clock(_ day: Int, _ hour: Double) -> String { String(Self.at(day, hour).formatted(Date.ISO8601FormatStyle(timeZone: .current)).prefix(16)) }
            func open(_ from: Double, _ to: Double, by: String = "site", on days: Range<Int> = 0..<7) -> [String: Any] { ["hours": ["by": by, "open": days.map { [clock($0, from), clock($0, to)] }]] }
            func sells(_ dishes: [(String, Int)]) -> [String: Any] { ["menu": ["whole": true, "all": dishes.map { ["name": $0, "in": "From the kitchen", "cents": $1] }]] }
            func both(_ some: [String: Any]...) -> [String: Any] { some.reduce(into: [:]) { $0.merge($1) { $1 } } }
            let show: [String: Any] = ["name": "Jo & the Slow Dogs", "starts": clock(0, 20), "ends": clock(0, 22), "cents": 1500]
            return switch scene {
            case "all-known": ["Lucky Fold": both(open(11, 21.5), sells([("Pork dumplings", 950), ("Fried rice", 1100)]))]
            case "without-it": ["Lucky Fold": both(open(11, 21.5), sells([("Fried rice", 1100), ("Hot and sour soup", 700)]))]
            case "all-shut", "open-instead": ["Lucky Fold": open(17, 22), "Elm Street Noodles": open(11, 21, on: 1..<7), "Slow Pour": open(7, 18, by: "map")]
            case "show-tonight": ["The Cellar": both(open(18, 23.5), ["on": ["whole": true, "by": "site", "all": [show]]])]
            case "show-next": ["The Cellar": both(open(18, 23.5), ["on": ["whole": true, "by": "site", "all": [["name": "Jo & the Slow Dogs", "starts": clock(1, 19 + 5.0 / 6), "ends": clock(1, 21.5), "cents": 1500]]]]), "Corner Market": open(10, 19)]
            case "show-day": ["The Cellar": both(open(18, 23.5), ["on": ["whole": true, "by": "site", "all": [["name": "Jo & the Slow Dogs", "starts": String(clock(1, 0).prefix(10)), "allDay": true, "cents": 1500]]]]), "Corner Market": open(10, 19)]
            case "shut-after-all": ["Lucky Fold": open(11, 21.5, on: 1..<7)]
            case "two-fit": ["Second Chapter": open(10, 19), "Two Scoops": open(11, 22), "The Cellar": open(9, 12)]
            case "gone-after-all": ["Lucky Fold": both(open(11, 21.5, on: 0..<0), ["still": ["is": "gone", "by": "site"]])]
            default: [:]
            }
        }
        func cards(_ ask: CardAsk) -> CardNews? {
            let said = said, day = Self.at(0, 12).formatted(.iso8601.year().month().day()), all: [Any] = ask.places.map { said[$0.name].map { $0.merging(["read": day]) { $1 } } ?? NSNull() }
            return (try? JSONSerialization.data(withJSONObject: ["cards": all])).flatMap { try? RunnerJSON.decoder.decode(CardNews.self, from: $0) }
        }
        func sky() throws -> Sky {
            if scene == "look-outside" { throw Trouble.offline }
            let temps = [47.0, 48, 44, 48, 46, 47, 45], alerts = ["heads-up": [Self.slick], "stay-in": [Self.windy], "went-anyway": [Self.windy], "flood": [Self.flood(on: 0)], "flood-night": [Self.flood(on: 0)], "flood-tomorrow": [Self.flood(on: 1)]][scene] ?? []
            return Sky(hours: (0..<156).map { let day = $0 / 24, start = morning + Double($0) * 3600; return .init(start: start, end: start + 3600, tempF: temps[day], windMph: 5, rainPct: day == 1 && !alerts.isEmpty && !isFlood || scene == "wet-evening" && day == 0 && $0 >= 18 ? 80 : 5) }, alerts: alerts)
        }
        var busy: [DateInterval] {
            func from(_ start: Date, _ end: Date) -> DateInterval { DateInterval(start: start, end: end) }
            return switch scene {
            case "next-time": [from(morning, Self.at(1, 8.3)), from(Self.at(1, 9.4), Self.at(6, 0))]
            case "not-now": [from(Self.at(0, 15.5), Self.at(0, 16.25))]
            case "stay-in": [from(Self.at(2, 0), Self.at(2, 10.9)), from(Self.at(2, 12.1), Self.at(3, 15.4))]
            default: []
            }
        }
        /// Up to where the app takes over, by the same steps a person takes. So these open on LOOKING, and what comes after it is what the app makes of it.
        func stall(_ now: Date) -> Stall {
            var s = Stall(now: now - 4 * 86400, secret: 7), random = SplitMix(7); s.rules.week = 1500
            // Home by five. After dark is fine with them, so the sunset is too. On the evening it isn't, they're up until eleven.
            s.rules.latestHour = scene == "after-dark" || scene == "show-tonight" ? 23 : ["not-now", "all-shut", "open-instead"].contains(scene) || isNext || isUp ? 20 : 17; s.rules.afterDark = scene != "after-dark" && scene != "late" && !isNext
            for want in ["close-by", "bit-farther"].contains(scene) ? [dumplings] : scene == "next-time" ? [bread, Self.coffee] : scene == "next-walk" ? [dumplings, bread, Self.coffee] : scene == "after-dark" ? [dumplings, Self.stage] : scene == "all-shut" ? [dumplings] : scene == "open-instead" ? [dumplings, Self.coffee] : scene == "nobody-knows" ? [Self.typed] : scene == "two-fit" ? [Self.odd] : isNext ? [dumplings] : [dumplings, Self.stage, Self.view] where scene != "stay-in" || want != Self.stage { s.add(want) }
            s.trade([scene == "next-time" ? Swap("scrolling") : Swap(Swap.orderingIn, around: 12)], calendar: calendar)
            s.welcome(); s.answerJoys(now: now)
            // Three days in a row, so there's a streak to keep.
            if scene == "stay-in" {
                for back in [3, 2, 1] {
                    let day = now - Double(back) * 86400, o = outing(dumplings, day, 15.5)
                    s.look(now: day, calendar: calendar); s.found(.success([o]), now: day, calendar: calendar, using: &random); s.yes(now: day, calendar: calendar)
                    s.setOff(now: o.leave); s.arrive(now: o.arrive, calendar: calendar); s.say(.sweet, now: o.home, calendar: calendar)
                }
                s.answerJoys(now: now - 80000)
            }
            // These begin a step before that.
            if isUp { return s }
            if Self.told.contains(scene) {
                // What the app is asked with DeepSeek picking is about something else.
                s.getsHelp = false
                if scene == "two-fit", let one = s.unread().first { s.read(one, as: Meaning(places: [.comicShop, .arcade, .museum])) }
                guard ["shut-after-all", "gone-after-all"].contains(scene) else { s.look(for: scene == "show-tonight" ? .want(Self.stage, .tonight) : isNext ? Ask.What.typed("live music", for: music.want(for: music.kinds.first)!).at(.now) : scene == "nobody-knows" ? .want(Self.typed, .soon) : scene == "no-times" ? .want(Self.movies, .soon) : scene == "two-fit" ? .want(s.wants[0], .soon) : .want(dumplings, ["all-shut", "open-instead"].contains(scene) ? .now : .soon), now: now, calendar: calendar); return s }
                let then = morning + 9 * 3600; s.look(now: then, calendar: calendar)
                if let up = s.pick(.up([outing(dumplings, then, 16)], beside: [[outing(Self.coffee, then, 15.75)]]), now: then, calendar: calendar, using: &random) { s.putUp(up, now: then) }
                s.yes(now: then, calendar: calendar); return s
            }
            s.look(for: scene == "not-now" ? .minutes(25, .now) : ["next-time", "after-dark"].contains(scene) ? .minutes(25, .soon) : nil, now: now, calendar: calendar)
            if scene == "went-anyway" { _ = s.pick(.stay([.warning(Self.windy)], now + 1080, after: []), now: now, calendar: calendar, using: &random); s.goAnyway(now: now, calendar: calendar) }
            return s
        }
    }
}
#endif
