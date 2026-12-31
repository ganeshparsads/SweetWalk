import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// The board for every suggestion, asked for or not. Each is a card in the color of what it's for, on the page's plum, and a swipe leads from one to the next. The one in front is always the lead, so a yes can only mean what they're looking at.
struct ResultsScreen: View {
    let lead: Outing
    let model: StallModel
    /// "Something else" asks what would be better, on a card that comes up over them. Back puts it away again, and so does a tap beside it.
    @Binding var asksBetter: Bool
    /// What they've typed there instead.
    let rather: @MainActor (Ask.What) -> Void
    let turnOver: @MainActor () -> Void
    @Environment(\.pages) private var pages
    @Environment(\.calm) private var calm
    @Environment(\.turned) private var turned
    /// The order they came up in. The model only knows who leads, and puts the old lead in the place of the new one.
    @State private var order: [Outing.ID] = []
    /// The card in the middle, also while a finger is still moving them.
    @State private var front: Outing.ID?
    private var all: [Outing] {
        let up = [lead] + model.stall.others.map(model.named), known = order.compactMap { id in up.first { $0.id == id } }
        return known.count == up.count ? known : up
    }

    /// What else was looked into, and what was in the way.
    private var didntFit: [(what: String, why: String)] { all.flatMap(model.words.fell) }

    static let paint = Paint.page

    var body: some View {
        // For as long as one that leaves right away is up, it gets later, and so does "Home by".
        TimelineView(.periodic(from: .now, by: 5)) { _ in
            ZStack {
                cards.environment(\.barTitle, title).environment(\.barAction, change)
                // What's behind the question stays where it is, also with the keyboard up, and nothing on it can be pressed or heard.
                .isCovered(asksBetter).allowsHitTesting(!asksBetter).isAway(asksBetter).ignoresSafeArea(asksBetter ? .keyboard : [])
                if asksBetter { Better(lead: lead, model: model, rather: rather) { asksBetter = false }.transition(.handover) }
            }
        }
        .environment(\.paint, Self.paint)
        .environment(\.barShoe, lead.isCoached == true)
        .environment(\.barHint, model.stall.ask.map { _ in model.words.change })
        .animation(.quick, value: asksBetter)
        .onChange(of: Set(([lead] + model.stall.others).map(\.id)), initial: true) { order = ([lead] + model.stall.others).map(\.id) }
        .sensoryFeedback(.selection, trigger: lead.id)
    }
    private var title: String { model.words.title(of: model.stall) }
    /// How long and when are changed where they're said.
    private var change: (@MainActor () -> Void)? {
        guard let what = model.stall.ask?.what, [nil, .badTime, .gone].contains(model.stall.wish) else { return nil }
        return { pages.wrappedValue = [.when(what, changes: true)] }
    }

    // MARK: The cards

