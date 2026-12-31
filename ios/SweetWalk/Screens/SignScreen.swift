import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// One outing from the plan to the word for it. The same rays are the price, then the walk, then the noise you make about it.
struct SignScreen: View {
    enum Stage: Equatable {
        case offer, going, walking(since: Date), paid
        /// Minutes walked so far, and never more than the walk has.
        func walked(of outing: Outing, now: Date) -> Int {
            guard case .walking(let since) = self else { return 0 }
            return min(outing.minutes, max(0, Int(now.timeIntervalSince(since) / 60)))
        }
    }
    let outing: Outing
    /// While the suggestion is up this is the plan behind it, ready to be turned to.
    let stage: Stage
    let model: StallModel
    /// What there is to do ahead, as whoever put this board up knew it. A board that's on its way out keeps it, so it doesn't lay itself out once more while the next one fades in over it.
    let toDo: Ahead?
    let turnOver: @MainActor () -> Void
    /// A yes to "Instead of ordering in?" For a moment there's nothing on the board but that.
    @State private var cameTrue = false
    /// How tall the facts under the ring are.
    @State private var told: CGFloat = 0
    /// What they're typing that they found. It's kept here, so neither way on loses it.
    @State private var find = ""
    /// How tall the screen is, and how much of that a board gets. The keyboard doesn't make either any smaller.
    @State private var screen = CGSize.zero
    /// How tall everything is that's said and asked once they're there. It's never less than this, so on the smallest phone nothing jumps to the foot once it's been measured.
    @State private var asked: CGFloat = 320
    /// Which of the questions after a walk is up. They come one at a time, each in the place of the one before.
    @State private var question = Question.how
    private enum Question { case how, found, instead }
    @Environment(\.pages) private var pages
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.calm) private var calm
    @Environment(\.at) private var at
    @Environment(\.isShort) private var isShort
    @Environment(\.accessibilityVoiceOverEnabled) private var isHeard
    /// There's no such shop, so nothing here shows the way to it, says what's there, or asks somebody along.
    @Environment(\.isPractice) private var isPractice
    private var paid: Bool { stage == .paid }
    /// Large words need the whole width, so they leave the ring's side and join the decision.
    private var isLarge: Bool { type >= .xxLarge }

    var body: some View {
        // Time goes by while a board is up: minutes walked, when to leave, and the day a plan is for.
        TimelineView(.periodic(from: .now, by: 5)) { _ in
            Hoarding(least: least, turnOver: turnOver) { Painting(outing: outing, stage: stage, model: model, sign: sign, says: onTheWay, facts: isLarge ? nil : facts, told: $told, isLarge: isLarge, shout: shout, spoken: spoken, turnOver: turnOver) } panel: { panel } notice: { above } other: { BackOfSign(outing: outing, model: model, isThere: stage == .paid) { atTheFoot } }
                .animation(.quick, value: stopped)
                .footed(when: hasFoot) { stays }
        }
        .onGeometryChange(for: CGSize.self) { CGSize(width: $0.size.height + $0.safeAreaInsets.top + $0.safeAreaInsets.bottom, height: $0.size.height) } action: { if $0.width != screen.width || $0.height > screen.height { screen = $0 } }
        .overlay { if let pair, cameTrue || at != nil { CameTrue(lines: pair, rays: outing.minutes, isUp: $cameTrue, hasFoot: hasFoot) { stays }.transition(.fade) } }
        .animation(.easeOut(duration: 0.2), value: cameTrue)
        // This board can stay for the next walk as well.
        .onChange(of: outing.id) { question = .how }
        // Its own color, all over the screen for a moment. Nothing waits for it, and a tap is enough of it.
        .overlayPreferenceValue(Landmarks.self) { marks in
            if cheers, let word = marks[.word] {
                Plays { model.cheered() } content: { share in
                    GeometryReader { space in Spills(share: share, purpose: outing.purpose, word: Board.Plan(lines: Shout.sweet.lines), from: space[word], to: marks[.today].map { space[$0] }) }
                }
                .ignoresSafeArea().contentShape(.rect).onTapGesture { model.cheered(); model.hush(.arrives) }
            }
        }
        .preference(key: GroundKey.self, value: cameTrue ? Paint.afterAWalk.turned.ground : nil)
        .feels(.swapped, on: slice?.tookItsPlace) { _, did in did == true }
        .onChange(of: stopped) { if $0 == nil, $1 != nil { model.chime(.stopped) } }
    }

    /// Whether the walk has only just ended. Whoever has asked for less motion is at the end of that already, and so is whoever listens.
    private var cheers: Bool { paid && model.cheers == outing.id && !calm && !isHeard && at == nil }
    /// Once they're there, there can be more to say than a phone has room for, and on the smallest there always is. Then the ways on stay at the foot, and the rest scrolls behind them.
    private var hasFoot: Bool { paid && asked + Self.around + least > screen.height }
    /// What's always there besides: the buttons at the top, the two rows at the foot, and the room between it all.
    private static let around: CGFloat = 66 + 24 + 18 + 62 + 4 + 48 + 10
    /// What the letters and the ring need at least. Beside something to do ahead or something arranged, or a helper that was stopped, they get by with less.
    private var least: CGFloat { room(paid ? 116 : proposal != nil ? 195 : stopped != nil || stage == .going && !model.arranged.isEmpty ? 220 : 260) }
    /// The facts are never cut or covered. A long name takes its room from the letters first, and only where they'd be smaller than the name does the board get taller. On the smallest phone the letters give a little more, or the last row would be cut off at its foot.
    private func room(_ letters: CGFloat) -> CGFloat { max(letters, isLarge || facts == nil ? 0 : told + 42 + (isShort ? 104 : 140)) }

    /// Something that can't wait, or that they have to know. The letters make room for it, so no button on the plan moves.
    @ViewBuilder private var above: some View {
        if let stopped { Stopped(blocked: stopped) } else if stage == .going, let none = model.unreminded(outing) { ToSettings(words: none, .sentence, .notifications).transition(.fade) }
    }

    // MARK: What it says

    /// In large letters. Once they've said yes that's the plan, and not the thing any more. Behind the suggestion it's there already, so nothing changes while the board turns.
    private var sign: [String] {
        switch stage {
        case .offer, .going: model.words.plan(outing, run).lines
        case .walking, .paid: model.words.sign(outing)
        }
    }
    /// Under the walk.
    private var onTheWay: String? { if case .walking = stage { model.words.onTheWay(outing, left: outing.minutes - stage.walked(of: outing, now: model.now)) } else { nil } }
    /// Under the ring of a plan: the same few things as on the suggestion. Nobody finds a made-up shop on a map.
    private var facts: Facts? {
        switch stage {
        case .offer, .going: Facts(place: isPractice ? nil : outing.spot.name, go: open, isCentered: !isLarge, facts: model.words.plan(outing, now: model.now))
        case .walking, .paid: nil
        }
    }
    private var open: (@MainActor () -> Void)? {
        guard !isPractice else { return nil }
        return { model.show(outing.spot) }
    }
    private var spoken: String {
        switch stage {
        case .offer, .going: model.words.practising("\(model.words.plan(outing, run).spoken). \(model.words.spoken(outing))")
        case .walking: model.words.practising(outing.way == .bike ? say("Riding to \(outing.words)") : outing.way == .run ? say("Running to \(outing.words)") : say("Walking to \(outing.words)"))
        case .paid: shout.name
        }
    }
    private var run: Run? { model.run(for: outing) }
    /// Said on every board until they're there. By then it's about how it was.
    private var stopped: Words.Blocked? { paid ? nil : run.flatMap(model.words.stopped) }
    private var slice: Stall.Slice? { model.stall.crate.first { $0.id == outing.id } }
    private var shout: Shout { slice?.shout ?? .sweet }

    // MARK: One decision

    private var panel: some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 18) {
                if isLarge, let facts { facts } else if isLarge, let onTheWay { Lines(onTheWay).sentence() }
                switch stage {
                case .offer, .going: going
                case .walking: walk
                case .paid: finish
                }
            }
            .id(about).transition(.handover)
        }
        .animation(.quick, value: about)
        .modifier(Roomy(when: isOut))
    }
    /// From when they leave there's little to say and nothing to compare.
    private var isOut: Bool { switch stage { case .offer, .going: false; case .walking, .paid: true } }
    /// One at a time. Each fades out before the next fades in.
    private var about: String { switch stage { case .offer, .going: "leave?"; case .walking: "there?"; case .paid: "how was it?" } }

    // MARK: The plan

    /// A plan for another day has nothing to leave for yet. One that's on its way out because they've just left it for the walk still says that they may.
    private var mayLeave: Bool {
        if stage == .going, case .walking = model.stall.phase { return true }
        return stage == .offer ? model.now >= model.calendar.startOfDay(for: outing.leave) : model.stall.mayLeave(now: model.now, calendar: model.calendar)
    }
    /// The one thing there is to do ahead. The button hands back this same value, so what's signed is what stood here.
    /// Whether they take orders on their page is anybody's guess. Where nobody knows if they're open either, that's the one to find out first. And a friend who still goes by the old plan is told before that, too.
    private var ahead: Ahead? { if stage == .going || isWalking, let ahead = toDo { if case .maybe = ahead, model.nobodySays(outing) || model.untold(on: outing) != nil { nil } else { ahead } } else { nil } }
    /// What nobody needs isn't asked about. It only has its quiet button.
    private var proposal: Words.Proposal? { ahead.flatMap { if case .could = $0 { nil } else { model.words.proposal($0, for: outing, run, canCall: model.reach.calls, now: model.now) } } }
    private var isWalking: Bool { if case .walking = stage { true } else { false } }
    /// Whether there's a button for it. Otherwise it's only good to know.
    private var asks: Bool { proposal?.button != nil }
    /// Their own page to order on, beside the helper's offer. Or the number they've asked at, for once more. Or one that nobody needs to go there, as long as nothing else has that place.
    private var own: Page? { switch ahead { case .ready(_, let own), .turnOn(let own), .signIn(_, let own): own; case .asked(let page, _) where page.isText || model.reach.calls: page; case .could(let page) where !invites && !looksUp: page; default: nil } }
    @ViewBuilder private var going: some View {
        NotQuite(outing: outing, model: model, isPlan: true)
        // Who comes along is the first thing it says, and how far that has got.
        let notes = [model.alongside(outing), model.words.says(outing, isExpected: model.stall.isExpected(outing), now: model.now)].compactMap(\.self)
        if !notes.isEmpty { Whole(notes.joined(separator: " "), .sentence) }
        if let proposal {
            // A table that's held already says so in the letters, and the rest of it is one line.
            if !model.arranged.isEmpty { Arranged(model: model) }
            Offered(proposal: proposal, isHelpers: isHelpers) { if isCrowded { whatsThere } else if isAlone { askMe } }.transition(.handover)
                // Which time suits them depends on the weather and on what else is on that day, so that's known before they pick one.
                .task(id: ahead) { if case .hold = ahead { await model.lookAtThatDay() } }
        } else { Arranged(model: model, asks: run?.isPending == true || model.stall.former != nil) }
        if stage == .going { phones }
        // What it says about a friend can take a line more by itself, and then every button is somewhere else.
        decision.steady(model.alongside(outing))
    }
    /// What stands at the foot of the card on its back: just what's there in front, at the same spot. Where something is ordered down here, what it costs and who's paid comes along.
    @ViewBuilder private var atTheFoot: some View {
        switch stage {
        case .offer, .going:
            VStack(alignment: .leading, spacing: 18) {
                if let proposal, asks || isAlone { Offered(proposal: proposal, isHelpers: isHelpers) { if isCrowded { whatsThere } else if isAlone { askMe } } }
                decision.steady(model.alongside(outing))
            }
        case .walking: outHere
        case .paid: if !hasFoot { ways } else if !pinsBoth { onward }
        }
    }
    /// Nobody says if it's open then, so there's a tap that shows the place on Apple Maps. It stands where something was that's on the other side as well, or that they get once they leave: a plan never has a fifth thing to tap.
    private var looksUp: Bool { !asks && model.nobodySays(outing) }
    private var invites: Bool { model.offersToAsk(on: outing) }
    /// Their page and the helper's offer have the two large buttons, and there's a third thing to do as well. Then "What's there?" goes up to the offer.
    private var isCrowded: Bool { asks && own != nil && (mayLeave || invites) }
    private var isHelpers: Bool { switch ahead { case .ready, .byItself, .turnOn, .hold, .signIn: true; default: false } }
    /// It goes in without a tap. Whoever would rather be asked says so with one, and then this is what every order is.
    private var isAlone: Bool { if case .byItself = ahead { true } else { false } }
    private var askMe: some View { Button(say("Ask me this time")) { withAnimation(.quick) { model.asksThisTime() } }.buttonStyle(PlainButton(wide: false)) }
    /// Leaving is all there is to do, so the way has a place in front as well. With anything else on offer it's on the other side.
    private var hasRoom: Bool { mayLeave && !isPractice && !asks && own == nil && !invites && !looksUp }
    private var whatsThere: some View { TurnsOver(words: say("What's there?"), turn: turnOver) }
    private var decision: some View {
        VStack(spacing: 10) {
            // Like the card it grew out of: two outlined buttons over the one that counts.
            if hasRoom { OnACard { Button { model.showTheWay(outing.spot) } label: { Outward(words: say("Show the way")) }.does(.way); whatsThere }.environment(\.turnsAt, .center) }
            // Each place keeps its meaning for a moment before it takes a tap, and most of all where a price turns up.
            ZStack {
                if asks { first } else if mayLeave || isPractice { leave } else if invites { AskButton(outing: outing, model: model) } else if model.mayPutIn { PutIn(model: model) } else { Button(say("Show the way")) { model.showTheWay(outing.spot) }.does(.way) }
            }
            .buttonStyle(PaintedButton()).steady(First(ahead: asks ? ahead : nil, mayLeave: mayLeave))
            // A plan for another day is the one that gets forgotten, so whoever keeps their own calendar can put it in right here. Today's has that on the other side.
            // Once a friend has been asked there's nothing left to do about it, unless they go by something that isn't so any more.
            let mate = model.stall.mate(on: outing), isTheirTurn = outing.friend != nil && mate?.word == nil || model.untold(on: outing) != nil
            let isFree = !mayLeave || model.arranged.isEmpty && !isTheirTurn, looksHere = looksUp && isFree
            // When it's just them nobody brings up a friend, so their calendar has the first place and isn't here a second time.
            let putsIn = !mayLeave && model.mayPutIn && (asks || invites), hasMore = invites || own != nil || asks && mayLeave || looksHere || putsIn
            if hasMore, asks || own != nil || looksHere || !isPractice && mayLeave || putsIn {
                ZStack { if let own { Button { model.turnTo(own) } label: { Outward(words: model.words.button(own)) } } else if asks, mayLeave { leave } else if looksHere { LookItUp(outing: outing, model: model) } else if putsIn { PutIn(model: model) } else { AskButton(outing: outing, model: model) } }
                    .buttonStyle(OutlinedButton()).steady(First(ahead: own.map { .page($0) }, mayLeave: asks && mayLeave, looksUp: looksHere))
            }
            if isPractice { Button(say("Change of plan")) { model.changeOfPlan() }.buttonStyle(PlainButton()) } else if hasRoom { Button(say("Change of plan")) { model.rethink() }.buttonStyle(PlainButton()) } else { Pair {
                // Leaving moves down here when their page and the helper's offer have the two above, and that too takes a moment.
                ZStack { if isCrowded { if mayLeave { leave } else { AskButton(outing: outing, model: model) } } else { whatsThere } }
                    .steady(isCrowded ? mayLeave : nil)
                Button(say("Change of plan")) { model.rethink() }
            } }
            if isHelpers, type.isAccessibilitySize { WhosMyHelper(); if isAlone { askMe }; if isCrowded { whatsThere.buttonStyle(PlainButton()).environment(\.turnsAt, .center) } }
        }
    }
    private struct First: Equatable { let ahead: Ahead?, mayLeave: Bool; var looksUp = false }
    @ViewBuilder private var first: some View {
        switch ahead {
        // It leads to the last look, and the yes is there and nowhere else.
        case .ready: Button(say("See the order")) { pages.wrappedValue.append(.lastLook) }
        // What stands here next is the order itself, with its price. That's another button, and it takes no taps at first.
        case .turnOn: Button(proposal?.button ?? "") { pages.wrappedValue.append(.budget) }
        case .hold: Button(proposal?.button ?? "") { pages.wrappedValue.append(.hold) }
        case .page(let page), .maybe(let page): Button { model.turnTo(page) } label: { Outward(words: proposal?.button ?? "") }
        case .ask(let page, _): Button { model.turnTo(page) } label: { if page.isText || model.reach.calls { Outward(words: proposal?.button ?? "") } else { Text(proposal?.button ?? "") } }
        case .asked(let page, _): Button(proposal?.button ?? "") { withAnimation(.quick) { model.theyAnswered(page) } }
        // Once they're in, what stands here is the order itself or the times for a table.
        case .signIn: Button(proposal?.button ?? "") { pages.wrappedValue.append(.signIn(.helper)) }
        case .could, .early, .there, .byItself, nil: EmptyView()
        }
    }
    private var leave: some View { Button(say("Leave now")) { model.setOff() } }

    // MARK: The walk

    @ViewBuilder private var walk: some View {
        if let along = model.alongside(outing) { Told(words: along) }
        // Out here only what was asked for is worth a line. Whoever left before anybody knew what it costs can still say yes to it.
        if let proposal {
            Offered(proposal: proposal, isHelpers: false) { EmptyView() }.transition(.handover)
            first.buttonStyle(OutlinedButton()).steady(ahead)
        } else { Arranged(model: model) }
        // Nobody tapped for that one, so the way out of it is right here.
        if model.mayCallItOff { Button(say("Call it off")) { withAnimation(.quick) { model.callsItOff() } }.buttonStyle(OutlinedButton()) }
        phones
        outHere
    }
    /// Only where they can really be phoned, and gone once they're there.
    @ViewBuilder private var phones: some View { if let call = model.call, call.isOffered { CallRow(call: call, model: model).transition(.fade) } }
    private var outHere: some View {
        VStack(spacing: 4) {
            Button(say("I'm there")) { model.arrive() }.buttonStyle(PaintedButton())
            if isPractice { Button(say("Change of plan")) { model.changeOfPlan() }.buttonStyle(PlainButton()) } else {
                Pair {
                    Button(say("Show the way")) { model.showTheWay(outing.spot) }.does(.way)
                    whatsThere.between()
                    Button(say("Change of plan")) { model.changeOfPlan() }
                }
            }
        }
    }

    // MARK: How it was

    @ViewBuilder private var finish: some View {
        if let slice {
            VStack(alignment: .leading, spacing: 12) {
                WeekRow(model: model)
                if let days = model.words.inARow(model.streak) { Whole(days, .heading).accessibilityAddTraits(.isHeader) }
                ForEach([model.words.atTheCounter(run)].compactMap(\.self) + model.words.seats(model.stall), id: \.text) { line in
                    VStack(alignment: .leading, spacing: 2) { if let heading = line.heading { Whole(heading, .heading).accessibilityAddTraits(.isHeader) }; Lines(line.text).aside() }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Told(words: model.words.went(slice))
                    // It can come in a moment later and moves what's under it, so that takes no taps for as long as a finger needs to stop.
                    if let walked = model.walked(on: outing.id).flatMap(model.words.onThisWalk) { Text(walked).aside().transition(.fade) }
                }
                .animation(.quick, value: model.walked(on: outing.id))
                questions(slice).padding(.top, 4)
                if slice.isCoached == true, model.stall.goals.contains(.outFiveDays) { WithCoach(slice: slice, model: model) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { asked = $0 }
            .task(id: outing.id) { await model.waitForCount(of: outing.id) }
            if !hasFoot { ways } else if !pinsBoth { onward }
        }
    }
    /// All of them have the same room, as much as the longest needs, so nothing else moves when the next one comes. Those that aren't up are out of everybody's way.
    private func questions(_ slice: Stall.Slice) -> some View {
        let all: [Question] = [.how, .found] + (slice.insteadOf == nil ? [] : [.instead])
        return ZStack(alignment: .topLeading) {
            ForEach(all, id: \.self) { one in
                card(one, all, slice)
                .opacity(one == question ? 1 : 0).allowsHitTesting(one == question).isAway(one != question)
                .accessibilityAction(named: say("Question before")) { step(-1, all, slice) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
        // Sideways only, so the board still scrolls under the same finger.
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { if abs($0.translation.width) > abs($0.translation.height) * 1.5 { step($0.translation.width < 0 ? 1 : -1, all, slice) } })
    }
    private func card(_ one: Question, _ all: [Question], _ slice: Stall.Slice) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Whole(wording(one, slice), .heading).accessibilityAddTraits(.isHeader)
                Dots(count: all.count, at: all.firstIndex(of: one) ?? 0) { step(1, all, slice) }
            }
            switch one {
            case .how: Choices(label: say("How it was"), values: Shout.allCases, fits: true, name: \.name, isChosen: { $0 == slice.shout }, choose: { model.pick($0); step(1, all, slice) }).steady(model.walked(on: outing.id).flatMap(model.words.onThisWalk))
            case .found: Finds(outing: outing, slice: slice, model: model, typed: $find, add: addFind)
            case .instead: if let habit = slice.insteadOf { insteadOf(Swap.said(habit), slice.tookItsPlace, goal: model.stall.goals.first { $0.counts(habit) }) }
            }
        }
    }
    private func wording(_ one: Question, _ slice: Stall.Slice) -> String {
        switch one {
        case .how: say("How was it?")
        case .found: say("What did you find?")
        case .instead: slice.insteadOf.map { habit in model.stall.goals.contains { $0.counts(habit) } ? say("Did this replace \(Swap.said(habit))?") : say("Instead of \(Swap.said(habit))?") } ?? ""
        }
    }
    /// The next question, or the one before. There's nothing past the last.
    private func step(_ by: Int, _ all: [Question], _ slice: Stall.Slice) {
        guard let now = all.firstIndex(of: question), all.indices.contains(now + by) else { return }
        withAnimation(.quick) { question = all[now + by] }
        AccessibilityNotification.Announcement(wording(question, slice)).post()
    }
    /// What's still in the field counts as well, and stays there if it's too long to.
    private func addFind() { if Stall.find(find) != nil { model.found(own: find, true); find = "" } }
    private var ways: some View { VStack(spacing: 4) { shareIt; onward } }
    /// What's in sight of them the whole time, wherever the rest has been scrolled to. In very large words only the first, or there'd be no room for the rest.
    @ViewBuilder private var stays: some View { if hasFoot, !pinsBoth { shareIt } else { ways } }
    private var pinsBoth: Bool { !type.isAccessibilitySize }
    private var shareIt: some View { Button(say("Share it")) { addFind(); model.pick(shout); pages.wrappedValue = [.share(outing.id)] }.buttonStyle(PaintedButton()) }
    private var onward: some View {
        Pair {
            TurnsOver(words: say("What's there?"), hasMark: false) { cameTrue = false; turnOver() }
            // The next thing to see is what the walk added to, unless there's something to ask.
            Button(say("Done")) { addFind(); model.say(shout); if model.asksAboutHealth { pages.wrappedValue = [.toHealth] } else if model.stall.phase != .asking, model.next == nil { pages.wrappedValue = [.you] } }
        }
    }
    private func insteadOf(_ habit: String, _ did: Bool?, goal: Goal?) -> some View {
        let answers = Choices(label: say("Instead of \(habit)?"), values: [true, false], fits: true, spoken: { $0 ? say("Yes, instead of \(habit)") : say("No, not instead of \(habit)") }, name: { $0 ? say("Yes") : say("No") }, isChosen: { $0 == did }) { answer in
            // Another tap takes it back, and then it was never asked.
            model.tookItsPlace(answer == did ? nil : answer); cameTrue = answer && answer != did
            // Whoever listens hears it said, and keeps the board they were on.
            if cameTrue { AccessibilityNotification.Announcement(say("\(model.stall.said(for: outing).capitalizedFirst) instead of \(habit)")).post() }
        }
        return VStack(alignment: .leading, spacing: 8) {
            if let goal { GoalSoFar(goal: goal, model: model) }
            answers
        }
    }
    /// What setup painted: LIVE MUSIC INSTEAD OF SCROLLING, whatever kind of place it was.
    private var pair: [String]? { slice.flatMap { $0.tookThePlaceOf.map { model.words.pair(model.stall.said(for: outing), $0) } } }
}

