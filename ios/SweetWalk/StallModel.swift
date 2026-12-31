import SweetWalkCore
import SweetWalkDesign
import Foundation
import Observation
import Synchronization
import UIKit

/// Connects the day's state to the real world. The rules live in `SweetWalkCore.Stall`; this only asks and passes on answers.
@MainActor @Observable final class StallModel {
    private(set) var stall: Stall { didSet { if stall != oldValue, !isLocked { vault?.save(stall); note(); putIntoHealth() } } }
    /// What's saved can't be read before the phone has been unlocked once since it was started, and iOS can wake the app before that. Until then nothing is written over it.
    @ObservationIgnored private var isLocked = false
    /// The search that's running. One that was given up on has a different number, and its answer is ignored.
    private var searching: UUID?
    var isLooking: Bool { searching != nil }
    /// Something's been chosen, and the phone is finding out what's worth it there.
    private(set) var isReadingUp = false
    /// There's nothing like it close by, so it's looking for the next best thing.
    private(set) var isLookingFurther = false
    /// They're leaving, and the phone has been asking for a moment what it's like out right now, or whether anybody's there.
    private(set) var isAtTheDoor = false
    /// Then it's only the place that nobody has heard from yet.
    private var isAskingThem = false
    /// What it says where they've just tapped, until they're off.
    var checking: String { isAskingThem ? SweetWalkCore.say("Checking if they're open.") : SweetWalkCore.say("Checking the weather first.") }
    /// Where they've typed that they are, for as long as they're after the same thing.
    @ObservationIgnored private var typed: Whereabouts?
    /// Where this look starts from, when that's something they've typed.
    private(set) var around: Whereabouts?
    /// What came of a place they've typed: it's being looked for, the map knows none by that name, or it doesn't answer.
    enum Placing { case looking, unknown, silent }
    private(set) var placing: Placing?
    /// The last day the forecast was checked only to see whether the day is free.
    private var checked: String?
    /// Whether iOS has been asked about reminders since the app was opened.
    private(set) var hasAskedToRemind = false
    /// The plan that says what there would be to hear, until they've said yes or not now.
    private var offersToRemind: Outing.ID?
    /// Joys someone typed whose kinds are still being worked out.
    private(set) var opening: Set<UUID> = []
    /// Joys the map found nowhere to go for, within reach of here.
    var scarce: Set<UUID> { stall.scarce }
    /// The runner isn't answering just now.
    private(set) var isRunnerSilent = false
    /// It hasn't answered three times in a row, so it's no longer just the Wi-Fi.
    private(set) var isRunnerGone = false
    /// What someone looks like, if they've said. Everyone else gets an icon.
    private(set) var photo: UIImage?
    /// The one switch for what takes an account: walks picked by what was learned, the helper that orders, friends in the app, and a name and a photo. The boards in `SignIn.swift` say so to a guest. Off, a guest can do all of it, and only isn't asked about the large model.
    static let guestRules = true
    private let guestRules: Bool
    /// Whoever keeps friends, in a copy that has somebody for that.
    let circle: FriendBook?
    /// Your friends. Once friends in the app take an account, a guest has none here, and the ones they had stay with whoever keeps them. Somebody who's counting on them is seen through first.
    var friends: FriendBook? { stall.isHeldBack && !stall.isCountedOn(now) ? nil : circle }
    /// Their account, in a copy that can sign them in. Nil in every other, and in practice.
    let account: AccountBook?
    /// Apple Health, in a copy that may put walks in there and on a device that has it. Nil everywhere else, and in practice.
    let health: (any Health)?
    /// Where Apple sells the paid plan, in a copy that has one to sell. Nil everywhere else, and in practice. Without it nothing here says anything about money.
    let shop: (any PlusShop)?
    /// Everything below is about a walk with one of them. See "With a friend".
    /// What was put off until the app starts anew. When it changes it's something else, and comes up again.
    private var later: Set<AnyHashable> = []
    /// The way to where a friend has asked them, and from where that was looked for. They may be somewhere else the next time.
    private(set) var ways: [Along: WayThere] = [:]
    @ObservationIgnored private var from: [Along: Here] = [:]
    @ObservationIgnored private var finding: [Along: Task<Void, Never>] = [:]
    /// How often the app has been opened. Whatever goes by where they are is looked for again then.
    private(set) var woken = 0
    /// The one they've just said yes to, until it's clear what that means for them.
    private(set) var joining: Along.ID?
    /// The one a notification was about. Whoever shows it takes it from here.
    var opens: Along.ID?
    /// A friend's link has opened the app, and whoever holds it is a guest. It waits until they've signed in, and then it's opened.
    var invitation: URL?
    /// A guest has said yes to something a friend asked, right under the notification. That takes an account, so the page about friends comes up and says so.
    var asksToSignIn = false
    @ObservationIgnored private var telling: Task<Void, Never>?
    /// Whether Apple has been asked what it calls this phone. Nil until it's known if that's any use.
    @ObservationIgnored private var letsRing: Bool?
    /// The notification that was about. Once they've signed in it's opened, so they get to what their friend has asked and not to an empty page.
    @ObservationIgnored private var rung: Ring?
    private let portrait: Portrait?
    private let world: any World
    private let phone: OnPhone?
    private let vault: Vault?
    private let clock: @Sendable () -> Date
    /// What places have said about themselves, for every look and every plan.
    private let cards = Cards()
    let calendar = Calendar.current
    var words: Words { Words(calendar: calendar, degrees: degrees, isPad: isPad, isPractice: stall.isPractice == true) }
    @ObservationIgnored var isPad = UIDevice.current.userInterfaceIdiom == .pad
    /// The way iOS writes them. That can change while the app is open.
    var degrees: Degrees
    var now: Date { clock() }

    init(stall: Stall? = nil, vault: Vault? = nil, portrait: Portrait? = nil, phone: OnPhone? = nil, crew: (any Crew)? = nil, health: (any Health)? = nil, shop: (any PlusShop)? = nil, guestRules: Bool = StallModel.guestRules, tongue: Tongue = .phone, degrees: Degrees = .phone, clock: @escaping @Sendable () -> Date = { .now }, world: (@escaping @MainActor @Sendable (ReceiptLine) -> Void) -> any World) {
        final class Door { weak var model: StallModel? }
        let door = Door()
        if stall == nil, vault?.isLocked == true { isLocked = true }
        var stall = stall ?? vault?.load() ?? Stall(now: clock(), secret: .random(in: .min ... .max))
        Tongue.current = tongue; self.degrees = degrees
        let unopened = stall.reopen(); stall.speak(tongue); stall.startsAnew()
        self.vault = vault; self.portrait = portrait; self.phone = phone; self.health = health; self.shop = shop; self.clock = clock
        let world = world { line in door.model?.stall.print(line) }, meeting = world as? any Meeting
        self.world = world; circle = (crew ?? meeting?.crew).map { FriendBook($0, plates: crew == nil ? meeting?.plates : nil) }
        let helper = (world as? any World & Runner).flatMap { $0.hasRunner ? $0 : nil }, registry = world as? any Registry
        let book = helper.flatMap { helper in registry.flatMap { all in all.signIn.map { AccountBook($0.apple, $0.web, drawer: $0.drawer, helper: helper) } } }
        self.guestRules = guestRules; Self.mark(&stall, canSignIn: book != nil, sells: shop != nil, guestRules); self.stall = stall; account = book
        door.model = self; account?.model = self
        circle?.hears = { [weak self] in self?.hear($0) }
        // Something can be bought or given back anywhere, also while the app is shut, and Apple wants to be listened to from the start.
        if let shop { Task { [weak self] in for await _ in shop.news() { await self?.readTheShop() } } }
        photo = portrait?.load()
        // One after another, so nothing they're waiting for has to stand in line behind these.
        Task { for joy in unopened { await open(joy) }; await readTheRest() }
    }

    // MARK: Looking

    func wake() async {
        // Nothing about the day waits for this, and for whoever has no friends in here it does nothing at all.
        if let friends { (ways, finding, woken) = ([:], [:], woken + 1); Task { await friends.wake(now: now); await letFriendsRing(); if friends.hasFriends, !friends.isAway { bell?.clearKnocks() } } } else if let circle { Task { await circle.rests() } }
        if let account { Task { await account.comeBack() } }
        unlock(isHere: true)
        if let health { Task { healthLeave = await health.leave(); putIntoHealth(); await count() } }
        if shop != nil { Task { await readTheShop() } }
        talkToCoach(); saysItsOff()
        // Whatever was in the way is asked about again, so nobody goes by what was known a moment ago.
        if case .closed = stall.phase { forecast = nil }
        isAway = false; isUp = true
        hasHeardIt()
        stall.isBack(); stall.wake(now: now, calendar: calendar); if !isTorn { torn = nil }; asksAboutTwo()
        if matter == .counter { wantsTheCounter = true }
        // Whoever's waiting for a suggestion doesn't wait for this as well.
        let theirs = Task { await hearWhatItMay(); await readCalendar(); keepCoachBell() }
        let isFree = !hasComeForThis && opens == nil && wants == nil; hasComeForThis = false
        if isFree { askAboutHealthAgain() }
        if stall.greet(mayLook: knowsWhere && isFree, now: now, calendar: calendar) { greets += 1; await greet() }
        else if stall.phase == .looking { await search() } else { await theirs.value; await checkPlan() }
        talk()
        // The app was closed on one of the boards at the end of a day.
        let isNew = working == nil
        if isNew { switch stall.phase { case .paid: lookAheadFromHome(); case .closed(.declined) where !stall.isCalledOff: lookAhead(from: startedFrom); default: break } }
        await checkForAFreeDay()
        await answerIfDue()
        if !isNew || working == nil { lookAheadUnasked() }
    }
    /// How often a suggestion has come up by itself since the app was started. The board it comes up on is behind the start screen, so that one goes.
    private(set) var greets = 0
    /// The one that comes up by itself on the first opening of a day. Nobody asked for it, so when there's none, or it takes too long, that's no message: the start screen is there instead.
    private func greet() async {
        isGreeting = true; defer { isGreeting = false }
        let looking = Task { await begin(nil) }; _ = await within(Look.time) { await looking.value }
        guard isGreeting, stall.ask == nil else { return }
        switch stall.phase { case .looking, .closed: leave(); default: break }
    }
    @ObservationIgnored private var isGreeting = false
    /// A notification, a link or a friend's question has opened the app, so what they came for is all that comes up. iOS may say so before the app is up or right after, and then the suggestion that's being looked for goes again without a word.
    @ObservationIgnored private var hasComeForThis = false
    func comesForThis() {
        hasComeForThis = true; guard isGreeting else { return }
        isGreeting = false; if stall.ask == nil, stall.phase == .looking { leave() }
    }
    /// Today's sign: something from the list that nobody asked for.
    func look() async { await begin(nil) }
    /// Something they asked for. Whatever they have planned stays planned. `gap` is the one in their day they've tapped, if that's how they said when.
    func look(for ask: Ask, in gap: OneDay.Open? = nil) async {
        headStart = early.flatMap { $0.what == ask.what && now.timeIntervalSince($0.began) < 120 ? $0 : nil }
        if headStart == nil { stopEarly() } else { early = nil }
        if ask.isNow {
            // It's about this minute, and so is the weather: what was asked before they were on their way to this doesn't do.
            if (forecast?.asked ?? .distantPast) < (headStart?.began ?? .distantFuture) { forecast = nil }
        }
        await go(for: ask, in: gap)
    }
    private func go(for ask: Ask, in gap: OneDay.Open?) async {
        // Something to do that's on the list is asked for whole, as all the kinds of place there are for it.
        guard let want = ask.what.want, !want.isWhole else { return await begin(ask, in: gap) }
        var kept = want; stall.whileAsking { kept = Self.keep(want, on: &$0) }
        await begin(ask.about(kept), in: gap)
        // Whoever was asked may have needed longer than anybody waits. Now there's time to write it down.
        if let joy = stall.joys.first(where: { $0.id == kept.joy }) { await open(joy) }
    }
    /// Puts what they asked for on their list while they're asking, and gives it back the way it's there. Something to do goes in with the places where it can be done.
    private static func keep(_ want: Want, on stall: inout Stall) -> Want {
        guard let id = want.joy, !stall.joys.contains(where: { $0.id == id }) else { stall.add(want); return want }
        let ready = Joy.ready.first { $0.kinds.contains(Joy.Kind(want.words, want.search ?? "")) }
        guard let joy = Joy(ready?.words ?? want.words.capitalizedFirst, ready?.kinds ?? Joy.known(want.words) ?? [], id: id), !stall.joys.contains(where: { $0.isCalled(joy.words) }) else { return want }
        stall.enjoy(joy, joy.kinds)
        return stall.wants.first { $0.joy == id && $0.words == want.words && $0.search == want.search } ?? want
    }
    /// The same question again, for another answer. If they'd asked for something better, that's still the question.
    func lookAgain() async {
        guard let wish = stall.wish else { return await begin(stall.ask, again: true) }
        switch stall.phase {
        case .closed: searching = nil; stall.again(now: now); await search()
        // What came up goes a step back first, so nothing that taught counts twice.
        case .offer where stall.canGoBack && stall.gap == nil: stall.back(now: now); await better(wish)
        default: await begin(stall.ask, again: true)
        }
    }
    /// Nothing was near, and that far is fine.
    func goFarther(to minutes: Int) async { stall.goFarther(to: minutes); await lookAgain() }
    /// They've typed where they are. It's for this look, unless they've asked for it to be kept.
    func lookAround(_ words: String, keeping: Bool) async {
        guard case .closed = stall.phase, placing != .looking, let words = Whereabouts.tidy(words) else { return }
        placing = .looking
        do {
            guard let place = try await world.place(called: words) else { placing = .unknown; return }
            placing = nil; guard case .closed = stall.phase else { return }
            typed = place; if keeping { stall.keep(around: place) }
            await lookAgain()
        } catch { placing = .silent }
    }
    func forgetWhere() { stall.keep(around: nil) }
    /// Whether that can be answered without iOS asking them first.
    private var knowsWhere: Bool { world.knowsWhere || typed != nil || stall.around != nil }
    /// Where a look starts from: what they've typed, what the phone says, or what they've told it to keep.
    private func here() async throws -> Here {
        var phone: Here?, trouble: any Error = Trouble.noFix
        // Nobody has asked for the one that comes up by itself, so iOS doesn't ask them anything for it. Then it's near the place they've told it to keep.
        if typed == nil, world.knowsWhere || !isGreeting { do { phone = try await world.here() } catch { trouble = error } }
        guard let start = stall.start(typed: typed, phone: phone?.dot) else { throw trouble }
        return Here(latitude: start.at.latitude, longitude: start.at.longitude)
    }
    /// A limit of their own goes, for this walk and no other, and then it looks once more.
    func lift(_ lift: Lift) async {
        searching = nil
        stall.lift(lift, now: now, calendar: calendar)
        talk()
        await search()
    }
    private func begin(_ ask: Ask?, again: Bool = false, in gap: OneDay.Open? = nil) async {
        searching = nil; dropNext(); placing = nil
        // Somewhere else to look from is only for the thing they typed it for.
        if !again { typed = nil; around = nil }
        // Tonight said it would be dark, or that they're busy, and they picked it.
        let lifting = gap.map(\.lift) ?? (stall.choices(at: startedFrom?.dot, busy: taken, from: ask?.when?.earliest, today: ask?.when?.earliest, now: now, calendar: calendar) + [stall.restOfToday(at: startedFrom?.dot, busy: taken, now: now, calendar: calendar)].compactMap(\.self)).first { $0.isPicked(by: ask?.when) }?.lift
        stall.look(for: ask, again: again, lifting: lifting, in: gap?.leave, now: now, calendar: calendar)
        talk()   // what was up before may have had the helper out for it
        await workOut(for: ask)
        await search()
    }
    /// Something typed a moment ago can still be being worked out, or was when the app was closed. It may be what they want most, so the looking board waits a little for it, and longer when there's nothing else on the list.
    private func workOut(for ask: Ask?) async {
        let unknown = stall.joys.filter(\.kinds.isEmpty), unread = unread().map(\.id)
        for joy in unknown { Task { await open(joy) } }
        if !unread.isEmpty { Task { await readTheRest() } }
        let named: [UUID?] = ask?.what.want.map { [$0.id, $0.joy] } ?? []
        let matters = switch ask { case nil: true; case .want(let want, _, _, _)?: want.isWhole; case .minutes?: stall.isFirst }
        let waiting = Set((matters ? unknown.map(\.id) : []) + unread.filter(named.contains))
        guard !waiting.isEmpty else { return }
        let end = ContinuousClock.now + (stall.wants.isEmpty ? .seconds(8) : .seconds(2.5))
        repeat { try? await Task.sleep(for: .milliseconds(50)) } while stall.phase == .looking && !opening.isDisjoint(with: waiting) && .now < end
    }
    /// "What would be better?" Something else goes up at once, and what was up is one step back. That can be the board that says a plan is off.
    func better(_ reason: Taste.Reason) async {
        guard stall.notThis != nil else { return }
        searching = nil
        stall.better(reason, now: now, calendar: calendar)
        talk()
        await search()
    }
    /// "Another time", and then they've tapped which, in their day.
    func better(in gap: OneDay.Open) async {
        searching = nil
        stall.look(in: gap, now: now, calendar: calendar)
        talk()
        await search()
    }
    /// Back to the start. A plan stays a plan.
    func leave() {
        if stall.phase == .looking { searching = nil }
        stall.leave(now: now)
        talk()
    }
    /// One of the others takes the lead, so that's where it's worth looking round now.
    func prefer(_ o: Outing) {
        stall.prefer(o)
        guard case .offer(let lead) = stall.phase, lead.id == o.id else { return }
        readUp(on: lead)
    }
    private func readUp(on lead: Outing) {
        sendRunner()
        if let startedFrom, lead.trail == nil { reading.insert(lead.id); Task { await lookRound(lead, from: startedFrom) { [weak self] tips, trail in self?.stall.learn(tips, trail: trail, about: lead.id) } } }
    }

