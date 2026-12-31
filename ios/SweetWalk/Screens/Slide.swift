import SweetWalkCore
import SwiftUI

/// Any number somebody picks, or a stretch between two of them: the switch of the app, drawn out long. A thick track in the two colors of the board, a round handle at each end of what's picked, and the number painted large above it.
/// A finger goes in steps, and a tap on the number lets them type any other. What can come of either is worked out in `Scale`.
struct Slide: View {
    /// What's written about one end of it.
    private struct Name { let end: Scale.End, label: String, over: String?; var aside: String?, after: String? }
    private let scale: Scale, both: ClosedRange<Int>, names: [Name]
    private let shown: (Int) -> String, counts: (String, Int) -> Int?, keep: (ClosedRange<Int>) -> Void
    /// Something else on the board says what it comes to, so each step is kept as it's made.
    private var isLive = false
    /// Where it is under a finger. It's only kept once they let go.
    @State private var moving: ClosedRange<Int>?
    @State private var held: (end: Scale.End, by: CGFloat)?
    /// The end they're typing a number for, and where both were before that. Halfway through a number the other end may have to make room, and this way it goes back.
    @State private var typing: (end: Scale.End, from: ClosedRange<Int>)?
    /// From one end of the track to the other.
    @State private var wide: CGFloat = 0
    @Environment(\.paint) private var paint
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.isPicture) private var isPicture
    /// How thick the track is, and the letters of the number over it.
    private var thick: CGFloat = 44, large = Font.system(.title, design: .rounded, weight: .black)
    private static let gap: CGFloat = 6

    /// One end, for "up to so many". `over` begins the sentence that the number ends, and stands above it. `aside` says whose number that is, as long as it isn't one they've picked.
    init(_ label: String, _ scale: Scale, at value: Int, over: String? = nil, aside: String? = nil, shown: @escaping (Int) -> String, typed counts: @escaping (String) -> Int?, keep: @escaping (Int) -> Void) {
        self.scale = scale; both = scale.all.lowerBound...scale.within(value); names = [Name(end: .last, label: label, over: over, aside: aside)]
        self.shown = shown; self.counts = { typed, _ in counts(typed) }; self.keep = { keep($0.upperBound) }
    }
    /// One end as well, for "from this on". It's filled from there to the other side. `after` goes on where the number stops, in smaller letters. Where it's what the board is about, the number and the track are larger.
    init(from label: String, _ scale: Scale, at value: Int, after: String, large: Font, thick: CGFloat, shown: @escaping (Int) -> String, typed counts: @escaping (_ typed: String, _ was: Int) -> Int?, live keep: @escaping (Int) -> Void) {
        self.scale = scale; both = scale.within(value)...scale.all.upperBound; names = [Name(end: .first, label: label, over: nil, after: after)]
        self.shown = shown; self.counts = counts; self.keep = { keep($0.lowerBound) }; isLive = true; self.large = large; self.thick = thick
    }
    /// Two ends, for "from here to there". Each has a word of its own over it.
    init(from first: String, to last: String, _ scale: Scale, between both: ClosedRange<Int>, shown: @escaping (Int) -> String, typed counts: @escaping (_ typed: String, _ was: Int) -> Int?, keep: @escaping (ClosedRange<Int>) -> Void) {
        self.scale = scale; self.both = scale.within(both.lowerBound)...scale.within(both.upperBound); names = [Name(end: .first, label: first, over: first), Name(end: .last, label: last, over: last)]
        self.shown = shown; self.counts = counts; self.keep = keep
    }

    private var now: ClosedRange<Int> { moving ?? both }
    private var hasTwo: Bool { names.count > 1 }
    private func has(_ end: Scale.End) -> Bool { names.contains { $0.end == end } }
    private func value(_ end: Scale.End, of both: ClosedRange<Int>? = nil) -> Int { let both = both ?? now; return end == .first ? both.lowerBound : both.upperBound }

    var body: some View {
        VStack(alignment: .leading, spacing: Self.gap) {
            // One over the other when the words are too large to share a line.
            let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .bottom, spacing: 12))
            layout { ForEach(names, id: \.label) { number($0) } }
            track
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { wide = $0 }
        .sensoryFeedback(.selection, trigger: now) { _, _ in !isPicture }
    }

    // MARK: The number

    private func number(_ name: Name) -> some View {
        let isRight = hasTwo && name.end == .last && !size.isAccessibilitySize
        return VStack(alignment: isRight ? .trailing : .leading, spacing: 0) {
            if let over = name.over {
                let line = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
                line {
                    Text(over).font(.system(.callout, design: .rounded, weight: .bold)).accessibilityHidden(over == name.label)
                    // Whoever listens hears it with the number.
                    if let aside = name.aside, moving == nil { Text(aside).font(.system(.callout, design: .rounded, weight: .medium)).multilineTextAlignment(size.isAccessibilitySize ? .leading : .trailing).frame(maxWidth: .infinity, alignment: size.isAccessibilitySize ? .leading : .trailing).accessibilityHidden(true) }
                }
            }
            if let typing, typing.end == name.end {
                NumberField(label: name.label, each: { put($0, at: name.end, of: typing.from) }) { if self.typing?.end == name.end { self.typing = nil } }
                    .staysAboveTheKeyboard(name.label, while: "")
            } else {
                Button { typing = (name.end, both) } label: {
                    // The pencil says that the number can be typed as well. It's part of the same button.
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        // In very large letters what comes after it has a line of its own.
                        let line = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
                        line {
                            Text(shown(value(name.end))).font(large).multilineTextAlignment(isRight ? .trailing : .leading)
                                .lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                            if let after = name.after { Text(after).font(.system(.callout, design: .rounded, weight: .bold)).lineLimit(size.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true) }
                        }
                        Image(systemName: "pencil").font(.system(.callout, design: .rounded, weight: .black)).accessibilityHidden(true)
                    }
                    .atLeast(44, minWidth: 44, alignment: isRight ? .trailing : .leading).contentShape(.rect)
                }
                .buttonStyle(.plain)
                // One thing for VoiceOver: what it's called, what it's on, and a swipe up or down that moves it. The track under it belongs to it, from one end to the other where it's the only one on it, so a finger that feels its way over that finds it as well.
                .contentShape(.accessibility, Below(more: size.isAccessibilitySize && hasTwo && name.end == .first ? 0 : Self.gap + thick, wide: hasTwo ? 0 : wide))
                // A tap by its name is meant for the number. The middle of all that is on the track, and there a tap would only move it.
                .accessibilityActivationPoint(UnitPoint(x: 0.1, y: 0.25))
                .accessibilityLabel(name.label).accessibilityValue([shown(value(name.end)), name.aside].compactMap(\.self).joined(separator: ", ")).accessibilityHint(say("Type a number"))
                .accessibilityAdjustableAction { way in
                    guard way == .increment || way == .decrement else { return }
                    move(scale.put(name.end, of: both, at: scale.next(to: value(name.end), isUp: way == .increment)))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: isRight ? .trailing : .leading)
    }
    /// Every letter counts at once, so whoever goes on without pressing Done has said it as well. Nothing at all leaves it where it was.
    private func put(_ typed: String, at end: Scale.End, of from: ClosedRange<Int>) { move(counts(typed, value(end, of: from)).map { scale.put(end, of: from, at: $0, isTyped: true) } ?? from) }
    private struct Below: Shape { let more, wide: CGFloat; func path(in rect: CGRect) -> Path { Path(CGRect(x: rect.minX, y: rect.minY, width: max(rect.width, wide), height: rect.height + more)) } }

    // MARK: The track

    private var track: some View {
        GeometryReader { space in
            let wide = space.size.width, from = has(.first) ? center(.first, wide) - thick / 2 : 0, to = has(.last) ? center(.last, wide) + thick / 2 : wide
            ZStack(alignment: .leading) {
                Capsule().fill(paint.paintColor.opacity(0.25))
                Capsule().fill(paint.paintColor)
                    .overlay(alignment: .leading) { if hasTwo { handle } else if has(.first) { handle.landing("handle") } }
                    .overlay(alignment: .trailing) { if has(.last) { handle.landing("handle") } }
                    .frame(width: max(thick, to - from)).offset(x: from)
            }
            .contentShape(.capsule)
            .gesture(Sideways { x in slide(to: x, wide) } ends: { held = nil; if let moving { move(moving) }; moving = nil })
            .onTapGesture { spot in let end = closest(to: spot.x, wide); move(scale.put(end, of: both, at: scale.value(at: share(of: spot.x, end, wide)))) }
        }
        .frame(height: thick).accessibilityHidden(true)
    }
    private var handle: some View { Circle().fill(paint.groundColor).padding(9).frame(width: thick, height: thick) }

    /// Two handles never lie on top of each other, however close the numbers are: the second one's way begins where the first one ends.
    private func way(_ wide: CGFloat) -> CGFloat { max(1, wide - thick * CGFloat(names.count)) }
    private func center(_ end: Scale.End, _ wide: CGFloat) -> CGFloat { scale.share(of: value(end)) * way(wide) + thick * (hasTwo && end == .last ? 1.5 : 0.5) }
    private func share(of x: CGFloat, _ end: Scale.End, _ wide: CGFloat) -> Double { (x - thick * (hasTwo && end == .last ? 1.5 : 0.5)) / way(wide) }
    private func closest(to x: CGFloat, _ wide: CGFloat) -> Scale.End { hasTwo ? x < (center(.first, wide) + center(.last, wide)) / 2 ? .first : .last : names[0].end }
    /// A handle keeps its distance to the finger that moves it, so nothing jumps when they take hold beside it.
    private func slide(to x: CGFloat, _ wide: CGFloat) {
        if held == nil { let end = closest(to: x, wide); held = (end, x - center(end, wide)) }
        guard let held else { return }
        moving = scale.put(held.end, of: now, at: scale.value(at: share(of: x - held.by, held.end, wide)))
        if isLive, let moving, moving != both { keep(moving) }
    }
    private func move(_ new: ClosedRange<Int>) { if new != both { withAnimation(.quick) { keep(new) } } }
}