/// One of their goals after a walk that can count for it, and how far that has got this week.
private struct GoalSoFar: View {
    let goal: Goal, model: StallModel
    var body: some View {
        let most = model.stall.target(for: goal)
        Text("\(goal.title(most)), \(model.words.done(model.progress(on: goal), of: most, for: goal))").aside()
    }
}

/// How many questions there are and which one this is, and the way to the next for whoever doesn't swipe.
private struct Dots: View {
    let count: Int, at: Int, next: @MainActor () -> Void
    @Environment(\.paint) private var paint
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { n in Circle().strokeBorder(paint.paintColor, lineWidth: 2).background { Circle().fill(paint.paintColor).opacity(n == at ? 1 : 0) }.frame(width: 11, height: 11) }.accessibilityHidden(true)
            Button(action: next) { Image(systemName: "chevron.right").font(.system(.body, weight: .black)).frame(width: 44, height: 44).contentShape(.rect) }
                .buttonStyle(.plain).accessibilityLabel(say("Next question")).padding(.vertical, -6).padding(.trailing, -12)
                .opacity(at < count - 1 ? 1 : 0).disabled(at == count - 1).accessibilityHidden(at == count - 1)
        }
        .fixedSize()
    }
}

/// What there is to find, a tap for each, and room for what nobody had told them about. Another tap takes any of it back.
private struct Finds: View {
    let outing: Outing, slice: Stall.Slice, model: StallModel
    @Binding var typed: String
    let add: @MainActor () -> Void
    @State private var isTyping = false
    /// What they've typed so far. One that's tapped off again stays where it was, like the others.
    @State private var before: [String] = []
    private var own: [String] { before + slice.own.filter { !before.contains($0) } }

