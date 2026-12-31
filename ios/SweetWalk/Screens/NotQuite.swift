import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// The one honest line above a suggestion that isn't quite what was asked for: "Nothing fits right now." It's the news on that board, so nothing else up there is as large, and all of it is on the other side.
/// When only limits of their own are in the way, one tap lifts them for this walk. Under that is a small sign when there's something about the weather, and "Go anyway" when that has moved it. On a plan there's only the sign. There's nothing here when there's nothing to say.
struct NotQuite: View {
    let outing: Outing
    let model: StallModel
    var isPlan = false

    var body: some View {
        if let above = model.words.above(outing, isPlan: isPlan, now: model.now) {
            VStack(alignment: .leading, spacing: 10) {
                if let about = above.about { Whole(model.words.inShort(outing) ?? about, .heading).accessibilityAddTraits(.isHeader).accessibilityLabel(about) }
                if !isPlan, let lift = outing.lift { LiftOnce(words: model.words.fine(outing.miss), lift: lift, model: model).buttonStyle(OutlinedButton()) }
                else if !isPlan, outing.isAfterTheirTime, !outing.mayGoAnyway { EarlierTomorrow(model: model).buttonStyle(OutlinedButton()) }
                if let weather = above.weather { WeatherSign(weather: weather) }
                if !isPlan, outing.mayGoAnyway { Button(say("Go anyway")) { Task { await model.goAnyway(with: outing) } }.buttonStyle(OutlinedButton()) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Something about the weather: a mark and a few words of ours. A tap opens all of it, in the service's own words. The gravest is open from the start and can't be shut, because nobody may miss that one.
struct WeatherSign: View {
    let weather: Words.Weather
    @State private var isOpen = false
    var body: some View {
        let hasMore = weather.text != weather.sign, shows = weather.isGrave || isOpen
        VStack(alignment: .leading, spacing: 4) {
            if weather.isGrave { sign(nil).font(.system(.title3, design: .rounded, weight: .heavy)) } else if hasMore {
                Button { withAnimation(.quick) { isOpen.toggle() } } label: { sign(isOpen ? "chevron.up" : "chevron.down").atLeast(44).contentShape(.rect) }
                    .buttonStyle(.plain).accessibilityHint(isOpen ? "" : say("Shows all of it")).font(.system(.footnote, design: .rounded, weight: .bold))
            } else { sign(nil).font(.system(.footnote, design: .rounded, weight: .bold)) }
            if shows || !hasMore, hasMore || weather.source != nil {
                VStack(alignment: .leading, spacing: 1) {
                    if hasMore { Whole(weather.text, .system(weather.isGrave ? .title3 : .body, design: .rounded, weight: .bold)) }
                    if let source = weather.source { Whole(source, .system(.footnote, design: .rounded, weight: .semibold)) }
                }
                .readsAsOne([hasMore ? weather.text : nil, weather.source]).transition(.fade)
            }
        }
        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }
    private func sign(_ way: String?) -> some View { Warns(words: weather.sign, way: way) }
}
/// The mark for something about the weather, with its words. `way` is a chevron, where a tap shows more.
struct Warns: View {
    let words: String
    var way: String?
    @Environment(\.font) private var font
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: "exclamationmark.triangle.fill").accessibilityHidden(true)
            // In the largest words "meteorológico" is wider than what the mark leaves of a line.
            if size.isAccessibilitySize { Whole(words, font ?? .body) } else { Text(words) }
            if let way { Image(systemName: way).imageScale(.small).accessibilityHidden(true) }
        }
    }
}

/// The limits of their own that are in the way, gone for this walk, and then the same look once more. My kind of walk stays as it is, and the button says so.
struct LiftOnce: View {
    let words: String, lift: Lift, model: StallModel
    var body: some View { Button { Task { await model.lift(lift) } } label: { TwoLines(words, say("Only for this walk")) }.accessibilityLabel(words).accessibilityHint(say("Only for this walk")) }
}
/// Nothing fits after the time they've said tomorrow. What comes later goes up by itself, and something earlier only with this tap. There's nothing here for whoever has said the first time there is, or none at all.
struct EarlierTomorrow: View {
    let model: StallModel
    var body: some View { if model.earlier != nil { Button(model.words.earlier) { Task { await model.lookEarlier() } } } }
}
/// How they go is a setting, so this one changes it, and says where.
struct ByBikeToo: View {
    let model: StallModel
    var body: some View {
        Button { model.change { $0.pay = .either }; Task { await model.lookAgain() } } label: { TwoLines(say("Look by bike too"), say("This changes My kind of walk")) }
            .accessibilityLabel(say("Look by bike too")).accessibilityHint(say("This changes My kind of walk"))
    }
}
/// As far as they go is a setting too, unless they'd only said less for this walk.
struct Farther: View {
    let minutes: Int, model: StallModel
    var body: some View {
        let words = say("Look up to \(minutes) minutes away"), means = minutes > model.stall.rules.longestWalk ? say("This changes My kind of walk") : nil
        Button { Task { await model.goFarther(to: minutes) } } label: { TwoLines(words, means) }
            .accessibilityLabel(words).accessibilityHint(means ?? "")
    }
}
private struct TwoLines: View {
    let words: String, means: String?
    init(_ words: String, _ means: String?) { self.words = words; self.means = means }
    var body: some View { VStack(spacing: 1) { Text(words); if let means { Text(means).font(.system(.footnote, design: .rounded, weight: .semibold)) } } }
}

/// Under why it says to stay in: the next good times to go, however they go, and "Go anyway", because the weather is theirs to judge.
struct GoodDays: View {
    let model: StallModel
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !model.stall.goodDays.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Whole(say("Better times to go:"), .heading).accessibilityAddTraits(.isHeader)
                    RowBox { ForEach(model.stall.goodDays) { o in
                        let detail = model.words.goodDay(o, now: model.now)
                        SmallCard(minutes: o.minutes, paint: o.paint, name: model.words.title(o).capitalizedFirst, detail: detail) { Task { await model.take(o) } }.accessibilityLabel([model.words.spoken(o), detail].aloud)
                    } }
                }
            }
            if model.stall.mayGoAnyway { Button(say("Go anyway")) { Task { await model.goAnyway() } }.buttonStyle(OutlinedButton()) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Under a plan that the weather's turned on, or a door that's shut: another time for it, what else was up, and going anyway. The first one there is gets the paint.
struct WaysOn: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        let later = model.stall.later, hasOthers = !model.stall.otherPlans(now: model.now).isEmpty, isElsewhere = later.map { $0.spot.key != model.stall.plan?.spot.key } ?? false, moves = later.map { $0.id == model.stall.plan?.id || model.stall.onlyMoves(to: $0) } ?? false, times = model.stall.laterTimes(now: model.now)
        if let later {
            // Off early, a later time can be the one they had. Where they shut early, it can be sooner.
            Button(moves ? model.words.yes(later, now: model.now) : isElsewhere ? say("Somewhere else") : say("Another time")) { Task { await model.take(later) } }.buttonStyle(PaintedButton())
            if hasOthers { others.buttonStyle(OutlinedButton()) }
        } else if hasOthers { others.buttonStyle(PaintedButton()) } else { Button(say("Find me something else")) { Task { await model.lookAgain() } }.buttonStyle(PaintedButton()) }
        if model.stall.mayGoAnyway { Button(model.words.goAnyway(model.stall, now: model.now)) { Task { await model.goAnyway() } }.buttonStyle(OutlinedButton()) }
        if !times.isEmpty { Button(say("Choose another time")) { pages.wrappedValue.append(.pickATime) }.buttonStyle(OutlinedButton()) }
    }
    private var others: some View { Button(say("See other plans")) { Task { await model.seeOthers() } } }
}

