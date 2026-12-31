import Foundation
import Synchronization

// The paid plan: walks that are planned for them. Asking for a walk is free and stays so, and so is everything they've had from it: their walks, their month, what friends answered, an order that's paid.
// Apple sells it and Apple charges for it. Nothing in here ever sees a card, and the price and the length of everything come from Apple, so no board can say one that isn't true. Which product it is comes from the build settings, and a copy that names none sells nothing and has no board about money.

/// What Apple last said about what they've paid for. It's kept, so somebody without a connection still has what they paid for.
public struct Plus: Codable, Equatable, Sendable {
    /// The way Apple tells them apart. `grace` is a card that was declined while Apple still lets them have it, and `declined` the same after that.
    public enum State: String, Codable, Sendable { case on, grace, declined, over, refunded }
    public var state: State
    /// Until when that's paid, or free. With `grace` it's when that ends.
    public var until: Date
    /// Whether Apple charges for the next month by itself.
    public var renews: Bool
    /// These are the free days.
    public var isTrial: Bool
    /// Somebody in their family pays for it.
    public var isShared: Bool
    /// When Apple said so, by the clock of this phone.
    public var heard: Date
    /// The latest this phone's clock has been since then. Whoever sets it back without a connection gets no more days that way.
    var seen: Date?
    /// What the next one costs, as Apple writes it, for the word the day before.
    public var price: Cost?
    public init(_ state: State, until: Date, renews: Bool = true, isTrial: Bool = false, isShared: Bool = false, heard: Date, price: Cost? = nil) {
        self.state = state; self.until = until; self.renews = renews; self.isTrial = isTrial; self.isShared = isShared; self.heard = heard; self.price = price
    }

    /// How long the last word from Apple still counts once the month it was about is over. After that it takes another one. Only for one that was going to go on.
    static let patience: TimeInterval = 3 * 86400
    /// How long Apple's yes counts on a phone whose clock is ahead, so that the month looks over already.
    static let moment: TimeInterval = 3600
    /// Whether they have it now. A clock that's been set back gives nobody more, because it's later than that already.
    public func isIn(now: Date) -> Bool {
        let then = max(now, heard, seen ?? heard)
        return switch state {
        case .on: then < max(until, heard + Self.moment) + (renews ? Self.patience : 0)
        case .grace: then < max(until, heard + Self.moment)
        case .declined, .over, .refunded: false
        }
    }
    /// The same in one word, for whatever has to be said about it.
    public enum Standing: Equatable, Sendable { case none, free(Date), paid(Date), ending(Date, isTrial: Bool), shared(Date), grace(Date), declined, over, refunded }
    public func standing(now: Date) -> Standing {
        guard isIn(now: now) else { return switch state { case .declined, .grace: .declined; case .refunded: .refunded; default: .over } }
        if state == .grace { return .grace(until) }
        return isShared ? .shared(until) : !renews ? .ending(until, isTrial: isTrial) : isTrial ? .free(until) : .paid(until)
    }
}

/// A price the way Apple writes it for this person, and for how long that is.
public struct Cost: Codable, Hashable, Sendable {
    public var text: String, each: Term
    public init(_ text: String, each: Term) { self.text = text; self.each = each }
}
/// Three days, or one month.
public struct Term: Codable, Hashable, Sendable {
    public enum Unit: String, Codable, Sendable { case day, week, month, year }
    public var count: Int, unit: Unit
    public init(_ count: Int, _ unit: Unit) { self.count = count; self.unit = unit }
    func after(_ start: Date, _ calendar: Calendar) -> Date {
        let unit: Calendar.Component = switch unit { case .day: .day; case .week: .weekOfYear; case .month: .month; case .year: .year }
        return calendar.date(byAdding: unit, value: count, to: start) ?? start
    }
}
/// What Apple would sell them, today.
public struct PlusOffer: Equatable, Sendable {
    public var price: Cost
    /// The days that are free first. Nil for somebody who has had theirs, and when there are none.
    public var free: Term?
    public init(_ price: Cost, free: Term?) { self.price = price; self.free = free }
}

