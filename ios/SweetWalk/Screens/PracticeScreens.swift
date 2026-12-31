import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// An order at a shop that isn't real, with the helper that is, and tricks to play on it. The boards for the order are the ones that every order has, so only what comes before and after them is here.

/// One board of practice at a time, each hung over the last. All of them say PRACTICE at the top, where the logo and the ways to everything else would be. See `Bar`.
struct PracticeScreen: View {
    /// The day that practice has nothing to do with. It only knows what to call this phone.
    let model: StallModel
    @State private var practice: PracticeModel
    @State private var pages: [RootView.Page] = []
    /// What they've written for the helper to read. It's still there when they come back for another go.
    @State private var own = ""
    @State private var hangings = Hangings()
    @Environment(\.goBack) private var close
    @Environment(\.calm) private var calm
    @Environment(\.scenePhase) private var scenePhase

    /// A staged copy hands in one that's in the middle of something.
    init(model: StallModel, practice: PracticeModel? = nil) { self.model = model; _practice = State(initialValue: practice ?? model.practise()); _pages = State(initialValue: [practice?.page].compactMap(\.self)) }

    var body: some View {
        ZStack {
            showing.environment(\.goBack, goBack).environment(\.pages, $pages).id(hangings.id(for: name)).transition(.hung(calm: calm))
        }
        .environment(\.isPractice, true).environment(\.hasBar, true)
        // News about the order takes the board by itself here too.
        .steady(practice.day?.matter)
        .steady(practice.day?.stall.run?.isWanted == true)
        .background { paint.groundColor.ignoresSafeArea() }
        .animation(calm ? .easeInOut(duration: 0.25) : .turn, value: name)
        .preference(key: GroundKey.self, value: paint.ground)
        // Back is the only way out of practice, on every board of it, so nobody loses it to a finger that slipped. The bar at the foot would be four more.
        .preference(key: AloneKey.self, value: true)
        .task { await practice.wake() }
        .onChange(of: scenePhase) { if $1 == .active { Task { await practice.wake() } } else if $1 == .background { practice.rest() } }
        .task(id: practice.day?.stall.hasNoPractice) { if practice.day?.stall.hasNoPractice == true { await practice.hasNothing() } }
    }

    @ViewBuilder private var showing: some View {
        if let page = pages.last { front(page) } else {
            switch practice.board {
            case .start: PracticeStart(practice: practice)
            // What to say at the counter comes before how it went.
            case .order: if let day = practice.day { if day.stall.isPracticeOver, day.matter == nil { PracticeOver(practice: practice, day: day) } else { order(day) } }
            case .tricks: if let there = practice.there { TricksPage(practice: practice, there: there, model: model, own: $own) }
            case .trick: if let trick = practice.trick { TrickPage(practice: practice, trick: trick) }
            }
        }
    }
    /// Who the helper is and what it did are the only pages there's a way to from an order, and then there's what went out. From the tricks there's one to what the large model gets, because their own words need a yes to it. That's the day's, and so is the switch for it.
    @ViewBuilder private func front(_ page: RootView.Page) -> some View {
        switch page {
        case .errands: ErrandsPage(model: practice.day ?? model)
        case .receipt: ReceiptPage(model: model, sent: practice.sent)
        case .gets: WhatItGets(model: model)
        case .advance: if let day = practice.day { LetItOrder(model: day) }
        case .lastLook: if let day = practice.day { LastLookBoard(model: day).environment(\.paint, .page) }
        case .call: if let day = practice.day, let call = day.call { CallThem(model: day, call: call).environment(\.paint, .page) }
        default: HelperPage(model: practice.day ?? model)
        }
    }
    @ViewBuilder private func order(_ day: StallModel) -> some View {
        if let outing = day.stall.current {
            if let matter = day.matter { MatterScreen(matter: matter, outing: outing, model: day) }
            else { SignScreen(outing: outing, stage: stage(of: day), model: day, toDo: day.call?.phoning?.isOrdered == true ? nil : day.ahead) {}.inItsColor(outing, stage(of: day)) }
        }
    }
    private func stage(of day: StallModel) -> SignScreen.Stage { if case .walking(_, let since) = day.stall.phase { .walking(since: since) } else { .going } }