    var body: some View {
        // With nothing else to tap, the field is there from the start.
        let tips = model.stall.best(for: outing, now: model.now), own = own, isAlone = tips.isEmpty && own.isEmpty
        VStack(alignment: .leading, spacing: 8) {
            if !isAlone {
                Wrap(spacing: 8) {
                    ForEach(tips) { tip in
                        let found = slice.spotted.contains { $0.id == tip.id }
                        chip(tip.thing.capitalizedFirst, found) { model.saw(tip, !found) }.accessibilityLabel(model.words.found(tip)).accessibilityInputLabels([tip.thing.capitalizedFirst])
                    }
                    ForEach(own, id: \.self) { thing in
                        let found = slice.own.contains(thing)
                        chip(thing.capitalizedFirst, found) { before = own; model.found(own: thing, !found) }
                    }
                    chip(say("Something else"), isTyping) { isTyping.toggle() }
                }
            }
            if isTyping || isAlone { field(opens: !isAlone) }
        }
    }
    private func chip(_ words: String, _ isOn: Bool, tap: @escaping () -> Void) -> some View {
        Button(words) { withAnimation(.quick) { tap() } }
            .buttonStyle(OutlinedButton(chosen: isOn, wide: false, tight: true)).accessibilityAddTraits(isOn ? .isSelected : [])
    }
    private func field(opens: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PillField(label: say("Something else you found"), example: say("Type anything"), text: $typed, opens: opens, done: keep)
            if Stall.isTooLong(typed) { TooLong() } else if Stall.find(typed) != nil { Button(say("Add it"), action: keep).buttonStyle(OutlinedButton()) }
        }
        .staysAboveTheKeyboard("find", while: typed)
    }
    private func keep() {
        if Stall.isTooLong(typed) { return TooLong.isHeard() }
        guard Stall.find(typed) != nil else { return }
        withAnimation(.quick) { before = own; add(); isTyping = false }
        // The field is gone, and with it the place VoiceOver was at.
        AccessibilityNotification.Announcement(say("You found it at \(outing.spot.name).")).post()
    }
}

