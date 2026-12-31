import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// The last look before a yes to an order, and what to say at the counter. Alex has drawn what a new price looks like, and what to show at the counter. All of them are made of what every board has: the letters, one card, and one solid button.

/// What it is, what it comes to, when it's ready, who takes the money, and until when it can be called off. The plan's button leads here, and nothing but the solid button here says yes.
/// A price that has changed since a yes is the same board once more. The letters say so, and the old price is crossed out on the ticket. Then it takes the board by itself, and `isAgain` is true.
struct LastLookBoard: View {
    let model: StallModel
    var isAgain = false
    /// How many of it. Nil until they've picked a number.
    @State private var many: Int?
    /// What else is on the menu is one tap away, so whoever wants what's on the ticket has nothing more to read.
    @State private var isPicking = false
    /// They've answered. The board stays the way it was then, while the next one goes up over it.
    @State private var answered: Shown?
    /// How tall what's to be read is, and how much there is for all of it. The first is never less than this, so on a small phone nothing jumps once it's been measured.
    @State private var tall: CGFloat = 400
    @State private var room: CGFloat = .infinity
    @Environment(\.pages) private var pages
    @Environment(\.paint) private var paint
    @Environment(\.dynamicTypeSize) private var type

    static let paint = Paint.page

    /// All there is on it, taken from one moment.
    fileprivate struct Shown { let says: Words.LastLook, deal: Deal, isAsking: Bool, howMany: ClosedRange<Int>, others: [PlaceCard.Dish] }
    private var shown: Shown? {
        guard let run = model.stall.run, let look = model.shows(of: many) else { return nil }
        return Shown(says: model.words.lastLook(look.deal, run, week: model.stall.rules.week, left: model.stall.left(before: look.deal), arrive: model.isThereAt), deal: look.deal, isAsking: look.isAsking,
                     howMany: look.isAsking ? 1...1 : model.stall.howMany, others: isAgain ? [] : model.otherDishes)
    }
    /// The plan isn't up any more, or they've said yes already. Then there's nothing to look at.
    private var isOver: Bool { if isAgain { return false }; switch model.stall.phase { case .going, .walking: return model.stall.run?.isWanted == true; default: return true } }

    var body: some View {
        ZStack { if let it = answered ?? shown { board(it) } else { gone } }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
            .task { await model.readsTheMenu() }
            .animation(.quick, value: model.otherDishes.isEmpty)
            .onChange(of: isOver, initial: true) { if $1, answered == nil { leave() } }
            .onChange(of: answered == nil ? shown?.deal.items.first : nil) { if $0 != nil, $1 != nil, $0 != $1 { many = nil } }
    }