/// Where the number was, while they type another one.
private struct NumberField: View {
    let label: String, each: (String) -> Void, done: () -> Void
    @State private var typed = ""
    @FocusState private var isTyping: Bool
    @Environment(\.paint) private var paint
    @Environment(\.begins) private var begins
    var body: some View {
        TextField(label, text: $typed)
            .font(.system(.title, design: .rounded, weight: .black)).focused($isTyping).submitLabel(.done)
            // The plain number pad has no key to say that they're done, and no colon for half past seven.
            .keyboardType(.numbersAndPunctuation).autocorrectionDisabled().accessibilityLabel(label)
            .padding(.horizontal, 16).atLeast(44, maxWidth: 180)
            .overlay { Capsule().strokeBorder(paint.paintColor, lineWidth: 2) }.tint(paint.paintColor)
            .onAppear { isTyping = true }
            .onChange(of: typed) { each(typed) }
            .onChange(of: isTyping) { if isTyping { begins?() } else { done() } }
            .onSubmit { isTyping = false }
    }
}

/// A finger that goes sideways. One that goes up or down is moving the page, as it does everywhere else.
/// Which of the two it is goes by the way it has come and not by a single moment, because a finger on its way up often begins with a little to the side.
struct Sideways: UIGestureRecognizerRepresentable {
    /// Where it is by now, and how far it has gone, from the left edge of whatever this is on.
    let moves: (CGFloat) -> Void, ends: () -> Void
    init(_ moves: @escaping (CGFloat) -> Void, ends: @escaping () -> Void) { self.moves = moves; self.ends = ends }