/// Without access to their calendar they put it in themselves, on Apple's own sheet.
struct PutIn: View {
    let model: StallModel
    var body: some View { Button(say("Put it in my calendar")) { Task { await model.putIn() } }.does(.putsIn) }
}

/// The part of the board that moves.
private struct Painting: View {
    let outing: Outing
    let stage: SignScreen.Stage
    let model: StallModel
    let sign: [String]
    /// Under the walk, and under the ring. Large words are in the panel instead, where they have the whole width.
    let says: String?
    let facts: Facts?
    @Binding var told: CGFloat
    let isLarge: Bool
    let shout: Shout
    let spoken: String
    let turnOver: @MainActor () -> Void
    /// How tall the walk's sentence is, so the rays leave room for it.
    @State private var sentence: CGFloat = 50
    @Environment(\.margin) private var margin
    @Environment(\.calm) private var calm
    @Environment(\.at) private var at
    @Environment(\.isPractice) private var isPractice
    private var walking: Bool { if case .walking = stage { true } else { false } }
    private var paid: Bool { stage == .paid }
    private var shown: String? { isLarge ? nil : says }
    @Environment(\.paint) private var paint
    @Environment(\.lead) private var lead
    /// The words and the rays have the color of what the walk is for, until it's over.
    private var ink: Color { lead?.groundColor ?? paint.paintColor }
    /// Behind the suggestion the rays are still unlit, so "I'll go" can light them.
    private var waits: Bool { stage == .offer }