    private func search() async {
        guard stall.phase == .looking, searching == nil else { return }
        let this = UUID(), start = headStart, tapped = ContinuousClock.now
        searching = this; isReadingUp = false; isLookingFurther = false; headStart = nil
        defer { if searching == this { searching = nil } }
        #if DEBUG
        var clock = LookClock(); defer { if searching == this { log(clock.line) } }
        #endif
        // The looking board needs this long to arrive. A quicker answer waits for it, so two boards never move at once.
        let settled = ContinuousClock.now + .seconds(0.9)
        var random = SystemRandomNumberGenerator(), answer: Look.Answer?, dropped: [Dropped] = [], trouble = Stall.Closed.offline
        // What was asked while they said when may still be on its way. It's waited for, and not asked a second time.
        if let work = start?.work { _ = await within(Look.time) { await work.value } }
        do {
            let here = if let here = start?.here { here } else { try await self.here() }
            // Only their own words for it are said. Where the phone thinks it is, they know better.
            if searching == this { around = [typed, stall.around].compactMap(\.self).first { $0.at == here.dot } }
            #if DEBUG
            clock.did(.here)
            #endif
            var draw = SplitMix(start?.seed ?? random.next())
            var look = Look(stall, at: here.dot, known: known(over: here.dot).map { ($0.sky, $0.asked) }, early: start.map { ($0.questions, .now - tapped) }, cards: cards, asks: start?.asks ?? Allowance(Cards.asks), now: now, calendar: calendar, using: &draw)
            let found = await look.run(Lookout(world: world, here: here, noted: stall.allNoted, coming: onItsWay(over: here.dot)?.sky, said: start?.said)) { [weak self] in await self?.looksFurther(this) ?? false }
            if searching == this {
                startedFrom = here; if typed == nil || around == stall.around { isAround(here) }; stall.searched(look.searched); stall.hear(look.closed, now: now)
                if let sky = look.sky { forecast = Forecast(sky: sky, asked: look.asked ?? now, over: here.dot); keepFreeIfItIs(sky, here) }
            }
            answer = found; dropped = look.dropped
            #if DEBUG
            clock.asked = look.questions
            #endif
        } catch Trouble.noLocation { trouble = .location } catch Trouble.noFix { trouble = .lost } catch {}
        #if DEBUG
        clock.did(answer == nil ? .here : .map)
        #endif
        // It's asked the moment there's something to choose from, so part of the wait falls in the time the board needs anyway. So does part of what comes after that.
        if case .up(let found, _)? = answer {
            if searching == this { await askForHelp(found) }
            #if DEBUG
            clock.did(.help)
            #endif
        } else { try? await Task.sleep(until: settled, clock: .continuous) }
        guard searching == this else { return }
        guard let answer, let startedFrom else { stall.couldNotLook(trouble, now: now); return listen() }
        guard let pick = stall.pick(answer, dropped: dropped, now: now, calendar: calendar, using: &random) else { return listen() }
        let dressed = await dress(pick, from: startedFrom, settled, search: this)
        #if DEBUG
        clock.did(.extras, since: settled)
        #endif
        guard searching == this else { return }
        stall.putUp(dressed, from: around, now: now)
        // It goes while someone's still making up their mind, because what it finds there could be the reason to go.
        sendRunner()
    }
    #if DEBUG
    /// Where a search says what it took. A test listens in here.
    @ObservationIgnored var log: (String) -> Void = { NSLog("%@", $0) }
    #endif
    /// Where the last search started from.
    private var startedFrom: Here?
    /// False when nobody's waiting for that search any more.
    private func looksFurther(_ search: UUID) -> Bool {
        guard searching == search else { return false }
        isLookingFurther = true; return true
    }
    /// While NO SIGNAL is up, it looks again the moment the phone has a connection.
    private func listen() {
        listening?.cancel()
        guard stall.phase == .closed(.offline) else { return }
        let world = world
        listening = Task { [weak self] in for await _ in world.reconnections() { await self?.hearAgain(); return } }
    }
    private func hearAgain() async { if stall.phase == .closed(.offline) { await lookAgain() } }
    @ObservationIgnored private var listening: Task<Void, Never>?

    // MARK: While they say when

    /// The times to pick from, and what each of them means here, as far as that's known by now. Nothing is asked for it, and what comes in while they read has its place already.
    /// `earliest` is the earliest they'd leave on either day, for whoever has moved that.
    func times(for what: Ask.What, asOf now: Date, from earliest: Earliest = Earliest()) -> [(choice: Choice, means: Words.Meaning)] {
        let sky = startedFrom.flatMap { known(over: $0.dot) }?.sky
        return stall.choices(at: startedFrom?.dot, busy: taken, from: earliest.tomorrow, today: earliest.today, now: now, calendar: calendar).map { ($0, words.meaning($0, sky, stall.rules.comfort, longest: stall.longest(what), now: now)) }
    }
    /// The same question from the first time there is tomorrow, for whoever has said a later one that nothing fits after. See `Stall.earlier`.
    var earlier: Ask? { stall.earlier(at: startedFrom?.dot, busy: taken, now: now, calendar: calendar) }
    func lookEarlier() async { if let earlier { await look(for: earlier) } }
    /// A look that begins while they're still saying when, with everything that doesn't depend on it. The one that follows draws the same way, so it finds the answers where the map's are kept.
    @MainActor private final class Early {
        let what: Ask.What, began: Date, seed = UInt64.random(in: .min ... .max), said = Said(), asks = Allowance(Cards.asks), isOver = Atomic(false)
        var here: Here?, questions = 0, work: Task<Void, Never>?
        init(_ what: Ask.What, _ now: Date) { self.what = what; began = now }
    }
    @ObservationIgnored private var early: Early?
    /// The one they've said when for. The next search starts with it.
    @ObservationIgnored private var headStart: Early?
    func lookEarly(for what: Ask.What) {
        guard early?.what != what else { return }
        stopEarly()
        // Reading a board is no reason for iOS to ask where they are. That comes with the tap that needs to know.
        guard knowsWhere else { return }
        let this = Early(what, now); early = this
        this.work = Task { await ask(early: this) }
    }
    /// They've gone back, or want something else. Nothing more is asked, and what's on its way is kept with the rest.
    func stopEarly() { early?.isOver.store(true, ordering: .relaxed); early = nil }
    private func ask(early this: Early) async {
        let isOver = { @Sendable in this.isOver.load(ordering: .relaxed) }
        guard let here = try? await self.here(), !isOver() else { return }
        this.here = here; startedFrom = here
        // Right now is about this minute, and an older forecast won't do for it. So a new one is on its way before the tap, and not after it.
        Task { await weather(over: here.dot, since: this.began) }
        let whens = stall.choices(at: here.dot, now: now, calendar: calendar).map(\.when), what = await understood(this.what)
        guard !isOver(), var look = Look.early(for: what, at: whens, stall, from: here.dot, cards: cards, asks: this.asks, now: now, calendar: calendar, seed: this.seed) else { return }
        this.questions = await look.askEarly(Lookout(world: world, here: here, said: this.said), unless: isOver)
    }

    private func keepFreeIfItIs(_ sky: Sky, _ here: Here) {
        if Planner.staysIn(sky: sky, latitude: here.latitude, longitude: here.longitude, rules: stall.rules, now: now, calendar: calendar) { stall.stayIn(on: now, calendar: calendar) }
    }
    /// A day the weather takes is free, but only if something looks at the weather. This looks once a day, and only when there's a streak to keep.
    private func checkForAFreeDay() async {
        let today = Stall.key(now, calendar)
        guard checked != today, streak.count > 0, streak.days[today] == nil else { return }
        checked = today
        guard let here = try? await self.here(), let forecast = await weather(over: here.dot), Stall.key(now, calendar) == today else { return }
        keepFreeIfItIs(forecast.sky, here)
    }

    /// Somebody who's good at choosing gets this long, and mostly needs half of it. Without an answer the phone goes by its own taste, as it always could, and the other side of the board says so.
    static let helpTakes = Duration.seconds(1.5)
    private func askForHelp(_ found: [Outing]) async {
        var random = SystemRandomNumberGenerator()
        guard hasRunner, let note = stall.askForHelp(.success(found), now: now, calendar: calendar, using: &random) else { return }
        let world = world
        // One that comes later is still good for the next look today.
        let work = Task { if let advice = await world.advice(on: note) { stall.hear(advice, to: note) } }
        _ = await within(Self.helpTakes) { await work.value }
    }
    /// The next note, exactly as it would go. Nil until there's been something to choose from.
    var nextNote: Note? { stall.nextNote(now: now, calendar: calendar) }
    /// It was asked today, and nothing came back.
    var choseAlone: Bool { stall.wasHelped(on: now, calendar: calendar) == false }
    /// Their yes or no to being helped. Until there's a yes, nothing is ever sent to choose with, and nothing they typed to be read.
    func getHelp(_ on: Bool) { stall.getHelp(on); talkToCoach(); if on { Task { await readTheRest() } } }
    /// There's somebody who could help, and nobody has said yet whether they may. Then a board of setup says who that is and what they get, and asks. A guest isn't asked, and signing in is no yes to it.
    var asksFirst: Bool { hasRunner && stall.isUnasked }
    /// The same sentence on the start board, for whoever was past setup before that and has never said. It's there until they answer, or go on without.
    var asksOnce: Bool { asksFirst && stall.mayBeAskedOnce }
    func passHelp() { if asksOnce { stall.passHelp() }; passSignIn() }
    /// The same place on the start board, for a guest: what signing in adds, once, after the first finished walk. `passSignIn` is their answer that they'd rather stay a guest.
    var mentionsSigningIn: Bool { stall.mentionsSigningIn }
    func passSignIn() { if mentionsSigningIn { stall.passSignIn() } }
    /// The note for this ask, in plain words.
    func telling(for ask: Ask) -> Telling { stall.telling(for: ask, besides: names, now: now, calendar: calendar) }

    // MARK: The coach

    func getCoached(_ on: Bool) { stall.getCoached(on, now: now, calendar: calendar); talkToCoach() }
    var coachPlan: CoachPlan? { stall.coachPlan(now: now, calendar: calendar) }
    /// It has something for today that they haven't answered.
    var hasWordFromCoach: Bool { hasRunner && stall.hasWordFromCoach(now: now, calendar: calendar) }
    /// Puts that up. If it's what's up already, it stays.
    func hearCoach() async { if case .offer(let o) = stall.phase, o.isCoached == true { return }; await look() }
    /// Says that there is a coach, for whoever hasn't answered that. Never over a walk that's planned, another question or a friend's.
    var offersCoach: Bool { hasRunner && !asksOnce && stall.plans.isEmpty && FromFriends.lines(self).isEmpty && stall.offersCoach(now: now, calendar: calendar) }
    func passCoach() { stall.passCoach() }
    @ObservationIgnored private var coachTalk: Task<Void, Never>?
    @ObservationIgnored private var hasMoreToSay = false
    /// Tells the coach what it hasn't heard, one message after another, and nobody waits for it. Without an answer it's all still there the next time.
    /// What comes up while one is on its way is said right after it. Whoever turns it off again within a second is forgotten right then, and not the next time they open the app.
    func talkToCoach() {
        keepCoachBell()
        if coachTalk != nil { hasMoreToSay = true; return }
        guard hasRunner, stall.isPractice != true, let helper = world as? any World & Runner else { return }
        coachTalk = Task {
            defer { coachTalk = nil; if hasMoreToSay { hasMoreToSay = false; talkToCoach() } }
            for _ in 0..<8 {
                guard let ask = stall.toCoach(pens: helper.pens, now: now, calendar: calendar), let said = await helper.coach(ask) else { return }
                let was = stall; stall.hear(said, to: ask, now: now); if stall == was { return }
            }
        }
    }

    // MARK: Woken for the coach

    @ObservationIgnored private var bellWork: Task<Void, Never>?
    @ObservationIgnored private var bellIsDue = false
    /// What Apple calls this phone, once it has said so, and whether it's been asked for this.
    @ObservationIgnored private var nameAtApple: PhoneName?
    @ObservationIgnored private var hasAskedApple = false
    /// Sees to it that our server wakes the app for the coach for as long as that's of any use, and no longer. It's called after everything that can change that, and mostly there's nothing to do. `isBack` is when there's a connection again.
    private func keepCoachBell(isBack: Bool = false) {
        guard !isLocked, let bells = (world as? any Waking)?.coachBells else { return }
        guard bellWork == nil else { bellIsDue = true; return }
        var s = stall; let deed = s.aboutCoachBell(as: nameAtApple, may: lets.map { $0.notices == .yes && readsCalendar }, isHere: isUp, isBack: isBack, busy: taken, now: now, calendar: calendar); if s != stall { stall = s }
        guard let deed else { return }; let line = words.line(for: deed, now: now)
        if deed == .asksApple {
            guard !hasAskedApple, let bell else { return }
            hasAskedApple = true; stall.print(ReceiptLine(at: now, to: "Apple", sent: line)); return bell.asksItsName()
        }
        let pocket = phone?.linger()
        bellWork = Task {
            let said = await bells.does(deed, line); stall.hear(said, about: deed, now: now, calendar: calendar); bellWork = nil
            if bellIsDue { bellIsDue = false; keepCoachBell() }
            // Without an answer iOS is asked to wake the app for that as well.
            if said == nil { ring() }; pocket?.done()
        }
    }
    /// How long it waits for the coach. What it finds has to fit into the same time.
    @ObservationIgnored var listens = Duration.seconds(8)
    /// Our server has woken the app for the coach, and nobody has it open. It asks the coach, looks the way it always looks, and writes its one reminder anew in place of what was set. What gets no answer leaves that the way it was.
    /// True once it has looked. When it's open they see what the coach has in mind anyway, and what they've turned off since is only taken down.
    @discardableResult func wakesForCoach() async -> Bool {
        guard !isUp else { return false }
        let hasLooked = await lookUnseen(isWoken: true); await isThrough(); return hasLooked
    }

    // MARK: Reading what they typed

    /// What the people they know are called. That's cut out of a wish before it goes anywhere.
    private var names: [String] { (circle?.friends).map { $0.people + $0.invitations }?.map(\.name) ?? [] }
    /// What nobody here knows a place for, as it would go. Nothing without a yes, and nothing on a day of practice.
    private func unread(about want: Want? = nil) -> [Stall.Unread] { hasRunner && stall.mayRead && stall.isPractice != true ? stall.unread(about: want, besides: names) : [] }
    /// The large model reads that while they're still on the page where they typed it, the newest first, and then it's kept with the rest. Without an answer the others wait for the next time too.
    private func readTheRest() async {
        await circle?.knows()
        for one in unread().reversed() where !opening.contains(one.id) {
            // Something to do without a place yet needs one with or without an answer, so it's opened all the way.
            if let joy = stall.joys.first(where: { $0.id == one.id && $0.kinds.isEmpty }) { if await open(joy) { continue } else { return } }
            opening.insert(one.id); let isRead = await read(one)
            opening.remove(one.id); if !isRead { return }
        }
    }
    private func read(_ one: Stall.Unread) async -> Bool {
        guard let meaning = await meaning(of: one) else { return false }
        stall.read(one, as: meaning); return true
    }
    /// What it said, or is about to. The same words are asked about once, so what's read while they say when is there for the look.
    @ObservationIgnored private var readings: [String: Task<Meaning?, Never>] = [:]
    private func meaning(of one: Stall.Unread) async -> Meaning? {
        let world = world, key = "\(one.goal) \(one.wish.words)", asking = readings[key] ?? Task { await world.meaning(of: one.wish, for: one.goal) }
        readings[key] = asking
        guard let said = await within(.seconds(4), { await asking.value }) ?? nil else { readings[key] = nil; return nil }
        return said
    }
    /// The same thing to look for, once it's clear what they mean by it.
    private func understood(_ what: Ask.What) async -> Ask.What {
        await circle?.knows()
        guard let want = what.want, let one = unread(about: want).first(where: { $0.id == want.id }), let meaning = await meaning(of: one) else { return what }
        var then = stall; then.look(for: what.at(.soon), now: now, calendar: calendar); then.read(one, as: meaning)
        return then.ask?.what ?? what
    }
    /// Why this one was put first, if it was.
    func advised(_ o: Outing) -> String? { words.advised(o, known: stall.hasBeen(to: o.spot), habit: habit(for: o), now: now) }
    /// The habit it could take the place of, of the ones they picked. Nil when none of them fits, and then nothing says so.
    func habit(for o: Outing) -> Swap? { stall.habit(for: o, calendar: calendar) }

    /// Finds the streets there and what's worth it when you arrive, while the looking board is still up.
    /// No sign waits longer than this for either, and not at all for what's there already. What comes later is added where there's room for it.
    @ObservationIgnored var patience = Duration.seconds(0.5)
    private func dress(_ pick: Outing, from here: Here, _ settled: ContinuousClock.Instant, search: UUID) async -> Outing {
        let dressing = Dressing(pick), until = ContinuousClock.now + patience
        // That it's found is said for as long as somebody can read it, or not at all.
        let saying = Task { try? await Task.sleep(until: settled, clock: .continuous); if !dressing.isUp, searching == search, until - .now > .seconds(0.3) { isReadingUp = true } }
        defer { saying.cancel(); if searching == search || searching == nil { isReadingUp = false } }
        let work = Task {
            await lookRound(pick, from: here) { [weak self] tips, trail in
                if dressing.isUp { self?.stall.learn(tips, trail: trail, about: pick.id) } else { dressing.outing.tips += tips; dressing.outing.trail = dressing.outing.trail ?? trail }
            }
        }
        _ = await within(patience) { await work.value }
        try? await Task.sleep(until: settled, clock: .continuous)
        dressing.isUp = true
        return dressing.outing
    }
    private final class Dressing { var outing: Outing, isUp = false; init(_ o: Outing) { outing = o } }
    private func lookRound(_ o: Outing, from here: Here, _ add: @MainActor ([Tip], Trail?) -> Void) async {
        reading.insert(o.id); defer { reading.remove(o.id) }
        let world = world
        async let trail = world.trail(from: here, to: o.spot)
        for await tips in world.tips(for: o) { add(tips, nil) }
        add([], await trail)
    }

    /// Walks that somebody is still finding out about: the streets there, and what's worth it.
    private var reading: Set<UUID> = []
    /// Whether more about this one can still come. The helper reading their website counts too.
    func isReading(_ o: Outing) -> Bool { reading.contains(o.id) || hasRunner && !isRunnerGone && run(for: o).map { !$0.isOff && ($0.news == nil || $0.news?.state == .out) } ?? false }
    /// Where the last search started, for a map without the way there yet.
    var start: Dot? { startedFrom?.dot }

    // MARK: Wants

    /// What someone typed, as the thing on their list if it's already there, so what the phone has learned about it still counts.
    func want(_ words: String, _ kind: Want.Kind) -> Want? {
        guard let new = Want.typed(words, kind) else { return nil }
        var want = stall.wants.first { $0.kind == kind && $0.words.caseInsensitiveCompare(new.words) == .orderedSame } ?? new
        want.later = new.later; return want
    }
    func add(_ words: String, _ kind: Want.Kind) -> Bool {
        guard let want = want(words, kind) else { return false }
        stall.add(want); Task { await readTheRest() }; return true
    }
    /// The same for anything that can be typed, ready to be looked for. Something to do is done at the first of its places, and nothing goes on the list yet.
    func want(_ words: String, as typed: Typed) -> Want? {
        guard typed == .toDo else { return want(words, typed.kind) }
        if let turn = Want.inTurn(words) { var first = want(turn.first, as: typed); first?.later = turn.later; return first }
        guard let joy = joy(words) ?? Joy(words.capitalizedFirst, Joy.known(words) ?? []) else { return nil }
        return stall.wants.first { $0.joy == joy.id } ?? joy.want(for: joy.kinds.first)
    }
    /// Puts it on their list. Something to do goes in as a joy, with the places where it can be done.
    @discardableResult func put(_ words: String, as typed: Typed) -> Bool {
        guard typed == .toDo else { return add(words, typed.kind) }
        guard Want(words, .place) != nil else { return false }
        if joy(words).map(isPassing) ?? true { pick(words) }
        return true
    }
    func remove(_ want: Want) { stall.remove(want.id) }
    /// The same for anything on `Stall.list`, where something to do is one thing with all its kinds.
    func takeOff(_ want: Want) { if want.isWhole, let joy = stall.joys.first(where: { $0.id == want.id }) { stall.drop(joy) } else { stall.remove(want.id) } }
    func change(_ change: (inout Rules) -> Void) { change(&stall.rules) }
    /// The most the runner may spend in a week. It hears about it at once if something is waiting to go in.
    /// The most it may spend. It counts here at once. Whoever types 150 passes 5 and 15 on the way there, and something that's waiting to go in would be turned down for those, so the helper only hears where they stop.
    func spend(_ week: Int) {
        stall.rules.week = week; settling?.cancel(); saysItsOff()
        settling = Task { try? await Task.sleep(for: moment); if !Task.isCancelled { talk() } }
    }
    @ObservationIgnored private var settling: Task<Void, Never>?