    private func board(_ it: Shown) -> some View {
        Hoarding(least: least) { SignText(lines: it.says.lines, spoken: it.says.spoken).modifier(Lands(on: it.says.total)) } panel: {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 14) {
                    if let news = it.says.news { VStack(alignment: .leading, spacing: 4) { if let heading = news.heading { Text(heading).heading(); Text(news.text).aside() } else { Text(news.text).sentence() } } }
                    Ticket(paint: paint.part) { top(it) } stub: { stub(it) }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }
                if !hasFoot { YesOrNot(it: it, model: model, isAgain: isAgain, answered: $answered) }
            }
        }
        .footed(when: hasFoot) { YesOrNot(it: it, model: model, isAgain: isAgain, answered: $answered) }
    }
    /// Two lines of letters take a little more than one.
    private var least: CGFloat { isAgain ? 120 : 96 }
    /// Where all of it doesn't fit, both answers stay in sight at the foot, and the price with them.
    private var hasFoot: Bool { type.isAccessibilitySize || 66 + least + 24 + tall + 14 + 62 + 10 + 62 + 10 > room }

    // MARK: The ticket

    /// Where, what, and what can be changed about it.
    private func top(_ it: Shown) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) { Whole(it.says.place, .heading).accessibilityAddTraits(.isHeader); ForEach(it.says.things, id: \.self) { Bought(row: $0) } }
            if it.howMany.count > 1 {
                Sharing(gap: 14) {
                    Whole(say("How many"), .said).accessibilityHidden(true)
                    Choices(label: say("How many"), values: Array(it.howMany), fits: true, spoken: { say("\($0) of them") }, name: { "\($0)" }, isChosen: { $0 == it.deal.items.count }) { many = $0 }
                }
            }
            if !it.others.isEmpty {
                Button { withAnimation(.quick) { isPicking.toggle() } } label: { HStack(spacing: 10) { Whole(say("Something else"), .said); Image(systemName: isPicking ? "chevron.up" : "chevron.down").font(.system(.body, weight: .black)).accessibilityHidden(true) } }
                    .buttonStyle(OutlinedButton()).accessibilityHint(isPicking ? "" : say("Shows what else is on their menu"))
                if isPicking { theirs(it.others).transition(.fade) }
            }
        }
    }
    private func theirs(_ others: [PlaceCard.Dish]) -> some View { Choices(label: say("Something else"), values: others, fits: true, name: { model.words.dish($0) }, isChosen: { _ in false }) { many = nil; isPicking = false; model.rather($0) } }
    /// How it goes, and what isn't known yet.
    private func stub(_ it: Shown) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(it.says.terms, id: \.self) { row in
                VStack(alignment: .leading, spacing: 0) { Whole(row.name, .system(.callout, design: .rounded, weight: .black)); Text(row.text).aside() }.readsAsOne([row.name, row.text])
            }
            ForEach((it.isAsking ? [model.words.asksThePrice] : []) + it.says.notes, id: \.self) { Whole($0, .said) }
        }
    }

    // MARK: Nothing to say yes to

    private func leave() { pages.wrappedValue.removeAll { $0 == .lastLook } }
    /// It can't be had any more, and nobody has said yes to anything.
    private var gone: some View {
        Plainly(trouble: model.asksForIt ? model.words.asksForIt : model.words.gone(model.stall, silent: model.isRunnerGone)) {
            // Something they picked instead can be sold out as well, and then what they had before is still one tap away.
            if !isAgain, !model.asksForIt, !model.otherDishes.isEmpty { Part(title: say("Something else")) { theirs(model.otherDishes) } }
            Button(isAgain ? say("Go without it") : say("Back to the plan")) { if isAgain { model.goWithout() } else { leave() } }.buttonStyle(PaintedButton())
        }
    }
}
/// The yes, and right under it a no that counts as much.
private struct YesOrNot: View {
    let it: LastLookBoard.Shown, model: StallModel, isAgain: Bool
    @Binding var answered: LastLookBoard.Shown?
    @Environment(\.pages) private var pages
    var body: some View {
        VStack(spacing: 10) {
            OneYes(it: it, model: model, answered: $answered)
            // The walk stays as it is. Before the first yes there's nothing to call off either, so the offer is still on the plan.
            Button(say("Go without it")) { answered = it; if isAgain { model.goWithout() } else { pages.wrappedValue.removeAll { $0 == .lastLook } } }.buttonStyle(PaintedButton(quiet: true))
        }
    }
}
/// The one yes. The button hands back what the board was drawn from, so what's signed is what stood there. It takes no taps at first, neither where the plan's own button was a moment ago nor when a price changes under a finger.
private struct OneYes: View {
    let it: LastLookBoard.Shown, model: StallModel
    @Binding var answered: LastLookBoard.Shown?
    @Environment(\.pages) private var pages
    var body: some View {
        ZStack {
            if let button = it.says.button { Button(button) { model.haveItReady(it.deal); if model.stall.deal == nil { answered = it; pages.wrappedValue.removeAll { $0 == .lastLook } } }.buttonStyle(PaintedButton()).disabled(it.isAsking) }
            else { Button(say("Change your weekly budget")) { pages.wrappedValue.append(.budget) }.buttonStyle(PaintedButton()) }
        }
        .steady(it.deal).modifier(JustUp())
    }
}
private extension StallModel {
    /// What's on the ticket, and whether its price is still on its way.
    func shows(of many: Int?) -> (deal: Deal, isAsking: Bool)? { switch lastLook(of: many) { case .open(let deal): (deal, false); case .asking(let deal?): (deal, true); case .asking(nil), .gone: nil } }
    var asksForIt: Bool { lastLook(of: nil) == .asking(nil) }
    /// When they'd be there. Nil once that has passed.
    var isThereAt: Date? {
        switch stall.phase { case .going(let o): o.arrive; case .walking(let o, let since): since + Double(o.minutes) * 60 > now ? since + Double(o.minutes) * 60 : nil; default: nil }
    }
}

/// What it is, and under a thin line how it goes, on one card.
struct Ticket<Top: View, Stub: View>: View {
    let paint: Paint
    @ViewBuilder var top: Top
    @ViewBuilder var stub: Stub
    var body: some View { Placard(paint: paint, spacing: 14) { top; ThinLine(); stub } }
}
/// The thin line between two things on one card.
struct ThinLine: View {
    @Environment(\.paint) private var paint
    var body: some View { Rectangle().fill(paint.paintColor.opacity(0.25)).frame(height: 1).accessibilityHidden(true) }
}

