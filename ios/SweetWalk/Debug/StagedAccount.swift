#if DEBUG
import SweetWalkCore
import Foundation
import Synchronization

/// Signing in on a staged board. Apple, Google, Facebook, the keychain and our server are all made up, and gone with the scene. No email goes anywhere, and the code is always the same one.
/// Whoever is signed in there has gone through the same steps as everybody, before anything else on the board could happen.
final class PretendAccount: Sendable {
    /// What comes of it when they press the button.
    static let endings = ["out", "offline", "noapple", "nohelper", "refused", "full", "old", "device", "exists", "nomail", "often"]
    /// They're signed in already, and this is what has happened since.
    static let since = ["in", "ends", "two", "much", "silent", "away", "key", "stopped", "elsewhere"]
    static let code = "135790", google = "123456789012-madeup0madeup.apps.googleusercontent.com", facebook = "123456789012"
    /// Our server has all four, unless `-ways apple,email` or the like says otherwise.
    let ways: SignInWays
    static let backs = WaysBack(google: "com.googleusercontent.apps.123456789012-madeup0madeup", facebook: "fb123456789012")
    private let how: String, safe = MadeUpSafe(), there: Mutex<(isIn: Bool, hasBegun: Bool, tries: Int)>
    init(_ how: String, ways: String? = nil) {
        let has = { (way: String) in ways.map { $0.split(separator: ",").contains(way[...]) } ?? true }
        self.ways = SignInWays(apple: has("apple"), google: has("google") ? Self.google : nil, facebook: has("facebook") ? Self.facebook : nil, email: has("email"))
        self.how = how; there = Mutex((false, false, 0)); if Self.endings.contains(how) { begins() } }
    private var hasBegun: Bool { there.withLock { $0.hasBegun } }
    private func begins() { there.withLock { $0.hasBegun = true }; if how == "device" { safe.says = .locked }; if how == "key" { safe.kept = [:] } }

    /// The helper on the board says as much about everything else as this one does.
    var runs: String { ["offline", "nohelper", "silent", "away"].contains(how) ? "silent" : "plain" }
    /// They made an account through Google on this device, and signed out again.
    var hasGoogle: Bool { how == "exists" }
    /// What it says about the ways, as long as anybody there answers at all.
    var says: SignInWays? { hasBegun && ["offline", "nohelper", "old", "silent", "away"].contains(how) ? nil : ways }
    var hasSignal: Bool { !(hasBegun && ["offline", "away"].contains(how)) }

    @MainActor func begin(_ model: StallModel) {
        guard Self.since.contains(how), let book = model.account else { return }
        Task { await book.does(.join); begins(); if how == "elsewhere" { await book.ask() } else { await book.comeBack() } }
    }

    /// Our server, as far as it goes for one device that asks about itself.
    func hears(_ ask: AccountAsk) -> AccountSays? {
        there.withLock { now in
            if now.hasBegun, ["offline", "nohelper", "old", "silent", "away"].contains(how) { return nil }
            switch ask.want {
            case .join:
                if how == "refused" { return .init(.refused) }; if how == "full" { return .init(.full) }
                if ask.more.through == .email { guard ask.more.code == Self.code else { now.tries += 1; return .init(now.tries < 5 ? .wrong : .over) } }
                now.isIn = true
            case .mail: now.tries = 0; return .init(how == "nomail" ? .unsure : how == "often" ? .wait : .sent)
            case .leave: now.isIn = false
            // One that can end it at Apple too. It only says that it did when somebody has been through Apple's sheet.
            case .delete: now.isIn = false; if ask.code != nil { return .init(.out, ended: true) }
            case .look, nil: if now.hasBegun, how == "elsewhere" { now.isIn = false }
            }
            return now.isIn ? .init(.isIn, devices: ["two", "much"].contains(how) ? 2 : 1, cents: ["two": 1350, "much": 3400][how] ?? 950, ends: how == "ends" ? true : nil) : .init(.out)
        }
    }
    func signIn(_ print: @escaping @MainActor @Sendable (ReceiptLine) -> Void) -> (apple: any SigningIn, web: any WebSigningIn, drawer: AppleNumber) { (Apple(person: self, print: print), Web(person: self, print: print), AppleNumber(safe: safe.safe)) }

    /// `StandInSheet` comes up in place of their page, and nothing is asked of anybody.
    private struct Web: WebSigningIn {
        let person: PretendAccount, print: @MainActor @Sendable (ReceiptLine) -> Void
        private struct NoAnswer: Error {}
        var backs: WaysBack { PretendAccount.backs }
        @MainActor func open(_ visit: SignInPage.Visit) async throws -> URL? {
            print(ReceiptLine(at: Staged.opening, to: visit.through.name, sent: WebSignIn.asking))
            if person.how == "noapple" { throw NoAnswer() }
            guard person.hasBegun else { return visit.answer("made-up-code") }
            return await StandInSheet.offer("Sign in with \(visit.through.name)", "A number, and nothing else", yes: "Continue") ? visit.answer("made-up-code") : nil
        }
        func swap(_ ask: SignInPage.Swap) async -> Data? { await print(ReceiptLine(at: Staged.opening, to: ask.through.name, sent: Outside.swapping)); return Data(#"{"id_token":"made.up.token"}"#.utf8) }
    }

    /// What it's asked is on the receipt here as well. `StandInSheet` comes up in place of Apple's.
    private struct Apple: SigningIn {
        let person: PretendAccount, print: @MainActor @Sendable (ReceiptLine) -> Void
        private struct NoAccount: Error {}
        @MainActor func ask(nonce: String, name: Bool) async throws -> AppleSays? {
            print(ReceiptLine(at: Staged.opening, to: "Apple", sent: AppleSignIn.asking(name: name)))
            if person.how == "noapple" { throw NoAccount() }
            let says = AppleSays(token: "made.up.token", number: "001234.made-up.0905", name: name ? Staged.signsIn : nil, code: "made.up.code")
            guard person.hasBegun else { return says }
            return await StandInSheet.offer("Sign in to Sweet Walk", name ? "A number for this app, and your name" : "A number for this app", yes: "Continue") ? says : nil
        }
        func stands(_ number: String) async -> AppleStands {
            await print(ReceiptLine(at: Staged.opening, to: "Apple", sent: AppleSignIn.asksAgain))
            return person.hasBegun && person.how == "stopped" ? .stopped : .fine
        }
        func endings() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
    }
}

extension PretendWorld: Registry {
    var signIn: (apple: any SigningIn, web: any WebSigningIn, drawer: AppleNumber)? { person?.signIn(print) }
    func ways() async -> SignInWays? { await print(ReceiptLine(at: Staged.opening, to: "Your helper", sent: Outside.line(for: .ways))); return person?.says }
    func hasSignal() async -> Bool { person?.hasSignal ?? true }
    func account(_ ask: AccountAsk) async -> AccountSays? {
        await print(ReceiptLine(at: Staged.opening, to: Outside.reader(of: .me(ask)), sent: Outside.line(for: .me(ask))))
        try? await Task.sleep(for: .seconds(0.3))
        return person?.hears(ask)
    }
}

#endif
