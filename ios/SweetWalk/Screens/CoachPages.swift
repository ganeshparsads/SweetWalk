import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// "Want a coach for your walks?", on the start board from the second day. It's there while nothing else is over the two cards, until it's answered or for a week.
struct CoachIntro: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        if model.offersCoach {
            HStack(spacing: 0) {
                Button { pages.wrappedValue.append(.coach) } label: { CoachLine(words: say("Want a coach for your walks?")).frame(maxWidth: .infinity, alignment: .leading).atLeast(52).contentShape(.rect) }.buttonStyle(.plain)
                Button { withAnimation(.quick) { model.passCoach() } } label: { Image(systemName: "xmark").font(.system(.body, weight: .black)).frame(width: 52, height: 52).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(say("No thanks"))
            }
        }
    }
}
/// "You have a suggestion from coach!", over the week. A tap puts that one up.
struct CoachTells: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        if model.hasWordFromCoach {
            Button { Task { pages.wrappedValue = []; await model.hearCoach() } } label: {
                HStack(spacing: 10) { CoachLine(words: say("You have a suggestion from coach!")); Image(systemName: "chevron.right").font(.system(.body, weight: .black)).accessibilityHidden(true) }
                    .padding(.horizontal, 18).atLeast(52).onCard(.box, corner: 26).contentShape(.rect(cornerRadius: 26, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
}
/// The shoe and what it says, the same on both.
private struct CoachLine: View {
    let words: String
    var body: some View { HStack(spacing: 10) { Shoe(32); Whole(words, .system(.callout, design: .rounded, weight: .black)) } }
}

/// Who the coach is and what it hears, with the yes right under that. The line on the start board leads here, and so does the switch in the settings on its way to on.
struct MeetCoach: View {
    let model: StallModel
    static let paint = Paint.page
    @Environment(\.pages) private var pages
    var body: some View {
        Hoarding(least: 230) {
            VStack(alignment: .leading, spacing: 14) { Shoe(132); SignText(say("MEET YOUR"), say("COACH"), spoken: say("Meet your coach")) }
        } panel: {
            VStack(alignment: .leading, spacing: 16) {
                Text(say("It learns what gets you out, and takes you a little further over time.")).sentence()
                VStack(alignment: .leading, spacing: 2) {
                    Text(CoachData.knows).aside()
                    if model.hasPolicy { Button(say("Everything it keeps")) { model.readPolicy() }.buttonStyle(PlainButton(wide: false)) }
                }
                VStack(spacing: 4) {
                    Button(say("Turn on coach")) { model.getCoached(true); leave() }.buttonStyle(PaintedButton())
                    Button(say("Not now")) { model.passCoach(); leave() }.buttonStyle(PlainButton())
                }
            }
        }
        .environment(\.paint, Self.paint)
    }
    private func leave() { _ = pages.wrappedValue.popLast() }
}

/// Its switch, under what steers the suggestions. On its way to on it leads to the page that says what our server would hear. Off is off at once.
struct CoachSwitch: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        RowBox {
            Toggle(isOn: Binding { model.stall.isCoached } set: { if $0 { pages.wrappedValue.append(.coach) } else { model.getCoached(false) } }) {
                HStack(spacing: 14) {
                    Shoe(44)
                    VStack(alignment: .leading, spacing: 1) { Text(say("Coach")).font(.system(.title3, design: .rounded, weight: .black)); Text(say("Takes you a little further over time")).font(.system(.callout, design: .rounded, weight: .medium)) }
                }
            }
            .toggleStyle(PaintedSwitch())
        }
    }
}

/// What the coach knows, among everything else that's known: one line, and the rest on a page of its own. Only while it's on.
struct CoachData: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    static var knows: String { say("When you take or skip a walk, our server stores the day, time and length, and the kind of place but not its name. DeepSeek, an AI at Adaption, uses that to pick what's next. Turning coach off deletes this data.") }
    var body: some View {
        if model.stall.isCoached {
            Part {
                HStack(spacing: 14) { Shoe(44); RowButton(say("Coach's data"), say("When you walk, how long and what kind of place")) { pages.wrappedValue.append(.coachKeeps) } }
            }
        }
    }
}
/// The rest of it, behind the arrow.
struct CoachKeeps: View {
    let model: StallModel
    static let paint = Paint.page
    var body: some View {
        LongBoard {
            Shoe(120)
            PageTitle(say("COACH'S"), say("DATA"), spoken: say("Coach's data"))
            Text(CoachData.knows).sentence()
            if model.hasPolicy { Button(say("Everything it keeps")) { model.readPolicy() }.buttonStyle(OutlinedButton()) }
        }
        .environment(\.paint, Self.paint)
    }
}

/// How far their days out have got, and how many of them were with the coach. It's about a walk that came from the coach, so on any other there's none.
struct WithCoach: View {
    let slice: Stall.Slice, model: StallModel
    var body: some View {
        if slice.isCoached == true, let week = model.stall.withCoach(now: model.now, calendar: model.calendar) {
            HStack(spacing: 14) {
                Shoe(38)
                VStack(alignment: .leading, spacing: 4) {
                    WideSign(lines: [Goal.outFiveDays.sign.joined(separator: " ")], upTo: 26)
                    Whole(model.words.withCoach(week), .system(.callout, design: .rounded, weight: .bold))
                }
            }
            .readsAsOne([Goal.outFiveDays.name, model.words.withCoach(week)])
        }
    }
}