/// One thing and what it costs, on one line where there's room for both.
private struct Bought: View {
    let row: Words.LastLook.Row
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let name = VStack(alignment: .leading, spacing: 0) { Whole(row.name, .sentence); if let more = row.more { Text(more).font(.system(.callout, design: .rounded, weight: .medium)).fixedSize(horizontal: false, vertical: true) } }, price = HStack(alignment: .firstTextBaseline, spacing: 6) {
            // The sentence above the ticket says it as well, so whoever listens has heard it.
            if let was = row.was { Text(was).font(.sentence).strikethrough().fixedSize() }
            Text(row.text).font(.system(.title3, design: .rounded, weight: .black)).fixedSize()
        }
        Group {
            if type.isAccessibilitySize { VStack(alignment: .leading, spacing: 0) { name; price } } else { HStack(alignment: .firstTextBaseline, spacing: 14) { name.frame(maxWidth: .infinity, alignment: .leading); price } }
        }
        .readsAsOne([row.name, row.text, row.more])
    }
}

/// The price comes down on the board when it's another one. With Reduce Motion it's just there.
private struct Lands: ViewModifier {
    let on: String
    @Environment(\.calm) private var calm
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 1.0, trigger: calm ? "" : on) { letters, size in letters.scaleEffect(size) } keyframes: { _ in LinearKeyframe(1.09, duration: 0.01); CubicKeyframe(1.0, duration: 0.24) }
    }
}

// MARK: - At the counter

/// What to say there, and one tap away what to show whoever can't find it.
struct CounterBoard: View {
    let run: Run, outing: Outing, model: StallModel
    /// They've said they didn't get it. Until they've answered that page too, nothing is settled, and the arrow leads back.
    @State private var isShowing = false
    static let paint = Paint.page
    var body: some View {
        ZStack {
            if isShowing, let it = model.words.showThem(run, now: model.now) { ShowThem(it: it, model: model).environment(\.hasBar, true).environment(\.goBack) { isShowing = false }.transition(.handover) }
            else { AtTheCounter(run: run, model: model) { isShowing = true }.transition(.handover) }
        }
    }
}
/// What to say there, as large as it goes, so it can be read from the other side of the counter too. Under it what's coming, and from whom.
private struct AtTheCounter: View {
    let run: Run, model: StallModel
    let noLuck: @MainActor () -> Void
    /// They opened the app on the last stretch, so maybe they aren't there yet. The board they tap on keeps the answers it came with.
    @State private var isOut: Bool
    @Environment(\.paint) private var paint
    init(run: Run, model: StallModel, noLuck: @escaping @MainActor () -> Void) {
        self.run = run; self.model = model; self.noLuck = noLuck
        let isOut = if case .walking = model.stall.phase { true } else { false }; _isOut = State(initialValue: isOut)
    }
    /// They've got there while it was up, and haven't said yet if they have it.
    private var isThere: Bool { if case .paid = model.stall.phase { model.stall.run?.hasIt == nil } else { false } }

    var body: some View {
        if let it = model.words.counter(run, now: model.now) {
            Hoarding(least: 200) { SignText(lines: it.lines, spoken: it.spoken) } panel: {
                VStack(alignment: .leading, spacing: 14) {
                    Placard(paint: paint.part, spacing: 6) {
                        Whole(it.place, .heading).accessibilityAddTraits(.isHeader)
                        ForEach(it.things, id: \.self) { Bought(row: $0) }
                        Whole(it.note, .said)
                    }
                    VStack(spacing: 10) {
                        Button(say("I have it")) { model.hasIt(true) }.buttonStyle(PaintedButton())
                        if isOut, !isThere { Button(say("Not there yet")) { model.isNotThere() }.buttonStyle(OutlinedButton()) } else { Button(say("I didn't get it"), action: noLuck).buttonStyle(OutlinedButton()) }
                    }
                }
            }
        }
    }
}
/// For the people behind the counter, held out to them: whose order it is, what's in it and when it was to be ready. Both answers take no taps at first, because the one that got them here was in the same place.
private struct ShowThem: View {
    let it: Words.ShowThem, model: StallModel
    @Environment(\.paint) private var paint
    var body: some View {
        Hoarding(least: 200) { SignText(lines: it.lines, spoken: it.spoken) } panel: {
            VStack(alignment: .leading, spacing: 18) {
                Placard(paint: paint.part, spacing: 6) {
                    Whole(it.place, .heading).accessibilityAddTraits(.isHeader)
                    ForEach(it.things, id: \.self) { Bought(row: $0) }
                    Text(it.order).aside()
                }
                Text(it.note).aside()
                VStack(spacing: 10) {
                    Button(say("They found it")) { model.hasIt(true) }.buttonStyle(PaintedButton())
                    Button(it.no) { model.hasIt(false) }.buttonStyle(OutlinedButton())
                }
                .modifier(JustUp())
            }
        }
    }
}
