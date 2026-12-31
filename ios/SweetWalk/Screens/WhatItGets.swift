import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// Who may help, what they get and what they never get. It stands right above every button that's a yes to it, and a button beside it opens the rest.
struct WhoPicks: View {
    var body: some View { Text(say("DeepSeek, an AI that Adaption runs, can help choose your walks. It gets what you pick and type, the kinds of places you've been to lately, and roughly how far each option is. We never add your name, address or location.")).sentence() }
}

/// The same question from its tile in the settings, at any time. What's so now is filled in, and either answer leads back.
struct BetterPicksPage: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        let isOn = model.stall.getsHelp == true
        Hoarding(least: 170) { SignText(say("BETTER"), say("PICKS?")) } panel: {
            VStack(alignment: .leading, spacing: 20) {
                WhoPicks()
                VStack(spacing: 12) {
                    Button(say("Yes, help me choose")) { pick(true) }.buttonStyle(PaintedButton(quiet: !isOn)).accessibilityAddTraits(isOn ? .isSelected : [])
                    Button(say("No, my \(model.words.device) can choose")) { pick(false) }.buttonStyle(PaintedButton(quiet: isOn)).accessibilityAddTraits(isOn ? [] : .isSelected)
                    Button(say("Show me the note")) { pages.wrappedValue.append(.gets) }.buttonStyle(PlainButton())
                }
            }
        }
        .environment(\.paint, .page)
    }
    private func pick(_ yes: Bool) { model.getHelp(yes); _ = pages.wrappedValue.popLast() }
}

/// The same on the start board, once, for whoever was past setup before there was anybody to pick. The yes is right under it, and the no is on "What it gets". Going on without an answer is fine too: it isn't brought up again, and nothing is sent.
struct AskedOnce: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        if model.asksOnce {
            Placard(paint: .box, foot: 10, spacing: 14) {
                WhoPicks()
                VStack(spacing: 4) {
                    Button(say("Let DeepSeek pick")) { withAnimation(.quick) { model.getHelp(true) } }.buttonStyle(PaintedButton())
                    Button(say("What it gets")) { pages.wrappedValue.append(.gets) }.buttonStyle(PlainButton())
                }
            }
        }
    }
}

/// Everything the large model gets, from what they've said so far, and the next message word for word. The note is the one that would really go: `Stall.nextNote` makes both.
/// Setup opens it from the board that asks, which has the yes and the no. The start board has only the yes, so opened from there this page has the no. After that it's opened from Better picks in the settings, and from the switch under My data.
struct WhatItGets: View {
    let model: StallModel
    /// From when the page opened, so the no stays under the finger that has just tapped it.
    @State private var isAsked: Bool
    @Environment(\.pages) private var pages
    init(model: StallModel) { self.model = model; _isAsked = State(initialValue: model.asksFirst && !model.stall.isNew) }
    var body: some View {
        LongBoard(spacing: 16) {
            PageTitle(say("WHAT"), say("IT GETS"), spoken: say("What it gets"))
            Text(say("DeepSeek is a large model at Adaption. This is all it would get:")).sentence()
            // In words first, and then the way a machine writes it.
            TellingRows(telling: model.telling(for: .minutes(model.stall.rules.longestWalk, .soon)))
            Text(say("Names your \(model.words.device) knows, numbers and addresses are cut from what you typed. What a place is called never goes.")).font(.system(.body, design: .rounded, weight: .bold)).fixedSize(horizontal: false, vertical: true)
            if let next = model.nextNote {
                Part {
                    Text(model.stall.getsHelp == true ? say("The next message would be exactly this:") : say("Nothing is asked now. With this on, the next message would be exactly this:")).aside().bold()
                    // Word for word, so it's in English whatever language the phone speaks.
                    Slip(text: next.lines.joined(separator: Words.newLine))
                }
            } else if !isAsked { Text(say("The next message shows up here, word for word, once there's something to choose from.")).aside() }
            if isAsked { Text(say("You can change your mind any time, in the settings under My data.")).aside() }
        }
        // In sight while the rest scrolls, however long that is.
        .footed(when: isAsked) { noThanks }
        .environment(\.paint, .page)
    }
    private var noThanks: some View { Button(say("No, plan on this \(model.words.device)")) { model.getHelp(false); _ = pages.wrappedValue.popLast() }.buttonStyle(PaintedButton(quiet: true)) }
}

/// Everything that's in a message, in plain words.
struct TellingRows: View {
    let telling: Telling
    var body: some View {
        Part {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(telling.rows) { row in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(row.title).font(.system(.body, design: .rounded, weight: .black))
                        Text(row.line).font(.system(.callout, design: .rounded, weight: .medium))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .readsAsOne([row.title, row.line])
                }
            }
        }
    }
}

/// A message, letter for letter as it would go.
struct Slip: View {
    let text: String
    var body: some View {
        Lines(text).font(.system(.footnote, design: .monospaced, weight: .medium)).frame(maxWidth: .infinity, alignment: .leading)
    }
}