    private var cards: some View {
        FullBoard(spacing: 4) {
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(all) { SuggestionCard(outing: $0, isLead: $0.id == lead.id, isFront: $0.id == lead.id && front != DidntFit.id, isTight: shut != nil, model: model, turnOver: turnOver).containerRelativeFrame(.horizontal) }
                    if !didntFit.isEmpty { DidntFit(fell: didntFit, isFront: front == DidntFit.id).containerRelativeFrame(.horizontal).id(DidntFit.id) }
                }
                .scrollTargetLayout()
            }
            // The next one looks in at the edge. A swipe begins on a card, and never in the margin, because a drag from there goes back.
            .scrollTargetBehavior(.viewAligned).scrollPosition(id: $front).scrollClipDisabled().scrollIndicators(.hidden).modifier(ReachesOut())
            // Only one that has come to rest leads. Nothing is found out about those that just went by.
            .onScrollPhaseChange { _, now in if now == .idle, let one = all.first(where: { $0.id == front }), one.id != lead.id { model.prefer(one) } }
            .onChange(of: lead.id, initial: true) { was, now in if front != now { withAnimation(calm || was == now ? nil : .quick) { front = now } } }
            // The one that explains itself is no plan, so the lead goes on being the lead behind it. That lies face up again as well.
            .onChange(of: front) { if $1 == DidntFit.id, turned.isOver { turnOver() } }
            Pair {
                if count > 1 { dots }
                Button(say("Something else")) { asksBetter = true }
                // Nobody asked for this one, so a no is a tap away.
                if count == 1, model.stall.ask == nil { Button(say("Not today")) { model.no(nil) } }
            }
            calendar
            closed
        }
    }
    /// One for each card, the way the first screens have them. A tap on one puts that card in front, so nobody has to swipe, and VoiceOver hears which is which.
    private var dots: some View {
        HStack(spacing: 0) {
            ForEach(Array(all.enumerated()), id: \.element.id) { i, o in
                // The lead may be behind the card that isn't a plan, and then nothing else would bring it back.
                Button { if o.id == lead.id { bring(o.id) } else { model.prefer(o) } } label: { dot(o.id) }
                .buttonStyle(.plain).accessibilityLabel([model.words.spoken(o), o.spot.name].aloud).accessibilityValue(say("\(i + 1) of \(count)")).accessibilityHint(say("Puts this one first")).accessibilityAddTraits(o.id == front ?? lead.id ? .isSelected : [])
            }
            if !didntFit.isEmpty {
                Button { bring(DidntFit.id) } label: { dot(DidntFit.id) }
                    .buttonStyle(.plain).accessibilityLabel(say("No other matches right now")).accessibilityValue(say("\(count) of \(count)")).accessibilityAddTraits(front == DidntFit.id ? .isSelected : [])
            }
        }
        .padding(.leading, -16)
    }
    private var count: Int { all.count + (didntFit.isEmpty ? 0 : 1) }
    private func bring(_ card: Outing.ID) { withAnimation(calm ? nil : .quick) { front = card } }
    private func dot(_ card: Outing.ID) -> some View {
        Circle().strokeBorder(lineWidth: 2).background(Circle().opacity(card == front ?? lead.id ? 1 : 0)).frame(width: 11, height: 11).frame(width: 44, height: 48).contentShape(.rect)
    }
    /// They've just said that one has closed for good. A finger that slipped is one tap from having it back, along with the others that were up.
    @ViewBuilder private var closed: some View {
        if let one = shut {
            Beside {
                Text(say("\(one.name) won't come up again.")).aside().frame(maxWidth: .infinity, alignment: .leading)
                Button(say("Undo")) { Task { await model.back() } }.buttonStyle(OutlinedButton(wide: false))
            }
        }
    }
    private var shut: Stall.Gone? { model.stall.wish == .gone && model.stall.canGoBack ? model.stall.closed.first { $0.by == nil } : nil }
    /// Which other time is easiest said by pointing at it, so their day is under these.
    @ViewBuilder private var calendar: some View {
        if model.stall.wish == .badTime, model.lets != nil { VStack(alignment: .leading, spacing: 14) { TheirDay(model: model, first: lead.leave) { gap in Task { await model.better(in: gap) } }; WhatItSees(model: model) }.padding(.top, 14) }
    }
}

/// Whatever is seen of the cards beside the one in front can be pulled too. The row was only as wide as the words, and on an iPad a finger on the next card got nothing.
/// It goes out to the edge, and gives the same room back inside, so every card is as wide as it was and stands where it stood. On the left it stops short of where a drag goes back.
private struct ReachesOut: ViewModifier {
    @Environment(\.beside) private var beside
    func body(content: Content) -> some View {
        let left = max(0, beside - 24)
        content.contentMargins(.leading, left, for: .scrollContent).contentMargins(.trailing, beside, for: .scrollContent).padding(.leading, -left).padding(.trailing, -beside)
    }
}

/// One of a few, on a card of its own that's as tall as the board has room for. Only the one in front can be touched or heard: the dots under them lead to the others.
/// It has its back with it, so that goes along with a finger like the front does, and the one that has gone by lies face up again.
private struct SuggestionCard: View {
    let outing: Outing
    /// Only this one's back is there before anybody turns it. A map for every card would tell Apple about all of them.
    let isLead: Bool
    let isFront: Bool
    /// There's a line more under the cards, with Undo in it. On the smallest phone the big words make room, or it would be behind the bar at the foot, where nobody looks for it.
    let isTight: Bool
    let model: StallModel
    let turnOver: @MainActor () -> Void
    @State private var told: CGFloat = 0
    @Environment(\.isShort) private var isShort
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.turned) private var turned
    /// Room for the painted words, a ring that can be read, and all of the facts under it. Very large words have the ring among them.
    private var least: CGFloat { type >= .xxLarge ? (givesWay ? 70 : isShort ? 100 : 126) + max(92, told) : (givesWay ? 104 : isShort ? 128 : 172) + 42 + max(44, told) }
    /// A limit of their own that's in the way has a button above it all, and so has a warning. That takes as much room as the line with Undo.
    private var givesWay: Bool { isShort && (isTight || outing.lift != nil || outing.mayGoAnyway) }
    var body: some View {
        TwoSided(lies: Turned(isOver: isFront && turned.isOver, peek: isFront ? turned.peek : 0, keeps: isLead && turned.keeps, turnsBack: turned.turnsBack), turnOver: turnOver) {
            Placard(paint: outing.paint, foot: 8, spacing: givesWay ? 8 : 16) {
                NotQuite(outing: outing, model: model)
                Suggested(outing: outing, model: model, isFront: isFront && !turned.isOver, told: $told, turnOver: turnOver).frame(minHeight: least, maxHeight: .infinity)
                decide
            }
        } back: { BackOfSign(outing: outing, model: model) { decide } }
        .contentShape(.rect(cornerRadius: Corner.card, style: .continuous)).onTapGesture(perform: turnOver)
        .allowsHitTesting(isFront).isAway(!isFront)
    }
    private var decide: some View { Decision(outing: outing, isFront: isFront, model: model, turnOver: turnOver) }
}

