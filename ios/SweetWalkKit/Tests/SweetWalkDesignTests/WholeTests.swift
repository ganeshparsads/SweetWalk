#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import SweetWalkDesign

/// No word is broken in two. The lines are SwiftUI's own, so what's looked at here is what it would really draw.
/// A Mac never draws text any larger by itself. So the letters are as large here as an iPhone has them at its largest text, and the widths are those of the smallest phone.
@MainActor struct WholeTests {
    /// How large a name on a small card is then, what's under it, a sentence, a heading, and who says so.
    private static let name = letters(55, .black), detail = letters(51, .medium), sentence = letters(53, .bold), heading = letters(56, .black), small = letters(44, .medium)
    private static func letters(_ size: CGFloat, _ weight: Font.Weight) -> Font { .system(size: size, weight: weight, design: .rounded) }
    /// All of a small card, a card on the other side, and all of a page.
    private static let card: CGFloat = 299, placard: CGFloat = 287, page: CGFloat = 327

    private final class Box { var starts: [Int] = [] }
    /// Where each line begins, counted in letters.
    private static func lines(_ view: some View, in width: CGFloat) -> [Int] {
        let box = Box(), host = NSHostingView(rootView: view.onPreferenceChange(Text.LayoutKey.self) { all in
            MainActor.assumeIsolated { box.starts = all.flatMap { text in text.layout.compactMap { line in text.layout.first?.first?.characterIndices.min().flatMap { first in line.first?.characterIndices.min().map { first.distance(to: $0) } } } } }
        }.frame(width: width))
        host.frame = CGRect(x: 0, y: 0, width: width, height: 1200)
        for _ in 0..<4 { host.layoutSubtreeIfNeeded(); RunLoop.main.run(until: .now + 0.005) }
        return box.starts
    }
    /// The lines that begin in the middle of a word.
    private static func broken(_ view: some View, _ words: String, in width: CGFloat) -> [String] {
        let letters = Array(words), starts = lines(view, in: width); #expect(starts.first == 0, "\(words) wasn't drawn at all")
        return starts.filter { $0 > 0 && $0 < letters.count && letters[$0 - 1] != " " && letters[$0 - 1] != "-" }.map { String(letters[$0...]) }
    }

    /// "book-shop", "Satur-day" and "Bookshelve/s" all stood on a board once. Long names and every day, in both languages, on each thing that holds them.
    @Test func noWordIsBrokenInTwo() {
        let names = ["A bookshop", "Second Chapter Bookshelves", "Crumb & Sons Kitchenware", "The Neighborhood Greenhouse", "Una librer\u{00ED}a", "Restaurante Dos Cucharas", "Supermercado de la Esquina"]
        let days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"], dias = ["lunes", "martes", "mi\u{00E9}rcoles", "jueves", "viernes", "s\u{00E1}bado", "domingo"]
        let details = days.map { "\($0) at 10:00, 14 minutes on foot" } + dias.map { "\($0.capitalized) a las 10:00, 14 minutos corriendo" }, headings = ["Something's on!", "Local history", "Nothing known yet", "Naturaleza", "\u{00A1}Arte local!"]
        let said = ["14 minutes on foot. Open until 9:30\u{202F}PM.", "14 minutos corriendo. Abierto hasta las 9:30\u{202F}p.\u{00A0}m.", "We couldn't find their hours.", "No encontramos su horario.", "Second Chapter Bookshelves, from their menu."], who = ["\u{00A9} OpenStreetMap contributors", "\u{00A9} colaboradores de OpenStreetMap"]
        var looked = 0, before = 0
        for (all, font, width) in [(names, Self.name, Self.card), (details, Self.detail, Self.card), (headings, Self.heading, Self.placard), (said, Self.sentence, Self.placard), (said, Self.sentence, Self.page), (who, Self.small, Self.placard)] {
            for words in all {
                looked += 1; before += Self.broken(Text(verbatim: words).font(font), words, in: width).isEmpty ? 0 : 1
                let now = Self.broken(Whole(words, font), words, in: width); #expect(now.isEmpty, "\(words) in \(width) goes on with \(now)")
            }
        }
        // Without it many of them are broken, or this would be looking at nothing.
        #expect(looked == 38 && before >= 4, "\(before) of \(looked) were broken before")
    }
    /// The text size somebody asked for is what they get. Only a word that doesn't fit makes the letters any smaller, and by no more than it needs.
    @Test func theLettersAreNoSmallerThanTheyHaveToBe() {
        let context = EnvironmentValues().fontResolutionContext, font = Self.name.resolve(in: context).ctFont
        func size(_ words: String, _ width: CGFloat) -> CGFloat { Whole.size(of: words, in: font, width: width) }
        #expect(size("A bookshop", 299) == 55 && size("A bookshop", .infinity) == 55 && size("A shop by the water with a very long name", 299) == 55, "all of these fit")
        for (words, width) in [("A bookshop", 170), ("Second Chapter Bookshelves", 299), ("Wednesday", 299)] as [(String, CGFloat)] {
            let fits = size(words, width); #expect(fits < 55 && fits > 30, "\(words): \(fits)")
            let more = Self.letters(fits + 1.5, .black); #expect(!Self.broken(Text(verbatim: words).font(more), words, in: width).isEmpty, "\(words) could be larger than \(fits)")
        }
        #expect(size(String(repeating: "w", count: 60), 299) == 12, "nobody can read a word like that whole")
        #expect(Whole.size(of: "Bookshelves", in: Self.letters(10, .medium).resolve(in: context).ctFont, width: 5) == 10, "small letters get no smaller")
    }
    /// The arrow behind a name hangs on to its last word. It wasn't counted, and went on to the next line, with a letter of the name: "Bookshelve/s".
    @Test func theArrowNeedsItsRoomToo() {
        let context = EnvironmentValues().fontResolutionContext, words = "Bookshelves", font = Self.name.resolve(in: context).ctFont, width = Whole.wide(words, font) + 4
        func named(_ tail: CGFloat) -> some View { Text("\(Text(verbatim: words))\u{00A0}\(Image(systemName: "arrow.up.right"))").imageScale(.small).font(Self.name.pointSize(Whole.size(of: words, in: font, width: width, tail: tail))) }
        #expect(Self.lines(named(0), in: width).count > 1); #expect(Self.lines(named(1.1), in: width) == [0])
    }
    @Test func aLineCanOnlyEndWhereItMay() { #expect(Whole.parts("Take-away, until 9:30\u{202F}PM") == ["Take-", "away,", "until", "9:30\u{202F}PM"]) }
}
#endif
