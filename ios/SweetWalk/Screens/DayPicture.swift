import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// A day to look at and to tap: their hours from top to bottom, each as long as the next. What keeps them is faded and says when. A walk of theirs has its own colors and its rays. What's free is left open, and where a walk fits in it there's an outline, which is a button.
/// The picture is only ever drawn from a `OneDay`, so it can't show anything of their calendar but when they're busy.
/// In very large letters nothing would fit in its place, so then it's a list, in the same order and with the same buttons.
struct DayPicture: View {
    /// Small lies under another choice. Large is what the calendar page is about.
    enum Size { case small, large }
    let day: OneDay, model: StallModel
    var size = Size.small
    /// What a tap on a gap does. Nil where nobody has let it see their calendar yet, because then all of it is one button.
    var start: (@MainActor (OneDay.Open) -> Void)?
    /// What a tap on a walk of theirs does, and whether it does anything. Beside a question it's only there to be seen.
    var opens: (@MainActor (DayLine) -> Void)?
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.paint) private var paint

    var body: some View {
        if type.isAccessibilitySize { DayLines(day: day, model: model, start: start, opens: opens) } else { drawn(tall: tall).frame(height: tall) }
    }
    /// As tall as it takes for the shortest gap to have room for its words, within reason: nobody wants to scroll through a morning.
    private var tall: CGFloat {
        let hours = day.hours.upperBound.timeIntervalSince(day.hours.lowerBound) / 3600, shortest = (day.open.map { $0.end.timeIntervalSince($0.leave.lowerBound) } + day.lines.filter { !$0.isTheirs }.map(\.time.duration)).min() ?? 7200
        return hours * (size == .small ? 17 : min(56, max(34, 44 / (shortest / 3600))))
    }

    private struct Thing: Identifiable {
        enum What { case line(DayLine), open(OneDay.Open) }
        let id: String, what: What, from, to: Date
        /// Where it is, and where a finger can have it.
        var at: ClosedRange<Double> = 0...0, finger: ClosedRange<Double>?
    }
    private func things(tall: CGFloat) -> [Thing] {
        var all = day.lines.map { Thing(id: $0.id, what: .line($0), from: $0.time.start, to: $0.time.end) } + day.open.map { Thing(id: "open \($0.id.timeIntervalSince1970)", what: .open($0), from: $0.leave.lowerBound, to: $0.end) }
        all.sort { ($0.from, $0.to) < ($1.from, $1.to) }
        for i in all.indices { let top = day.place(of: all[i].from) * tall; all[i].at = top...max(top + 3, day.place(of: all[i].to) * tall) }
        let taps = all.indices.filter { taps(all[$0].what) }
        for (i, finger) in zip(taps, OneDay.fingers(taps.map { all[$0].at }, within: tall)) { all[i].finger = finger }
        return all
    }
    private func taps(_ what: Thing.What) -> Bool { switch what { case .open(let gap): start != nil && gap.when != nil; case .line(let line): opens != nil && !line.isTheirs } }

    private func drawn(tall: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            hours(tall: tall)
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(things(tall: tall)) { it in
                    let place = it.finger ?? it.at
                    thing(it, place).frame(maxWidth: .infinity, alignment: .topLeading).frame(height: place.upperBound - place.lowerBound, alignment: .topLeading).offset(y: place.lowerBound)
                }
            }
            .padding(.leading, Self.beside)
            if let now = day.now.map({ day.place(of: $0) * tall }) { Now(beside: Self.beside, isOnSomething: things(tall: tall).contains { $0.at.contains(now) }).offset(y: now) }
        }
        // What's in it has a place of its own size, so it only grows so far. A finger that rests on something shows it large.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .contain).accessibilityLabel(model.words.name(of: day.day, now: model.now))
    }
    /// How much room the hours have at the side.
    private static let beside: CGFloat = 48
    @ViewBuilder private func hours(tall: CGFloat) -> some View {
        let now = day.now.map { day.place(of: $0) * tall }
        ForEach(day.marks(every: size == .large ? 1 : 3, model.calendar), id: \.self) { hour in
            let y = day.place(of: hour) * tall, isUnderNow = now.map { abs($0 - y) < 13 } ?? false
            Text(model.words.mark(hour)).font(.system(.footnote, design: .rounded, weight: .semibold)).lineLimit(1).fixedSize().frame(width: Self.beside - 6, alignment: .trailing).opacity(isUnderNow ? 0 : 1)
                .frame(height: 0).offset(y: y)
        }
        .accessibilityHidden(true)
    }
    /// One thing on the day. Whoever listens hears it as one, with when it is, and what a tap on it does.
    @ViewBuilder private func thing(_ it: Thing, _ place: ClosedRange<Double>) -> some View {
        let look = Block(what: it.what, tall: it.at.upperBound - it.at.lowerBound, model: model).offset(y: it.at.lowerBound - place.lowerBound)
        switch it.what {
        case .open(let gap):
            if it.finger != nil, let start { Button { start(gap) } label: { room(look) }.buttonStyle(Dips()).accessibilityLabel(model.words.spoken(gap)).accessibilityHint(model.words.hint(gap) ?? "").modifier(ShowsLarge(name: model.words.leave(gap))) }
            else { look.accessibilityElement().accessibilityLabel(model.words.spoken(gap)) }
        case .line(let line):
            if it.finger != nil, let opens { Button { opens(line) } label: { room(look) }.buttonStyle(Dips()).accessibilityLabel(model.told(line)).modifier(ShowsLarge(name: model.told(line))) }
            else { look.accessibilityElement().accessibilityLabel(model.told(line)) }
        }
    }
    private func room(_ look: some View) -> some View { look.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).contentShape(.rect) }

    /// How one of them looks, as tall as it lasts. It says what there's room for, and the rest is said to whoever listens.
    private struct Block: View {
        let what: Thing.What, tall: CGFloat, model: StallModel
        @Environment(\.paint) private var board
        @ScaledMetric(relativeTo: .footnote) private var line: CGFloat = 17
        private var corner: CGFloat { min(Corner.tile, tall / 2) }
        private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: corner, style: .continuous) }
        private let font = Font.system(.footnote, design: .rounded, weight: .bold)
        var body: some View {
            Group {
                switch what {
                case .line(.busy(let time)): said(model.words.hours(time)).background(board.paintColor.opacity(0.18), in: shape)
                case .line(.missed(let one)): said(model.words.title(one.words, with: one.with)).background(board.paintColor.opacity(0.08), in: shape)
                case .line(.coming(let o)): walk(o.minutes, o.paint, model.words.title(o).capitalizedFirst)
                case .line(.been(let s)): walk(s.minutes, s.purpose.paint, model.words.title(s.words, with: s.with))
                case .open(let gap): open(gap)
                }
            }
            .frame(height: tall, alignment: .topLeading)
        }
        private func said(_ words: String) -> some View {
            Text(words).font(font).lineLimit(1).padding(.horizontal, corner > 9 ? 14 : 9).opacity(tall >= line ? 1 : 0).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: tall > line * 3 ? .topLeading : .leading).padding(.top, tall > line * 3 ? 10 : 0)
        }
        private func walk(_ minutes: Int, _ paint: Paint, _ name: String) -> some View {
            HStack(spacing: 8) {
                RingShape(minutes: minutes, inner: 0.45).frame(width: min(tall, 44) - 6, height: min(tall, 44) - 6)
                Text(name).font(font).lineLimit(1).opacity(tall >= line ? 1 : 0); Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).frame(maxWidth: .infinity, maxHeight: .infinity).onCard(paint.standing(on: board), corner: corner)
        }
        private func open(_ gap: OneDay.Open) -> some View {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    if tall > line * 2.6 { Text(model.words.room(gap)).font(.system(.subheadline, design: .rounded, weight: .black)) }
                    Text(tall > line * 2.6 || gap.lift == nil ? model.words.leave(gap) : model.words.room(gap)).font(font)
                }
                .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if gap.when != nil { Image(systemName: "arrow.right").font(.system(.footnote, design: .rounded, weight: .black)) }
            }
            .opacity(tall >= line ? 1 : 0).padding(.horizontal, 14).padding(.vertical, tall > line * 5 ? 10 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: tall > line * 5 ? .top : .center)
            .overlay { shape.strokeBorder(board.paintColor, lineWidth: 2) }
        }
    }
    private struct Dips: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.6 : 1) } }
    /// Where the day is by now. The line ends at whatever is on at that time, because it ran right through the name of it.
    private struct Now: View {
        let beside: CGFloat, isOnSomething: Bool
        @Environment(\.paint) private var paint
        var body: some View {
            HStack(spacing: 4) {
                Text(say("Now")).font(.system(.footnote, design: .rounded, weight: .black)).lineLimit(1).fixedSize().frame(width: beside - 10, alignment: .trailing)
                Circle().frame(width: 9, height: 9).padding(.trailing, -4)
                Capsule().frame(height: 2).opacity(isOnSomething ? 0 : 1)
            }
            .foregroundStyle(paint.paintColor).frame(height: 0).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// The same day as a list, in the order it comes, for letters that are too large to have a place on it.
private struct DayLines: View {
    let day: OneDay, model: StallModel
    let start: (@MainActor (OneDay.Open) -> Void)?, opens: (@MainActor (DayLine) -> Void)?
    private enum One: Identifiable { case line(DayLine), open(OneDay.Open)
        var from: Date { switch self { case .line(let line): line.time.start; case .open(let gap): gap.leave.lowerBound } }
        var id: String { switch self { case .line(let line): line.id; case .open(let gap): "open \(gap.id.timeIntervalSince1970)" } }
    }
    var body: some View {
        let all = (day.lines.map(One.line) + day.open.map(One.open)).sorted { $0.from < $1.from }
        VStack(alignment: .leading, spacing: 10) {
            if all.isEmpty { Text(say("Nothing on this day.")).sentence() }
            ForEach(all) { one in
                switch one {
                case .line(.coming(let o)) where opens != nil: Planned(outing: o, model: model, day: day.day)
                case .line(let line):
                    if !line.isTheirs, let opens { Button(model.told(line)) { opens(line) }.buttonStyle(OutlinedButton()) } else { Busy(when: model.told(line)) }
                case .open(let gap):
                    if gap.when != nil, let start { Button(model.words.spoken(gap)) { start(gap) }.buttonStyle(OutlinedButton()).accessibilityHint(model.words.hint(gap) ?? "") } else { Text(model.words.spoken(gap)).aside() }
                }
            }
        }
    }
}
/// Something that's on, faded, so it can't be taken for something to tap. Of whatever is theirs there's a time, and nobody here knows more.
private struct Busy: View {
    let when: String
    @Environment(\.paint) private var paint
    var body: some View {
        Text(when).aside().padding(.horizontal, 20).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
            .background(paint.paintColor.opacity(0.14), in: .rect(cornerRadius: Corner.tile, style: .continuous))
    }
}

/// Their day where there's a choice to make beside it: today, and tomorrow is a tap or a swipe away. A tap on a gap is the choice.
/// While nobody has asked them yet, it has their hours and their own walks, all of it is one button, and that's when iOS asks. After a no it stays as it is, and nothing here asks again.
struct TheirDay: View {
    let model: StallModel
    /// When what's on the board is for, so its day is the one that's up.
    var first: Date?
    let start: @MainActor (OneDay.Open) -> Void
    /// Which of the two is up. Nil until they've said, and then it's today, unless there's no room left in that.
    @State private var isTomorrow: Bool?
    @Environment(\.calm) private var calm

    var body: some View {
        if let lets = model.lets {
            let now = model.now, days = [now, model.calendar.date(byAdding: .day, value: 1, to: now) ?? now].map { model.look(of: $0) }, isNext = isTomorrow ?? first.map { model.calendar.isDate($0, inSameDayAs: days[1].day) } ?? (days[0].open.isEmpty && !days[1].open.isEmpty), day = days[isNext ? 1 : 0]
            VStack(alignment: .leading, spacing: 16) {
                Choices(label: say("Your day"), values: [false, true], name: { $0 ? say("Tomorrow") : say("Today") }, isChosen: { $0 == isNext }) { turn($0) }
                if lets.calendar == .unasked {
                    // What's drawn on it is out of VoiceOver's way, and the button itself has the words. As a new element made round it, it had them too, and then nothing happened when it was pressed.
                    Button { Task { await model.letItSee() } } label: { DayPicture(day: day, model: model).contentShape(.rect).accessibilityHidden(true) }.buttonStyle(.plain)
                        .accessibilityLabel(model.words.spoken(day, now: now)).accessibilityHint(model.words.sees(lets).text)
                } else { DayPicture(day: day, model: model, start: start) }
            }
            .id(isNext).transition(.handover)
            .modifier(TurnsDays(turn: turn))
            // What's free can come in, or change, while they're looking. A finger on its way to the old gap doesn't get the new one.
            .steady(model.taken).steady(lets)
        }
    }
    private func turn(_ next: Bool) { withAnimation(calm ? nil : .quick) { isTomorrow = next } }
}

/// The small line under their day: what a tap on it is for, or how much of it the app sees. After a no it leads to where that can be changed, on the pages that are about their day.
struct WhatItSees: View {
    let model: StallModel
    var leadsOn = false
    var body: some View { if let sees = model.sees { if sees.button == nil { Whole(sees.text, .small) } else if leadsOn { ToSettings(words: sees.text, .small) } } }
}
/// Where in Settings something can be changed: this app's own page, or the switch for its notifications, which is one page further in.
enum InSettings: CaseIterable {
    case ours, notifications
    @MainActor var url: URL { URL(string: self == .ours ? UIApplication.openSettingsURLString : UIApplication.openNotificationSettingsURLString)! }
}
/// After a no: one quiet line about what that leaves out, right where it would have helped, and a tap on it leads to where they can change it. Nothing asks them again.
struct ToSettings: View {
    let words: String, size: Font, place: InSettings
    @Environment(\.openURL) private var openURL
    init(words: String, _ size: Font, _ place: InSettings = .ours) { self.words = words; self.size = size; self.place = place }
    var body: some View { Button { openURL(place.url) } label: { Whole(words, size).underline().atLeast(44).contentShape(.rect) }.buttonStyle(.plain).accessibilityHint(say("Open Settings")) }
}

/// A finger that goes sideways on a day turns to the next one, or back to the one before. For whoever listens it's the same with three fingers.
struct TurnsDays: ViewModifier {
    let turn: @MainActor (Bool) -> Void
    /// Where the finger took hold, and how far it has gone since.
    @State private var from: CGFloat?
    @State private var way: CGFloat = 0
    func body(content: Content) -> some View {
        content.contentShape(.rect)
            .gesture(Sideways { x in let start = from ?? x; from = start; way = x - start } ends: { let gone = way; from = nil; way = 0; if abs(gone) > 36 { turn(gone < 0) } })
            .accessibilityScrollAction { edge in switch edge { case .leading: turn(false); case .trailing: turn(true); default: break } }
    }
}

extension StallModel {
    /// Something on a day in one breath: what and where for a walk of theirs, and only when for anything else.
    func told(_ line: DayLine) -> String {
        switch line {
        case .coming(let o): [words.spoken(o), words.card(o, now: now)].aloud
        case .been(let s): [SweetWalkCore.say("\(words.title(s.words, with: s.with)) at \(s.place)"), words.hours(line.time)].aloud
        case .missed(let one): [words.title(one.words, with: one.with), words.missed(one)].aloud
        case .busy(let time): words.busy(time)
        }
    }
}
