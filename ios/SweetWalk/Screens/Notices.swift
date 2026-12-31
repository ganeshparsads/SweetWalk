import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// When there's nothing to offer you still get a straight answer: what's going on, and what you can do about it.
struct ClosedScreen: View {
    let why: Stall.Closed
    let model: StallModel
    /// Back to what was asked, or straight to asking for something else.
    let reask: @MainActor () -> Void
    /// The plan they've called off, and whether "Find me something else" is asking what would be better.
    let notThis: Outing?
    @Binding var asksBetter: Bool
    /// What they've typed there instead.
    let rather: @MainActor (Ask.What) -> Void
    let ask: @MainActor (RootView.Page) -> Void
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.isShort) private var isShort

    var body: some View {
        ZStack {
            if asksBetter, let notThis { Better(lead: notThis, model: model, rather: rather).environment(\.paint, .page).environment(\.goBack) { asksBetter = false }.transition(.handover) } else { board.transition(.handover) }
        }
        .preference(key: GroundKey.self, value: asksBetter ? Paint.page.ground : nil)
        .animation(.quick, value: asksBetter)
    }
    private var board: some View {
        // Two lines can be a little lower, so a warning in the service's own words still leaves room for its buttons on the smallest phone.
        // The line about how long that lasts takes its room from the letters. On the smallest phone they give up more of it, so that "Go anyway" is in sight under two better times. With very large text the first good time does: all of it but its rays was behind the bar at the foot.
        Hoarding(least: isQuiet ? 0 : comesAfter ? 110 : wait == nil ? 180 : isShort ? 88 : 150) { if isQuiet { quiet } else { SignText(lines: title, spoken: spoken) } } panel: {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    said
                    if !comesAfter, let wait { Whole(wait, .aside) }
                    if let next = model.next { Text(model.words.nextInShort(next.outing, now: model.now)).aside() }
                    if !comesAfter, let note { Text(note).aside() }
                    // A friend who counted on it knows by now, or doesn't yet.
                    if case .declined = why, let without = model.without { Text(without).aside().bold() }
                }
                VStack(spacing: 10) { actions }
                if comesAfter, wait != nil || note != nil { VStack(alignment: .leading, spacing: 6) { if let wait { Whole(wait, .aside) }; if let note { Text(note).aside() } } }
            }
        }
        .environment(\.paint, .page)
        .environment(\.goBack, goBack)
    }
    private var spoken: String { turned?.spoken ?? title.joined(separator: " ").lowercased().capitalizedFirst }
    /// Nothing near and Nothing fits are news, and not a sign to stop at. So they're a line the size of a heading with the small warning sign beside it, as over a suggestion that isn't quite what was asked for, right above the reason and the ways on.
    private var isQuiet: Bool { switch why { case .nearby, .time: true; default: false } }
    private var quiet: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(.title3, design: .rounded, weight: .heavy)).accessibilityHidden(true)
            Whole(spoken, .heading)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(spoken).accessibilityAddTraits(.isHeader)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }
    /// With very large text one screen has room for why, and for when it's better. How long it lasts and what that does to the streak come after that.
    private var comesAfter: Bool { if case .weather = why { type.isAccessibilitySize } else { false } }
    private var goBack: (@MainActor () -> Void)? {
        // "I'll go after all" is the way back from a no, so the top is free for the way to the start.
        switch why { case .declined, .finished: return nil; default: break }
        // Back to the plan would mean going anyway. That can call an order off, so it's never done by the way.
        if turned != nil { return nil }
        if model.stall.canGoBack { return { Task { await model.back() } } }
        guard model.stall.ask != nil else { return nil }
        return reask
    }

    static let paint = Paint.page
    /// They've said the earliest they'd leave, so nothing goes up for now instead.
    private var isForLater: Bool { model.stall.ask?.when?.earliest != nil }
    /// With what they've lifted for this one.
    private var rules: Rules { model.stall.limits }
    /// It was fine when they said yes to it.
    private var turned: Words.Turned? { model.words.turned(model.stall, now: model.now) }
    private var title: [String] {
        switch why {
        case .weather: turned?.sign ?? [say("STAY"), say("IN")]
        case .shut: turned?.sign ?? [say("THEY'RE"), say("SHUT")]
        case .busy: turned?.sign ?? [say("SOMETHING"), say("CAME UP")]
        case .noForecast: isForLater ? [say("NO"), say("FORECAST")] : [say("LOOK"), say("OUTSIDE")]
        case .nearby: [say("NOTHING"), say("NEAR")]
        case .time: [say("NOTHING"), say("FITS")]
        case .location: [say("WHERE"), say("ARE YOU?")]
        case .lost: [say("WHERE"), say("ARE WE?")]
        case .offline: [say("NO"), say("SIGNAL")]
        case .declined: model.stall.isCalledOff ? model.words.calledOff(model.stall) : [say("NOT"), say("TODAY")]
        case .quiet, .finished: [say("SEE YOU"), say("SOON")]
        }
    }
    @ViewBuilder private var said: some View {
        switch why {
        // The service's own words, or what the place says, or when their calendar says they're busy, and who said so. "It's colder than you like" is ours.
        case .weather, .shut, .busy:
            // A warning is a small sign under the large letters, and one tap opens it. What's ours is one short line anyway.
            if let warning { WeatherSign(weather: warning) } else { VStack(alignment: .leading, spacing: 1) {
                Text(reason).sentence()
                if let source = turned?.source ?? model.stall.reasonToStay.flatMap({ model.words.stay($0).source }) { Whole(source, .system(.subheadline, design: .rounded, weight: .semibold)) }
            }
            .fixedSize(horizontal: false, vertical: true).readsAsOne([reason, turned?.source ?? model.stall.reasonToStay.flatMap({ model.words.stay($0).source })]) }
            if let means = turned?.means ?? model.words.besidesTheWeather(model.stall) { Text(means).sentence().padding(.top, 6) }
        default: Text(reason).sentence()
        }
    }
    /// When it's the service that says so. Something in their calendar at the same time comes first, as it does in what's said.
    /// With a plan in its way, until when and in whose words is said right away, and nothing has to be tapped for it. What nobody goes out in is as large as ever.
    private var warning: Words.Weather? {
        guard case .weather = why, let said = model.stall.reasonToStay.flatMap(model.words.warning), turned == nil || said.isGrave else { return nil }
        return said
    }
    private var reason: String {
        switch why {
        case .weather(let why): turned?.text ?? say("\(say(kept: why)).")
        case .shut: turned?.text ?? say("They're shut when you'd get there.")
        case .busy: turned?.text ?? say("Something came up.")
        case .noForecast: model.words.nobodyKnows(model.stall)
        case .nearby: model.words.nothingNear(model.stall)
        case .time: model.words.nothingFits(model.stall, now: model.now)
        case .location: say("Sweet Walk looks for things near you, so it needs to know where you are. Only Apple Maps gets your exact location. The forecast and the rest get a rough area.") + " " + say("Or type a street or a neighborhood, and it looks around there.")
        case .lost: say("Your \(model.words.device) hasn't worked out where it is yet. It's quicker near a window or outside.") + " " + say("Or type a street or a neighborhood, and it looks around there.")
        case .offline: say("The map isn't answering.")
        // With a plan, an order or a table goes too, and that's the news.
        case .declined: model.stall.isCalledOff ? model.closing ?? say("Plans change.") : next ?? say("See you tomorrow.")
        case .quiet, .finished: next ?? say("The next one goes up soon.")
        }
    }
    /// The walk after this one, if there's a good time for it.
    private var next: String? { model.next.map { model.words.next($0.outing, model.stall.habits, now: model.now) } }
    /// What staying in does to the streak.
    private var note: String? {
        switch why { case .weather, .declined: model.words.stayingIn(model.streak, now: model.now); default: nil }
    }

    /// Why there's nothing sooner, when the first good time is more than a day away.
    private var wait: String? { if case .weather = why { model.words.wait(model.stall, now: model.now) } else { nil } }

    @ViewBuilder private var actions: some View {
        if let next = model.next { KeepNext(next: next, model: model) { if why == .finished { Button(say("Not now")) { model.passNext(); ask(.you) } } else { goAfterAll } } } else { usual }
        // Nobody has to look for something else, or go after all, to be done with it.
        if case .declined = why, model.stall.isCalledOff { Button(say("Done")) { model.leave() }.buttonStyle(PlainButton()) }
    }
    private var goAfterAll: some View { Button(say("I'll go after all")) { Task { await model.back() } } }
    @ViewBuilder private var usual: some View {
        switch why {
        case .weather: if turned == nil { GoodDays(model: model) } else { WaysOn(model: model) }
        case .shut: WaysOn(model: model)
        case .busy: WaysRound(model: model)
        // For a time they've said, how it looks out there now is no answer.
        case .noForecast: if isForLater { Button(say("Look again")) { again() }.buttonStyle(PaintedButton()); change.buttonStyle(OutlinedButton()) } else { HowIsIt(model: model) }
        case .offline, .quiet, .finished: Button(say("Look again")) { again() }.buttonStyle(PaintedButton())
        case .nearby:
            // Farther first, and by bike beside it. Whoever goes as far as anybody does, and by bike too, can only look again.
            if let farther = model.stall.farther { Farther(minutes: farther, model: model).buttonStyle(PaintedButton()); if rules.pay == .foot { ByBikeToo(model: model).buttonStyle(OutlinedButton()) } }
            else if rules.pay == .foot { ByBikeToo(model: model).buttonStyle(PaintedButton()) } else { Button(say("Look again")) { again() }.buttonStyle(PaintedButton()) }
            elsewhere
        case .time:
            let miss = model.stall.nothingFits
            if let lift = miss?.lifts { LiftOnce(words: model.words.fine(miss), lift: lift, model: model).buttonStyle(PaintedButton()); change.buttonStyle(OutlinedButton()) }
            else if !rules.afterDark { LiftOnce(words: say("After dark is fine"), lift: Lift(dark: true), model: model).buttonStyle(PaintedButton()); change.buttonStyle(OutlinedButton()) } else { change.buttonStyle(PaintedButton()) }
            EarlierTomorrow(model: model).buttonStyle(OutlinedButton())
            elsewhere
        case .location:
            Button(say("Open Settings")) { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }.buttonStyle(PaintedButton())
            Button(say("Look again")) { again() }.buttonStyle(OutlinedButton())
            WhereFrom(model: model)
        // It may know. It only doesn't yet, so Settings would be of no use.
        case .lost:
            Button(say("Look again")) { again() }.buttonStyle(PaintedButton())
            WhereFrom(model: model)
        case .declined:
            if model.stall.isCalledOff { Button(say("Find me something else")) { asksBetter = true }.buttonStyle(PaintedButton()) }
            if model.stall.canGoBack { goAfterAll.buttonStyle(OutlinedButton()) }
        }
    }
    private var change: some View { let was = model.stall.ask; return Button(model.words.change) { ask(.when(was?.what ?? .usual(model.stall.rules), changes: true)) } }
    private var elsewhere: some View { Button(say("I'm in the mood for something else")) { ask(.mood(nil, within: model.said)) }.buttonStyle(OutlinedButton()) }
    private func again() { Task { await model.lookAgain() } }
}

