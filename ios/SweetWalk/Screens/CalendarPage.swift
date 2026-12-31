import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// The month, with a square for every day: the walks they've been on and the ones they've planned, in their own colors. Under it is one of those days to look at and to tap, and that's today until they tap another.
/// Whatever else they have on is only there as a time, faded, and only if they've let the app see when they're busy. iOS asks about that the first time this page is up, if it hasn't yet.
struct CalendarPage: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    @State private var back: Int
    @State private var chosen: Date?
    @State private var explains = false
    init(model: StallModel, on day: Date? = nil) {
        self.model = model; _chosen = State(initialValue: day ?? model.now)
        func first(_ date: Date) -> Date { model.calendar.dateInterval(of: .month, for: date)?.start ?? date }
        _back = State(initialValue: day.flatMap { model.calendar.dateComponents([.month], from: first($0), to: first(model.now)).month } ?? 0)
    }
    private var month: Date { shifted(back) }
    private func shifted(_ months: Int) -> Date { model.calendar.date(byAdding: .month, value: -months, to: model.calendar.dateInterval(of: .month, for: model.now)?.start ?? model.now) ?? model.now }
    private func name(_ date: Date) -> String { model.words.month(date).capitalizedFirst }
    private func isChosen(_ day: Date) -> Bool { chosen.map { model.calendar.isDate(day, inSameDayAs: $0) } ?? false }
    /// There's nothing to see before the first walk, or after the last one that's planned. Tomorrow is always there.
    private var hasEarlier: Bool { model.stall.crate.map(\.when).min().map { $0 < month } ?? false }
    private var hasLater: Bool { back > 0 || [model.stall.plans.last?.leave, model.calendar.date(byAdding: .day, value: 1, to: model.now)].compactMap(\.self).contains { $0 >= shifted(back - 1) } }

    var body: some View {
        let days = model.streak.days, all = Week.month(of: month, calendar: model.calendar)
        LongBoard(spacing: 18) {
            PageTitle(name(month).uppercased(), spoken: month.formatted(.dateTime.month(.wide).year().locale(model.words.locale)))
            VStack(spacing: 8) {
                Weekdays()
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
                    ForEach(Array(all.enumerated()), id: \.offset) { i, day in
                        if let day { DayCell(day: day, kind: days[Stall.key(day, model.calendar)], model: model, isChosen: isChosen(day), gap: gap(i % 7)) { withAnimation(.quick) { chosen = day } } } else { Color.clear.aspectRatio(1, contentMode: .fit).accessibilityHidden(true) }
                    }
                }
                .padding(.vertical, -2.5)
            }
            .id(back).transition(.handover)
            if let chosen { ThatDay(day: chosen, model: model) { turnDay($0) }.id(Stall.key(chosen, model.calendar)).transition(.handover) } else { Text(say("One ray for every minute. Tap a day to see what's on it.")).sentence() }
            // Only where a day says FREE does anybody wonder what that is.
            if all.contains(where: { $0.map { days[Stall.key($0, model.calendar)] == .weather } ?? false }) { Text(say("Days the weather keeps you in are on us. They never use a pass.")).aside() }
            HStack {
                if hasEarlier { Button(name(shifted(back + 1))) { turn(1) } }
                Spacer()
                if hasLater { Button(name(shifted(back - 1))) { turn(-1) } }
            }
            .buttonStyle(PlainButton(wide: false))
            if !model.stall.plans.isEmpty || !model.stall.crate.isEmpty || !model.stall.missed.isEmpty { Button(say("See them as a list")) { pages.wrappedValue.append(.walks) }.buttonStyle(PlainButton()) }
        }
        .environment(\.paint, .page).environment(\.barKey) { explains = true }
        .modifier(Explains(isUp: $explains))
        // Whoever was set up before iOS asked on the way is asked here, once, with their day in front of them.
        .onChange(of: model.lets?.calendar, initial: true) { if $1 == .unasked { Task { await model.letItSee() } } }
    }
    private func turn(_ by: Int) { withAnimation(.quick) { back += by; chosen = back == 0 ? model.now : nil } }
    /// A swipe goes to the next day or the one before, and into the next month where that's where it is.
    private func turnDay(_ next: Bool) {
        guard let chosen, let to = model.calendar.date(byAdding: .day, value: next ? 1 : -1, to: chosen) else { return }
        let isSame = model.calendar.isDate(to, equalTo: chosen, toGranularity: .month); guard isSame || (next ? hasLater : hasEarlier) else { return }
        withAnimation(.quick) { if !isSame { back += next ? -1 : 1 }; self.chosen = to }
    }
    /// Seven days side by side are 42 points each on the smallest phone, which is too small for a finger. So each has a seventh of the gaps as well,
    /// and Monday still begins and Sunday still ends where the letters do.
    private func gap(_ weekday: Int) -> EdgeInsets { EdgeInsets(top: 2.5, leading: 5 * Double(weekday) / 7, bottom: 2.5, trailing: 5 * Double(6 - weekday) / 7) }
}

