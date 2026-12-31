import Foundation
import Testing
@testable import SweetWalkCore
#if canImport(CryptoKit)
import CryptoKit
#endif

/// The examples in `shared/yes.json`, which the helper is tested against too.
struct YesFile: Decodable {
    struct Bad: Decodable { var why: String, yes: Yes }
    var key: String, purse, trip: UUID, shop: String, now: Date, lasts, early: Double, good: [Yes], refused: [Bad]
    static let kept = try! RunnerJSON.decoder.decode(YesFile.self, from: Data(contentsOf: repo.appending(path: "shared/yes.json")))
}

struct YesTests {
    private let file = YesFile.kept, words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    private func fields(_ yes: Yes) throws -> [String: Any] { try #require(JSONSerialization.jsonObject(with: Data(yes.say.utf8)) as? [String: Any]) }

    /// Ours says the same things in the same way as the examples, character for character.
    @Test func aYesIsWrittenTheOneWayThereIs() throws {
        #expect(file.good.count == 5)
        for yes in file.good {
            let deal = try #require(yes.deal), said = try fields(yes), at = try Date(said["at"] as? String ?? "", strategy: .iso8601), id = try #require(UUID(uuidString: said["yes"] as? String ?? ""))
            #expect(try Yes.text(deal, under: yes.under, now: at, id: id) == yes.say); #expect(deal.trip == file.trip && deal.shop == file.shop)
        }
        #expect(file.good.map { $0.deal?.what } == [.order(["dumplings"], cents: 950), .book("a table", starts: file.now + 95 * 60, party: 2), .order(["dumplings", "jasmine tea"], cents: 1300), .order(["dumplings"], cents: 750), .order(["dumplings"], cents: 950)])
        #expect(file.good.map { $0.deal?.told } == [nil, nil, nil, 5750, nil], "and only one of them had to be told what their week comes to")
        #expect(file.good.map { $0.under != nil } == [false, false, false, false, true], "and one of them says itself that nobody tapped for it")
        #expect(file.good.map { $0.deal?.cents } == [950, 0, 1300, 750, 950] && file.good.map { $0.deal?.items } == [["dumplings"], [], ["dumplings", "jasmine tea"], ["dumplings"], ["dumplings"]])
        let odd = Deal(trip: file.trip, shop: file.shop, what: .order(["pi\u{F1}a 1/2 \"cold\"", "\u{1F95F}"], cents: 5))
        #expect(try Yes.text(odd, now: file.now, id: file.trip).contains(#""items":["piña 1/2 \"cold\"","🥟"]"#), "as it's typed, and a slash is a slash")
    }
    /// Read once, it says one thing. Whatever could be read two ways isn't read at all.
    @Test func whateverIsntWrittenThatWaySaysNothing() {
        let unreadable = file.refused.filter { $0.yes.deal == nil }.map(\.why)
        #expect(Set(unreadable) == ["another version", "to something nobody knows", "something extra in it", "nothing in it to order", "no price", "less than nothing", "a table for nobody", "a table at no time", "not what a yes looks like, though it's signed", "the same field twice, so two readers could each see their own price", "told a sum in words", "told nothing, and saying so", "told less than nothing", "told a part of a cent", "told of a week beside a table, which costs nothing", "made under a yes in advance that has no number", "made by itself, and told what the week comes to", "a table held under a yes in advance"])
        let good = file.good[0]; for say in [" " + good.say, good.say.replacingOccurrences(of: ",\"shop\"", with: ", \"shop\""), good.say.replacingOccurrences(of: "950", with: "950.0"), good.say.lowercased()] { #expect(Yes(say: say).deal == nil, "\(say)") }
    }

    #if canImport(CryptoKit)
    private func bytes(_ text: String) -> Data? {
        let plain = text.replacing("-", with: "+").replacing("_", with: "/"); return Data(base64Encoded: plain + String(repeating: "=", count: (4 - plain.count % 4) % 4))
    }
    /// Whether that key signed that text.
    private func isSigned(_ yes: Yes) -> Bool {
        guard let key = bytes(yes.key).flatMap({ try? P256.Signing.PublicKey(x963Representation: $0) }), let sig = bytes(yes.sig).flatMap({ try? P256.Signing.ECDSASignature(rawRepresentation: $0) }) else { return false }
        return key.isValidSignature(sig, for: Data(yes.say.utf8))
    }
    /// The kind of pen a phone without a chip for it has.
    private struct Soft: Pens {
        struct Pen: SweetWalkCore.Pen { let held: P256.Signing.PrivateKey; var key: Data { held.publicKey.x963Representation }; var saved: Data { held.rawRepresentation }; func sign(_ text: Data) throws -> Data { try held.signature(for: text).rawRepresentation } }
        func new() throws -> any SweetWalkCore.Pen { Pen(held: P256.Signing.PrivateKey()) }
        func pen(from saved: Data) throws -> any SweetWalkCore.Pen { Pen(held: try P256.Signing.PrivateKey(rawRepresentation: saved)) }
    }
    /// The purse is the fingerprint of the key, so nobody can spend from a purse whose key they don't have.
    @Test func aPurseIsTheFingerprintOfItsKey() throws {
        struct Only: Pen { var key: Data, saved = Data(); func sign(_ text: Data) throws -> Data { Data() } }
        let key = try #require(bytes(file.key)); #expect(key.count == 65 && Only(key: key).number == file.purse && key.base64url == file.key)
        var other = key; other[64] ^= 1; #expect(Only(key: other).number != file.purse)
    }
    @Test func theExamplesCheckOutAndTheForgedOnesDont() {
        for yes in file.good { #expect(yes.key == file.key && isSigned(yes), "\(yes.say)") }
        #expect(Set(file.refused.filter { !isSigned($0.yes) }.map(\.why)) == ["one cent more than what was signed", "one thing more than what was signed", "another phone's key put next to it", "no signature", "a key that is no key"])
    }
    /// From the tap to the message: the phone's own key signs what stood on the board, and the purse on the ask is that key's.
    @Test func whatGoesOutIsSignedByTheKeyOfItsPurse() throws {
        var s = offered(site: "https://www.luckyfold.example/menu"); s.sendRunner(); OrderTests.tell(&s); s.yes(now: at(9), calendar: cal)
        let deal = try #require(s.deal); s.haveItReady(deal, pens: Soft(), now: at(9))
        let first = try #require(s.toSay); guard case .go(let trip) = s.withPurse(first, now: at(9)), let yes = trip.yes else { Issue.record("nothing was asked"); return }
        #expect(isSigned(yes) && yes.deal == deal && deal == Deal(trip: s.current!.id, shop: "luckyfold.example", what: .order(["dumplings"], cents: 950)))
        let saved = try #require(s.purse?.pen), pen = try Soft().pen(from: saved); #expect(pen.key.count == 65 && pen.key.base64url == yes.key && bytes(yes.sig)?.count == 64 && trip.purse == pen.number)
        #expect(trip.items == deal.items && trip.trip == deal.trip && trip.week == 1500)
        // It's all there again after the app was closed, and the next yes is from the same purse and isn't the same yes.
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); OrderTests.tell(&s, .changed)
        let again = try #require(s.deal); s.haveItReady(again, pens: Soft(), now: at(9, 5)); let ask = try #require(s.toSay)
        guard case .go(let next) = s.withPurse(ask, now: at(9, 5)), let other = next.yes else { Issue.record("nothing was asked"); return }
        let one = try fields(yes)["yes"] as? String, two = try fields(other)["yes"] as? String; #expect(next.purse == trip.purse && other.key == yes.key && isSigned(other) && one != two)
    }
    #endif

    // MARK: One tap, one yes, to what stood there

    private func planned(_ change: (inout Outing) -> Void = { _ in }) -> Stall {
        var s = Stall(now: at(9), secret: secret), o = Outing(want: dumplings, spot: spot(site: "https://luckyfold.example/"), leave: at(12, 30), hour: clear().hours[12]); o.outlook = .init(asked: at(9), mayOrder: true); change(&o); s.rules.week = 1500
        s.add(o.want); s.look(now: at(9), calendar: cal); s.putUp(o, now: at(9)); s.sendRunner(); if s.toSay != nil { OrderTests.tell(&s) }; s.yes(now: at(9), calendar: cal); return s
    }
    /// Everything an ask for an order has in it, and nothing else has any of it.
    @Test func onlyAnAskWithAYesOrdersAnything() throws {
        var s = planned(); #expect(s.toSay == nil && s.run?.yes == nil && s.purse == nil)
        s.haveItReady(); let first = try #require(s.toSay), ask = s.withPurse(first, now: at(9)), sent = try #require(JSONSerialization.jsonObject(with: RunnerJSON.encoder.encode(ask)) as? [String: Any])
        #expect(Set(sent.keys) == ["v", "do", "trip", "want", "items", "place", "leave", "minutes", "purse", "week", "yes", "pays"] && Set((sent["yes"] as? [String: Any] ?? [:]).keys) == ["say", "key", "sig"])
        let reopened = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(reopened.toSay == first, "and it's the same one until it's settled, also after the app was closed")
        s.setOff(now: at(12, 30)); OrderTests.tell(&s, .waiting); #expect(s.toSay == .off(s.current!.id))
    }
    @Test func whatHasChangedSinceItWasDrawnIsntSigned() throws {
        let s = planned(), shown = try #require(s.deal)
        for deal in [Deal(trip: shown.trip, shop: shown.shop, what: .order(["dumplings"], cents: 951)), Deal(trip: shown.trip, shop: shown.shop, what: .order(["dumplings", "a candle"], cents: 950)),
                     Deal(trip: shown.trip, shop: "cornermarket.example", what: shown.what), Deal(trip: UUID(), shop: shown.shop, what: shown.what)] {
            var t = s; t.haveItReady(deal, pens: FakePens(), now: at(9)); #expect(t == s, "\(deal)")
        }
        var twice = s; twice.haveItReady(shown, pens: FakePens(), now: at(9)); let once = twice; twice.haveItReady(shown, pens: FakePens(), now: at(9)); #expect(twice == once && once.run?.yes != nil, "a second tap is no second yes")
        var gone = s; gone.changeOfPlan(now: at(9)); let off = gone; gone.haveItReady(shown, pens: FakePens(), now: at(9)); #expect(gone == off, "and there's nothing to say yes to once the plan is gone")
    }
    /// Nothing is offered that the helper would refuse, and nothing it couldn't be held to.
    @Test func thereIsNothingToSayYesToWithoutAPriceAShopAndGoodWeather() {
        #expect(planned().deal != nil)
        #expect(planned { $0.outlook?.mayOrder = false }.deal == nil && planned { $0.outlook = nil }.deal == nil, "in bad weather, or when nobody knows")
        #expect(planned { $0.want = want("the pond", .place) }.deal == nil); var poor = planned(); poor.rules.week = 900; #expect(poor.deal == nil)
        for (site, shop) in [("https://luckyfold.example/", "luckyfold.example"), ("http://WWW.LuckyFold.example/menu?a=b", "luckyfold.example"), ("luckyfold.example", "luckyfold.example"), ("www.luckyfold.example/menu", "luckyfold.example"), ("menu", nil), ("", nil)] { #expect(spot(site: site).shop == shop, "\(site)") }
    }
    /// The first pen it makes never writes, however often it's picked up again.
    private struct FirstIsADud: Pens {
        private let dud = UUID(), made = Counter()
        private final class Counter: @unchecked Sendable { var n = 0 }
        func new() throws -> any Pen { made.n += 1; return made.n == 1 ? FakePens.Pen(number: dud, isBroken: true) : try FakePens().new() }
        func pen(from saved: Data) throws -> any Pen { let pen = try FakePens().pen(from: saved); return pen.number == dud ? FakePens.Pen(number: dud, isBroken: true) : pen }
    }
    /// The phone couldn't sign, so nobody was asked. It's said on a board, and they can try again.
    @Test func whatCantBeSignedIsntOrdered() throws {
        var s = planned(); let deal = try #require(s.deal); s.haveItReady(deal, pens: FakePens(isBroken: true), now: at(9))
        #expect(s.toSay == nil && s.run?.isWanted == false && s.run?.yes == nil && s.run?.snag(isSilent: false) == .unsigned)
        let board = words.trouble(.unsigned, s.run!); #expect(board.lines == ["NOTHING", "ORDERED"] && board.text == "This phone couldn't sign your yes, so nobody was asked for anything.")
        s.goOn(after: .unsigned); #expect(s.run?.snag(isSilent: false) == nil && s.deal == deal)
        // The pen that didn't work isn't kept, or every yes for the next eight days would fail the same way.
        let pens = FirstIsADud(); var t = planned(); t.haveItReady(try #require(t.deal), pens: pens, now: at(9)); #expect(t.run?.yes == nil); t.goOn(after: .unsigned); t.haveItReady(try #require(t.deal), pens: pens, now: at(9)); #expect(t.run?.yes != nil && t.toSay != nil, "the second try is with another pen")
        // A pen from another phone can't be picked up here, so there's a new one, and with it a new purse.
        s.haveItReady(); let mine = s.purse?.number; OrderTests.tell(&s, .changed); s.purse?.pen = Data("another phone's".utf8); s.haveItReady(); #expect(s.purse != nil && s.purse?.number != mine && s.toSay != nil && s.run?.snag(isSilent: false) == nil)
    }

    // MARK: Another price

    @Test func anotherPriceTakesAnotherYes() throws {
        for isOut in [false, true] {
            var s = planned(); s.haveItReady(); let first = s.run?.yes; if isOut { OrderTests.tell(&s, .waiting); s.setOff(now: at(12, 30)) }
            let ask = s.toSay; #expect(ask != nil); s.hear(RunnerNews(trip: s.current!.id, state: .back, order: .init(state: .changed, items: ["dumplings"], cents: 1050)), to: ask ?? .rules, now: at(12, 30), calendar: cal)
            #expect(s.toSay == nil && s.run?.snag(isSilent: false) == .changed && s.run?.mayBeOrdered == false, "nothing goes in by itself")
            let board = words.trouble(.changed, s.run!); #expect(board.text == "You said yes to $9.50, so nothing was ordered." && board.note == "Dumplings, now $10.50. You'd still pay there.")
            var without = s; without.goWithout(); #expect(without.current != nil && without.toSay == .stop(s.run!.id) && without.deal == nil && words.order(without) == nil && words.calledOff(without) == ["CALLED", "OFF"], "the plan stays, and the helper hears")
            let deal = try #require(s.deal); #expect(deal.cents == 1050 && words.offer(deal).button == "Have it ready, $10.50"); s.haveItReady(deal, pens: FakePens(), now: at(12, 31))
            guard case .go(let trip)? = s.toSay else { Issue.record("\(String(describing: s.toSay))"); return }
            #expect(trip.yes != first && trip.yes?.deal?.cents == 1050 && s.run?.snag(isSilent: false) == nil && s.run?.hasLeft == isOut)
            OrderTests.tell(&s, .waiting); #expect(s.toSay == (isOut ? .off(trip.trip) : nil))
        }
    }
    /// A price past their own limit isn't on offer. They can go without it, or change the limit.
    @Test func aNewPricePastTheLimitIsntOffered() throws {
        var s = planned(); s.haveItReady(); s.hear(RunnerNews(trip: s.current!.id, state: .back, order: .init(state: .changed, items: ["dumplings"], cents: 1600)), to: s.toSay ?? .rules, now: at(9), calendar: cal)
        #expect(s.deal == nil && words.trouble(.changed, s.run!).note == "Dumplings, now $16. That's more than you let your helper spend this week.")
        s.rules.week = 2500; #expect(s.deal?.cents == 1600)
        s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal); #expect(s.deal == nil && s.toSay == .stop(s.run!.id), "and nothing is asked for once they're there")
    }

    // MARK: Trouble

    /// Whatever went wrong comes up on a board of its own, once, and never before it matters.
    @Test func whatWentWrongIsSaidOnceOnABoardOfItsOwn() throws {
        for (state, snag, lines) in [(RunnerNews.Order.State.refused, Run.Snag.refused, ["NOTHING", "ORDERED"]), (.unsure, .unsure, ["ASK ABOUT", "YOUR ORDER"]), (.cancelled, .refused, ["NOTHING", "ORDERED"])] {
            var s = planned(); s.haveItReady(); OrderTests.tell(&s, .waiting); s.setOff(now: at(12, 30)); OrderTests.tell(&s, state)
            #expect(s.run?.snag(isSilent: false) == snag && s.toSay == nil && words.trouble(snag, s.run!).lines == lines, "\(state), and it isn't tried again")
            s.goOn(after: snag); s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(s.run?.snag(isSilent: false) == nil, "\(state): once is enough")
        }
        var s = planned(); s.haveItReady(); #expect(s.run?.snag(isSilent: true) == nil, "before they leave nothing would have gone in anyway")
        s.setOff(now: at(12, 30)); #expect(s.run?.snag(isSilent: false) == nil && s.run?.snag(isSilent: true) == .silent); let board = words.trouble(.silent, s.run!)
        #expect(board.lines == ["NO WORD", "YET"] && board.text + " " + board.note! == "Your helper isn't answering, so don't count on it being ready. You can still go and buy it there.")
        s.goOn(after: .silent); #expect(s.run?.snag(isSilent: true) == nil && s.toSay != nil, "it's still trying"); OrderTests.tell(&s, .waiting); OrderTests.tell(&s, .placed); #expect(s.run?.snag(isSilent: false) == nil && words.heading(s.run!) == "Ready at 12:44")
        var off = planned(); off.haveItReady(); OrderTests.tell(&off, .waiting); off.setOff(now: at(12, 30)); OrderTests.tell(&off, .unsure); off.changeOfPlan(now: at(12, 31)); #expect(off.run?.snag(isSilent: true) == nil, "that has a board already")
    }
    /// "Ordered", "ready at" and "waiting" are the shop's to say.
    @Test func nothingSaysItsOrderedBeforeTheShopDoes() {
        for (tongue, claims) in [(Tongue.english, ["Ready", "waiting", "It's ordered", "be ready at"]), (.spanish, ["Listo", "esperándote", "Ya está pedido"])] { Tongue.$pretend.withValue(tongue) {
            for state in [RunnerNews.Order.State.none, .waiting, .refused, .unsure, .changed, .cancelled] {
                var s = planned(); s.haveItReady(); if state != .none { OrderTests.tell(&s, .waiting) }; s.setOff(now: at(12, 30)); if ![.none, .waiting].contains(state) { OrderTests.tell(&s, state) }
                #expect(words.heading(s.run!) == nil && words.pickUp(s.run) == nil, "\(state)"); let said = words.runner(s.run!) ?? ""
                for claim in claims { #expect(!said.contains(claim), "\(state): \(said)") }
                // And it's only cancelled when they say that.
                var off = s; off.changeOfPlan(now: at(12, 31)); let ended = words.calledOff(off).joined(separator: " "), about = words.order(off) ?? ""
                #expect((ended == "ORDER CANCELLED" || ended == "PEDIDO CANCELADO") == (state == .cancelled) && (about.contains("knows") || about.contains("saben")) == (state == .cancelled), "\(state): \(ended), \(about)")
            }
        } }
        var s = planned(); s.haveItReady(); OrderTests.tell(&s, .waiting); #expect(s.run?.isSet == true && words.heading(s.run!) == "Dumplings, $9.50"); s.setOff(now: at(12, 30)); OrderTests.tell(&s, .placed); #expect(words.heading(s.run!) == "Ready at 12:44")
    }

    /// It's paid at the counter or on somebody else's page, so nothing in the app ever asks for a card or for money. Whatever it says about paying says where that is, or whose page it's on.
    @Test func nobodyIsAskedForACardOrForMoney() {
        let all = Array(Tongue.spanishSentences.keys), card = /(?i)\b(credit|debit|card|cvv|cvc|iban|bank|expir\w*|billing|checkout|wallet|apple pay|paypal|venmo|password|passcode|deposit|tip your|pay (now|with|by|in advance|online|the app))\b/
        #expect(all.count > 500, "looking in the right place")
        // The card for the paid plan is the one Apple has, and what these three say is what Apple did with it, and where Apple takes another one.
        let atApple: Set = ["Apple couldn't charge your card. Update it by % to keep your planned walks.", "Apple couldn't charge your card, so no new walks are planned. Update it in Apple's settings.", "It waits for a yes from a parent or your bank. Nothing has started yet."]
        // And the one at the made-up shop is Square's own, for test money. Nobody types anything for it, and nobody is charged.
        let forTesting = all.filter { $0.contains("Square's test card") }
        #expect(Set(all.filter { $0.contains(card) }) == atApple.union(forTesting) && !forTesting.contains { $0.contains(/(?i)\b(enter|type|add|your card)\b/) }, "\(forTesting)")
        // The one that stands over "At the counter, or on their Square page" is a heading.
        for said in all where said.contains(/(?i)\bpay\b/) { #expect(said.contains(/(?i)\bpay (nothing|there|here|at the counter|when you get there|on their site|on %)(?!\w)|Square(?!\w)/) || said == "You pay the way you do now", "\(said)") }
        #expect("Enter your card number".contains(card) && "Pay now".contains(card) && !"Discard it".contains(card))
        // Nor can the helper be told such a thing: that's all there is in a yes.
        for yes in file.good { let has = Set((try? fields(yes))?.keys.map { $0 } ?? []); #expect(!has.isEmpty && has.isSubset(of: ["at", "cents", "items", "party", "shop", "starts", "to", "told", "trip", "under", "v", "what", "yes"])) }
    }

    // MARK: From before there was a yes

    /// A helper that doesn't know a yes answers everything but that. Then there's no order, and nobody waits for one.
    @Test func aHelperThatDoesntKnowAYesOrdersNothing() {
        var s = planned(); s.haveItReady(); s.nobodyTakesIt(); #expect(s.toSay == nil && s.run?.snag(isSilent: false) == .refused && words.trouble(.refused, s.run!).text == "Your helper couldn't order it.")
        var set = planned(); set.haveItReady(); OrderTests.tell(&set, .waiting); let was = set; set.nobodyTakesIt(); #expect(set == was, "one that took it did take it")
        var none = planned(); let plan = none; none.nobodyTakesIt(); #expect(none == plan)
    }
    /// An order asked for with an earlier version had no yes, so it's on offer again. Nothing goes in without a tap.
    @Test func anOrderFromBeforeIsOnOfferAgain() throws {
        for isOut in [false, true] {
            var s = planned(); s.haveItReady(); OrderTests.tell(&s, .waiting); if isOut { s.setOff(now: at(12, 30)) }
            s.run!.yes = nil; s.purse?.pen = nil; s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); s.wake(now: at(12, 31), calendar: cal)
            #expect(s.toSay == nil, "nothing is told to go in")
            if isOut { #expect(s.run?.snag(isSilent: false) == .refused) } else {
                #expect(s.deal?.cents == 950 && s.run?.snag(isSilent: false) == nil); let old = s.purse?.number; s.haveItReady(); #expect(s.run?.yes != nil && s.purse?.pen != nil && s.purse?.number != old, "a purse without a pen can't be the one it's signed for")
            }
        }
    }
}
private extension Yes { init(say: String) { self = YesFile.kept.good[0]; self.say = say } }
