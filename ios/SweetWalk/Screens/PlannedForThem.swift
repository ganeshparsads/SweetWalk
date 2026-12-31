import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// Walks that are planned for them: how often, what a week looks like, one yes for all there is to get ready, and what it costs. Nobody has drawn these yet, so they're made of what every board has.

// MARK: - How often

/// Said once: how many times a week on one slider, up to every day, on which days it never is and at which times. Nothing changes before the button at the foot is pressed.
struct RhythmPage: View {
    let model: StallModel
    @State private var rhythm: Rhythm
    @State private var asksToStop = false
    @Environment(\.pages) private var pages
    @Environment(\.startIn) private var startIn
    init(model: StallModel) { self.model = model; _rhythm = State(initialValue: model.stall.rhythm ?? Rhythm()) }
    static let paint = Paint.page

    var body: some View {
        let words = model.words, theirs = model.stall.rules.parts
        LongBoard(spacing: 14) {
            PageTitle(say("PLANNED"), say("FOR YOU"), spoken: say("Planned for you"))
            Text(say("Your walks are picked ahead, from what gets you out. They fit your calendar, the weather and what's open then.")).sentence()
            Open(title: say("How often")) {
                Slide(say("How often"), Rhythm.scale, at: rhythm.inAWeek, shown: Rhythm.often, typed: Rhythm.number(in:)) { rhythm.inAWeek = $0 }
            }
            Open(title: say("On these days")) {
                Choices(label: say("On these days"), values: words.weekdays, across: 4, spoken: { words.dayName($0) }, name: { words.dayName($0, isShort: true) }, isChosen: { !rhythm.never.contains($0) }) { rhythm.may(rhythm.never.contains($0), on: $0) }
            }
            Open(title: say("At these times")) {
                Choices(label: say("At these times"), values: PartOfDay.allCases.filter(theirs.contains), fits: true, name: \.name, isChosen: { !rhythm.notAt.contains($0) }) { rhythm.may(rhythm.notAt.contains($0), at: $0, of: theirs) }
            }
            // Until it may see when they're busy, their day is here as it is everywhere else, and a tap on it is where iOS asks.
            if let lets = model.lets, lets.calendar != .yes { Open(title: say("When you're free")) { TheirDay(model: model, start: startIn); WhatItSees(model: model, leadsOn: true) } }
            if let needs = model.lets.flatMap(words.needsToPlan) { Part { WhatItNeeds(needs: needs, model: model) } }
            if model.stall.rhythm != nil { stopping }
        }
        .footed { Button(button) { go() }.buttonStyle(PaintedButton()) }
        .environment(\.paint, Self.paint)
    }
    private var button: String { model.stall.rhythm != nil && model.hasPlus ? say("Keep it like this") : say("Plan my walks") }
    /// Where walks that are planned take the paid plan, the board about that comes next, and what they've said here is kept for after it.
    private func go() {
        model.plan(rhythm)
        pages.wrappedValue.removeAll { $0 == .rhythm || $0 == .planned }
        pages.wrappedValue.append(model.hasPlus ? .planned : .plus)
    }
    @ViewBuilder private var stopping: some View {
        Part {
            if asksToStop {
                AreYouSure(asks: say("Stop planning walks?"), means: say("The walks that were planned for you go. What's ordered or held stays, and so does everything you've planned yourself."), yes: say("Stop planning"), no: say("Keep planning"), isFinal: false) { yes in
                    if yes { model.stopPlanning(); rhythm = Rhythm() }; withAnimation(.quick) { asksToStop = false }
                }
            } else { Button(say("Stop planning walks")) { withAnimation(.quick) { asksToStop = true } }.buttonStyle(OutlinedButton()) }
        }
    }
}

// MARK: - The week

/// One of the walks that were planned for them, on the page with all that's coming up: what it is, what it's there instead of, and the two ways to have something else.
struct LinedWalk: View {
    let outing: Outing, model: StallModel
    @Environment(\.openPlan) private var open
    var body: some View {
        let words = model.words
        VStack(alignment: .leading, spacing: 4) {
            SmallCard(minutes: outing.minutes, paint: outing.paint, name: outing.spot.name, detail: words.outAndBack(outing)) { open(outing.id, nil) }.accessibilityValue(say("\(outing.minutes) minutes"))
            if let change = model.change(for: outing.id) { Text(words.change(change, for: outing, now: model.now)).aside() }
            Pair {
                if !model.stall.swaps(for: outing.id, now: model.now).isEmpty { Button(say("Another one")) { withAnimation(.quick) { model.swap(outing.id) } }.accessibilityLabel(say("Another one instead of \(outing.spot.name)")) }
                Button(say("Not that day")) { withAnimation(.quick) { if !model.skip(outing.id) { open(outing.id, nil); model.changeOfPlan() } } }.accessibilityLabel(say("Not that day: \(outing.spot.name)"))
            }
        }
    }
}
/// What there is to say about the days that have none, and the ways on from there.
struct AroundTheWeek: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        let words = model.words, stall = model.stall, off = stall.skipped(now: model.now), gone = stall.changes(now: model.now, calendar: model.calendar).filter { $0.now == nil }
        if model.isPlanning { Text(say("Looking at the days ahead.")).aside() }
        ForEach(gone) { Text(words.change($0, for: nil, now: model.now)).aside() }
        ForEach(off) { o in
            Beside {
                Text(say("\(o.spot.name), \(words.when(o.leave, now: model.now)): off")).aside()
                Button(say("Put it back")) { withAnimation(.quick) { model.putBack(o.id) } }.buttonStyle(PlainButton(wide: false)).accessibilityLabel(say("Put \(o.spot.name) back"))
            }
        }
        if let week = model.forTheWeek { RowBox { RowButton(say("Hold and order ahead"), words.ready(week)) { pages.wrappedValue.append(.yesToAll) } } }
        if let rhythm = stall.rhythm { RowBox { RowButton(say("How often"), words.rhythm(rhythm)) { pages.wrappedValue.append(.rhythm) } } }
    }
}

