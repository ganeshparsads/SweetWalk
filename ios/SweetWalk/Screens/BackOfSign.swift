import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// The back of the card, all about the place: how far it is and until when it's open, the way there on real streets, and a banner with what's there. What there is to do stands under those.
struct BackOfSign<Foot: View>: View {
    let outing: Outing
    let model: StallModel
    /// Nobody needs the way to where they're standing.
    var isThere = false
    /// What there is to decide.
    @ViewBuilder let foot: Foot
    @State private var known: Known?
    /// What can be done down there already. It isn't here a second time.
    @State private var atTheFoot: Set<Act> = []
    @Environment(\.paint) private var board
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        let known = known?.id == outing.id ? known! : Known(outing, model), looksUp = known.isTold && model.nobodySays(outing)
        let paint = outing.paint.standing(on: board)
        // This side is about the place, so the weather is not on it. A wet day still has its warning before they go.
        Reverse(paint: paint) {
            // Nobody finds a made-up shop on a map, and nobody needs one for where they're standing.
            NameOut(name: outing.spot.name, leads: !isThere && !model.words.isPractice) { model.show(outing.spot) }.hearsItTurn(onTheBack: true)
            // In practice nobody walks anywhere, and there's no such place.
            if !isThere, !model.words.isPractice { HowFar(outing: outing, model: model, waits: known.waits && !known.isTold && outing.hasDoor) }
            if outing.trail != nil || known.waits && model.start != nil { WayThere(model: model, trail: outing.trail, from: model.start, to: outing.spot.at, name: outing.spot.name, minutes: outing.minutes, paint: outing.paint, height: width == .compact ? 150 : 240) { model.show(outing.spot) } }
            Banner(outing: outing, model: model, isThere: isThere)
            if !isThere {
                let leads = !atTheFoot.contains(looksUp ? .looksUp : .way), asks = model.offersToAsk(on: outing) && !atTheFoot.contains(.asks)
                VStack(spacing: 4) {
                    OnACard {
                        if !model.words.isPractice, !looksUp, model.site(of: outing) != nil { TheirPage(outing: outing, model: model) }
                        // The page on Apple Maps has the way there on it as well. A theater's website hasn't, and there the name still leads to it.
                        if leads {
                            ZStack { if looksUp { LookItUp(outing: outing, model: model) } else { Button(say("Show the way")) { model.showTheWay(outing.spot) } } }.steady(looksUp)
                        }
                    }
                    if asks { AskButton(outing: outing, model: model).buttonStyle(PlainButton()) }
                    if !atTheFoot.contains(.saves) { SaveForLater(spot: outing.spot, model: model) }
                    if model.mayPutIn, !atTheFoot.contains(.putsIn) { PutIn(model: model).buttonStyle(PlainButton()) }
                }
            }
        } foot: { foot.onPreferenceChange(ActsKey.self) { [$atTheFoot] in $atTheFoot.wrappedValue = $0 } }
        .noting($known, outing, model)
    }
}

/// How often they've been there and a word or two for what's there, on one line. A tap opens it to whole sentences, with who says so under them.
/// Closed, it's as tall with nothing known as with everything, so whatever comes in late moves nothing. Open, it stays as it was read, and has the rest the next time.
private struct Banner: View {
    let outing: Outing, model: StallModel, isThere: Bool
    @State private var isOpen = false
    /// What it said when it was opened.
    @State private var read: Read?
    /// What whoever listens has been told, or could have found here.
    @State private var told: Set<String> = []
    @Environment(\.paint) private var paint
    @Environment(\.calm) private var calm
    @Environment(\.isBehind) private var isBehind
    @Environment(\.reveal) private var reveal
    private static let part = "banner"
    private struct Read: Equatable { let glance: Glance, notes: [String], sayings: [Words.Saying], tips: [Tip], hours: Words.Saying?, isFindingOut: Bool }
    private var now: Read {
        let o = outing, reads = model.isReading(o), sayings = o.card == nil ? [] : model.words.sayings(o, now: model.now).filter { !isThere || $0.source != nil }, tips = model.stall.best(for: o, now: model.now)
        let glance = model.words.glance(model.stall.place(at: o.spot, calendar: model.calendar), sayings, tips, at: o, isFindingOut: reads, now: model.now)
        var notes: [String] = []
        if case .offer = model.stall.phase, let about = model.words.above(o, now: model.now)?.about { notes.append(about) }
        if let habit = model.habit(for: o), o.why?.contains(.instead) != true { notes.append(say("Instead of \(Swap.said(habit.habit)).")) }
        if let why = model.advised(o) { notes.append(why) }
        if !isThere, let dark = model.words.inTheDark(o) { notes.append(dark) }
        if model.stall.isNoted { notes.append(say("It's in your calendar.")) }
        return Read(glance: glance, notes: notes, sayings: sayings, tips: tips, hours: isThere ? nil : model.words.hours(o, isExpected: model.stall.isExpected(o), now: model.now), isFindingOut: reads && sayings.isEmpty && tips.isEmpty)
    }

