#if canImport(SwiftUI)
import SweetWalkCore
import SwiftUI

/// A produce label: what happened, a mark on the rim for every minute it took, and the day where fruit has its number.
public struct StickerLabel: View {
    let sticker: Sticker, number: String, paint: Paint
    /// On a page in its own colors it would disappear, so there it's the other way round.
    public init(_ sticker: Sticker, number: String, on page: Paint) { self.sticker = sticker; self.number = number; paint = sticker.paint.against(page) }

    public var body: some View {
        GeometryReader { space in
            let size = min(space.size.width, space.size.height), wide = size * 0.6
            let plan = Board.plan([sticker.label], width: wide, height: size * 0.36, priced: false), tall = Board(plan, width: wide, height: size * 0.36).height
            ZStack {
                Circle().fill(paint.groundColor)
                Rim(minutes: sticker.minutes)
                VStack(spacing: size * 0.055) {
                    SignShape(plan).frame(width: wide, height: tall)
                    PaintedText(number, cap: size * 0.062, stretch: 0.5)
                }
            }
            .foregroundStyle(paint.paintColor)
            .frame(width: size, height: size)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement().accessibilityLabel(sticker.label.lowercased().capitalizedFirst)
    }
}

/// Somebody's word for a walk as a label like those: a mark on the rim for every minute, and no number.
public struct WordLabel: View {
    let lines: [String], minutes: Int, paint: Paint
    public init(_ lines: [String], minutes: Int, paint: Paint) { self.lines = lines; self.minutes = minutes; self.paint = paint }
    public var body: some View {
        GeometryReader { space in
            let size = min(space.size.width, space.size.height), wide = size * 0.6, plan = Board.Plan(lines: lines), board = Board(plan, width: wide, height: size * 0.36)
            ZStack {
                Circle().fill(paint.groundColor)
                Rim(minutes: minutes)
                SignShape(plan).frame(width: wide, height: size * 0.36).offset(y: (size * 0.36 - board.height - board.tail) / 2)
            }
            .foregroundStyle(paint.paintColor)
            .frame(width: size, height: size)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// The place of a label that hasn't come yet: the same shape in one flat tone of the page, with its name on it and no date.
public struct LabelPlace: View {
    let kind: LabelKind, page: Paint
    public init(_ kind: LabelKind, on page: Paint) { self.kind = kind; self.page = page }
    public var body: some View {
        GeometryReader { space in
            let size = min(space.size.width, space.size.height), wide = size * 0.6
            let plan = Board.plan([kind.label], width: wide, height: size * 0.36, priced: false), tall = Board(plan, width: wide, height: size * 0.36).height
            ZStack {
                Circle().fill(page.groundColor.mix(with: page.paintColor, by: 0.17))
                Group { Rim(minutes: LabelKind.marks); SignShape(plan).frame(width: wide, height: tall) }.foregroundStyle(page.groundColor.mix(with: page.paintColor, by: 0.66))
            }
            .frame(width: size, height: size)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement().accessibilityLabel(kind.label.lowercased().capitalizedFirst)
    }
}

/// A ray for every minute, in a ring just inside the edge: the same rays as round a number, only shorter.
struct Rim: Shape {
    let minutes: Int
    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height); var path = Path()
        for ray in Burst.round(minutes, size: size, inner: 0.81, outer: 0.95, short: 0.72, thick: 0.24) { path.addRay(ray) }
        return path.offsetBy(dx: rect.midX - size / 2, dy: rect.midY - size / 2)
    }
}
#endif
