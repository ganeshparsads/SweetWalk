import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// One question on one block: how they go and how many minutes to get there, with the button that goes looking. Under it is a quiet line for what they want, for whoever knows that. Either is enough, and both go together. It leads on to when.
struct StartScreen: View {
    let model: StallModel
    /// What they're in the mood for. It's kept outside, so the words are still there after Back.
    @Binding var draft: Draft
    /// How long this one may be, if they've said so. Kept outside for the same reason.
    @Binding var minutes: Int?
    /// The gap in their day they've tapped, for whoever has said when first. The board says which, and has nothing else on it.
    var gap: OneDay.Open?
    let ask: @MainActor (Ask.What) -> Void
    private var what: Ask.What { model.asks(minutes, draft) }
    /// The panel with the keyboard is up over the board.
    @State private var isTelling = false
    @Environment(\.isShort) private var isShort
    @Environment(\.goBack) private var goBack

    var body: some View {
        ZStack {
            // What's behind the panel stays where it is, and nothing on it can be pressed or heard.
            GeometryReader { board(isWide: $0.size.width > 600) }
                .isCovered(isTelling).allowsHitTesting(!isTelling).isAway(isTelling).ignoresSafeArea(isTelling ? .keyboard : [])
            if isTelling { TellIt(model: model, draft: $draft, look: lookForIt) { isTelling = false }.transition(.handover) }
        }
        .animation(.quick, value: isTelling)
        .environment(\.paint, .page)
    }
    private func board(isWide: Bool) -> some View {
        let room = Room.on(isWide: isWide, isShort: isShort)
        // For a gap in their day it says which one first, and there's Back over it.
        let hasTopRow = gap == nil && goBack == nil
        return FullBoard(spacing: room.apart, top: hasTopRow ? 0 : room.top) {
            if hasTopRow { WhosGoing(model: model, isInTopRow: true) }
            if let gap, let when = gap.when {
                VStack(alignment: .leading, spacing: 2) { Text(model.words.name(when)).heading(); Text(model.words.leave(gap)).aside() }.readsAsOne([model.words.name(when), model.words.leave(gap)], isHeading: true)
            } else {
                AskedOnce(model: model)
                GuestOnce(model: model)
            }
            if !hasTopRow { WhosGoing(model: model) }
            if gap == nil {
                // What's coming up has nothing to do with the question, so nothing stands between that and its answers.
                NextWalk(model: model)
                FromFriends(model: model)
            }
            MoveCard(model: model, minutes: $minutes, what: draft.isTooLong ? nil : what, go: goOn)
            WantField(model: model, draft: $draft) { isTelling = true }.padding(.top, 6)
            if gap == nil { CoachIntro(model: model) }
        }
    }
    /// Whoever goes on without an answer to who picks has read the question. It isn't asked twice.
    /// With more words than there's room for nothing goes looking, or it would look for something else than what they've typed.
    private func goOn() { if draft.isTooLong { return TooLong.isHeard() }; model.passHelp(); ask(what) }
    /// With nothing in the field "Go" only puts the keyboard away.
    private func lookForIt() { if draft.isTooLong { return TooLong.isHeard() }; isTelling = false; if !draft.isBlank { goOn() } }
}

/// How close things stand on the start board. The block, its button and the field are in sight on every phone, so on the smallest one they make room for each other. An iPad has plenty.
private struct Room {
    /// Over the first line, between the parts of the board, around what's on the block, and between that.
    let top, apart, inside, between: CGFloat
    /// The painted words, at the least. They grow into whatever is left over.
    let words: CGFloat
    static func on(isWide: Bool, isShort: Bool) -> Room {
        isWide ? Room(top: 72, apart: 16, inside: 20, between: 16, words: 160) : isShort ? Room(top: 60, apart: 8, inside: 14, between: 10, words: 72) : Room(top: 66, apart: 12, inside: 18, between: 14, words: 104)
    }
}

