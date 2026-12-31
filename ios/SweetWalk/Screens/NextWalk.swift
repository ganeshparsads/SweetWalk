import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// What's planned, in one slim line over the question. With one it says where to and when, and opens that. With several it says how many there are and which is next, and opens the list.
/// It's never more than that line, so Home is always about where to go now.
struct NextWalk: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    @Environment(\.openPlan) private var open
    var body: some View {
        let plans = model.stall.plans
        if let next = plans.first {
            let line = model.words.strip(plans, now: model.now)
            SmallCard(minutes: next.minutes, paint: next.paint, name: line.title, detail: line.detail, isCoached: next.isCoached == true) { if plans.count > 1 { pages.wrappedValue.append(.planned) } else { open(next.id, nil) } }.accessibilityValue(say("\(next.minutes) minutes"))
        }
    }
}

/// Everything that's coming up, day by day. Each opens on its own board, and calling one off leaves the others as they are. One that was planned for them can be another one with a tap, or off.
struct PlannedPage: View {
    let model: StallModel
    @Environment(\.goHome) private var goHome
    @Environment(\.openPlan) private var open
    var body: some View {
        let days = model.words.byDay(model.stall.plans, now: model.now)
        LongBoard(spacing: 20) {
            PageTitle(say("PLANNED"))
            if days.isEmpty { Text(say("Nothing planned right now.")).sentence() }
            ForEach(days, id: \.name) { day in
                VStack(alignment: .leading, spacing: 10) {
                    Text(day.name).heading()
                    ForEach(day.walks) { o in
                        if o.isPlanned == true { LinedWalk(outing: o, model: model) }
                        else { SmallCard(minutes: o.minutes, paint: o.paint, name: o.spot.name, detail: model.words.outAndBack(o), isCoached: o.isCoached == true) { open(o.id, nil) }.accessibilityValue(say("\(o.minutes) minutes")) }
                    }
                }
            }
            // For whoever has their walks planned: what became of the other days, one yes for all there is to get ready, and how often.
            if model.stall.isPlannedFor(now: model.now) { AroundTheWeek(model: model) }
            if let goHome { Button(say("Plan another walk"), action: goHome).buttonStyle(PaintedButton()) }
        }
        .environment(\.paint, .page)
    }
}
