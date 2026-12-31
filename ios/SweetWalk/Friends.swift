import SweetWalkCore
import Foundation
import Observation

/// Your friends, for the pages about them. It passes on what you do and shows what came back, and until something has come back it hasn't happened.
/// A copy without anybody to keep friends has none of these, and then nothing in it leads here.
@MainActor @Observable final class FriendBook {
    struct Failure: Equatable { let deed: Deed, why: NotDone.Why }
    @ObservationIgnored private let crew: any Crew
    /// How it was the last time it could be asked, or what this phone knows by itself. Nil until then.
    private(set) var friends: Friends? { didSet { if let friends { hears?(friends) } } }
    /// This phone is certain by itself that there are none.
    private var hasNobody = false
    /// Whoever goes by what's said there, each time somebody has looked: the plan that a friend is asked along to.
    @ObservationIgnored var hears: ((Friends) -> Void)?
    /// Where the names beside the bells go, and the ones that lie there. A staged board and a test have no such place.
    @ObservationIgnored private let plates: Nameplates?
    @ObservationIgnored private var written: [Knocker]?
    @ObservationIgnored private var isErasing = false
    /// The last time somebody looked, there was no answer.
    private(set) var isAway = false
    /// On its way. And what didn't work last, and why.
    private(set) var underWay: Set<Deed> = []
    private(set) var failed: Failure?
    /// The way in for the next friend, or why there's none. Neither while it's being asked for.
    private(set) var link: URL?
    private(set) var noLink: NotDone.Why?
    /// A friend's link, until it's clear who it's from. And why one didn't lead to anybody.
    private(set) var opening: URL?
    private(set) var noWay: NotDone.Why?
    /// Invitations that can wait, until the app is closed.
    private(set) var later: Set<Friend.ID> = []
    /// One after another, so an older answer can't come in over a newer one.
    @ObservationIgnored private var last: Task<Void, Never>?
    /// The last time the app looked by itself.
    @ObservationIgnored private var looked: Date?

    init(_ crew: any Crew, plates: Nameplates? = nil) { self.crew = crew; self.plates = plates }

    /// What this phone knows by itself. It asks nobody, so it's for wherever friends come up without being what the page is about.
    func knows() async { await inTurn { [self] in if friends == nil { friends = await crew.known() } } }
    /// They're going with a friend, so now it matters whether there is one. Whoever never had any needn't open a page about friends first, and nobody else is asked.
    func looksForAny() async { await inTurn { [self] in if friends == nil { friends = await crew.known() }; hasNobody = friends == nil ? await crew.hasNobody() : false } }
    /// Nobody is a friend here yet, and that's certain.
    var hasNone: Bool { friends?.people.isEmpty ?? hasNobody }
    /// The app was opened. A friend may have asked them along by now, or said something to what they were asked, and that's worth a look each time: their phone may not have said so, and the board shows what's in the letter and nothing else.
    /// Without a friend that's nothing to anybody, but for somebody whose link is out: a yes to that is kept for a week, so once a day it's looked for. And what was left over from forgetting is done.
    func wake(now: Date) async {
        await knows()
        let isDue = friends?.isWaiting == true && looked.map { now.timeIntervalSince($0) > 86_400 } ?? true
        if hasFriends || isDue { await look(); if !isAway { looked = now } }
        await crew.finish()
    }
    var hasFriends: Bool { friends?.people.isEmpty == false }
    /// Friends take an account here, and whoever's phone this is has none. Their friends stay where they are, nobody looks for anything new from them, and their phones don't ring this one.
    func rests() async { await knows(); if hasFriends { await isCalled(nil) } }
    /// What Apple calls this phone, for the bells that friends may ring here. Nil when it may not show anything.
    func isCalled(_ phone: PhoneName?) async { await inTurn { [self] in await crew.hears(as: phone) } }
    /// What a friend's phone has sent, and which friend that is. Nil when it's from none of them.
    func whose(_ ring: Ring, words: Words, now: Date) async -> (who: Friend, heard: Heard)? {
        await knows()
        guard let id = await crew.whose(about: ring.about, knock: ring.knock), let who = friends?.friend(id), let all = await crew.knockers() else { return nil }
        return Heard(about: ring.about, knock: ring.knock, from: all, words: words, now: now).map { (who, $0) }
    }
    /// Leaves the names where whatever opens a knock finds them, as soon as one has come, gone or changed.
    private func writePlates() async {
        guard !isErasing, let plates, let all = await crew.knockers(), !isErasing, all != written else { return }
        written = all; await Errand.ask { plates.put(all) }
    }
    func look() async {
        await inTurn { [self] in do { friends = try await crew.look(); isAway = false } catch { isAway = true } }
    }
    /// True once it's done. The same thing twice at once is one thing.
    @discardableResult func does(_ deed: Deed) async -> Bool {
        guard underWay.insert(deed).inserted else { return false }
        failed = nil
        return await inTurn { [self] in
            defer { underWay.remove(deed) }
            do { friends = try await crew.does(deed); isAway = false; return true } catch {
                failed = Failure(deed: deed, why: Self.why(error))
                // Somebody else was faster with their link, so there's nothing left to say yes to, and a board of its own says so.
                if failed?.why == .usedUp { noWay = .usedUp; friends = await crew.known() ?? friends }
                return false
            }
        }
    }
    func getLink() async {
        link = nil; noLink = nil
        await inTurn { [self] in do { link = try await crew.link(); friends = await crew.known() ?? friends } catch { noLink = Self.why(error) } }
    }
    /// A friend's link has opened the app, or somebody tries it again. After this it's an invitation like any other, unless `noWay` says why it can't be.
    func open(_ link: URL) async {
        opening = link; noWay = nil
        await inTurn { [self] in
            do {
                let all = try await crew.open(link); friends = all; isAway = false; if let who = all.from { later.remove(who) }
                if opening == link { opening = nil }
            } catch { if opening == link { noWay = Self.why(error) } }
        }
    }
    /// They've read why, or gone somewhere else.
    func closeLink() { opening = nil; noWay = nil }
    /// It's all gone from here at once. The rest takes as long as it takes, and nobody has to wait for it.
    func forget() async {
        func clear() { friends = nil; hasNobody = true; failed = nil; link = nil; noLink = nil; later = []; isAway = false; looked = nil; closeLink(); if let plates { written = []; Errand.run { plates.put([]) } } }
        // Until that's done there's still somebody to ask for the names, and nobody writes them down any more.
        isErasing = true; clear(); async let gone: Void = crew.forget()
        await inTurn { clear() }; await gone; isErasing = false
    }
    /// What went wrong on one page isn't told on the next.
    func moveOn() { failed = nil }
    func putOff(_ id: Friend.ID) { later.insert(id) }
    func bringBack(_ id: Friend.ID) { later.remove(id) }

    private static func why(_ error: any Error) -> NotDone.Why { (error as? NotDone)?.why ?? .away }
    private func inTurn<T: Sendable>(_ work: @escaping @MainActor () async -> T) async -> T {
        let before = last, mine = Task { await before?.value; return await work() }
        last = Task { _ = await mine.value; await writePlates() }
        return await mine.value
    }

    /// There's nothing to sign in to: whoever keeps your friends knows you by a key that it makes when one is needed. Whether the app shows friends to a guest is decided in `StallModel.friends`, and this one hears nothing about an account.
    func isReady() async -> Bool { true }
}