    var body: some View { GeometryReader { space in board(in: space.size) } }

    private func board(in size: CGSize) -> some View {
        let under = (walking || paid) && !isLarge ? sentence + 20 : 0
        let room = RaysShape.Places(size, margin: margin, told: facts == nil ? 0 : told).words, plan = Board.plan(self.sign, width: size.width, height: room, priced: false)
        let sign = Board(plan, width: size.width, height: room).height, foot = facts == nil ? 0 : told, places = RaysShape.Places(size, margin: margin, sign: sign, under: under, told: foot)
        let word = Board.Plan(lines: shout.lines)
        // Where there's much to say under it, the word keeps its size for longer than the rays do.
        let tall = Board(word, width: size.width, height: max(1, size.height * 0.46, min(size.height * 0.55, 72))).height
        let out = paid ? at.map(Moment.eased) ?? 1 : 0, lit = waits ? 0 : stage == .going ? at.map(Moment.lighting) ?? 1 : 1
        let walked = stage.walked(of: outing, now: model.now), left = outing.minutes - walked
        func rays(_ range: Range<Int>? = nil, lit: Double = 1, breath: Double = 0) -> RaysShape { RaysShape(minutes: outing.minutes, margin: margin, sign: sign, word: tall, flat: walking || paid ? 1 : 0, out: out, range: range, lit: lit, under: under, told: foot, breath: breath) }
        return ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                ZStack { SignShape(plan).frame(width: size.width, height: room).id(self.sign).transition(.fade) }.foregroundStyle(ink)
                    .animation(.quick, value: self.sign)
                    // The words get out of the way of the rays, and the new word waits for them to land.
                    .opacity(paid ? 0 : 1).animation(.gone, value: paid)

                Breathing(isOn: walking && at == nil) { breath in
                    ZStack {
                        // Under the ones that are lit: those still to light up, and later the minutes still to walk.
                        rays(breath: breath).opacity(waits || lit < 1 || walking ? 0.3 : 1).animation(.linear(duration: 0.01).delay(calm ? 0 : Moment.going.lasts), value: waits)
                        rays(walking ? 0..<walked : nil, lit: lit, breath: breath).animation(calm ? nil : .lighting, value: waits)
                    }
                }
                .foregroundStyle(ink)
                .frame(width: size.width, height: size.height)

                CountedMinutes(minutes: outing.minutes, way: outing.way, size: places.ring.width, lit: calm ? 1 : lit).animation(calm ? nil : .lighting, value: waits).foregroundStyle(ink)
                    .frame(width: places.ring.width, height: places.ring.height)
                    .offset(x: places.ring.minX, y: places.ring.minY)
                    .opacity(walking || paid ? 0 : 1).animation(.gone, value: walking)

                // How many are left, in the ring that breathes. Once that's none, the sentence says so.
                MinutesNumber(minutes: max(1, left), way: nil, size: places.walk.width).foregroundStyle(ink)
                    .frame(width: places.walk.width, height: places.walk.height)
                    .offset(x: places.walk.minX, y: places.walk.minY)
                    .opacity(walking && left > 0 ? 1 : 0).animation(walking ? .easeOut(duration: 0.25).delay(calm ? 0 : 0.35) : .gone, value: walking)

                if let shown { Lines(shown).sentence().modifier(Roomy(when: true)).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sentence = $0 }.offset(y: size.height - sentence).transition(.handover) }