    // MARK: A yes in advance

    /// What the helper may order without asking, as it stands right now.
    var permit: Permit? { stall.permit(now: now) }
    /// Their yes on the board about it. It's on once our server has said so, and until then nothing here says that it is. False when it isn't.
    func letItOrder(upTo each: Int) async -> Bool {
        guard !isLetting, let runner, let ask = try? stall.letItOrder(upTo: each, pens: runner.pens, now: now) else { return false }
        isLetting = true; let said = await runner.permit(ask); isLetting = false
        stall.hears(said, to: ask); saysItsOff(); return permit != nil
    }
    @ObservationIgnored private var isLetting = false
    /// Turned off here at once, whoever hears of it when. What was still waiting to go in under it is called off too.
    func takesBackTheYes() { stall.takesBackTheYes(); talk(); saysItsOff() }
    @ObservationIgnored private var offTalk: Task<Void, Never>?
    /// Tells our server that one is off, for as long as it hasn't heard. Without an answer it's said again the next time.
    private func saysItsOff() {
        guard !isLetting, offTalk == nil, let runner, stall.saysItsOff(now: now) != nil else { return }
        offTalk = Task {
            defer { offTalk = nil }
            for _ in 0..<8 { guard !isLetting, let ask = stall.saysItsOff(now: now), let said = await runner.permit(ask) else { return }; stall.hears(said, to: ask) }
        }
    }
    /// They've set off, or its price has just come in. What stood on the card goes in without another tap, and everything else is asked about.
    private func ordersByItself() { if let runner { stall.ordersByItself(pens: runner.pens, now: now, calendar: calendar) } }
    /// "Ask me this time".
    func asksThisTime() { stall.asksThisTime() }
    var mayCallItOff: Bool { stall.mayCallItOff }
    func callsItOff() { stall.callsItOff(); talk() }
    /// An order that nobody tapped for is news wherever they are. In the app it's on the walk, and otherwise it's a notification.
    private func tellsOfIt() { if let run = stall.toldOnce(now: now), isAway { bell?.notify(.ordered, words.ordered(run), at: now + 1) } }

    // MARK: Photo

    /// False if it isn't a picture, and then the old one stays.
    func wear(_ data: Data) async -> Bool {
        guard let small = await Portrait.shrink(data), let image = UIImage(data: small) else { return false }
        photo = image; portrait?.save(small)
        return true
    }
    func takeOffPhoto() { photo = nil; portrait?.remove() }
    /// What stands over their page: the name they gave it, or else the one their friends know, or the one Apple told.
    var called: String { stall.myName ?? friends?.friends?.me?.name ?? stall.firstName ?? SweetWalkCore.say("You") }
    func call(me name: String) { stall.call(me: name) }

    // MARK: Goals and streak

    /// The first of the first screens is up.
    func meet() { stall.meet() }
    func reach(_ screen: Int) { stall.reach(screen) }
    /// How somebody comes in, which is what setup begins with. A copy that can't sign anybody in has nobody who's a guest, so it never brings it up.
    var comesIn: Setup.Way { account == nil ? .plain : stall.isGuest ? .guest : .member }
    /// Whether setup has the board about the large model: there's one to ask, and they've signed in where they could.
    var hasPicks: Bool { hasRunner && !stall.isGuest }
    func welcome() { stall.welcome() }
    /// What walks should take the place of: as many as they picked, or none.
    func trade(_ habits: [String]) { stall.trade(named: habits, calendar: calendar) }
    func passInstead() { stall.passInstead(calendar: calendar) }
    /// When one of those usually starts.
    func expect(_ habit: String, around hours: [Int]) { stall.expect(habit, around: hours, calendar: calendar) }
    func aim(for aims: Aims) { stall.aim(for: aims.goals, numbers: aims.numbers, calendar: calendar) }
    func progress(on goal: Goal) -> Int { stall.progress(on: goal, now: now, calendar: calendar) }
    var streak: Streak { stall.streak(now: now, calendar: calendar) }
    func plans(on day: Date) -> [Outing] { stall.plans.filter { calendar.isDate($0.leave, inSameDayAs: day) } }
    /// When they have something else on that day, from now on, and only if they've let the app see it. It's read when they tap the day and kept nowhere.
    func busy(on day: Date) async -> [DateInterval] {
        guard readsCalendar, let whole = calendar.dateInterval(of: .day, for: day), whole.end > now else { return [] }
        return await world.busy(DateInterval(start: max(now, whole.start), end: whole.end), besides: stall.allNoted)
    }
    func takeOut(_ id: Outing.ID) { stall.takeOut(missed: id) }
    func walks(on day: Date) -> [Stall.Slice] { stall.crate.filter { calendar.isDate($0.when, inSameDayAs: day) } }

    // MARK: Joys

    /// Picks one, or puts it back.
    func pick(_ words: String) {
        if let joy = joy(words) { if isPassing(joy), let whole = joy.whole { stall.settleIn(whole) } else { stall.drop(joy) }; return }
        // The ready ones and nearly everything people type open at once. What nobody thought of takes a moment.
        guard let joy = Joy(words.capitalizedFirst, Joy.known(words) ?? []) else { return }
        stall.enjoy(joy, joy.kinds)
        if !joy.isReady { Task { if joy.kinds.isEmpty { await open(joy) } else { await settle(joy) } } }
    }
    private func isPassing(_ joy: Joy) -> Bool { joy.whole.map(stall.isPassing) ?? false }
    func joy(_ words: String) -> Joy? { stall.joys.first { $0.isCalled(words) } }
    func drop(_ joy: Joy) { stall.drop(joy) }
    func take(_ joy: Joy, _ kinds: [Joy.Kind]) { stall.enjoy(joy, kinds) }
    /// Works out where something typed could happen, if nobody had thought of it. However often it's asked, it does that once. True when the large model has read it.
    @discardableResult func open(_ joy: Joy) async -> Bool {
        guard joy.kinds.isEmpty, opening.insert(joy.id).inserted else { return false }
        defer { opening.remove(joy.id) }
        // The large model reads it, if it may. Then the phone's own does, which gets six seconds before the small table says where such a thing could be.
        // The first place is a good one far more often than the rest, so that's where to go, and the others are for when there's none of that.
        await friends?.knows()
        var isRead = false; if let one = unread().first(where: { $0.id == joy.id }) { isRead = await read(one) }
        if isRead, self.joy(joy.words)?.kinds.isEmpty == false { return true }
        let world = world, words = joy.words, thought = Joy.onTheList(await within(.seconds(6)) { await world.kinds(of: words) } ?? [])
        guard var full = stall.joys.first(where: { $0.id == joy.id && $0.kinds.isEmpty }) else { return isRead }
        full.kinds = thought.isEmpty ? Joy.rules(for: words) : thought
        // What they took off in the meantime stays off.
        stall.enjoy(full, stall.wants.contains { $0.joy == joy.id } ? full.leads : [])
        return isRead
    }
    /// Leaves out what isn't around here. The map gets three seconds before everything stays in, so nobody ever waits at an empty board.
    private func settle(_ joy: Joy) async {
        let world = world, rules = stall.rules, kinds = joy.kinds
        let near = await within(.seconds(3)) { await world.nearby(kinds, rules: rules) } ?? nil, real = near ?? kinds
        guard let now = stall.joys.first(where: { $0.id == joy.id }), let full = Joy(joy.words, real.isEmpty ? kinds : real, id: joy.id) else { return }
        // What they took off in the meantime stays off.
        let taken = stall.taken(now), isOff = !stall.wants.contains { $0.joy == joy.id }
        stall.enjoy(full, isOff ? [] : full.kinds.filter { taken.contains($0) || !now.kinds.contains($0) })
        if near != nil { stall.searched(Dictionary(stall.wants.filter { $0.joy == joy.id }.map { ($0.id, !real.isEmpty) }) { a, _ in a }) }
    }
    func doneAsking() {
        stall.answerJoys(now: now)
        if stall.phase == .closed(.finished) { tease(); surprise() }
    }

    // MARK: Labels

    var labels: [Sticker] { stall.stickers(calendar: calendar, degrees: degrees) }
    /// What the walk that's just over earned. They come up by themselves, once, and nobody hears about one before that.
    private(set) var newLabels: [Sticker] = []
    func sawLabels() { newLabels = [] }
    private func surprise() { newLabels = stall.crate.last.map { last in labels.filter { $0.walk == last.id } } ?? [] }

    // MARK: Places

    var places: [Place] { stall.places(calendar: calendar) }
    func place(_ id: String) -> Place? { places.first { $0.id == id } }
    func forget(_ place: Place) { stall.forget(place: place.id) }
    func avoid(_ place: Place, _ on: Bool) { avoid(id: place.id, on) }
    func avoid(id: String, _ on: Bool) { stall.avoid(id, on) }
    /// What they never want to have suggested, on its own page in the settings.
    func never(_ words: String, _ on: Bool) { stall.never(words, on) }
    /// Where a place is that they've named: the ones the map knows by that name, the nearest first. As far as anybody would ride, because it doesn't have to be close today. Nil when the map doesn't answer, or nobody can say where to look from.
    func places(called typed: String) async -> [SavedPlace]? {
        guard let lookup = SavedPlace.lookup(typed) else { return [] }
        guard let here = try? await self.here() else { return nil }
        var rules = stall.rules, bounds = Bounds(most: 6, until: .now + Look.time); rules.pay = .either; rules.longestWalk = Scale.minutes.all.upperBound; bounds.isWide = true
        guard let spots = await world.find([lookup], near: here, rules: rules, bounds).spots[lookup] else { return nil }
        return spots.sorted { here.dot.meters(to: $0.at) < here.dot.meters(to: $1.at) }.map { SavedPlace($0, added: now) }
    }
    /// False when it's on the list already, or that's full.
    func wishFor(_ place: SavedPlace) -> Bool { stall.save(place) }
    func unwish(_ id: SavedPlace.ID) { stall.unwish(id) }
    /// The one they've just taken off, and where it was, for as long as they look at the list.
    var takenOff: (wish: SavedPlace, at: Int)?
    func takeOff(_ place: SavedPlace) { if let i = stall.wishes.firstIndex(where: { $0.id == place.id }) { takenOff = (place, i); stall.unwish(place.id) } }
    func putBack() { if let takenOff { stall.putBack(takenOff.wish, at: takenOff.at) }; takenOff = nil }
    /// Where they are, for pages that say how far something is. It's only looked up where iOS doesn't have to ask them first.
    private(set) var whereIAm: Dot?
    func findMe() async { if knowsWhere, let here = try? await here() { whereIAm = here.dot } }
    /// "It's closed for good", about somewhere they've been, or that it's open after all. When the plan goes there, the board says so at once.
    func isClosed(_ place: String, _ on: Bool) { if on { stall.isClosed(place, now: now) } else { stall.isOpen(place, now: now) }; Task { await checkPlan() } }
    func wantAgain(_ place: Place) { if let want = Want(place.name, .place, search: place.name) { stall.add(want) } }
    /// See `World`.
    func unfold(around place: String?) { world.unfold(around: place) }
    /// What everything about places hangs in. Only a staged copy ever turns it round, to see Apple's map on a dark board too.
    func saw(_ tip: Tip, _ did: Bool) { stall.saw(tip, did) }
    func found(own typed: String, _ did: Bool) { stall.found(own: typed, did, now: now) }

    // MARK: The day

