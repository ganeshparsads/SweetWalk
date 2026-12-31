import SweetWalkCore
import Foundation
import Observation
import UIKit

/// The one call there can be on a plan: whether they can be phoned, the yes to it, how it's going, and how it went. Only practice has one, because the made-up shop is all that `Call.Callee` knows.
@MainActor @Observable final class CallModel {
    /// What a call takes from the day of whoever has the app. Practice has no account, no name and no notifications of its own.
    struct Caller {
        /// The pen their account knows, or nil for whoever hasn't signed in or has the helper off.
        var pen: @MainActor () -> (any Pen)?
        var name: @MainActor () -> String?
        /// The most their helper may spend in seven days. A call counts toward it, also from practice.
        var week: @MainActor () -> Int
        /// Something was ordered, so their week has less left.
        var spent: @MainActor (Phoning) -> Void
        /// Says it to whoever has the app in a pocket.
        var tells: @MainActor (Words.Note) -> Void
    }
    /// The place's own number, for as long as our server says that they can be phoned.
    private(set) var number: PlaceCard.Call?
    /// What their week has come to so far, on all of their devices.
    private(set) var used = 0
    private(set) var phoning: Phoning?
    /// The pen wouldn't write, so nobody was called.
    private(set) var isUnsigned = false
    /// Between two times it asks how the call is going.
    @ObservationIgnored var moment = Duration.seconds(2)
    @ObservationIgnored private weak var day: StallModel?
    @ObservationIgnored private var watching: Task<Void, Never>?
    /// The yes is on its way, so our server may not know yet what there is to hang up.
    @ObservationIgnored private var isSending = false
    private let world: any World & Runner, caller: Caller, watch: (any CallWatching)?, spot: Spot, clock: @Sendable () -> Date
    var place: String { spot.name }
    var name: String? { caller.name() }

    /// Everything after `clock` is for a copy that starts in the middle.
    init?(for day: StallModel, world: any World & Runner, caller: Caller, watch: (any CallWatching)? = CallWatch(), clock: @escaping @Sendable () -> Date, number: PlaceCard.Call? = nil, used: Int = 0, phoning: Phoning? = nil) {
        guard let spot = day.stall.current?.spot, spot.shop.flatMap(Call.Callee.init) != nil else { return nil }
        self.day = day; self.world = world; self.caller = caller; self.watch = watch; self.spot = spot; self.clock = clock; self.number = number; self.used = used; self.phoning = phoning
    }

    /// Whether there's a row for it: they can be phoned about something that can still be ordered, or there's a call to look at.
    var isOffered: Bool { phoning != nil || number != nil && day?.stall.deal != nil && caller.pen() != nil }
    /// What the board before the call is drawn from: the order and its price, when they'd be there, to the minute, and what's left of their week.
    var offer: (deal: Deal, number: PlaceCard.Call, arrive: Date, week: Call.Week)? {
        guard phoning == nil, let number, let day, let deal = day.stall.deal, caller.pen() != nil else { return nil }
        let there: Date? = switch day.stall.phase { case .going(let o): max(o.arrive, clock() + Double(o.minutes) * 60); case .walking(let o, let since): max(clock(), since + Double(o.minutes) * 60); default: nil }
        // Up to the next full minute, so what's on the board is what's signed.
        return there.map { (deal, number, Date(timeIntervalSince1970: ($0.timeIntervalSince1970 / 60).rounded(.up) * 60), Call.Week(limit: caller.week(), used: used)) }
    }
    /// The plan's own line about it.
    var line: Words.Line? { phoning.flatMap { day?.words.phoned($0, at: place) } }
    /// Today's way to phone them by hand, where this device can.
    var byHand: Page? { world.reach.calls ? phoning?.page : nil }

    /// Asks our server whether they can be phoned, and what their week has come to. It's asked again each time the app is opened, because they close, and somebody may have asked not to be called.
    func look() async {
        guard phoning == nil, let trip = day?.stall.run?.id, let pen = caller.pen() else { number = nil; return }
        let news = await world.call(.call(CallAsk(trip: trip, place: spot.toCall, purse: pen.number)))
        if phoning == nil { number = news?.trip == trip ? news?.call : nil; used = news?.used ?? 0 }
    }

    /// A call that a rule stopped was never made. So the way back from that board leads to where they can ask for another one.
    func putBack() async { if case .no? = phoning?.stage { phoning = nil; await look() } }

    /// The yes. `shown` is what stood on the board, and that's what gets signed. There's one call on a plan and never a second.
    func call(_ shown: Call) {
        guard phoning == nil, let number, let day, let pen = caller.pen() else { return }
        guard let new = Phoning(shown, at: number, with: pen, now: clock()) else { isUnsigned = true; return }
        isUnsigned = false; phoning = new; day.phoned(new)
        watch?.starts(saying(new)) { [weak self] in self?.hangUp() }
        watching = Task { await follow(for: pen.number, week: caller.week()) }
    }
    /// Asks how it's going until that's known, also while the app is in a pocket.
    private func follow(for purse: UUID, week: Int) async {
        while !Task.isCancelled, let it = phoning, it.stage.isOn {
            // They're there, or they aren't going after all. Either way nobody needs the call any more.
            if day?.stall.isPracticeOver != false { hangUp() }
            let ask = (phoning ?? it).ask(spot.toCall, purse: purse, week: week, now: clock())
            isSending = if case .call(let own) = ask { own.yes != nil } else { false }
            let news = await world.call(ask); isSending = false
            hear(news); guard phoning?.stage.isOn == true else { break }
            try? await Task.sleep(for: moment)
        }
        guard let it = phoning, let day else { watch?.ends(); return }
        if it.isOrdered { caller.spent(it) }
        if let note = day.words.ring(it, at: place), UIApplication.shared.applicationState != .active { caller.tells(note) }
        watch?.ends()
    }
    private func hear(_ news: CallNews?) {
        phoning?.hear(news, now: clock())
        if let phoning { day?.phoned(phoning); watch?.says(saying(phoning)) }
    }
    private func saying(_ it: Phoning) -> Words.Note { let said = (day?.words ?? Words(calendar: .current)).phoning(it, at: place); return Words.Note(title: said.spoken, body: said.text) }
    /// It's over at once. While the yes is still on its way this says so ahead of it, and then once more when that has arrived.
    func hangUp() {
        guard let it = phoning, it.stage.isOn, !it.isHungUp else { return }
        phoning?.hangUp(); if let phoning { watch?.says(saying(phoning)) }
        Task { let news = await world.call(.hang(it.call.trip)); if !isSending { hear(news) } }
    }
    /// They phone the place themselves. iOS has the call from here on.
    func phoneThem() { if let byHand { Task { _ = await world.ask(at: byHand, "") } } }
}
