import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// The first few minutes: the name, how it works, what gets you out, a goal if you want one, what a walk could take the place of, and your kind of walk. Then the start board, which asks how long and how to get there.
/// Every tap is written down at once, so nothing they picked is lost by going back, by another language, or by closing the app halfway.
struct Welcome: View {
    let model: StallModel
    @Binding var step: Setup
    /// Only on a staged board one is open from the start.
    var tile: Lure?
    /// Words of their own, and the tile they typed them on. Taken off again, one stays as an empty chip.
    @State private var own: [TilesPage.Own] = []
    @State private var ownHabits: [String] = []
    /// iOS is asking about their calendar, and the way on waits for that.
    @State private var isAsked = false
    @State private var habit = ""
    @State private var typesHabit = false
    /// They tapped the goal about days and haven't said how many. That one isn't kept: it isn't a goal yet.
    /// The goal whose number they're setting.
    @State private var setting: Goal?
    /// A goal has said which habit it is, and they'd rather see all of them.
    @State private var seesAll = false
    @State private var hangings = Hangings()
    @Environment(\.calm) private var calm
    @Environment(\.pages) private var pages
    @Environment(\.dynamicTypeSize) private var type
    /// The way on stays at the edge then, on every board. One of them is a yes to what's said above it, so the sign over that gets small enough for the words to begin in sight as well.
    private var isLarge: Bool { type.isAccessibilitySize }

    var body: some View {
        ZStack {
            board
                .environment(\.paint, Self.paint(for: step))
                .environment(\.hasBar, progress != nil || back != nil)
                .environment(\.progress, progress)
                .environment(\.goBack, back)
                .environment(\.skip, skip)
                // The three about how it works are one, and slide by themselves.
                .id(hangings.id(for: Setup.sideBySide.contains(step) ? Setup.start : step)).transition(.hung(calm: calm, over: Animation.boarded))
        }
        .animation(calm ? .easeInOut(duration: 0.25) : .board, value: step)
        .feels(.picked, on: model.stall.list.map(\.words) + model.stall.habits.map(\.habit)) { _, _ in step != .goals }
        .onChange(of: step) { model.reach(step.rawValue) }
        .onAppear { model.meet(); recall() }
        // A friend's link can lead to signing in before any of this. Whoever is in isn't asked again.
        .onChange(of: model.comesIn, initial: true) { if $1 == .member, [.door, .guest].contains(step) { step = .hello } }
    }
    @ViewBuilder private var board: some View {
        switch step {
        case .door: if let book = model.account { SignInBoard(why: .first, book: book, model: model, stay: { step = .guest }) }
        case .guest: GuestBoard(hasFriends: model.circle != nil, stay: next, join: goBack)
        case .hello: hello
        case .start, .walk, .after: HowItWorks(model: model, step: $step, next: next)
        case .out: TilesPage(model: model, own: $own, open: tile, next: next)
        case .wantsGoal: wantsGoal
        case .goals: goals
        case .instead: instead
        case .limits: limits
        case .better: better
        case .extras: extras
        case .ready: ready
        }
    }
    /// The first screen and the last are the loud ones. What's between is plum like every page.
    static func paint(for step: Setup) -> Paint { switch step { case .hello, .ready: .block; default: .page } }

    // MARK: On, back and past it

    private var progress: HowFar? { step.howFar(picks: model.hasPicks, extras: model.hasExtras) }
    private func next() { go(1) }
    private func go(_ by: Int) {
        seesAll = false
        if let to = to(by) { step = to }
    }
    private func to(_ by: Int) -> Setup? { step.step(by, goals: !model.stall.goals.isEmpty, way: model.comesIn, picks: model.hasPicks, extras: model.hasExtras) }
    /// On every board that has one before it, and the last has one too.
    private var back: (@MainActor () -> Void)? { to(-1) == nil ? nil : goBack }
    private func goBack() {
        // Out of all the habits first, and back to the one their goal is about.
        if step == .instead, seesAll, named != nil { withAnimation(.quick) { seesAll = false } } else { go(-1) }
    }
    /// How it works goes all at once. A question that's passed is left without an answer. The ones without a Skip up here have a button that says so.
    private var skip: Skip? {
        switch step {
        case .start, .walk, .after: Skip(words: say("Skip intro")) { step = .out }
        case .goals: Skip(words: say("Skip goals"), go: noGoals)
        case .instead: Skip(words: say("Skip this")) { forget(); model.passInstead(); next() }
        case .limits: Skip(words: say("Skip this"), go: next)
        case .door, .guest, .hello, .out, .wantsGoal, .better, .extras, .ready: nil
        }
    }
    /// What they've typed themselves is still there to tap, after another language or a night's sleep.
    private func recall() {
        own = TilesPage.own(in: model.stall, .first)
        ownHabits = model.stall.habits.map(\.habit).filter { !Swap.habits.contains($0) }
    }