    /// What a finger is up to, as far as it has gone.
    struct Way {
        /// How far it has to go before it moves anything. iOS takes 10 pt before it calls it a drag at all.
        private static let sure: CGFloat = 24
        /// Where it was when iOS called it a drag, and how far to the side it had come by then.
        private var first: (at: CGFloat, gone: CGFloat)?
        private(set) var holds = false
        /// It has gone this far by now, and `at` is where it is. What comes back are the places to move to: none while it isn't sure, and nil once it has turned up or down.
        /// The first of them is where the drag began, so waiting costs a finger nothing, and nothing can move farther than the finger did.
        mutating func goes(_ gone: CGPoint, at: CGFloat) -> [CGFloat]? {
            let first = self.first ?? (at: at, gone: gone.x); self.first = first
            let now = first.at + gone.x - first.gone; if holds { return [now] }
            guard hypot(gone.x, gone.y) >= Self.sure else { return [] }
            guard abs(gone.x) > abs(gone.y) else { return nil }
            holds = true; return [first.at, now]
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        fileprivate var way = Way()
        func gestureRecognizerShouldBegin(_ finger: UIGestureRecognizer) -> Bool {
            guard let finger = finger as? UIPanGestureRecognizer else { return true }
            let speed = finger.velocity(in: finger.view), gone = finger.translation(in: finger.view); return abs(speed.x) > abs(speed.y) && abs(gone.x) >= abs(gone.y)
        }
    }
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }
    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let finger = UIPanGestureRecognizer(); finger.delegate = context.coordinator; finger.maximumNumberOfTouches = 1; return finger
    }
    func handleUIGestureRecognizerAction(_ finger: UIPanGestureRecognizer, context: Context) {
        let its = context.coordinator
        switch finger.state {
        case .began, .changed:
            // Off and on again lets go of it, and until it's lifted it moves nothing any more.
            guard let all = its.way.goes(finger.translation(in: finger.view), at: context.converter.localLocation.x) else { finger.isEnabled = false; finger.isEnabled = true; return }
            all.forEach(moves)
        case .ended, .cancelled, .failed: let held = its.way.holds; its.way = Way(); if held { ends() }
        default: break
        }
    }
}
