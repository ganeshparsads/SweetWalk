import SweetWalkCore
import SweetWalkDesign
import PhotosUI
import SwiftUI

// MARK: - You

/// What's yours: who you are here, your week with your streak in it, your goals, labels, places and what you want to go to, and last your account and your passes. Whatever can be set is a part of its own, see `SettingsPage`.
struct YouPage: View {
    let model: StallModel
    /// The week lights up the first time in a day. See `Cheer`.
    @State private var plays = false
    @Environment(\.pages) private var pages
    @Environment(\.calm) private var calm
    @Environment(\.at) private var at
    @Environment(\.accessibilityVoiceOverEnabled) private var isHeard

    var body: some View {
        let streak = model.streak, stall = model.stall, words = model.words
        LongBoard(spacing: 18, hasTopRow: true) {
            TopRow { if stall.isHeldBack { HStack(spacing: 12) { Face(photo: nil).frame(width: 44, height: 44); Text(say("Guest")).heading() } } else { whoTheyAre } }
            CoachTells(model: model)
            switch model.asksAfterAWalk { case .health: AsksAboutHealth(model: model); case .plus: AsksToPlan(model: model); default: EmptyView() }
            if plays { Plays { plays = false } content: { theirWeek(streak, $0) } } else { theirWeek(streak, 1) }
            if stall.isHeldBack { GuestRow(model: model) }
            goals
            RowBox {
                LabelsGlance(model: model)
                RowButton(say("My places"), words.placesSoFar(model.places.count)) { open(.places) }
                RowButton(say("Want to go"), words.wantToGo(stall, near: model.whereIAm)) { open(.wishes) }
            }
            WalkedCard(model: model)
            swaps
            let sells = model.shop != nil && stall.maySeePlus, hasAccount = model.account != nil && !stall.isGuest
            // The passes are nobody's worry before there's anything to keep going.
            if sells || hasAccount || streak.count > 0 {
                RowBox {
                    if sells { MyPlan(model: model) }
                    if hasAccount { RowButton(say("My account"), words.account(stall, now: model.now)) { open(.account) } }
                    if streak.count > 0 { passes(streak) }
                }
            }
        }
        .environment(\.paint, .page)
        // A tap anywhere is enough of that, and still does what it was for.
        .simultaneousGesture(TapGesture().onEnded { plays = false }, isEnabled: plays)
        .onAppear { if model.lightsTheWeek(), !calm, !isHeard, at == nil { plays = true } }
        .task { await model.findMe() }
        .animation(.quick, value: model.walkedThisWeek)
        .task { await model.count() }
    }
    /// How long the streak is and the week it's in, this far into lighting up. The number goes up by one with today's walk.
    private func theirWeek(_ streak: Streak, _ share: Double) -> some View {
        let goesUp = streak.count > 2 && !model.walks(on: model.now).isEmpty && !Cheer.counts(share)
        return VStack(alignment: .leading, spacing: 10) {
            howLong(streak, shown: streak.count - (goesUp ? 1 : 0))
            VStack(spacing: 6) { Weekdays(); WeekRow(model: model, share: share) }
            // One under the other where the words are too large to share a line.
            let list = leads(say("My walks"), .walks), month = leads(say("See \(model.words.month(model.now))"), .calendar())
            Sharing(gap: 12) { list; month }
        }
    }
    /// The streak is the title. Before the first walk it's the day that begins one, and after one that broke it, it's only their week: nobody is told.
    @ViewBuilder private func howLong(_ streak: Streak, shown: Int) -> some View {
        if streak.count > 1 {
            PageTitle(say("\(shown) DAYS"), spoken: model.words.inARow(streak))
            Text(say("in a row")).heading().accessibilityHidden(true)
        } else if streak.count == 1 || model.stall.crate.isEmpty {
            PageTitle(say("DAY ONE"), spoken: say("Day one"))
            if streak.count == 0 { Text(say("Your first walk starts your streak.")).sentence() }
        } else { PageTitle(say("THIS WEEK")) }
    }

    private func open(_ page: RootView.Page) { pages.wrappedValue.append(page) }