    /// With a friend, the button has said that it asks them. With another walk at the same time it's asked first which one it is, and `ids` are those that go for it.
    func yes(asking who: [Friend] = [], insteadOf ids: Set<Outing.ID> = []) async {
        guard case .offer(let o) = stall.phase, !asksWhich(o, insteadOf: ids, then: { [weak self] in await self?.yes(asking: who, insteadOf: $0) }) else { return }
        let gaveWay = stall.isReplacing
        stall.yes(insteadOf: ids, with: friends?.friends, now: now, calendar: calendar)
        if gaveWay { remindAnew(); saySo() }
        if !who.isEmpty { askAlong(who) }
        ring()
        sendRunner()
        // Asking whether it may waits until the plan has been up for a moment. See `askToRemind`.
        await remind()
        // It may have been up for hours before they said so.
        await checkPlan()
    }
    /// Once there's a plan, up and still, reminders make sense, and a board asks which. iOS asks only once, ever, so it comes before that. Whoever has told iOS yes already, at setup say, still picks which, and iOS doesn't ask again.
    func offerToRemind() async {
        await hearWhatItMay()
        guard case .going(let o) = stall.phase else { return }
        // After a no to iOS there's nothing to pick. The plan says so, and so does the card in the settings.
        guard let notices = lets?.notices, notices != .no else { return await askToRemind() }
        // With less than ten minutes to go, the first of them can't come any more. The next plan is soon enough.
        if stall.isPractice != true, stall.mayOfferReminders(now: now), o.leave - 600 > now { offersToRemind = o.id }
        else if notices == .yes || stall.reminds?.isAny == true { await askToRemind() }
    }
    /// Whether the board that asks about them is due.
    var offersReminders: Bool { offersToRemind != nil }
    /// What they've picked on it. iOS is only asked when there's something to remind them of.
    func remindMe(_ of: Reminds) async {
        stall.remind(of)
        // iOS may have been asked before that, at setup, and then only what's set changes.
        if of.isAny { await askToRemind() } else { passReminders() }
        await remind()
    }
    /// One of the two, in the settings.
    func remind(before: Bool? = nil, there: Bool? = nil) {
        stall.remind(Reminds(before: before ?? stall.remindsBefore, there: there ?? stall.remindsThere))
        if before == true || there == true { Task { hasAskedToRemind = false; await askToRemind(); await remind() } } else { Task { await remind() } }
        if there == false { bell?.cancel(.arrival) }
    }
    /// All of them in a line. Whoever told iOS yes before there was anything to pick gets both.
    var reminds: String { words.reminds(stall.reminds ?? (lets?.notices == .yes ? Reminds(before: true, there: true) : nil), next: tellsMe) }
    /// They've told iOS that nothing may ring, so whatever is picked here can't come.
    var remindersOff: String? { lets?.notices == .no ? SweetWalkCore.say("Notifications are off for Sweet Walk, so none of these can come. You can turn them on in your \(words.device)'s settings.") : nil }
    func showsItsBack() { stall.showItsBack() }
    func showsTheWayBack() { stall.showTheWayBack() }
    /// Neither of them.
    private func passReminders() { offersToRemind = nil; stall.passReminders(now: now) }
    /// What setup says on its last board about the notifications there would be, for as long as nobody has asked them. iOS asks on the way on from there.
    var tells: String? { lets?.notices == .unasked ? words.notices(friends: friends != nil) : nil }
    /// Their yes to that, or to being told about the next walk. iOS asks the first time, and says what they said ever after.
    func askToRemind() async {
        offersToRemind = nil
        guard !hasAskedToRemind else { return }
        hasAskedToRemind = true
        let may = await bell?.askToNotify() == true
        await hearWhatItMay(); await letFriendsRing()
        if may { await remind() }
        ring()
    }
    func no(_ reason: Taste.Reason?) { stall.no(reason, now: now, calendar: calendar); talk(); tease(); lookAhead(from: startedFrom, after: .seconds(1)) }
    func setOff() {
        guard case .going(let o) = stall.phase, leaving == nil else { return }
        // Half an hour early or more is another walk, as far as the weather goes. One without a forecast is up to whoever looked outside.
        let isAnother = o.hour != nil && o.leave.timeIntervalSince(now) >= 1800, known = isAnother ? known(over: o.spot.at) : nil
        func isWet(_ o: Outing, _ forecast: Forecast?) -> Bool { isAnother && forecast.map { stall.isInTheWay($0.sky, of: o, leaving: now) } ?? false }
        func isShut(_ o: Outing, _ said: [String: PlaceCard]) -> Bool { stall.isShut(o, leaving: now, cards: said, now: now, calendar) }
        if !isAnother || known != nil, !isNews(from: o), !isWet(o, known), !isShut(o, cards.lately(from: o, at: now)) { return go(o, in: known?.sky) }
        leaving = Task {
            // Only a wait that somebody would notice is worth a word.
            isAskingThem = !isAnother || known != nil
            let word = Task { try? await Task.sleep(for: .seconds(0.25)); if !Task.isCancelled { isAtTheDoor = true } }
            defer { word.cancel(); isAtTheDoor = false; leaving = nil }
            // Nobody stands there for longer than two seconds. Without an answer they go.
            async let door = hear(from: o, within: .seconds(2))
            let forecast = await within(.seconds(2)) { [weak self] in await self?.weather(over: o.spot.at) } ?? nil, said = await door
            guard case .going(let still) = stall.phase, still.id == o.id else { return }
            if isWet(still, forecast) || isShut(still, said) { await judge(still, by: forecast, said, leaving: now) } else { go(still, in: isAnother ? forecast?.sky : nil) }
        }
    }
    @ObservationIgnored private var leaving: Task<Void, Never>?
    /// "Let's go": the yes and the way out of the door in one, so nobody's reminded of anything. The suggestion may have been up for a while, so the calendar and the sky are asked once more, and the place if nobody has heard from it.
    /// None of them gets longer than two seconds, and without an answer they go. If something's in the way by now, it looks again by itself.
    func letsGo(asking who: [Friend] = [], insteadOf ids: Set<Outing.ID> = []) {
        guard case .offer(let o) = stall.phase, o.goesNow, leaving == nil, !asksWhich(o, insteadOf: ids, then: { [weak self] in self?.letsGo(asking: who, insteadOf: $0) }) else { return }
        // What the card says while they tap. A price that comes in a second later wasn't on it.
        let stood = stall.byItself(on: o, now: now)
        leaving = Task {
            isAskingThem = known(over: o.spot.at) != nil
            let word = Task { try? await Task.sleep(for: .seconds(0.25)); if !Task.isCancelled { isAtTheDoor = true } }
            defer { word.cancel(); isAtTheDoor = false; leaving = nil }
            let world = world, span = DateInterval(start: now, end: max(now, o.asOf(now).home))
            async let day = within(.seconds(2)) { [noted = stall.allNoted] in await world.busy(span, besides: noted) }; async let door = hear(from: o, within: .seconds(2))
            let forecast = await within(.seconds(2)) { [weak self] in await self?.weather(over: o.spot.at) } ?? nil, busy = await day ?? [], said = await door
            // They may have turned to another one meanwhile.
            guard case .offer(let still) = stall.phase, still.id == o.id else { return }
            let gaveWay = stall.isReplacing
            stall.goNow(forecast?.sky, insteadOf: ids, with: friends?.friends, busy: busy, cards: said, now: now, calendar: calendar)
            guard case .walking(let o, _) = stall.phase else { Task { await goOn() }; return }
            stall.stoodThere(stood)
            remindAnew(); ring(); if gaveWay { saySo() }
            isOut(o); if !who.isEmpty { askAlong(who) }
        }
    }
    private func go(_ o: Outing, in sky: Sky? = nil) {
        if let sky { stall.leaves(in: sky, now: now) }
        stall.setOff(now: now)
        remindAnew()
        isOut(o)
    }
    /// What's on the lock screen. Nobody's out there in practice, so that has none.
    var card: WalkCard.Type? { stall.isPractice == true ? nil : WalkCard.self }
    private func isOut(_ o: Outing) {
        onCard = nil; talk()
        if stall.remindsThere { bell?.notify(.arrival, words.arrival(o), at: now + Double(o.minutes) * 60) }
        card?.show(o, from: now)
    }
    /// The walk that ended just now, until its color has shrunk into today.
    private(set) var cheers: Outing.ID?
    /// A staged copy leaves that out, because the tap that skips it would be a test's next one.
    var isCheerful = true
    func cheered() { cheers = nil }
    /// Whoever listens to the screen hears that, and nothing over it. A staged copy is silent too.
    func chime(_ chime: Chime, minutes: Int = 0) {
        guard isCheerful, !UIAccessibility.isVoiceOverRunning else { return }
        Task { await Ringer.shared.play(chime, minutes: minutes) }
    }
    /// They've skipped the rest of it.
    func hush(_ chime: Chime) { Task { await Ringer.shared.stop(chime) } }
    /// The first time in a day that they see their own week. There's nothing to light up before the first walk.
    func lightsTheWeek() -> Bool { stall.lightsTheWeek(now: now, calendar: calendar) && streak.count > 0 }
    func arrive() {
        keepThePlan()
        stall.arrive(now: now, calendar: calendar)
        if isCheerful { cheers = stall.current?.id }
        chime(.arrives)
        isThere()
    }
    private func isThere() {
        talk(); ring()
        bell?.cancel(.arrival)
        card?.hide()
        lookAheadFromHome()
    }
    /// The plan they'd like to call off, while they're asked about what's been ordered or booked for it, and what they've said yes to so far.
    /// After the last question comes what they asked for instead. Nil for "Change of plan".
    private var reconsidered: (id: Outing.ID, agreed: Set<Matter>, instead: (@MainActor () async -> Void)?)?
    /// "Change of plan" on a plan. It's asked first, and nothing has changed until one of its answers is tapped. `replaces` is what they've said so far.
    private var rethought: (id: Outing.ID, replaces: Bool)?
    /// Out on the walk, and in practice, there's nothing to choose between.
    func rethink() { if case .going(let o) = stall.phase, stall.isPractice != true { rethought = (o.id, false) } else { changeOfPlan() } }
    var isRethinking: Bool { rethought != nil }
    var isToBeReplaced: Bool { rethought?.replaces == true }
    /// "Cancel walk". Only when something would be lost there's one more question.
    func cancelWalk() { rethought?.replaces = false; changeOfPlan() }
    /// "Replace it". The walk stays planned until they've said yes to another one.
    func replaceWalk() {
        guard let o = inQuestion else { return }
        rethought?.replaces = true
        if asksFirst(about: o).isEmpty { Task { await lookForAnother(than: o.id) } } else { reconsidered = (o.id, [], { [weak self] in await self?.lookForAnother(than: o.id) }) }
    }
    private func lookForAnother(than id: Outing.ID) async { keepThePlan(); guard stall.plan?.id == id else { return }; stall.replacesPlan(); await lookAgain() }
    /// What they're looking at takes the place of nothing any more. The old plan is still there.
    func stopReplacing() { stall.keepsPlan() }
    /// Back from what's up, while it was to take the place of a plan: that one goes up again.
    func backToThePlan() -> Bool { guard stall.isReplacing, let old = stall.replaced else { return false }; stall.keepsPlan(); return show(old) }
    /// One step back from the second question is the first one, if they came that way.
    func backFromTheQuestion() { let was = rethought; keepThePlan(); rethought = was }
    /// What they have to hear before that: an order that may be in, then whatever they did on somebody else's page, and last who counts on it. One that turns out not to be on takes its question away with it.
    private func asksFirst(about o: Outing) -> [Matter] { (run(for: o)?.mayBeOrdered == true ? [.cancel] : []) + (rethought?.id == o.id && run(for: o)?.isOff == false && run(for: o)?.mayHaveSeat == true ? [.seat] : []) + o.done.map { .drop($0) } + (counting(on: o).isEmpty ? [] : [.tells(counting(on: o).map(\.id))]) }
    private func question(about o: Outing) -> Matter? { reconsidered.flatMap { asked in asked.id == o.id ? asksFirst(about: o).first { !asked.agreed.contains($0) } : nil } }
    /// With something else on at that time the plan is under the board that says so.
    var inQuestion: Outing? { stall.planned(reconsidered?.id) ?? (isTorn ? torn?.new : nil) ?? (stall.phase == .closed(.busy) ? stall.plan : stall.current) }
    func asksToCancel(_ o: Outing) -> Bool { question(about: o) == .cancel }
    func keepThePlan() { reconsidered = nil; torn = nil; rethought = nil }
    /// They've read it, and still want to. After the last one the plan is off.
    func agree(to matter: Matter) {
        guard let o = inQuestion else { return }
        let instead = reconsidered?.instead
        reconsidered = (o.id, (reconsidered?.agreed ?? []).union([matter]), instead)
        guard question(about: o) == nil else { return }
        // Whoever counts on it was the last question, and the button that said so has just been tapped. When another walk is to take its place they hear it with the yes to that.
        let all = isToBeReplaced ? [] : counting(on: o); if !all.isEmpty { for one in all { stall.tellItsOff(one.id) }; saySo() }
        guard let instead else { return changeOfPlan(isSure: true) }
        keepThePlan(); Task { await instead() }
    }
    /// Two walks at the same time. Nobody is at both, so they're asked which one it is, and until they've said so nothing changes.
    struct Torn {
        let new: Outing, over: [Outing]
        /// It's the suggestion that's up. If that goes, so does the question.
        var isUp = true
        /// What happens when it's the new one, with the ones that go for it, and what else there is to do when it isn't. Mostly that's nothing: what they had is what they have.
        let then: @MainActor (Set<Outing.ID>) async -> Void
        var otherwise: @MainActor () -> Void = {}
    }
    private(set) var torn: Torn?
    /// As long as it's still so: the suggestion is up, and the two are at the same time.
    private var isTorn: Bool { torn.map { torn in (!torn.isUp || stall.current?.id == torn.new.id) && !stall.clashes(with: stall.planned(torn.new.id) ?? torn.new, now: now).isEmpty } ?? false }
    /// True when there's something to ask, and then whoever calls this waits for the answer.
    private func asksWhich(_ o: Outing, isUp: Bool = true, insteadOf ids: Set<Outing.ID>, then: @escaping @MainActor (Set<Outing.ID>) async -> Void, otherwise: @escaping @MainActor () -> Void = {}) -> Bool {
        let over = stall.clashes(with: o, now: now); guard !over.allSatisfy({ ids.contains($0.id) }) else { return false }
        torn = Torn(new: named(o).asOf(now), over: over, isUp: isUp, then: then, otherwise: otherwise); return true
    }
    /// A shop or a friend has moved one of their walks onto another. That's asked once each time the app is opened, for as long as it's so.
    private func asksAboutTwo() {
        guard torn == nil, let (one, two) = stall.overlap(now: now) else { return }
        func off(_ id: Outing.ID) { stall.drop(id, now: now); isOff() }
        torn = Torn(new: two, over: [one], isUp: false, then: { _ in off(one.id) }, otherwise: { off(two.id) })
    }
    /// What goes with one of them, in words. A suggestion has nothing yet.
    func costs(_ o: Outing) -> String? { stall.planned(o.id) == nil ? nil : stall.about(o.id).flatMap(words.costs) }
    /// The one they've tapped. Whatever hangs on a walk that goes is asked about before it does, the way "Change of plan" does.
    func choose(_ id: Outing.ID) {
        guard let torn else { return }
        self.torn = nil; let over = torn.over.map(\.id)
        if id == torn.new.id { giveUp(over) { await torn.then(Set(over)) } } else { giveUp([torn.new.id]) { [weak self] in torn.otherwise(); self?.show(id) } }
    }
    private func giveUp(_ ids: [Outing.ID], then: @escaping @MainActor () async -> Void) {
        guard let id = ids.first else { Task { await then() }; return }
        let rest = Array(ids.dropFirst())
        if let o = stall.planned(id), !asksFirst(about: o).isEmpty { reconsidered = (id, [], { [weak self] in self?.giveUp(rest, then: then) }) } else { giveUp(rest, then: then) }
    }
    /// Calls the plan off, order and all. With one out it asks first, because that may be too late to cancel. What they arranged by themselves only they can take back. A table is just given back.
    func changeOfPlan(isSure: Bool = false) {
        let o = inQuestion; if !isSure, let o, !asksFirst(about: o).isEmpty { reconsidered = (o.id, [], nil); return }
        keepThePlan()
        stall.changeOfPlan(now: now); if let o { stall.rest(on: o.leave, calendar: calendar) }
        isOff()
    }
    /// The plan is, so nothing that was set for it may come any more.
    private func isOff() {
        talk(); remindAnew()
        // Out on another one, that one's word and its card stay.
        if case .walking = stall.phase {} else { bell?.cancel(.arrival); card?.hide() }
        tease()
    }
    /// Undoes the last "not today" or change of plan, and puts back whatever the phone was holding for it. An order that was called off stays off, and the plan says so.
    func back() async {
        guard stall.canGoBack else { return }
        searching = nil; dropNext()
        stall.back(now: now)
        ring()
        // If its time has gone, this looks for something else, just as opening the app would.
        stall.wake(now: now, calendar: calendar)
        sendRunner(); talk()
        switch stall.phase {
        case .looking: await search()
        case .going: await remind()
        case .walking(let o, let start):
            if now < start + Double(o.minutes) * 60 + 1800 { onCard = words.inPocket(run(for: o)); card?.show(o, from: start, saying: onCard) }   // the card gives up half an hour after you should be there
            if stall.remindsThere, await bell?.mayNotify() == true, case .walking(_, start) = stall.phase { bell?.notify(.arrival, words.arrival(o), at: start + Double(o.minutes) * 60) }
        default: break
        }
    }
    func pick(_ shout: Shout) { stall.pick(shout) }
    func say(_ shout: Shout) { stall.say(shout, now: now, calendar: calendar, hasHealth: health != nil); finish() }
    /// Nil when they'd rather not say, or have taken it back.
    func tookItsPlace(_ did: Bool?) { stall.tookItsPlace(did, now: now) }
    /// What else gets you out may stay open until tomorrow, and tomorrow's sign goes up all the same.
    private func finish() {
        // With another walk planned that one is up by now, and this one is over all the same.
        let isAsked = stall.phase == .asking; if case .paid = stall.phase { return }
        // Done before it was worked out: then it doesn't come up over whatever they're looking at by now.
        if !isAsked, worked == nil { working?.cancel() }
        talkToCoach()
        tease(); if !isAsked { surprise(); askAboutHealth() }
    }

    private func tease() {
        var random = SystemRandomNumberGenerator()
        // What the board says about the next walk is what this is about too, and so is what it found by itself.
        let isToday = lookedAhead == Stall.key(now, calendar)
        if let next = isToday && worked != nil ? worked : stall.foundAhead(now: now), stall.promise(next, calendar: calendar) { return ring() }
        _ = stall.tease(now: now, calendar: calendar, using: &random)
        ring()
    }
    /// Sets whatever there is to say in the coming days, in place of what was set before, and asks iOS to wake the app for the next look. What and when is the kit's to say.
    /// It's called after every look and every answer and when the app is put away, because nobody can count on being woken.
    /// Before the phone was ever unlocked nobody can read what they've asked for. So whatever is set stays, and the next try is in an hour.
    private func ring() {
        guard stall.isPractice != true, !isLocked else { return }
        keepCoachBell()
        let all = stall.headsUps(busy: readsCalendar ? taken : nil, now: now, calendar: calendar), kinds = OnPhone.Kind.teasers
        for (kind, up) in zip(kinds, all) { bell?.notify(kind, words.note(up), at: up.at) }
        for kind in kinds.dropFirst(all.count) { bell?.cancel(kind) }
        guard readsCalendar else { alarm?.wake(at: triesAgain); return }
        stall.willRing(all, now: now); alarm?.wake(at: [stall.wakes(busy: taken, now: now, calendar: calendar), triesAgain].compactMap(\.self).min())
    }

    // MARK: The walks they've planned

    /// Puts one of them up, from the start, from the calendar or from a word about it.
    @discardableResult func show(_ id: Outing.ID) -> Bool {
        searching = nil; keepThePlan(); guard stall.show(id, now: now) else { return false }
        dropNext(); looksAtPaying(); Task { await checkPlan() }; getToKnow(id); return true
    }
    /// One is off, whichever it is. What's been ordered or booked for it is asked about first, the way "Change of plan" does.
    func drop(_ id: Outing.ID) { if stall.plan?.id != id { show(id) }; if stall.plan?.id == id { changeOfPlan() } }

    // MARK: The next walk

    /// Worked out at the end of a day: after a walk, and after "Not today". It's never saved, and it's no plan until they say so.
    var next: Next? {
        guard lookedAhead == Stall.key(now, calendar) else { return nil }
        return switch stall.phase { case .closed(.finished), .closed(.declined): worked; default: nil }
    }
    private(set) var worked: Next?
    /// The day that was. By tomorrow it's old, and there's a sign of its own.
    private var lookedAhead: String?
    @ObservationIgnored private var working: Task<Void, Never>?
    /// From where they set out, because now they're at the shop. Nobody knows where that was once the app's been closed and there's no way there on the map.
    private func lookAheadFromHome() {
        // With another one planned nobody has to look for the next.
        guard stall.plans.isEmpty || stall.isPlannedFor(now: now) else { return }
        let start = stall.current?.trail?.dots.first.map { Here(latitude: $0.latitude, longitude: $0.longitude) }
        if let from = startedFrom ?? start { lookAhead(from: from) }
    }
    /// The same look as any other, for the days after this one. It's one question to the map for each thing, none for what would do instead, and one to the helper.
    /// Somebody can say no four times in a minute, so after a no it waits until that was the last one.
    /// Nobody asked for it, so nobody's asked where they are for it either.
    private func lookAhead(from start: Here?, after wait: Duration = .zero) {
        // Whoever has their walks planned has enough of them as soon as every day that should have one does.
        guard !stall.isPlannedFor(now: now) || stall.mayLookAhead(now: now, calendar: calendar) else { return }
        dropNext()
        working = Task {
            try? await Task.sleep(for: wait)
            var from = start; if from == nil, knowsWhere { from = try? await self.here(); if let from { isAround(from) } }
            guard !Task.isCancelled, let from, let found = await find(from: from) else { return }
            worked = found; lookedAhead = Stall.key(now, calendar); if startedFrom == nil { startedFrom = from }
            if next != nil { tease() }
        }
    }
    /// The one way to it, whether the app is open or iOS has woken it. `isRough` is from about where they were, because then nobody says where they are.
    private func find(from here: Here, isRough: Bool = false) async -> Next? {
        await readCalendar()
        let busy = readsCalendar ? taken : nil, was = stall
        let look = await stall.lookAhead(from: here.dot, known: known(over: here.dot).map { ($0.sky, $0.asked) }, free: busy, Lookout(world: world, here: here, noted: stall.allNoted), cards: cards, now: now, calendar: calendar)
        // Somebody who has done something meanwhile has made it old.
        guard !Task.isCancelled, stall.plans.map(\.id) == was.plans.map(\.id) else { return nil }
        stall.hear(look.closed, now: now)
        // The same look fills the days ahead for whoever has asked for that. Then there's no next walk to keep, because it's planned already.
        if stall.isPlannedFor(now: now) { await arePlanned(stall.fillDays(from: look, isRough: isRough, now: now, calendar: calendar)); return nil }
        let next = stall.next(from: look, free: busy, now: now, calendar: calendar)
        if busy != nil { stall.found(next, by: look, isRough: isRough, now: now, calendar: calendar); ring() }
        return next
    }
    private func dropNext() { working?.cancel(); worked = nil }
    /// They'd rather not say yet. The sign goes up by itself all the same.
    func passNext() { worked = nil }
    /// One tap, and it's the plan. Only now does anything go anywhere: into their calendar, to the helper, and onto the lock screen.
    func keepNext() async {
        guard let next else { return }
        // They may have planned something at that time since. Then it goes up, and its yes asks which one it is.
        guard stall.clashes(with: next.outing, now: now).isEmpty else { return seeAllNext() }
        stall.keep(next, with: friends?.friends, now: now, calendar: calendar); await isKept(next.outing)
    }
    /// What follows from that yes, wherever they've said it. None of it orders or holds anything.
    private func isKept(_ o: Outing) async {
        dropNext(); ring()
        readUp(on: o)
        await goOn(); await checkPlan()
    }
    func seeAllNext() {
        guard let next else { return }
        stall.seeAll(next, now: now); dropNext(); ring()
        readUp(on: next.outing)
    }

    // MARK: The weather