/// Where they are in their own words, for whoever would rather not let the phone say, or has one that doesn't know. Only the map hears it.
private struct WhereFrom: View {
    let model: StallModel
    @State private var typed = ""
    @State private var keeps = false
    private var isBlank: Bool { Whereabouts.tidy(typed) == nil }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .trailing) {
                PillField(label: say("Where you are"), example: say("Type anything"), text: $typed, isName: true, tail: isBlank ? 20 : 62, goes: true, done: go)
                if !isBlank { Button(action: go) { Image(systemName: "arrow.right").accessibilityLabel(say("Look around there")) }.buttonStyle(ArrowButton()).padding(.trailing, 6).disabled(model.placing == .looking) }
            }
            if !isBlank { Toggle(isOn: $keeps) { Text(say("Remember it for the next time")) }.toggleStyle(PaintedSwitch()) }
            switch model.placing {
            case .unknown: Text(say("The map doesn't know that place. Add the city, or try a street nearby.")).aside().bold()
            case .silent: Text(say("The map isn't answering.")).aside().bold()
            case .looking, nil: EmptyView()
            }
        }
        .padding(.top, 4).staysAboveTheKeyboard("where", while: typed)
    }
    private func go() { Task { await model.lookAround(typed, keeping: keeps) } }
}

/// The rays run round their ring while the phone looks.
struct LookingScreen: View {
    let model: StallModel
    /// Back to where it was asked, or to what was up before.
    let stepBack: @MainActor () -> Void
    @Environment(\.calm) private var calm
    /// How many times what it says has changed, once it's taking long.
    @State private var turns = 0
    private let count = 12
    /// What it's doing. Whoever listens hears this one all along, and not another line every few seconds.
    private var checking: String { model.isReadingUp ? say("Finding out what's worth it there.") : model.isLookingFurther ? say("Nothing like that close by. Looking for the next best thing.") : model.around != nil ? say("Looking around \(model.around!.name).") : model.readsCalendar ? say("Checking what's near, the weather, the light and your calendar.") : say("Checking what's near, the weather and the light.") }
    private var kind: String? { model.words.meanwhile(turns) }