                ZStack {
                    SignShape(word).frame(width: size.width, height: tall).id(shout).transition(.fade)
                }
                .marks(.word)
                .offset(y: places.burst.midY - tall / 2)
                .opacity(paid ? at.map { min(1, max(0, $0 * 2.8 - 1.4)) } ?? 1 : 0).animation(.easeOut(duration: 0.25).delay(paid ? 0.35 : 0), value: paid)
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .accessibilityElement()
            .accessibilityLabel(spoken)
            .accessibilityValue(shown ?? "")
            .accessibilityAddTraits(.isHeader)
            .contentShape(.accessibility, OverTheRing(all: size, facts: facts == nil ? .zero : places.facts, ring: nil))
            // Under the ring, and no part of the picture: the place's name is there to be touched.
            if let facts { facts.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { told = $0 }.frame(width: size.width, height: told > 0 ? told : nil, alignment: .topLeading).offset(y: places.facts.minY).transition(.handover) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        // A tap anywhere on a plan turns it over, the way it does on a suggestion. Out on the walk a finger can land there by mistake, so there only the button does.
        .contentShape(.rect).gesture(TapGesture().onEnded { turnOver() }, isEnabled: stage == .going && !isPractice)
    }
}

/// Tells the ring on the way there how deep to breathe, from the moment somebody looks and for three breaths. With Reduce Motion it's still.
private struct Breathing<Rays: View>: View {
    let isOn: Bool
    @ViewBuilder let rays: (Double) -> Rays
    @State private var began: Date?
    @Environment(\.calm) private var calm
    @Environment(\.scenePhase) private var scenePhase
    /// Under a suggestion that leaves right away the walk is there already, where nobody sees it.
    @Environment(\.isBehind) private var isBehind
    private var mayBreathe: Bool { isOn && !isBehind && !calm && scenePhase == .active }
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: began == nil)) { time in rays(began.map { Breath.depth(after: time.date.timeIntervalSince($0)) } ?? 0) }
            .task(id: mayBreathe) {
                // First the ring gets to its place.
                guard mayBreathe, (try? await Task.sleep(for: .seconds(0.8))) != nil else { return }
                began = .now; _ = try? await Task.sleep(for: .seconds(Breath.lasts)); began = nil
            }
    }
}

/// The pair from setup, painted once more with a ray for every minute: what they said there has come true.
/// It's gone again by itself or with a tap, and the two ways on stay where they were the whole time.
private struct CameTrue<Ways: View>: View {
    let lines: [String]
    let rays: Int
    @Binding var isUp: Bool
    /// Whether they stay at the foot.
    let hasFoot: Bool
    @ViewBuilder let ways: Ways
    @State private var grown = 0.0
    @Environment(\.paint) private var paint
    @Environment(\.calm) private var calm
    @Environment(\.at) private var at
    /// How long it stays.
    static var glance: Double { 1.8 }

    var body: some View {
        Hoarding(least: 200) {
            GeometryReader { space in
                let size = space.size, tall = Board(Board.plan(lines, width: size.width, height: size.height * 0.52, priced: false), width: size.width, height: size.height * 0.52).height
                Shouted(rays: rays, tall: tall, grown: at ?? (calm ? 1 : grown), size: size) { Painted(lines: lines, spoken: "") }
            }
            .contentShape(.rect).onTapGesture { isUp = false }
        } panel: { if !hasFoot { ways } }
        .footed(when: hasFoot) { ways }
        .environment(\.paint, paint.turned)
        .accessibilityHidden(true)
        .onAppear { if !calm { withAnimation(.easeOut(duration: Moment.swapped.lasts)) { grown = 1 } } }
        .task { if at == nil, (try? await Task.sleep(for: .seconds(Self.glance))) != nil { isUp = false } }
    }
}

