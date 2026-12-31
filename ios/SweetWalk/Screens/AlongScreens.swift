import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// A walk with a friend who has the app too: what a friend asks, whom to ask, and what still has to be said to one. The rules are in `SweetWalkCore.Together`.
// Every button that a friend hears about has their name on it, or answers a question of theirs that stands right above it.

/// "COME ALONG?" What a friend asks: what to, where and when, and what it would take to be there. It says so before anybody answers, because their yes makes it a plan like any other.
struct AlongScreen: View {
    let id: Along.ID
    let model: StallModel
    @Environment(\.pages) private var pages
    static let paint = Paint.page
    private var invite: Invite? { model.invite(id) }
    private var who: Friend? { invite.flatMap { model.friends?.friends?.friend($0.friend) } }

    var body: some View {
        ZStack {
            if let invite, let who {
                if invite.along.isOff { letters(who, say("CALLED"), say("OFF"), say("Called off")) { offPanel(invite, who) } }
                else if model.isOpen(invite) { letters(who, say("COME"), say("ALONG?"), say("\(who.name) asks you along")) { question(invite, who) } }
                else { letters(who, say("SEE YOU"), say("THERE"), say("See you there")) { inPanel(invite, who) } }
            }
        }
        .environment(\.paint, Self.paint)
        // The way there opens in their app for maps, and whoever has more than one is asked which.
        .modifier(PicksMaps(model: model))
        .task(id: Seeks(along: invite?.along, woken: model.woken)) { if let invite { await model.findTheWay(to: invite) } }
        // It's their plan by now, or it's over, or they can't. Whatever is behind this says so.
        .onChange(of: isOver, initial: true) { if $1 { close() } }
    }
    /// What the way there is looked for again for: another place or time, and the app being opened somewhere else.
    private struct Seeks: Equatable { let along: Along?, woken: Int }
    /// Something about the plan they have goes first, too. That has the board under this one.
    private var isOver: Bool {
        guard let invite, who != nil, invite.along.meet > model.now, model.matter == nil else { return true }
        return model.joining != id && !invite.along.isOff && !model.isOpen(invite) && !model.coming.contains(invite)
    }
    private func close() { pages.wrappedValue.removeAll { $0 == .along(id) } }

    private func letters(_ who: Friend, _ one: String, _ two: String, _ spoken: String, @ViewBuilder panel: () -> some View) -> some View {
        Hoarding(least: 230) {
            VStack(alignment: .leading, spacing: 14) { FriendFace(picture: who.picture).frame(width: 72, height: 72); SignText(one, two, spoken: spoken) }
        } panel: { VStack(alignment: .leading, spacing: 18, content: panel) }
    }

    // MARK: The question

    private func question(_ invite: Invite, _ who: Friend) -> some View {
        let trip = model.trip(to: invite), isMoved = model.stall.together.contains { $0.id == id && $0.word != nil }
        return Group {
            VStack(alignment: .leading, spacing: 6) {
                Text(model.words.asks(invite, of: who, hasMoved: isMoved, now: model.now)).sentence()
                way(invite, who)
                // A friend may not know yet that it isn't there any more, and nobody has to find that out at the door.
                if let gone = model.stall.closing(invite.along).map(model.words.closed) { Text([gone.text, gone.source.map { "\($0)." }].compactMap(\.self).joined(separator: " ")).aside().bold() }
                // Something of theirs is on then. That's said and not decided for them.
                if let also = trip.flatMap(model.words.alsoOn) { Text(also).aside().bold() }
            }
            VStack(spacing: 10) {
                Button(say("I'm in")) { goAlong(invite) }.buttonStyle(PaintedButton())
                Button(say("Can't")) { model.decline(invite) }.buttonStyle(OutlinedButton()).accessibilityHint(say("\(who.name) hears that you can't"))
                Button(say("Decide later")) { withAnimation(.quick) { model.decideLater(.asked(id)); close() } }.buttonStyle(PlainButton())
            }
            // It may have moved while they were reading, and then a tap would be about something else.
            .steady(invite.along).disabled(model.joining != nil)
        }
    }
    /// The way there may take a moment to find. Its lines have their place from the start, so no button moves when they come in.
    private func way(_ invite: Invite, _ who: Friend) -> some View {
        ZStack(alignment: .topLeading) {
            Text(verbatim: " \n ").sentence().hidden()
            Text(wayLine(invite, who)).sentence().contentTransition(.opacity)
        }
        .animation(.quick, value: model.ways[invite.along])
    }
    private func wayLine(_ invite: Invite, _ who: Friend) -> String {
        switch model.ways[invite.along] {
        case .found(let spot)?: model.words.wayThere(invite.along, of: who, at: spot, now: model.now)
        case .tooFar(let meters)?: model.words.tooFar(meters, paying: model.stall.rules.pay)
        case .looking?: say("Finding your way there\u{2026}")
        case nil: say("Say you're in, and it finds your way there.")
        }
    }
    private func goAlong(_ invite: Invite) { Task { await model.join(invite) } }