/// What the five colors mean, on a card over the month. A tap anywhere beside it puts it away.
private struct Explains: ViewModifier {
    @Binding var isUp: Bool
    func body(content: Content) -> some View {
        ZStack {
            content.isCovered(isUp).allowsHitTesting(!isUp).isAway(isUp)
            if isUp { ColorKey { isUp = false }.environment(\.hasBar, false).environment(\.barKey, nil).environment(\.goBack) { isUp = false }.transition(.handover) }
        }
        .animation(.quick, value: isUp)
    }
}
private struct ColorKey: View {
    let done: @MainActor () -> Void
    @Environment(\.accessibilityDifferentiateWithoutColor) private var needsSigns
    var body: some View {
        Raised(paint: .block, away: done) {
            Text(say("What the colors mean")).heading().accessibilityAddTraits(.isHeader)
            ForEach(Purpose.allCases, id: \.self) { kind in
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(kind.tile.groundColor).overlay { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Paint.block.paintColor, lineWidth: 2) }
                        .overlay { if needsSigns, let sign = kind.sign { Image(systemName: sign).font(.system(size: 15, weight: .bold)).foregroundStyle(kind.tile.paintColor) } }
                        .frame(width: 32, height: 32).accessibilityHidden(true)
                    Text(kind.called).font(.system(.body, design: .rounded, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                }
            }
            Button(say("Done"), action: done).buttonStyle(PaintedButton())
        }
    }
}

/// The day that's open, as large as it takes. What can be done with a walk is a tap away on it: one that's planned goes up on the board, and what's to be said about one that's been, or that didn't happen, is under the day.
private struct ThatDay: View {
    let day: Date, model: StallModel
    let turn: @MainActor (Bool) -> Void
    @State private var busy: [DateInterval] = []
    @State private var told: DayLine?
    @Environment(\.openPlan) private var openPlan
    @Environment(\.startIn) private var startIn
    @Environment(\.reveal) private var reveal
    private static let under = "told"
    /// What was read has to be read again when that changes, or once they've said that it may.
    private struct Known: Equatable { let taken: [DateInterval], lets: Lets? }
    var body: some View {
        let it = model.look(of: day, busy: busy), isComing = !it.open.isEmpty || day >= model.calendar.startOfDay(for: model.now)
        VStack(alignment: .leading, spacing: 14) {
            Text(model.words.date(day)).heading()
            if it.lines.isEmpty, !isComing { Text(say("Nothing on this day.")).sentence() } else { DayPicture(day: it, model: model, size: .large, start: startIn, opens: open).padding(.vertical, 8).modifier(TurnsDays(turn: turn)).steady(busy) }
            if let told {
                Group { switch told { case .been(let s): Been(walk: s, model: model); case .missed(let m) where model.stall.missed.contains(m): GoneBy(missed: m, model: model); default: EmptyView() } }.id(Self.under)
            }
            if isComing {
                WhatItSees(model: model, leadsOn: true)
                // Two days are as far ahead as it looks.
                if it.open.contains(where: { $0.when == nil }) { Whole(say("It looks for walks today and tomorrow."), .small) }
            }
        }
        .task(id: Known(taken: model.taken, lets: model.lets)) { busy = await model.busy(on: day) }
    }
    private func open(_ line: DayLine) {
        if case .coming(let o) = line { return openPlan(o.id, day) }
        withAnimation(.quick) { told = told == line ? nil : line }; reveal?(Self.under)
    }
}