/// The yes, and what else there is to do about it. It's at the foot of a card on both of its sides, and the paint spreads from the one they've pressed.
private struct Decision: View {
    let outing: Outing
    var isFront = true
    let model: StallModel
    let turnOver: @MainActor () -> Void
    @Environment(\.isBehind) private var isBehind
    @Environment(\.side) private var side

    var body: some View {
        VStack(spacing: 4) {
            // With a friend in it the yes asks them, and it says so, also with several. The other one says yes and tells nobody.
            let who = model.asks(on: outing)
            if let gone = Words.leftOut(model.stall.leftOut) { Whole(gone, .aside) }
            // Whatever else there is stands above it. So the yes is as low on one card as on the next, and doesn't move when that comes or goes.
            // Four things to tap are enough, so this place has the one that's needed most. Apple Maps is on the other side as well, and somebody can still be asked once there's a plan.
            // A limit of their own that's in the way has its button above, and so has a warning. That's the fourth. On the smallest phone a fifth was half off the screen.
            ZStack {
                if isUntimed { EmptyView() }
                // On the back these stand under the map, and only the yes that tells nobody stays with the other one.
                else if side.isBack, who.isEmpty { EmptyView() }
                else if !who.isEmpty { Button(model.words.yes(outing, notAsking: who)) { go() }.disabled(model.isAtTheDoor) }
                else if outing.lift == nil, !outing.mayGoAnyway, model.offersToAsk(on: outing), hasSomeoneToAsk { AskButton(outing: outing, model: model) }
            }
            .buttonStyle(PlainButton())
            // Their own page leads out of the app, and the other one turns the card. The marks say which.
            if !side.isBack { OnACard { if !model.words.isPractice { TheirPage(outing: outing, model: model) }; TurnsOver(words: say("What's there?"), turn: turnOver) }.environment(\.turnsAt, .center).padding(.bottom, 6) }
            if isUntimed { WhenItStarts(outing: outing, model: model).buttonStyle(PaintedButton()) } else {
            Button(model.isAtTheDoor ? model.checking : !who.isEmpty ? model.words.yes(outing, asking: who) : model.words.yes(outing, in: model.stall, now: model.now)) { go(asking: who) }.buttonStyle(PaintedButton()).disabled(model.isAtTheDoor).steady(who)
                .background { if isFront, !isBehind { GeometryReader { Color.clear.preference(key: PressKey.self, value: $0.frame(in: .named(PressKey.space))) } } }
            }
            // A tap anywhere turns the back, and so does the arrow at the top. So it has no button for that.
            if side.isBack { SaveForLater(spot: outing.spot, model: model).does(.saves).padding(.top, 6) }
        }
    }
    /// Only the day is known of what's on there. Nobody can say when to leave for it, so there's nothing to say yes to, and the way on is the page that has the time.
    private var isUntimed: Bool { outing.showing?.isAllDay == true }
    /// Friends in the app, or anybody they send the sign to when they have none there. One they've typed the name of can be asked once there's a plan.
    private var hasSomeoneToAsk: Bool { (outing.named == nil || model.isUnclear(outing)) && (!model.maybe(on: outing).isEmpty || model.friends == nil || model.hasNoFriendsYet) }
    private func go(asking who: [Friend] = []) { if outing.goesNow { model.letsGo(asking: who) } else { Task { await model.yes(asking: who) } } }
}