    var body: some View {
        let fresh = now, it = isOpen ? read ?? fresh : fresh
        VStack(alignment: .leading, spacing: 0) {
            Button { read = isOpen ? nil : fresh; withAnimation(calm ? nil : .quick) { isOpen.toggle() }; if isOpen { reveal?(Self.part) } } label: {
                HStack(spacing: 12) {
                    AsManyAsFit { ForEach(Array(([it.glance.visits] + it.glance.highlights).enumerated()), id: \.offset) { n, words in cell(words, isFirst: n == 0) } }
                        .clipped().frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down").font(.system(.body, design: .rounded, weight: .black)).rotationEffect(.degrees(isOpen ? 180 : 0)).accessibilityHidden(true)
                }
                .padding(.horizontal, 18).atLeast(50).contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityLabel(([it.glance.visits] + it.glance.highlights).aloud).accessibilityHint(isOpen ? say("Closes what's known about it") : say("Opens what's known about it")).accessibilityAddTraits(isOpen ? .isSelected : [])
            if isOpen {
                VStack(alignment: .leading, spacing: 8) {
                    Whole(it.glance.says.joined(separator: " "), .said)
                    if !it.notes.isEmpty { Whole(it.notes.joined(separator: " "), .aside) }
                    // Whose hours those are, over the map, is said here as well.
                    WhoSaysSo(sayings: it.sayings + [it.hours].compactMap(\.self), tips: it.tips, outing: outing, model: model)
                }
                .padding(.horizontal, 18).padding(.bottom, 16).transition(.handover)
            }
        }
        .onCard(paint.turned, corner: Corner.tile).id(Self.part)
        // Still finding out isn't worth keeping up once something is known.
        .onChange(of: fresh) { if isOpen, read?.isFindingOut == true { read = fresh } }
        // Whoever turns it over again finds it closed.
        .onChange(of: isBehind) { if $1 { isOpen = false; read = nil } }
        .onChange(of: outing.id) { isOpen = false; read = nil; told = [] }
        // Whoever hears the board instead of seeing it is told what came in, once, after whatever is being read to them. They stay where they are.
        .onChange(of: isBehind ? nil : fresh.sayings.map(\.text) + fresh.tips.map(model.words.line), initial: true) { was, lines in
            guard let lines else { return }
            let new = lines.filter { !told.contains($0) }; told.formUnion(new)
            if was != nil, was != lines, !new.isEmpty { Aloud.say(new.joined(separator: " ")) }
        }
    }
    private func cell(_ words: String, isFirst: Bool) -> some View {
        Text(words).font(.system(.body, design: .rounded, weight: .black)).multilineTextAlignment(.leading)
            .padding(.leading, isFirst ? 0 : 12).overlay(alignment: .leading) { if !isFirst { Rectangle().frame(width: 2).opacity(0.4) } }.padding(.trailing, 10)
    }
}
/// The first of these, and beside it as many of the others as there's room for in one piece. Whatever would be cut off isn't there at all.
private struct AsManyAsFit: Layout {
    private func shown(_ views: Subviews, _ width: CGFloat) -> [CGSize] {
        var all: [CGSize] = [], x: CGFloat = 0
        for view in views {
            var size = view.sizeThatFits(.unspecified)
            if all.isEmpty { if size.width > width { size = view.sizeThatFits(ProposedViewSize(width: width, height: nil)) } } else if x + size.width > width { break }
            all.append(size); x += size.width
        }
        return all
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let all = shown(subviews, proposal.width ?? .infinity); return CGSize(width: all.reduce(0) { $0 + $1.width }, height: all.map(\.height).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let all = shown(subviews, bounds.width); var x = bounds.minX
        for (n, view) in subviews.enumerated() {
            // Out of sight: it's clipped to where the others are.
            guard n < all.count else { view.place(at: CGPoint(x: bounds.maxX + 4000, y: bounds.minY), proposal: .unspecified); continue }
            view.place(at: CGPoint(x: x, y: bounds.midY - all[n].height / 2), proposal: ProposedViewSize(all[n])); x += all[n].width
        }
    }
}
/// Everybody who had a part in it, once each, in small letters. A name with a page opens that.
private struct WhoSaysSo: View {
    let sayings: [Words.Saying], tips: [Tip], outing: Outing, model: StallModel
    private struct Who: Hashable { let name: String, origin: Origin? }
    private var all: [Who] {
        let site = outing.spot.site, said = sayings.compactMap { one in one.source.map { Who(name: $0, origin: Origin(one, site: site)) } }, others = tips.filter { $0.source != .map }.map { Who(name: model.words.source($0, now: model.now), origin: Origin($0, site: site)) }
        return (said + others).reduce(into: []) { all, new in if !all.contains(where: { $0.name == new.name }) { all.append(new) } }
    }
    var body: some View {
        let all = all, isOffTheMap = tips.contains { $0.source == .map }
        if !all.isEmpty || isOffTheMap {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(all, id: \.self) { SaidBy(name: $0.name, read: model.reading($0.origin)) }
                if isOffTheMap { MapCredit() }
            }
        }
    }
}
private struct SaidBy: View {
    let name: String
    var read: (() -> Void)?
    var body: some View {
        if let read { Button(action: read) { Outward(words: name).font(.small).atLeast(44, alignment: .leading).contentShape(.rect) }.buttonStyle(.plain) } else { Whole(name, .small) }
    }
}

/// The name in large letters. A tap on it goes where a tap on it in front goes, to the place in their maps app, and the arrow beside it says that it leads out. The letters make room for that, so nothing below them moves down.
private struct NameOut: View {
    let name: String
    let leads: Bool, go: @MainActor () -> Void
    var body: some View {
        if leads {
            Button(action: go) { HStack(alignment: .top, spacing: 8) { PageTitle(breaking: name); Image(systemName: "arrow.up.right").font(.system(.body, design: .rounded, weight: .black)).accessibilityHidden(true) }.contentShape(.rect) }
                .buttonStyle(.plain).accessibilityLabel(name).accessibilityHint(say("Opens it in your maps app")).accessibilityAddTraits(.isHeader)
        } else { PageTitle(breaking: name) }
    }
}

/// What most people turn a card over for, in one line: how far it is, and until when it's open.
private struct HowFar: View {
    let outing: Outing, model: StallModel
    /// Their hours were still being looked up when this side came to the front. Then their place is kept, so nothing below moves when they come in.
    let waits: Bool
    @Environment(\.isBehind) private var isBehind
    var body: some View {
        let looks = waits && outing.card == nil && model.isReading(outing), all = model.words.atAGlance(outing, isExpected: model.stall.isExpected(outing), now: model.now)
        ZStack(alignment: .topLeading) {
            if waits { Whole([model.words.far(outing), say("Looking up their hours.")].joined(separator: " "), .said).hidden() }
            if looks { Whole([model.words.far(outing), say("Looking up their hours.")].joined(separator: " "), .said).transition(.handover) } else { Whole(all, .said).transition(.handover) }
        }
        .animation(.quick, value: looks)
        // Whoever heard that they're being looked up hears how that ended.
        .onChange(of: looks) { was, _ in if was, !isBehind { Aloud.say(all) } }
    }
}

/// What was known about a walk when its board came to the front. The buttons go by this, so none of them changes under a finger.
struct Known: Equatable {
    let id: UUID
    /// More was still on its way.
    let waits: Bool
    /// The place had been asked about itself.
    let isTold: Bool
    @MainActor init(_ o: Outing, _ model: StallModel) { id = o.id; waits = model.isReading(o); isTold = o.card != nil }
}
extension View {
    /// Notes what's known each time this side comes to the front.
    func noting(_ known: Binding<Known?>, _ o: Outing, _ model: StallModel) -> some View { modifier(Noting(known: known, outing: o, model: model)) }
}
private struct Noting: ViewModifier {
    @Binding var known: Known?
    let outing: Outing, model: StallModel
    @Environment(\.isBehind) private var isBehind
    func body(content: Content) -> some View {
        content.onChange(of: isBehind ? nil : outing.id, initial: true) { _, now in known = now == nil ? nil : Known(outing, model) }
    }
}

/// Tells whoever hears the app instead of seeing it that something has come in. It waits until what's being read to them is over, and leaves them where they are.
@MainActor enum Aloud {
    #if DEBUG
    /// All that was said, for the tests. Nobody can ask iOS for it.
    private(set) static var said: [String] = []
    #endif
    static func say(_ words: String) {
        #if DEBUG
        said.append(words)
        #endif
        var quietly = AttributedString(words); quietly.accessibilitySpeechAnnouncementPriority = .low
        AccessibilityNotification.Announcement(quietly).post()
    }
}

/// Where there's more to see of a place than fits on a card: its own website, or the map where it has none.
struct TheirPage: View {
    let outing: Outing, model: StallModel
    var body: some View {
        // Until somebody has said that it's open then, the map is where to look.
        let looksUp = model.nobodySays(outing)
        ZStack {
            if looksUp { LookItUp(outing: outing, model: model) }
            else if let open = model.site(of: outing) { Button(action: open) { Outward(words: say("Their website")) } }
            else { Button { model.show(outing.spot) } label: { Outward(words: say("See it on the map")) } }
        }
        .steady(looksUp)
    }
}
/// Something about a place, and under it who says so, if anybody does.
struct SaidLine: View {
    let text: String, source: String?
    /// Opens the page it's from. Only the other side of a board and the page about a place have this: on the front of a plan it stays words.
    var read: (() -> Void)?
    @State private var width = CGFloat.infinity
    @ScaledMetric(relativeTo: .footnote) private var arrow: CGFloat = 12
    @Environment(\.fontResolutionContext) private var context
    var body: some View {
        if let read, let source { Button(action: read) { words { Outward(words: source).font(small(source, beside: 10 + arrow)) }.atLeast(44, maxWidth: .infinity, alignment: .leading).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel([text, source].aloud) }
        else { words { if let source { Text(source).font(small(source)) } }.readsAsOne([text, source]) }
    }
    private func small(_ source: String, beside: CGFloat = 0) -> Font { Whole.font(.small, for: source, in: width - beside, context) }
    private func words(@ViewBuilder _ source: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 1) { Whole(text, .said); source() }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}
/// Where only the day of a show is known, one tap opens their own page, which has the time. Without a page it's the place on Apple Maps.
struct WhenItStarts: View {
    let outing: Outing, model: StallModel
    var body: some View {
        if let read = model.reading(Origin(startOf: outing)) { Button(say("See when it starts"), action: read).accessibilityHint(say("Opens their page")) } else { LookItUp(outing: outing, model: model) }
    }
}
/// Where nobody says when they're open, one tap shows the place on Apple Maps, where people can see its hours. A movie theater has its times on its own website, so there it opens that, if the map lists one.
struct LookItUp: View {
    let outing: Outing, model: StallModel
    var body: some View {
        Group {
            if let read = model.reading(Origin(timesAt: outing, model.calendar)) { Button(action: read) { Outward(words: Tip.Source.theirs.name) }.accessibilityHint(say("Opens their page")) }
            else { Button(say("Look on Apple Maps")) { model.lookUp(outing.spot) } }
        }
        .does(.looksUp)
    }
}

/// "Which maps?", for whoever has more than Apple's. It comes up over the board each time the way or a place is opened, until they make one of them their default. In the settings it's the same card, and there nothing opens.
struct PicksMaps: ViewModifier {
    let model: StallModel
    /// The card with the reminders goes round this one, and "not hidden" in here would bring back every row under it.
    @Environment(\.isBehind) private var isBehind
    private var isUp: Bool { model.whichMaps != nil }
    func body(content: Content) -> some View {
        ZStack {
            content.isCovered(isUp).allowsHitTesting(!isUp).isAway(isUp || isBehind)
            if isUp { WhichOne(model: model).environment(\.hasBar, false).environment(\.goBack) { model.keepMaps() }.transition(.handover) }
        }
        .animation(.quick, value: isUp)
        // Whoever goes elsewhere meanwhile isn't asked there.
        .onDisappear { model.keepMaps() }
    }
}
private struct WhichOne: View {
    let model: StallModel
    /// Off until they turn it on, so one walk with another app changes nothing. In the settings it's on while there is a default.
    @State private var always: Bool
    init(model: StallModel) { self.model = model; _always = State(initialValue: model.mapsApp != nil) }
    var body: some View {
        Raised(away: model.keepMaps) {
            let sign = Lure.halves(say("WHICH MAPS?"))
            PageTitle(sign[0], sign[1], spoken: say("Which maps app?"))
            VStack(spacing: 8) {
                ForEach(model.whichMaps?.apps ?? [], id: \.self) { app in
                    let isTheirs = app == model.mapsApp
                    Button(app.name) { model.show(in: app, always: always) }.buttonStyle(OutlinedButton(chosen: isTheirs)).accessibilityAddTraits(isTheirs ? .isSelected : [])
                }
            }
            Toggle(isOn: Binding { always } set: { always = $0; if !$0 { model.asksEveryTime() } }) { Text(say("Make this my default")) }.toggleStyle(PaintedSwitch())
            Button(say("Not now")) { model.keepMaps() }.buttonStyle(PlainButton())
        }
    }
}
