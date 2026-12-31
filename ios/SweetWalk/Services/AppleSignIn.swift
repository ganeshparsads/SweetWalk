import AuthenticationServices
import SweetWalkCore
import UIKit

/// Apple, as far as signing in goes. It's handed in like the keychain, so no test and no staged board ever gets to the real one.
protocol SigningIn: Sendable {
    /// Apple's own sheet, for whoever holds the key with this print. Nil when they've closed it. `name` asks what they're called too, and nothing ever asks for an email address.
    @MainActor func ask(nonce: String, name: Bool) async throws -> AppleSays?
    /// How it stands with the person Apple gave this number.
    func stands(_ number: String) async -> AppleStands
    /// A word whenever Apple says by itself that somebody has stopped it.
    func endings() -> AsyncStream<Void>
}
/// `nobody` is what Apple says when there's another Apple Account on this device. It says the same when it couldn't look, and not which of the two it was.
enum AppleStands: Sendable { case fine, stopped, nobody, silent }

/// Whoever says who somebody is, and what's kept of that on this device. A copy that may not ask Apple has none of it, and then nobody can sign in there any other way either.
protocol Registry: Sendable {
    var signIn: (apple: any SigningIn, web: any WebSigningIn, drawer: AppleNumber)? { get }
}

/// The real one, and the only file of the app that knows it. What goes to Apple is on the receipt before it goes, like everything else.
struct AppleSignIn: SigningIn {
    let print: @MainActor @Sendable (ReceiptLine) -> Void

    /// Asking Apple is a right that a copy is signed with, and SWEETWALK_RIGHTS in SweetWalk.xcconfig is the one place that gives it. Apple also puts into its token which app it's for, and our server takes it from this one only. So a copy without the right or with another name doesn't offer what couldn't work.
    static let isHere = may(rights: Bundle.main.object(forInfoDictionaryKey: "SweetWalkRights") as? String, as: Bundle.main.bundleIdentifier)
    static func may(rights: String?, as name: String?) -> Bool { rights?.isEmpty == false && name == "app.sweetwalk.ios" }

    /// What Apple hears, in the words of the receipt.
    static func asking(name: Bool) -> String { name ? say("Asked for a sign-in and your name, with a print of the key that signs your yeses") : say("Asked for a sign-in, with a print of the key that signs your yeses") }
    static var asksAgain: String { say("Asked if you're still signed in") }
    private struct NothingCame: Error {}

    @MainActor func ask(nonce: String, name: Bool) async throws -> AppleSays? {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { throw NothingCame() }
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = name ? [.fullName] : []; request.nonce = nonce
        print(ReceiptLine(at: .now, to: "Apple", sent: Self.asking(name: name)))
        do { return try await Sheet(over: window).lay(request) } catch let error as ASAuthorizationError where error.code == .canceled { return nil }
    }
    func stands(_ number: String) async -> AppleStands {
        await print(ReceiptLine(at: .now, to: "Apple", sent: Self.asksAgain))
        // With "not found" there's always an error too, so the way that only gives back one of the two would lose it.
        return await withCheckedContinuation { said in
            ASAuthorizationAppleIDProvider().getCredentialState(forUserID: number) { state, _ in said.resume(returning: Self.meaning(of: state)) }
        }
    }
    private static func meaning(of state: ASAuthorizationAppleIDProvider.CredentialState) -> AppleStands {
        switch state { case .authorized, .transferred: .fine; case .revoked: .stopped; case .notFound: .nobody; @unknown default: .silent }
    }
    func endings() -> AsyncStream<Void> {
        AsyncStream { out in
            let work = Task { for await _ in NotificationCenter.default.notifications(named: ASAuthorizationAppleIDProvider.credentialRevokedNotification).map({ _ in }) { out.yield() } }
            out.onTermination = { _ in work.cancel() }
        }
    }

    /// Lays Apple's sheet over the board and waits until it's gone, one way or the other. Apple keeps it for as long as that takes.
    @MainActor private final class Sheet: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
        private let window: UIWindow
        private var over: CheckedContinuation<AppleSays, any Error>?
        init(over window: UIWindow) { self.window = window }
        func lay(_ request: ASAuthorizationRequest) async throws -> AppleSays {
            let apple = ASAuthorizationController(authorizationRequests: [request]); apple.delegate = self; apple.presentationContextProvider = self
            return try await withCheckedThrowingContinuation { over = $0; apple.performRequests() }
        }
        func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor { window }
        func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization given: ASAuthorization) { end(Result { try Self.read(given.credential) }) }
        func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: any Error) { end(.failure(error)) }
        private func end(_ said: Result<AppleSays, any Error>) { over?.resume(with: said); over = nil }
        /// Everything we use of what Apple gives us. The first name is what friends say, and some people have only the other one.
        private static func read(_ given: any ASAuthorizationCredential) throws -> AppleSays {
            guard let it = given as? ASAuthorizationAppleIDCredential, let token = it.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else { throw NothingCame() }
            return AppleSays(token: token, number: it.user, name: [it.fullName?.givenName, it.fullName?.familyName].compactMap { $0 }.first { !$0.isEmpty },
                             code: it.authorizationCode.flatMap { String(data: $0, encoding: .utf8) })
        }
    }
}