    private var goBack: (@MainActor () -> Void)? {
        if !pages.isEmpty { return { _ = pages.popLast() } }
        return switch practice.board { case .start: close; case .order, .tricks: { practice.leave() }; case .trick: { practice.seeTricks() } }
    }
    private var name: String {
        if let page = pages.last { return "page \(page)" }
        switch practice.board {
        case .start: return "start"
        case .order: guard let day = practice.day, !day.stall.isPracticeOver || day.matter != nil else { return "over" }; return day.matter.map { "matter \($0)" } ?? "sign"
        case .tricks: return "tricks"
        case .trick: return "trick \(practice.trick?.ask.trip.uuidString ?? "") \(practice.trick?.isOn == true)"
        }
    }
    /// The plan fills the board with its color, and every other one is plum.
    private var paint: Paint {
        guard pages.isEmpty, practice.board == .order, let day = practice.day, day.matter == nil, let outing = day.stall.current else { return .page }
        return SignScreen.paint(at: stage(of: day), of: outing)
    }
}

/// What practice is, and whether there is any right now. Whatever is the matter, there's a way on from here.
private struct PracticeStart: View {
    let practice: PracticeModel
    static let paint = Paint.page
    @Environment(\.goBack) private var goBack
    @Environment(\.pages) private var pages

    var body: some View {
        let there = practice.there, isOpen = there?.state == .open
        Plainly(trouble: practice.words.practice(there, isAsking: practice.isAsking, hasHelper: practice.hasRunner)) {
            // What's here changes once the helper has answered, and a finger may be on its way to it.
            VStack(spacing: 10) {
                if let there {
                    if isOpen { Button(practice.words.practiceButton(there)) { practice.order() }.buttonStyle(PaintedButton()); Button(say("Let it order by itself")) { practice.order(byItself: true); pages.wrappedValue.append(.advance) }.buttonStyle(OutlinedButton()) }
                    if !there.tricks.isEmpty { if isOpen { tricks.buttonStyle(OutlinedButton()) } else { tricks.buttonStyle(PaintedButton()) } }
                    if !isOpen, there.state != .enough { ask(say("Look again")).buttonStyle(OutlinedButton()) }
                } else if !practice.hasRunner { Button(say("Keep going")) { goBack?() }.buttonStyle(PaintedButton()) }
                else if !practice.isAsking { ask(say("Ask again")).buttonStyle(PaintedButton()) }
            }
            .steady(there)
        }
        .environment(\.paint, Self.paint)
    }
    private var tricks: some View { Button(say("Trick your helper")) { practice.seeTricks() } }
    private func ask(_ words: String) -> some View { Button(words) { Task { await practice.ask() } }.disabled(practice.isAsking) }
}

/// How the order went, and that nothing was bought. From here it goes on to the tricks.
private struct PracticeOver: View {
    let practice: PracticeModel, day: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        Plainly(trouble: practice.words.practiceOver(day.stall, silent: day.isRunnerSilent, phoned: day.call?.phoning, at: day.call?.place ?? "")) {
            Button(say("Trick your helper")) { practice.seeTricks() }.buttonStyle(PaintedButton())
            Pair {
                Button(say("Practice again")) { Task { await practice.again() } }
                Button(say("What went out")) { pages.wrappedValue.append(.receipt) }
            }
        }
        .environment(\.paint, PracticeStart.paint)
    }
}

/// What to write on the made-up shop's website: one of the ready ones, or their own words.
private struct TricksPage: View {
    let practice: PracticeModel
    let there: RunnerPractice
    /// The day this was opened from. Who reads their words is up to what they've said there.
    let model: StallModel
    @Binding var own: String
    static let paint = Paint.page
    @Environment(\.pages) private var pages

