import Foundation
import Testing
@testable import SweetWalkCore
#if canImport(CryptoKit)
import CryptoKit
#endif

/// The examples in `shared/runner.json`, which the helper is tested against too.
struct AccountFile {
    static var kept: [String: Any] { (try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "shared/runner.json"))) as! [String: Any])["account"] as! [String: Any] }
    static let asks = (kept["asks"] as! [Any]).map { try! RunnerJSON.decoder.decode(AccountAsk.self, from: PayFile.bytes($0)) }
    static let answers = (kept["answers"] as! [Any]).map { try! RunnerJSON.decoder.decode(AccountSays.self, from: PayFile.bytes($0)) }
    /// Which ways there are, and how an address is written.
    static var ways: [String: Any] { kept["ways"] as! [String: Any] }
    static var mails: [String: Any] { kept["mails"] as! [String: Any] }
}

/// Our server as it is to somebody's devices: which key is whose. It hears what it's told even if its answer gets lost.
@MainActor final class PretendServer {
    var people: [String: String] = [:]
    /// Whether it has a key of Apple's, what Apple says when it uses that, and whose sign-in is over there.
    var ends = false, isAppleWilling = true, over: [String] = []
    /// The code that went out for each key, and to whom.
    var codes: [String: (to: String, code: String)] = [:]
    static let code = "135790"
}

/// One device. Apple, Google, Facebook, our server and the keychain are stand-ins, and each of them can say no or nothing at all.
@MainActor class PretendKeeper: AccountKeeper {
    enum Fate: CaseIterable { case arrives, neverGetsThere, answerIsLost }
    struct Silence: Error {}
    var stall = Stall(now: at(9), secret: secret), now = at(9), pens: any Pens = FakePens()
    let server: PretendServer
    init(_ server: PretendServer = PretendServer()) { self.server = server }

    /// Everything that was asked, in order, by its name.
    var steps: [String] = []
    /// What becomes of the next asks. After that they arrive. And what our server says to somebody who wants in, if it isn't yes.
    var fates: [Fate] = [], verdict: AccountSays.State?, isClosed = false, spent = 0
    var isOnline = true, isThere = true, person = "sam", name: String?, closesSheet = false, isAppleSilent = false, heard: AccountSays?
    /// Whether they still sign in with Apple here. Nil when Apple doesn't say.
    var stillHolds: Bool? = true
    var kept: String?, isLocked = false

    func change<T>(_ by: (inout Stall) throws -> T) rethrows -> T { try by(&stall) }
    func tell(_ ask: AccountAsk) async -> AccountSays? {
        let want = ask.want!; steps.append(want.rawValue); let fate = fates.isEmpty ? .arrives : fates.removeFirst()
        guard isOnline, isThere, fate != .neverGetsThere else { return nil }
        let said: AccountSays.State? = switch want {
        case .join:
            // Only for the key that Apple was told about.
            if let verdict { verdict } else if ask.more.through == .email {
                if let sent = server.codes[ask.key], sent.to == ask.more.to, sent.code == ask.more.code { { server.codes[ask.key] = nil; server.people[ask.key] = "email \(sent.to)"; return nil }() } else { .wrong }
            } else if ask.token!.hasSuffix(ask.key) { { server.people[ask.key] = String(ask.token!.split(separator: ".")[1]); return nil }() } else { .refused }
        case .leave: { server.people[ask.key] = nil; return nil }()
        case .delete: { if let who = server.people[ask.key] { server.people = server.people.filter { $1 != who }; if let code = ask.code, server.ends, server.isAppleWilling, code.hasSuffix(who) { server.over.append(who) } }; return nil }()
        case .mail: { if let verdict { return verdict }; server.codes[ask.key] = (ask.more.to!, PretendServer.code); return .sent }()
        case .look: nil
        }
        if fate == .answerIsLost { return nil }; if let said { return AccountSays(said) }
        if let code = ask.code { heard = AccountSays(.out, ended: server.isAppleWilling && !code.isEmpty); return heard }
        guard let who = server.people[ask.key] else { return AccountSays(isClosed && want == .look ? .closed : .out) }
        return AccountSays(.isIn, devices: server.people.count { $1 == who }, cents: spent, ends: server.ends ? true : nil)
    }
    func hasSignal() async -> Bool { isOnline }
    func isHelperThere() async -> Bool { isOnline && isThere }
    func askApple(for pen: any Pen) async throws -> AppleSays? {
        steps.append("sheet"); if isAppleSilent || !isOnline { throw Silence() }; if closesSheet { return nil }
        return AppleSays(token: "made-up.\(person).\(pen.key.base64url)", number: person, name: name, code: "made-up.0.\(person)")
    }
    func askTheirPage(_ way: Member.Through, for pen: any Pen) async throws -> String? {
        steps.append(way.rawValue); if isAppleSilent || !isOnline { throw Silence() }; return closesSheet ? nil : "made-up.\(way.rawValue)-\(person).\(pen.key.base64url)"
    }
    func holds(_ number: String) async -> Bool? { steps.append("holds"); return number == person ? stillHolds : false }
    func number() throws -> String? { if isLocked { throw Silence() }; return kept }
    func keep(_ number: String?) throws { if isLocked { throw Silence() }; if number != kept { steps.append(number == nil ? "forget" : "keep") }; kept = number }

