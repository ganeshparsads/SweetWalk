#if canImport(CoreText)
import CoreText
import Foundation
import SwiftUI

/// Words with none of them broken in two. Where a line can't hold a word, SwiftUI splits it: "book-shop", "Satur-day", "Bookshelve/s". At the largest text that was every other line of a small card.
/// So the letters are as large as the text size asks for, or else as large as the longest word leaves room for. It takes the whole line, because that's what it measures.
public struct Whole: View {
    private let words: String, asked: Font, isCentered: Bool
    @State private var width = CGFloat.infinity
    @Environment(\.fontResolutionContext) private var context
    public init(_ words: String, _ font: Font, isCentered: Bool = false) { self.words = words; asked = font; self.isCentered = isCentered }

    public var body: some View {
        Text(verbatim: words).font(Self.font(asked, for: words, in: width, context))
            .multilineTextAlignment(isCentered ? .center : .leading).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: isCentered ? .center : .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    /// The font that was asked for, and smaller only where a word needs it. For words with something beside them that knows how wide they can get.
    public static func font(_ asked: Font, for words: String, in width: CGFloat, _ context: Font.Context) -> Font {
        let full = asked.resolve(in: context).ctFont, size = size(of: words, in: full, width: width)
        return size < CTFontGetSize(full) ? asked.pointSize(size) : asked
    }
    /// How large the letters can be. `tail` is what hangs on to the last word, such as an arrow, as a share of their size. `most` is for words that have another limit as well.
    /// Letters aren't exactly half as wide at half the size, so what comes out is measured again. A word that would have to be tinier than anybody can read is broken after all.
    public static func size(of words: String, in font: CTFont, most: CGFloat = .infinity, width: CGFloat, tail: CGFloat = 0, least: CGFloat = 12) -> CGFloat {
        let parts = parts(words), full = min(most, CTFontGetSize(font)), least = min(least, full); guard width > 1 else { return full }
        var size = full
        while size > least {
            let letters = CTFontCreateCopyWithAttributes(font, size, nil, nil)
            let widest = (parts.enumerated().map { wide($1, letters) + ($0 == parts.count - 1 ? tail * size : 0) }.max() ?? 0).rounded(.up)
            guard widest > width else { return size }
            size = min(size - 0.5, (size * width / widest * 2).rounded(.down) / 2)
        }
        return least
    }
    public static func wide(_ words: String, _ font: CTFont) -> CGFloat {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: words, attributes: [.init(kCTFontAttributeName as String): font]))
        return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }
    /// What a line has to hold in one piece. "9:30 PM" has a space in it that never ends a line, and "take-away" can go on after its hyphen.
    static func parts(_ words: String) -> [String] {
        var all = [""]
        for letter in words {
            if letter.isWhitespace, !"\u{00A0}\u{202F}\u{2007}".contains(letter) { all.append("") } else { all[all.count - 1].append(letter); if "-\u{2013}".contains(letter) { all.append("") } }
        }
        return all.filter { !$0.isEmpty }
    }
}
#endif