/// Where a suggestion leads, and when they're home. Whatever isn't as usual about it is under that, and on most days nothing is.
private struct WhereAndWhen: View {
    let outing: Outing, model: StallModel
    /// How large the ring is where it goes between the name and the rest. Nil where it stands over all of that.
    var ring: CGFloat?
    var ringIs: ((CGRect) -> Void)?
    @Environment(\.isPractice) private var isPractice
    var body: some View {
        Facts(place: outing.spot.name, go: open, ring: ring.map { (outing.minutes, outing.way, $0) }, ringIs: ringIs, isCentered: ring == nil, facts: facts)
    }
    /// Nobody finds a made-up shop on a map.
    private var open: (@MainActor () -> Void)? {
        guard !isPractice else { return nil }
        return { model.show(outing.spot) }
    }
    /// Whatever isn't quite what they asked for says so above it already. Which half of it that gives up stands here.
    private var facts: [String] {
        // What the helper orders without asking, if they've let it. With a friend ticked it asks.
        let byItself = model.asks(on: outing).isEmpty ? model.stall.byItself(on: outing, now: model.now).map { model.words.byItself($0, on: outing) } : nil
        let facts = [model.words.coach(model.coachPlan, on: outing)].compactMap(\.self) + model.words.facts(outing, now: model.now) + [model.words.waits(outing), byItself].compactMap(\.self)
        if outing.miss == nil || outing.gives != nil, let far = model.words.apart(outing, limit: model.stall.limits.longestWalk) { return facts + [far] }
        return facts
    }
}

/// What a suggestion is, painted, and the ring where the plan's will be, so a yes only turns the colors round.
private struct Suggested: View {
    let outing: Outing, model: StallModel
    /// Only the card in the middle shows what it is, and only its front.
    let isFront: Bool
    @Binding var told: CGFloat
    let turnOver: @MainActor () -> Void
    /// The ring, where it stands among the words and not beside them.
    @State private var ring: CGRect?
    @Environment(\.margin) private var margin
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.calm) private var calm
    @Environment(\.at) private var at
    @Environment(\.isBehind) private var isBehind
    @Environment(\.isOpening) private var isOpening
    private var isSeen: Bool { isFront && !isBehind && !isOpening && !calm && at == nil && model.isCheerful }
    var body: some View {
        GeometryReader { space in
            // Very large words need the whole width. Then the name comes right under the big ones, and the ring under that: with the ring first there was so much room below it that nobody saw whose minutes they are.
            // Any others stand in the middle at the foot, with the ring between the big words and them.
            let isLarge = type >= .xxLarge, size = space.size, round = min(size.width * 0.44, 150), room = isLarge ? max(1, size.height - told - 26) : RaysShape.Places(size, margin: margin, told: told).words
            let plan = Board.plan(model.words.sign(outing), width: size.width, height: room, priced: false), sign = Board(plan, width: size.width, height: room).height
            let places = RaysShape.Places(size, margin: margin, sign: sign, told: told), top = isLarge ? min(sign + 26, size.height - told) : places.facts.minY
            // What the minutes turn into goes from one side of the card to the other, and stays clear of the words over and under it.
            let around = CGSize(width: size.width, height: max(1, 2 * min(places.ring.midY - sign, places.facts.minY - places.ring.midY) - 24))
            // It says the minutes too, so it goes for the ring as well. That makes it reach round the facts, which would be read first then.
            // They're the last thing there, and a line as thin as nothing left under them would count as a piece of its own.
            let facts = CGRect(x: 0, y: top, width: size.width, height: size.height)
            SignShape(plan).frame(width: size.width, height: room).accessibilityElement().accessibilityLabel(model.words.spoken(outing)).accessibilityAddTraits(.isHeader)
                .contentShape(.accessibility, OverTheRing(all: size, facts: facts, ring: isLarge ? ring : nil)).accessibilitySortPriority(1)
            if !isLarge { ShowingRing(minutes: outing.minutes, way: outing.way, show: outing.show, room: around, isSeen: isSeen).frame(width: places.ring.width, height: places.ring.height).offset(x: places.ring.minX, y: places.ring.minY) }
            WhereAndWhen(outing: outing, model: model, ring: isLarge ? round : nil) { ring = $0 }.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { told = $0 }
                .frame(width: size.width, height: told > 0 ? told : nil, alignment: .topLeading).offset(y: top)
        }
        // On a card a tap anywhere turns it over, and it's here as well for whoever listens: without one of its own, iOS found nothing where the words reach round the place, so its name was silent.
        .isOneThing().accessibilityElement(children: .contain).contentShape(.rect).onTapGesture(perform: turnOver)
    }
}

