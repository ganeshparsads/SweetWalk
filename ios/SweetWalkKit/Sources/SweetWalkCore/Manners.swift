import Foundation

/// What nobody should have to read from somebody else's phone. Every word a friend's phone shows of somebody comes through here: a name, what they're asked along to, and what the place is called. It's looked at when it's written and again when it arrives, because our server can't read any of it, and the other phone may have a changed app.
/// It's a short list, in the app's two languages. Words that are also people's names, or places' ("Dick", "Van Dyke", "Cockburn"), aren't on it. Whoever makes one of those into something nasty can be blocked, and we can be told.
enum Manners {
    static func keeps(_ text: String) -> Bool {
        let words = words(in: text)
        return !words.contains { word in never.contains { isIn(word, $0) } || alone.contains { Self.is(word, $0) } } && !phrases.contains { " \(words.map { String($0) }.joined(separator: " ")) ".contains(" \($0) ") }
    }

    /// Turned by thirteen letters, so nobody who only scrolls by has to read them. These count wherever they are in a word, and no ordinary word has one of them in it.
    private static let never = turned("shpx snttbg pbpxfhpx nffubyr nefrubyr qvpxurnq fuvgurnq ohyyfuvg oybjwbo phzfubg uvwhrchgn uvwbchgn pbapunghznqer znycnevq")
    /// These only count as a word of their own, or when there's more than one of them, with an s or an es at the end. Shiitake, Scunthorpe and a therapist are fine.
    private static let alone = turned("fuvg fuvggl fuvgr ovgpu phag fyhg fyhggl juber gjng jnaxre chffl avttre avttn puvax tbbx jrgonpx ornare genaal cnxv enturnq gbjryurnq ergneq ergneqrq snt cbea cbeab anmv uvgyre encvfg crqbcuvyr cnrqbcuvyr cravf qvyqb gvggvrf zvys xlf")
        + turned("chgn chgb pbalb zvreqn craqrwb craqrwn pnoeba pnoeban pnoebarf znevpba znevpbarf phyreb phyren puvatn puvatne puvatnqn puvatnqb puvatngr tvyvcbyynf fhqnpn sbyyne znznuhrib")
    private static let phrases = ["kill yourself"]
    private static func turned(_ words: String) -> [[Character]] {
        words.split(separator: " ").map { word in word.unicodeScalars.map { Character(Unicode.Scalar((UInt8(ascii: $0) - 97 + 13) % 26 + 97)) } }
    }

    // MARK: How people write around it

    /// A number, a sign or a letter of another alphabet that looks like one of these.
    private static let looks: [Character: Character] = ["0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "$": "s", "@": "a", "!": "i", "\u{0430}": "a", "\u{0435}": "e", "\u{043E}": "o", "\u{0440}": "p", "\u{0441}": "c", "\u{0443}": "y", "\u{0445}": "x", "\u{0456}": "i", "\u{043A}": "k"]
    /// The words in it, in plain small letters. One that's spelled out letter by letter is put together again.
    private static func words(in text: String) -> [[Character]] {
        // Without its wave an ñ would be another letter, and then an ice cream cone would be something else in Spanish.
        let small = Array(text.lowercased().replacing("\u{F1}", with: "ny").folding(options: [.diacriticInsensitive, .widthInsensitive], locale: nil).filter { !"'\u{2019}".contains($0) })
        var all: [[Character]] = [], word: [Character] = []
        // The same one more than three times over says nothing more, and with stars it's the length of the word.
        func add(_ one: Character, to word: inout [Character]) { let most = one == "*" ? 8 : 3; if word.count < most || !word.suffix(most).allSatisfy({ $0 == one }) { word.append(one) } }
        for (i, one) in small.enumerated() {
            // At the end of a word an exclamation mark is just that.
            let ends = one == "!" && !(i + 1 < small.count && small[i + 1].isLetter), letter = ends ? " " : looks[one] ?? one
            if letter.isLetter || letter.isNumber || letter == "*" { add(letter, to: &word) } else if !word.isEmpty { all.append(word); word = [] }
        }
        if !word.isEmpty { all.append(word) }
        var spelled: [Character] = []; let single = all
        for one in single + [[" ", " "]] { if one.count == 1 { add(one[0], to: &spelled) } else { if spelled.count > 2 { all.append(spelled) }; spelled = [] } }
        return all
    }
    private static func isIn(_ word: [Character], _ bad: [Character]) -> Bool { word.indices.contains { goes(word, $0, bad, 0, real: 0, toTheEnd: false) } }
    private static func `is`(_ word: [Character], _ bad: [Character]) -> Bool { goes(word, 0, bad, 0, real: 0, toTheEnd: true) || goes(word, 0, bad + ["s"], 0, real: 0, toTheEnd: true) || goes(word, 0, bad + ["e", "s"], 0, real: 0, toTheEnd: true) }
    /// Whether the letters from here on are those of a bad one. Each may come more often than it should. A star stands for any of them but the first, as long as there are two real ones to go by.
    private static func goes(_ word: [Character], _ i: Int, _ bad: [Character], _ j: Int, real: Int, toTheEnd: Bool) -> Bool {
        guard j < bad.count else { return real > 1 && (!toTheEnd || i == word.count) }
        guard i < word.count else { return false }
        if word[i] == "*" { return j > 0 && goes(word, i + 1, bad, j + 1, real: real, toTheEnd: toTheEnd) }
        guard word[i] == bad[j] else { return false }
        return goes(word, i + 1, bad, j + 1, real: real + 1, toTheEnd: toTheEnd) || goes(word, i + 1, bad, j, real: real, toTheEnd: toTheEnd)
    }
}