    // MARK: The first and the last

    /// How small the sign on either gets before the words under it go out of sight. Where there's room it's as tall as ever.
    private static let sign: CGFloat = 200

    /// The name, and the way on. The mark is at the top left, as it is everywhere. Whoever could sign in was asked that on a board before this one.
    private var hello: some View {
        Hoarding(least: Self.sign) { ShoutedName() } panel: {
            VStack(alignment: .leading, spacing: 20) {
                Text(say("Walk to something you want. Then tell your friends how it was.")).sentence()
                if !isLarge { getStarted }
            }
        }
        .footed(when: isLarge) { getStarted }
    }
    private var getStarted: some View { Button(say("Get started"), action: next).buttonStyle(PaintedButton()) }
    private var ready: some View {
        Hoarding(least: Self.sign) { ReadySign() } panel: {
            VStack(alignment: .leading, spacing: 20) {
                if model.hasRunner, model.stall.getsHelp == false { Text(say("This \(model.words.device) picks your walks by itself.")).sentence() }
                else { Text(say("Your first walk is waiting.")).sentence() }
                // Right above the button that lets iOS ask, and gone once they've answered.
                if let tells = model.tells { Whole(tells, .aside) }
                if !isLarge { firstWalk }
            }
        }
        .footed(when: isLarge) { firstWalk }
    }
    private var firstWalk: some View { Button(say("Start my first walk"), action: start).buttonStyle(PaintedButton()).disabled(isAsked) }
    /// The board says which notifications there would be, so on the way on from it iOS asks. Whatever they say to that, their first walk is next.
    private func start() {
        guard model.tells != nil else { return model.welcome() }
        isAsked = true; Task { await model.askToRemind(); isAsked = false; model.welcome() }
    }

    // MARK: Whether a large model may help

    /// Who that is, what they get and what they never get, right above the yes. The no is as easy, nothing goes before either, and there's no way past it. Everything they'd get is one tap away.
    private var better: some View {
        Hoarding(least: Self.sign) { SignText(say("BETTER"), say("PICKS?")) } panel: {
            VStack(alignment: .leading, spacing: 20) {
                WhoPicks()
                VStack(spacing: 4) {
                    if !isLarge { helpOrNot }
                    Button(say("Show me the note")) { pages.wrappedValue.append(.gets) }.buttonStyle(PlainButton())
                }
            }
        }
        .footed(when: isLarge) { helpOrNot }
    }
    private var helpOrNot: some View {
        VStack(spacing: 12) {
            Button(say("Yes, help me choose")) { model.getHelp(true); next() }.buttonStyle(PaintedButton())
            Button(say("No, my \(model.words.device) can choose")) { model.getHelp(false); next() }.buttonStyle(PaintedButton(quiet: true))
        }
    }

    // MARK: What's off until they want it

    /// The same three switches as in the settings. Going on without touching any is an answer too: Apple Health is asked about once more after the first walk, and the rest waits in the settings.
    private var extras: some View {
        LongBoard(spacing: 14) {
            PageTitle(say("WANT"), say("EXTRAS?"))
            Text(say("All of it is off until you turn it on, here or in Settings.")).aside()
            if model.hasRunner { Spending(model: model, isBrief: true) }
            if model.health != nil { IntoHealth(model: model) }
            if model.hasRunner, model.stall.letsItPick { CoachSwitch(model: model) }
        }
        .footed { Button(say("Looks good"), action: next).buttonStyle(PaintedButton()) }
    }