/// What would be better? The first three say what was wrong and put up new ones at once, and so do their own words in the field, which still has what they'd typed. Only "Not today" is a no for the day.
/// Whoever stands in front of a place that has closed for good says so here by its name, and it never comes up again.
/// Under the cards it's a card that comes up over them, and "Keep these" puts it away. It's also what "Find me something else" asks about a plan they've called off. Nothing is up there to go back to and they've said no already, so then it's a board, without the last two.
struct Better: View {
    let lead: Outing
    let model: StallModel
    let rather: @MainActor (Ask.What) -> Void
    private let keep: (@MainActor () -> Void)?
    @State private var draft: Draft
    private let was: Draft
    @Environment(\.pages) private var pages
    init(lead: Outing, model: StallModel, rather: @escaping @MainActor (Ask.What) -> Void, keep: (@MainActor () -> Void)? = nil) {
        self.lead = lead; self.model = model; self.rather = rather; self.keep = keep
        was = (model.stall.ask?.what).flatMap { Draft($0) } ?? Draft(); _draft = State(initialValue: was)
    }
    /// With other words in the field there's one way on, so nobody loses what they've typed by tapping something else.
    private var isAsTheyLeftIt: Bool { draft.words == was.words || draft.isBlank }
    var body: some View {
        ZStack { if let keep { Raised(away: keep) { asks } } else { FullBoard(spacing: 14) { asks } } }.animation(.quick, value: isAsTheyLeftIt)
    }
    @ViewBuilder private var asks: some View {
        Text(say("What would be better?")).heading()
        if isAsTheyLeftIt {
            RowBox {
                RowButton(say("Closer"), "") { find(.tooFar) }
                RowButton(say("Another time"), "") { find(.badTime) }
                RowButton(say("Something different"), "") { find(.notInTheMood) }
                if lead.canClose { RowButton(say("\(lead.spot.name) closed for good"), "") { find(.gone) } }
            }
        }
        InOtherWords(model: model, draft: $draft, isOther: !isAsTheyLeftIt, ask: rather)
        // A guest's are picked by what they've said. What signing in adds is said on a board of its own, and these are still up after it.
        if isAsTheyLeftIt, model.stall.isHeldBack { Button(say("Want better plans?")) { pages.wrappedValue.append(.signIn(.plans)) }.buttonStyle(PlainButton()) }
        if let keep { Pair { Button(say("Keep these"), action: keep); Button(say("Not today")) { model.no(nil) } }.buttonStyle(PlainButton()) }
    }
    private func find(_ reason: Taste.Reason) { Task { await model.better(reason) } }
}

/// The field under "What would be better?". With other words in it, the button that goes looking on the start board is under it.
private struct InOtherWords: View {
    let model: StallModel
    @Binding var draft: Draft
    let isOther: Bool
    let ask: @MainActor (Ask.What) -> Void
    /// They've stopped typing, and nobody can tell what kind of thing it is.
    @State private var isUnclear = false
    @Environment(\.reveal) private var reveal
    @Environment(\.keepInSight) private var keepInSight
    private static let part = "rather"
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PillField(label: say("What you're in the mood for"), example: say("Or type what you'd like"), text: $draft.words, isName: draft.typed == .person, goes: true, done: go)
            if draft.isTooLong { TooLong() } else if isUnclear { KindOfThing(draft: $draft) }
            if isOther { FindIt(model: model, what: what, go: go) }
        }
        .id(Self.part)
        .environment(\.begins) { reveal?(Self.part) }
        .onChange(of: [isUnclear, isOther]) { keepInSight?(Self.part) }
        // Halfway through a word nobody can tell either, so that has to wait.
        .task(id: draft.words) {
            if draft.isUnclear, !isUnclear { guard (try? await Task.sleep(for: .seconds(0.7))) != nil else { return } }
            if draft.isUnclear != isUnclear { withAnimation(.quick) { isUnclear = draft.isUnclear } }
        }
    }
    /// Something else, and as far as they've said already.
    private var what: Ask.What? { draft.isTooLong ? nil : model.asks(for: draft, within: model.said) }
    private func go() { if draft.isTooLong { TooLong.isHeard() } else if let what { ask(what) } }
}

/// Where "I'll go" is on the board, so the plan spreads from under the finger.
struct PressKey: PreferenceKey {
    static let space = "board", defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = nextValue() ?? value }
}
