import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// The newest three on their own page, or the places of the first three. A tap opens the rest.
struct LabelsGlance: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let all = model.labels, newest = Array(all.suffix(3).reversed())
        Button { pages.wrappedValue.append(.labels) } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(say("My labels")).font(.system(.body, design: .rounded, weight: .heavy))
                    if all.isEmpty { Text(say("None yet")).font(.system(.subheadline, design: .rounded, weight: .semibold)) }
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !type.isAccessibilitySize { ForEach(newest) { StickerLabel($0, number: $0.number(model.calendar), on: .box).frame(width: 44, height: 44) } }
                Image(systemName: "chevron.right").font(.system(.body, weight: .black)).padding(.leading, 6)
            }
            .modifier(InARow()).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel(say("My labels")).accessibilityValue(all.isEmpty ? say("None yet") : "\(all.count)")
    }
}

/// All thirteen kinds, each in its own place from the start. One that hasn't come yet is there in a flat tone, and a tap on any of them says what it's for.
struct LabelsPage: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        LongBoard(spacing: 18) {
            PageTitle(say("MY LABELS"))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: type.isAccessibilitySize ? 2 : 3), spacing: 16) {
                ForEach(model.stall.labels(calendar: model.calendar, degrees: model.degrees), id: \.kind) { kind, got in
                    Button { pages.wrappedValue.append(.label(kind)) } label: {
                        if let newest = got.first { StickerLabel(newest, number: newest.number(model.calendar), on: .page) } else { LabelPlace(kind, on: .page) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(got.isEmpty ? say("\(kind.label.lowercased().capitalizedFirst), not yet") : (got[0].label.lowercased().capitalizedFirst))
                }
            }
        }
        .environment(\.paint, .page)
    }
}

/// One of them, as large as the board: what it was for, or how it comes.
struct LabelPage: View {
    let kind: LabelKind, model: StallModel
    var body: some View {
        let got = model.stall.labels(calendar: model.calendar, degrees: model.degrees).first { $0.kind == kind }?.got ?? []
        Hoarding {
            ZStack {
                if let newest = got.first { StickerLabel(newest, number: newest.number(model.calendar), on: .page).rotationEffect(.degrees(-8)).padding(20).background { GeometryReader { space in LabelRays(label: min(space.size.width, space.size.height)).position(x: space.size.width / 2, y: space.size.height / 2) } } } else { LabelPlace(kind, on: .page).padding(20) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } panel: {
            VStack(alignment: .leading, spacing: 14) {
                if got.isEmpty { Text(kind.comes(model.degrees)).sentence() }
                else { ForEach(got) { label in VStack(alignment: .leading, spacing: 2) { Text(label.label.lowercased().capitalizedFirst).heading(); Text(label.story).sentence() } } }
            }
            .padding(.bottom, 24)
        }
        .environment(\.paint, .page)
    }
}

/// What the walk that's just over turned out to be good for, besides the walk. Nobody hears about it beforehand, and it comes up once.
struct NewLabelsPage: View {
    let model: StallModel
    /// Three at most, so that each is large enough to read. Any others are with the rest. They're kept here, because the page is still leaving when they've been seen.
    @State private var labels: [Sticker]
    /// See `Cheer`.
    @State private var plays = true
    /// Where the middle of the labels is, and the foot of the button. The rays end behind that, or two of them came out again under it.
    @State private var middle: CGFloat = 0
    @State private var foot: CGFloat = 0
    @Environment(\.pages) private var pages
    @Environment(\.calm) private var calm
    @Environment(\.at) private var at
    @Environment(\.accessibilityVoiceOverEnabled) private var isHeard
    init(model: StallModel) { self.model = model; _labels = State(initialValue: model.newLabels.suffix(3)) }

    var body: some View {
        Group { if plays, !calm, !isHeard { if let at { board(at) } else { Plays { plays = false } content: { board($0) } } } else { board(1) } }
            .environment(\.paint, .page)
            .simultaneousGesture(TapGesture().onEnded { plays = false; model.hush(.label) }, isEnabled: plays)
            .onAppear { model.chime(.label) }
    }
    private func board(_ share: Double) -> some View {
        let settled = Cheer.settled(share)
        return Hoarding {
            GeometryReader { space in
                let size = min(space.size.width, space.size.height) * (labels.count > 1 ? 0.62 : 0.88)
                ZStack {
                    LabelRays(label: size * (labels.count > 1 ? 0.6 : 1), share: share, floor: foot > middle ? foot - middle : nil)
                    ForEach(Array(labels.enumerated()), id: \.element.id) { i, label in
                        // Pressed on by a thumb, one after the other.
                        let pressed = Cheer.part(share, from: 0.05 * Double(i), to: 0.14 + 0.05 * Double(i))
                        StickerLabel(label, number: label.number(model.calendar), on: .page).frame(width: size, height: size)
                            .rotationEffect(.degrees([-7, 6, -3][i])).scaleEffect(1.35 - 0.35 * pressed).opacity(pressed)
                            .offset(Self.place(i, of: labels.count, size))
                    }
                }
                .frame(width: space.size.width, height: space.size.height)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { middle = $0 }
            }
        } panel: {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    PageTitle(labels.count > 1 ? say("NEW LABELS") : say("A NEW LABEL"))
                    ForEach(labels) { Text($0.story).sentence() }
                }
                VStack(spacing: 4) {
                    Button(say("Nice")) { model.sawLabels() }.buttonStyle(PaintedButton()).onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { foot = $0 }
                    Button(say("See all my labels")) { model.sawLabels(); pages.wrappedValue.append(.labels) }.buttonStyle(PlainButton())
                }
            }
            .opacity(settled)
        }
    }
    /// Where each goes, from the middle, so that no two hide each other's words.
    private static func place(_ i: Int, of count: Int, _ size: CGFloat) -> CGSize {
        let spots: [(Double, Double)] = switch count { case 1: [(0, 0)]; case 2: [(-0.28, -0.26), (0.28, 0.26)]; default: [(-0.32, -0.3), (0.34, -0.06), (-0.16, 0.34)] }
        return CGSize(width: spots[i].0 * size, height: spots[i].1 * size)
    }
}