    /// The way from the week to the pages behind it.
    private func leads(_ words: String, _ page: RootView.Page) -> some View {
        Button { open(page) } label: { Text(words) }.buttonStyle(PlainButton(wide: false))
    }
    private var whoTheyAre: some View {
        HStack(spacing: 12) {
            Face(photo: model.photo).frame(width: 44, height: 44)
            HStack(spacing: 2) {
                Text(model.called).heading().fixedSize(horizontal: false, vertical: true)
                Button { open(.editMe) } label: { Image(systemName: "pencil").font(.system(.body, weight: .black)).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(say("Edit name and picture"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    /// How many are left, a stamp for every one there can be, and how to get another.
    private func passes(_ streak: Streak) -> some View {
        let left = model.words.passes(streak)
        let means = streak.passes == Streak.mostPasses ? say("Each covers a missed day by itself. Two is the most you can hold.") : streak.passes > 0 ? say("A pass covers a missed day by itself.") : say("Seven days out earns another.")
        return Beside {
            VStack(alignment: .leading, spacing: 1) { Text(left).font(.system(.body, design: .rounded, weight: .heavy)); Text(means).font(.system(.subheadline, design: .rounded, weight: .semibold)) }
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).readsAsOne([left, means], isHeading: true).goesRoundBoth()
            HStack(spacing: 6) { ForEach(0..<Streak.mostPasses, id: \.self) { Stamp(text: say("PASS"), isFilled: $0 < streak.passes).frame(width: 48, height: 48) } }.accessibilityHidden(true)
        }
        .isOneThing().modifier(InARow())
    }

    /// The pairs that came true. Nothing's here before the first one, and nothing says how often it didn't work out.
    @ViewBuilder private var swaps: some View {
        let count = model.stall.swaps.made
        if count > 0 { Part(title: count == 1 ? say("1 swap") : say("\(count) swaps"), text: model.words.traded(model.stall)) {} }
    }

    private var goals: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(say("Goals")).heading(); Spacer(minLength: 0)
                if !model.stall.goals.isEmpty { Button { open(.goals) } label: { Image(systemName: "pencil").font(.system(.title3, weight: .black)).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(say("Change goals")) }
            }
            RowBox {
                if model.stall.goals.isEmpty { RowButton(say("Pick a goal"), say("Up to three"), sign: "plus") { open(.goals) } }
                ForEach(model.stall.goals, id: \.self) { goal in
                    let done = model.progress(on: goal), most = model.stall.target(for: goal), detail = model.words.done(done, of: most, for: goal)
                    Beside(spacing: 12) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(goal.title(most)).font(.system(.body, design: .rounded, weight: .heavy))
                            Text(detail).font(.system(.subheadline, design: .rounded, weight: .semibold))
                        }
                        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                        if goal == .minutesOut { HowMuch(share: Double(done) / Double(most)) } else { Tally(done: done, of: most) }
                    }
                    .modifier(InARow()).readsAsOne([goal.title(most), detail])
                }
            }
        }
    }
    /// Too many minutes for a mark each, so they fill a bar.
    private struct HowMuch: View {
        let share: Double
        @Environment(\.paint) private var paint
        var body: some View {
            Capsule().strokeBorder(paint.paintColor, lineWidth: 2).overlay(alignment: .leading) { Capsule().fill(paint.paintColor).frame(width: share > 0 ? max(16, 96 * min(share, 1)) : 0) }.frame(width: 96, height: 16).accessibilityHidden(true)
        }
    }
}

/// The seven days they're in, with their streak through them: on Profile, and under the word after a walk.
struct WeekRow: View {
    let model: StallModel
    /// How far it has lit up, day by day.
    var share = 1.0
    /// Between two days.
    private static let apart: CGFloat = 5
    var body: some View {
        let week = Week.days(of: model.now, calendar: model.calendar), streak = model.streak, today = week.firstIndex { model.calendar.isDate($0, inSameDayAs: model.now) } ?? week.count - 1
        let lit = share < 1 ? Cheer.lit(share, of: today + 1) : week.count, burst = Cheer.burst(share)
        HStack(spacing: Self.apart) {
            ForEach(Array(week.enumerated()), id: \.element) { n, day in
                DayCell(day: day, kind: streak.days[Stall.key(day, model.calendar)], model: model).frame(maxWidth: .infinity)
                    .opacity(n < lit || n > today ? 1 : 0.25)
                    .marks(.today, when: n == today)
                    .background { if n == today, share < 1, Cheer.counts(share), !model.walks(on: day).isEmpty { Bursts(grown: burst.grown).opacity(burst.left) } }
                    .zIndex(n == today ? -1 : 0)
            }
        }
        .background { if let run = streak.run(in: week, model.calendar) { RunLine(days: run.days, isOlder: run.isOlder, of: week.count, apart: Self.apart).opacity(lit > run.days.lowerBound ? 1 : 0.25) } }
    }
    /// A small one from behind today, in all five colors.
    private struct Bursts: View {
        let grown: Double
        var body: some View {
            GeometryReader { space in
                ForEach(Array(Purpose.allCases.enumerated()), id: \.offset) { n, purpose in AroundShape(rays: 15, clear: CGSize(width: space.size.width * 1.2, height: space.size.width * 1.2), reach: space.size.width * 2, turn: n, grown: grown).fill(purpose.paint.groundColor) }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// A streak is a line that ties its days together. When it began before this week it comes in from the edge of the screen.
/// It's only painted between the days, because one that was covered has nothing on it but its frame, and the line would go through its number.
private struct RunLine: View {
    let days: ClosedRange<Int>, isOlder: Bool
    /// How many days the row has.
    let of: Int
    let apart: CGFloat
    static let thick: CGFloat = 8
    @Environment(\.paint) private var paint
    /// From the first day to the edge of the screen.
    @Environment(\.beside) private var beside
    var body: some View {
        GeometryReader { space in
            let day = (space.size.width - apart * CGFloat(of - 1)) / CGFloat(of), y = space.size.height / 2 - Self.thick / 2
            Path { line in
                if isOlder { line.addRect(CGRect(x: -beside, y: y, width: beside + 1, height: Self.thick)) }
                // A little under the days on both sides, so nothing shows between them.
                for n in days.dropLast() { line.addRect(CGRect(x: CGFloat(n) * (day + apart) + day - 1, y: y, width: apart + 2, height: Self.thick)) }
            }
            .fill(paint.paintColor)
        }
        .accessibilityHidden(true).allowsHitTesting(false)
    }
}

/// The question after a walk has a board of its own, see `ToHealthBoard`. It only stands here for whoever has left that one twice without an answer.
private struct AsksAboutHealth: View {
    let model: StallModel
    var body: some View {
        Part(title: say("Put your walks in Apple Health?"), text: model.words.whatHealthGets) {
            HStack(spacing: 10) {
                Button(say("Put them in")) { answer(true) }
                Button(say("Not now")) { answer(false) }
            }
            .buttonStyle(OutlinedButton())
        }
        .onAppear { model.cameUp(.health) }
    }
    private func answer(_ yes: Bool) { Task { await model.putInHealth(yes) } }
}

/// For a guest: what an account adds, and the way to one. What they had before stays on this device and comes back with it.
private struct GuestRow: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        let title = say("You're using this as a guest"), text = model.stall.signedOut == nil ? model.words.signingInAdds(friends: model.circle != nil) : model.words.account(model.stall, now: model.now)
        RowBox {
            VStack(alignment: .leading, spacing: 1) { Text(title).font(.system(.body, design: .rounded, weight: .heavy)); Text(text).font(.system(.subheadline, design: .rounded, weight: .semibold)) }
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).modifier(InARow()).readsAsOne([title, text])
            RowButton(say("Sign in"), "") { pages.wrappedValue.append(.signIn(.you)) }
        }
    }
}

/// Your photo, and the way to change it. The phone's own picker hands over only the one that's picked, so the app never asks to see the rest.
private struct PhotoRow: View {
    let model: StallModel
    @State private var picked: PhotosPickerItem?
    @State private var failed = false
    var body: some View {
        VStack(spacing: 2) {
            Face(photo: model.photo).frame(width: 84, height: 84)
            HStack(spacing: 24) {
                PhotosPicker(selection: $picked, matching: .images) { Text(model.photo == nil ? say("Add a photo") : say("Change photo")) }
                if model.photo != nil { Button(say("Remove")) { failed = false; withAnimation(.quick) { model.takeOffPhoto() } }.accessibilityLabel(say("Remove photo")) }
            }
            .buttonStyle(PlainButton(wide: false))
            if failed { Text(say("That photo didn't open. Try another one.")).aside() }
        }
        .frame(maxWidth: .infinity)
        .task(id: picked) {
            guard let item = picked else { return }
            let data = try? await item.loadTransferable(type: Data.self)
            // Another one was picked while this one was on its way.
            guard !Task.isCancelled else { return }
            if let data { failed = await !model.wear(data) } else { failed = true }
            picked = nil
        }
    }
}

/// Their name and picture. Both stay on the phone, and friends only see what they've said on the friends' own page.
struct EditMePage: View {
    let model: StallModel
    @State private var name: String
    @Environment(\.pages) private var pages
    init(model: StallModel) { self.model = model; _name = State(initialValue: model.stall.myName ?? "") }
    var body: some View {
        LongBoard(spacing: 18) {
            PageTitle(say("NAME AND"), say("PICTURE"))
            PhotoRow(model: model)
            VStack(alignment: .leading, spacing: 8) {
                Text(say("Name")).heading()
                PillField(label: say("Name"), example: say("Type anything"), text: $name, isName: true, done: save)
            }
            .staysAboveTheKeyboard("name", while: name)
        }
        .footed { Button(say("Save"), action: save).buttonStyle(PaintedButton()) }
        .environment(\.paint, .page)
    }
    private func save() { model.call(me: name); _ = pages.wrappedValue.popLast() }
}

/// Monday to Sunday, in the reader's own letters.
struct Weekdays: View {
    private static var own: Calendar { var c = Calendar.current; c.locale = Tongue.current.locale; return c }
    /// Sunday first, as the calendar has them.
    static var letters: [String] { own.veryShortStandaloneWeekdaySymbols }
    /// What the letters stand for, Monday first.
    private static var names: String { let all = own.standaloneWeekdaySymbols; return (all.dropFirst() + all.prefix(1)).joined(separator: ", ") }
    var body: some View {
        let letters = Self.letters, names = Self.names
        HStack(spacing: 5) { ForEach(0..<7, id: \.self) { Text(letters[($0 + 1) % 7]).frame(maxWidth: .infinity) } }
            .padding(.vertical, 6).contentShape(.rect).accessibilityElement(children: .ignore).accessibilityLabel(names)
            // No wider than the days under them.
            .font(.system(.footnote, design: .rounded, weight: .bold)).dynamicTypeSize(...DynamicTypeSize.accessibility1).modifier(ShowsLarge(name: names)).padding(.vertical, -6)
    }
}

/// A small square with a word in it.
private struct Stamp: View {
    var number: String?
    var text: String
    var isFilled = false
    @Environment(\.paint) private var paint
    init(number: String? = nil, text: String, isFilled: Bool = false) { self.number = number; self.text = text; self.isFilled = isFilled }
    var body: some View {
        VStack(spacing: 0) {
            if let number { Text(number).font(.system(size: 13, weight: .black, design: .rounded)) }
            Text(text).font(.system(size: 13, weight: .black, design: .rounded).width(.condensed)).minimumScaleFactor(0.7)
        }
        .lineLimit(1)
        .foregroundStyle(isFilled ? paint.groundColor : paint.paintColor)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { RoundedRectangle(cornerRadius: 11).fill(paint.paintColor.opacity(isFilled ? 1 : 0)) }
        .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(paint.paintColor, lineWidth: 2) }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// One day: what you walked for or what you've planned, what covered it, or just its number.
struct DayCell: View {
    let day: Date
    let kind: Streak.Day?
    let model: StallModel
    var isChosen = false
    /// Its share of the space between the days. A finger can use that too.
    var gap = EdgeInsets()
    var choose: (@MainActor () -> Void)?
    @Environment(\.paint) private var paint
    private var number: String { "\(model.calendar.component(.day, from: day))" }
    /// The longest walk of the day.
    private var walk: Stall.Slice? { model.walks(on: day).max { $0.minutes < $1.minutes } }
    /// Or else the first one that's planned. The week on the page about them is only about what has been.
    private var planned: Outing? { plans.first }
    private var plans: [Outing] { walk == nil && choose != nil ? model.plans(on: day) : [] }