/// Every good time for the same plan on that day. The first of them is picked already, and what it comes to is under them.
struct PickATime: View {
    let model: StallModel
    @State private var picked: Outing.ID?
    @Environment(\.pages) private var pages
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let all = model.stall.laterTimes(now: model.now), one = all.first { $0.id == picked } ?? all.first { $0.id == model.stall.later?.id } ?? all.first
        Hoarding(least: 130) { SignText(lines: [say("PICK"), say("A TIME")], spoken: say("Pick a time")) } panel: {
            if let one {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(say("Leave at")).heading()
                        Choices(label: say("Leave at"), values: all.map(\.id), across: type.isAccessibilitySize ? 2 : 3, name: { id in all.first { $0.id == id }.map { model.words.time($0.leave) } ?? "" }, isChosen: { $0 == one.id }) { picked = $0 }
                    }
                    let facts = [model.words.out(one), model.words.home(one)].compactMap(\.self)
                    if type >= .xxLarge { Facts(place: one.spot.name, ring: (one.minutes, one.way, 130), facts: facts) } else {
                        HStack(spacing: 18) { MinutesRing(minutes: one.minutes, way: one.way).frame(width: 104, height: 104); Facts(place: one.spot.name, facts: facts) }
                    }
                    Button(model.words.yes(one, now: model.now)) { Task { await model.take(one); _ = pages.wrappedValue.popLast() } }.buttonStyle(PaintedButton())
                }
            }
        }
        .sensoryFeedback(.selection, trigger: picked)
    }
}