    /// The last forecast, and where it's for. For ten minutes it does for the next look too, so four of them in a minute don't ask four times.
    private struct Forecast { var sky: Sky, asked: Date, over: Dot }
    private var forecast: Forecast?
    private func known(over dot: Dot) -> Forecast? { forecast.flatMap { (0..<600).contains(now.timeIntervalSince($0.asked)) && $0.over.meters(to: dot) < 10_000 ? $0 : nil } }
    /// `since` is for whoever needs one that isn't older than that.
    @discardableResult private func weather(over dot: Dot, since: Date = .distantPast) async -> Forecast? {
        if let known = known(over: dot), known.asked >= since { return known }
        let world = world, it = onItsWay(over: dot).flatMap { $0.asked >= since ? $0 : nil } ?? Coming(sky: Task { try await world.sky(over: Here(latitude: dot.latitude, longitude: dot.longitude)) }, asked: now, over: dot)
        nextLook = it
        let sky = try? await it.sky.value
        if nextLook?.sky == it.sky { nextLook = nil }
        guard let sky, !sky.isEmpty else { return nil }
        let new = Forecast(sky: sky, asked: it.asked, over: dot)
        // An older one can come in last.
        if (forecast?.asked ?? .distantPast) <= new.asked { forecast = new }
        return new
    }
    /// One that's been asked for and isn't here yet. Whoever else needs it by then waits for the same one.
    private struct Coming { var sky: Task<Sky, any Error>, asked: Date, over: Dot }
    @ObservationIgnored private var nextLook: Coming?
    private func onItsWay(over dot: Dot) -> Coming? { nextLook.flatMap { $0.over.meters(to: dot) < 10_000 ? $0 : nil } }
    /// For as long as the app's open, a plan's forecast doesn't get old either.
    func keepAnEyeOnIt() async {
        async let theirs: Void = listenToCalendar(); async let friends: Void = tellThemOnceConnected()
        while (try? await Task.sleep(for: .seconds(60))) != nil { if stall.plans.contains(where: { stall.about($0.id)?.isStale(now: now) == true }) { await checkPlan() } }
        await theirs; await friends
    }
    /// A plan is only as good as its forecast and the door it leads to, so old news is asked for again. What's in a plan's way is asked about each time the app is opened.
    /// Each of the walks they've planned has its own weather and its own door. They mostly begin in the same place, so one forecast does for all of them.
    func checkPlan() async { for o in stall.plans { await check(o.id) } }
    private func check(_ id: Outing.ID) async {
        guard let stall = stall.about(id), let o = stall.plan, leaving == nil else { return }
        // Something of theirs can have landed on it, and another time for it needs the weather.
        let isDue = stall.hasTurned || stall.isStale(now: now) || stall.isPlanGone || stall.clash(in: taken) != nil
        guard isDue || stall.isUnread && isNews(from: o) else { return }
        let door = Task { await hear(from: o, within: .seconds(4)) }, forecast = isDue ? await weather(over: o.spot.at) : nil
        // Reading up on a place can take longer than a forecast. Bad news about the weather doesn't wait for that, and what comes later still counts.
        let soon = await within(.seconds(2)) { await door.value }
        await judge(o, by: forecast, soon ?? [:])
        if soon == nil { await judge(o, by: forecast, door.value) }
    }
    /// `said` is what places say about themselves by now, the plan's own among them.
    private func judge(_ o: Outing, by known: Forecast?, _ said: [String: PlaceCard], leaving: Date? = nil) async {
        guard let was = stall.about(o.id), known != nil || !said.isEmpty || was.isPlanGone || was.landed != nil || was.clash(in: taken) != nil else { return }
        // When nobody's there, what they could do instead goes by the weather. Otherwise the last forecast is still good.
        let isShut = stall.isShut(o, leaving: leaving, cards: said, now: now, calendar), forecast = known != nil || !isShut ? known : await within(.seconds(2)) { [weak self] in await self?.weather(over: o.spot.at) } ?? nil
        let busy = await world.busy(Planner.span(from: now), besides: stall.allNoted)
        var random = SystemRandomNumberGenerator()
        guard stall.on(o.id, { $0.check(forecast?.sky, asked: forecast?.asked ?? now, cards: said, leaving: leaving, busy: busy, at: o.spot.at, now: now, calendar: calendar, using: &random) }) != nil else { return }
        if let forecast { keepFreeIfItIs(forecast.sky, Here(latitude: o.spot.latitude, longitude: o.spot.longitude)) }
        tellOfNews(busy)
        if hasRunner { stall.on(o.id) { $0.sendRunner() } }   // what they sell may only be known now
        await goOn()
    }
    /// Something is in the way of the plan by now. On the board it's up already, and whoever hasn't got the app open hears it once.
    private func tellOfNews(_ busy: [DateInterval]) {
        var kinds = OnPhone.Kind.clashes[...], isOpenAgain = false
        for id in stall.plans.map(\.id) {
            guard let one = stall.about(id), one.hasTurned else { continue }
            // One that was planned for them, and that they've never said yes to, needs no question: there's another one in its place, and that's said.
            if stall.isTheirsToReplace(id) {
                let then = one.newsRings(busy: busy, now: now, calendar: calendar); guard let change = stall.replace(id, now: now, calendar: calendar) else { continue }
                if let new = change.now { sendAhead([new]) } else { isOpenAgain = true }
                if !isUp, let then, let kind = kinds.popFirst() { bell?.notify(kind, words.changed(change, for: stall.planned(change.now), now: now), at: then) }
                continue
            }
            if isUp { stall.on(id) { $0.newsIsTold(at: now) }; continue }
            guard let then = one.newsRings(busy: busy, now: now, calendar: calendar), let note = words.clashed(one, now: now), let kind = kinds.popFirst() else { continue }
            bell?.notify(kind, note, at: then); stall.on(id) { $0.newsIsTold(at: then) }
        }
        for kind in kinds { bell?.cancel(kind) }
        // That day has nothing any more, so it's looked for once more. Without the app open whoever has woken it does that right after this.
        if isOpenAgain, isUp { lookAheadUnasked() }
    }
    /// What the place says by now that they're about to go to, and what was beside it. It's only asked for if nobody has heard from there for an hour.
    private func hear(from there: Outing, within time: Duration) async -> [String: PlaceCard] {
        let world = world
        return await cards.hear(from: there, stall.about(there.id)?.beside ?? stall.beside, at: now, calendar, within: time) { await world.cards($0) }
    }
    /// Whether that would keep them waiting.
    private func isNews(from there: Outing) -> Bool { hasRunner && cards.isNews(from: there, at: now) }
    /// They've read what the weather does and go anyway. A plan stays as it was, and whoever was on their way out is out.
    func goAnyway() async {
        let wasLeaving = stall.wasLeaving
        stall.goAnyway(now: now, calendar: calendar)
        if wasLeaving, case .going(let o) = stall.phase { return go(o) }
        await goOn()
    }
    /// The same for a suggestion that a warning has moved: it looks once more, for the time that would have been without it.
    func goAnyway(with o: Outing) async {
        searching = nil
        stall.goAnyway(with: o, now: now, calendar: calendar)
        talk()
        await search()
    }
    /// They've looked out of the window.
    func looksFine() async { stall.looksFine(now: now); await goOn() }
    /// One of the good days instead. If that's the plan itself, it just stays the plan.
    func take(_ row: Outing) async {
        await turn { $0.take(row, now: now) }
    }
    /// What else was up when they chose.
    func seeOthers() async { await turn { $0.seeOthers(now: now) } }
    private func turn(to next: (inout Stall) -> Void) async {
        next(&stall)
        if case .offer(let lead) = stall.phase {
            // It may have been a while since anybody looked from here.
            if startedFrom == nil { startedFrom = try? await self.here() }
            readUp(on: lead)
        }
        await goOn()
    }
    private func goOn() async {
        talk()   // an order may have been called off
        // The reminder goes the way of the plan: down while the weather's in the way, and up again when it isn't.
        await remind()
        if stall.phase == .looking { await search() }
    }
    /// What rings for the walks they've planned, for each of them on its own. It's all set again from what's planned by now, so nothing that makes, moves or drops one has to think of the others.
    private func remind() async {
        func all() -> [(OnPhone.Kind, Words.Reminder?)] {
            let some = words.reminders(stall, atMost: OnPhone.Kind.nudges.count, now: now)
            return zip(OnPhone.Kind.nudges, OnPhone.Kind.warnings).enumerated().flatMap { i, kinds in [(kinds.0, stall.remindsBefore && i < some.count ? some[i].nudge : nil), (kinds.1, stall.reminds?.isAny != false && i < some.count ? some[i].warning : nil)] }
        }
        for (kind, said) in all() where said == nil { bell?.cancel(kind) }
        guard await bell?.mayNotify() == true else { return }
        // The answer can take a moment, and they may have moved on.
        for (kind, said) in all() { if let said { bell?.notify(kind, said.note, at: said.at) } else { bell?.cancel(kind) } }
    }
    /// One of them is gone, so nothing that was set for it may come any more. That goes at once, and what the others have is set again.
    private func remindAnew() {
        for kind in OnPhone.Kind.nudges + OnPhone.Kind.warnings + OnPhone.Kind.clashes { bell?.cancel(kind) }
        let before = reminding; reminding = Task { await before?.value; await remind() }
    }
    @ObservationIgnored private var reminding: Task<Void, Never>?
    /// Rings while the app is closed. A test listens in here.
    @ObservationIgnored lazy var bell: (any Bell)? = phone

    // MARK: The runner

    private var runner: (any Runner)? { (world as? any Runner).flatMap { $0.hasRunner ? $0 : nil } }
    var hasRunner: Bool { runner != nil }
    /// Whether setup has anything to turn on. For a guest that comes with signing in.
    var hasExtras: Bool { !stall.isGuest && (hasRunner || health != nil) }
    func runnerRules() async -> RunnerRules? { await runner?.rules() }
    func run(for o: Outing) -> Run? { stall.run(for: o.id) }
    /// What there is to do ahead for the plan, one thing at a time.
    var ahead: Ahead? { stall.ahead(isSilent: isRunnerGone, canText: reach.texts, now: now, calendar: calendar) }
    /// What's been ordered, held or booked for the plan, and by whom.
    var arranged: [Words.Line] {
        // Out there nothing's left to ask for, so an order is only worth a line if there was one.
        let isOut = if case .walking = stall.phase { true } else { false }, order = isOut && stall.run?.isWanted != true && stall.former == nil ? nil : says
        return (order.map { [Words.Line(heading: stall.run.flatMap(words.heading), text: $0)] } ?? []) + words.seats(stall, silent: isRunnerSilent) + [call?.line].compactMap(\.self)
    }
    /// How it ended for all of that, once the plan is off.
    var closing: String? { words.closing(stall, silent: isRunnerSilent) }
    /// How it's getting on with the order, in a sentence.
    var says: String? { isAtTheDoor ? checking : readsQuietly ? nil : words.order(stall, silent: isRunnerSilent) }
    /// The helper has only gone ahead to read, and the plan has something to say already: who's playing, that nobody knows their hours, or that their menu doesn't have it. That's the one line more there's room for, and what it finds there comes up in place of it.
    private var readsQuietly: Bool {
        guard let o = stall.plan, let run = stall.run, run.id == o.id, !run.isWanted, !run.isOff, stall.former == nil else { return false }
        return run.news?.state == .out && words.says(o, isExpected: stall.isExpected(o), now: now) != nil
    }
    private func sendRunner() { if hasRunner { stall.sendRunner(); talk() } }
    /// Their yes to what stands on the board: this, there, at that price. The button hands back what it was drawn with, and if that isn't on offer any more nothing is signed.
    func haveItReady(_ shown: Deal) { if let runner { stall.haveItReady(shown, pens: runner.pens, now: now); talk() } }
    /// What the last look before it shows, for that many of it.
    func lastLook(of many: Int?) -> LastLook { stall.lastLook(of: many, isSilent: isRunnerGone, now: now) }
    /// Nobody has heard from there for an hour, or the app was closed since, and a menu is only kept in memory. So whoever looks at the order has the place asked once more, and what else there is turns up on the board.
    func readsTheMenu() async {
        guard let o = stall.plan, !isRunnerGone, isNews(from: o) else { return }
        _ = await hear(from: o, within: .seconds(10)); menusRead += 1
    }
    private var menusRead = 0
    /// What else is on their menu, as far as the place has said lately, and that one instead.
    var otherDishes: [PlaceCard.Dish] { _ = menusRead; return isRunnerGone ? [] : stall.plan.map { stall.others(on: cards.lately(from: $0, at: now)) } ?? [] }
    func rather(_ dish: PlaceCard.Dish) { stall.rather(dish); talk() }
    /// They have what was waiting for them, or they say they didn't get it. On the way that also means that they're there.
    func hasIt(_ did: Bool) {
        guard stall.isAtTheCounter(now: now) else { return }
        let isOut = if case .walking = stall.phase { true } else { false }
        stall.hasIt(did, now: now, calendar: calendar); if isOut { isThere() }
    }
    func isNotThere() { stall.isNotThere() }
    /// The same for a table or a spot. `then` is what the board said that time makes of the walk.
    func hold(_ shown: Deal, _ then: Timed? = nil) { if let runner { stall.hold(shown, despite: then?.weather ?? [], over: then?.over ?? [], pens: runner.pens, now: now); talk() } }
    /// What there is that day: the forecast, and what's in their calendar. It's asked for when there's a time to pick, and what nobody knows isn't in the way of any.
    func lookAtThatDay() async {
        guard let o = stall.current else { return }
        let world = world, now = now, noted = stall.allNoted
        async let day = world.busy(Planner.span(from: now), besides: noted); let forecast = await weather(over: o.spot.at)
        thatDay = (o.id, forecast?.sky, await day)
    }
    private var thatDay: (of: Outing.ID, sky: Sky?, busy: [DateInterval])?
    var knowsThatDay: Bool { thatDay?.of == stall.current?.id }
    func with(_ starts: Date) -> Timed? { let day = knowsThatDay ? thatDay : nil; return stall.with(starts, sky: day?.sky, busy: day?.busy ?? [], now: now, calendar: calendar) }
    /// The new price isn't worth it to them.
    func goWithout() { stall.goWithout(); talk() }

    // MARK: On somebody else's page

    /// Off to do it themselves. That's written down first, so they're asked how it went however they come back.
    func turnTo(_ page: Page) { if page.isCheckout { pay() } else { stall.opens(page); if page.number == nil { look(at: page) } else { ask(page) } } }
    /// What this device can do. An iPad may have nothing to call with, and then the number is there to read.
    var reach: (calls: Bool, texts: Bool) { world.reach }
    /// Somebody there, by phone. After a message there's nothing to say until they answer, and one that was never sent asked nobody.
    private func ask(_ page: Page) {
        guard let seat = stall.current?.seat(on: page), page.isText || reach.calls else { return }
        let words = words.message(page, seat, now: now)
        Task { let isSent = await world.ask(at: page, words); if page.isText { if isSent { stall.waits(for: page.to, .first) } else { stall.tells(page.to, nil) } } }
    }
    /// The same number once more, to call it off. It's theirs, so only they can.
    func callOff(at page: Page) {
        guard let seat = inQuestion?.seat(on: page) else { return }
        let words = words.message(page, seat, isOff: true, now: now); Task { _ = await world.ask(at: page, words) }
    }
    /// They have it. With a time the plan goes by that from here on, so they're reminded in time for it and their calendar has it.
    func has(_ page: Page, at starts: Date?) {
        guard let starts, let o = stall.current else { return tells(page, true) }
        let was = stall.plans; stall.has(page.to, Seat(starts: starts, party: o.seat(on: page)?.party ?? stall.party(for: o)), now: now, calendar)
        if hasMoved(since: was) { talk(); Task { await isMoved() } }
    }
    /// Whoever's there couldn't say yet, and then that they have.
    func waits(for page: Page) { stall.waits(for: page.to) }
    func theyAnswered(_ page: Page) { stall.isAnswered(page.to) }
    /// Whether it can be opened once more. A page to pay on is only good for a while.
    func canOpen(_ page: Page) -> Bool { !page.isCheckout || stall.run?.checkout(now: now) != nil }
    /// Just the page, and nothing to ask about it.
    func look(at page: Page) { world.open(page) }
    /// What opens the page that somebody's words are from. Nil where there's none.
    func reading(_ origin: Origin?) -> (() -> Void)? { origin.map { origin in { [world] in world.open(origin) } } }
    /// How it went there. Nil if they'd rather not say.
    func tells(_ page: Page, _ did: Bool?) { stall.tells(page.to, did) }
    /// Something else instead, right away. After a no to a page, or without a word about it, and then it's asked again if they come back to the plan.
    func otherPlans(insteadOf page: Page? = nil) async {
        if let page { tells(page, false) }
        changeOfPlan()
        if stall.current == nil { await lookAgain() }
    }

    /// Something about the plan that can't wait. It takes the board for itself, one thing at a time.
    enum Matter: Hashable { case either(Outing.ID), change, seat, cancel, drop(Page), tells([Along.ID]), told(Page), snag(Run.Snag), pay(RunnerPay.State), counter }
    /// Whether to cancel is what they asked about themselves, so that comes first. Paying is next, because it's only open for a while. Then how it went on the page they're back from, because only they know that.
    /// While there's no page to pay on yet, anything else is worth more than hearing that.
    var matter: Matter? {
        // What hangs on a plan they're letting go of, whichever is up.
        if let o = stall.planned(reconsidered?.id), let first = question(about: o) { return first }
        if case .going(let o) = stall.phase, rethought?.id == o.id { return .change }
        if isTorn, let torn { return .either(torn.new.id) }
        switch stall.phase {
        // With something else on at that time the plan is under that board, and so is the question.
        case .closed(.busy): return inQuestion.flatMap(question)
        case .going(let o), .walking(let o, _):
            let run = run(for: o), due = run?.due(now: now).map(Matter.pay)
            // Whether they paid at a real restaurant only they know, and there's nothing else to know about it.
            if let page = o.unsaid?.page, page.isCheckout, question(about: o) == nil { return .told(page) }
            // Whoever opens the app at the counter wants to know what to say there, and nothing else.
            if stall.isAtTheCounter(now: now), question(about: o) == nil { return .counter }
            return question(about: o) ?? due.flatMap { $0 == .pay(.asking) ? nil : $0 } ?? o.unsaid.map { .told($0.page) } ?? run?.snag(isSilent: isRunnerGone).map { .snag($0) } ?? due
        case .paid: return stall.isAtTheCounter(now: now) ? .counter : nil
        default: return nil
        }
    }
    func goOn(after snag: Run.Snag) { stall.goOn(after: snag) }
    func goOn(after state: RunnerPay.State) { stall.goOn(after: state) }

    // MARK: Paying at Square

    /// Square's page is up. Cancelling this puts it away.
    @ObservationIgnored private var visit: Task<Void, Never>?
    /// They've just come back from it, so nobody waits before asking.
    @ObservationIgnored private var isBack = false
    /// And after that it's asked once more.
    @ObservationIgnored private var isOnceMore = false
    /// Nobody's looking at the app.
    @ObservationIgnored private var isAway = false
    @ObservationIgnored private var asked: ContinuousClock.Instant?
    @ObservationIgnored private var countdown: Task<Void, Never>?
    /// What the lock screen says to say at the counter.
    @ObservationIgnored private(set) var onCard: String?
    /// Opens the page they pay on. While it's up Square is asked how it stands, and as soon as that's settled the page goes away by itself.
    /// Closing it proves nothing. So it's asked at once, and once more after that, because within two seconds the same answer comes again.
    /// At a real restaurant there's nothing to ask, neither while it's up nor after. So nothing here ever closes it, and when they're back they're asked instead.
    func pay() {
        guard visit == nil, let page = stall.run?.checkout(now: now) else { return }
        if stall.run?.sale != nil { stall.opens(page); visit = Task { await world.pay(on: page); visit = nil }; return }
        visit = Task { await world.pay(on: page); visit = nil; isBack = true; looksAtPaying() }
        looksAtPaying()
    }
    private func looksAtPaying() { if stall.looksAtPaying(now: now) { talk() } else { isBack = false } }
    /// The app is closed or behind another. Asking how it stands goes on when it's opened again.
    /// Whatever there is to say while it's closed is set by now, because nobody knows when it's looked at next.
    func rest() { if isUp { hasHeardIt() }; hasComeForThis = false; isAway = true; isUp = false; nap?.cancel(); ring() }
    private func hear(_ told: RunnerPay) {
        stall.hear(told); tellsOfIt()
        // One that waits says how it stands when it's up. The page they have open is about this one.
        guard [stall.run?.id, stall.former?.id].contains(told.trip) else { return }
        let isOpen = [.asking, .unpaid, .unsure].contains(told.state); if !isOpen, stall.run?.sale == nil { visit?.cancel() }
        if case .walking(let o, _) = stall.phase, let line = words.inPocket(run(for: o)), line != onCard { onCard = line; card?.add(line) }
        isOnceMore = isBack; if visit != nil || isBack { isBack = false; stall.looksAtPaying(now: now) }
        // They may have paid in the last second, so it's asked once more when their time is up. Without an answer to that it's asked on, and each time the board looks at the clock.
        countdown?.cancel(); guard isOpen, let until = stall.run?.pay?.until else { return }
        countdown = Task { if (try? await Task.sleep(for: .seconds(max(0, until.timeIntervalSince(now))))) != nil { looksAtPaying() } }
    }
    /// How long until Square may be asked again. It's every two seconds while they have the page open or are waiting for it, and not that often while they walk.
    private var pause: Duration {
        guard let asked, !isBack else { return .zero }
        return max(.zero, moment * RunnerPay.every * (visit != nil || isOnceMore || matter == .pay(.asking) ? 1 : 5) - (.now - asked))
    }

