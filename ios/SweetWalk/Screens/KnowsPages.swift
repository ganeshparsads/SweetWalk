import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// What it was told and what it makes of that, who picks and what they get, what went out, and how to start over.
struct KnowsPage: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    @State private var erasing = false

    var body: some View {
        LongBoard(spacing: 14) {
            // With a coach our server knows some of it too.
            if model.stall.isCoached { PageTitle(say("WHAT"), say("IT KNOWS")) } else { PageTitle(say("ONLY ON"), model.isPad ? say("THIS IPAD") : say("THIS PHONE")) }
            RowBox { RowButton(say("Your list"), model.words.list(model.stall)) { pages.wrappedValue.append(.joys) } }
            if let around = model.stall.around {
                Part(title: say("Where you said you are"), text: say("\(around.name). It only goes by that when your \(model.words.device) can't say where it is.")) { Button(say("Forget it")) { withAnimation(.quick) { model.forgetWhere() } }.buttonStyle(OutlinedButton()) }
            }
            if model.stall.isHeldBack { asGuest } else { hunches }
            if model.hasRunner, !model.stall.isHeldBack {
                Part(title: say("Who picks your walks"), text: say("DeepSeek, a large model at Adaption, works out what you typed and puts your choices in order. This \(model.words.device) still checks that each one is near, open and dry.")) { LetItPick(model: model) }
            }
            CoachData(model: model)
            Part(title: say("What went out"), text: model.hasRunner ? say("Map searches, forecasts and what your helper was told, each written down before it went.") : say("Map searches and forecasts, each written down before it went.")) {
                Button(say("See what went out")) { pages.wrappedValue.append(.receipt) }.buttonStyle(OutlinedButton())
            }
            if model.hasPolicy { RowBox { RowButton(say("Our privacy policy"), say("Who hears what, how long it stays and how to get rid of it")) { model.readPolicy() } } }
            answers
            Open(title: say("Start over"), text: (model.friends == nil ? say("Erases your walks, your streak, your places, your Want to go list, your labels, every hunch and the record of what was sent. Your list, goals, kind of walk, name and photo stay.")
                : say("Erases your walks, your streak, your places, your Want to go list, your labels, every hunch and the record of what was sent. It also lets go of your friends, on all your devices, and empties what they have from you. Your list, goals, kind of walk, name and photo stay.")) + (model.stall.signedIn == nil ? "" : " " + say("You stay signed in, and what your helper has spent this week still counts."))) {
                if let stays = model.words.leftInHealth(model.stall) { Whole(stays, .aside) }
                if erasing {
                    AreYouSure(yes: say("Erase it all"), no: say("Keep it")) { yes in withAnimation(.quick) { if yes { model.forgetEverything() }; erasing = false } }
                } else { Button(say("Erase everything it learned")) { erasing = true }.buttonStyle(RedButton()) }
            }
        }
        .environment(\.paint, .page)
    }

    /// What it learned before somebody was a guest is still here to rub out, and nothing goes by it. Who picks is up to whoever has signed in.
    @ViewBuilder private var asGuest: some View {
        Part(title: say("Who picks your walks"), text: model.words.asGuest + " " + model.words.signingInAdds(friends: model.circle != nil)) { Button(say("Sign in")) { pages.wrappedValue.append(.signIn(.you)) }.buttonStyle(OutlinedButton()) }
        if !model.opinions.isEmpty { hunches }
    }
    private var hunches: some View {
        Part(title: say("Hunches"), text: model.stall.isHeldBack ? say("It learned these from your yeses and your nos. As a guest, nothing goes by them. Rub out anything that's wrong.") : model.opinions.isEmpty ? say("Your yes and no fill these in.") : say("It learned these from your yeses and your nos. Rub out anything that's wrong.")) {
            VStack(spacing: 0) { ForEach(model.opinions) { opinion in
                HStack(spacing: 12) {
                    Text(opinion.words).font(.system(.body, design: .rounded, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button { withAnimation(.quick) { model.forget(opinion) } } label: { Image(systemName: "eraser.fill").font(.title3).frame(width: 48, height: 48).contentShape(.rect) }
                        .buttonStyle(.plain).accessibilityLabel(say("Rub out: \(opinion.words)"))
                }
                .padding(.vertical, 2)
            } }
            if model.opinions.isEmpty { VStack(alignment: .leading, spacing: 12) { Gap(words: say("You go for"), room: 118); Gap(words: say("You like going"), room: 142); Gap(words: say("You skip"), room: 104) }.accessibilityHidden(true) }
        }
    }
    /// The start of a sentence, and room for the rest of it.
    private struct Gap: View {
        let words: String, room: CGFloat
        @Environment(\.paint) private var paint
        var body: some View {
            HStack(spacing: 10) {
                Text(words).font(.system(.body, design: .rounded, weight: .semibold))
                Capsule().fill(paint.paintColor.opacity(0.24)).frame(maxWidth: room).frame(height: 28)
            }
        }
    }

    private var answers: some View {
        Part(title: say("One question a week"), text: say("We'd like to know if this works for people, without knowing anything about you. So about once a week, eight times at most, this \(model.words.device) can answer one yes or no question. It flips two coins first, and two heads mean it lies. One answer says little about you. A thousand of them add up.")) {
            if let next = model.nextAnswer {
                Text(say("The next message would be exactly this:")).aside().bold()
                Slip(text: next.json)
            }
            if model.canAnswer {
                Toggle(isOn: Binding { model.stall.sharesAnswers } set: { model.shareAnswers($0) }) { Text(say("Answer them")) }.toggleStyle(PaintedSwitch())
            } else { Text(say("This copy of Sweet Walk has nowhere to send answers, so it sends none.")).aside().bold() }
        }
    }
}

/// Whether the large model picks. It's the only switch for that, and what it gets is one tap from it.
struct LetItPick: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        Toggle(isOn: Binding { model.stall.getsHelp == true } set: { model.getHelp($0) }) { Text(say("Let DeepSeek pick")) }.toggleStyle(PaintedSwitch())
        if model.choseAlone { Text(say("No answer came today, so this \(model.words.device) chose by itself.")).aside().bold() }
        Button(say("What it gets")) { pages.wrappedValue.append(.gets) }.buttonStyle(OutlinedButton())
    }
}