    // MARK: They're in, and it's no plan here

    private func inPanel(_ invite: Invite, _ who: Friend) -> some View {
        Group {
            VStack(alignment: .leading, spacing: 6) {
                Text(say("\(model.words.meeting(invite.along, now: model.now)).")).sentence()
                way(invite, who)
                if let mate = model.stall.together.first(where: { $0.id == id }) { Text(model.how([mate])).aside().bold() }
            }
            VStack(spacing: 10) {
                if model.trip(to: invite) != nil { Button(say("Make it my plan")) { goAlong(invite) }.buttonStyle(PaintedButton()) }
                else { Button(say("Show the way")) { model.showTheWay(Spot(name: invite.along.place ?? say("\(who.name)'s pick"), latitude: invite.along.at.latitude, longitude: invite.along.at.longitude, minutes: 0)) }.buttonStyle(PaintedButton()) }
                Button(say("I can't after all")) { model.decline(invite) }.buttonStyle(OutlinedButton()).accessibilityHint(say("\(who.name) hears that you can't"))
            }
            .steady(model.trip(to: invite) != nil).disabled(model.joining != nil)
        }
    }
    private func offPanel(_ invite: Invite, _ who: Friend) -> some View {
        Group {
            Text(say("\(who.name) called it off: \(model.words.meeting(invite.along, now: model.now)).")).sentence()
            Button(say("Got it")) { close() }.buttonStyle(PaintedButton())
        }
    }
}

/// A friend goes by something that isn't so any more, or several do, and could end up standing there alone. So it has a board to itself until they've heard, or until it's put off.
struct UntoldScreen: View {
    let loose: Stall.Loose
    let model: StallModel
    static let paint = Paint.page
    var body: some View {
        // One name fits on the sign. With several they're in the words under it.
        let says = model.words.loose(loose, now: model.now), names = loose.all.map(\.name)
        Hoarding(least: 180) { SignText(lines: [say("TELL"), names.count > 1 ? say("THEM?") : "\(names[0].uppercased())?"], spoken: say("Tell \(Words.names(names))?")) } panel: {
            VStack(alignment: .leading, spacing: 18) {
                Text(says.text).sentence()
                VStack(spacing: 10) {
                    Button(says.button) { model.setRight(loose) }.buttonStyle(PaintedButton())
                    Button(say("I'll do it myself")) { withAnimation(.quick) { model.decideLater(.untold(loose)) } }.buttonStyle(PlainButton())
                }
            }
        }
        .environment(\.paint, Self.paint)
    }
}

/// Before a plan is dropped that a friend counts on, or several do. The same tap drops it and says so to them.
struct CountsOnIt: View {
    let ids: [Along.ID]
    let model: StallModel
    static let paint = Paint.page
    var body: some View {
        let mates = model.stall.together.filter { ids.contains($0.id) }
        if model.isRethinking, let coming = model.words.coming(mates) {
            Plainly(trouble: coming.until(model)) { AnywayOrKeep(matter: .tells(ids), says: model.isToBeReplaced ? nil : say("Cancel and tell \(Words.names(mates.map(\.name)))"), model: model) }
                .environment(\.paint, Self.paint).environment(\.goBack) { model.backFromTheQuestion() }
        } else if !mates.isEmpty {
            let says = model.words.drops(mates)
            Hoarding(least: 180) { SignText(say("DROP"), say("THE PLAN?"), spoken: say("Drop the plan?")) } panel: {
                VStack(alignment: .leading, spacing: 18) {
                    Text(model.isToBeReplaced ? "\(says.text) \(model.words.untilThen)" : says.text).sentence()
                    VStack(spacing: 10) {
                        Button(model.isToBeReplaced ? AnywayOrKeep.words(model) : says.button) { model.agree(to: .tells(ids)) }.buttonStyle(PaintedButton())
                        Button(model.isRethinking ? say("Keep it") : say("Keep the plan")) { model.keepThePlan() }.buttonStyle(PlainButton())
                    }
                }
            }
            .environment(\.paint, Self.paint).environment(\.goBack) { model.backFromTheQuestion() }
        }
    }
}