    // MARK: Practice

    /// Practice, with the same helper and nothing else of this day's.
    func practise() -> PracticeModel { PracticeModel(world as? any World & Runner, mayRead: { [weak self] in self?.stall.mayRead == true }, degrees: degrees, isPad: isPad, clock: clock, caller: caller) }
    /// The call to the place this plan is for. Only a day of practice has one, see `CallModel`.
    var call: CallModel?
    func phoned(_ it: Phoning) { stall.phoned(it) }
    /// What a call takes from this day: the pen of the account that's signed in here, what they go by, their week, and the lock screen.
    private var caller: CallModel.Caller {
        .init(pen: { [weak self] in self.flatMap { it in it.runner.flatMap { it.stall.penForACall(from: $0.pens) } } }, name: { [weak self] in self?.stall.callName }, week: { [weak self] in self?.stall.rules.week ?? 0 }, spent: { [weak self] in self?.stall.spent(on: $0) }, tells: { [weak self] in if let self { bell?.notify(.call, $0, at: .now + 1) } })
    }
    /// Out of an order that's only practice, in the middle of it. It's called off once, and nobody waits to hear what came of that.
    func leavesPractice() {
        stall.leavesPractice(now: now); call?.hangUp()
        talking?.cancel(); settling?.cancel(); nap?.cancel(); visit?.cancel(); countdown?.cancel(); isAway = true
        if let runner, let ask = stall.toSay, case .stop = ask { Task { _ = await runner.tell(ask) } }
        takesBackTheYes()
    }

    /// Between two asks for the same thing. A runner that's away gets four times as long.
    @ObservationIgnored var moment = Duration.seconds(1)
    @ObservationIgnored private var talking: Task<Void, Never>?
    @ObservationIgnored private var nap: Task<Void, Never>?
    /// Says whatever there is to say, one thing at a time, and passes on the answers until there's nothing left.
    private func talk() {
        nap?.cancel(); ordersByItself()
        guard talking == nil, let runner, stall.toSay != nil else { return }
        let pocket = phone?.linger()
        talking = Task {
            var unanswered = 0, isThere = false
            while !Task.isCancelled, let ask = stall.toSay {
                if case .pay = ask {
                    // An order that nobody tapped for is told on the lock screen, and for that somebody has to ask for its page once.
                    if isAway, !stall.waitsForItsPage { break }
                    if pause > .zero { await rest(for: pause); continue }
                }
                let said = stall.withPurse(ask, now: now)
                if await tell(runner, said) { unanswered = 0; isThere = false } else {
                    unanswered += 1
                    // A runner from before every yes was signed answers everything but that. So it's asked for news. If that comes, the yes goes once more, and then nobody waits for it any longer.
                    if unanswered >= 3, case .go(let trip) = said, trip.yes != nil, await tell(runner, .news(trip.trip)) {
                        if isThere, stall.toSay == ask { stall.nobodyTakesIt(trip.trip) }
                        isThere = true; continue
                    }
                    isRunnerGone = unanswered >= 3
                }
                // Nobody's waiting for a line about wontons, so a runner that's away gets three tries. An order or a table is worth more than that.
                if unanswered >= 3, !stall.isAsked(by: ask) { break }
                // Anything new goes straight out. The same again waits a moment.
                guard let next = stall.toSay, next == ask || next.isJustAsking else { continue }
                // Paying has a pace of its own, whatever was asked before.
                if case .pay = next { continue }
                await rest(for: moment * (unanswered > 0 ? 4 : 1))
            }
            talking = nil; pocket?.done()
        }
    }
    private func rest(for wait: Duration) async { let nap = Task { _ = try? await Task.sleep(for: wait) }; self.nap = nap; await nap.value }
    /// One ask, and whether there was an answer.
    private func tell(_ runner: any Runner, _ ask: RunnerAsk) async -> Bool {
        if case .pay(let trip) = ask {
            asked = .now
            guard let told = await runner.pay(trip) else { isRunnerSilent = true; isBack = false; return false }
            isRunnerSilent = false; isRunnerGone = false; hear(told); return true
        }
        // Whatever this is about, what came of it for the money is asked right after.
        asked = nil
        guard let news = await runner.tell(ask) else { isRunnerSilent = true; return false }
        let was = stall.plans
        isRunnerSilent = false; isRunnerGone = false; stall.hear(news, to: ask, now: now, calendar: calendar); ordersByItself(); tellsOfIt()
        if hasMoved(since: was) { Task { await isMoved() } }
        return true
    }
    /// It goes by the table now, so they're reminded in time for that, and it's the weather then that counts.
    private func isMoved() async { asksAboutTwo(); await remind(); await checkPlan() }
    /// Whether one of the walks they've planned is at another time by now.
    private func hasMoved(since was: [Outing]) -> Bool { stall.plans.contains { o in was.contains { $0.id == o.id && $0.leave != o.leave } } }

    // MARK: Apple Health

    /// What iOS says about putting walks in there, from the last time it was asked.
    private(set) var healthLeave = Lets.Leave.unasked
    @ObservationIgnored private var filling: Task<Void, Never>?
    /// Between two times it looks whether everything about a walk is there.
    @ObservationIgnored var breath = Duration.seconds(60)
    /// The question on the board after a walk, if there is one.
    var asksAfterAWalk: AfterAWalk? { stall.asksAfterAWalk(hasHealth: health != nil, maySignIn: false, hasPlans: true) }
    func cameUp(_ question: AfterAWalk) { stall.cameUp(question) }
    /// The one about Health has a board for itself, right after the walk and its new labels. See `ToHealthBoard`.
    private(set) var asksAboutHealth = false
    /// It has been on the screen since that walk, or since the app was started.
    @ObservationIgnored private var hasAskedAboutHealth = false
    private var mayAskAboutHealth: Bool { asksAfterAWalk == .health && stall.mayComeUpByItself && matter == nil }
    /// After a walk. One question is enough, so the next walk isn't offered on top of it. It goes up by itself all the same.
    private func askAboutHealth() { hasAskedAboutHealth = false; asksAboutHealth = mayAskAboutHealth; if asksAboutHealth { passNext() } }
    /// The app was closed before there was an answer, or before it got that far. Whoever is out, or has a walk to leave for, has something else to do.
    private func askAboutHealthAgain() {
        guard !hasAskedAboutHealth, stall.plan == nil, mayAskAboutHealth else { return }
        switch stall.phase { case .walking, .paid, .asking: break; default: asksAboutHealth = true }
    }
    /// It's up. However often SwiftUI makes that board anew, that's once.
    func healthCameUp() { guard !hasAskedAboutHealth else { return }; hasAskedAboutHealth = true; stall.cameUp(.health, byItself: true) }
    /// Yes or no, on that board or with the switch. iOS asks right after a yes, and only the first time.
    /// On a busy phone its sheet may never come up. Then nobody has said yes to iOS, no walk could go in, and it's still open here too: false, and they can tap again.
    @discardableResult func putInHealth(_ on: Bool) async -> Bool {
        guard let health else { return true }
        if on { await health.ask(); healthLeave = await health.leave(); if healthLeave == .unasked { return false } }
        stall.putInHealth(on, now: now); asksAboutHealth = false; return true
    }
    /// Puts in whatever finished walk isn't in there yet, one after another. It's called after every change and whenever the app is opened, so nothing that finishes a walk has to think of it.
    /// What was measured can come in late. While the app is up it looks again by itself, and otherwise the next time it's opened.
    private func putIntoHealth() {
        guard filling == nil, let health, stall.toHealth(now: now) != nil else { return }
        filling = Task {
            defer { filling = nil }
            while let walk = stall.toHealth(now: now) {
                healthLeave = await health.leave(); guard healthLeave == .yes else { return }
                if await health.take(walk, now: now) { stall.isInHealth(walk.id); continue }
                guard isUp else { return }; try? await Task.sleep(for: breath); guard isUp else { return }
            }
        }
    }

    // MARK: Steps and calories

    /// What was measured on each walk, as far as it's been read. It's only in here while the app is running: it isn't saved, and nothing else in the app goes by it.
    private var measured: [Outing.ID: Walked] = [:]
    /// Between two times it looks whether the numbers for the walk that's just over are there.
    @ObservationIgnored var glance = Duration.seconds(10)
    /// One of the two switches. iOS asks the first time each is turned on.
    func show(_ figure: Figure, _ on: Bool) async {
        guard let health else { return }
        stall.show(figure, on)
        if on { await health.ask(toRead: [figure.measure]) }
        await count()
    }
    /// Reads this week's walks again, and this one too.
    func count(_ walk: Outing.ID? = nil) async {
        let shows = stall.shows; guard let health, !shows.isEmpty else { return measured = [:] }
        for one in stall.toCount(now: now, calendar: calendar, and: walk) {
            let it = await health.walked(on: one, shows, now: now)
            // They've turned one of them on or off in the meantime, and that reads them all again.
            guard shows == stall.shows else { return }
            if let it, measured[one.id] != it { measured[one.id] = it }
        }
    }
    /// The phone takes a moment to save what it has measured, so the board after a walk looks again while it's up.
    func waitForCount(of walk: Outing.ID) async {
        guard health != nil, !stall.shows.isEmpty else { return }
        while !Task.isCancelled, stall.isCounted(walk) {
            await count(walk); if measured[walk] != nil { return }
            try? await Task.sleep(for: glance)
        }
    }
    /// What there is to show for one walk, of what's turned on. Nil when there's nothing.
    func walked(on walk: Outing.ID) -> Walked? { measured[walk]?.only(stall.shows).orNil }
    private var thisWeek: [Walked] { stall.toCount(now: now, calendar: calendar).compactMap { measured[$0.id]?.only(stall.shows) } }
    var walkedThisWeek: Walked? { thisWeek.reduce(Walked(), +).orNil }
    /// There were walks to read about, and nothing came of it. They may have said no to iOS, which doesn't tell.
    var hasNoNumbers: Bool { health != nil && !stall.shows.isEmpty && !thisWeek.isEmpty && walkedThisWeek == nil }

    // MARK: Walks planned for them

    /// The days ahead are being looked at for them.
    var isPlanning: Bool { planning != nil }
    private var planning: UUID?
    /// They've said how often, or changed it. Where that's theirs already it's looked for at once, and otherwise as soon as it is.
    func plan(_ rhythm: Rhythm) { let was = stall.plans.map(\.id); stall.setRhythm(rhythm, now: now, calendar: calendar); areOff(since: was); planAhead() }
    func stopPlanning() { let was = stall.plans.map(\.id); stall.stopPlanning(now: now); areOff(since: was) }
    /// They've just asked for it, so here iOS may ask where they are. The look that goes by itself never does that.
    func planAhead() {
        guard stall.isPlannedFor(now: now), stall.mayLookAhead(now: now, calendar: calendar) else { return }
        dropNext(); let this = UUID(); planning = this
        working = Task {
            defer { if planning == this { planning = nil } }
            var from = startedFrom; if from == nil { from = try? await here() }
            guard !Task.isCancelled, let from else { return }
            isAround(from); if startedFrom == nil { startedFrom = from }
            _ = await find(from: from)
        }
    }
    /// They're plans now, so everything that goes for a plan goes for these: what rings, what's in their calendar, and what there is to get ready. Nothing is ordered or held by that.
    private func arePlanned(_ new: [Outing]) async {
        ring(); guard !new.isEmpty else { return }
        sendAhead(new.map(\.id)); await remind()
        if !isUp, let at = stall.tellsPlanned(now: now, calendar: calendar), let note = words.planned(new, now: now) { bell?.notify(.planned, note, at: at) }
    }
    /// The helper looks up what those places sell and whether they'd hold a table, so there's something to say yes to.
    private func sendAhead(_ ids: [Outing.ID]) { guard hasRunner else { return }; for id in ids { stall.on(id) { $0.sendRunner() } }; talk() }
    private func areOff(since was: [Outing.ID]) { if stall.plans.map(\.id) != was { talk(); remindAnew(); ring() } }
    /// "Another one", for that day.
    func swap(_ id: Outing.ID) { let was = stall.plans.map(\.id); guard let new = stall.swap(id, now: now) else { return }; sendAhead([new.id]); areOff(since: was) }
    /// "Not that day." False when something's arranged there, and then it takes the board that asks about that.
    func skip(_ id: Outing.ID) -> Bool { let was = stall.plans.map(\.id); defer { areOff(since: was) }; return stall.skip(id, now: now) }
    func putBack(_ id: Outing.ID) { let was = stall.plans.map(\.id); stall.putBack(id, now: now); areOff(since: was) }
    func change(for id: Outing.ID) -> Change? { stall.change(for: id, now: now, calendar: calendar) }
    /// One that was planned for them is opened for the first time, so the way there and what's worth it on it are looked up now.
    private func getToKnow(_ id: Outing.ID) {
        guard let o = stall.plan, o.id == id, o.isPlanned == true, o.trail == nil else { return }
        Task { if startedFrom == nil, knowsWhere { startedFrom = try? await here() }; if let o = stall.plan, o.id == id { readUp(on: o) } }
    }
    /// Everything there is to hold or order ahead for them, for one yes.
    var forTheWeek: ForTheWeek? { hasRunner && !isRunnerGone && stall.isPlannedFor(now: now) ? stall.forTheWeek(now: now) : nil }
    func agree(to week: ForTheWeek) { if let runner { stall.agree(to: week, pens: runner.pens, now: now); talk() } }

    // MARK: The paid plan

    /// What it costs, and the days that are free first, as Apple says. Nil until it has.
    private(set) var offer: PlusOffer?
    /// Apple only plays the buying through in this copy, as in TestFlight.
    private(set) var isPlay = false
    /// Apple's sheet is up, or it's being asked again.
    private(set) var isAtTheShop = false
    /// What came of the last tap there. Nil when there's nothing to say.
    enum AtTheShop { case waits, failed, nothingThere, silent }
    private(set) var atTheShop: AtTheShop?
    /// Whether walks that are planned are theirs, and what there is to say about that.
    var hasPlus: Bool { stall.hasPlus(now: now) }
    var stands: String? { shop == nil ? nil : words.stands(stall.standing(now: now), stall.plus?.price) }
    func readTheShop() async {
        guard let shop else { return }
        async let play = shop.isPlay(), offered = shop.offered(), has = shop.has()
        let (isPlay, offer, heard) = await (play, offered, has)
        self.isPlay = isPlay; if let offer { self.offer = offer }
        let was = hasPlus; hear(heard); if !was, hasPlus { planAhead() }
    }
    private func hear(_ news: PlusNews?) { stall.hears(news); stall.isSeen(now: now); Task { await remindOfTheCharge() } }
    /// The one tap that starts it. Apple shows its own sheet, and only a yes there buys anything.
    func startPlus() async {
        guard let shop, !isAtTheShop else { return }
        isAtTheShop = true; atTheShop = nil; let said = await shop.buy()
        switch said { case .done: await readTheShop(); case .waits: atTheShop = .waits; case .failed: atTheShop = .failed; case .passed: break }
        isAtTheShop = false
    }
    func restorePlus() async {
        guard let shop, !isAtTheShop else { return }
        isAtTheShop = true; atTheShop = nil; let heard = await shop.restore(); if heard { await readTheShop() }
        isAtTheShop = false; if !hasPlus { atTheShop = heard ? .nothingThere : .silent }
    }
    func managePlus() async { await shop?.manage(); await readTheShop() }
    /// "Not now", on the card after a walk.
    func passPlus() { stall.passPlus() }
    /// Whoever leaves the board without a yes isn't asked again by any board that comes up by itself.
    func leavesTheShop() { atTheShop = nil; if !hasPlus { stall.passPlus() } }
    /// One word, the day before the free days end, for whoever lets it say something.
    private func remindOfTheCharge() async {
        guard let plus = stall.plus, let at = stall.costsSoon(now: now, calendar: calendar), let note = words.costsSoon(plus), await bell?.mayNotify() == true else { bell?.cancel(.charge); return }
        bell?.notify(.charge, note, at: at)
    }
    func readTerms() { (world as? RealWorld)?.outside.readTerms() }

    // MARK: What it knows

    var opinions: [Taste.Opinion] { stall.hunches }
    func forget(_ opinion: Taste.Opinion) { stall.forget(opinion.id) }
    func forgetEverything() { stall.forgetEverything(); if let circle { Task { await circle.forget() } }; measured = [:]; talkToCoach(); saysItsOff(); (later, ways, letsRing) = ([], [:], nil) }
    /// What's stored about whoever signs in, line by line. It's said before they do, and afterwards on the page about their account.
    var stored: [String] { words.stored(friends: circle != nil, picks: stall.getsHelp == true, mails: account?.takesMail == true, coach: stall.isCoached, wakes: stall.hasCoachBell, permit: permit != nil) }
    /// Where nobody can sign in nobody is a guest. What's saved doesn't say that, because the next copy may be another one, and neither does it say what takes an account.
    private static func mark(_ stall: inout Stall, canSignIn: Bool, sells: Bool, _ guestRules: Bool) { stall.canSignIn = canSignIn ? true : nil; stall.sells = sells ? true : nil; stall.guestRules = guestRules ? true : nil }
    /// Only for `AccountBook`, which keeps what it knows with everything else.
    func changeAccount<T>(_ by: (inout Stall) throws -> T) rethrows -> T {
        let was = stall.isHeldBack; defer { if stall.isHeldBack != was { isGuestOrNot() } }
        return try by(&stall)
    }
    /// They've signed in, or out. What they typed is read from now on, and friends can reach them, or neither of the two.
    private func isGuestOrNot() {
        letsRing = nil; talkToCoach(); saysItsOff()
        guard !stall.isHeldBack else { if friends == nil, let circle { Task { await circle.rests() } }; return }
        Task { await readTheRest() }
        if let friends { Task { await friends.wake(now: now); await letFriendsRing(); if let ring = rung { rung = nil; await opened(by: ring) } } }
    }
    func shareAnswers(_ on: Bool) { stall.sharesAnswers = on }

    /// Where private answers would go. Nil in every copy that hasn't been given an address.
    private var collector: (any Collector)? { world as? any Collector }
    var canAnswer: Bool { collector?.isOpen ?? false }
    var nextAnswer: PrivateAnswer? { stall.nextAnswer(now: now, calendar: calendar) }
    private func answerIfDue() async {
        guard canAnswer, let collector else { return }
        if let answer = stall.answer(now: now, calendar: calendar) { await collector.send(answer) }
    }

    /// The phone doesn't tell us whether it was sent, only that the invitation was opened.
    func opened(_ o: Outing) { stall.print(ReceiptLine(at: now, to: SweetWalkCore.say("Someone you choose"), sent: SweetWalkCore.say("You opened an invitation to \(o.spot.name)"))) }
    func openedPicture(of shout: String) { stall.print(ReceiptLine(at: now, to: SweetWalkCore.say("Someone you choose"), sent: SweetWalkCore.say("You opened a picture that says \u{201C}\(shout)\u{201D}"))) }

    func openedLink() { stall.print(ReceiptLine(at: now, to: SweetWalkCore.say("Someone you choose"), sent: SweetWalkCore.say("You opened a link for adding a friend"))) }