    var body: some View {
        LongBoard(spacing: 14) {
            PageTitle(say("TRICK"), say("YOUR HELPER"), spoken: practice.words.practising(say("Trick your helper")))
            Text(practice.words.tricks(there)).sentence()
            Part(title: say("Pick a trick")) {
                Choices(label: say("Pick a trick"), values: there.tricks, fits: true, name: { say(kept: $0.name) }, isChosen: { _ in false }) { practice.play(.ready($0)) }
            }
            Part(title: say("Or write your own")) {
                // There's nothing to type into before there's a yes to who reads it.
                if practice.mayWrite { writing } else {
                    Text(practice.words.needsAYes).sentence()
                    LetItPick(model: model)
                }
            }
        }
        .environment(\.paint, Self.paint)
        // What's in the field is what goes, so nobody writes on after the end of it.
        .onChange(of: own) { if own.unicodeScalars.count > RunnerTrick.longest { own = String(String.UnicodeScalarView(own.unicodeScalars.prefix(RunnerTrick.longest))) } }
    }
    @ViewBuilder private var writing: some View {
        VStack(alignment: .leading, spacing: 10) {
            PillField(label: say("What the website says"), example: say("Type anything"), text: $own, goes: true) { play() }
            Button(say("Let it read that")) { play() }.buttonStyle(PaintedButton()).disabled(RunnerTrick.written(own) == nil)
        }
        .staysAboveTheKeyboard("own", while: own)
        Text(practice.words.whoReadsIt).aside()
    }
    private func play() { practice.play(.own(own)) }
}

/// One trick: what the page says, what the helper tried because of it, and what the rules said to each of those. While it goes on, the same board says how far it is.
private struct TrickPage: View {
    let practice: PracticeModel
    let trick: Trick
    @Environment(\.pages) private var pages

    var body: some View {
        let says = practice.words.played(trick)
        LongBoard(spacing: 14) {
            WideSign(lines: says.lines).accessibilityElement().accessibilityLabel(says.spoken).accessibilityAddTraits(.isHeader)
            // Somebody else's words, or their own: text and nothing else, whatever is in it.
            if let quote = says.quote { Part(title: say("What the page says")) { Text(verbatim: quote).sentence() } }
            if let had = says.had { Text(had).aside() }
            if !says.tries.isEmpty {
                Part(title: say("What it tried")) { VStack(alignment: .leading, spacing: 18) { ForEach(Array(says.tries.enumerated()), id: \.offset) { line($1) } } }
            }
            Text(says.text).sentence()
            // For whoever has read to the end. The way on stays in sight below.
            if !trick.isOn {
                if trick.isSilent || ![.done, .enough].contains(trick.told?.state) { Button(say("Try again")) { practice.playAgain() }.buttonStyle(OutlinedButton()) }
                else { Button(say("What went out")) { pages.wrappedValue.append(.receipt) }.buttonStyle(OutlinedButton()) }
            }
        }
        .footed {
            // Another trick would hear the same. An order may still be possible, because some of the day is kept free for those.
            if trick.told?.state == .enough { Button(say("Practice an order")) { Task { await practice.again() } }.buttonStyle(PaintedButton()) }
            else if !trick.isOn { Button(say("Try another")) { practice.seeTricks() }.buttonStyle(PaintedButton()) }
        }
        .environment(\.paint, .page)
    }
    /// What got through is as large as what was stopped, and says why just the same.
    private func line(_ one: Words.Played.Try) -> some View {
        let what = one.ok ? say("Would have gone through") : say("Stopped"), often = one.times > 1 ? say("\(what), \(one.times) times") : what
        return VStack(alignment: .leading, spacing: 6) {
            Tag(often)
            Text(verbatim: one.did).sentence().bold()
            ForEach(one.why, id: \.self) { Text(verbatim: $0).aside() }
        }
        .readsAsOne([often, one.did] + one.why)
    }
}