/// Apple's shop. The real one is `AppleShop`, and tests and staged boards bring one in memory, so nothing is ever charged by either.
public protocol PlusShop: Sendable {
    /// Whether this is a copy where Apple only plays the buying through, as in TestFlight.
    func isPlay() async -> Bool
    /// What's for sale. Nil while Apple doesn't answer.
    func offered() async -> PlusOffer?
    /// What they have. Nil while Apple doesn't answer, and then the last word counts.
    func has() async -> PlusNews?
    func buy() async -> Bought
    /// Asks Apple again about everything they've ever bought. False when that didn't work, or they gave up on signing in.
    func restore() async -> Bool
    /// Says something each time there may be news.
    func news() -> AsyncStream<Void>
    /// Apple's own page to change or end it.
    @MainActor func manage() async
}
/// Apple's answer about what they have.
public enum PlusNews: Equatable, Sendable { case nothing, plus(Plus) }
/// What came of a tap on the button.
public enum Bought: Equatable, Sendable {
    case done
    /// Somebody has to say yes to it first, a parent or their bank.
    case waits
    /// They've closed Apple's sheet, so there's nothing to say about it.
    case passed
    case failed
}

/// What comes up about the paid plan by itself, and what to say on its board.
extension Stall {
    /// A suggestion has been up, so they know what a walk from here is.
    public var hasSeenOne: Bool { sawOne == true || !isFirst || !crate.isEmpty || !plans.isEmpty }
    /// Whether they can find it at all: only whoever it's for, and not before the first suggestion was up.
    public var maySeePlus: Bool { isPractice != true && mayHavePlanned && hasSeenOne }
    /// "Not now." It stays in Settings, and nothing brings it up by itself again.
    public mutating func passPlus() { passedPlus = true }
    public func standing(now: Date) -> Plus.Standing { plus?.standing(now: now) ?? .none }
    /// What Apple has said by now. Without an answer nothing changes.
    public mutating func hears(_ heard: PlusNews?) { switch heard { case .plus(let new)?: plus = new; case .nothing?: plus = nil; case nil: break } }
    /// The app is open, and it's this late.
    public mutating func isSeen(now: Date) { if let it = plus, now > it.seen ?? it.heard { plus!.seen = now } }
    /// When there's a word about the end of the free days: the day before the first charge, in their hours, and early enough that ending it still costs nothing. Apple wants that a day ahead. Nil when nothing will be charged, and when it's too late for it.
    public func costsSoon(now: Date, calendar: Calendar) -> Date? {
        guard sells == true, let plus, plus.state == .on, plus.isTrial, plus.renews, !plus.isShared, plus.price != nil else { return nil }
        let last = plus.until - 86400 - 2 * 3600
        guard let first = rules.first(on: last, calendar), let end = rules.last(on: last, calendar) else { return nil }
        let at = last < first ? calendar.date(byAdding: .day, value: -1, to: end) ?? last : min(last, end)
        return at > now ? at : nil
    }
}

