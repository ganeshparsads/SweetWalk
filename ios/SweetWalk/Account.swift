import SweetWalkCore
import Foundation
import Observation

/// Somebody's account, for the pages about it. Who's asked what, and in which order, is in `AccountKeeper`, and what's kept of it is in the day itself. This hands in the real ones, lets one thing end before the next begins, and knows what a page shows meanwhile.
/// A copy that can't sign anybody in has none of these, and then nothing in it leads here.
@MainActor @Observable final class AccountBook: AccountKeeper {
    struct Failure: Equatable { let want: AccountAsk.Want, why: AccountTrouble; var through = Member.Through.apple }
    @ObservationIgnored private let apple: any SigningIn
    @ObservationIgnored private let web: any WebSigningIn
    @ObservationIgnored private let drawer: AppleNumber
    @ObservationIgnored private let helper: any World & Runner
    /// Whose account it is. The day belongs to the model, and so does this.
    @ObservationIgnored weak var model: StallModel?
    /// On its way. And what didn't work last, and why.
    private(set) var underWay: AccountAsk.Want?
    private(set) var failed: Failure?
    /// What our server said last, and whether it said nothing.
    private(set) var stands: AccountSays?
    private(set) var isSilent = false
    /// They've just deleted it, and this is the way they had come in. Where our server couldn't end it there, there's one more thing they can do, and only they can.
    private(set) var deleted: Member.Through?
    var isDeleted: Bool { deleted != nil }
    /// Our server can end it at Apple too, and it has.
    var endsAtApple: Bool { stands?.ends == true && stall.comesThrough == .apple }
    var isOverAtApple: Bool { stands?.ended == true }
    /// What our server says about the ways to sign in, as of the last board that had them on it.
    private var ways: SignInWays?
    /// The address that a code went to in the last half minute. Until then no other goes there, and after that nothing here knows it.
    private(set) var justWritten: String?
    @ObservationIgnored private var waiting: Task<Void, Never>?
    /// How long that is.
    @ObservationIgnored var again = Duration.seconds(30)
    /// They're on the page, waiting for Apple's sheet. Whoever has left it by then never sees one.
    @ObservationIgnored private var isAwaited = false
    /// They had left before Apple's sheet could come up, so there's nothing to tell them.
    @ObservationIgnored private var hasLeft = false
    /// One after another. Apple's sheet closes, the app wakes up behind it, and what that asks mustn't come in between.
    @ObservationIgnored private var last: Task<Void, Never>?
    @ObservationIgnored private var listening: Task<Void, Never>?

    init(_ apple: any SigningIn, _ web: any WebSigningIn, drawer: AppleNumber, helper: any World & Runner) { self.apple = apple; self.web = web; self.drawer = drawer; self.helper = helper }

    // MARK: What the pages do

