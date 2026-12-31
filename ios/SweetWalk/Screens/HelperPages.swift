import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// MARK: - My helper

/// Who orders ahead and reads up on places: what it may do, what it may spend, and what it did. The rules are asked for each time, in its own words, so this can't say anything they don't.
struct HelperPage: View {
    let model: StallModel
    @State private var rules: RunnerRules?
    @State private var isAsking = true
    @Environment(\.pages) private var pages
    @Environment(\.isPractice) private var isPractice

    var body: some View {
        LongBoard(spacing: 14) {
            PageTitle(say("MY HELPER"))
            Text(say("It finds out when places near you are open and what they sell, and has your order ready if you say so.")).sentence()
            // In practice there's nothing of theirs to spend.
            if !isPractice { RowBox { RowButton(say("Weekly budget"), model.words.weeklyBudget(model.stall, now: model.now)) { pages.wrappedValue.append(.budget) } } }
            WhatItsTold()
            if let rules {
                Open(title: say("It may")) { MarkedList(lines: rules.may.map { say(kept: $0) }, mark: "checkmark") }
                Open(title: say("It never does this")) { MarkedList(lines: rules.never.map { say(kept: $0) }, mark: "xmark") }
            } else {
                Part(text: isAsking ? say("Asking it what it may do\u{2026}") : say("It isn't answering. Everything else works without it.")) {
                    if !isAsking { Button(say("Ask again")) { Task { await ask() } }.buttonStyle(OutlinedButton()) }
                }
            }
            if isPractice { HowPaying(model: model) }
            Text(say("When you pay at Square, it gets your order, when you'd be there, and a made-up name like Sweet Walk 4207. What you type there stays between you and Square.")).aside()
            Open(title: say("What it did"), text: say("Everything it tried, allowed or stopped.")) {
                Button(say("See what it did")) { pages.wrappedValue.append(.errands) }.buttonStyle(OutlinedButton())
            }
            Text(say("Swytchcode checks everything against these rules before it happens, whatever a website says.")).aside()
        }
        .environment(\.paint, .page)
        .task { await ask() }
    }
    private func ask() async { isAsking = true; let said = await model.runnerRules(); withAnimation(.quick) { rules = said; isAsking = false } }
}

/// What the helper hears about somebody, and for how long it keeps that. It's all here, one tap away, so the page itself begins with what the helper does.
private struct WhatItsTold: View {
    @State private var isOpen = false
    @Environment(\.calm) private var calm
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation(calm ? nil : .quick) { isOpen.toggle() } } label: {
                HStack(spacing: 10) { Whole(say("What it's told"), .said); Image(systemName: isOpen ? "chevron.up" : "chevron.down").font(.system(.body, weight: .black)).accessibilityHidden(true) }
            }
            .buttonStyle(OutlinedButton()).accessibilityHint(isOpen ? "" : say("Shows all of it"))
            if isOpen {
                VStack(alignment: .leading, spacing: 8) {
                    // A copy made for the team has a helper of ours, and then the page says what that means.
                    Text(say("It's told what's on your sign, the place, the area and when you leave, but never who you are.") + " " + say("While it only looks places up, it gets their names, their websites and about where they are. When you're after something to eat or drink, it also gets about where you are.") + " " + say("To have a place phoned it also gets a first name, until the call is over.") + (Outside.isShared ? " " + say("We run this one, so we could see that while it works.") : "")).aside()
                    // An order is kept so that it's known after the helper has slept. server/book.mjs and gate/journal.mjs say for how long, and test/privacy.test.mjs holds this to them.
                    Text(say("It keeps what you order for eight days, and what was stopped for 30, but never your name.")).aside()
                }
                .transition(.fade)
            }
        }
    }
}

/// What the helper may spend, whether it asks each time, and how something gets paid for. A row in the settings leads here, one on the helper's page, and whatever says that there's no budget.
struct BudgetPage: View {
    let model: StallModel
    @State private var order: Int?
    var body: some View {
        LongBoard(spacing: 14) {
            PageTitle(say("WEEKLY"), say("BUDGET"), spoken: say("Weekly budget"))
            Spending(model: model, order: order)
            HowPaying(model: model)
        }
        .environment(\.paint, .page)
        .task { order = await model.runnerRules()?.caps.order }
    }
}