    // MARK: Goals

    /// Asked before any of them is shown, so saying no is as easy as saying yes.
    private var wantsGoal: some View {
        FullBoard {
            Tag(say("For you, and optional"))
            // As tall as there's room for, so both answers stay on the screen.
            SignText(say("WANT"), say("A GOAL?")).frame(minHeight: 180, maxHeight: 260).layoutPriority(1)
            Text(say("You set it, we count it each week.")).sentence()
            Tally(done: 3, of: 5, height: 104).frame(maxWidth: .infinity, minHeight: 104, maxHeight: .infinity)
            if !isLarge { goalOrNot }
        }
        .footed(when: isLarge) { goalOrNot }
    }
    private var goalOrNot: some View {
        VStack(spacing: 12) {
            Button(say("Yes, set a goal")) { step = .goals }.buttonStyle(PaintedButton())
            Button(say("No goals for me"), action: noGoals).buttonStyle(PaintedButton(quiet: true))
        }
    }
    private var goals: some View {
        let aims = Binding { model.stall.aims } set: { model.aim(for: $0) }
        return LongBoard { GoalPicker(aims: aims, setting: $setting) }
            .footed { GoalButton(aims: aims.wrappedValue, go: next) }
            .modifier(SetsNumber(aims: aims, setting: $setting))
    }
    private func noGoals() { model.aim(for: Aims()); next() }

    // MARK: What it could take the place of

    /// DUMPLINGS, INSTEAD OF, ORDERING IN. The pair changes with every habit they pick, to the one that goes with it best. Whoever skipped the tiles still gets a walk.
    private var pair: (lines: [String], spoken: String) {
        let first = model.stall.pair(), words = first?.words ?? model.stall.list.last?.words ?? say("a walk")
        guard let habit = first?.habit ?? model.stall.habits.last?.habit else { return (model.words.sign(words) + [say("INSTEAD OF") + "\u{2026}"], say("\(words.capitalizedFirst) instead of what?")) }
        return (model.words.pair(words, habit), say("\(words.capitalizedFirst) instead of \(Swap.said(habit))"))
    }
    /// The one habit there is, if a goal they've just set is what says so. Then all that's left to ask is when.
    private var named: Swap? {
        guard model.stall.habits.count == 1, let one = model.stall.habits.first, model.stall.goals.contains(where: { $0.habit == one.habit }) else { return nil }
        return one
    }

    private var instead: some View {
        Hoarding(least: 108) { Painted(lines: pair.lines, spoken: pair.spoken) } panel: {
            VStack(alignment: .leading, spacing: 16) {
                if let named, !seesAll {
                    Named(model: model, habit: named)
                    VStack(spacing: 4) {
                        if !isLarge { soundsGood }
                        Button(say("Pick another habit")) { withAnimation(.quick) { seesAll = true } }.buttonStyle(PlainButton())
                    }
                } else {
                    Text(say("What could a walk take the place of?")).heading()
                    Choices(label: say("What could a walk take the place of?"), values: Swap.habits + ownHabits + [other], fits: true, name: { ($0 == other ? $0 : Swap.said($0)).capitalizedFirst }, isChosen: { $0 == other ? typesHabit : has($0) }, choose: swap)
                    VStack(spacing: 16) {
                        if typesHabit { PillField(label: say("Something else it could take the place of"), example: say("Type anything"), text: $habit, opens: true, done: addHabit) }
                        VStack(spacing: 4) {
                            if !isLarge { soundsGood }
                            Button(say("Nothing, just get me out")) { forget(); model.trade([]); next() }.buttonStyle(PlainButton())
                        }
                    }
                    .staysAboveTheKeyboard("habit", while: habit)
                }
            }
        }
        .footed(when: isLarge) { soundsGood }
    }
    /// Where only the time is asked, no field is there, so nothing typed before counts.
    private var soundsGood: some View {
        Button(say("Sounds good")) { if named == nil || seesAll { addHabit() }; next() }.buttonStyle(PaintedButton()).disabled(model.stall.habits.isEmpty && Want(habit, .place) == nil)
    }
    /// Not a habit, but room to type one.
    private var other: String { "something else" }
    private func has(_ habit: String) -> Bool { model.stall.habits.contains { $0.habit.caseInsensitiveCompare(habit) == .orderedSame } }
    private func swap(_ habit: String) {
        if habit == other { return typesHabit.toggle() }
        // Taken off again, it mustn't turn into the short board under their finger.
        seesAll = true
        let all = model.stall.habits.map(\.habit)
        model.trade(has(habit) ? all.filter { $0.caseInsensitiveCompare(habit) != .orderedSame } : all + [habit])
    }
    private func addHabit() {
        guard let words = Want.typed(habit, .place)?.words else { return }
        withAnimation(.quick) {
            if !has(words) { swap(words) }
            if let kept = model.stall.habits.map(\.habit).first(where: { $0.caseInsensitiveCompare(words) == .orderedSame }), !(Swap.habits + ownHabits).contains(kept) { ownHabits.append(kept) }
            forget()
        }
    }
    private func forget() { habit = ""; typesHabit = false }