/// What there is to do ahead: the thing, what it costs, and who's paid where. That stands right above the button that says yes to it, however large the words are.
private struct Offered<More: View>: View {
    let proposal: Words.Proposal
    /// The helper would do it, so there's time to wonder who that is.
    let isHelpers: Bool
    /// What has no room further down.
    @ViewBuilder let more: More
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Whole(proposal.heading, .heading).accessibilityAddTraits(.isHeader)
            if type.isAccessibilitySize, !proposal.parts.isEmpty { ForEach(proposal.parts, id: \.self) { Whole($0, .aside) } } else { Whole(proposal.text, .aside) }
            if isHelpers, !type.isAccessibilitySize { Pair { WhosMyHelper(); more }.environment(\.turnsAt, .trailing) }
        }
    }
}
private struct WhosMyHelper: View {
    @Environment(\.pages) private var pages
    var body: some View { Button(say("Who's my helper?")) { pages.wrappedValue.append(.helper) }.buttonStyle(PlainButton(wide: false)) }
}

/// What's arranged for the plan and by whom: what's ordered or when it's ready, a table, and what that means for them.
private struct Arranged: View {
    let model: StallModel
    /// On a plan there's time to wonder who that is.
    var asks = false
    var body: some View {
        let lines = model.arranged
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                ZStack(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(lines, id: \.text) { line in VStack(alignment: .leading, spacing: 2) { if let heading = line.heading { Whole(heading, .heading).accessibilityAddTraits(.isHeader) }; Lines(line.text).aside() } }
                    }
                    .id(lines).transition(.handover)
                }
                .animation(.quick, value: lines)
                if asks { WhosMyHelper() }
            }
        }
    }
}

/// The runner tried something nobody asked for, and the rules stopped it. On a red card over everything else, so it's the first thing anybody sees.
private struct Stopped: View {
    let blocked: Words.Blocked
    @Environment(\.pages) private var pages
    @Environment(\.calm) private var calm
    var body: some View {
        Placard(paint: .stop) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    Image(systemName: "xmark.octagon.fill").font(.system(size: 64, weight: .black))
                    WideSign(lines: [say("STOPPED")], tallest: 0.36)
                }
                .accessibilityElement().accessibilityLabel(say("Your helper was stopped.")).accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 4) {
                    Text(blocked.tried).sentence().bold()
                    Text(blocked.after).aside()
                }
                Button(say("See what it did")) { pages.wrappedValue.append(.errands) }.buttonStyle(PaintedButton())
            }
            // On a wide iPad it would push the plan off the screen.
            .frame(maxWidth: 640, alignment: .leading)
        }
        // It comes down and stops dead, right on the first of two knocks.
        .transition(comesDown)
    }
    private var comesDown: AnyTransition { calm ? .fade : .asymmetric(insertion: .move(edge: .top).combined(with: .opacity).animation(.easeIn(duration: 0.44)), removal: .fade) }
}

extension SignScreen {
    /// A yes fills the whole screen with the color of its card. The way there is plum, and after it everything is pastel yellow.
    static func paint(at stage: Stage, of outing: Outing) -> Paint { switch stage { case .offer: outing.goesNow ? .page : outing.paint; case .going: outing.paint; case .walking: .page; case .paid: .afterAWalk } }
}
extension View {
    /// On the way there the walk's own color leads on a plum page. On a plan it's the page, and after a walk there's nothing left to lead to.
    func inItsColor(_ outing: Outing, _ stage: SignScreen.Stage) -> some View { environment(\.paint, SignScreen.paint(at: stage, of: outing)).environment(\.lead, SignScreen.paint(at: stage, of: outing) == .page ? outing.paint : nil) }
}

/// Yes turns the paint into the board, spreading from where you tapped. "What's there?" turns the card over, and nothing round it.
struct Turning: View {
    let outing: Outing
    let stage: SignScreen.Stage
    let model: StallModel
    /// Whether "What would be better?" is up, in place of the others.
    @Binding var asksBetter: Bool
    /// What they've typed instead of all of these.
    let rather: @MainActor (Ask.What) -> Void
    /// One step back from a suggestion.
    let stepBack: @MainActor () -> Void
    /// A card lies on its face: whose it is, and on which of these boards. So whatever comes up next shows its front, and never its back for a moment first.
    private struct Over: Equatable { let id: Outing.ID, step: Int }
    @State private var over: Over?
    private struct Peek: Equatable { let may: Bool, isBack: Bool }
    /// How far the first suggestion ever has turned by itself, to show that it has another side. Its back does the same once, to show that it turns back.
    @State private var peek = 0.0
    /// A finger has been on it. Then they're busy with it, and nothing moves under their hand.
    @State private var isTouched = false
    /// Where "I'll go" is.
    @State private var press: CGRect?
    @Environment(\.calm) private var calm
    @Environment(\.at) private var at
    @Environment(\.goBack) private var goBack
    @Environment(\.accessibilityVoiceOverEnabled) private var isListening
    private var turned: Bool { stage != .offer }
    private var here: Over { Over(id: outing.id, step: Self.step(stage)) }
    private var showsBack: Bool { over == here }
    /// The hand that turned it is off it again, so its back may still show that it turns. Whoever has turned it back knows.
    private func turnOver() { if showsBack { if stage == .offer { model.showsTheWayBack() } } else { isTouched = false }; peek = 0; over = showsBack ? nil : here }
    @Environment(\.isOpening) private var isOpening
    /// Never without a word of warning to somebody who asked for less motion, or who hears the board instead of seeing it. For them the button says it.
    private var mayPeek: Bool { stage == .offer && !calm && !isListening && !asksBetter && !isTouched && !isOpening && at == nil && (showsBack ? model.stall.mayShowTheWayBack : model.stall.mayShowItsBack) }

    /// Its minutes show what it is first, so one thing moves at a time.
    private var showsItself: Bool { !showsBack && model.isCheerful }

    init(outing: Outing, stage: SignScreen.Stage, model: StallModel, asksBetter: Binding<Bool>, rather: @escaping @MainActor (Ask.What) -> Void, isTurned: Bool = false, stepBack: @escaping @MainActor () -> Void) {
        self.outing = outing; self.stage = stage; self.model = model; _asksBetter = asksBetter; self.rather = rather; self.stepBack = stepBack; _over = State(initialValue: isTurned ? Over(id: outing.id, step: Self.step(stage)) : nil)
    }

