import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

/// The addresses that lead from Google's and Facebook's pages back into this copy of the app, as it was built (`SWEETWALK_GOOGLE` and `SWEETWALK_FACEBOOK`, docs/accounts.md). A copy without one doesn't offer that way.
public struct WaysBack: Equatable, Sendable {
    public var google, facebook: String?
    public init(google: String? = nil, facebook: String? = nil) { self.google = google; self.facebook = facebook }
}

/// The page where Google or Facebook ask somebody who they are, for this app. It's asked for a number and for nothing else: no address, no name, no picture.
/// No secret of ours is in the app, because everybody who has the app would have it too. Instead every visit begins with a word that only this device knows. The page gets a print of it, and whoever swaps the code for a token has to say the word itself (PKCE). So a code that somebody has read on its way is no use to them.
public struct SignInPage: Equatable, Sendable {
    public let through: Member.Through
    let client, back: String
    /// Nil unless our server has a number there and this copy was built with the way back that belongs to it.
    public init?(_ through: Member.Through, _ ways: SignInWays?, _ backs: WaysBack) {
        let client: String?, back: String?, own: String?
        switch through {
        // Google turns the number round and makes an address of the app out of it.
        case .google: (client, back) = (ways?.google, backs.google); own = client?.wholeMatch(of: /([0-9]+-[a-z0-9]+)\.apps\.googleusercontent\.com/).map { "com.googleusercontent.apps.\($0.1)" }
        case .facebook: (client, back) = (ways?.facebook, backs.facebook); own = client?.wholeMatch(of: /[0-9]{5,20}/).map { "fb\($0.0)" }
        case .apple, .email: return nil
        }
        guard let client, let back, back == own else { return nil }
        self.through = through; self.client = client; self.back = back
    }
    private var isGoogles: Bool { through == .google }
    /// Where they send somebody back to, letter by letter as it's said both times.
    var returns: String { isGoogles ? "\(back):/back" : "\(back)://authorize" }

    #if canImport(CryptoKit)
    /// One visit to that page. `nonce` is the print of this device's key, which ends up in the token, so that's worth nothing to anybody without the key.
    public func visit(nonce: String) -> Visit { visit(nonce: nonce, state: Self.word(), verifier: Self.word()) }
    func visit(nonce: String, state: String, verifier: String) -> Visit {
        var page = URLComponents(string: isGoogles ? "https://accounts.google.com/o/oauth2/v2/auth" : "https://www.facebook.com/v27.0/dialog/oauth")!
        let print = Data(SHA256.hash(data: Data(verifier.utf8))).base64url
        page.percentEncodedQuery = Self.form([("client_id", client), ("redirect_uri", returns), ("response_type", "code"), ("scope", "openid"), ("state", state), ("nonce", nonce), ("code_challenge", print), ("code_challenge_method", "S256")] + (isGoogles ? [("prompt", "select_account")] : []))
        return Visit(asks: self, page: page.url!, state: state, verifier: verifier)
    }
    #endif
    /// 32 bytes from the system's own source of chance.
    static func word() -> String { var chance = SystemRandomNumberGenerator(); return Data((0..<32).map { _ in UInt8.random(in: .min ... .max, using: &chance) }).base64url }
    /// Nothing in a value can end it, or begin another one.
    static func form(_ pairs: [(String, String)]) -> String {
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return pairs.map { "\($0)=\($1.addingPercentEncoding(withAllowedCharacters: plain) ?? "")" }.joined(separator: "&")
    }

    public struct Visit: Equatable, Sendable {
        let asks: SignInPage
        public let page: URL
        let state, verifier: String
        public var through: Member.Through { asks.through }
        /// Only an address that begins with this one closes the page and comes back to the app.
        public var scheme: String { asks.back }
        struct NotForThis: Error {}

        /// The code in the address their page comes back with. Nil when somebody has said no there. Whatever isn't an answer to this very visit is an error, and nothing in it is used.
        public func code(in back: URL) throws -> String? {
            guard let parts = URLComponents(url: back, resolvingAgainstBaseURL: false), parts.scheme?.lowercased() == asks.back else { throw NotForThis() }
            func only(_ name: String) -> String? { let all = (parts.queryItems ?? []).filter { $0.name == name }; return all.count == 1 ? all[0].value : nil }
            guard only("state") == state else { throw NotForThis() }
            if only("error") == "access_denied" { return nil }
            guard only("error") == nil, let code = only("code"), !code.isEmpty, code.utf8.count <= 2048, code.utf8.allSatisfy({ $0 > 0x20 && $0 < 0x7F }) else { throw NotForThis() }
            return code
        }
        /// What swaps it for a token. It goes to them alone.
        public func swap(_ code: String) -> Swap {
            let both = [("client_id", asks.client), ("redirect_uri", asks.returns), ("code_verifier", verifier), ("code", code)]
            guard !asks.isGoogles else { return Swap(through: through, url: URL(string: "https://oauth2.googleapis.com/token")!, body: Data(SignInPage.form(both + [("grant_type", "authorization_code")]).utf8)) }
            var at = URLComponents(string: "https://graph.facebook.com/v27.0/oauth/access_token")!; at.percentEncodedQuery = SignInPage.form(both); return Swap(through: through, url: at.url!, body: nil)
        }
        /// For whoever stands in for them.
        public func answer(_ code: String?, state other: String? = nil) -> URL { URL(string: "\(asks.returns)?" + SignInPage.form([("state", other ?? state), code.map { ("code", $0) } ?? ("error", "access_denied")]))! }
    }
    public struct Swap: Equatable, Sendable {
        public let through: Member.Through
        public let url: URL
        /// A form to post. Without one everything is in the address.
        public let body: Data?
    }
    /// The token that says who somebody is, out of what comes back. There can be keys to more in there, and nobody here reads them or keeps them.
    public static func token(in answer: Data) -> String? {
        struct Answer: Decodable { var id_token: String }
        return (try? JSONDecoder().decode(Answer.self, from: answer)).map(\.id_token).flatMap { AccountAsk.isToken($0) ? $0 : nil }
    }
}

/// An email address, written the one way our server takes one: nothing around it, and its domain in small letters (server/codes.mjs). A line break, a second address, a name or quotes never fit.
public enum MailAddress {
    /// The address in what somebody typed, or nil if that isn't one.
    public static func written(_ typed: String) -> String? {
        let said = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard said.utf8.count <= 254, let it = said.wholeMatch(of: /([A-Za-z0-9._+\-]+)@([A-Za-z0-9\-]+(?:\.[A-Za-z0-9\-]+)+)/) else { return nil }
        let who = String(it.1), parts = it.2.lowercased().split(separator: ".", omittingEmptySubsequences: false)
        guard who.utf8.count <= 64, !who.hasPrefix("."), !who.hasSuffix("."), !who.contains(".."), parts.allSatisfy({ $0.utf8.count <= 63 && !$0.hasPrefix("-") && !$0.hasSuffix("-") }), parts.last?.wholeMatch(of: /[a-z][a-z0-9\-]*[a-z0-9]/) != nil else { return nil }
        return "\(who)@\(parts.joined(separator: "."))"
    }
    /// Six digits, which is what a code is.
    public static func isCode(_ typed: String) -> Bool { typed.wholeMatch(of: /[0-9]{6}/) != nil }
}