/// The one button that goes looking, with what for on it: "Find dumplings". Without anything to look for it waits.
struct FindIt: View {
    let model: StallModel, what: Ask.What?
    let go: @MainActor () -> Void
    var body: some View {
        let line = what.map { model.words.willLookFor($0, model.stall) }
        // What's over it shows how far as well. Whoever can't see that hears it here.
        Button(model.words.finds(what), action: go).buttonStyle(PaintedButton()).disabled(what == nil).accessibilityValue(line ?? "").landing("go")
    }
}

/// "Get me moving": on foot or by bike, up to how many minutes, and the button. Until they move it, the slider is on how far they usually go, for what they've said they're in the mood for.
struct MoveCard: View {
    let model: StallModel
    /// Only for this time. Nil until they move it.
    @Binding var minutes: Int?
    /// All of the question, as far as they've filled it in. Nil when nothing can be looked for.
    var what: Ask.What?
    let go: @MainActor () -> Void
    @Environment(\.isShort) private var isShort
    @Environment(\.margin) private var margin

    var body: some View {
        let room = Room.on(isWide: margin > 24, isShort: isShort)
        // On an iPad the letters would grow as tall as the screen.
        NoTaller(than: 640) {
            Card(paint: .block, least: room.words, inside: room.inside, spacing: room.between) { SignText(say("GET ME"), say("MOVING"), spoken: say("Get me moving")) } rest: {
                HowLong(model: model, minutes: minutes, want: what?.want) { minutes = $0 }
                HowYouGo(model: model)
                FindIt(model: model, what: what, go: go)
            }
        }
    }
}
/// Room up to a height, and more only for what needs it. A frame with a height in it stays that tall whatever is in it, so in the largest text the card lay over the switch above it and the field below.
private struct NoTaller: Layout {
    let than: CGFloat
    private func size(_ room: ProposedViewSize, _ its: Subviews) -> CGSize {
        guard let it = its.first else { return .zero }
        let size = it.sizeThatFits(.init(width: room.width, height: room.height.map { min($0, than) })); return size.height <= than ? size : it.sizeThatFits(.init(width: room.width, height: than))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { size(proposal, subviews) }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { subviews.first?.place(at: bounds.origin, proposal: .init(bounds.size)) }
}
private struct Pressed: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.85 : 1) }
}

