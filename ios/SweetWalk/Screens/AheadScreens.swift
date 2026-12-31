import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// What people do ahead by themselves on somebody else's page, and the table a helper holds. The letters, the words and what stands where on the first two are our designer's, and the third looks like them.

/// One question or one piece of news on a board of its own: the letters, what it's about, and what to do now.
struct Plainly<Actions: View>: View {
    let trouble: Words.Trouble
    @ViewBuilder let actions: Actions
    var body: some View {
        Hoarding(least: 180) { SignText(lines: trouble.lines, spoken: trouble.spoken) } panel: {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(trouble.text).sentence()
                    if let note = trouble.note { Text(note).aside() }
                }
                VStack(spacing: 10) { actions }
            }
        }
    }
}

/// The way to somebody else's page. The arrow says that it leads out of here, and whoever can't see it hears whose page it is.
struct Outward: View {
    let words: String
    var body: some View {
        HStack(spacing: 10) { Text(words); Image(systemName: "arrow.up.right").imageScale(.small).accessibilityHidden(true) }
    }
}

/// They're back from a page nobody but them could see, or they have somebody there on the phone. Whatever they say goes with the plan, and until they say something there's nothing to go by.
struct DidYou: View {
    let page: Page, outing: Outing, model: StallModel
    /// They have it, and for when is the next question.
    @State private var isTheirs = false
    private var answers: (yes: String, no: String) { model.words.answers(page) }
    private var times: [Date] { model.stall.times(for: page, now: model.now) }
    var body: some View {
        ZStack { if isTheirs { when } else { asked } }
            .environment(\.paint, outing.paint)
            // Back means they'd rather not say. That's the plan as it was before.
            .environment(\.goBack) { if isTheirs { isTheirs = false } else { model.tells(page, nil) } }
    }
    private var asked: some View {
        Plainly(trouble: model.words.asking(page, outing, now: model.now)) {
            // What's on has a time of its own, and an order has none that matters here.
            Button(answers.yes) { if times.count > 1 { isTheirs = true } else { model.has(page, at: times.first) } }.buttonStyle(PaintedButton())
            Button(answers.no) { if page.to != .spot { model.tells(page, false) } else { Task { await model.otherPlans(insteadOf: page) } } }.buttonStyle(OutlinedButton())
            switch page.to {
            case .spot: onceMore.buttonStyle(PlainButton())
            case .table: Pair { onceMore; Button(say("Show me other plans")) { Task { await model.otherPlans(insteadOf: page) } } }
            case .order: Pair { if model.canOpen(page) { onceMore }; Button(say("Other plans")) { Task { await model.otherPlans() } } }
            }
        }
    }
    @ViewBuilder private var onceMore: some View {
        if page.number == nil { Button(say("Open it again")) { model.turnTo(page) } } else { Button(say("No answer yet")) { model.waits(for: page) } }
    }
    /// One tap, and the plan goes by that. The one they asked for stands out.
    private var when: some View {
        Plainly(trouble: model.words.forWhen(page)) {
            Choices(label: say("What time"), values: times, across: 4, name: { model.words.time($0) }, isChosen: { page.number != nil && $0 == outing.seat(on: page)?.starts }, choose: { model.has(page, at: $0) })
            Button(say("I don't know yet")) { model.has(page, at: nil) }.buttonStyle(PlainButton())
        }
    }
}

/// Dropping the plan doesn't take back what they did on somebody else's page, so that's said first, with the way there.
struct OnlyThey: View {
    let page: Page, outing: Outing, model: StallModel
    static let paint = Paint.page
    var body: some View {
        Plainly(trouble: model.words.dropping(page, outing).until(model)) {
            // What they do there now doesn't change what they've said about it, so nobody asks again.
            if page.number == nil { Button { model.look(at: page) } label: { Outward(words: page.by.map { say("Open \($0)") } ?? say("Open their site")) }.buttonStyle(PaintedButton()) }
            else if page.isText || model.reach.calls { Button { model.callOff(at: page) } label: { Outward(words: model.words.button(page)) }.buttonStyle(PaintedButton()) }
            Button(model.isRethinking ? AnywayOrKeep.words(model) : say("Drop the plan")) { model.agree(to: .drop(page)) }.buttonStyle(OutlinedButton())
            Button(model.isRethinking ? say("Keep it") : say("Keep the plan")) { model.keepThePlan() }.buttonStyle(PlainButton())
        }
        .environment(\.paint, Self.paint).environment(\.goBack) { model.backFromTheQuestion() }
    }
}

