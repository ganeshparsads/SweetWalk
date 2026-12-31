import SweetWalkCore
import Foundation
import Synchronization

struct Here: Sendable, Equatable { var latitude, longitude: Double; var dot: Dot { Dot(latitude, longitude) } }

/// `noLocation` is a phone that may not say where it is, and `noFix` one that may and doesn't know yet.
enum Trouble: Error { case noLocation, noFix, offline }

/// Everything a plan needs to know about the real world.
protocol World: Sendable {
    func here() async throws -> Here
    /// Whether that can be asked for without iOS asking them first.
    var knowsWhere: Bool { get }
    /// Where a street or a neighborhood is that somebody has typed. Nil when the map knows none by that name.
    func place(called words: String) async throws -> Whereabouts?
    /// What to search a map for, as far as the phone can say.
    func lookup(for want: Want) async -> Lookup
    func spots(for search: Lookup, near here: Here, rules: Rules) async throws -> [Spot]
    /// Several of those in one go, and no more questions than whoever's looking allows.
    func find(_ searches: [Lookup], near here: Here, rules: Rules, _ bounds: Bounds) async -> Found
    func sky(over here: Here) async throws -> Sky
    func busy(_ span: DateInterval) async -> [DateInterval]
    /// The same without the plan's own event.
    func busy(_ span: DateInterval, besides plans: [Noted]) async -> [DateInterval]
    /// What the large model takes a wish to mean. Nil if there's nobody to ask, or no answer.
    func meaning(of wish: Wish, for goal: Wish.For) async -> Meaning?
    /// What the phone's own model thinks something someone typed opens into. Empty if there's none.
    func kinds(of joy: String) async -> [Joy.Kind]
    /// The ones among them that are really somewhere in reach. Nil if nobody can say.
    func nearby(_ kinds: [Joy.Kind], rules: Rules) async -> [Joy.Kind]?
    /// How long it takes to get to one place that somebody else has picked. Nil when it's too far for them, or when nobody can say.
    func way(to place: Somewhere, from here: Here, rules: Rules) async -> Spot?
    /// The streets to the place on the sign.
    func trail(from here: Here, to spot: Spot) async -> Trail?
    /// A map is about to come up, and it fetches its own streets. So Apple Maps learns which part of town is on it: the one around this place, or around everywhere they've been.
    @MainActor func unfold(around place: String?)
    /// What's worth it where an outing goes, from each source as soon as it answers.
    func tips(for outing: Outing) -> AsyncStream<[Tip]>
    /// Which of these kinds of place to put first. Nil if there's nobody to ask, or no answer.
    func advice(on note: Note) async -> Advice?
    /// What these places say about when they're open, what they sell and what's on there. Nil if there's nobody to ask, or no answer.
    func cards(_ ask: CardAsk) async -> CardNews?
    /// Which restaurants around there take orders through Square. Nil the same way.
    func sellers(_ ask: SellerAsk) async -> SellerNews?
    /// A word each time the phone has a connection again after it had none.
    func reconnections() -> AsyncStream<Void>
    /// Whether it has one right now.
    func hasSignal() async -> Bool
    /// Opens a page of the place's, or of a service it uses. What happens there is theirs alone.
    @MainActor func open(_ page: Page)
    /// Whether this device can call somebody, and whether it can send a message.
    @MainActor var reach: (calls: Bool, texts: Bool) { get }
    /// Somebody there is asked, by phone. They call, or send these words themselves, and nothing here ever does. False when it didn't get as far as that.
    @MainActor func ask(at page: Page, _ words: String) async -> Bool
    /// Opens the page somebody's words are from.
    @MainActor func open(_ origin: Origin)
    /// Opens the way to a place in Apple Maps.
    @MainActor func showTheWay(to spot: Spot, from start: WayStart)
    /// Opens Square's page to pay on, and comes back once that's closed. Cancelled, it puts the page away itself.
    @MainActor func pay(on page: Checkout) async
}

extension World {
    var knowsWhere: Bool { true }
    func place(called words: String) async throws -> Whereabouts? { nil }
    func busy(_ span: DateInterval, besides plans: [Noted]) async -> [DateInterval] { plans.reduce(await busy(span)) { $1.besides($0) } }
    func lookup(for want: Want) async -> Lookup { Lookup.rules(for: want) }
    func meaning(of wish: Wish, for goal: Wish.For) async -> Meaning? { nil }
    func kinds(of joy: String) async -> [Joy.Kind] { [] }
    func nearby(_ kinds: [Joy.Kind], rules: Rules) async -> [Joy.Kind]? { nil }
    func way(to place: Somewhere, from here: Here, rules: Rules) async -> Spot? { nil }
    func trail(from here: Here, to spot: Spot) async -> Trail? { nil }
    @MainActor func unfold(around place: String?) {}
    func tips(for outing: Outing) -> AsyncStream<[Tip]> { AsyncStream { $0.finish() } }
    func advice(on note: Note) async -> Advice? { nil }
    func cards(_ ask: CardAsk) async -> CardNews? { nil }
    func sellers(_ ask: SellerAsk) async -> SellerNews? { nil }
    func reconnections() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
    func hasSignal() async -> Bool { true }
    @MainActor func open(_ page: Page) {}
    @MainActor var reach: (calls: Bool, texts: Bool) { (true, true) }
    @MainActor func ask(at page: Page, _ words: String) async -> Bool { true }
    @MainActor func showTheWay(to spot: Spot, from start: WayStart) {}
    @MainActor func open(_ origin: Origin) {}
    @MainActor func pay(on page: Checkout) async {}
    func find(_ searches: [Lookup], near here: Here, rules: Rules, _ bounds: Bounds) async -> Found {
        await withTaskGroup(of: (Lookup, [Spot]?).self) { group in
            for search in searches { group.addTask { (search, try? await spots(for: search, near: here, rules: rules)) } }
            return await group.reduce(into: Found(spots: [:], asked: searches.count)) { if let near = $1.1 { $0.spots[$1.0] = near } }
        }
    }
}