    /// What your friends would see of a walk. Nil until you've said what to call you.
    func glimpse(of id: Outing.ID) -> Glimpse? {
        guard let walk = stall.crate.first(where: { $0.id == id }), let me = friends?.friends?.me else { return nil }
        return stall.glimpse(of: walk, as: me, calendar: calendar)
    }

    // MARK: Their calendar

    /// Whose that is, and what wakes the app while it's closed. A test and a staged board hand in their own.
    @ObservationIgnored lazy var agenda: (any Agenda)? = phone
    @ObservationIgnored lazy var alarm: (any Alarm)? = phone
    var readsCalendar: Bool { saidToCalendar == .yes }
    /// What they've said about their calendar. Right after their answer iOS's own record can still say that nobody has asked them. Until it has caught up, what they've just said counts.
    private var saidToCalendar: Lets.Leave { let said = agenda?.saidToCalendar ?? .no; return said == .unasked ? answered ?? .unasked : said }
    private var answered: Lets.Leave?
    /// When they're busy this week, as it was when somebody last looked. Empty for whoever keeps that to themselves.
    private(set) var taken: [DateInterval] = []
    func readCalendar() async { let busy = readsCalendar ? await world.busy(Planner.span(from: now), besides: stall.allNoted) : []; if busy != taken { taken = busy } }
    /// What they let it do, and nil in a copy without any of it. They can change that in Settings, so it's asked again each time the app is opened.
    private(set) var lets: Lets?
    private func hearWhatItMay() async {
        guard agenda != nil else { return }
        // Their calendar comes last. They may answer while iOS is still looking up the other one, and what was so before that isn't so any more.
        let notices = await bell?.saidToNotices() ?? .no, now = Lets(calendar: saidToCalendar, notices: notices, background: alarm?.mayWake ?? false); if now != lets { lets = now }
    }
    /// A day the way it goes, with the gaps in it. Today's and tomorrow's are read already, and whoever opens another day in the calendar hands in what was read for that one.
    func look(of day: Date, busy: [DateInterval]? = nil) -> OneDay { stall.look(of: day, at: startedFrom?.dot, busy: busy ?? taken, now: now, calendar: calendar) }
    /// iOS asks whether the app may see when they're busy. It asks once, and whoever has answered isn't asked again by anything in here: not after a yes, and not after a no.
    func letItSee() async { if lets?.calendar == .unasked { _ = await askForCalendar() } }
    /// A plan that's up goes in there as soon as it may, and every board that asks when knows from then on when they're free.
    func askForCalendar() async -> Bool {
        let may = await agenda?.askForCalendar() ?? false; answered = may ? .yes : .no; note()
        await hearWhatItMay(); await readCalendar()
        guard may else { return false }
        stall.isHeard(now: now); if let startedFrom { isAround(startedFrom) }
        await checkPlan(); lookAheadUnasked()
        return true
    }
    /// What setup says about their calendar, and what My kind of walk says about telling them of a gap.
    var why: String? { lets.map(words.why) }
    var needs: Words.Needs? { lets.flatMap { words.needs($0, stall, now: now) } }
    /// The small line under their day.
    var sees: Words.Needs? { lets.map(words.sees) }
    /// The switch for the word about the next walk. It's off until they turn it on, and only then does iOS ask whether it may.
    var tellsMe: Bool { stall.tellsMe }
    func tellMe(_ on: Bool) {
        stall.tellsMe = on; guard on else { return ring() }
        Task { if lets?.notices == .unasked { await askToRemind() }; ring(); lookAheadUnasked() }
    }
    /// For as long as the app's open it hears when something changes in there. The times change where they stand, and a plan with something on top of it says so.
    private func listenToCalendar() async {
        guard let agenda else { return }
        for await _ in agenda.changes() { await calendarHasChanged() }
    }
    func calendarHasChanged() async {
        let was = taken; await readCalendar(); guard taken != was else { return }
        await checkPlan()
        // What was found fits the day as it was.
        if stall.hasLostItsGap(in: taken, now: now), let from = startedFrom?.dot ?? stall.area(now: now) {
            _ = await find(from: Here(latitude: from.latitude, longitude: from.longitude), isRough: startedFrom == nil)
        }
        ring()
    }

    // MARK: By itself

    /// Somebody has the app open. iOS can start it without that, and then nobody has seen anything.
    @ObservationIgnored private var isUp = false
    /// Whatever it said by itself has been heard, because they have the app open.
    /// The word about walks that were planned at night waits for the morning. Whoever has the app open before that sees them there, and can take one off that it would still be about.
    private func hasHeardIt() { bell?.cancel(.planned); if readsCalendar { stall.isHeard(now: now); for kind in OnPhone.Kind.teasers { bell?.clear(kind) } }; for kind in OnPhone.Kind.clashes + [.planned] { bell?.clear(kind) } }
    /// About where they are is only kept for whoever lets it look ahead, because it's of no use to anybody else.
    private func isAround(_ here: Here) { if readsCalendar { stall.looked(from: here.dot, now: now) } }
    /// The file couldn't be read when iOS started the app, because nobody had unlocked the phone yet.
    private func unlock(isHere: Bool = false) {
        guard isLocked, let vault, !vault.isLocked || isHere else { return }
        // Whoever holds it in their hand has unlocked it, so a file that still can't be read never will be.
        if vault.isLocked { vault.setAside() }
        isLocked = false; if var kept = vault.load() { _ = kept.reopen(); kept.speak(Tongue.current); Self.mark(&kept, canSignIn: account != nil, sells: shop != nil, guestRules); stall = kept }
        photo = portrait?.load()
    }
    /// The app was opened, and nothing's planned. What it finds now is what it says later today or tomorrow, if nobody wakes it before that.
    /// Whoever opened it to look for something goes first, and then this isn't needed any more.
    private func lookAheadUnasked() {
        let isPlanned = stall.isPlannedFor(now: now)
        guard readsCalendar || isPlanned, next == nil, stall.mayLookAhead(now: now, calendar: calendar) else { return ring() }
        switch stall.phase { case .empty, .closed: lookAhead(from: knowsWhere ? nil : startedFrom, after: moment * 5); case .going where isPlanned: lookAhead(from: knowsWhere ? nil : startedFrom, after: moment * 5); default: ring() }
    }
    /// iOS gives it half a minute, and stops an app that takes longer. So this is how long it looks.
    @ObservationIgnored var awake = Duration.seconds(20)
    /// And this is how long iOS has after that to hear what came of it. A part of iOS that doesn't answer holds nobody up.
    @ObservationIgnored var settles = Duration.seconds(4)
    /// iOS has woken the app, and nobody's looking. It reads their calendar, goes over the plan if there is one, and looks for the next walk if there's none. It's the same look as any other, and what it finds is only said.
    /// And whatever is between friends, because what somebody said without a connection still has to get there.
    func lookByItself() async { unlock(); async let friends: Void = lookForFriends(); await lookUnseen(); await friends; await isThrough() }
    /// iOS puts the app away as soon as it says that it's done. By then everything has to have got to where it goes: what's set to ring, when to wake it, and what's in their calendar.
    private func isThrough() async { _ = await within(settles) { while let noting = await self.noting { await noting.value }; await self.bellWork?.value; await self.reminding?.value; await self.bell?.through() } }
    @discardableResult private func lookUnseen(isWoken: Bool = false) async -> Bool {
        unlock(); guard !isLocked else { alarm?.wake(at: now + 3600); return false }
        await hearWhatItMay(); keepCoachBell()
        // Without a way to say anything there's nothing to look for.
        guard readsCalendar, stall.looksUnseen, lets?.notices == .yes, !isWoken || stall.isWokenByCoach(now: now) else { return false }
        isAway = !isUp
        let work = Task {
            if isWoken { talkToCoach(); let talk = coachTalk; _ = await within(listens) { await talk?.value } }
            await readCalendar()
            // They may have ended the plan, or paid for it, somewhere else.
            if let shop { hear(await within(.seconds(2)) { await shop.has() } ?? nil) }
            if stall.plans.contains(where: { now < $0.home }) { await checkPlan(); guard stall.isPlannedFor(now: now) else { return } }
            guard let area = stall.area(now: now), stall.mayLookAhead(isWoken: isWoken, now: now, calendar: calendar) else { return }
            // What it finds is the coach's to pick, and the coach only says so on the day itself. Without an answer it goes on alone. Woken for the coach, it has asked already.
            if !isWoken { talkToCoach(); if let coachTalk { _ = await within(.seconds(6)) { await coachTalk.value } } }
            _ = await find(from: Here(latitude: area.latitude, longitude: area.longitude), isRough: true)
        }
        let isDone = await withTaskCancellationHandler { await within(awake) { await work.value; return !work.isCancelled } ?? false } onCancel: { work.cancel() }
        if !isDone { work.cancel() }
        stall.lookedByItself(isCut: !isDone, now: now); ring(); return true
    }
    /// What they've tapped under a notification, without the app being open. It's a yes or a no to a walk and to nothing else: no order, no table and no payment comes from here, and `test/screen.test.mjs` holds that.
    func answer(_ reply: Reply, about id: Outing.ID?) async {
        let pocket = phone?.linger(); defer { pocket?.done() }
        unlock(); guard !isLocked else { return }
        await readCalendar()
        switch stall.answer(reply, about: id, now: now, calendar: calendar) {
        case .done where reply == .notToday: break
        case .done:
            for kind in OnPhone.Kind.clashes { bell?.cancel(kind) }
            // Whatever was being looked for isn't needed any more.
            if let plan = stall.planned(id) { searching = nil; await isKept(plan) } else { isOff() }
        case .asksWhen(let want): comesForThis(); wants = want.map { .want($0) } ?? .usual(stall.rules)
        // There's no plan to be reminded of, so nothing else comes under that name.
        case .tooLate(let then): bell?.notify(.nudge, words.tooLate(then), at: now + 1)
        case .opens: break
        }
        ring(); await isThrough()
    }
    /// The board that asks when, wanted from outside: what for. Whoever shows it takes it from here.
    var wants: Ask.What?
    /// The page with the walks that are planned, wanted from a word about them.
    var wantsPlans = false
    /// What to say at the counter, for whoever opens the app there, whichever page they'd left open.
    var wantsTheCounter = false
    /// A tap on the notification itself. What it was about goes up, if that's still known, and otherwise it does what it said and finds something.
    /// A word about one of their walks puts that one up.
    func opened(by kind: OnPhone.Kind, about id: Outing.ID? = nil) async {
        comesForThis(); if let id, stall.planned(id) != nil { unlock(isHere: true); show(id); return }
        if ([.planned] + OnPhone.Kind.clashes).contains(kind), stall.rhythm != nil { unlock(isHere: true); wantsPlans = true; return }
        guard OnPhone.Kind.teasers.contains(kind) else { return }
        unlock(isHere: true); searching = nil
        if stall.putUpFound(now: now, calendar: calendar) { ring(); if let lead = stall.current { readUp(on: lead) }; return }
        switch stall.phase { case .empty, .closed(.finished), .closed(.quiet): await look(); default: break }
    }
    /// Whose events they are. A test hands in one of its own.
    @ObservationIgnored lazy var diary: (any Diary)? = phone
    @ObservationIgnored private var noting: Task<Void, Never>?
    /// Makes their calendar say what the plan says, one thing at a time. It's called after every change, so nothing that moves or drops a plan has to think of it.
    private func note() {
        guard noting == nil, let diary, let jot = stall.toNote(words, isOpen: diary.isOpen, now: now) else { return }
        noting = Task { let noted = await diary.take(jot); noting = nil; stall.note(noted, for: jot); note() }
    }
    /// Without access to it they can still put the plan in themselves.
    var mayPutIn: Bool { if case .going = stall.phase, let diary { !diary.isOpen && !stall.isNoted } else { false } }
    func putIn() async {
        guard mayPutIn, let plan = stall.plan else { return }
        let entry = words.entry(plan, stall.run)
        if await diary?.offer(entry) == true { stall.putIn(entry, for: plan.id) }
    }
    /// The way there, in the app for maps that's their default. Whoever has more than one and no default is asked each time. A place that only Apple's map knows always opens there.
    func showTheWay(_ spot: Spot) {
        let start = stall.wayStarts(to: spot, typed: around, knowsWhere: world.knowsWhere), outside = (world as? RealWorld)?.outside, others = otherMaps
        guard !others.isEmpty, let own = stagedMaps != nil ? spot : outside?.openly(spot) else { return world.showTheWay(to: spot, from: start) }
        whichMaps = WhichMaps(place: spot, own: own, apps: [.apple] + others, start: start)
        if let app = mapsApp { show(in: app, always: true) }
    }
    #if DEBUG
    /// A staged copy can act as if these apps for maps were on the phone, and as if OpenStreetMap knew every place. Nothing opens in them. See `-maps` in `Staged`.
    @ObservationIgnored var stagedMaps: [MapsApp]?
    #else
    private var stagedMaps: [MapsApp]? { nil }
    #endif
    /// Opens the place's own website. Nil where the map lists none.
    /// Their website, open at the menu or at what's on where the site has such a page.
    func site(of outing: Outing) -> (() -> Void)? { reading(Origin(siteOf: outing)) }
    func lookUp(_ spot: Spot) { (world as? RealWorld)?.outside.lookUp(spot) }
    /// Which app for maps they'd like. `place` opens as soon as they've said it, and it's nil when they only want to change it.
    /// With `start` it's the way there that opens, and not the place.
    struct WhichMaps { var place, own: Spot?; var apps: [MapsApp]; var start: WayStart? }
    private(set) var whichMaps: WhichMaps?
    func keepMaps() { whichMaps = nil }
    /// Opens a place in their maps app. Whoever has more than one and no default picks one each time, and a place that only Apple's map knows always opens there.
    func show(_ spot: Spot) {
        let outside = (world as? RealWorld)?.outside, others = otherMaps
        guard !others.isEmpty, let own = stagedMaps != nil ? spot : outside?.openly(spot) else { outside?.show(spot, in: .apple); return }
        whichMaps = WhichMaps(place: spot, own: own, apps: [.apple] + others)
        if let app = mapsApp { show(in: app, always: true) }
    }
    /// With `always` it's their default from now on, and then nobody asks again until they change it. In the settings that's all a pick is for.
    func show(in app: MapsApp, always: Bool) {
        guard let which = whichMaps else { return }
        whichMaps = nil; if always || which.place == nil { stall.open(in: app) }
        // Apple gets its own name for it, and nobody else does.
        guard let spot = app == .apple ? which.place : which.own else { return }
        if let start = which.start { (world as? RealWorld)?.outside.showTheWay(to: spot, from: start, in: app) } else { (world as? RealWorld)?.outside.show(spot, in: app) }
    }
    /// The apps for maps on this phone besides Apple's. Without any there's nothing to pick from, and nothing about it in the settings.
    var otherMaps: [MapsApp] { stagedMaps ?? (world as? RealWorld)?.outside.otherMaps ?? [] }
    /// Their default, for as long as it's on the phone and there's something to pick from.
    var mapsApp: MapsApp? { let others = otherMaps; return others.isEmpty ? nil : stall.mapsApp.flatMap { $0 == .apple || others.contains($0) ? $0 : nil } }
    func changeMaps() { whichMaps = WhichMaps(place: nil, own: nil, apps: [.apple] + otherMaps) }
    /// No default any more.
    func asksEveryTime() { stall.open(in: nil) }
    /// Where people can write to us, if this copy has an address for that. On a staged board it's a made-up one, and a tap on it goes nowhere.
    var postbox: String? { (world as? RealWorld).map(\.outside.mail) ?? "hello@sweetwalk.example" }
    func write(about name: String? = nil) { (world as? RealWorld)?.outside.write(about: name) }
    /// Whether this copy has a server of ours that says what we do with what we hear.
    var hasPolicy: Bool { (world as? RealWorld).map { $0.outside.policy != nil } ?? true }
    func readPolicy() { (world as? RealWorld)?.outside.readPolicy() }
    /// Whether it's up to them to find out if it's open.
    func nobodySays(_ o: Outing) -> Bool { words.nobodySays(o, isExpected: stall.isExpected(o), now: now) }
}

// MARK: - With a friend

/// What goes to a friend, what comes back, and what a friend has asked. The rules for it are in `SweetWalkCore.Together`, and this passes things on.
/// Nobody ever hears anything but by a tap that has their name on it: `askAlong`, `setRight`, `join`, `decline`, `answer` and `agree` are where those taps go. `tellFriends` only takes there what they've said. `test/screen.test.mjs` holds that.
extension StallModel {
    /// Who a yes to this one asks along, so the button can say so.
    func asks(on o: Outing) -> [Friend] { stall.asks(on: o, friends?.friends, now: now) }
    /// Friends they can tick for a walk before there is one. Until the phone has looked nobody knows them, and a made-up walk takes nobody along.
    var company: [Friend] { stall.isPractice == true || stall.isHeldBack ? [] : friends?.friends?.people ?? [] }
    /// Whoever is ticked, in the order they're listed.
    var ticked: [Friend] { let ids = stall.ticks.map(\.id); return company.filter { ids.contains($0.id) } }
    func tick(_ who: Friend, _ isOn: Bool) { stall.tick(who, isOn) }
    /// A suggestion the way it's shown: with everybody in it whom its yes asks.
    func named(_ o: Outing) -> Outing { stall.named(o, friends?.friends, now: now) }
    /// Everybody who goes by this plan, and would stand there alone if it was off.
    func counting(on o: Outing) -> [Together] { stall.counts(on: o, now: now) }
    /// Friends to pick from for it: everybody, or only those whose name they've typed. Nobody while somebody is along, and in a copy without friends.
    func maybe(on o: Outing) -> [Friend] {
        guard !stall.isHeldBack, let all = friends?.friends, stall.hasRoom(on: o, now: now) else { return [] }
        return switch stall.meant(on: o, all) { case .some(let some): some; case .nobody where o.named != nil: []; case .one, .nobody: all.people }
    }
    /// Just them, or somebody comes along. It's said once, on the start board, and every board after it goes by that.
    func go(withFriend: Bool) { stall.go(withFriend: withFriend) }
    /// Whether a board about this one has "Invite a friend" on it.
    func offersToAsk(on o: Outing) -> Bool { stall.offersToAsk(on: o) || untold(on: o) != nil }
    /// They have friends in this copy of the app, and nobody is one yet.
    var hasNoFriendsYet: Bool { friends?.hasNone == true }
    /// They've typed a name that more than one friend goes by, or "a friend".
    func isUnclear(_ o: Outing) -> Bool { if case .some = stall.meant(on: o, friends?.friends) { true } else { false } }
    /// They've picked somebody. For a suggestion that's all it is, and the yes to it says that it asks them. With a plan or on the way there the same tap asks, and it says so.
    func bring(_ who: Friend) { if case .offer(let o) = stall.phase { stall.bring(who, on: o.id) } else { askAlong(who) } }
    var bringingAsks: Bool { if case .offer = stall.phase { false } else { true } }
    func askAlong(_ who: Friend) { askAlong([who]) }
    /// One tap, and an invitation for each of them.
    func askAlong(_ all: [Friend]) { stall.ask(all, now: now, calendar: calendar); saySo() }
    /// A friend goes by something that isn't so any more, or several do, and this tells them how it is. Only those whose names were on the button.
    func setRight(_ loose: Stall.Loose) { for one in loose.all { stall.tell(one.id, now: now, calendar: calendar) }; saySo() }