/// Every walk there is: what's coming up, what has been, and what didn't happen.
struct WalksPage: View {
    let model: StallModel
    var body: some View {
        let stall = model.stall, plans = stall.plans, been = stall.been()
        LongBoard(spacing: 18) {
            PageTitle(say("MY WALKS"))
            if !plans.isEmpty { part(say("Coming up")) { ForEach(plans) { Planned(outing: $0, model: model) } } }
            if !been.isEmpty { part(say("Where you've been")) { ForEach(been) { Been(walk: $0, model: model) } } }
            if !stall.missed.isEmpty { part(say("Didn't happen")) { ForEach(stall.missed.reversed()) { GoneBy(missed: $0, model: model) } } }
            if plans.isEmpty, been.isEmpty, stall.missed.isEmpty { Text(say("Nothing here yet.")).sentence() }
        }
        .environment(\.paint, .page)
    }
    private func part(_ title: String, @ViewBuilder _ rows: () -> some View) -> some View { VStack(alignment: .leading, spacing: 10) { Text(title).heading(); rows() } }
}

extension EnvironmentValues {
    /// Puts one of the planned walks on the board. The day is the one that was open, for the way back.
    @Entry var openPlan: @MainActor (Outing.ID, Date?) -> Void = { _, _ in }
    /// Opens the two ways in for a gap they've tapped in their day.
    @Entry var startIn: @MainActor (OneDay.Open) -> Void = { _ in }
}

/// One that's planned. A tap puts it on today's board, with everything there is to do about it.
struct Planned: View {
    let outing: Outing, model: StallModel
    /// The day that's open in the calendar, if that's where its card is.
    var day: Date?
    @Environment(\.openPlan) private var open
    var body: some View {
        let o = outing, line = [model.words.card(o, now: model.now), model.words.agreed(model.run(for: o))].compactMap(\.self).joined(separator: ". ")
        SmallCard(minutes: o.minutes, paint: o.paint, name: model.words.title(o).capitalizedFirst, detail: line, isCoached: o.isCoached == true) { open(o.id, day) }.accessibilityLabel([model.words.spoken(o), line, o.isCoached == true ? say("From coach") : nil].aloud)
    }
}

/// One they've been on, in the colors of what it was for.
private struct Been: View {
    let walk: Stall.Slice, model: StallModel
    @Environment(\.paint) private var board
    var body: some View {
        let day = "\(model.words.date(walk.when)): \(walk.shout?.name ?? walk.words.capitalizedFirst)", what = say("\(model.words.earned(walk)), at \(walk.place).") + (walk.tookItsPlace == true ? walk.insteadOf.map { " " + say("Instead of \(Swap.said($0)).") } ?? "" : "") + (model.words.had(walk).map { " " + $0 } ?? "")
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) { Text(day).heading(); Text(what).sentence() }.frame(maxWidth: .infinity, alignment: .leading)
            if walk.isCoached == true { Shoe(36) }
        }
        .padding(20)
        .onCard(walk.purpose.paint.standing(on: board), corner: Corner.tile)
        .readsAsOne([day, what, walk.isCoached == true ? say("From coach") : nil], isHeading: true)
    }
}

/// One that didn't happen. Nobody's asked why, and one tap takes it out.
private struct GoneBy: View {
    let missed: Missed, model: StallModel
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            let what = model.words.title(missed.words, with: missed.with), when = model.words.missed(missed)
            VStack(alignment: .leading, spacing: 2) { Text(what).heading(); Text(when).sentence() }.readsAsOne([what, when], isHeading: true)
            Button(say("Take it out")) { withAnimation(.quick) { model.takeOut(missed.id) } }.buttonStyle(PlainButton(wide: false)).accessibilityLabel(say("Take out \(missed.words)"))
        }
    }
}