/// The world as one look sees it: from here.
struct Lookout: Scout {
    let world: any World, here: Here
    /// The walks they've planned, as they stand in their calendar. Those are known already, and aren't anything else they have on.
    var noted: [Noted] = []
    /// The forecast, if it's on its way already.
    var coming: Task<Sky, any Error>?
    /// What was worked out for the same thing a moment ago.
    var said: Said?
    func lookup(for want: Want) async -> Lookup {
        if let known = said?[want] { return known }
        let search = await world.lookup(for: want)
        said?[want] = search; return search
    }
    func find(_ searches: [Lookup], _ rules: Rules, _ bounds: Bounds) async -> Found { await world.find(searches, near: here, rules: rules, bounds) }
    func sky() async throws -> Sky { if let coming { try await coming.value } else { try await world.sky(over: here) } }
    func busy(_ span: DateInterval) async -> [DateInterval] { await world.busy(span, besides: noted) }
    func cards(_ ask: CardAsk) async -> CardNews? { await world.cards(ask) }
    func sellers(_ ask: SellerAsk) async -> SellerNews? { await world.sellers(ask) }
    func way(to place: Somewhere, _ rules: Rules) async -> Spot? { await world.way(to: place, from: here, rules: rules) }
}

/// What to search a map for, for each thing that was looked up. The phone's own model can take seconds over a word, and say something else the next time.
final class Said: Sendable {
    private let all = Mutex<[String: Lookup]>([:])
    subscript(want: Want) -> Lookup? {
        get { all.withLock { $0[Self.key(want)] } }
        set { all.withLock { $0[Self.key(want)] = newValue } }
    }
    /// Once it's on their list it may be another one with the same words.
    private static func key(_ want: Want) -> String { "\(want.kind) \(want.words) \(want.search ?? "")" }
}

/// Takes private answers. Only copies of the app that were given an address have one.
protocol Collector: Sendable {
    var isOpen: Bool { get }
    func send(_ answer: PrivateAnswer) async
}

/// Has somebody in it who keeps your friends, and a place for the names beside their bells. Only copies of the app that were given an address for that have one.
protocol Meeting: Sendable { var crew: (any Crew)? { get }; var plates: Nameplates { get } }
/// Can have our server wake the app for the coach. It's the same door as for the letters between friends, so a copy without an address for those has none.
protocol Waking: Sendable { var coachBells: CoachBells? { get } }

/// Goes ahead of someone, reads up on where they're going and has things ready. It works at Cloudflare or on their own computer, and Swytchcode's rules decide what it may do.
protocol Runner: Sendable {
    /// Only copies of the app that were given its address have one.
    var hasRunner: Bool { get }
    /// What it answers, or nil if it doesn't.
    func tell(_ ask: RunnerAsk) async -> RunnerNews?
    /// How it stands with an order they pay for at Square, or nil if nobody answers.
    func pay(_ trip: UUID) async -> RunnerPay?
    func rules() async -> RunnerRules?
    /// Something about this device's own account, and how it stands after that. Nil if nobody answers.
    func account(_ ask: AccountAsk) async -> AccountSays?
    /// Which ways to sign in it has. Nil if nobody answers, or it's older than the question.
    func ways() async -> SignInWays?
    /// What they did, for the coach, and what it says to that. Nil if nobody answers.
    func coach(_ ask: CoachAsk) async -> CoachSays?
    /// A yes in advance, or the word that one is off, and what's on after that. Nil if nobody answers, or it's older than the question.
    func permit(_ ask: PermitAsk) async -> PermitSays?
    /// What a yes to something that costs money is signed with.
    var pens: any Pens { get }
    /// What there is to practice with today, or nil if nobody answers.
    func practice() async -> RunnerPractice?
    /// One trick, or how far it is.
    func trick(_ ask: RunnerAsk) async -> RunnerTrick?
    /// The same helper, for practice. It takes that for another phone, so a trip that's really planned isn't given up for it, and what goes out is written down where `print` says.
    func practising(_ print: @escaping @MainActor @Sendable (ReceiptLine) -> Void) -> any World & Runner
    /// Has a place phoned, says that they've hung up, or asks how the call stands. Nil if nobody answers, or it's older than calls.
    func call(_ ask: RunnerAsk) async -> CallNews?
}
extension Runner {
    func call(_ ask: RunnerAsk) async -> CallNews? { nil }
    func account(_ ask: AccountAsk) async -> AccountSays? { nil }
    func ways() async -> SignInWays? { nil }
    func coach(_ ask: CoachAsk) async -> CoachSays? { nil }
    func permit(_ ask: PermitAsk) async -> PermitSays? { nil }
    func practice() async -> RunnerPractice? { nil }
    func trick(_ ask: RunnerAsk) async -> RunnerTrick? { nil }
}
extension Runner where Self: World { func practising(_ print: @escaping @MainActor @Sendable (ReceiptLine) -> Void) -> any World & Runner { self } }
