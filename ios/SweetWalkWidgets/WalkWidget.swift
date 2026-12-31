import ActivityKit
import SweetWalkCore
import SweetWalkDesign
import SwiftUI
import WidgetKit

@main struct SweetWalkWidgets: WidgetBundle {
    var body: some Widget { WalkWidget() }
}

/// The walk on the lock screen: what you're walking for, and its price being paid off a minute at a time.
struct WalkWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WalkAttributes.self) { walk in
            let a = walk.attributes
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(a.words).font(.system(.title2, design: .rounded, weight: .black)).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 12)
                    Left(walk: walk).font(.system(.title2, design: .rounded, weight: .black))
                }
                Marks(walk: walk).frame(height: 30)
                Text(walk.isStale ? a.late : a.coming).font(.system(.subheadline, design: .rounded, weight: .semibold)).lineLimit(1)
                if let line = walk.state.line { Text(line).font(.system(.headline, design: .rounded, weight: .black)).lineLimit(1).minimumScaleFactor(0.7) }
            }
            .padding(18)
            .foregroundStyle(Color(hex: a.paint))
            .activityBackgroundTint(Color(hex: a.ground))
            .activitySystemActionForegroundColor(Color(hex: a.paint))
        } dynamicIsland: { walk in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text(walk.attributes.words).font(.system(.headline, design: .rounded, weight: .black)).lineLimit(1) }
                DynamicIslandExpandedRegion(.trailing) { Left(walk: walk).font(.system(.headline, design: .rounded, weight: .black)) }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Marks(walk: walk).frame(height: 22)
                        if let line = walk.state.line { Text(line).font(.system(.headline, design: .rounded, weight: .black)).lineLimit(1).minimumScaleFactor(0.7) }
                    }
                }
            } compactLeading: {
                LogoShape(.alone).frame(width: 20, height: 20).foregroundStyle(tint(walk))
            } compactTrailing: {
                Left(walk: walk).font(.system(.caption, design: .rounded, weight: .bold)).frame(maxWidth: 44).foregroundStyle(tint(walk))
            } minimal: {
                LogoShape(.alone).frame(width: 20, height: 20).foregroundStyle(tint(walk))
            }
            .keylineTint(tint(walk))
        }
    }
    /// The island is always black, so use whichever of the two colors is lighter.
    private func tint(_ walk: ActivityViewContext<WalkAttributes>) -> Color {
        let p = Paint(name: "", ground: walk.attributes.ground, paint: walk.attributes.paint)
        return Color(hex: Paint.luminance(p.ground) > Paint.luminance(p.paint) ? p.ground : p.paint)
    }
}

private struct Left: View {
    let walk: ActivityViewContext<WalkAttributes>
    private var span: ClosedRange<Date> { walk.state.start...max(walk.state.start, walk.state.end) }
    var body: some View {
        if walk.isStale { Text(walk.attributes.there) } else {
            // A running clock asks for all the room there is, and would cut the words short. No walk is longer than 40 minutes.
            Text("00:00").monospacedDigit().hidden().overlay(alignment: .trailing) {
                Text(timerInterval: span, countsDown: true).monospacedDigit().multilineTextAlignment(.trailing).lineLimit(1)
            }
        }
    }
}

/// The lock screen can't run our code every minute, so the system's own timer bar shows through the rays.
private struct Marks: View {
    let walk: ActivityViewContext<WalkAttributes>
    var body: some View {
        let marks = LineShape(minutes: walk.attributes.minutes), paint = Color(hex: walk.attributes.paint)
        ZStack {
            marks.opacity(0.3)
            if walk.isStale { marks } else {
                GeometryReader { space in
                    ProgressView(timerInterval: walk.state.start...max(walk.state.start, walk.state.end), countsDown: false, label: {}, currentValueLabel: {})
                        .progressViewStyle(.linear).tint(paint)
                        .scaleEffect(y: 14).frame(width: space.size.width, height: space.size.height)
                }
                .mask(marks)
            }
        }
        .accessibilityHidden(true)
    }
}
