import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// Having a place phoned: the row on the plan and on the walk, the one board before every call, and then how it's going and how it went. Alex has drawn the first two (DESIGN.md).

/// The way to a call, in words. While there's one it says how that's going, and it leads there.
struct CallRow: View {
    let call: CallModel, model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        let says = model.words.callRow(call.place, call.phoning)
        RowBox { RowButton(says.name, says.detail, leads: call.phoning?.stage.isOn == true ? "phone.connection.fill" : "phone.fill") { pages.wrappedValue.append(.call) }.accessibilityLabel(model.words.callButton(call.place, call.phoning)) }
    }
}

/// All there is about one call, on one board at a time.
struct CallThem: View {
    let model: StallModel, call: CallModel
    var body: some View {
        ZStack { if let it = call.phoning { TheCall(it: it, model: model, call: call).transition(.fade) } else { BeforeTheCall(model: model, call: call).transition(.fade) } }
            .animation(.quick, value: call.phoning == nil)
    }
}

/// Who, at which number, what, by when, for whom, and for how much at most. The solid button is the yes to exactly that.
private struct BeforeTheCall: View {
    let model: StallModel, call: CallModel
    /// Nil until they've typed something else than what they go by.
    @State private var typed: String?
    @State private var picked: Int?
    /// The name is being changed.
    @State private var isTyping = false
    /// How tall what's to be read is, and how much there is for all of it.
    @State private var tall: CGFloat = 520
    @State private var room: CGFloat = .infinity
    @Environment(\.pages) private var pages
    @Environment(\.paint) private var paint
    @Environment(\.dynamicTypeSize) private var type
    private let least: CGFloat = 96

    var body: some View {
        // Time goes by while it's up, and when they'd be there goes along with it.
        TimelineView(.periodic(from: .now, by: 5)) { _ in
            if let it = call.offer {
                let room = Call.most(for: it.deal.cents, left: it.week.left), most = room.map { $0.within(picked) }
                let says = model.words.callThem(it.deal, at: call.place, number: it.number.number, arrive: it.arrive, week: it.week, most: most)
                let shown = most.flatMap { most in Call.first(typed ?? call.name).flatMap { Call(trip: it.deal.trip, shop: it.deal.shop, number: it.number.number, items: it.deal.items, most: most, starts: it.arrive, name: $0, now: model.now, told: it.week.told(with: most)) } }
                Hoarding(least: least) { SignText(lines: says.lines, spoken: says.spoken) } panel: {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 14) {
                            Ticket(paint: paint.turned) { top(says, room, most) } stub: { stub(says) }
                            Text(says.calls).aside()
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }
                        if !hasFoot { answers(says, shown) }
                    }
                }
                .footed(when: hasFoot) { answers(says, shown) }
            } else { gone }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
    }
    /// Where all of it doesn't fit, both answers stay in sight at the foot.
    private var hasFoot: Bool { type.isAccessibilitySize || 66 + least + 24 + tall + 14 + 62 + 10 + 48 + 10 > room }

    private func top(_ says: Words.CallThem, _ room: Call.Most?, _ most: Int?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) { Whole(says.place, .heading).accessibilityAddTraits(.isHeader); Text(says.number).aside() }
            ForEach(says.things, id: \.self) { row in
                Sharing(gap: 14) { Whole(row.name, .sentence); Text(row.text).font(.system(.title3, design: .rounded, weight: .black)).fixedSize() }.readsAsOne([row.name, row.text, row.more])
            }
            if let when = says.when { Whole(when, .sentence) }
            // Where their week has no room for it there's nothing to fill in either.
            if let room, let most {
                ThinLine()
                forWhom
                if let all = room.all { Slide(say("At most"), Scale(all, step: 100), at: most, over: say("At most"), shown: { model.words.price($0) }, typed: room.dollars(in:)) { picked = $0 } }
                else { Sharing(gap: 14) { Whole(say("At most"), .sentence); Text(model.words.price(most)).font(.system(.title3, design: .rounded, weight: .black)).fixedSize() }.readsAsOne([say("At most"), model.words.price(most)]) }
            }
        }
    }
    /// The name they go by is there already, and a pencil changes it. Whoever has none yet gets the field.
    @ViewBuilder private var forWhom: some View {
        if !isTyping, let name = Call.first(typed ?? call.name) {
            Button { isTyping = true } label: {
                Sharing(gap: 14) { Whole(say("Order name"), .sentence); HStack(alignment: .firstTextBaseline, spacing: 6) { Text(name).font(.system(.title3, design: .rounded, weight: .black)); Image(systemName: "pencil").font(.system(.callout, design: .rounded, weight: .black)) }.fixedSize() }
                    .atLeast(44).contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityLabel([say("Order name"), name].aloud).accessibilityHint(say("Change the order name"))
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Whole(say("Your first name"), .said).accessibilityHidden(true)
                PillField(label: say("Your first name"), example: say("The name for the order"), text: Binding { typed ?? call.name ?? "" } set: { typed = $0; isTyping = true }, isName: true, opens: isTyping) { isTyping = false }
            }
        }
    }
    private func stub(_ says: Words.CallThem) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Whole(says.pays, .system(.callout, design: .rounded, weight: .black))
            ForEach(says.notes, id: \.self) { Text($0).aside() }
        }
    }
    /// The button hands back what the board was drawn from, so what's signed is what stood there. It takes no taps at first, where the row was a moment ago.
    private func answers(_ says: Words.CallThem, _ shown: Call?) -> some View {
        VStack(spacing: 10) {
            if call.isUnsigned { Whole(model.words.unsignedCall, .said) }
            if let button = says.button { Button(button) { if let shown { call.call(shown) } }.buttonStyle(PaintedButton()).disabled(shown == nil).accessibilityHint(shown == nil ? say("It needs a first name.") : "").modifier(JustUp()) }
            Button(say("Not now")) { leave() }.buttonStyle(PlainButton())
        }
    }
    private func leave() { pages.wrappedValue.removeAll { $0 == .call } }
    /// They've closed, or there's nothing left to order.
    private var gone: some View { Plainly(trouble: model.words.noCall) { Button(say("Back to the plan")) { leave() }.buttonStyle(PaintedButton()) } }
}