    /// The ways to sign in that stand on a board, in this order. Each of them has somebody behind it.
    var shown: [Member.Through] { Member.shown(ways, web.backs) }
    var takesMail: Bool { shown.contains(.email) || stall.comesThrough == .email }
    /// A board with them on it has come up. Our server is asked each time, because one can have come along or gone away since.
    func lookForWays() async { ways = await helper.ways() }
    /// A tap on one of the ways to sign in, on any board that has them. Nil for the second of two quick taps, which is the same tap.
    /// `isNew` is a yes to a second account, for whoever has one already that they made another way. Nobody but this device knows that they do, and nothing ever joins the two.
    func comesIn(through way: Member.Through, isNew: Bool = false) async -> SignedIn? {
        guard underWay == nil else { return nil }
        guard shown.contains(way) else { return .no }
        if !isNew, let has = stall.comesThrough, has != way, shown.contains(has) { return .exists(has) }
        if way == .email { moveOn(); return .address }
        await does(.join, through: way)
        return stall.signedIn != nil ? .yes : failed == nil ? .closed : .no
    }
    /// Has a code sent to an address, or says that one is there already. True when there's one to type.
    func sends(to address: String) async -> Bool {
        guard underWay == nil else { return false }; if justWritten == address { return true }
        await runs(.mail, through: .email) { await self.sendCode(to: address) }; guard failed == nil, !hasLeft else { return false }
        justWritten = address; waiting?.cancel(); waiting = Task { [again] in try? await Task.sleep(for: again); if !Task.isCancelled { justWritten = nil } }
        return true
    }
    /// The code they typed, for the address it went to.
    func types(_ code: String, from address: String) async -> Bool {
        guard underWay == nil else { return false }
        await runs(.join, through: .email) { await self.signIn(with: code, to: address) }; return stall.signedIn != nil
    }
    /// Signs them in or out, or deletes the account. The same button twice is once.
    /// `atApple` is whether deleting it should end it there too, as far as our server can.
    func does(_ want: AccountAsk.Want, through way: Member.Through = .apple, atApple: Bool = true) async {
        guard underWay == nil else { return }; let had = stall.comesThrough ?? .apple
        await runs(want, through: way) { switch want { case .join: await self.signIn(through: way); case .leave: await self.signOut(); case .delete: await self.delete(atApple: atApple); case .look, .mail: nil } }
        deleted = want == .delete && failed == nil && stall.signedIn == nil ? had : nil
    }
    private func runs(_ want: AccountAsk.Want, through way: Member.Through, _ work: @escaping @MainActor () async -> AccountTrouble?) async {
        underWay = want; failed = nil; isAwaited = true; hasLeft = false
        let why = await inTurn(work)
        underWay = nil; failed = hasLeft ? nil : why.map { Failure(want: want, why: $0, through: way) }
    }
    /// How it stands on all their devices. It's asked each time the page comes up, because another one may have ordered something since.
    func ask() async {
        isSilent = false; await inTurn { [self] in _ = await look() }
    }
    /// What went wrong on one page isn't told on the next.
    func moveOn() { failed = nil; deleted = nil }
    /// They've left the page. Whatever it said about why they're signed out they know now.
    func leave() { isAwaited = false; hasReadWhy() }
    /// What doesn't work here today or with this helper can't be tried again, so then there's only the way on without it.
    var mayTry: Bool { failed?.why.isWorthAnotherTry ?? true }
    /// The app was opened, or they've come back to it, or Apple says that somebody has stopped it.
    func comeBack() async { listen(); await inTurn { [self] in await wake() } }
    private func listen() {
        listening = listening ?? Task { [weak self, apple] in for await _ in apple.endings() { guard let self else { return }; await comeBack() } }
    }
    /// A name is only of use for friends, and only for as long as they've given themselves none. So nobody else is asked for one.
    var asksForName: Bool { model?.circle.map { $0.friends?.me == nil } == true && stall.firstName == nil }

    private func inTurn<T: Sendable>(_ work: @escaping @MainActor () async -> T) async -> T {
        let before = last, mine = Task { await before?.value; return await work() }
        last = Task { _ = await mine.value }
        return await mine.value
    }

    // MARK: Who it asks

    var stall: Stall { model?.stall ?? Stall(now: .now, secret: 0) }
    func change<T>(_ by: (inout Stall) throws -> T) rethrows -> T {
        guard let model else { var nobodys = stall; return try by(&nobodys) }
        return try model.changeAccount(by)
    }
    var now: Date { model?.now ?? .now }
    var pens: any Pens { helper.pens }
    func tell(_ ask: AccountAsk) async -> AccountSays? { let said = await helper.account(ask); stands = said; isSilent = said == nil; return said }
    func hasSignal() async -> Bool { await helper.hasSignal() }
    func isHelperThere() async -> Bool { await helper.rules() != nil }
    func askApple(for pen: any Pen) async throws -> AppleSays? {
        guard isAwaited else { hasLeft = true; return nil }
        return try await apple.ask(nonce: pen.nonce, name: underWay == .join && asksForName)
    }
    private struct IsNotThere: Error {}
    func askTheirPage(_ way: Member.Through, for pen: any Pen) async throws -> String? {
        guard isAwaited else { hasLeft = true; return nil }
        guard let page = SignInPage(way, ways, web.backs) else { throw IsNotThere() }
        let visit = page.visit(nonce: pen.nonce)
        guard let back = try await web.open(visit), let code = try visit.code(in: back) else { return nil }
        guard let token = await web.swap(visit.swap(code)).flatMap(SignInPage.token) else { throw IsNotThere() }
        return token
    }
    func holds(_ number: String) async -> Bool? {
        switch await apple.stands(number) {
        case .fine: true
        case .stopped: false
        // Without a signal it may only mean that Apple couldn't be asked.
        case .nobody: await hasSignal() ? false : nil
        case .silent: nil
        }
    }
    func number() throws -> String? { try drawer.load() }
    func keep(_ number: String?) throws { try drawer.keep(number) }
}