// MARK: - What left this phone

struct ReceiptPage: View {
    let model: StallModel
    /// What went out in practice. That's on a list of its own, which is never saved.
    var sent: [ReceiptLine]? = nil

    var body: some View {
        let lines = sent ?? model.stall.receipt
        LongBoard(spacing: 18) {
            PageTitle(say("WHAT"), say("WENT OUT"), spoken: say("What went out"))
            if !lines.isEmpty { Text(sent == nil ? say("Everything that left this \(model.words.device), written down before it went.") : say("Everything that left this \(model.words.device) in practice, written down before it went.")).sentence() }
            if model.hasRunner { Text(model.words.practiceIsntKept).aside() }
            if lines.isEmpty { nobodyYet } else {
                Part {
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(lines.suffix(60).reversed()) { line in
                            let when = model.words.moment(line.at), what = (line.times.map { say("\($0) times:") + " " } ?? "") + line.sent
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .firstTextBaseline) { Text(line.to).fontWeight(.black); Spacer(); Text(when) }
                                Text(what).fixedSize(horizontal: false, vertical: true)
                            }
                            .readsAsOne([line.to, when, what])
                        }
                    }
                    .font(.system(.callout, design: .rounded, weight: .medium))
                }
            }
            if sent == nil, model.stall.signedIn != nil { Text(model.words.knownBy(model.stall.comesThrough ?? .apple)).aside() }
            // Our own helper may be the one that was asked, so this can't say that nothing came to us. What's true for everybody is that nothing in it says who asked. Friends know the name somebody gave them, and they alone can open that letter.
            // Whoever has had a place phoned has told two of us a first name, and whoever has had a code sent two of us their address.
            if sent == nil, lines.contains(where: { $0.to == Outside.caller }) { Text(say("Our server and Retell AI got a first name, for the call.") + " " + (lines.contains { $0.to == Outside.poster } ? say("Our server and Cloudflare got your email address, for the code. Nobody else was told who you are.") : say("Nobody else was told who you are."))).font(.system(.body, design: .rounded, weight: .bold)).fixedSize(horizontal: false, vertical: true) } else if sent == nil, lines.contains(where: { $0.to == Outside.poster }) { Text(say("Our server and Cloudflare got your email address, for the code. Nobody else was told who you are.")).font(.system(.body, design: .rounded, weight: .bold)).fixedSize(horizontal: false, vertical: true) } else {
            Text(sent == nil && model.stall.answered.isEmpty && model.friends?.friends?.me != nil ? say("Nobody but your friends was told who you are.") : sent != nil || model.stall.answered.isEmpty ? say("Nobody was told who you are.") : say("To the people who made this: \(model.stall.answered.count) answers.")).font(.system(.body, design: .rounded, weight: .bold)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .environment(\.paint, .page).task { await model.friends?.knows() }
    }
    /// Who's going to be asked once they go somewhere, what for, and that nobody has been.
    private var nobodyYet: some View {
        Part {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(model.words.whoGetsAsked(hasHelper: model.hasRunner), id: \.name) { who in
                    VStack(alignment: .leading, spacing: 2) {
                        Beside { Text(who.name).fontWeight(.black).frame(maxWidth: .infinity, alignment: .leading); Text(say("Nothing sent")) }
                        Text(who.does).fixedSize(horizontal: false, vertical: true)
                    }
                    .readsAsOne([who.name, who.does, say("Nothing sent")])
                }
            }
            .font(.system(.callout, design: .rounded, weight: .medium))
        }
    }
}