/// Everything there is to hold or to order ahead, as it is right now, and one yes for all that's on here. Whatever they switch off isn't in it. Each gets a yes of its own, for just that, and what has changed since isn't signed.
struct YesToAll: View {
    let model: StallModel
    @State private var without: Set<UUID> = []
    @Environment(\.pages) private var pages
    @Environment(\.goBack) private var goBack
    static let paint = Paint.page

    var body: some View {
        let words = model.words, all = model.forTheWeek, week = ForTheWeek(items: (all?.items ?? []).filter { !without.contains($0.id) })
        LongBoard(spacing: 14) {
            if week.cents > 0 { PageTitle(words.money(week.cents)) } else { PageTitle(say("READY"), say("AND WAITING"), spoken: say("Ready and waiting")) }
            if all == nil { Text(say("There's nothing to hold or to order ahead right now.")).sentence() }
            ForEach(all?.items ?? []) { item in
                Part {
                    Toggle(isOn: Binding { !without.contains(item.id) } set: { if $0 { without.remove(item.id) } else { without.insert(item.id) } }) {
                        Text(item.walk.spot.name).heading()
                    }
                    .toggleStyle(PaintedSwitch())
                    Text(words.item(item, now: model.now)).aside()
                }
            }
            if week.cents > 0 { Text(say("You pay when you get there, or at Square once you've set off.")).aside() }
            if all != nil { Text(say("This is a yes to what's on this board, at these times and prices, and to nothing else.")).aside() }
        }
        .footed {
            if week.items.isEmpty { Button(say("Back to my walks")) { goBack?() }.buttonStyle(PaintedButton()) } else {
                Button(words.agree(week)) { model.agree(to: week); goBack?() }.buttonStyle(PaintedButton()).steady(week).modifier(JustUp())
                Button(say("Not now")) { goBack?() }.buttonStyle(PaintedButton(quiet: true))
            }
        }
        .environment(\.paint, Self.paint)
    }
}

// MARK: - What it costs