// MARK: - Whom to ask

/// Who's coming? Friends in here hear it from the app. Anybody else gets the sign, the way it always was.
struct BringPage: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        LongBoard(spacing: 18) {
            PageTitle(say("WHO'S"), say("COMING?"))
            if let outing = model.stall.current {
                // Before there's a plan a tap only picks them, and the yes says that it asks. After that the tap does, and says so.
                let asks = model.bringingAsks
                Text(asks ? say("They hear what for, where and when to meet. Never where you start from.") : say("Nobody hears anything until you say you're in.")).sentence()
                Part { ForEach(model.maybe(on: outing)) { who in
                    Button { model.bring(who); close() } label: {
                        HStack(spacing: 14) {
                            FriendFace(picture: who.picture).frame(width: 44, height: 44)
                            Text(asks ? say("Ask \(who.name)") : who.name).font(.system(.title3, design: .rounded, weight: .black)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .atLeast(48).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                } }
                Part(title: say("Somebody else"), text: say("They don't need the app. You send them the sign yourself.")) { InviteButton(outing: outing, model: model, isAnother: true).buttonStyle(OutlinedButton()) }
            }
        }
        .environment(\.paint, .page)
        // Somebody was picked, or the plan has gone meanwhile.
        .onChange(of: model.stall.current.map { model.maybe(on: $0).isEmpty } ?? true, initial: true) { if $1 { close() } }
    }
    private func close() { pages.wrappedValue.removeAll { $0 == .bring } }
}

/// The one way to ask somebody along to what's up, by name where there's a name. A friend in here is told by the app, and anybody else by the sign that's sent to them.
struct AskButton: View {
    let outing: Outing
    let model: StallModel
    @Environment(\.pages) private var pages
    private enum Asks: Equatable { case tells(Stall.Loose), these([Friend]), some(isUnclear: Bool), another, sign }
    private var asks: Asks {
        if let loose = model.untold(on: outing) { return .tells(loose) }
        if model.bringingAsks, !model.asks(on: outing).isEmpty { return .these(model.asks(on: outing)) }
        if let mate = model.stall.mate(on: outing), mate.word != nil, mate.state != .cant { return .another }
        let some = model.maybe(on: outing); if some.isEmpty { return .sign }
        return .some(isUnclear: some.count < model.friends?.friends?.people.count ?? 0)
    }
    var body: some View {
        ZStack {
            switch asks {
            case .tells(let loose): Button(model.words.loose(loose, now: model.now).button) { model.setRight(loose) }
            case .these(let who): Button(say("Ask \(Words.names(who.map(\.name))) along")) { model.askAlong(who) }
            case .some(let isUnclear): Button(isUnclear ? say("Which friend?") : model.asks(on: outing).isEmpty ? say("Invite a friend") : say("Invite another friend")) { pages.wrappedValue.append(.bring) }
            case .another: InviteButton(outing: outing, model: model, isAnother: true)
            case .sign: InviteButton(outing: outing, model: model)
            }
        }
        .steady(asks).does(.asks)
    }
}

// MARK: - Where it can wait

/// What friends have asked that was put off, and what they've said yes to that's no plan here. A line for each, for the start and for the friends' page.
struct FromFriends: View {
    let model: StallModel
    @Environment(\.pages) private var pages
    static func lines(_ model: StallModel) -> [(invite: Invite, title: String)] {
        guard let friends = model.friends?.friends else { return [] }
        func name(_ one: Invite) -> String { friends.friend(one.friend)?.name ?? "" }
        let asked = model.questions.map { (invite: $0, title: say("\(name($0)) asks you along")) }, coming = model.coming.map { (invite: $0, title: say("You're in with \(name($0))")) }
        return asked + coming
    }
    var body: some View {
        let lines = Self.lines(model)
        if !lines.isEmpty { RowBox { ForEach(lines, id: \.invite.id) { one in RowButton(one.title, model.words.meeting(one.invite.along, now: model.now)) { pages.wrappedValue.append(.along(one.invite.id)) } } } }
    }
}