/// The most the helper may spend. It's on a page of its own, and on the board of setup with what's off until somebody wants it. It starts at nothing, and at nothing it looks places up and orders nothing, so there's no switch beside it.
struct Spending: View {
    let model: StallModel
    /// The most for one order, once the helper has said so.
    var order: Int?
    /// In setup there's only the slider, under its name. The page has that at its top, and everything else about it.
    var isBrief = false
    @Environment(\.pages) private var pages
    var body: some View {
        if model.stall.isHeldBack {
            Open(text: say("Your helper can order ahead for you once you've signed in. It asks you before every order.")) {
                Button(say("Sign in")) { pages.wrappedValue.append(.signIn(.helper)) }.buttonStyle(OutlinedButton())
            }
        } else { limit }
    }
    private var limit: some View {
        Open(title: isBrief ? say("Weekly budget") : nil, text: say("The most your helper may spend for you in seven days.") + " " + model.words.asks(model.stall, now: model.now) + " " + say("You pay when you get there, or at Square once you've set off.") + (order.map { " " + say("It's never more than \(model.words.budget($0)) on one order.") } ?? "")) {
            Slide(say("Weekly budget"), Rules.spending, at: model.stall.rules.week, shown: { model.words.budget($0) }, typed: Rules.dollars(in:)) { model.spend($0) }
            if model.stall.rules.week == 0 { Text(say("It still looks places up, and orders nothing.")).aside() }
            if let past = model.words.tellsPast(model.stall.rules) { Text(past).aside().bold() }
            if model.stall.mayLetItOrder, !isBrief { ByItself(model: model) }
            // Whose week it is.
            if model.account != nil, !isBrief {
                Text(model.words.whoseWeek(model.stall)).aside()
                Button(say("My account")) { pages.wrappedValue.append(.account) }.buttonStyle(OutlinedButton())
            }
        }
    }
}

/// Whether it orders without asking each time. It's off until somebody has read what that means and said yes to it, so on leads to the board that says so. Off is off at once.
private struct ByItself: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding { model.permit != nil } set: { if $0 { pages.wrappedValue.append(.advance) } else { model.takesBackTheYes() } }) { Text(say("Order without asking each time")) }.toggleStyle(PaintedSwitch())
            if let says = model.words.lets(model.stall, now: model.now) { Text(says).aside() }
            if model.permit != nil { Button(say("Change the amount")) { pages.wrappedValue.append(.advance) }.buttonStyle(OutlinedButton()) }
        }
    }
}

/// The one yes to orders that nobody is asked about: up to how much, which ones, when, who pays, and how it ends. All of that stands above the button, and nothing is on before our server has said so.
struct LetItOrder: View {
    let model: StallModel
    @State private var each: Int?
    @State private var isAsking = false
    @State private var didnt = false
    @Environment(\.goBack) private var goBack
    static let paint = Paint.page

    var body: some View {
        let words = model.words, each = each ?? model.permit?.each ?? Permit.usual, name = say("Up to how much an order")
        LongBoard(spacing: 14) {
            PageTitle(say("ORDERS"), say("BY ITSELF"), spoken: words.practising(say("Orders by itself")))
            Part(title: name) { Slide(name, Rules.anOrder, at: each, shown: { words.budget($0) }, typed: Rules.dollarsForOne(in:)) { self.each = $0 } }
            RowBox { ForEach(words.lettingItOrder(upTo: each, week: model.stall.rules.week), id: \.name) { Promised(row: $0) } }
            if didnt { Text(words.itDidntTurnOn).sentence() }
        }
        .footed {
            Button(isAsking ? say("One moment") : words.letIt(upTo: each)) { Task { isAsking = true; didnt = await !model.letItOrder(upTo: each); isAsking = false; if !didnt { goBack?() } } }
                .buttonStyle(PaintedButton()).disabled(isAsking).steady(each).modifier(JustUp())
            Button(say("Not now")) { goBack?() }.buttonStyle(PaintedButton(quiet: true))
        }
        .environment(\.paint, Self.paint)
    }
}