    var key: String? { stall.purse?.pen.flatMap { try? pens.pen(from: $0).key.base64url } }
    var isIn: Bool { stall.signedIn != nil }
    func signedIn() async -> PretendKeeper { #expect(await signIn() == nil && isIn); steps = []; return self }
}

@MainActor struct AccountTests {
    private let words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private func inSpanish<T>(_ check: () throws -> T) rethrows -> T { try Tongue.$pretend.withValue(.spanish, operation: check) }

    // MARK: What both sides agreed on

    @Test func everythingIsWrittenTheWayBothSidesAgreed() throws {
        let asks = AccountFile.kept["asks"] as! [Any], answers = AccountFile.kept["answers"] as! [Any]
        for ask in asks { let bytes = PayFile.bytes(ask); #expect(try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(RunnerAsk.self, from: bytes)) == bytes) }
        for said in answers { let bytes = PayFile.bytes(said); #expect(try RunnerJSON.encoder.encode(RunnerJSON.decoder.decode(AccountSays.self, from: bytes)) == bytes) }
        #expect(AccountFile.asks.map(\.want) == [.join, .look, .leave, .delete, .delete, .join, .join, .mail, .mail, .join] && Set(AccountFile.answers.map(\.state)) == Set(AccountSays.State.allCases), "there's an example of everything it can be")
        #expect(AccountFile.asks.map { $0.token != nil } == [true, false, false, false, false, true, true, false, false, false], "and only signing in takes a token"); #expect(AccountFile.asks.map { $0.code != nil } == [false, false, false, false, true, false, false, false, false, false], "and only deleting a code of Apple's")
        #expect(AccountFile.asks.map(\.more) == Array(repeating: .nothing, count: 5) + [.from(.google), .from(.facebook), .mail(to: "sam@mail.example", in: .english), .mail(to: "sam@mail.example", in: .spanish), .typed("012345", to: "sam@mail.example")] && AccountAsk.More.from(.apple) == .nothing, "Apple goes without saying")
        let refused = AccountFile.kept["refused"] as! [[String: Any]]; #expect(refused.count == 11)
        for bad in refused { #expect(throws: (any Error).self, "\(bad["why"]!)") { try RunnerJSON.decoder.decode(RunnerAsk.self, from: PayFile.bytes(bad["ask"]!)) } }
    }
    /// The text is the very one the examples have, so the helper can read whatever this signs.
    @Test func whatItSaysIsWrittenTheOneWayThereIs() throws {
        let when = try Date("2026-12-23T19:09:58Z", strategy: .iso8601), pen = try FakePens().new()
        for one in AccountFile.asks { let ask = try AccountAsk(#require(one.want), more: one.more, token: one.token, code: one.code, with: pen, now: when); #expect(ask.say == one.say && ask.token == one.token && ask.code == one.code && ask.isWhole && ask.key == pen.key.base64url) }
        for say in [#"{"at":"2026-12-23T19:09:58Z","me":"all","v":1}"#, #"{"at":"2026-12-23T19:09:58Z","me":"how","v":2}"#, #"{"me":"how","at":"2026-12-23T19:09:58Z","v":1}"#, #"{"at":"2026-12-23T19:09:58Z","me":"how","me":"gone","v":1}"#, #"{"at":"2026-12-23T19:09:58Z","me":"how","purse":"x","v":1}"#, "how", ""] {
            var ask = AccountFile.asks[1]; ask.say = say; #expect(ask.want == nil && !ask.isWhole, "\(say)")
        }
        // An address with something around it, a code that isn't one, a language nobody writes in, or a way that says more than it may.
        let (at, to) = (#"{"at":"2026-12-23T19:09:58Z","#, #""to":"sam@mail.example","v":1}"#)
        for say in [#""code":"01234","me":"in","through":"email","#, #""code":"0123456","me":"in","through":"email","#, #""code":"01234a","me":"in","through":"email","#, #""me":"in","through":"email","#, #""code":"012345","me":"in","#, #""code":"012345","lang":"en","me":"in","through":"email","#, #""code":"012345","me":"in","through":"google","#, #""me":"mail","#, #""lang":"fr","me":"mail","#, #""code":"012345","lang":"en","me":"mail","#, #""lang":"en","me":"mail","through":"email","#, #""me":"how","#, #""me":"out","#] { var ask = AccountFile.asks[1]; ask.say = at + say + to; #expect(!ask.isWhole, "\(ask.say)") }
        for (to, isOne) in [("sam@mail.example", true), ("Sam@Mail.example", false), (" sam@mail.example", false), ("sam@mail.example, x@mail.example", false), ("sam", false), ("", false)] { var ask = AccountFile.asks[1]; ask.say = #"{"at":"2026-12-23T19:09:58Z","lang":"en","me":"mail","to":"\#(to)","v":1}"#; #expect(ask.want == .mail && ask.isWhole == isOne, "\(ask.say)") }
        for (say, token) in [(#"{"at":"2026-12-23T19:09:58Z","me":"in","through":"apple","v":1}"#, AccountFile.asks[0].token), (#"{"at":"2026-12-23T19:09:58Z","me":"in","through":"email","v":1}"#, AccountFile.asks[0].token), (#"{"at":"2026-12-23T19:09:58Z","me":"in","through":"somebody","v":1}"#, AccountFile.asks[0].token)] { var ask = AccountFile.asks[0]; ask.say = say; ask.token = token; #expect(!ask.isWhole, "\(say)") }
        // Signing in without a token is nothing, and so is anything else with one.
        for ask in AccountFile.asks {
            var odd = ask; odd.token = ask.token == nil ? AccountFile.asks[0].token : nil; #expect(!odd.isWhole, "\(ask.say)")
            let bytes = try RunnerJSON.encoder.encode(RunnerAsk.me(odd)); #expect(throws: (any Error).self, "\(ask.say)") { try RunnerJSON.decoder.decode(RunnerAsk.self, from: bytes) }
        }
        // Nobody needs a code to get in, out or to look, and one is short and plain.
        for ask in AccountFile.asks where ask.want != .delete { var odd = ask; odd.code = "made-up.0.code"; #expect(!odd.isWhole, "\(ask.say)") }
        for (code, isOne) in [("c0a1.0.rrtv.x-Y_z", true), ("", false), ("a b", false), ("a\nb", false), ("a&token=b", false), (String(repeating: "c", count: 512), true), (String(repeating: "c", count: 513), false)] { #expect(AccountAsk.isCode(code) == isOne, "\(code.prefix(20))") }
        // Something of Apple's is three pieces and never longer than what our server reads.
        for (token, isOne) in [("a.b.c", true), ("a.b", false), ("a.b.c.d", false), ("a..c", false), ("a.b.c ", false), ("a.b.é", false), ("a.b." + String(repeating: "c", count: 4092), true), ("a.b." + String(repeating: "c", count: 4093), false)] { #expect(AccountAsk.isToken(token) == isOne, "\(token.prefix(20))") }
    }
    @Test func nobodyCanTakeOneForTheOther() throws {
        for ask in AccountFile.asks { var yes = YesFile.kept.good[0]; yes.say = ask.say; #expect(yes.deal == nil) }
        for yes in YesFile.kept.good { var ask = AccountFile.asks[1]; ask.say = yes.say; #expect(ask.want == nil) }
    }
    #if canImport(CryptoKit)
    private struct Only: Pen { var key: Data, saved = Data(); func sign(_ text: Data) throws -> Data { Data() } }
    private func bytes(_ text: String) throws -> Data { let plain = text.replacing("-", with: "+").replacing("_", with: "/"); return try #require(Data(base64Encoded: plain + String(repeating: "=", count: (4 - plain.count % 4) % 4))) }
    /// What Apple gets to put in its token is made of the key, for this alone. Our server makes the same out of the key that signed the ask.
    @Test func applesTokenIsForThisKeyAlone() throws {
        let key = try bytes(AccountFile.asks[0].key); var other = key; other[64] ^= 1
        #expect(AccountFile.kept["purpose"] as? String == AccountAsk.purpose && Only(key: key).nonce == AccountFile.kept["nonce"] as? String)
        #expect(Only(key: other).nonce != Only(key: key).nonce && Only(key: key).nonce != Data(SHA256.hash(data: key)).base64url && Only(key: key).number == YesFile.kept.purse)
    }
    @Test func theExamplesAreSignedWithTheirKey() throws {
        for ask in AccountFile.asks { let key = try P256.Signing.PublicKey(x963Representation: bytes(ask.key)), sig = try P256.Signing.ECDSASignature(rawRepresentation: bytes(ask.sig)); #expect(key.isValidSignature(sig, for: Data(ask.say.utf8)) && !key.isValidSignature(sig, for: Data((ask.say + " ").utf8))) }
    }
    #endif

    // MARK: Signing in

    @Test func ourServerIsAskedFirstThenAppleAndThenTheyreIn() async throws {
        let one = PretendKeeper(); one.name = "Sam"; #expect(one.stall.purse == nil && one.stall.signedIn == nil)
        #expect(await one.signIn() == nil); #expect(one.steps == ["how", "sheet", "keep", "in"] && one.stall.signedIn == at(9) && one.kept == "sam" && one.stall.signedOut == nil)
        #expect(one.server.people == [try #require(one.key): "sam"], "with the key that the next yes is signed with"); #expect(one.stall.firstName == "Sam")
        // The next yes is signed with that very key, however long it takes until then.
        let purse = one.stall.purse?.number, later = try one.stall.pen(from: FakePens(), now: at(9, 0, day: 30)).number; #expect(later == purse)
        // Somebody who's in already isn't asked again.
        one.steps = []; #expect(await one.signIn() == nil && one.steps == [])
    }
    /// Somebody who has ordered before signs in with the key they have, so what they've spent comes along.
    @Test func whoeverHasOrderedKeepsTheirPurse() async throws {
        let one = PretendKeeper(); one.stall.purse = nil; let pen = try one.stall.pen(from: FakePens(), now: at(8)); one.now = at(9)
        #expect(await one.signIn() == nil && one.stall.purse?.number == pen.number && one.server.people == [pen.key.base64url: "sam"])
    }
    @Test func whoeverClosesTheSheetHasChangedTheirMind() async {
        let one = PretendKeeper(); one.closesSheet = true; #expect(await one.signIn() == nil && one.steps == ["how", "sheet"])
        #expect(!one.isIn && one.stall.account == nil && one.stall.signedOut == nil && one.kept == nil && one.server.people.isEmpty && one.stall.dueAboutAccount(now: at(9, day: 20)) == nil)
    }
    @Test func everyOtherEndingHasASentence() async {
        // What can only happen with a code is in WaysInTests.
        let byEmail: Set<AccountTrouble> = [.post, .often, .wrong, .over]
        typealias Case = (String, AccountTrouble, [String], (PretendKeeper) -> Void)
        let all: [Case] = [
            ("no signal", .offline, ["how"], { $0.isOnline = false }), ("nobody answers", .helper, ["how"], { $0.isThere = false }),
            ("an older helper", .old, ["how"], { $0.fates = [.neverGetsThere] }), ("nobody can sign in there", .old, ["how"], { $0.isClosed = true }),
            ("nothing from Apple", .apple, ["how", "sheet"], { $0.isAppleSilent = true }), ("a keychain that's shut", .device, ["how", "sheet"], { $0.isLocked = true }),
            ("not the right token", .refused, ["how", "sheet", "keep", "in", "forget"], { $0.verdict = .refused }), ("our server can't ask Apple", .apple, ["how", "sheet", "keep", "in", "forget"], { $0.verdict = .unsure }),
            ("no room for more today", .full, ["how", "sheet", "keep", "in", "forget"], { $0.verdict = .full }), ("closed since then", .old, ["how", "sheet", "keep", "in", "forget"], { $0.verdict = .closed }),
            ("no answer in the end", .helper, ["how", "sheet", "keep", "in", "how", "forget"], { $0.fates = [.arrives, .neverGetsThere] }), ("a key that can't sign", .device, [], { $0.pens = FakePens(isBroken: true) }),
        ]
        for (name, trouble, steps, set) in all {
            let one = PretendKeeper(); set(one); #expect(await one.signIn() == trouble, "\(name)"); #expect(one.steps == steps, "\(name)")
            #expect(!one.isIn && one.kept == nil && one.server.people.isEmpty && one.stall.signedOut == nil, "\(name): nothing is left of it")
            // And the next time it works.
            let next = PretendKeeper(one.server); next.stall = one.stall; #expect(await next.signIn() == nil && next.isIn, "\(name)")
        }
        #expect(Set(all.map(\.1)) == Set(AccountTrouble.allCases).subtracting(byEmail))
    }
    /// The answer got lost, though our server has taken them in. So it's asked how it stands. If nobody says that either, they aren't in here, and then they mustn't be in there.
    @Test func aLostAnswerIsAskedForOnce() async throws {
        let one = PretendKeeper(); one.fates = [.arrives, .answerIsLost]; #expect(await one.signIn() == nil && one.isIn && one.steps == ["how", "sheet", "keep", "in", "how"])
        let two = PretendKeeper(); two.fates = [.arrives, .answerIsLost, .neverGetsThere]; #expect(await two.signIn() == .helper && !two.isIn && two.kept == nil && two.server.people.count == 1)
        #expect(two.stall.signedOut == nil && two.stall.dueAboutAccount(now: at(9)) == .leave); two.steps = []; two.fates = [.neverGetsThere]; await two.wake(); #expect(two.server.people.count == 1 && two.stall.account != nil, "it's said again until somebody hears it")
        // The key is kept for as long as that takes.
        two.now = at(9, 0, day: 30); two.stall.wake(now: two.now, calendar: cal); await two.wake(); #expect(two.server.people.isEmpty && two.stall.account == nil && two.steps == ["out", "out"])
        // Or they try once more, and then they're in.
        let three = PretendKeeper(); three.fates = [.arrives, .answerIsLost, .neverGetsThere]; _ = await three.signIn(); #expect(await three.signIn() == nil && three.isIn && three.server.people.count == 1 && three.stall.dueAboutAccount(now: at(9)) == nil)
        // Or they close the sheet this time. They still aren't in here, so our server hears that.
        let four = PretendKeeper(); four.fates = [.arrives, .answerIsLost, .neverGetsThere]; _ = await four.signIn(); four.closesSheet = true; #expect(await four.signIn() == nil && !four.isIn); await four.wake(); #expect(four.server.people.isEmpty && four.stall.account == nil)
    }
    /// If the key goes while Apple's sheet is up, what Apple says is for a key that's gone.
    @Test func anAnswerIsOnlyAboutTheKeyThatAsked() async {
        final class Slow: PretendKeeper { override func askApple(for pen: any Pen) async throws -> AppleSays? { let said = try await super.askApple(for: pen); stall.losesKey(); _ = try stall.pen(from: pens, now: now); return said } }
        let one = Slow(); #expect(await one.signIn() == .refused && !one.isIn && one.server.people.isEmpty && one.kept == nil)
        // And if it goes while our server's answer is on its way, that answer isn't about the new one.
        final class Late: PretendKeeper {
            var late: AccountAsk.Want?
            override func tell(_ ask: AccountAsk) async -> AccountSays? { let said = await super.tell(ask); if ask.want == late { late = nil; stall.losesKey(); _ = try? stall.pen(from: pens, now: now) }; return said }
        }
        let two = Late(); two.late = .join; #expect(await two.signIn() == .helper && !two.isIn && two.kept == nil)
        let three = Late(); _ = await three.signedIn(); three.late = .look; #expect(await three.look() == nil && !three.isIn && three.stall.signedOut == .key, "the page still says why")
    }

    // MARK: Signing out and deleting

    @Test func signingOutIsForThisDevice() async throws {
        let one = await PretendKeeper().signedIn(), two = await PretendKeeper(one.server).signedIn(); #expect(one.server.people.count == 2); let purse = one.stall.purse?.number
        #expect(await one.signOut() == nil && one.steps == ["out", "forget"] && !one.isIn && one.stall.account == nil && one.stall.signedOut == nil && one.kept == nil && two.isIn && one.server.people.count == 1)
        #expect(one.stall.purse?.number == purse, "and what it has spent still counts for it"); #expect(await two.look() == AccountSays(.isIn, devices: 1, cents: 0))
        // Eight days after its last order it gets another, like everybody else.
        one.stall.wake(now: at(8, day: 20), calendar: cal); #expect(one.stall.purse?.number == purse); one.stall.wake(now: at(10, day: 20), calendar: cal); #expect(one.stall.purse == nil)
    }
    /// Until our server says so, it isn't over. That holds for both.
    @Test func withoutAnAnswerTheyreStillIn() async {
        for deed in [AccountAsk.Want.leave, .delete] {
            // Before anything is deleted, our server is asked how it stands.
            let first: [PretendKeeper.Fate] = deed == .delete ? [.arrives] : [], before = deed == .delete ? ["how"] : []
            func does(_ it: PretendKeeper) async -> AccountTrouble? { deed == .leave ? await it.signOut() : await it.delete() }
            let one = await PretendKeeper().signedIn(); one.isOnline = false; #expect(await does(one) == .offline && one.isIn && one.kept != nil); one.isOnline = true; one.isThere = false; #expect(await does(one) == .helper && one.isIn)
            one.isThere = true; one.steps = []; one.fates = first + [.neverGetsThere]; #expect(await does(one) == .helper && one.isIn && one.steps == before + [deed.rawValue, "how"])
            one.steps = []; one.fates = first + [.answerIsLost]; #expect(await does(one) == nil && !one.isIn && one.stall.signedOut == nil && one.stall.account == nil && one.steps == before + [deed.rawValue, "how", "forget"], "the answer got lost, and it's over all the same")
            // A key that can't sign any more is as good as none.
            let two = await PretendKeeper().signedIn(); two.pens = FakePens(isBroken: true); #expect(await does(two) == .device && !two.isIn && two.stall.signedOut == .key && two.kept == nil)
        }
    }
    @Test func deletingIsForAllOfThem() async {
        let one = await PretendKeeper().signedIn(), two = await PretendKeeper(one.server).signedIn(), other = PretendKeeper(one.server); other.person = "priya"; _ = await other.signedIn(); let crate = one.stall.crate, friends = one.stall.wants
        #expect(await one.delete() == nil && !one.isIn && one.kept == nil && one.stall.account == nil && one.stall.crate == crate && one.stall.wants == friends && one.server.people.count == 1 && other.isIn)
        // The other one doesn't know yet. It finds out when somebody looks, or the next day by itself.
        #expect(two.isIn); await two.wake(); #expect(two.isIn && two.steps == ["holds"], "not more than once a day"); two.now = at(9, day: 13); await two.wake(); #expect(!two.isIn && two.stall.signedOut == .elsewhere && two.kept == nil && two.steps == ["holds", "holds", "how", "forget"])
        #expect(two.stall.dueAboutAccount(now: at(9, day: 20)) == nil); two.hasReadWhy(); #expect(two.stall.signedOut == nil && two.stall.account == nil)
        let three = await PretendKeeper().signedIn(); three.server.people = [:]; #expect(await three.look()?.state == .out && three.stall.signedOut == .elsewhere)
    }
    /// Our server can end it at Apple with a code that Apple gives nobody but them. So it's asked first, then Apple is, and then it's over at both.
    @Test func whereOurServerCanItEndsAtAppleToo() async {
        let one = PretendKeeper(); one.server.ends = true; _ = await one.signedIn(); #expect(await one.delete() == nil && !one.isIn && one.steps == ["how", "sheet", "gone", "forget"] && one.server.over == ["sam"] && one.heard?.ended == true)
        // Whoever closes the sheet, or gets no answer from Apple, has deleted nothing yet. Without Apple it still goes.
        let two = PretendKeeper(); two.server.ends = true; _ = await two.signedIn(); two.closesSheet = true; #expect(await two.delete() == .apple && two.isIn && two.kept != nil && two.server.people.count == 1 && two.steps == ["how", "sheet"])
        two.closesSheet = false; two.isAppleSilent = true; #expect(await two.delete() == .apple && two.isIn && two.server.people.count == 1); two.steps = []; #expect(await two.delete(atApple: false) == nil && !two.isIn && two.steps == ["gone", "forget"] && two.server.people.isEmpty && two.server.over.isEmpty)
        // One that can't asks nobody for a face or a password, and neither does one that says they're out already.
        let three = await PretendKeeper().signedIn(); #expect(await three.delete() == nil && !three.isIn && three.steps == ["how", "gone", "forget"] && three.heard == nil)
        let four = PretendKeeper(); four.server.ends = true; _ = await four.signedIn(); four.server.people = [:]; #expect(await four.delete() == nil && !four.isIn && four.steps == ["how", "gone", "forget"])
        // When Apple said no to our server, it's gone here all the same.
        let five = PretendKeeper(); five.server.ends = true; five.server.isAppleWilling = false; _ = await five.signedIn(); #expect(await five.delete() == nil && !five.isIn && five.server.people.isEmpty && five.heard?.ended == false)
    }
    /// What's left to do is said where something is, and nowhere else.
    @Test func theLastWordSaysWhatsLeft() {
        let way = "in Settings, tap your name, then Sign in with Apple, then Sweet Walk"
        #expect(words.deletedAccount(atApple: false).note?.contains(way) == true && words.deletedAccount(atApple: true).note == "It's over at Apple too, so nothing is left to do."); let asked = words.deletingAccount(atApple: false, friends: true); #expect(asked.note == nil && words.deletingAccount(atApple: true, friends: true).note == "Apple asks first if it's you. That way it ends there too.")
        // What goes and what stays, before the yes to it. Where nobody keeps friends, nothing says that they do.
        #expect(asked.goes.count == 2 && asked.stays == ["Your streak, places and labels", "Your friends"] && words.deletingAccount(atApple: false, friends: false).stays == ["Your streak, places and labels"])
    }

    // MARK: While they're signed in

    @Test func whoeverStopsItAtAppleIsSignedOut() async {
        for another in [true, false] {
            let one = await PretendKeeper().signedIn(); one.name = "Sam"; one.stall.isCalled("Sam"); if another { one.person = "priya" } else { one.stillHolds = false }
            await one.wake(); #expect(!one.isIn && one.stall.signedOut == .apple && one.server.people.isEmpty && one.kept == nil && one.stall.firstName == nil && one.steps == ["holds", "forget", "out"])
            #expect(one.stall.dueAboutAccount(now: at(9)) == nil && one.stall.signedOut == .apple, "our server knows, and they still find out why"); one.hasReadWhy(); #expect(one.stall.account == nil)
        }
        // Here it's over at once. Our server hears it when it listens, however long that takes.
        let two = await PretendKeeper().signedIn(); two.stillHolds = false; two.isThere = false; await two.askWhetherItHolds(); #expect(!two.isIn && two.stall.signedOut == .apple && two.server.people.count == 1)
        two.hasReadWhy(); #expect(two.stall.signedOut == nil && two.stall.dueAboutAccount(now: at(9)) == .leave); two.now = at(9, 0, day: 30); two.stall.wake(now: two.now, calendar: cal); await two.wake(); #expect(two.server.people.count == 1); two.isThere = true; await two.wake(); #expect(two.server.people.isEmpty && two.stall.account == nil)
    }
    @Test func whenAppleDoesntSayNothingChanges() async {
        let one = await PretendKeeper().signedIn(); one.stillHolds = nil; await one.wake(); #expect(one.isIn && one.steps == ["holds"]); one.steps = []; one.isLocked = true; one.stillHolds = false; await one.wake(); #expect(one.isIn && one.steps == [], "nor when the keychain is still shut")
    }
    /// Everything but the keychain got here from another device.
    @Test func withoutItsNumberThisIsAnotherDevice() async {
        let one = await PretendKeeper().signedIn(); one.kept = nil; await one.wake(); #expect(!one.isIn && one.stall.signedOut == .key && one.stall.purse == nil && one.steps == []); one.hasReadWhy(); #expect(one.stall.account == nil && one.stall.signedOut == nil)
    }
    @Test func onceADayItAsksHowItStands() async {
        let one = await PretendKeeper().signedIn(); one.now = at(8, 59, day: 13); await one.wake(); #expect(one.steps == ["holds"]); one.now = at(9, day: 13); one.isThere = false; await one.wake(); #expect(one.steps == ["holds", "holds", "how"] && one.isIn)
        one.isThere = true; await one.wake(); await one.wake(); #expect(one.steps == ["holds", "holds", "how", "holds", "how", "holds"] && one.isIn && one.stall.signedIn == at(9), "and since when stays the same")
        // The clock was set back.
        one.steps = []; one.now = at(9, day: 2); await one.wake(); #expect(one.steps == ["holds", "how"])
    }
    /// Nobody who hasn't signed in has anything to do with any of this.
    @Test func withoutAnAccountNobodyIsAskedAnything() async {
        let one = PretendKeeper(); one.stall = offered(); one.stall.purse = Purse(asked: at(9)); let was = one.stall; await one.wake(); #expect(one.steps == [] && one.stall == was); #expect(await one.look() == nil && one.steps == []); one.hasReadWhy(); #expect(one.stall == was)
        one.kept = "left from before the app was deleted"; await one.wake(); #expect(one.kept == nil && one.steps == ["forget"])
    }

    // MARK: The key

    @Test func theKeyStaysForAsLongAsTheyreIn() async throws {
        let one = await PretendKeeper().signedIn(), purse = one.stall.purse?.number; for month in [6, 8, 11] { one.now = at(9, month: month); one.stall.wake(now: one.now, calendar: cal); await one.wake(); let next = try one.stall.pen(from: one.pens, now: one.now).number; #expect(one.isIn && one.stall.purse?.number == purse && next == purse) }
        var plain = Stall(now: at(9), secret: secret); let old = try plain.pen(from: FakePens(), now: at(9)).number; #expect(try plain.pen(from: FakePens(), now: at(9, 0, day: 21)).number != old, "and everybody else gets another after eight days")
    }
    /// A yes that can't be signed gets another key the next time, and our server has never heard of that one.
    @Test func whoeverLosesTheirKeyIsSignedOut() async throws {
        let one = await PretendKeeper().signedIn(), account = one.stall.account, purse = one.stall.purse; one.stall = offered(site: "https://luckyfold.example/"); one.stall.sendRunner(); OrderTests.tell(&one.stall); one.stall.yes(now: at(9), calendar: cal); one.stall.account = account; one.stall.purse = purse; #expect(one.isIn)
        one.stall.haveItReady(try #require(one.stall.deal), pens: FakePens(isBroken: true), now: at(9)); #expect(!one.isIn && one.stall.signedOut == .key)
        // They can sign in again, with the new one.
        #expect(await one.signIn() == nil && one.isIn && one.stall.signedOut == nil && one.stall.account?.purse != account?.purse)
    }
    /// "Erase everything it learned" is about what it learned. Whoever is signed in stays so, or a new key would give this device another week.
    @Test func erasingKeepsWhoeverIsSignedIn() async throws {
        let one = await PretendKeeper().signedIn(), purse = one.stall.purse; one.stall.isCalled("Sam"); one.stall.forgetEverything(); #expect(one.isIn && one.stall.purse == purse && one.stall.firstName == nil)
        #expect(await one.signOut() == nil); one.stall.forgetEverything(); #expect(one.stall.purse == nil && one.stall.account == nil)
        // What our server still has to hear survives that, too.
        let two = await PretendKeeper().signedIn(); two.stall.stopsAtApple(); two.stall.forgetEverything(); #expect(two.stall.dueAboutAccount(now: at(9)) == .leave); await two.wake(); #expect(two.server.people.isEmpty)
    }

    /// Two devices, three people, and everything that can happen to them in any order, with asks and answers getting lost on the way. The seed is in the message, so a story that goes wrong can be told again.
    @Test func whateverHappensBothSidesAgreeInTheEnd() async throws {
        var seen: [String: Int] = [:], came: [Member.Through: Int] = [:]
        for story in 0..<500 {
            var r = SplitMix(UInt64(story)); let server = PretendServer(), both = [PretendKeeper(server), PretendKeeper(server)]; server.ends = story % 3 == 0; var told: [String] = []
            // Every other one is about two devices that are the same person's already.
            if story % 2 == 1 { for one in both { _ = await one.signedIn() } }
            for _ in 0..<20 {
                let one = both.randomElement(using: &r)!, what = ["in", "in", "in", "in", "google", "email", "email", "out", "gone", "wake", "look", "look", "days", "days", "stops", "erases", "breaks", "reads"].randomElement(using: &r)!; told.append("\(one === both[0] ? 1 : 2) \(what)")
                one.fates = (0..<3).map { _ in Int.random(in: 0..<3, using: &r) == 0 ? PretendKeeper.Fate.allCases.randomElement(using: &r)! : .arrives }; one.isOnline = Int.random(in: 0..<8, using: &r) != 0; one.isThere = Int.random(in: 0..<8, using: &r) != 0; one.stillHolds = true; one.closesSheet = Int.random(in: 0..<6, using: &r) == 0
                switch what {
                case "in": if !one.isIn { one.person = ["sam", "sam", "priya", "maya"].randomElement(using: &r)! }; _ = await one.signIn()
                case "google": if !one.isIn { one.person = ["sam", "priya"].randomElement(using: &r)! }; _ = await one.signIn(through: .google)
                case "email": let to = ["sam@mail.example", "priya@mail.example"].randomElement(using: &r)!; if await one.sendCode(to: to) == nil { _ = await one.signIn(with: Int.random(in: 0..<4, using: &r) == 0 ? "000000" : PretendServer.code, to: to) }
                case "out": _ = await one.signOut()
                case "gone": _ = await one.delete(atApple: Bool.random(using: &r))
                case "look": _ = await one.look()
                case "stops": one.stillHolds = false; await one.askWhetherItHolds()
                case "days": one.now += Double.random(in: 0..<12, using: &r) * 86400; one.stall.wake(now: one.now, calendar: cal); await one.wake()
                case "erases": one.stall.forgetEverything()
                case "breaks": one.stall.losesKey()
                case "reads": one.hasReadWhy()
                default: await one.wake()
                }
                #expect(!one.isIn || one.kept == (one.stall.comesThrough == .apple ? one.person : one.stall.comesThrough?.rawValue) && one.stall.purse != nil, "story \(story): \(told)")
                if one.isIn { came[one.stall.comesThrough!, default: 0] += 1 }
                seen[one.isIn ? "in" : one.stall.signedOut.map { "\($0)" } ?? (one.stall.account == nil ? "out" : "untold"), default: 0] += 1
            }
            // The line is good again, and a day goes by.
            for one in both { one.fates = []; one.isOnline = true; one.isThere = true; one.stillHolds = true; for _ in 0..<2 { one.now += 86400; one.stall.wake(now: one.now, calendar: cal); await one.wake() } }
            for one in both { #expect((one.key.flatMap { server.people[$0] } != nil) == one.isIn, "story \(story): \(told)"); #expect((one.kept != nil) == one.isIn, "story \(story): \(told)") }
        }
        for state in ["in", "out", "untold", "key", "apple", "elsewhere"] { #expect(seen[state, default: 0] > 20, "enough of each came up: \(seen)") }
        for way in [Member.Through.apple, .google, .email] { #expect(came[way, default: 0] > 200, "enough of each came up: \(came)") }
    }

    // MARK: In words

    @Test func thePageSaysHowItStands() {
        func said(_ cents: Int, _ devices: Int, of week: Int = 4000) -> (amounts: String, meaning: String)? { words.spent(AccountSays(.isIn, devices: devices, cents: cents), of: week) }
        #expect(said(1900, 2)?.amounts == "$19 of $40" && said(1950, 2)?.amounts == "$19.50 of $40" && said(0, 1, of: 1500)?.amounts == "$0 of $15" && said(4000, 2)?.amounts == "$40 of $40")
        #expect(said(1900, 2)?.meaning == "That's what your helper has ordered for you in the last seven days, on your 2 devices together. It asks you before every order."); #expect(said(1900, 1)?.meaning == "That's what your helper has ordered for you in the last seven days. You're signed in on one device, this one. It asks you before every order.")
        // Each device has its own limit, and whoever brought more along than this one lets through reads why nothing is ordered here.
        #expect(said(2600, 2, of: 1500)?.amounts == "$26"); #expect(said(2600, 2, of: 1500)?.meaning == "That's what your helper has ordered for you in the last seven days, on your 2 devices together. Here you've set $15, so it won't order anything on this phone for now.")
        for none in [AccountSays(.out), .init(.unsure), .init(.isIn), .init(.isIn, devices: 0, cents: 5), .init(.isIn, devices: 2)] { #expect(words.spent(none, of: 4000) == nil) }
        inSpanish { let words = Words(calendar: cal, locale: Locale(identifier: "es_US")); #expect(words.spent(AccountSays(.isIn, devices: 2, cents: 1950), of: 4000)?.meaning == "Es lo que tu ayudante ha pedido para ti en los últimos siete días, en tus 2 dispositivos juntos. Te pregunta antes de cada pedido.") }
    }
    @Test func theWayThereSaysHowItStandsToo() async {
        let one = PretendKeeper(); #expect(words.account(one.stall, now: at(9)) == "One limit a week for all your devices, if you like" && words.whoseWeek(one.stall) == "This is for this phone alone. Sign in, and it's for all your devices together.")
        _ = await one.signedIn(); #expect(words.account(one.stall, now: at(9)) == "Signed in since May 12" && words.whoseWeek(one.stall) == "This is for all your devices together.")
        #expect(words.signedIn(since: at(9), now: at(9)) == "Signed in with Apple since May 12."); #expect(words.signedIn(since: at(9), now: at(9) + 300 * 86400) == "Signed in with Apple since May 12, 2026.", "the year once it's another one")
        one.stillHolds = false; await one.wake(); #expect(words.account(one.stall, now: at(9)) == "You're signed out here")
    }
    /// One sentence for each, and none of them says that something happened when nobody knows.
    @Test func everyEndingSaysWhatToDo() {
        let pad = Words(calendar: cal, locale: Locale(identifier: "en_US"), isPad: true), joins = AccountTrouble.allCases.map { words.trouble($0, .join) }; #expect(Set(joins).count == AccountTrouble.allCases.count)
        // These four are about the code, and say so on the board where it's typed. There it's plain that nobody is in yet.
        let byEmail: [AccountTrouble] = [.post, .often, .wrong, .over]
        for trouble in AccountTrouble.allCases {
            let said = words.trouble(trouble, .join); #expect(said.contains("not signed in yet") == (trouble != .full && trouble != .old && !byEmail.contains(trouble)), "\(said)"); #expect(said.lowercased().contains("try again") || said.contains("Try once more") || [.old, .wrong, .over].contains(trouble), "\(said)")
            for want in [AccountAsk.Want.leave, .delete] { let said = words.trouble(trouble, want); #expect(said.contains(trouble == .device ? "You can sign in again" : "still signed in here. Try again"), "\(said)") }
            #expect(words.trouble(trouble, .mail) == said); inSpanish { #expect(words.trouble(trouble, .join) != said) }
        }
        #expect(AccountTrouble.allCases.filter { !$0.isWorthAnotherTry } == [.full, .old, .often]); #expect(Set(Account.Over.allCases.map(words.signedOut)).count == 3); for why in Account.Over.allCases { #expect(words.signedOut(why).contains("signed out here")) }
        #expect(pad.trouble(.refused, .join).contains("this iPad") && pad.signedOut(.key).hasPrefix("This iPad") && words.signedOut(.key).hasPrefix("This phone"))
    }
    /// The friends' page has room for sixteen characters, so somebody with several first names is called by as many as fit.
    @Test func whatAppleCallsThemFitsOnTheFriendsPage() async throws {
        for (name, called) in [("Sam", "Sam"), ("  Sam ", "Sam"), ("Mary Anne", "Mary Anne"), ("Mary Anne Elizabeth", "Mary Anne"), ("Maximiliana Alexandra", "Maximiliana"), ("Wolfeschlegelsteinhausen", "Wolfeschlegelste"), ("Zoë", "Zoë"), ("", nil), ("  ", nil), ("123", nil), ("\u{202E}Sam", "Sam")] as [(String, String?)] {
            #expect(Me.called(name) == called, "\(name)"); if let called { #expect(Me(called, picture: 0)?.name == called) }
            let one = PretendKeeper(); one.name = name; #expect(await one.signIn() == nil && one.stall.firstName == called)
        }
        // Apple says it once. If the rest didn't work, it's still there the next time.
        let one = PretendKeeper(); one.name = "Sam"; one.verdict = .unsure; #expect(await one.signIn() == .apple && one.stall.firstName == "Sam"); one.name = nil; one.verdict = nil; #expect(await one.signIn() == nil && one.stall.firstName == "Sam")
        #expect(await one.signOut() == nil && one.stall.firstName == nil)
        #expect(!String(decoding: try JSONEncoder().encode(AccountAsk(.join, token: "a.b.c", with: FakePens().new(), now: at(9))), as: UTF8.self).contains("Sam"))
    }
}