/// How it's going, with "Hang up", and then how it went and what was said.
private struct TheCall: View {
    let it: Phoning, model: StallModel, call: CallModel
    @Environment(\.pages) private var pages
    @Environment(\.paint) private var paint
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let said = model.words.phoning(it, at: call.place)
        Hoarding(least: 160) { SignText(lines: said.lines, spoken: said.spoken) } panel: {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) { Text(said.text).sentence(); if let note = said.note { Text(note).aside() } }
                if !it.words.isEmpty { words }
                if !hasFoot { ways }
            }
        }
        .footed(when: hasFoot) { ways }
        .animation(.quick, value: it.stage)
        // Whoever listens hears that somebody picked up, and how it went, without looking for it.
        .onChange(of: said.spoken) { AccessibilityNotification.Announcement([said.spoken, said.text, said.note].aloud).post() }
    }
    /// What was said can be long, and then the way on stays in sight.
    private var hasFoot: Bool { !it.words.isEmpty || type.isAccessibilitySize }
    /// Somebody else's words, so they're in quotes and under who said them. Nothing in them does anything.
    private var words: some View {
        Placard(paint: paint.turned, spacing: 12) {
            Whole(say("What was said"), .heading).accessibilityAddTraits(.isHeader)
            ForEach(Array(it.words.enumerated()), id: \.offset) { _, line in
                let who = model.words.who(line, at: call.place), quote = model.words.quote(line.said) ?? ""
                VStack(alignment: .leading, spacing: 0) { Whole(who, .system(.callout, design: .rounded, weight: .black)); Text(verbatim: quote).aside() }.readsAsOne([who, quote])
            }
        }
    }
    private var ways: some View {
        VStack(spacing: 10) {
            switch it.stage {
            case .calling, .talking:
                Button(say("Hang up")) { call.hangUp() }.buttonStyle(PaintedButton()).disabled(it.isHungUp).modifier(JustUp())
                Button(say("Back to the plan")) { leave() }.buttonStyle(PlainButton())
            case .unsure, .off:
                if let page = call.byHand { Button { call.phoneThem() } label: { Outward(words: model.words.button(page)) }.buttonStyle(PaintedButton()); back.buttonStyle(OutlinedButton()) }
                else { Whole(it.number.number.text, .sentence); back.buttonStyle(PaintedButton()) }
            case .ordered:
                back.buttonStyle(PaintedButton())
                if let page = call.byHand { Button { call.phoneThem() } label: { Outward(words: model.words.button(page)) }.buttonStyle(PlainButton()) } else { Whole(it.number.number.text, .sentence) }
            case .ended, .refused, .nobody, .failed, .no: back.buttonStyle(PaintedButton())
            }
        }
        .steady(it.stage)
    }
    private var back: some View { Button(say("Back to the plan")) { leave() } }
    private func leave() { pages.wrappedValue.removeAll { $0 == .call }; Task { await call.putBack() } }
}