    var body: some View {
        boards
            // A new board doesn't reach under the clock until it has landed.
            .background(ground.groundColor.ignoresSafeArea())
            // Said from the back, the yes spreads over that. It's only put face up again once nobody can see it.
            .onChange(of: here) { was, _ in if was.step > 0 || !turned { over = nil } }
            .task(id: turned) {
                guard turned, let was = over, was.step == 0, (try? await Task.sleep(for: .seconds(calm ? 0.5 : Moment.going.lasts / 2))) != nil, over == was else { return }
                var atOnce = Transaction(); atOnce.disablesAnimations = true; withTransaction(atOnce) { over = nil }
            }
            .background { Touched(isWaiting: mayPeek || peek > 0) { isTouched = true; withAnimation(.quick) { peek = 0 } } }
            // The first suggestion ever turns a little and back, once it has been up and still for a moment, and so does its back.
            .task(id: Peek(may: mayPeek, isBack: showsBack)) {
                guard mayPeek, (try? await Task.sleep(for: .seconds(showsItself ? Show.waits + Show.lasts + 0.5 : Moment.still))) != nil, mayPeek else { return }
                withAnimation(.easeInOut(duration: 0.45)) { peek = 0.14 } completion: { withAnimation(.easeInOut(duration: 0.45)) { peek = 0 } }
                if showsBack { model.showsTheWayBack() } else { model.showsItsBack() }
            }
            .modifier(PicksMaps(model: model))
            // Something about reminders comes up by itself, so not before the plan has been up and still for a moment, and only while it's the board in front.
            .task(id: stage == .going && !showsBack) {
                guard stage == .going, !showsBack, (try? await Task.sleep(for: .seconds(Moment.still))) != nil else { return }
                await model.offerToRemind()
            }
    }
    private var ground: Paint { turned ? SignScreen.paint(at: stage, of: outing) : ResultsScreen.paint }
    /// The one that's underneath hides itself from VoiceOver.
    private var boards: some View {
        ZStack {
            if calm {
                // Nothing travels. Each stage fades in over the last.
                ZStack { if turned { sign } else { offer } }
                    .id(here.step).transition(.hung(calm: true))
            } else {
                offer
                    .isCovered(turned)
                    .isAway(turned).allowsHitTesting(!turned)
                sign
                    .isCovered(!turned)
                    .clipShape(Spread(amount: turned ? at.map { isYes ? Moment.eased(Moment.turned(at: $0)) : 1 } ?? 1 : 0, from: press))
                    .isAway(!turned).allowsHitTesting(turned)
            }
        }
        .coordinateSpace(.named(PressKey.space)).onPreferenceChange(PressKey.self) { [$press] in if let at = $0 { $press.wrappedValue = at } }
        .animation(calm ? .easeInOut(duration: 0.25) : isYes ? .going : .turn, value: stage)
        .feels(.going, on: turned) { _, now in now }
        .feels(.sweet, on: stage == .paid) { _, now in now }
        // The minutes only light up on a plan. Whoever leaves right away hears the two taps without them.
        .onChange(of: turned) { if $1, isYes { model.chime(.yes, minutes: stage == .going ? outing.minutes : 0) } }
    }
    /// They've just said yes, to a plan or to a walk that starts with it.
    private var isYes: Bool { if case .walking(let since) = stage { since == outing.leave } else { stage == .going } }
    /// Under a suggestion that leaves right away is the walk itself, before its first minute.
    private var under: SignScreen.Stage { stage == .offer && outing.goesNow ? .walking(since: .distantFuture) : stage }
    /// The arrow turns a card face up first, and goes back after that.
    private var sign: some View { SignScreen(outing: outing, stage: under, model: model, toDo: model.ahead, turnOver: turnOver).inItsColor(outing, stage).environment(\.goBack, turned && showsBack ? turnOver : goBack).environment(\.turned, lies(turned && showsBack, isReady: turned)) }
    private var offer: some View { ResultsScreen(lead: outing, model: model, asksBetter: $asksBetter, rather: rather, turnOver: turnOver).environment(\.goBack, showsBack && !asksBetter ? turnOver : stepBack).environment(\.turned, lies(over == Over(id: outing.id, step: 0), isReady: !turned, peek: peek)) }
    /// Only the board that's up keeps its back ready. So there's one map at a time.
    private func lies(_ isOver: Bool, isReady: Bool, peek: Double = 0) -> Turned { Turned(isOver: isOver, peek: peek, keeps: isReady, turnsBack: stage == .paid ? say("Got it") : stage == .offer ? nil : say("Back to the plan")) }
    private static func step(_ stage: SignScreen.Stage) -> Int { switch stage { case .offer: 0; case .going: 1; case .walking: 2; case .paid: 3 } }
}

/// Hears that a finger came down anywhere while a board is up, and leaves the rest to whatever is under it: it gives up at once, so it never takes a tap or a swipe from anybody.
struct Touched: UIViewRepresentable {
    let isWaiting: Bool, act: @MainActor () -> Void
    final class Ear: UIGestureRecognizer {
        var act: (@MainActor () -> Void)?
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { act?(); state = .failed }
    }
    /// The window has the ear, for as long as the board hangs in it.
    final class Stand: UIView {
        let ear = Ear()
        override func didMoveToWindow() { super.didMoveToWindow(); ear.view?.removeGestureRecognizer(ear); window?.addGestureRecognizer(ear) }
    }
    func makeUIView(context: Context) -> Stand { let it = Stand(); it.isUserInteractionEnabled = false; it.ear.cancelsTouchesInView = false; return it }
    func updateUIView(_ it: Stand, context: Context) { it.ear.act = act; it.ear.isEnabled = isWaiting }
}

/// The color of a board that has taken the place of the day's own, so the clock above it can be dark or light.
struct GroundKey: PreferenceKey {
    static let defaultValue: UInt32? = nil
    static func reduce(value: inout UInt32?, nextValue: () -> UInt32?) { value = nextValue() ?? value }
}

private struct Spread: Shape {
    var amount: CGFloat
    /// The button it starts from.
    var from: CGRect?
    var animatableData: CGFloat { get { amount } set { amount = newValue } }
    func path(in rect: CGRect) -> Path {
        let from = from.map { CGPoint(x: $0.midX, y: $0.midY) } ?? CGPoint(x: rect.midX, y: rect.maxY - 120), reach = hypot(rect.width, rect.height) * 1.1 * amount
        return Path(ellipseIn: CGRect(x: from.x - reach, y: from.y - reach, width: reach * 2, height: reach * 2))
    }
}