/// Under a plan with something of their own on top of it: the next time that works, the old one all the same, or none at all. The notification about it has the same three answers in the same words.
struct WaysRound: View {
    let model: StallModel
    var body: some View {
        let answers = model.words.clashed(model.stall, now: model.now)?.answers ?? []
        ForEach(answers, id: \.reply) { answer in
            let button = Button(answer.words) { Task { await does(answer.reply) } }.accessibilityLabel(answer.reply == .later ? [say("Another time"), answer.words].aloud : answer.words)
            if answer == answers.first { button.buttonStyle(PaintedButton()) } else if answer.reply == .drop { button.buttonStyle(PlainButton()) } else { button.buttonStyle(OutlinedButton()) }
        }
    }
    private func does(_ reply: Reply) async {
        switch reply {
        case .later: if let later = model.stall.later { await model.take(later) }
        case .keep: await model.goAnyway()
        // With something ordered or held it asks first, on a board of its own.
        case .drop: model.changeOfPlan()
        case .yes, .anotherTime, .notToday: break
        }
    }
}

/// Under the next walk: one tap keeps it, and nothing's kept without one. It can come up while they're reading, right where a finger may be on its way.
struct KeepNext<Rather: View>: View {
    let next: Next, model: StallModel
    /// What they can do instead.
    @ViewBuilder let rather: Rather
    var body: some View {
        Group {
            Button(model.words.yes(next.outing, now: model.now)) { Task { await model.keepNext() } }.buttonStyle(PaintedButton())
            Pair {
                if !next.others.isEmpty { Button(say("Show me others")) { model.seeAllNext() } }
                rather
            }
        }
        .modifier(JustUp())
    }
}
/// Takes no taps for the first half second, from the moment it's there.
struct JustUp: ViewModifier {
    @State private var isUp = false
    func body(content: Content) -> some View { content.disabled(!isUp).task { if (try? await Task.sleep(for: .seconds(Moment.steady))) != nil { isUp = true } } }
}

/// What to say when nobody knows what the weather does: that it looks fine, or that it should ask again.
struct HowIsIt: View {
    let model: StallModel
    var body: some View {
        Button(say("It looks fine")) { Task { await model.looksFine() } }.buttonStyle(PaintedButton())
        Button(say("Look again")) { Task { await model.lookAgain() } }.buttonStyle(PlainButton())
    }
}