extension Words {
    private func long(_ span: Term) -> String {
        switch span.unit {
        case .day: span.count == 1 ? say("1 day") : say("\(span.count) days")
        case .week: span.count == 1 ? say("1 week") : say("\(span.count) weeks")
        case .month: span.count == 1 ? say("1 month") : say("\(span.count) months")
        case .year: span.count == 1 ? say("1 year") : say("\(span.count) years")
        }
    }
    /// "$4.99 a month", with whatever Apple says it is.
    public func price(_ price: Cost) -> String { "\(price.text) \(each(price.each))" }
    /// "a month", or "every 3 months".
    public func each(_ span: Term) -> String {
        guard span.count == 1 else { return say("every \(long(span))") }
        return switch span.unit { case .day: say("a day"); case .week: say("a week"); case .month: say("a month"); case .year: say("a year") }
    }
    /// The price is what's painted over the board, and under it for how long.
    public func priceSign(_ offered: PlusOffer) -> [String] { [offered.price.text, each(offered.price.each).uppercased(with: locale)] }
    /// What happens and when, right over the button: until which day it's free, what it is after that, and how to end it.
    public func costs(_ offered: PlusOffer, now: Date) -> String {
        let price = price(offered.price)
        guard let free = offered.free else { return say("\(price) from today, until you cancel.") }
        return say("Free until \(date(free.after(now, calendar))). Then \(price), until you cancel.")
    }
    /// Where to end it, as it's called on their phone.
    public var howToCancel: String { say("Cancel any time: open the Settings app, tap your name, then Subscriptions.") }
    /// The one button.
    public func start(_ offered: PlusOffer) -> String { offered.free.map { say("Start \(long($0)) free") } ?? say("Start for \(price(offered.price))") }
    /// What they have, for Settings and for the board.
    public func stands(_ standing: Plus.Standing, _ price: Cost?) -> String? {
        let then = price.map { self.price($0) }
        return switch standing {
        case .none: nil
        case .free(let until): then.map { say("Free until \(date(until)). Then \($0), until you cancel.") } ?? say("Free until \(date(until)).")
        case .paid(let until): then.map { say("\($0). The next charge is on \(date(until)).") } ?? say("Paid until \(date(until)).")
        case .shared(let until): say("Shared by your family, until \(date(until)).")
        case .ending(let until, let isTrial): isTrial ? say("Canceled. Free until \(date(until)), and nothing is charged.") : say("Canceled. It stays on until \(date(until)).")
        case .grace(let until): say("Apple couldn't charge your card. Update it by \(date(until)) to keep your planned walks.")
        case .declined: say("Apple couldn't charge your card, so no new walks are planned. Update it in Apple's settings.")
        case .over: say("Your plan has ended, so no new walks are planned. Asking for one is free.")
        case .refunded: say("Apple gave your money back, so no new walks are planned. Asking for one is free.")
        }
    }
    /// The word the day before the first charge. It says until when ending it costs nothing.
    public func costsSoon(_ plus: Plus) -> Note? {
        guard let price = plus.price else { return nil }
        return Note(title: say("Your free days end on \(date(plus.until))"), body: say("Then it's \(self.price(price)). To pay nothing, cancel by \(moment(plus.until - 86400)): Settings app, your name, Subscriptions."))
    }
}

#if DEBUG
/// A shop in memory, for tests and staged boards. Never part of a release, and no money is in it.
public final class Kiosk: PlusShop {
    private struct Kept { var has: PlusNews?, offered: PlusOffer?, does: Bought, isPlay: Bool, bought = 0, asked = 0, managed = 0, restores: PlusNews?, news: [AsyncStream<Void>.Continuation] = [] }
    private let kept: Mutex<Kept>, after: Plus
    public static let month = PlusOffer(Cost("$4.99", each: Term(1, .month)), free: Term(3, .day))
    /// `after` is what they have once they've bought it, and `restores` what Apple finds when it's asked again.
    public init(_ has: PlusNews? = .nothing, offered: PlusOffer? = Kiosk.month, does: Bought = .done, after: Plus, restores: PlusNews? = nil, isPlay: Bool = false) { kept = Mutex(Kept(has: has, offered: offered, does: does, isPlay: isPlay, restores: restores)); self.after = after }
    public var bought: Int { kept.withLock { $0.bought } }
    public var managed: Int { kept.withLock { $0.managed } }
    /// Apple says something else from now on.
    public func says(_ heard: PlusNews?) { let all = kept.withLock { $0.has = heard; return $0.news }; for one in all { one.yield() } }

    public func isPlay() async -> Bool { kept.withLock { $0.isPlay } }
    public func offered() async -> PlusOffer? { kept.withLock { $0.offered } }
    public func has() async -> PlusNews? { kept.withLock { $0.asked += 1; return $0.has } }
    public func buy() async -> Bought { kept.withLock { it in it.bought += 1; if it.does == .done { it.has = .plus(after); it.offered?.free = nil }; return it.does } }
    public func restore() async -> Bool { kept.withLock { it in guard let found = it.restores else { return false }; it.has = found; return true } }
    public func news() -> AsyncStream<Void> { let (all, more) = AsyncStream<Void>.makeStream(); kept.withLock { $0.news.append(more) }; return all }
    @MainActor public func manage() async { kept.withLock { $0.managed += 1 } }
}
#endif