    /// Who comes along and how far that has got. Somebody who isn't a friend in here hears nothing from the app, so it says who asks them. Nil when there's nothing to say.
    func alongside(_ o: Outing) -> String? {
        guard let friends, stall.isPractice != true else { return nil }
        // The plan has changed since, and "Asked Maya" would sound as if she knew.
        if let loose = untold(on: o) { return words.loose(loose, now: now).text }
        let mates = stall.mates(on: o); if mates.contains(where: { $0.word != nil || $0.state == .gone }) { return [how(mates), hopes(mates)].compactMap(\.self).joined(separator: " ") }
        // Behind a suggestion it says already what it will once the board has turned.
        if case .offer = stall.phase, !asks(on: o).isEmpty { return SweetWalkCore.say("Telling \(Words.names(asks(on: o).map(\.name)))\u{2026}") }
        return if case .nobody = stall.meant(on: o, friends.friends) { o.named.map { SweetWalkCore.say("You ask \($0) yourself, with the sign.") } } else { nil }
    }
    /// For the few moments that it takes, it says that it's on its way and not that there's no connection.
    func how(_ all: [Together]) -> String {
        let isUnderWay = { (one: Together) in self.friends?.underWay.contains { $0.isFor(one) } == true }, some = all.filter(isUnderWay)
        return ((some.isEmpty ? [] : [SweetWalkCore.say("Telling \(Words.names(some.map(\.name)))\u{2026}")]) + words.together(all.filter { !isUnderWay($0) })).joined(separator: " ")
    }
    /// Those who have been asked and haven't said anything yet.
    private func unanswered(_ all: [Together]) -> [Together] { all.filter { !$0.isTheirs && [.waiting, .asked, .told].contains($0.state) } }
    /// What iOS is about to ask them is for this, so it's said first. And without it they know where the answer will be.
    private func hopes(_ all: [Together]) -> String? {
        if let mate = all.last, mate.isTheirs { return mate.state == .isIn && lets?.notices == .unasked ? SweetWalkCore.say("Your \(words.device) can say so if \(mate.name) moves it.") : nil }
        let names = unanswered(all).map(\.name); guard !names.isEmpty else { return nil }
        return switch lets?.notices { case .unasked?: names.count == 1 ? SweetWalkCore.say("Your \(words.device) can say so when \(names[0]) answers.") : SweetWalkCore.say("Your \(words.device) can say so when \(Words.names(names)) answer."); case .no?: SweetWalkCore.say("Notifications are off, so there's no reminder, and you'll see the answer here."); case .yes?, nil: nil }
    }
    /// After a no to notifications nothing rings before it's time to go, and the plan stands without that. So it says that nobody will remind them. Where a friend's answer is still to come, that sentence says it already.
    func unreminded(_ o: Outing) -> String? {
        guard lets?.notices == .no, stall.remindsBefore, o.leave - 600 > now, hopes(stall.mates(on: o)) == nil else { return nil }
        return SweetWalkCore.say("Notifications are off, so there's no reminder.")
    }
    /// Whoever was told last that nothing comes of it, for the board that's up once a plan is off.
    var without: String? { let all = stall.without(now: now); return all.isEmpty ? nil : how(all) }

    /// Something between friends that takes the board for itself, one at a time: first a friend who goes by what isn't so any more, and then one who asks.
    enum Between: Hashable { case untold(Stall.Loose), asked(Along.ID) }
    var between: Between? {
        switch stall.phase { case .empty, .closed, .going: break; default: return nil }
        guard matter == nil else { return nil }
        if let loose = stall.loose(now: now, calendar: calendar).first(where: { !later.contains($0) }) { return .untold(loose) }
        return questions.first { !later.contains($0.along) }.map { Between.asked($0.id) }
    }
    /// It can wait. It stays where there's a line about it, and comes up again when it changes or when the app starts anew.
    func decideLater(_ between: Between) {
        switch between { case .untold(let loose): later.insert(loose); case .asked(let id): if let one = invite(id) { later.insert(one.along) } }
    }
    /// The ones that were put off, for the plan they're about.
    func untold(on o: Outing) -> Stall.Loose? { stall.loose(now: now, calendar: calendar).first { $0.mate.plan == o.id } }

    var questions: [Invite] { stall.questions(friends?.friends, now: now) }
    /// What they've said yes to that's no plan here.
    var coming: [Invite] { stall.coming(friends?.friends, now: now) }
    func invite(_ id: Along.ID) -> Invite? { friends?.friends?.asksYou.first { $0.id == id } }
    /// What there is to say about one of a friend's: they've asked, they're counting on it, or there's nothing left of it.
    func isOpen(_ invite: Invite) -> Bool { questions.contains(invite) }

    /// How they'd get to where a friend has asked them.
    enum WayThere: Equatable { case looking, found(Spot), tooFar(Double?) }
    /// By itself it only looks when iOS doesn't have to ask them for it. Whoever says yes meanwhile waits for the look that's under way.
    func findTheWay(to invite: Invite, asks: Bool = false) async {
        let along = invite.along; if let already = finding[along] { return await already.value }
        guard let who = friends?.friends?.friend(invite.friend), asks || knowsWhere, ways[along].map({ $0 == .tooFar(nil) }) ?? true else { return }
        ways[along] = .looking
        let look = Task {
            guard let here = try? await self.here() else { ways[along] = .tooFar(nil); return }
            let there = Somewhere(along.place ?? SweetWalkCore.say("\(who.name)'s pick"), along.at)
            if let spot = await world.way(to: there, from: here, rules: stall.rules) { from[along] = here; ways[along] = .found(spot) } else { ways[along] = .tooFar(here.dot.meters(to: along.at)) }
        }
        finding[along] = look; await look.value; finding[along] = nil
    }
    /// The walk it would be for them, as it stands on the board before they've said anything.
    func trip(to invite: Invite) -> Outing? {
        guard case .found(let spot)? = ways[invite.along], stall.mayJoin, let who = friends?.friends?.friend(invite.friend) else { return nil }
        return stall.trip(invite, of: who, at: spot, busy: taken, now: now, calendar: calendar)
    }
    /// "I'm in". Where they can walk there it's their plan from now on, with their own time to leave. Where they can't they're in all the same.
    /// With a walk of theirs at the same time it's asked first which one it is.
    func join(_ invite: Invite, insteadOf ids: Set<Outing.ID> = []) async {
        guard joining == nil, let who = friends?.friends?.friend(invite.friend) else { return }
        joining = invite.id; defer { joining = nil }
        await findTheWay(to: invite, asks: true); await readCalendar()
        guard let trip = trip(to: invite) else { return says(Along.Answer(true, to: invite.along), to: who) }
        guard !asksWhich(trip, isUp: false, insteadOf: ids, then: { [weak self] in await self?.join(invite, insteadOf: $0) }, otherwise: { [weak self] in self?.decideLater(.asked(invite.id)) }) else { return }
        // Whatever has come up meanwhile, they did say that they're in.
        guard case .found(let spot)? = ways[invite.along], stall.join(invite, of: who, at: spot, insteadOf: ids, busy: taken, now: now, calendar: calendar), let o = stall.plan else { return says(Along.Answer(true, to: invite.along), to: who) }
        searching = nil; startedFrom = from[invite.along] ?? startedFrom
        remindAnew(); saySo(); await isKept(o)
    }
    /// "Can't". Nobody asks why, and nobody asks again.
    func decline(_ invite: Invite) { if let who = friends?.friends?.friend(invite.friend) { says(Along.Answer(false, to: invite.along), to: who) } }
    private func says(_ answer: Along.Answer, to who: Friend) {
        let had = stall.plans.count; stall.reply(answer, to: who.id, who.name, now: now)
        if stall.plans.count < had { isOff() }
        saySo()
    }
    /// After every tap that a friend hears about. What their letter says already isn't said twice, and the rest goes out now.
    private func saySo() { if let all = friends?.friends { hear(all) } }

    /// Tapped below a friend's question, maybe with the app closed. It says what the button says, and that counts right away, also when nobody can be reached just now.
    /// Whatever else there is to it comes out of the letter: the place, and with that the way there.
    func answer(_ reply: Heard.Reply, to ring: Ring) async {
        let pocket = phone?.linger(); defer { pocket?.done() }
        unlock(isHere: reply == .isIn); if reply == .isIn { comesForThis() }
        // "I'm in" takes an account. "Can't" is a word to somebody who's waiting, and gets there all the same.
        if !isLocked, stall.isHeldBack, reply == .isIn, circle != nil { rung = ring; asksToSignIn = true; return await isThrough() }
        guard !isLocked, let friends = circle, let (who, heard) = await friends.whose(ring, words: words, now: now), heard.meet > now else { return }
        says(heard.answer(reply == .isIn), to: who); await friends.look(); await telling?.value
        if reply == .isIn, let invite = invite(heard.id), !invite.along.isOff { opens = invite.id; await join(invite) }
        await isThrough()
    }
    /// A tap on the notification itself. A question goes up on its board, and with anything else the plan says it.
    func opened(by ring: Ring) async {
        unlock(isHere: true); comesForThis()
        if stall.isHeldBack, circle != nil { rung = ring; asksToSignIn = true; return }
        guard let friends, let (_, heard) = await friends.whose(ring, words: words, now: now), heard.isAsked else { return }
        if invite(heard.id).map({ !isOpen($0) }) ?? true { await friends.look() }
        if let invite = invite(heard.id), isOpen(invite) { opens = invite.id }
    }
    /// A friend's phone has rung while the app is open. What it's about is in the letter.
    func rang() { if let friends { Task { await friends.look() } } }

    /// How it stands between friends by now. The plan says it too, and goes by it when their time has moved by a few minutes.
    private func hear(_ all: Friends) {
        guard !isLocked else { return }
        let was = stall.plans; stall.hear(all, now: now, calendar: calendar)
        if hasMoved(since: was) { Task { await isMoved() } }
        // The first friend is the first one who could ring.
        if !all.people.isEmpty, letsRing == nil { Task { await letFriendsRing() } }
        tellFriends()
    }
    /// Takes to them what a tap has said, one thing after the other. What doesn't get there waits for the next time somebody looks.
    private func tellFriends() {
        guard telling == nil, let friends, let all = friends.friends, !stall.toTell(all, now: now).isEmpty else { return }
        let pocket = phone?.linger()
        telling = Task {
            var tried: Set<Deed> = []
            while let all = friends.friends, let deed = stall.toTell(all, now: now).first(where: { !tried.contains($0) }) { tried.insert(deed); await friends.does(deed) }
            telling = nil; pocket?.done(); ring()
        }
    }
    /// Something still has to get to a friend, or to our server, so iOS is asked to wake the app for that as well.
    private var triesAgain: Date? { stall.owesBell(now: now) || friends?.friends.map { !stall.toTell($0, now: now).isEmpty } == true ? now + 900 : nil }
    private func tellThemOnceConnected() async { for await _ in world.reconnections() where triesAgain != nil { tellFriends(); keepCoachBell(isBack: true) } }
    private func lookForFriends() async {
        guard !isLocked, let friends else { return }
        await friends.knows(); guard friends.hasFriends else { return }
        _ = await within(awake) { await friends.look(); return true }
        await telling?.value
    }

    /// With a friend, and once iOS may show something, their phone may ring this one. Without that nobody would hear it, so no bell hangs here, and they read that you'll see it when you open the app.
    private func letFriendsRing() async {
        guard let friends, friends.hasFriends, let bell else { return }
        guard await bell.mayNotify() else { letsRing = false; return await friends.isCalled(nil) }
        // Once each time the app starts is enough. Apple may have thought of another name since.
        guard letsRing != true else { return }
        letsRing = true; stall.print(ReceiptLine(at: now, to: "Apple", sent: SweetWalkCore.say("Asked what it calls this \(words.device), so your friends' phones can ring it"))); bell.letsFriendsRing()
    }
    /// And that's what it calls it.
    func isCalled(_ name: PhoneName) { nameAtApple = name; if let friends { Task { await friends.isCalled(name) } }; keepCoachBell() }
    /// Whether a friend's phone can say something here, for the page about them. Nil while there's nobody it would matter for.
    var hearsFriends: Lets.Leave? { friends?.hasFriends == true ? lets?.notices : nil }
}
extension Deed {
    /// Whether it takes to a friend what the plan says about them.
    func isFor(_ mate: Together) -> Bool {
        switch self { case .askAlong(_, let along): along.id == mate.id; case .callOff(_, let id): id == mate.id; case .reply(_, let answer): answer.id == mate.id; default: false }
    }
}

struct RealWorld: World, Collector, Runner, Meeting, Registry, Waking {
    let phone: OnPhone
    let outside: Outside
    let crew: (any Crew)?
    let signIn: (apple: any SigningIn, web: any WebSigningIn, drawer: AppleNumber)?
    init(phone: OnPhone, outside: Outside) {
        self.phone = phone; self.outside = outside
        signIn = AppleSignIn.isHere ? (AppleSignIn(print: outside.print), WebSignIn(outside: outside), AppleNumber()) : nil
        crew = Friends.crew(outside.friendPage.map { Letters(page: $0, ring: PhoneKeys(print: outside.print), carrier: outside, drawer: FriendFile()) })
    }
    var plates: Nameplates { Nameplates() }
    var coachBells: CoachBells? { outside.friendPage.map { _ in CoachBells(carrier: CoachsWay(outside: outside)) } }
    func here() async throws -> Here { try await phone.here() }
    func place(called words: String) async throws -> Whereabouts? { try await outside.place(called: words) }
    var knowsWhere: Bool { phone.knowsWhere }
    func lookup(for want: Want) async -> Lookup { await Reader.lookup(for: want) }
    func spots(for search: Lookup, near here: Here, rules: Rules) async throws -> [Spot] { try await outside.spots(for: search, near: here, rules: rules) }
    func find(_ searches: [Lookup], near here: Here, rules: Rules, _ bounds: Bounds) async -> Found { await outside.find(searches, near: here, rules: rules, bounds) }
    func reconnections() -> AsyncStream<Void> { outside.reconnections() }
    func hasSignal() async -> Bool { await outside.hasSignal() }
    @MainActor func open(_ page: Page) { outside.open(page) }
    @MainActor var reach: (calls: Bool, texts: Bool) { outside.reach }
    @MainActor func ask(at page: Page, _ words: String) async -> Bool { await outside.ask(at: page, words) }
    @MainActor func open(_ origin: Origin) { outside.open(origin) }
    @MainActor func showTheWay(to spot: Spot, from start: WayStart) { outside.showTheWay(to: spot, from: start) }
    @MainActor func pay(on page: Checkout) async { await outside.pay(on: page) }
    func sky(over here: Here) async throws -> Sky { try await outside.sky(over: here) }
    func busy(_ span: DateInterval) async -> [DateInterval] { await phone.busy(span) }
    func busy(_ span: DateInterval, besides plans: [Noted]) async -> [DateInterval] { await phone.busy(span, besides: plans) }
    func meaning(of wish: Wish, for goal: Wish.For) async -> Meaning? { await outside.ask(.wish(wish, goal)) }
    func kinds(of joy: String) async -> [Joy.Kind] { await Reader.kinds(of: joy) }
    func nearby(_ kinds: [Joy.Kind], rules: Rules) async -> [Joy.Kind]? {
        guard phone.knowsWhere, let here = try? await phone.here() else { return nil }
        return await outside.nearby(kinds, of: here, rules: rules)
    }
    var hasRunner: Bool { outside.runner != nil }
    var pens: any Pens { PhonePens() }
    func tell(_ ask: RunnerAsk) async -> RunnerNews? { await outside.ask(ask) }
    func pay(_ trip: UUID) async -> RunnerPay? { await outside.ask(.pay(trip)) }
    func call(_ ask: RunnerAsk) async -> CallNews? { await outside.ask(ask) }
    func rules() async -> RunnerRules? { await outside.ask(.rules) }
    func account(_ ask: AccountAsk) async -> AccountSays? { await outside.ask(.me(ask)) }
    func ways() async -> SignInWays? { await outside.ask(.ways) }
    func coach(_ ask: CoachAsk) async -> CoachSays? { await outside.ask(.coach(ask)) }
    func permit(_ ask: PermitAsk) async -> PermitSays? { await outside.ask(.permit(ask)) }
    func practice() async -> RunnerPractice? { await outside.ask(.practice) }
    func trick(_ ask: RunnerAsk) async -> RunnerTrick? { await outside.ask(ask) }
    func practising(_ print: @escaping @MainActor @Sendable (ReceiptLine) -> Void) -> any World & Runner { RealWorld(phone: phone, outside: outside.practising(print)) }
    func advice(on note: Note) async -> Advice? { await outside.ask(.choose(note)) }
    func cards(_ ask: CardAsk) async -> CardNews? { await outside.ask(.cards(ask)) }
    func sellers(_ ask: SellerAsk) async -> SellerNews? { await outside.ask(.sellers(ask)) }
    func way(to place: Somewhere, from here: Here, rules: Rules) async -> Spot? { await outside.way(to: place, from: here, rules: rules) }
    func trail(from here: Here, to spot: Spot) async -> Trail? { await outside.trail(from: here, to: spot) }
    @MainActor func unfold(around place: String?) { outside.unfold(around: place) }
    func tips(for outing: Outing) -> AsyncStream<[Tip]> {
        AsyncStream { out in
            let work = Task {
                // The sun needs nobody's help.
                if let sun = Sights.sun(arrive: outing.arrive, stay: Outing.stay, at: outing.spot.at, calendar: .current) { out.yield([sun]) }
                await withTaskGroup(of: [Tip].self) { group in
                    group.addTask { await outside.things(around: outing.spot) }
                    group.addTask { await outside.alive(around: outing.spot) }
                    group.addTask { await outside.stories(around: outing.spot) }
                    for await tips in group where !tips.isEmpty { out.yield(tips) }
                }
                out.finish()
            }
            out.onTermination = { _ in work.cancel() }
        }
    }
    var isOpen: Bool { Outside.home != nil }
    func send(_ answer: PrivateAnswer) async { await outside.send(answer) }
}

extension Data {
    /// Writes a file that's only for this phone. It's left out of backups, so what's in it doesn't travel.
    func keep(at url: URL) throws {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var url = url, values = URLResourceValues(); values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }
}

/// What Sweet Walk learns, in one file on this phone.
struct Vault: Sendable {
    var url = URL.applicationSupportDirectory.appending(path: "stall.json")
    /// Nil on a new phone. A file this version doesn't understand is set aside and never written over, so nothing in it is lost for good. One that nobody can read yet stays where it is.
    func load() -> Stall? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let stall = try? JSONDecoder().decode(Stall.self, from: data) { return stall }
        setAside(); return nil
    }
    /// It's there, and iOS doesn't hand it out before the phone has been unlocked once.
    var isLocked: Bool { FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) && (try? Data(contentsOf: url)) == nil }
    func setAside() { try? FileManager.default.moveItem(at: url, to: aside) }
    private var aside: URL { url.deletingPathExtension().appendingPathExtension("set-aside-\(Int(Date.now.timeIntervalSince1970 * 1000)).json") }
    func save(_ stall: Stall) {
        // Practice never gets here, and if it did it would take the place of everything they've done.
        guard stall.isPractice != true else { return }
        guard let data = try? JSONEncoder().encode(stall) else { return }
        try? data.keep(at: url)
    }
}
