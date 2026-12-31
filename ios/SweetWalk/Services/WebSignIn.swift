import AuthenticationServices
import SweetWalkCore
import UIKit

/// Google and Facebook, as far as signing in goes. It's handed in like Apple is, so no test and no staged board ever opens a page of theirs.
protocol WebSigningIn: Sendable {
    /// The way back from there into this copy of the app.
    var backs: WaysBack { get }
    /// Their page about who somebody is, in iOS's own sheet for that, and the address it comes back with. Nil when they've closed it.
    @MainActor func open(_ visit: SignInPage.Visit) async throws -> URL?
    /// What they give for the code in there. Nil when nobody answers.
    func swap(_ ask: SignInPage.Swap) async -> Data?
}

/// The real one, and the only file of the app that opens such a page. It's Safari's own, so the app sees neither a password nor what else is on there, and somebody who's signed in at Google in Safari only has to pick themselves.
struct WebSignIn: WebSigningIn {
    let outside: Outside
    var backs: WaysBack { Self.built }
    /// The ones this copy was built with.
    static let built = WaysBack(google: given("SweetWalkGoogle"), facebook: given("SweetWalkFacebook"))
    /// An empty setting is none.
    private static func given(_ name: String) -> String? { (Bundle.main.object(forInfoDictionaryKey: name) as? String).flatMap { $0.isEmpty ? nil : $0 } }

    /// What they hear, in the words of the receipt.
    static var asking: String { say("Opened its page about signing in, with a print of the key that signs your yeses. It's asked for a number and nothing else.") }
    private struct NothingCame: Error {}

    @MainActor func open(_ visit: SignInPage.Visit) async throws -> URL? {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { throw NothingCame() }
        outside.print(ReceiptLine(at: .now, to: visit.through.name, sent: Self.asking))
        return try await Sheet(over: window).show(visit)
    }
    func swap(_ ask: SignInPage.Swap) async -> Data? { await outside.swap(ask) }

    /// iOS keeps the sheet for as long as somebody keeps the session, so this waits until it's gone, one way or the other.
    @MainActor private final class Sheet: NSObject, ASWebAuthenticationPresentationContextProviding {
        private let window: UIWindow
        private var session: ASWebAuthenticationSession?, over: CheckedContinuation<URL?, any Error>?
        init(over window: UIWindow) { self.window = window }
        func show(_ visit: SignInPage.Visit) async throws -> URL? {
            // Nobody says on which thread that comes back, so it takes its own way to the main one.
            let session = ASWebAuthenticationSession(url: visit.page, callback: .customScheme(visit.scheme)) { @Sendable back, error in Task { @MainActor in self.end(back, error) } }
            session.presentationContextProvider = self; self.session = session
            return try await withCheckedThrowingContinuation { over = $0; if !session.start() { end(nil, nil) } }
        }
        func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { window }
        private func end(_ back: URL?, _ error: (any Error)?) {
            guard let over else { return }; self.over = nil; session = nil
            if let back { over.resume(returning: back) } else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { over.resume(returning: nil) } else { over.resume(throwing: error ?? NothingCame()) }
        }
    }
}
