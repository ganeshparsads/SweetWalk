import Foundation
import Testing
@testable import SweetWalkCore
#if canImport(CryptoKit)
import CryptoKit
#endif

/// Signing in some other way than through Apple: which ways there are, what Google's and Facebook's pages are asked and may answer, and a code by email. The server's half is in test/people.test.mjs, and what both sides agreed on in `shared/runner.json`.
@MainActor struct WaysInTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private static let google = "123456789012-madeup0madeup.apps.googleusercontent.com", facebook = "123456789012"
    private static let backs = WaysBack(google: "com.googleusercontent.apps.123456789012-madeup0madeup", facebook: "fb123456789012")

    // MARK: What stands on a board

    /// Every mix there can be: what our server has, and which ways back this copy was built with. A button is there when both are, in the order they're drawn in, and an older or a silent server means Apple alone.
    @Test func theBoardShowsWhatTheServerHasAndNoMore() {
        for mix in 0..<64 {
            func has(_ bit: Int) -> Bool { mix >> bit & 1 == 1 }
            let ways = SignInWays(apple: has(0), google: has(1) ? Self.google : nil, facebook: has(2) ? Self.facebook : nil, email: has(3)), backs = WaysBack(google: has(4) ? Self.backs.google : nil, facebook: has(5) ? Self.backs.facebook : nil)
            let right = [(Member.Through.apple, has(0)), (.google, has(1) && has(4)), (.facebook, has(2) && has(5)), (.email, has(3))].filter(\.1).map(\.0)
            #expect(Member.shown(ways, backs) == right, "\(ways), \(backs)"); #expect(Member.shown(nil, backs) == [.apple])
        }
        #expect(Member.shown(SignInWays(), Self.backs) == [], "a server that says it has none has none")
        // A number that isn't one, or that belongs to another way back, leads nowhere.
        for odd in ["", "123456789012", "x.apps.googleusercontent.com", Self.google + "\n", Self.google.uppercased(), "999-madeup0madeup.apps.googleusercontent.com", "123456789012-madeup0madeup.apps.googleusercontent.com.example"] { #expect(SignInPage(.google, SignInWays(google: odd), Self.backs) == nil, "\(odd)") }
        for odd in ["", "1234", "fb123456789012", "123456789013", "123456789012 "] { #expect(SignInPage(.facebook, SignInWays(facebook: odd), Self.backs) == nil, "\(odd)") }
        for way in [Member.Through.apple, .email] { #expect(SignInPage(way, SignInWays(apple: true, google: Self.google, facebook: Self.facebook, email: true), Self.backs) == nil) }
    }
    @Test func itsWrittenTheWayBothSidesAgreed() throws {
        let asks = AccountFile.ways["asks"] as! [Any], answers = AccountFile.ways["answers"] as! [Any]; #expect(asks.count == 1 && answers.count > 3)
        for ask in asks { let bytes = PayFile.bytes(ask); #expect(try RunnerJSON.decoder.decode(RunnerAsk.self, from: bytes) == .ways && RunnerJSON.encoder.encode(RunnerAsk.ways) == bytes) }
        for said in answers { let bytes = PayFile.bytes(said); #expect(try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(SignInWays.self, from: bytes)) == bytes) }
        // What a newer server says on top of that doesn't take away what's known.
        #expect(try RunnerJSON.decoder.decode(SignInWays.self, from: Data(#"{"ways":{"apple":true,"somebody":"x"}}"#.utf8)) == SignInWays(apple: true)); #expect(throws: (any Error).self) { try RunnerJSON.decoder.decode(SignInWays.self, from: Data(#"{"error":"nobody"}"#.utf8)) }
    }

    // MARK: Google's and Facebook's pages

    #if canImport(CryptoKit)
    private func page(_ way: Member.Through = .google) throws -> SignInPage { try #require(SignInPage(way, SignInWays(google: Self.google, facebook: Self.facebook), Self.backs)) }
    private func says(_ url: URL) -> [String: String] { Dictionary(URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!.map { ($0.name, $0.value!) }) { "\($0), \($1)" } }
    /// `openid` and nothing else, so neither an address nor a name ever comes back. And only a print of the word that this device alone knows.
    @Test func theirPageIsAskedForANumberAndNothingElse() throws {
        // The word and its print are the example in RFC 7636.
        let word = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk", print = "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM", visit = try page().visit(nonce: "the print of a key", state: "a state", verifier: word)
        let both = ["response_type": "code", "scope": "openid", "state": "a state", "nonce": "the print of a key", "code_challenge": print, "code_challenge_method": "S256"]
        #expect(visit.page.absoluteString.hasPrefix("https://accounts.google.com/o/oauth2/v2/auth?") && visit.scheme == Self.backs.google); #expect(says(visit.page) == both.merging(["client_id": Self.google, "redirect_uri": "\(Self.backs.google!):/back", "prompt": "select_account"]) { $1 })
        let other = try page(.facebook).visit(nonce: "the print of a key", state: "a state", verifier: word); #expect(other.page.absoluteString.hasPrefix("https://www.facebook.com/v27.0/dialog/oauth?") && other.scheme == "fb123456789012"); #expect(says(other.page) == both.merging(["client_id": Self.facebook, "redirect_uri": "fb123456789012://authorize"]) { $1 })
        for one in [visit, other] { #expect(!one.page.absoluteString.contains(word), "the word itself only goes with the swap") }
        // Each visit has a state and a word of its own, and both are 32 bytes by chance.
        let many = try (0..<50).map { _ in try page().visit(nonce: "n") }; #expect(Set(many.map(\.state) + many.map(\.verifier)).count == 100 && many.allSatisfy { $0.state.count == 43 && $0.verifier.count == 43 })
    }
    @Test func onlyTheAnswerToThisVeryVisitCounts() throws {
        for way in [Member.Through.google, .facebook] {
            let visit = try page(way).visit(nonce: "n"), back = visit.answer("4/0Ab_c-d&e=f"), home = back.absoluteString.prefix { $0 != "?" }; #expect(try visit.code(in: back) == "4/0Ab_c-d&e=f"); #expect(try visit.code(in: visit.answer(nil)) == nil, "they said no there")
            for bad in [visit.answer("c", state: "another"), try page(way).visit(nonce: "n").answer("c"), URL(string: "\(home)?code=c")!, URL(string: "\(home)?state=\(visit.state)")!, URL(string: "\(home)?state=\(visit.state)&code=")!, URL(string: "\(home)?state=\(visit.state)&code=c&code=d")!, URL(string: "\(home)?state=\(visit.state)&state=\(visit.state)&code=c")!, URL(string: "\(home)?state=\(visit.state)&error=server_error")!, URL(string: "\(home)?state=\(visit.state)&error=server_error&code=c")!, URL(string: "\(home)?state=\(visit.state)&code=a%0Ab")!, URL(string: "\(home)?state=\(visit.state)&code=\(String(repeating: "c", count: 2049))")!, URL(string: "https://walk.example/?state=\(visit.state)&code=c")!] { #expect(throws: SignInPage.Visit.NotForThis.self, "\(bad.absoluteString.prefix(120))") { try visit.code(in: bad) } }
        }
    }
    /// The word goes to them alone, along with the code. There's no secret in it, because the app has none.
    @Test func theCodeIsSwappedWithTheWordOfThatVisit() throws {
        let one = try page().visit(nonce: "n"), swap = one.swap("4/0A&b=c"), form = says(URL(string: "x://y?" + String(decoding: try #require(swap.body), as: UTF8.self))!)
        #expect(swap.url.absoluteString == "https://oauth2.googleapis.com/token" && form == ["client_id": Self.google, "redirect_uri": "\(Self.backs.google!):/back", "code_verifier": one.verifier, "code": "4/0A&b=c", "grant_type": "authorization_code"])
        let two = try page(.facebook).visit(nonce: "n"), other = two.swap("c"); #expect(other.body == nil && other.url.absoluteString.hasPrefix("https://graph.facebook.com/v27.0/oauth/access_token?") && says(other.url) == ["client_id": Self.facebook, "redirect_uri": "fb123456789012://authorize", "code_verifier": two.verifier, "code": "c"])
        #expect(says(one.page)["code_challenge"] == Data(SHA256.hash(data: Data(one.verifier.utf8))).base64url)
        // Of all that comes back only the token that says who they are is read.
        #expect(SignInPage.token(in: Data(#"{"access_token":"more","id_token":"a.b.c","refresh_token":"even more"}"#.utf8)) == "a.b.c"); for none in [#"{"access_token":"more"}"#, #"{"id_token":"a.b"}"#, #"{"id_token":5}"#, "<html>", ""] { #expect(SignInPage.token(in: Data(none.utf8)) == nil, "\(none)") }
    }
    #endif
    @Test func theySignInThroughThemTheSameWay() async throws {
        for way in [Member.Through.google, .facebook] {
            let one = PretendKeeper(); #expect(await one.signIn(through: way) == nil && one.isIn && one.steps == ["how", way.rawValue, "keep", "in"]); let key = try #require(one.key); #expect(one.stall.comesThrough == way && one.kept == way.rawValue && one.server.people == [key: "\(way.rawValue)-sam"], "and not one that Apple knows")
            #expect(words.signedIn(since: at(9), through: way, now: at(9)) == "Signed in with \(way.name) since May 12.")
            // Apple has nothing to say about them, whoever its own account is.
            one.stillHolds = false; one.steps = []; await one.wake(); #expect(one.isIn && one.steps == []); one.kept = nil; await one.wake(); #expect(!one.isIn && one.stall.signedOut == .key, "but without what's in the keychain this is another device")
            let two = PretendKeeper(); two.server.ends = true; _ = await two.signIn(through: way); two.steps = []; #expect(await two.delete() == nil && two.steps == ["gone", "forget"] && two.server.over.isEmpty && two.stall.comesThrough == nil, "and Apple's sheet doesn't come up for them")
            // The other endings. A page that's closed is a changed mind.
            typealias Case = (AccountTrouble?, [String], (PretendKeeper) -> Void)
            for (trouble, steps, set) in [(nil, ["how", way.rawValue], { $0.closesSheet = true }), (.apple, ["how", way.rawValue], { $0.isAppleSilent = true }), (.offline, ["how"], { $0.isOnline = false }), (.refused, ["how", way.rawValue, "keep", "in", "forget"], { $0.verdict = .refused }), (.apple, ["how", way.rawValue, "keep", "in", "forget"], { $0.verdict = .unsure })] as [Case] { let it = PretendKeeper(); set(it); #expect(await it.signIn(through: way) == trouble && it.steps == steps && !it.isIn && it.kept == nil && it.stall.comesThrough == nil) }
            #expect(words.trouble(.apple, .join, through: way).contains("from \(way.name)") && words.trouble(.refused, .join, through: way).contains("What \(way.name) said") && words.couldNotSignIn(.apple, through: way).text.contains(way.name))
        }
    }

    // MARK: A code by email

    @Test func anAddressIsWrittenTheOneWayOurServerTakes() throws {
        let good = AccountFile.mails["good"] as! [[String]], bad = AccountFile.mails["bad"] as! [String]; #expect(good.count > 4 && bad.count > 20)
        for pair in good { #expect(MailAddress.written(pair[0]) == pair[1] && MailAddress.written(pair[1]) == pair[1], "\(pair)") }; for one in bad { #expect(MailAddress.written(one) == nil, "\(one.debugDescription)") }
        for (code, isOne) in [("012345", true), ("12345", false), ("1234567", false), ("12 345", false), ("12345\n", false), ("١٢٣٤٥٦", false), ("", false)] { #expect(MailAddress.isCode(code) == isOne, "\(code)") }
    }
    @Test func aCodeTakesThemIn() async throws {
        let one = PretendKeeper(), to = "sam@mail.example"; #expect(await one.sendCode(to: to) == nil && !one.isIn && one.steps == ["mail"] && one.kept == nil && one.stall.account == nil && one.stall.comesThrough == nil)
        #expect(await one.signIn(with: "000000", to: to) == .wrong && !one.isIn && one.kept == nil); one.steps = []; #expect(await one.signIn(with: PretendServer.code, to: to) == nil && one.isIn && one.steps == ["keep", "in"] && one.stall.comesThrough == .email && one.kept == "email"); let key = try #require(one.key); #expect(one.server.people == [key: "email \(to)"])
        #expect(words.signedIn(since: at(9), through: .email, now: at(9)) == "Signed in with email since May 12."); #expect(!String(decoding: try JSONEncoder().encode(one.stall), as: UTF8.self).contains("mail.example"), "nothing here keeps the address")
        // Whoever is in already isn't sent anything.
        one.steps = []; #expect(await one.sendCode(to: to) == nil && one.steps == []); #expect(await one.signIn(with: PretendServer.code, to: to) == nil && one.steps == [])
        // The answer got lost, though the code was right, so it's asked how it stands.
        let two = PretendKeeper(); _ = await two.sendCode(to: to); two.fates = [.answerIsLost]; two.steps = []; #expect(await two.signIn(with: PretendServer.code, to: to) == nil && two.isIn && two.steps == ["keep", "in", "how"])
    }
    @Test func everyEndingOfItHasASentence() async {
        typealias Case = (AccountTrouble, (PretendKeeper) -> Void)
        let sending: [Case] = [(.offline, { $0.isOnline = false }), (.helper, { $0.isThere = false }), (.post, { $0.verdict = .unsure }), (.often, { $0.verdict = .wait }), (.old, { $0.verdict = .closed }), (.device, { $0.pens = FakePens(isBroken: true) })]
        for (trouble, set) in sending { let one = PretendKeeper(); set(one); #expect(await one.sendCode(to: "sam@mail.example") == trouble && !one.isIn && one.kept == nil && one.server.people.isEmpty) }
        let typing: [Case] = [(.offline, { $0.isOnline = false }), (.helper, { $0.isThere = false }), (.wrong, { $0.verdict = .wrong }), (.over, { $0.verdict = .over }), (.full, { $0.verdict = .full }), (.old, { $0.verdict = .closed }), (.device, { $0.isLocked = true })]
        for (trouble, set) in typing { let one = PretendKeeper(); _ = await one.sendCode(to: "sam@mail.example"); set(one); #expect(await one.signIn(with: PretendServer.code, to: "sam@mail.example") == trouble && !one.isIn && one.server.people.isEmpty) }
        #expect(Set((sending + typing).map(\.0)).isSuperset(of: [.post, .often, .wrong, .over]))
        #expect(words.trouble(.over, .join) == "No code is good any more. Send another one." && words.addressStays.contains("31 days") && words.isOnItsWay(to: "sam@mail.example") == "A code is on its way to sam@mail.example. It's good for ten minutes, on this phone.")
    }

    // MARK: Which way it was

    /// Two ways are two accounts, and nothing joins them. So this device remembers which one it was, for as long as there's one.
    @Test func itRemembersWhichWayItWas() async throws {
        let one = PretendKeeper(); #expect(one.stall.comesThrough == nil); _ = await one.signIn(through: .google); #expect(await one.signOut() == nil && one.stall.comesThrough == .google); #expect(words.hasAccount(through: .google).text == "An account for you exists through Google.")
        let again = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(one.stall)); #expect(again.comesThrough == .google); _ = await one.signIn(through: .facebook); #expect(one.stall.comesThrough == .facebook && one.server.people.values.sorted() == ["facebook-sam"], "another account, and nobody joined the two")
        #expect(await one.delete() == nil && one.stall.comesThrough == nil, "there's none left to bring up"); one.stall.cameThrough(.email); one.stall.forgetEverything(); #expect(one.stall.comesThrough == nil)
        // Whoever signed in before there was more than one way came through Apple, and so says what their app saved.
        let old = PretendKeeper(); _ = await old.signIn(); old.stall.cameThrough(nil); #expect(old.isIn && old.stall.comesThrough == .apple); let saved = try JSONEncoder().encode(old.stall); #expect(try JSONDecoder().decode(Stall.self, from: saved).comesThrough == .apple); #expect(await old.signOut() == nil && old.stall.comesThrough == .apple)
        // A way that this app has never heard of is none, and nobody is signed out for it.
        #expect(await old.signIn() == nil); var odd = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(old.stall)) as? [String: Any]); odd["through"] = "somebody new"; let read = try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: odd)); #expect(read.signedIn != nil && read.comesThrough == .apple)
        // When it's over somewhere else, nobody knows whether there still is one.
        let gone = PretendKeeper(); _ = await gone.signIn(through: .google); gone.server.people = [:]; _ = await gone.look(); #expect(gone.stall.signedOut == .elsewhere && gone.stall.comesThrough == nil)
    }
    @Test func thePagesSayWhichWayItWas() {
        #expect(words.deletedAccount(atApple: true, through: .email).note == nil); #expect(words.deletedAccount(atApple: false, through: .google).note?.contains("Google Account") == true && words.deletedAccount(atApple: false, through: .facebook).note?.contains("Facebook's settings") == true)
        #expect(Set(Member.Through.allCases.map(words.knownBy)).count == 4); for way in Member.Through.allCases { #expect(words.knownBy(way).contains("made from") == (way != .apple)); Tongue.$pretend.withValue(.spanish) { #expect(!words.knownBy(way).contains("You're") && !words.deletedAccount(atApple: false, through: way).text.contains("Walks")) } }
        #expect(words.stored(friends: true, picks: true, mails: true).count == 6 && words.stored(friends: false, picks: false, mails: true).last == "An email address you sign in with: not stored on our server. Cloudflare delivers the email with the code, and its record of that goes after 31 days.")
    }
}
