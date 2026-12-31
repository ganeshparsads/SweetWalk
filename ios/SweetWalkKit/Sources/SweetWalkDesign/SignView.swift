#if canImport(SwiftUI)
import SweetWalkCore
import SwiftUI

extension Color {
    public init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

extension Paint {
    public var groundColor: Color { Color(hex: ground) }
    public var paintColor: Color { Color(hex: paint) }
    public var fadedColor: Color { Color(hex: faded) }
    /// Whichever of its two colors stands out more on something else.
    public func ink(on other: Paint) -> Color { Self.contrast(ground, other.ground) >= Self.contrast(paint, other.ground) ? groundColor : paintColor }
}

/// A short word or number in the sign face, sized by the height of its letters.
public struct PaintedText: View {
    var text: String
    var cap: CGFloat
    var stretch: CGFloat
    public init(_ text: String, cap: CGFloat, stretch: CGFloat = 0.45) { self.text = text; self.cap = cap; self.stretch = stretch }

    public var body: some View {
        let outline = SignFace.outline(text, cap: cap, stretch: stretch), box = outline.boundingBoxOfPath
        Path(outline)
            .applying(CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -box.minX, ty: box.maxY))
            .frame(width: box.width, height: box.height)
            .accessibilityHidden(true)
    }
}
#endif