/// One thing that's so once they've said yes to it.
private struct Promised: View {
    let row: Words.LastLook.Row
    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 1) { Text(row.name).font(.system(.body, design: .rounded, weight: .heavy)); Text(row.text).font(.system(.subheadline, design: .rounded, weight: .semibold)) }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "checkmark").font(.system(.body, weight: .black)).accessibilityHidden(true)
        }
        .modifier(InARow()).readsAsOne([row.name, row.text])
    }
}

/// What the helper tried, newest first. What the rules stopped stands out, because that's what you'd want to see. The sign leads here when something was.
struct ErrandsPage: View {
    let model: StallModel
    var body: some View {
        LongBoard(spacing: 18) {
            PageTitle(say("WHAT"), say("IT DID"), spoken: say("What it did"))
            if model.stall.errands.isEmpty { toCome } else {
                Text(say("What stands out was stopped, with the reason.")).sentence()
                Part { VStack(alignment: .leading, spacing: 16) { ForEach(model.stall.errands.suffix(60).reversed()) { line($0) } } }
            }
            Text(say("Swytchcode checks every errand before it runs.")).aside().bold()
        }
        .environment(\.paint, .page)
    }
    /// Before the first order: what it's going to do then, with a box for each that's still empty.
    @ViewBuilder private var toCome: some View {
        Open(title: say("On your first order, it will")) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach([say("Check the weather"), say("Read the shop's website"), say("Place your order")], id: \.self) { step in
                    HStack(spacing: 14) {
                        Image(systemName: "square").font(.system(.title2, weight: .bold)).accessibilityHidden(true)
                        Text(step).font(.system(.body, design: .rounded, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        Text(say("Anything you didn't ask for gets stopped, and you'll see that here too.")).aside()
    }
    private func line(_ errand: SweetWalkCore.Errand) -> some View {
        let how = errand.ok ? say("Allowed") : say("Stopped"), when = model.words.moment(errand.at), what = model.words.did(errand), why = model.words.why(errand)
        return VStack(alignment: .leading, spacing: 3) {
            HStack { if errand.ok { Text(how).fontWeight(.black) } else { Tag(how) }; Spacer(); Text(when) }
            Text(what).fixedSize(horizontal: false, vertical: true)
            if let why { Text(why).fontWeight(.black).fixedSize(horizontal: false, vertical: true) }
        }
        .font(.system(.callout, design: .rounded, weight: .medium))
        .readsAsOne([how, when, what, why])
    }
}

// MARK: - When it can't wait

/// Something about the order or the table that they have to know before they go on, or have to decide. It has the board to itself, with one way on, so nobody finds out at the counter.
struct SnagScreen: View {
    /// Nil for the question whether to cancel the order.
    let snag: Run.Snag?
    let run: Run
    let model: StallModel
    @Environment(\.pages) private var pages
    @Environment(\.isPractice) private var isPractice

    var body: some View {
        // A new price they'd let it spend is the last look once more, with its yes.
        ZStack {
            if snag == .changed, run.asksAgain { LastLookBoard(model: model, isAgain: true) }
            else { Plainly(trouble: snag.map { model.words.trouble($0, run) } ?? model.words.cancelling(run).until(model)) { actions } }
        }
            .environment(\.paint, Self.paint)
            .environment(\.goBack, goBack)
    }
    static let paint = Paint.page
    /// Back is one step back to the plan. A new price is a question, and only its two answers lead on from it.
    private var goBack: (@MainActor () -> Void)? {
        switch snag { case nil: { model.backFromTheQuestion() }; case .changed: nil; case let snag?: { model.goOn(after: snag) } }
    }
    @ViewBuilder private var actions: some View {
        switch snag {
        case nil:
            // At a real restaurant there's nothing here that could cancel it.
            Button(model.isRethinking ? AnywayOrKeep.words(model) : run.sale != nil ? say("Drop the plan") : say("Cancel it")) { model.agree(to: .cancel) }.buttonStyle(PaintedButton())
            Button(model.isRethinking ? say("Keep it") : say("Keep the plan")) { model.keepThePlan() }.buttonStyle(OutlinedButton())
        case .changed:
            // It's more than they let it spend, so there's nothing here to say yes to.
            Button(say("Go without it")) { model.goWithout() }.buttonStyle(PaintedButton())
            if !isPractice { spending }
        case .unsure, .seatUnsure:
            if case .walking = model.stall.phase { Button(say("I'm there")) { model.arrive() }.buttonStyle(PaintedButton()) } else { keepGoing }
            // They've read it by the time they're back from the map.
            if !isPractice { Button(say("Show the way")) { goOn(); if let spot = model.stall.current?.spot { model.showTheWay(spot) } }.buttonStyle(PlainButton()) }
        case .seatRefused where model.stall.openings(now: model.now) != nil:
            // What's left, and the nearest of it for as many as before is one tap away. It's the same yes as the first one, to another time.
            let open = model.stall.openings(now: model.now)!, then = run.news?.booking?.starts, party = run.news?.booking?.party ?? 1, starts = open.first(from: then ?? model.now), its = model.with(starts)
            if let its { WhenTheyGo(then: its, model: model) }
            if its?.isOut != true { Button(model.words.holding(open, at: starts, for: party).button ?? "") { model.hold(open.deal(at: starts, for: party), its) }.buttonStyle(PaintedButton()).steady(open) }
            if open.times.count > 1 { Button(say("Other times")) { pages.wrappedValue.append(.hold) }.buttonStyle(OutlinedButton()) }
            Button(open.isTable ? say("Go without a table") : say("Go without a spot")) { goOn() }.buttonStyle(PlainButton())
        default:
            keepGoing
            if snag == .refused, run.isOverWeek, !isPractice { spending } else { Button(say("Change of plan")) { goOn(); model.rethink() }.buttonStyle(PlainButton()) }
        }
    }
    private func goOn() { if let snag { model.goOn(after: snag) } }
    private var keepGoing: some View { Button(say("Keep going")) { goOn() }.buttonStyle(PaintedButton()) }
    private var spending: some View { Button(run.mayNotOrder ? say("What it may do") : say("Change your weekly budget")) { pages.wrappedValue.append(run.mayNotOrder ? .helper : .budget) }.buttonStyle(OutlinedButton()) }
}

// MARK: - Paying at Square

/// An order they pay for themselves, on Square's page. They're out of the door already, so nobody has to do this to go on, and there's one thing on it at a time.
struct PayScreen: View {
    let state: RunnerPay.State
    let run: Run
    let outing: Outing
    let model: StallModel
    /// The page is taking its time. Until then there's nothing to decide.
    @State private var isSlow = false

    var body: some View {
        Plainly(trouble: model.words.paying(state, run, now: model.now)) { actions }
            .environment(\.paint, Self.paint)
            // Something to pay is a question, and its two answers are the only ways on.
            .environment(\.goBack, [.asking, .unpaid].contains(state) ? nil : goOn)
            .task(id: state) { isSlow = false; if state == .asking, (try? await Task.sleep(for: .seconds(10))) != nil { withAnimation(.quick) { isSlow = true } } }
    }
    static let paint = Paint.page
    @ViewBuilder private var actions: some View {
        switch state {
        case .asking: if isSlow { without }
        case .unpaid:
            // The same button until there's another page or none. A price or a time that changes under a finger takes no taps at first.
            // Once the time is up there's no page to open, while Square is asked one last time.
            if run.checkout(now: model.now) != nil { Button { model.pay() } label: { Outward(words: say("Pay at Square")) }.buttonStyle(PaintedButton()).steady(run.pay?.link) }
            without
        case .unsure where run.checkout(now: model.now) != nil:
            Button { model.pay() } label: { Outward(words: say("Open Square's page")) }.buttonStyle(PaintedButton())
            Button(say("Keep going"), action: goOn).buttonStyle(OutlinedButton())
        case .nothing, .late, .refused, .off:
            keepGoing
            Button(say("Change of plan")) { goOn(); model.rethink() }.buttonStyle(PlainButton())
        case .paid, .back, .kept, .owed, .unsure, .theirs: keepGoing
        }
    }
    private var without: some View { Button(say("Go without it")) { model.goWithout() }.buttonStyle(OutlinedButton()) }
    private var keepGoing: some View { Button(say("Keep going"), action: goOn).buttonStyle(PaintedButton()) }
    private func goOn() { model.goOn(after: state) }
}