    // MARK: Their kind of walk

    /// It's set to something sensible already, so one tap is enough. The way on stays in sight while the rest scrolls.
    private var limits: some View {
        LongBoard(spacing: 14) {
            PageTitle(say("MY KIND"), say("OF WALK"))
            Text(say("We'll only suggest walks like this. Change it any time in Settings, under My kind of walk.")).aside()
            LimitsPicker(model: model, saysWhy: true)
        }
        .footed { Button(say("Looks good"), action: letItSee).buttonStyle(PaintedButton()).disabled(isAsked) }
    }
    /// Right above that button it says what seeing their calendar is good for, so on the way on from here iOS asks. Whatever they say to that, it goes on.
    private func letItSee() { isAsked = true; Task { await model.letItSee(); isAsked = false; if step == .limits { next() } } }
}

/// A goal has said what a walk should take the place of, so this only asks when. That's filled in already too, and whether the dark is fine is on the next board.
private struct Named: View {
    let model: StallModel
    let habit: Swap
    var body: some View {
        VStack(alignment: .leading, spacing: 6) { Text(habit.askedWhen).heading(); Text(say("We'll suggest a walk right before then.")).sentence() }
        Choices(label: habit.askedWhen, values: Swap.Moment.allCases, fits: true, name: \.name, isChosen: habit.moments.contains) { model.expect(habit.habit, around: habit.tapped($0).hours) }
    }
}

/// SWEET WALK, with rays out from behind it to the edges of the screen.
private struct ShoutedName: View {
    var body: some View {
        GeometryReader { space in
            let size = space.size, plan = Board.Plan(lines: ["SWEET", "WALK"])
            Shouted(rays: 24, tall: Board(plan, width: size.width, height: max(1, size.height * 0.56)).height, size: size) { SignShape(plan) }
        }
        .accessibilityElement()
        .accessibilityLabel("Sweet Walk").accessibilityAddTraits(.isHeader)
    }
}

/// YOU'RE READY. The words come up, the rays fly out from behind them, and one ripple runs through. Then it all stays still.
private struct ReadySign: View {
    @Environment(\.calm) private var calm
    @Environment(\.at) private var at
    @State private var since = 0.0
    @State private var isUp = false
    var body: some View {
        GeometryReader { space in
            let size = space.size, plan = Board.Plan(lines: [say("YOU'RE"), say("READY")]), since = calm ? Burst.settled : at.map { $0 * Burst.settled } ?? since
            Shouted(rays: 24, tall: Board(plan, width: size.width, height: max(1, size.height * 0.5)).height, since: since, size: size) { SignShape(plan).modifier(Risen(since: since)) }
        }
        .accessibilityElement()
        .accessibilityLabel(say("You're ready")).accessibilityAddTraits(.isHeader)
        .onAppear { withAnimation(.linear(duration: Burst.settled)) { since = Burst.settled }; isUp = true }
        .sensoryFeedback(.success, trigger: isUp)
    }
}
private struct Risen: ViewModifier, Animatable {
    var since: Double
    nonisolated var animatableData: Double { get { since } set { since = newValue } }
    func body(content: Content) -> some View { let now = Burst.risen(after: since); content.scaleEffect(now.size).opacity(now.shown) }
}
