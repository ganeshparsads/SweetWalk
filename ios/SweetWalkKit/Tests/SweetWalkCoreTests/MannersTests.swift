import Foundation
import Testing
@testable import SweetWalkCore

/// Words that come from somebody else's phone, or go to one. The bad ones are turned by thirteen letters in here, too.
struct MannersTests {
    private func turned(_ text: String) -> String {
        func turn(_ c: Unicode.Scalar, _ first: UInt32) -> Character { Character(Unicode.Scalar((c.value - first + 13) % 26 + first)!) }
        return String(text.unicodeScalars.map { ("a"..."z").contains($0) ? turn($0, 97) : ("A"..."Z").contains($0) ? turn($0, 65) : Character($0) })
    }

    @Test func whatNobodyShouldHaveToReadIsLeftOut() {
        // As it is, louder, in other letters, with other signs, longer than it should be, spelled out, and in the middle of something.
        for bad in ["shpx", "SHPX", "Shpx lbh", "fuvg", "Fuvg!", "ovgpurf", "phag", "n avttre", "nffubyr", "gur ZBGUREshpxre", "chgn", "Pbñb", "zvreqn", "pnoeóa", "uvwn qr chgn", "uvwbqrchgn uvwbchgn", "xvyy lbhefrys", "uvgyre"] { #expect(!Manners.keeps(turned(bad)), "\(bad)") }
        for bad in ["shhhhpx", "FUUUUVG", "s h p x", "s.h.p.x", "s-h-p-x lbh", "s*px", "f*vg", "sh**", "shpx's", "s\u{0301}h\u{0308}px"] { #expect(!Manners.keeps(turned(bad)), "\(bad)") }
        for (bad, letter, sign) in [("fuvg", "i", "1"), ("fuvg", "i", "!"), ("fuvg", "s", "$"), ("fuvg", "t", "7"), ("fuvg", "i", "\u{0456}"), ("nffubyr", "o", "0"), ("nffubyr", "a", "@"), ("nffubyr", "s", "5"), ("ovgpu", "c", "\u{0441}"), ("avttre", "e", "3")] { #expect(!Manners.keeps(turned(bad).replacing(letter, with: sign)), "\(bad) with \(sign)") }
        #expect(!Manners.keeps(String(turned("shpx").unicodeScalars.map { Character(Unicode.Scalar($0.value + 0xFEE0)!) })), "in full width")
    }
    /// People and places are called all kinds of things, and nobody may lose their name over this.
    @Test func ordinaryWordsStay() {
        for fine in ["Sam", "Dick", "Dick's", "Gay", "Fanny", "Randy", "Kike", "Phuc", "Van Dyke", "Cockburn", "Hancock", "Scunthorpe", "Niger", "Nigeria", "Essex", "Shiitake ramen", "Shih Tzu", "A therapist", "Assembly Hall", "The Bass Museum", "Cassandra", "Classic grapes", "Matsushita", "Mishti", "Peacock Room", "The Cock & Bull", "Blue tits by the pond", "Shuttlecocks", "Buckley", "Fuchsia", "Chef Uckfield", "Snickers", "Whorled leaves", "Pornic", "Conos de helado", "Un cono", "Computadora", "Disputa", "Reputation", "Cumbia", "Putney", "Rape a la marinera", "Negroni", "Kiki", "Dumplings", "Lucky Fold", "$5 slices", "5***", "4 * 4", "***", "7-Eleven", "A B C", "J. J. O'Brien", "Hey!", "Wow!!!", "Farmers' market", "李小龙", "Дарья", "نور", ""] { #expect(Manners.keeps(fine), "\(fine)") }
    }
    /// However long somebody makes it, it's read in a moment.
    @Test func nobodyKeepsAPhoneBusyWithIt() {
        let from = DamageTests.worked; for long in [String(repeating: "f", count: 4000), String(repeating: "f*", count: 2000), String(repeating: "*", count: 4000), String(repeating: "a ", count: 2000), turned("avttt").replacing("t", with: String(repeating: "g", count: 3000)), String(repeating: "a5s", count: 1300)] { _ = Manners.keeps(long); _ = Me.tidy(long) }
        #expect(DamageTests.worked - from < 2)
    }

    // MARK: Where it counts

    @Test func aNameLikeThatIsNone() throws {
        let bad = turned("Shpxre"); #expect(Me(bad, picture: 0) == nil && Me.tidy(bad) == nil && Me.called(bad) == nil && !Me.isKind(bad)); #expect(Me("Sam", picture: 0)?.name == "Sam" && Me.isKind("Sam") && Me.isKind(""))
        // What's cut off at the end isn't gone from what they typed.
        #expect(Me(turned("Fnznagun gur shpxre"), picture: 0) == nil)
        // From a friend's phone it's read the same way: whoever's link says it isn't anybody.
        let key = Data(repeating: 7, count: 32); func hello(_ name: String) throws -> Data { try Hello(name: name, picture: 1, key: key).text(1) }
        #expect(Hello(try hello("Sam"), 1)?.name == "Sam"); #expect(Hello(try hello(bad), 1) == nil)
        // A friend who calls themselves that from now on is still who they were, under the name they had.
        let days = Days(at(11), cal); let shown = { (name: String) in Shown(try Shown(name: name, picture: 1).text(3), 3)?.now(days).name }; #expect(try shown(bad) == nil); #expect(try shown("Maya") == "Maya")
    }
    @Test func neitherIsWhatForNorWhere() throws {
        let bad = turned("Fbzr shpxvat qhzcyvatf"), place = turned("Gur Fuvg Fubj"); func along(_ what: String?, _ at: String?) -> Along { Along(what: what, place: at, at: Dot(40.7323, -73.9874), meet: SweetWalkCoreTests.at(12, 10, day: 13), zone: "America/New_York") }
        #expect(along(bad, "Lucky Fold").what == nil && along(bad, "Lucky Fold").place == "Lucky Fold"); #expect(along("dumplings", place).place == nil && along("dumplings", place).what == "dumplings")
        // What's too long is cut, and a word like that isn't gone just because it would have been cut off.
        let much = String(repeating: "dumplings ", count: 60); #expect(along(much, much).what != nil && along(much, much).place != nil); #expect(along(much + turned("shpxvat"), "Lucky Fold").what == nil && along("dumplings", much + turned("fuvg")).place == nil)
        // The other phone looks again, so a changed app gets nowhere with it: not in a letter, and not in what comes up as a notification.
        let good = along("dumplings", "Lucky Fold"); func changed<T: Codable>(_ one: T) throws -> T { try JSONDecoder().decode(T.self, from: Data(String(decoding: JSONEncoder().encode(one), as: UTF8.self).replacing("dumplings", with: bad).replacing("Lucky Fold", with: place).utf8)) }
        let letter = try changed(good), knock = try changed(Knock(.asks, good)); #expect(letter.what == nil && letter.place == nil && letter.at == good.at && letter.meet == good.meet); #expect(knock.what == nil && knock.place == nil && knock.id == good.id)
    }
}
