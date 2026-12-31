#if canImport(SwiftUI)
import SwiftUI

/// The coach's mark: one running shoe on the go. It's on everything that comes from the coach, and on nothing else.
/// It's painted in the color of the words beside it, and the laces are cut out, so it does on any ground.
public struct Shoe: View {
    let width: CGFloat
    public init(_ width: CGFloat) { self.width = width }
    public var body: some View {
        let size = width / Drawn.room.width
        ZStack {
            Drawing(outline: Drawn.shoe).fill()
            Drawing(outline: Drawn.laces).stroke(style: StrokeStyle(lineWidth: 1.5 * size, lineCap: .round)).blendMode(.destinationOut)
            Drawing(outline: Drawn.wind).stroke(style: StrokeStyle(lineWidth: 2.8 * size, lineCap: .round))
        }
        .compositingGroup().frame(width: width, height: Drawn.room.height * size).accessibilityHidden(true)
    }
}

/// The drawing, and how large it was drawn.
private enum Drawn {
    static let room = CGSize(width: 40, height: 26)
    static let shoe = Outline.path("M11.26 7.57C11.63 5.97 13.53 5.56 14.54 6.74C15.82 8.3 18.07 8.15 19.34 6.4C20.19 5.23 21.71 5.09 22.8 6.06L26.76 9.56C28.19 10.78 30.03 11.31 31.89 11.33C34.89 11.37 37.13 12.46 37.7 14.75L12.21 18.78C10.87 14.86 10.46 11 11.26 7.57ZM12.18 20.54L38.17 16.43C38.74 18.71 37.76 20.31 35.64 20.65L15.59 23.82C13.68 24.13 12.46 22.98 12.18 20.54Z")
    static let laces = Outline.path("M21.46 11.33L23.98 8.35M24.29 13.56L26.82 10.58")
    static let wind = Outline.path("M1.7 11.5L7.7 11.5M4 18.5L8 18.5M3 4.8L8.5 6.6")
}
private struct Drawing: Shape {
    let outline: Path
    func path(in rect: CGRect) -> Path { outline.applying(CGAffineTransform(scaleX: rect.width / Drawn.room.width, y: rect.height / Drawn.room.height)) }
}
#endif
