import Foundation

// Once a day our server can wake the app for the coach, so that it can write its one reminder anew while nobody has it open. This is what the phone keeps for that, and when it's of any use.
// What wakes it has nothing in it: no words, and nothing about anybody. iOS promises nothing about it either, so whatever was set before stays until there's something better.

/// The bell this phone hangs on for the coach. Where it is and the word for it are drawn here, so nothing about it says whose it is. `edge/friends.mjs` is the other end.
public struct CoachBell: Codable, Equatable, Sendable {
    let at, word: Data
    /// What Apple called this phone, and the half hour of the day at which it wants to be woken, counted from midnight in Greenwich. The server knows no other clock.
    var phone: PhoneName, half: Int
    /// When it went out the last time. After that many days without a word from here the server lets go of it.
    var on: Date
    static let days = 14
    /// It isn't hung there again before this. It's once a day, or a quarter of an hour after nobody answered.
    var again: Date
    /// When nobody answered to taking it down. It's tried again after a quarter of an hour, or as soon as there's a connection.
    var missed: Date?
    /// Whether the server may have it. Only its own no, and nothing before that, means that it hasn't.
    var mayHang = false
    /// Everything was erased. So this one comes down, whatever they still have on, and the next one is another.
    var isOver = false
    /// The half hour somebody's clock says that is.
    func time(_ now: Date) -> Date { Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 86400).rounded(.down) * 86400 + Double(half) * 1800) }
    static func half(of time: Date) -> Int { Int((time.timeIntervalSince1970 / 1800).rounded(.down)) % 48 }
}

/// What there is to do about it.
public enum BellDeed: Equatable, Sendable {
    /// Nobody here knows yet what Apple calls this phone.
    case asksApple
    case hang(CoachBell), takeDown(CoachBell)
}
/// What the server said to that. Nil anywhere is silence, and then nobody knows whether it got there.
public enum BellSays: Sendable { case yes, no }

extension Stall {
    /// How long before the next reminder it would like to be woken. What it finds then is still from a moment ago when the reminder comes, also when iOS takes its time.
    static let wakesAhead: TimeInterval = 2 * 3600
    /// And how long it waits after nobody answered.
    static let pause: TimeInterval = 900

    /// Whether it's any use to be woken for the coach: it's on, and so is the one reminder that says what it has in mind. A guest has no coach. Whoever has their walks planned hears before each of those, and gets no such reminder.
    public func isWokenByCoach(now: Date) -> Bool { isCoached && tellsMe && isPractice != true && !isPlannedFor(now: now) }

    /// What there is to do now. `may` is what they let the app do, and nil until that's known. `isHere` is whether they have it open: only then is the server told that they still want this, so whoever never opens it isn't woken for long.
    /// `phone` is what Apple calls this phone, and nil before it has said so. `isBack` is when there's a connection again.
    public mutating func aboutCoachBell(as phone: PhoneName?, may: Bool?, isHere: Bool, isBack: Bool = false, busy: [DateInterval], now: Date, calendar: Calendar) -> BellDeed? {
        if let bell = coachBell, bell.isOver || !isWokenByCoach(now: now) || may == false {
            guard bell.mayHang, bell.on + Double(CoachBell.days + 1) * 86400 > now else { coachBell = nil; return nil }
            return isBack || bell.missed.map { !(0..<Self.pause).contains(now.timeIntervalSince($0)) } ?? true ? .takeDown(bell) : nil
        }
        guard may == true, isHere, isWokenByCoach(now: now), coachBell.map({ now >= $0.again || $0.on > now || phone != nil && phone != $0.phone }) ?? true else { return nil }
        guard let phone else { return .asksApple }
        let half = halfToWake(busy: busy, now: now, calendar: calendar)
        func random(_ count: Int) -> Data { Data((0..<count).map { _ in UInt8.random(in: 0...255) }) }
        var bell = coachBell ?? CoachBell(at: random(16), word: random(32), phone: phone, half: half, on: now, again: now)
        (bell.phone, bell.half, bell.on, bell.missed) = (phone, half, now, nil)
        // It's written down before it goes, because the app can be closed before the answer comes.
        coachBell = bell; coachBell!.mayHang = true; coachBell!.again = now + Self.pause
        return .hang(bell)
    }
    /// What came of it. A no to hanging it is a server that doesn't do this yet, or one that's full, and tomorrow it may be another one. Nothing hangs there under a word that was refused before anybody took it.
    public mutating func hear(_ said: BellSays?, about deed: BellDeed, now: Date, calendar: Calendar) {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now + 86400
        switch deed {
        case .asksApple: return
        case .hang(let bell):
            guard coachBell?.at == bell.at else { return }
            switch said { case .yes: coachBell!.again = tomorrow; case .no: coachBell!.again = tomorrow; coachBell!.mayHang = bell.mayHang; case nil: coachBell!.again = now + Self.pause }
        case .takeDown(let bell):
            guard coachBell?.at == bell.at else { return }
            // Without this word nothing hangs there, so a no is as good as a yes.
            if said == nil { coachBell!.missed = now } else { coachBell = nil }
        }
    }
    /// Whether our server may have one, for the page that says what it keeps.
    public var hasCoachBell: Bool { coachBell?.mayHang == true }
    /// Whether one still has to come down and nobody has heard that yet.
    public func owesBell(now: Date) -> Bool { coachBell.map { $0.mayHang && ($0.isOver || !isWokenByCoach(now: now)) } ?? false }

    /// Two hours before the next reminder after today, because it's tomorrow at the earliest. Without one it's an hour before their day begins.
    func halfToWake(busy: [DateInterval], now: Date, calendar: Calendar) -> Int {
        let all = headsUps(busy: busy, now: now, calendar: calendar), next = all.first { !calendar.isDate($0.at, inSameDayAs: now) } ?? all.first
        return CoachBell.half(of: next.map { $0.at - Self.wakesAhead } ?? (rules.first(on: now, calendar) ?? now) - 3600)
    }
}

extension Words {
    /// For the receipt, before it goes.
    public func line(for deed: BellDeed, now: Date) -> String {
        switch deed {
        case .asksApple: say("Asked what it calls this \(device), so our server can wake the app for your coach")
        case .hang(let bell): say("Let our server wake the app for your coach, once a day \(at(bell.time(now)))")
        case .takeDown: say("Our server doesn't wake the app for your coach any more")
        }
    }
}

#if canImport(CryptoKit)
/// Takes that to our server, by the way letters between friends go.
public struct CoachBells: Sendable {
    private let post: Post
    public init(carrier: any Carrier) { post = Post(carrier: carrier) }
    public func does(_ deed: BellDeed, _ line: String) async -> BellSays? {
        do {
            switch deed { case .asksApple: return nil; case .hang(let bell): try await post.hang(for: bell, line); case .takeDown(let bell): try await post.takeDown(bell, line) }
            return .yes
        } catch is NotDone { return .no } catch { return nil }
    }
}
#endif