/// With a friend, or just them. One switch for everything below it, and every board after this one goes by it.
struct WhosGoing: View {
    let model: StallModel
    /// On Home it begins the page. See `TopRow`.
    var isInTopRow = false
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.pages) private var pages
    @Environment(\.isPicture) private var isPicture
    var body: some View {
        let switches = Toggle(isOn: Binding { model.stall.isWithFriend } set: { model.go(withFriend: $0) }) { Text(say("With a friend")) }.toggleStyle(PaintedSwitch())
        // The switch stands right beside its words there. With very large letters both need the whole row.
        if isInTopRow { TopRow { switches.fixedSize(horizontal: !type.isAccessibilitySize, vertical: false) } } else {
            // A finger needs more height than there is to see of it. That doesn't push the rest away.
            switches.padding(.vertical, -6)
        }
        if model.stall.isWithFriend, !isPicture {
            // Under the line about a walk they've planned it's one line too, so the button stays in sight on the smallest phone.
            if !model.company.isEmpty { WhichFriends(model: model) } else if model.hasNoFriendsYet { RowBox { RowButton(say("Add a friend"), model.stall.plans.isEmpty ? say("Then one tap asks them. Until then you ask with the sign.") : say("Then one tap asks them.")) { pages.wrappedValue.append(.friends) } } }
        }
    }
}
/// Which of them, if they know that already. It's one line that says who's ticked, and a tap opens the list under it. The switch above stays where it is.
/// It's closed whenever the switch is turned on, so on the smallest phone the button below is still in sight.
private struct WhichFriends: View {
    let model: StallModel
    @State private var isOpen = false
    @Environment(\.calm) private var calm
    var body: some View {
        let who = Words.ticked(model.ticked.map(\.name))
        VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation(calm ? nil : .quick) { isOpen.toggle() } } label: {
                HStack(spacing: 10) { Whole(who, .said); Image(systemName: isOpen ? "chevron.up" : "chevron.down").font(.system(.body, weight: .black)).accessibilityHidden(true) }
                    .modifier(InARow()).onCard(.box, corner: Corner.tile).contentShape(.rect(cornerRadius: Corner.tile, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(say("Which friends")).accessibilityValue(who).accessibilityHint(isOpen ? say("Closes the list") : say("Opens the list"))
            // Every one of them is on the board itself, so with many friends or very large text it's the board that scrolls, and none is out of reach.
            if isOpen { VStack(alignment: .leading, spacing: 4) { ForEach(model.company) { TickedFriend(who: $0, model: model) } }.transition(.fade) }
        }
    }
}
/// A friend by the picture they've picked, filled in when they're coming, with a tick at the end of the line.
private struct TickedFriend: View {
    let who: Friend
    let model: StallModel
    var body: some View {
        let isOn = model.stall.ticks.contains { $0.id == who.id }
        Button { model.tick(who, !isOn) } label: {
            HStack(spacing: 14) {
                FriendFace(picture: who.picture, isFilled: isOn).frame(width: 44, height: 44)
                Whole(who.name, .said)
                Image(systemName: "checkmark").font(.system(.title3, weight: .black)).opacity(isOn ? 1 : 0).accessibilityHidden(true)
            }
            .atLeast(48).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel(who.name).accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
extension StallModel {
    /// What's on their list, the newest first. Somebody to see is only among it when they've said it's with a friend, and then before anything else: the start board has room for three, and that's who they meant.
    var ideas: [Want] { stall.ideas(withFriend: stall.isWithFriend) }
}

/// "Walk for up to 25 minutes each way." The words over the number go by how they get there. The minutes are the ones to get there, so it says that they're one way. It ends at the longest walk they've set.
/// Before they've said a number it's on how far they usually go for that, and says whose number it is.
struct HowLong: View {
    let model: StallModel, minutes: Int?, want: Want?
    let keep: (Int) -> Void
    var body: some View {
        Slide(say("Minutes to get there"), Scale.minutes(upTo: model.stall.rules.longestWalk), at: minutes ?? model.stall.usual(for: want), over: model.stall.rules.pay.goesFor, aside: minutes == nil ? model.words.usual(for: want, model.stall) : nil, shown: { say("\($0) minutes each way") }, typed: Scale.minutes(in:), keep: keep)
    }
}

/// "Walking, running or biking?" One setting, asked here every time. My kind of walk has the same one.
struct HowYouGo: View {
    let model: StallModel
    var body: some View {
        Choices(label: say("Walking, running or biking?"), values: Pay.allCases, name: \.name, isChosen: { $0 == model.stall.rules.pay }, choose: { way in model.change { $0.pay = way } })
    }
}

/// The step between what and looking. What they picked fills the board, and under it is one question: right now, later today or tomorrow. The last two open a slider for the earliest they'd leave. It's the only place that asks when, and it asks nothing else.
struct WhenScreen: View {
    let model: StallModel
    /// Whoever comes back from a suggestion can change the minutes here too.
    let changes: Bool
    let ask: @MainActor (Ask) -> Void
    /// The earliest they'd leave, once they've moved that. It's kept outside, so it's still there after Back.
    @Binding private var earliest: Earliest
    @State private var what: Ask.What
    /// They stay as they are while somebody reads them, whatever the clock does.
    @State private var now: Date
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isShort) private var isShort

    init(model: StallModel, what: Ask.What, changes: Bool, earliest: Binding<Earliest>, ask: @escaping @MainActor (Ask) -> Void) {
        self.model = model; self.changes = changes; self.ask = ask; _earliest = earliest; _what = State(initialValue: changes ? model.stall.asFarAsTheyGo(what) : what); _now = State(initialValue: model.now)
    }
    static let paint = Paint.page

    var body: some View { GeometryReader { board($0.size) } }
    private func board(_ size: CGSize) -> some View {
        // With its slider open one of them is as tall as two. On the smallest phone all of it only fits in smaller letters, and nobody should have to scroll for the last one. With the minutes over them that goes for the usual phone too.
        let isTight = earliest.open != nil && size.height < (changes ? 800 : 660)
        return Hoarding(least: isTight ? min(least, 100) : least) { if isOnTheSlider { Color.clear.accessibilityHidden(true) } else { Picked(what: what, model: model) } } panel: {
            VStack(alignment: .leading, spacing: isTight ? 10 : 14) {
                if changes { HowLong(model: model, minutes: what.minutes, want: what.want) { what = what.within($0) } }
                Text(say("When?")).heading()
                // What's free can come in, or change, while they're reading. A finger on its way to the old time doesn't pick the new one.
                WhenCards(times: model.times(for: what, asOf: now, from: earliest), model: model, earliest: $earliest, tall: tall(on: size), isTight: isTight) { ask(what.at($0)) }.steady(model.taken)
            }
        }
        .environment(\.paint, .page)
        .environment(\.barTitle, title)
        .sensoryFeedback(.selection, trigger: what)
        .onChange(of: scenePhase) { if $1 == .active { now = model.now } }
        // Somebody who tries one after the other hasn't picked yet.
        .task(id: what) { if changes, (try? await Task.sleep(for: .seconds(0.8))) != nil { model.lookEarly(for: what) } }
    }
    /// On the smallest phone there's no room for the ring and a slider that says the same minutes. The answers come first.
    private var isOnTheSlider: Bool { changes && isShort && what.want == nil }
    /// The least that what they picked gets.
    private var least: CGFloat { isOnTheSlider ? 0 : isShort ? 100 : changes ? 110 : 150 }
    /// What the answers may take together: all that what they picked has no use for, so nothing's left empty between the two. The ring likes to be about as tall as half the board is wide, and words need only as much as their lines are high.
    private func tall(on size: CGSize) -> CGFloat {
        let isBeside = size.width > size.height * 1.05 && size.width > 700, isWide = size.width > 600
        let picked: CGFloat = switch what {
        case .minutes: min(size.width * 0.56, size.height * 0.34)
        case .want(let want, let most, _): CGFloat(model.words.sign(what.words ?? want.words).count) * (isWide ? 210 : 108) + (most == nil ? 0 : 36)
        }
        return min(isWide ? 580 : 440, max(0, size.height - (isWide ? 170 : isShort ? 145 : 155) - (isBeside || isOnTheSlider ? 0 : max(least, picked)) - (changes ? 160 : 0)))
    }
    private var title: String { what.want == nil ? say("Get me moving") : say("I'm in the mood for") }
}
/// What they picked, as large as the board has room for: the minutes in their ring, or the words. With both the words are painted, and how far is right under them.
struct Picked: View {
    let what: Ask.What, model: StallModel
    var body: some View {
        switch what {
        case .minutes(let minutes):
            ZStack { MinutesRing(minutes: minutes, way: model.stall.rules.pay == .either ? nil : model.stall.rules.pay.ways[0]).id(minutes).transition(.handover) }.aspectRatio(1, contentMode: .fit).frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityElement().accessibilityLabel(say("\(minutes) minutes to get there")).accessibilityAddTraits(.isHeader)
        case .want(let want, let most, _):
            let words = what.words ?? want.words
            VStack(alignment: .leading, spacing: 8) {
                SignText(lines: model.words.sign(words), spoken: words.capitalizedFirst, typed: true)
                if let most { Text(model.words.upTo(most, model.stall.rules.pay)).heading() }
            }
        }
    }
}
/// The answers to "When?". Right now is a card that's a button all over, with what that means and what it's like out. Whoever wants to be out of the door finds it at a glance.
/// Later today and tomorrow are only their words. A tap opens one of them in place: the earliest they'd leave on a slider, what that means under it, and one arrow that goes looking. Opening one closes the other.
/// Where it says what a time means, what the weather service warns of comes first. What it's like out comes in when it comes, and nothing moves for it.
struct WhenCards: View {
    let times: [(choice: Choice, means: Words.Meaning)], model: StallModel
    @Binding var earliest: Earliest
    /// How tall they are together at the least, so nothing's left empty between what they picked and these.
    var tall: CGFloat = 0
    /// Smaller letters and less air, for more of them than a small phone has room for.
    var isTight = false
    let choose: @MainActor (Ask.When) -> Void
    /// The most room the lines under the slider have needed so far. They keep it, so nothing moves under a finger that's on the track.
    @State private var most: CGFloat = 0
    @Environment(\.paint) private var board
    @Environment(\.margin) private var margin
    @Environment(\.isShort) private var isShort
    @ScaledMetric(relativeTo: .title) private var one: CGFloat = 1

    var body: some View {
        VStack(spacing: isTight ? 9 : 12) {
            ForEach(times, id: \.choice.id) { time in
                if time.choice.when == .now { card(time, .block, share * 1.5) }
                else if earliest.open != time.choice.id { closed(time) }
                else if let all = time.choice.earliest { slider(time, all) }
                else { card(time, board.part, 0) }
            }
        }
        // Only a time that comes, goes or opens, and the sky once somebody knows it. What a finger moves is there at once.
        .animation(.quick, value: times.map { "\($0.choice.id), \($0.means.sky == nil)" })
        .sensoryFeedback(.selection, trigger: earliest.open)
    }
    /// Nothing but what it's called.
    private func closed(_ time: (choice: Choice, means: Words.Meaning)) -> some View {
        Button { withAnimation(.quick) { most = 0; earliest.open = time.choice.id } } label: {
            Text(time.means.name).font(letters(28)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20).padding(.vertical, 8).atLeast(max(44, share), maxWidth: .infinity)
                .onCard(board.part, corner: Corner.tile).contentShape(.rect(cornerRadius: Corner.tile, style: .continuous))
        }
        .buttonStyle(Pressed()).landing("\(time.choice.id)")
    }
    /// All of the card is the button. A warning that comes in while a finger is on its way is there to be read first.
    private func card(_ time: (choice: Choice, means: Words.Meaning), _ paint: Paint, _ least: CGFloat) -> some View {
        Button { choose(time.choice.when) } label: {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 1) { Text(time.means.name).font(letters(28)); lines(time.means) }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                arrow
            }
            .padding(.horizontal, 20).padding(.top, isTight ? 8 : 11).padding(.bottom, isTight ? 6 : 9).atLeast(least)
            .onCard(paint, corner: Corner.tile).contentShape(.rect(cornerRadius: Corner.tile, style: .continuous))
        }
        .buttonStyle(Pressed()).landing("\(time.choice.id)").steady(time.means.warning)
        .accessibilityLabel(time.means.spoken)
    }
    /// Its name and the arrow go looking, and so do the lines about it. Between those is the earliest they'd leave, the largest on the card.
    private func slider(_ time: (choice: Choice, means: Words.Meaning), _ all: ClosedRange<Int>) -> some View {
        let isToday = !time.choice.when.isTomorrow, first = time.choice.when.earliest ?? all.lowerBound
        return VStack(alignment: .leading, spacing: 0) {
            Button { choose(time.choice.when) } label: {
                HStack(spacing: 16) { Text(time.means.name + ",").font(letters(28)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading); arrow }
                    .padding(.horizontal, 20).padding(.top, isTight ? 2 : 8).atLeast(44).contentShape(.rect)
            }
            .buttonStyle(Pressed()).landing("\(time.choice.id)")
            .accessibilityLabel(model.words.spoken(time.means, from: first))
            Slide(from: isToday ? say("Later today, the earliest") : say("Tomorrow, the earliest"), Scale(all, step: 15), at: first, after: model.words.earliest(first).means, large: letters(36), thick: isTight ? 44 : 50, shown: model.words.hour, typed: Rules.read) {
                earliest.moves(time.choice.when, to: $0)
            }
            .padding(.horizontal, 20)
            Button { choose(time.choice.when) } label: {
                VStack(alignment: .leading, spacing: 1) { lines(time.means) }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { most = max(most, $0) }
                    .atLeast(most, maxWidth: .infinity, alignment: .topLeading).padding(.horizontal, 20).padding(.top, isTight ? 5 : 8).padding(.bottom, isTight ? 6 : 11).contentShape(.rect)
            }
            // The arrow has said all of it.
            .buttonStyle(Pressed()).accessibilityHidden(true)
        }
        .onCard(board.part, corner: Corner.tile)
    }
    /// What the ones with only their words get. Right now gets half as much again. The one that's open is as tall as it has to be, and the others make do with what that leaves.
    private var share: CGFloat {
        let isOpen = times.contains { $0.choice.when != .now && $0.choice.id == earliest.open }, closed = CGFloat(times.count - (isOpen ? 2 : 1))
        return min(110, max(0, (tall - (isOpen ? 250 : 0) - 12 * CGFloat(times.count - 1)) / (closed + 1.5)))
    }
    private func lines(_ means: Words.Meaning) -> some View {
        Group {
            if let warning = means.warning { Warns(words: warning).font(.system(style, design: .rounded, weight: .heavy)) }
            Text(means.leave).font(.system(style, design: .rounded, weight: .semibold))
            Text(means.sky ?? " ").font(.system(style, design: .rounded, weight: .medium)).contentTransition(.opacity)
        }
        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }
    private var arrow: some View { Image(systemName: "arrow.right").font(.system(margin > 24 ? .largeTitle : .title, design: .rounded, weight: .black)).dynamicTypeSize(...DynamicTypeSize.xLarge) }
    /// The large words, on an iPad a step larger still, and on the smallest phone smaller.
    private func letters(_ size: CGFloat) -> Font { .system(size: size * one * (margin > 24 ? 1.3 : isTight && isShort ? 0.75 : isTight || isShort ? 0.86 : 1), weight: .black, design: .rounded) }
    private var style: Font.TextStyle { margin > 24 ? .title3 : isTight || isShort ? .subheadline : .callout }
}

extension String {
    /// Nothing in it that could be a word yet.
    var isBlank: Bool { allSatisfy { !$0.isLetter && !$0.isNumber } }
}

/// Something on its way to their list or to being looked for: the words, and what kind of thing that is. It's guessed while they type, until they say so themselves.
struct Draft: Hashable {
    var words: String { didSet { if words != oldValue { isReady = false }; if !hasPicked, let guess = Typed.guess(words) { typed = guess } } }
    private(set) var typed: Typed
    private var hasPicked = false
    /// It's from their list or from one of the examples, so it's known what kind of thing it is. Once they type on, it's their own words again.
    private var isReady = false
    /// What nobody can place is somewhere: then a map gets asked for the very words, and food has them too.
    init(_ words: String = "", _ typed: Typed = .place) { self.words = words; self.typed = typed }
    init(words: String = "", kind: Want.Kind) { self.init(words, kind == .food ? .food : kind == .person ? .person : .place) }
    init(_ want: Want) { self.init(words: want.words.capitalizedFirst, kind: want.kind); if want.isWhole { typed = .toDo }; isReady = true }
    init(ready words: String, _ typed: Typed) { self.init(words.capitalizedFirst, typed); isReady = true }
    /// What they've asked for, the way they said it, for whoever goes back to it. Nil when they've only said how far.
    init?(_ what: Ask.What) {
        guard let want = what.want, let words = what.words else { return nil }
        self.init(want); if words != want.words { self = Draft(ready: words, want.joy == nil ? typed : .toDo) }
    }
    mutating func pick(_ kind: Typed) { typed = kind; hasPicked = true }
    var isBlank: Bool { words.isBlank }
    /// With more than there's room for nothing is looked for, and the field says why.
    var isTooLong: Bool { Want.isTooLong(words) }
    /// Nothing in the words says what kind of thing it is.
    var isUnclear: Bool { !isReady && !isBlank && Typed.guess(words) == nil }
    /// The same thing, whether they've tapped it or typed it.
    func says(_ other: Draft) -> Bool { typed == other.typed && words.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare(other.words) == .orderedSame }
}
extension StallModel {
    /// Both halves of the question, as they've filled them in. What they've left out is left to the stall: how far they usually go for that, or what gets them out.
    func asks(_ minutes: Int?, _ draft: Draft) -> Ask.What { asks(for: draft, within: minutes) ?? minutes.map { .minutes($0) } ?? .usual(stall.rules) }
    /// What for, in their words. Nil with nothing in the field.
    func asks(for draft: Draft, within most: Int?) -> Ask.What? { draft.isBlank ? nil : want(draft).map { .typed(draft.words, for: $0, within: most) } }
    /// How far they've said for what's being looked for, so something else instead is no farther. Their usual limit isn't something they've said for this one.
    var said: Int? { stall.ask?.what.minutes.flatMap { $0 == Scale.minutes.within(stall.rules.longestWalk) ? nil : $0 } }
    /// What's on their list already is that thing, with everything there is to know about it.
    func want(_ draft: Draft) -> Want? { if let known = stall.listed(draft.words), Draft(known).typed == draft.typed { known } else { want(draft.words, as: draft.typed) } }
}

/// Food, someone, somewhere or something to do: the guess is filled in, and a tap corrects it.
struct KindOfThing: View {
    @Binding var draft: Draft
    var body: some View { Choices(label: say("What kind of thing it is"), values: Typed.allCases, fits: true, name: \.name, isChosen: { $0 == draft.typed }, choose: { draft.pick($0) }) }
}

/// The same on a board of its own, for something else after a suggestion that wasn't it, or for asking somebody along. It has their whole list. How far they've said before still goes.
struct MoodScreen: View {
    let model: StallModel, minutes: Int?
    let ask: @MainActor (Ask.What) -> Void
    @State private var draft: Draft
    /// Their words on the board, as of the last pause.
    @State private var painted: String
    /// It came up for somebody they've named already, so it doesn't ask with whom.
    private let isForSomebody: Bool