    var body: some View {
        Hoarding {
            VStack(spacing: 28) {
                TimelineView(.animation(paused: calm)) { time in
                    let turn = time.date.timeIntervalSinceReferenceDate * 0.8
                    ZStack {
                        ForEach(0..<count, id: \.self) { i in
                            let behind = (turn * Double(count) - Double(i)).truncatingRemainder(dividingBy: Double(count))
                            RingShape(minutes: count, inner: 0.56, only: i).opacity(calm ? 1 : max(0.2, 1 - behind / Double(count)))
                        }
                    }
                    .frame(maxWidth: 320, maxHeight: 320).frame(maxWidth: .infinity)
                }
                .accessibilityHidden(true)
                // Something's found a moment before it's up, while the phone reads up on it. That's said the moment it's known.
                ZStack { if model.isReadingUp { SignText(say("FOUND IT")).transition(.fade) } else { SignText(say("LOOKING")).transition(.fade) } }
                    .frame(maxHeight: 170).animation(.quick, value: model.isReadingUp)
            }
        } panel: {
            ZStack(alignment: .topLeading) { Text(kind ?? checking).sentence().accessibilityLabel(checking).id(kind).transition(.handover) }
                .atLeast(90, maxWidth: .infinity, alignment: .topLeading).animation(.quick, value: kind)
        }
        .environment(\.paint, .page)
        .environment(\.goBack, stepBack)
        .task { while (try? await Task.sleep(for: .seconds(Words.patience))) != nil { turns += 1 } }
    }
}