/// The board about the paid plan. The price is what's painted on it, the way Apple writes it for this person. Right over the button it says until when it's free, what it is after that and how to end it. The way out is there from the first moment, at the top and under the button.
/// Whoever has the plan sees what they have here, and gets to Apple's own page to change or end it.
struct PlusBoard: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.isShort) private var isShort
    static let paint = Paint.page
    /// Where all of it doesn't fit, the button stays in sight at the foot.
    private var hasFoot: Bool { type.isAccessibilitySize || isShort }

    var body: some View {
        ZStack { if model.hasPlus { has } else if let offer = model.offer { asks(offer) } else { silent } }
            .environment(\.paint, Self.paint)
            .task { await model.readTheShop() }
            .onDisappear { model.leavesTheShop() }
    }
    private func asks(_ offer: PlusOffer) -> some View {
        Hoarding(least: 96) { SignText(lines: model.words.priceSign(offer), spoken: model.words.price(offer.price)) } panel: {
            VStack(alignment: .leading, spacing: 14) {
                // With the button at the foot these come right under the price, so both are in sight at once.
                if hasFoot { terms(offer) }
                Placard(paint: .box, spacing: 12) {
                    Whole(say("Walks planned for you"), .heading).accessibilityAddTraits(.isHeader)
                    MarkedList(lines: [say("Every day, or as many as you like in a week."), say("Each fits your calendar, the weather and what's open."), say("Tables and orders wait for your yes. Nothing is bought without it."), say("Asking for a walk stays free.")], mark: "checkmark")
                }
                if let stands = model.stands { Text(stands).aside() }
                if !hasFoot { terms(offer); VStack(spacing: 10) { StartPlus(offer: offer, model: model) } }
                doors
            }
        }
        .footed(when: hasFoot) { StartPlus(offer: offer, model: model) }
    }
    /// What happens and when, as large as anything there is to read, right over the button.
    private func terms(_ offer: PlusOffer) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if model.isPlay { Text(say("This copy is from TestFlight. Apple plays the purchase through and charges nothing.")).aside().bold() }
            Text(model.words.costs(offer, now: model.now)).sentence()
            Text(model.words.howToCancel).aside()
            if let said = model.words.atTheShop(model.atTheShop) { Text(said).aside().bold() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    /// They have it. What that is, and where to change it.
    private var has: some View {
        LongBoard(spacing: 14) {
            PageTitle(say("PLANNED"), say("FOR YOU"), spoken: say("Planned for you"))
            if let stands = model.stands { Text(stands).sentence() }
            if model.isPlay { Text(say("This copy is from TestFlight. Apple plays the purchase through and charges nothing.")).aside().bold() }
            Button(model.stall.rhythm == nil ? say("Plan my walks") : say("See my walks"), action: goOn).buttonStyle(PaintedButton())
            if model.stall.plus != nil { Button(say("Change or cancel")) { Task { await model.managePlus() } }.buttonStyle(OutlinedButton()) }
            doors
        }
    }
    /// Without an answer from Apple there's no price, and nothing to say yes to.
    private var silent: some View {
        LongBoard(spacing: 14) {
            PageTitle(say("PLANNED"), say("FOR YOU"), spoken: say("Planned for you"))
            if let stands = model.stands { Text(stands).sentence() }
            Text(say("Apple hasn't answered with the price yet.")).sentence()
            Button(say("Try again")) { Task { await model.readTheShop() } }.buttonStyle(PaintedButton())
            Button(say("Not now"), action: leave).buttonStyle(PlainButton())
            doors
        }
    }
    private var doors: some View {
        VStack(spacing: 0) {
            Button(say("Restore purchases")) { Task { await model.restorePlus() } }.disabled(model.isAtTheShop)
            if model.stall.plus != nil, !model.hasPlus { Button(say("Change or cancel")) { Task { await model.managePlus() } } }
            Button(say("Terms")) { model.readTerms() }
            if model.hasPolicy { Button(say("Our privacy policy")) { model.readPolicy() } }
        }
        .buttonStyle(PlainButton())
    }
    private func goOn() { pages.wrappedValue.goOnPlanning(model) }
    private func leave() { pages.wrappedValue.removeAll { $0 == .plus } }
}
/// The one yes, and the no that's as large. A price that changes under a finger takes no taps at first.
private struct StartPlus: View {
    let offer: PlusOffer, model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        Button(model.words.start(offer)) { Task { await model.startPlus(); if model.hasPlus { pages.wrappedValue.goOnPlanning(model) } } }.buttonStyle(PaintedButton()).disabled(model.isAtTheShop).steady(offer)
        Button(say("Not now")) { pages.wrappedValue.removeAll { $0 == .plus } }.buttonStyle(PaintedButton(quiet: true))
    }
}
private extension [RootView.Page] {
    /// On to the walks, or to how often for whoever hasn't said yet.
    @MainActor mutating func goOnPlanning(_ model: StallModel) { removeAll { [.plus, .rhythm, .planned].contains($0) }; append(model.stall.rhythm == nil ? .rhythm : .planned) }
}
extension Words {
    /// What came of the last tap on that board, where there's something to say.
    func atTheShop(_ came: StallModel.AtTheShop?) -> String? {
        switch came {
        case nil: nil
        case .waits: say("It waits for a yes from a parent or your bank. Nothing has started yet.")
        case .failed: say("That didn't go through, so nothing has started.")
        case .nothingThere: say("Apple knows of no plan for your Apple Account.")
        case .silent: say("Apple didn't answer. Try again in a moment.")
        }
    }
}

// MARK: - The ways there

/// In Settings, from the first suggestion on: how often, and where the plan is sold, what they have and what it costs.
struct PlannedForYou: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        if model.stall.maySeePlus {
            Open(title: say("Walks planned for you")) { RowBox {
                RowButton(say("How often"), model.stall.rhythm.map(model.words.rhythm) ?? say("Every day, or so many times a week")) { pages.wrappedValue.append(.rhythm) }
                if model.shop != nil { MyPlan(model: model) }
            } }
        }
    }
}
/// What they have, or what it would cost.
struct MyPlan: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View { RowButton(say("My plan"), model.stands ?? model.offer.map { model.words.price($0.price) } ?? say("Free")) { pages.wrappedValue.append(.plus) } }
}
/// It comes up by itself once: after a walk that was worth it, and never after the first one. Leaving it alone is a no, too.
struct AsksToPlan: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        Part(title: say("Have the next ones planned?"), text: say("Pick how often. Your walks are then planned around your calendar, the weather and what's open.")) {
            HStack(spacing: 10) {
                Button(say("Pick how often")) { pages.wrappedValue.append(.rhythm) }
                Button(say("Not now")) { withAnimation(.quick) { model.passPlus() } }
            }
            .buttonStyle(OutlinedButton())
        }
        .onAppear { model.cameUp(.plus) }
    }
}
