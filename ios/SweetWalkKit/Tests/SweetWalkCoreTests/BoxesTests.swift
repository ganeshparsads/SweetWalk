#if canImport(CryptoKit)
import CryptoKit
import Foundation
import Testing
@testable import SweetWalkCore

/// Where letters lie and how they're sealed. Both ends have to come to the same bytes, and nothing but the very letter may open.
@Suite struct BoxesTests {
    private let x = Agreed.file.examples
    private func bytes(_ text: String, _ count: Int = 32) -> Data { Data(base64url: text, count: count)! }
    private func key(_ secret: String) -> Ring.Key { Ring.Key(secret: try! .init(rawRepresentation: bytes(secret))) }

    @Test func everythingComesOutAsTheFileSays() throws {
        let sam = key(x.sam.secret), maya = key(x.maya.secret), once = key(x.once.secret), link = bytes(x.link.secret)
        #expect([sam, maya, once].map(\.open.base64url) == [x.sam.open, x.maya.open, x.once.open]); #expect([sam, maya].map { Box.print(of: $0.open) } == [x.sam.print, x.maya.print]); #expect(Box.name(of: link) == x.link.name)
        #expect(try Box.agreed(sam, maya.open).base64url == x.agreed); #expect(try Box.agreed(maya, sam.open).base64url == x.agreed); #expect(try Box.agreed(sam, sam.open).base64url == x.own)
        #expect(Box.shared(bytes(x.agreed), link: link, maker: sam.open, guest: maya.open).base64url == x.shared); #expect(Box.letter == Agreed.file.letter && Box.sealed == Agreed.file.sealed && Post.atOnce == Agreed.file.most.read && Post.days == (Agreed.file.days.link, Agreed.file.days.friends))
        let secrets: [(Box.What, String)] = [(.own, x.own), (.hello, x.link.secret), (.answer, x.link.secret), (.fromMaker, x.shared), (.fromGuest, x.shared)]; #expect(Set(secrets.map(\.0.rawValue)) == Set(x.boxes.keys))
        for (what, secret) in secrets {
            let is_ = x.boxes[what.rawValue]!, box = Box(bytes(secret), what), text = Data(is_.text.utf8), nonce = bytes(is_.nonce, 12); #expect(box.at.base64url == is_.at && box.word.base64url == is_.word, "\(what)")
            let letter = what == .answer ? try box.answer(text, link: link, to: sam.open, once: once, nonce: nonce) : try box.sealed(text, is_.n, nonce: nonce); if what != .answer { #expect(box.key.base64url == is_.key) }
            #expect(letter.count == Box.sealed && Post.print(of: letter) == is_.print, "\(what)")
            let opened = try #require(what == .answer ? box.answered(letter, link: link, to: sam) : box.opened(letter, is_.n)); #expect(opened.prefix(text.count) == text && opened.dropFirst(text.count).allSatisfy { $0 == 0x20 })
        }
        // The next letter in the same two boxes, with an invitation and the answer to it.
        for (name, letter) in x.later { let box = Box(bytes(x.shared), try #require(Box.What(rawValue: name))); #expect(Post.print(of: try box.sealed(Data(letter.text.utf8), letter.n, nonce: bytes(letter.nonce, 12))) == letter.print, "\(name)") }
    }
    /// The same goes for the bells beside those two boxes, and for what rings them.
    @Test func bellsAndKnocksComeOutAsTheFileSays() throws {
        #expect(Box.knock == Agreed.file.knock.text && Box.knocked == Agreed.file.knock.sealed); #expect(Set(x.bells.keys) == [Box.What.ringsGuest.rawValue, Box.What.ringsMaker.rawValue]); #expect(Data(base64url: x.phone, count: 32) != nil)
        for (name, is_) in x.bells {
            let bell = Box(bytes(x.shared), try #require(Box.What(rawValue: name))), text = Data(is_.text.utf8), knock = try #require(Knock(text, 1)), about = bell.about(knock.id); #expect(bell.at.base64url == is_.at && bell.word.base64url == is_.word && bell.key.base64url == is_.key && about.base64url == is_.about, "\(name)")
            #expect(String(decoding: try knock.text(1), as: UTF8.self) == is_.text); let sealed = try bell.knock(text, about: about, nonce: bytes(is_.nonce, 12)); #expect(sealed.count == Box.knocked && Post.print(of: sealed) == is_.print)
            #expect(Box.heard(sealed, about: about, with: bell.key).flatMap { Knock($0, 1) } == knock)
        }
    }
    @Test func aKnockOpensWithItsOwnKeyAndForWhatItsAbout() throws {
        let secret = Data(repeating: 7, count: 32), here = Box(secret, .ringsMaker), there = Box(secret, .ringsGuest), text = try Knock(.asks, lunch()).text(1), about = here.about(lunch().id), knock = try here.knock(text, about: about); #expect(Box.heard(knock, about: about, with: here.key) != nil)
        #expect(there.about(lunch().id) != about, "nobody can tell that the answer belongs to the question"); #expect(Set([here, there, Box(secret, .fromMaker), Box(secret, .fromGuest)].flatMap { [$0.at, $0.word, $0.key] }).count == 12)
        #expect(Box.heard(knock, about: there.about(lunch().id), with: here.key) == nil && Box.heard(knock, about: about, with: there.key) == nil && Box.heard(knock, about: about, with: Data()) == nil)
        for i in knock.indices { var other = knock; other[i] ^= 1; if Box.heard(other, about: about, with: here.key) != nil { Issue.record("byte \(i) can be changed") } }; for size in [0, 12, 28, Box.knocked - 1] { #expect(Box.heard(knock.prefix(size), about: about, with: here.key) == nil) }
        #expect(try here.knock(text, about: about) != knock, "the same words never look the same twice"); for size in [0, 1, Box.knock] { #expect(try here.knock(Data(count: size), about: about).count == Box.knocked) }; #expect(throws: NotDone(.full)) { try here.knock(Data(count: Box.knock + 1), about: about) }
    }
    /// The address, the direction, the number, the version and every byte of the letter itself.
    @Test func aLetterOpensInItsPlaceAndNowhereElse() throws {
        let secret = Data(repeating: 7, count: 32), mine = Box(secret, .fromMaker), theirs = Box(secret, .fromGuest), text = Data("hello".utf8), letter = try mine.sealed(text, 5); #expect(mine.opened(letter, 5) != nil)
        #expect(mine.opened(letter, 4) == nil && mine.opened(letter, 6) == nil && theirs.opened(letter, 5) == nil && Box(Data(repeating: 8, count: 32), .fromMaker).opened(letter, 5) == nil); #expect(mine.opened(letter, 0) == nil && mine.opened(letter, -5) == nil)
        #expect(Set([mine.at, theirs.at, mine.word, theirs.word, mine.key, theirs.key]).count == 6)
        // Somebody with the very key, who puts it under another address or writes another version, doesn't get it opened either.
        func about(_ at: Data, _ v: UInt8, _ n: UInt64) -> Data { at + [v] + withUnsafeBytes(of: n.bigEndian) { Data($0) } }
        func forged(_ at: Data, _ v: UInt8, _ n: UInt64) throws -> Data { try ChaChaPoly.seal(text + Data(repeating: 0x20, count: Box.letter - text.count), using: SymmetricKey(data: mine.key), authenticating: about(at, v, n)).combined }
        #expect(mine.opened(try forged(mine.at, 1, 5), 5) != nil, "the check itself works"); #expect(mine.opened(try forged(theirs.at, 1, 5), 5) == nil); #expect(mine.opened(try forged(mine.at, 2, 5), 5) == nil); #expect(mine.opened(try forged(mine.at, 1, 6), 5) == nil)
        for i in letter.indices { var other = letter; other[i] ^= 1; if mine.opened(other, 5) != nil { Issue.record("byte \(i) can be changed") } }
        for size in [0, 1, 12, 28, Box.sealed - 1] { #expect(mine.opened(letter.prefix(size), 5) == nil) }; #expect(mine.opened(letter + [0], 5) == nil)
        // The same words never look the same twice.
        #expect(try mine.sealed(text, 5) != letter)
    }
    @Test func aYesOpensForWhoeverMadeTheLinkAndNobodyElse() throws {
        let sam = key(x.sam.secret), maya = key(x.maya.secret), ring = Ring(), link = bytes(x.link.secret), box = Box(link, .answer), letter = try box.answer(Data("yes".utf8), link: link, to: sam.open, once: ring.once()); #expect(box.answered(letter, link: link, to: sam) != nil)
        #expect(box.answered(letter, link: link, to: maya) == nil, "not even for who wrote it"); #expect(box.opened(letter, 1) == nil && box.opened(letter.dropFirst(32), 1) == nil, "the link alone isn't enough"); #expect(box.answered(letter, link: Data(repeating: 1, count: 32), to: sam) == nil)
        for i in stride(from: 0, to: letter.count, by: 37) { var other = letter; other[i] ^= 0x80; #expect(box.answered(other, link: link, to: sam) == nil || i == 31, "byte \(i)") }
    }
    /// With these everybody would agree on the same, so a letter sealed that way would be open.
    @Test func aKeyThatAgreesWithEverybodyIsRefused() {
        let sam = key(x.sam.secret), one = Data([1]) + Data(count: 31), small = Data([0xe0, 0xeb, 0x7a, 0x7c, 0x3b, 0x41, 0xb8, 0xae, 0x16, 0x56, 0xe3, 0xfa, 0xf1, 0x9f, 0xc4, 0x6a, 0xda, 0x09, 0x8d, 0xeb, 0x9c, 0x32, 0xb1, 0xfd, 0x86, 0x62, 0x05, 0x16, 0x5f, 0x49, 0xb8, 0x00])
        for open in [Data(count: 32), one, small, Data(), Data(count: 31), Data(count: 33)] { #expect(throws: (any Error).self) { try Box.agreed(sam, open) } }
        struct Zero: FriendKey { let open = Data(count: 32); func agree(with other: Data) throws -> Data { Data(count: 32) } }
        #expect(throws: NotDone.self, "also when the key itself doesn't mind") { try Box.agreed(Zero(), sam.open) }
    }
    @Test func bytesAreWrittenTheOneWayThereIs() {
        let good = bytes(x.link.secret).base64url; #expect(Data(base64url: good, count: 32) != nil)
        for bad in [good + "=", good + "A", String(good.dropLast()), good.dropLast() + "9", good.replacing("8", with: "+"), " " + good.dropFirst(), "", "é" + good.dropFirst(2)] { #expect(Data(base64url: String(bad), count: 32) == nil, "\(bad)") }
    }
    /// More than fits is an error and never a letter of another size.
    @Test func everyLetterIsAsLongAsEveryOther() throws {
        let box = Box(Data(repeating: 7, count: 32), .own); for size in [0, 1, 5000, Box.letter] { #expect(try box.sealed(Data(repeating: 0x61, count: size), 1).count == Box.sealed) }
        #expect(throws: NotDone(.full)) { try box.sealed(Data(repeating: 0x61, count: Box.letter + 1), 1) }
    }
}
#endif