    init(model: StallModel, first: Draft?, minutes: Int?, ask: @escaping @MainActor (Ask.What) -> Void) {
        self.model = model; self.minutes = minutes; self.ask = ask; isForSomebody = first?.typed == .person
        _draft = State(initialValue: first ?? Draft()); _painted = State(initialValue: first?.words ?? "")
    }
    private var shown: String { painted.isBlank ? say("Anything?") : painted }

    var body: some View {
        Hoarding(least: 110) {
            VStack(alignment: .leading, spacing: 12) {
                Text(say("I'm in the mood for")).heading()
                SignText(lines: model.words.sign(shown), spoken: shown, typed: true)
            }
        } panel: {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 14) {
                    PillField(label: say("What you're in the mood for"), example: say("Type anything"), text: $draft.words, isName: draft.typed == .person, goes: true, opens: draft.isBlank, painted: $painted, done: go)
                    if draft.isTooLong { TooLong() } else if !draft.isBlank { KindOfThing(draft: $draft) }
                }
                .staysAboveTheKeyboard("mood", while: draft.words, painted: painted)
                if draft.isBlank, !model.ideas.isEmpty {
                    Text(say("From your list")).heading().padding(.top, 4)
                    Choices(label: say("From your list"), values: model.ideas, fits: true, name: { $0.words.capitalizedFirst }, isChosen: { _ in false }, choose: { ask(.want($0, within: minutes)) })
                }
                FindIt(model: model, what: what, go: go).padding(.top, 6)
                // Under the button, so that one is where it always was.
                if !isForSomebody { WhosGoing(model: model) }
            }
        }
        .environment(\.paint, .page)
    }
    private var what: Ask.What? { draft.isTooLong ? nil : model.asks(for: draft, within: minutes) }
    private func go() { if draft.isTooLong { TooLong.isHeard() } else if let what { ask(what) } }
}
