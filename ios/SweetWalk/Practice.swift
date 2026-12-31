import SweetWalkCore
import Foundation
import Observation

/// Practice, for as long as its page is open: what there is to try today, a day made for one order, and a trick. When it's closed, none of it ever was.
@MainActor @Observable final class PracticeModel {
    /// What's up. The boards for an order are the ones that every order has.
    enum Board: Hashable { case start, order, tricks, trick }
    private(set) var board: Board
    /// What the helper says there is. Nil until it has said so, and while it isn't answering.
    private(set) var there: RunnerPractice?
    private(set) var isAsking: Bool
    /// A day with one order in it and nothing of anybody's. It's never saved, and it has no calendar, no reminders and nowhere to be.
    private(set) var day: StallModel?
    private(set) var trick: Trick?
    /// What went out from here. It's on a list of its own, because theirs is saved.
    var sent: [ReceiptLine] { list.receipt }
    private var list: Stall
    var hasRunner: Bool { world.hasRunner }
    let words: Words
    let degrees: Degrees
    /// Its words say what they're holding, like every other page's.
    private let isPad: Bool
    private let world: PracticeWorld
    /// Whether they've said yes to the large model on the day this was opened from. It's asked each time, because they can say so in between, and take it back.
    private let mayRead: @MainActor () -> Bool
    var mayWrite: Bool { mayRead() }
    private let clock: @Sendable () -> Date
    /// What a copy that starts in the middle has over its board.
    let page: RootView.Page?
    /// Who signs for a call, and what they're called. Nil in a copy that never has a place phoned.
    private let caller: CallModel.Caller?
    @ObservationIgnored private var playing: Task<Void, Never>?
    @ObservationIgnored private var isUnderway = false
    /// Between two times it asks how far a trick is.
    @ObservationIgnored var moment = Duration.seconds(1)

    /// Everything after `clock` is for a copy that starts in the middle.
    init(_ real: (any World & Runner)?, mayRead: @escaping @MainActor () -> Bool, degrees: Degrees = .phone, isPad: Bool, clock: @escaping @Sendable () -> Date = { .now }, caller: CallModel.Caller? = nil, at board: Board = .start, there: RunnerPractice? = nil, day: StallModel? = nil, trick: Trick? = nil, on page: RootView.Page? = nil) {
        final class Door { weak var practice: PracticeModel? }
        let door = Door()
        self.mayRead = mayRead; self.degrees = degrees; self.isPad = isPad; self.clock = clock; self.caller = caller; self.board = board; self.there = there; self.day = day; self.trick = trick; self.page = page
        words = Words(degrees: degrees, isPad: isPad, isPractice: true); list = Stall(now: clock(), secret: 0)
        world = PracticeWorld(real: real.flatMap { $0.hasRunner ? $0.practising { door.practice?.list.print($0) } : nil })
        // Nobody has been asked yet, so nothing can say that nobody answered.
        isAsking = there == nil && real?.hasRunner == true
        door.practice = self
    }

    /// The page is up, or the app has just been opened again.
    func wake() async { if board == .start, there == nil { await ask() }; await day?.wake(); await day?.call?.look() }
    /// The app is closed or behind another.
    func rest() { day?.rest() }
    /// What there is right now. It's asked for each time, because the weather and the till can change.
    func ask() async {
        guard hasRunner, !isUnderway else { return }
        isUnderway = true; isAsking = true; defer { isUnderway = false; isAsking = false }
        there = await world.practice()
    }

    // MARK: The order

    /// `byItself` is for whoever wants to see how that goes when nobody taps for it. The yes for that comes first, on the board that everybody gets.
    func order(byItself: Bool = false) {
        guard let there, let stall = Stall(practising: there, now: clock(), byItself: byItself) else { return }
        let day = StallModel(stall: stall, tongue: .current, degrees: degrees, clock: clock) { [world] _ in world }
        day.isPad = isPad; day.call = caller.flatMap { CallModel(for: day, world: world, caller: $0, clock: clock) }; self.day = day; board = .order
        Task { await day.wake() }; Task { await day.call?.look() }
    }
    /// The helper came back without a price. Whatever is the matter, the first board has words for it.
    func hasNothing() async { leave(); await ask() }
    /// Back to the first board. An order that's on its way is called off.
    func leave() { drop(); board = .start }
    /// The same after an order is over. The place, the weather or the till may be another by now, so that's asked again.
    func again() async { leave(); await ask() }
    private func drop() { day?.leavesPractice(); day = nil; playing?.cancel(); playing = nil; trick = nil }

    // MARK: Tricks

    func seeTricks() { drop(); board = .tricks }
    /// Plays one. Their own words are cut to what the helper takes, and without any, or without a yes to who reads them, there's nothing to play.
    func play(_ what: Trick.What) {
        guard let there, let new = Trick(what, at: there, pens: world.pens, now: clock(), mayRead: mayWrite) else { return }
        playing?.cancel(); trick = new; board = .trick
        playing = Task { [world, moment] in
            await Trick.play(new.ask, pause: moment, to: { await world.trick($0) }) { [weak self] told in if self?.trick?.ask.trip == new.ask.trip { self?.trick?.hear(told) } }
        }
    }
    /// The same one once more, as a new one.
    func playAgain() { if let trick { play(trick.what) } }
}

/// All there is of the world in practice: the helper, and Square's page. It doesn't know where anybody is, what's in their calendar or what it's like outside, so nothing in practice can depend on that.
struct PracticeWorld: World, Runner {
    let real: (any World & Runner)?
    var knowsWhere: Bool { false }
    func here() async throws -> Here { throw Trouble.noLocation }
    func spots(for search: Lookup, near here: Here, rules: Rules) async throws -> [Spot] { [] }
    func sky(over here: Here) async throws -> Sky { throw Trouble.offline }
    func busy(_ span: DateInterval) async -> [DateInterval] { [] }
    @MainActor func pay(on page: Checkout) async { await real?.pay(on: page) }

    var hasRunner: Bool { real?.hasRunner == true }
    func tell(_ ask: RunnerAsk) async -> RunnerNews? { await real?.tell(ask) }
    func pay(_ trip: UUID) async -> RunnerPay? { await real?.pay(trip) }
    func rules() async -> RunnerRules? { await real?.rules() }
    func practice() async -> RunnerPractice? { await real?.practice() }
    func trick(_ ask: RunnerAsk) async -> RunnerTrick? { await real?.trick(ask) }
    func permit(_ ask: PermitAsk) async -> PermitSays? { await real?.permit(ask) }
    func call(_ ask: RunnerAsk) async -> CallNews? { await real?.call(ask) }
    @MainActor var reach: (calls: Bool, texts: Bool) { real?.reach ?? (false, false) }
    @MainActor func ask(at page: Page, _ words: String) async -> Bool { await real?.ask(at: page, words) ?? false }
    /// A key that's made for this, never leaves the app's memory and isn't in the phone's chip either. The one for real orders has nothing to do with it.
    var pens: any Pens { PhonePens(hasChip: false) }
}
