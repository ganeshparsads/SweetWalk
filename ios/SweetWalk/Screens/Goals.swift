import SweetWalkCore
import SweetWalkDesign
import SwiftUI

struct GoalsPage: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    @State private var aims: Aims
    @State private var setting: Goal?
    init(model: StallModel) { self.model = model; _aims = State(initialValue: model.stall.aims) }
    var body: some View {
        LongBoard(spacing: 16) {
            GoalPicker(aims: $aims, setting: $setting)
            GoalButton(aims: aims) { model.aim(for: aims); _ = pages.wrappedValue.popLast() }.padding(.top, 6)
        }
        .environment(\.paint, .page)
        .modifier(SetsNumber(aims: $aims, setting: $setting))
    }
}

/// Up to three, each a little sign of its own with its number under it. The ones that are picked have a ring and a check. The number is a button whether it's picked or not, so nobody has to find out that it can be changed.
struct GoalPicker: View {
    @Binding var aims: Aims
    /// The one whose number is being set.
    @Binding var setting: Goal?
    @Environment(\.paint) private var page
    private var isFull: Bool { aims.isFull }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTitle(say("PICK A GOAL"))
            Text(say("Up to three. You set the weekly number.")).sentence()
            // The rings go round the tiles, so there has to be room for two of them between one and the next.
            Tiles(spacing: 16) { ForEach(Goal.allCases, id: \.self) { goal in tile(goal, on: aims.has(goal)) } }
        }
        .sensoryFeedback(.selection, trigger: aims)
    }
    private func tile(_ goal: Goal, on: Bool) -> some View {
        let isAway = isFull && !on, often = goal.often(aims.number(for: goal)), own = on ? Paint.block : goal.paint, paint = own.paintColor.opacity(isAway ? 0.6 : 1), ground = own.groundColor
        return VStack(spacing: 0) {
            Button { withAnimation(.quick) { aims.tap(goal) } } label: {
                TileSign(lines: goal.sign, most: 74).frame(maxWidth: .infinity, minHeight: 78).padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 10).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(goal.name).accessibilityValue(say("\(often) a week")).accessibilityAddTraits(on ? .isSelected : [])
            Button { withAnimation(.quick) { if !on { aims.tap(goal) }; setting = goal } } label: {
                HStack(spacing: 8) {
                    Text(often).font(.system(.body, design: .rounded, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.6)
                    Image(systemName: "pencil").font(.system(.callout, design: .rounded, weight: .black))
                }
                .foregroundStyle(ground).padding(.horizontal, 12).atLeast(44, maxWidth: .infinity).background(paint, in: .capsule).contentShape(.capsule)
            }
            .buttonStyle(.plain).padding(.horizontal, 12).padding(.bottom, 12)
            .accessibilityLabel(say("\(goal.name), \(often) a week. Change the number"))
        }
        .disabled(isAway)
        // With three picked the others can't be any more, and they can still be read.
        .foregroundStyle(paint)
        .background(ground, in: .rect(cornerRadius: Corner.tile, style: .continuous)).outlinedIfAsked(own, corner: Corner.tile)
        .overlay { if on { RoundedRectangle(cornerRadius: Corner.tile + 7, style: .continuous).strokeBorder(page.paintColor, lineWidth: 4).padding(-7).allowsHitTesting(false) } }
        .overlay(alignment: .topTrailing) {
            if on { Image(systemName: "checkmark").font(.system(.subheadline, design: .rounded, weight: .black)).foregroundStyle(page.groundColor).frame(width: 32, height: 32).dynamicTypeSize(.large).background(page.paintColor, in: .circle).offset(x: 9, y: -9).accessibilityHidden(true) }
        }
    }
}

/// The number of one of them comes up over the board it's on.
struct SetsNumber: ViewModifier {
    @Binding var aims: Aims
    @Binding var setting: Goal?
    func body(content: Content) -> some View {
        ZStack {
            content.isCovered(setting != nil).allowsHitTesting(setting == nil).isAway(setting != nil)
            if let goal = setting { HowMany(goal: goal, aims: $aims) { setting = nil }.environment(\.hasBar, false).environment(\.goBack) { setting = nil }.transition(.handover) }
        }
        .animation(.quick, value: setting)
    }
}
private struct HowMany: View {
    let goal: Goal
    @Binding var aims: Aims
    let done: @MainActor () -> Void
    var body: some View {
        Raised(away: done) {
            WideSign(lines: goal.sign, tallest: 0.42).accessibilityElement().accessibilityLabel(goal.name).accessibilityAddTraits(.isHeader)
            Slide(goal.asks, goal.scale, at: aims.number(for: goal), over: goal.asks, shown: goal.often, typed: goal.number(in:)) { aims.set(goal, to: $0) }
            Text(goal.means).aside()
            Button(say("Done"), action: done).buttonStyle(PaintedButton())
        }
    }
}

/// None is an answer too, and it doesn't ask for attention.
struct GoalButton: View {
    let aims: Aims
    let go: @MainActor () -> Void
    var body: some View {
        let count = aims.goals.count
        Button(count == 0 ? say("No goals for me") : count == 1 ? say("Set this goal") : say("Set these goals"), action: go).buttonStyle(PaintedButton(quiet: count == 0))
    }
}