    var body: some View {
        let label = "\(model.words.date(day)), \(spoken)"
        // The number has to fit its square, so it's the whole day that shows large.
        square(label).modifier(ShowsLarge(name: label))
    }
    @ViewBuilder private func square(_ label: String) -> some View {
        let square = tile.overlay { if isChosen { RoundedRectangle(cornerRadius: 13).strokeBorder(lineWidth: 3).padding(-4) } }.padding(gap).contentShape(.rect)
        if let choose { Button(action: choose) { square }.buttonStyle(.plain).accessibilityLabel(label).accessibilityAddTraits(isChosen ? .isSelected : []) }
        else { square.accessibilityElement(children: .ignore).accessibilityLabel(label) }
    }
    @ViewBuilder private var tile: some View {
        if let walk { DayTile(number, minutes: walk.minutes, paint: walk.purpose.tile).overlay { if walk.purpose.tile.ground == paint.ground { RoundedRectangle(cornerRadius: 11).strokeBorder(paint.paintColor, lineWidth: 2) } } } else if let planned { DayTile(number, minutes: planned.minutes, paint: planned.purpose.tile) } else {
            switch kind {
            case .pass: Stamp(number: number, text: say("PASS"))
            case .weather: Stamp(number: number, text: say("FREE"))
            default: Text(number).font(.system(size: 15, weight: model.calendar.isDate(day, inSameDayAs: model.now) ? .black : .medium, design: .rounded)).frame(maxWidth: .infinity, maxHeight: .infinity).aspectRatio(1, contentMode: .fit)
            }
        }
    }
    private var spoken: String {
        if let walk { return model.words.earned(walk) }
        if let planned = model.words.planned(plans) { return planned }
        return switch kind { case .pass: say("covered by a pass"); case .weather: say("free, because of the weather"); default: say("no walk") }
    }
}