/// When they'd leave and be home with the time on the button, and what's in the way of that. The forecast is nearly always there before the board. If it isn't, there's room for it, so the button under it doesn't move.
struct WhenTheyGo: View {
    let then: Timed
    /// The other times they can pick. There's room for what's in the way of any of them, so nothing moves while they try one after the other.
    var others: [Timed] = []
    let model: StallModel
    @State private var waits = false

    var body: some View {
        let said = model.words.timed(then, now: model.now)
        VStack(alignment: .leading, spacing: 2) {
            Text(said.when).sentence()
            ZStack(alignment: .topLeading) {
                if waits { Text(verbatim: " \n ").sentence().hidden() }
                ForEach(others, id: \.home) { if let against = model.words.timed($0, now: model.now).against { Text(against).sentence().hidden() } }
                if let against = said.against { Text(against).sentence() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { waits = !model.knowsThatDay }
        .task { await model.lookAtThatDay() }
    }
}

/// Which time, and for how many. The letters say what's chosen, and so does the button, because that's what they say yes to.
struct HoldPage: View {
    let model: StallModel
    @State private var starts: Date?
    @State private var party: Int?
    @Environment(\.pages) private var pages
    private var open: Openings? { model.stall.openings(now: model.now) }

    var body: some View {
        ZStack {
            if let open, let outing = model.stall.current {
                let starts = starts.flatMap { open.times.contains($0) ? $0 : nil } ?? open.first(from: outing.arrive), party = party ?? model.stall.party(for: outing), said = model.words.holding(open, at: starts, for: party), then = model.with(starts), isOut = then?.isOut == true
                Hoarding(least: 100) { SignText(lines: model.words.holdingSign(open, at: starts), spoken: said.heading) } panel: {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 14) {
                            if !open.isTable { Text(open.what.capitalizedFirst).heading() }
                            if open.times.count > 1 { asked(say("What time"), open.times, across: nil, name: { model.words.time($0) }, isChosen: { $0 == starts }) { self.starts = $0 } }
                            asked(say("How many of you"), Array(Openings.people), across: 4, spoken: { $0 == 1 ? say("Just me") : say("\($0) people") }, name: { "\($0)" }, isChosen: { $0 == party }) { self.party = $0 }
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            if let then { WhenTheyGo(then: then, others: open.times.compactMap(model.with), model: model) }
                            Text(said.text).aside().opacity(isOut ? 0 : 1).accessibilityHidden(isOut)
                        }
                        Button(said.button ?? "") { model.hold(open.deal(at: starts, for: party), then); pages.wrappedValue.removeAll { $0 == .hold } }.buttonStyle(PaintedButton()).steady(open)
                            .opacity(isOut ? 0 : 1).disabled(isOut).accessibilityHidden(isOut)
                    }
                }
            }
        }
        // Nothing's free any more, so there's nothing to choose. The plan is right behind this.
        .onChange(of: open == nil, initial: true) { if $1 { pages.wrappedValue.removeAll { $0 == .hold } } }
        .environment(\.paint, .page)
    }
    private func asked<Value: Hashable>(_ what: String, _ values: [Value], across: Int?, spoken: ((Value) -> String)? = nil, name: @escaping (Value) -> String, isChosen: @escaping (Value) -> Bool, choose: @escaping (Value) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(what).heading()
            Choices(label: what, values: values, across: across, spoken: spoken, name: name, isChosen: isChosen, choose: choose)
        }
    }
}
