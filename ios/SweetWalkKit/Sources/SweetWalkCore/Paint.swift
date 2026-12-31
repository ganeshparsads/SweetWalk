import Foundation

/// Two colors per sign, never three. Letters, price, sentence and button all use `paint` on `ground`.
public struct Paint: Equatable, Hashable, Codable, Sendable {
    public var name: String
    public var ground: UInt32
    public var paint: UInt32
    public init(name: String, ground: UInt32, paint: UInt32) { self.name = name; self.ground = ground; self.paint = paint }

    // Every color is called by what it does. DESIGN.md says where each one goes, and why there are no others.

    /// Every page, and with it the logo's two colors.
    public static let page = Paint(name: "Page", ground: 0x4A1036, paint: 0xFFB36B)
    /// The one bright block on a page, the main button, and what's picked.
    public static let block = Paint(name: "Block", ground: 0xFFB36B, paint: 0x4A1036)
    /// A part of a page: rows, what isn't picked, and a button that can't be pressed yet.
    public static let box = Paint(name: "Box", ground: 0x6E2752, paint: 0xFFB36B)
    /// Comes up over a page that stays in sight.
    public static let panel = Paint(name: "Panel", ground: 0x2E0F24, paint: 0xFFB36B)
    /// The page after a walk, and no other.
    public static let afterAWalk = Paint(name: "After a walk", ground: 0xFFEBC2, paint: 0x4A1036)
    /// For what can't be taken back, and a helper that was stopped. The words aren't peach, because that's too close to red to read.
    public static let stop = Paint(name: "Stop", ground: 0xBD2C19, paint: 0xFFEBC2)
    /// Goals that aren't picked, a shade to a row.
    public static let goalRows = [Paint(name: "First goals", ground: 0x5E1C46, paint: 0xFFB36B), Paint(name: "Second goals", ground: 0x6E2752, paint: 0xFFB36B), Paint(name: "Third goals", ground: 0x7F3763, paint: 0xFFB36B)]

    /// The app's own pair, for the logo and the icon.
    public static let brand = page

    /// The pairs that boards and cards are painted in. The first with a ground is the one that `of(board:)` finds.
    public static let all = [page, block, box, panel, afterAWalk, stop] + Purpose.allCases.map(\.paint)

    /// The same two colors the other way round.
    public var turned: Paint { Paint(name: name, ground: paint, paint: ground) }

    /// A part of a page: a quiet box on a plum one, and the page's own two colors turned over on any other.
    public var part: Paint { switch self { case .page, .panel: .box; case .box: .page; default: turned } }

    /// The pair a board is painted in, by the color it's painted on. Whatever lies over the boards goes by that, and they needn't say more about themselves.
    public static func of(board ground: UInt32) -> Paint { (all + all.map(\.turned)).first { $0.ground == ground } ?? .brand }

    /// Something small on a page of its own color would disappear, so it's printed the other way round.
    public func against(_ page: Paint) -> Paint { ground == page.ground ? turned : self }
    /// A card has to stand out from the board it lies on, even where both are dark. If it doesn't, it's turned over too.
    public func standing(on board: Paint) -> Paint { Self.contrast(ground, board.ground) < 1.3 ? turned : self }

    /// What's behind the words of a button that can't be pressed yet: soft plum on a page, and anywhere else the ground with a quarter of the paint in it. The words stay in the paint, so they can still be read.
    public var faded: UInt32 {
        self == .page ? Self.box.ground : [16, 8, 0].reduce(0) { all, shift in
            let under = Double(ground >> shift & 255), over = Double(paint >> shift & 255)
            return all | UInt32((under + (over - under) / 4).rounded()) << UInt32(shift)
        }
    }

    /// What a filled button turns to under a finger: a shade deeper. Peach has a shade of its own in DESIGN.md.
    public static func pressed(_ hex: UInt32) -> UInt32 {
        hex == block.ground ? 0xE89A4F : [16, 8, 0].reduce(0) { $0 | UInt32((Double(hex >> $1 & 255) * 0.9).rounded()) << UInt32($1) }
    }

    /// WCAG contrast ratio between the two colors.
    public var contrast: Double { Self.contrast(ground, paint) }
    public static func contrast(_ one: UInt32, _ other: UInt32) -> Double {
        let a = luminance(one), b = luminance(other)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
    /// Whether dark letters are the ones to read on it.
    public static func isLight(_ hex: UInt32) -> Bool { luminance(hex) > 0.3 }
    public static func luminance(_ hex: UInt32) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let v = Double(hex >> shift & 255) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }
}
