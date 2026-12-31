import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// Every page about friends. They all read the one book, and none of them knows who keeps it.
struct FriendPages: View {
    let page: RootView.Page
    let book: FriendBook
    let model: StallModel
    @Environment(\.pages) private var pages

    var body: some View {
        Group {
            switch page {
            case .people: PeoplePage(book: book, model: model)
            case .friend(let id): FriendPage(id: id, book: book, model: model)
            case .letGo(let who): RemoveBoard(who: who, book: book, model: model)
            case .addFriend: AddFriendPage(book: book, model: model)
            case .me(let step): MePage(step: step, book: book, model: model)
            default: FriendsPage(book: book, model: model)
            }
        }
        .environment(\.paint, .page)
        .onAppear { book.moveOn() }
        .task { if [.friends, .people].contains(page) || book.friends == nil { await book.look() } }
    }
}

/// What your friends have been out for, and how the week is going for everyone.
private struct FriendsPage: View {
    private enum Shown: String, CaseIterable { case latest, week
        var name: String { switch self { case .latest: say("Latest"); case .week: say("This week") } }
    }
    let book: FriendBook
    let model: StallModel
    @Environment(\.pages) private var pages
    @State private var shown = Shown.latest

    var body: some View {
        if let why = book.noWay { NoWay(why: why, book: book) } else if book.opening != nil {
            LongBoard { Text(say("Looking who that link is from\u{2026}")).sentence() }
        } else if let friends = book.friends {
            // Somebody who's waiting for an answer goes first, one at a time.
            if let who = friends.invitations.first(where: { !book.later.contains($0.id) }) { Invited(who: who, book: book, model: model).id(who.id).transition(.fade) } else { page(friends) }
        } else if book.isAway {
            Hoarding { SignText(say("NO"), say("SIGNAL"), spoken: say("No signal")) } panel: {
                VStack(alignment: .leading, spacing: 14) {
                    Text(say("Nobody's answering, so your friends can't be shown. Walks work without them.")).sentence()
                    Button(say("Try again")) { Task { await book.look() } }.buttonStyle(PaintedButton())
                }
            }
        } else { LongBoard { Text(say("Looking for your friends\u{2026}")).sentence() } }
    }

    private func page(_ friends: Friends) -> some View {
        LongBoard(spacing: 18, hasTopRow: !friends.people.isEmpty) {
            if !friends.people.isEmpty { TopRow { Choices(label: say("What to show"), values: Shown.allCases, fits: true, name: \.name, isChosen: { $0 == shown }, choose: { shown = $0 }) } }
            // Until it's settled whether their phone may say anything, no friend who asks them along can be heard. So that comes first, and right after they've become friends it's what they see. After a no it's only a line further down.
            if model.hearsFriends == .unasked { needs }
            if friends.people.isEmpty {
                NobodyYet(book: book)
                if !model.stall.isNew { Button(say("Just invite a friend")) { pages.wrappedValue = [.mood(Draft(words: say(kept: "a friend"), kind: .person))] }.buttonStyle(PlainButton()) }
            } else {
                switch shown { case .latest: Latest(friends: friends, book: book, model: model); case .week: ThisWeek(friends: friends, book: book, model: model) }
            }
            // A friend's link can be the very first thing that opens the app. What they'd have seen first is still there, and this leads to it.
            let toWalk = Button(say("On to my first walk")) { pages.wrappedValue = [] }
            if model.stall.isNew { if friends.people.isEmpty { toWalk.buttonStyle(OutlinedButton()) } else { toWalk.buttonStyle(PaintedButton()) } }
            if book.isAway {
                Text(say("Nobody's answering right now, so this is from before.")).aside().bold()
                Button(say("Try again")) { Task { await book.look() } }.buttonStyle(OutlinedButton())
            }
            if model.hearsFriends == .no { needs }
            if !friends.people.isEmpty || !friends.invitations.isEmpty { RowBox {
                ForEach(friends.invitations) { who in RowButton(say("\(who.name) would like to be friends"), "") { withAnimation(.quick) { book.bringBack(who.id) } } }
                if !friends.people.isEmpty { RowButton(say("My friends"), say("Who they are, and what they see of you")) { pages.wrappedValue.append(.people) } }
            } }
            // With nobody to list there's no page behind a door, so what it would have besides them is right here.
            if friends.people.isEmpty { YouToThem(friends: friends, book: book, model: model) }
            if friends.areSamples, !friends.people.isEmpty { Text(say("These are made-up friends, for showing how it works.")).aside() }
        }
        .steady(model.hearsFriends)
        // In the hand once it has got there, and not when it's taken back.
        .sensoryFeedback(.success, trigger: friends.walks.count(where: \.isSweet)) { $1 > $0 }
        .onChange(of: friends.walks.count(where: \.isSweet)) { if $1 > $0 { model.chime(.sweet) } }
    }
    /// Only once there's somebody who could ask them along. Before that nobody knows what it would be for.
    @ViewBuilder private var needs: some View { if let needs = model.hearsFriends.flatMap(model.words.needs(friends:)) { Part { WhatItNeeds(needs: needs, model: model) } } }
}

/// Nobody's here yet, so the page is about the first one.
struct NobodyYet: View {
    let book: FriendBook
    var body: some View {
        PageTitle(say("ADD"), say("A FRIEND"))
        Text(say("Add a friend and see what gets each of you out.")).sentence()
        AddFriends(book: book)
    }
}

// MARK: - Latest

/// The newest walk has the board to itself. The rest are a quiet list. When somebody has asked you along or said yes to your link, that comes before either.
private struct Latest: View {
    let friends: Friends
    let book: FriendBook
    let model: StallModel
    @Environment(\.pages) private var pages

    var body: some View {
        let asks = friends.askedYou.compactMap(friends.friend), new = friends.saidYes.compactMap(friends.friend), walks = friends.latest, big = asks.isEmpty && new.isEmpty ? walks.first : nil, rest = walks.filter { $0 != big }
        ForEach(new) { SaidYes(who: $0, book: book, model: model) }
        if !FromFriends.lines(model).isEmpty { Part(title: say("With friends")) { FromFriends(model: model) } }
        ForEach(asks) { who in
            Placard(paint: .box) {
                HStack(spacing: 12) { FriendFace(picture: who.picture).frame(width: 48, height: 48); Text(who.name).font(.system(.title, design: .rounded, weight: .black)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader) }
                WideSign(lines: [say("COME"), say("ALONG?")]).accessibilityElement().accessibilityLabel(say("\(who.name) asked you along"))
                Button(say("Find a walk with \(who.name)")) { pages.wrappedValue = [.mood(Draft(words: who.name, kind: .person))] }.buttonStyle(PaintedButton(quiet: who != asks.first))
            }
        }
        if let big, let who = friends.friend(big.friend) { card(big, who) }
        if !rest.isEmpty { Open(title: big == nil ? say("Latest") : say("Earlier")) { RowBox { ForEach(rest) { row($0) } } } }
        if walks.isEmpty && asks.isEmpty && new.isEmpty && FromFriends.lines(model).isEmpty { Text(say("Nothing yet. Walks show up here once somebody shows one.")).sentence() }
        if !friends.sweets.isEmpty { Open(title: say("They said sweet to yours")) { RowBox { ForEach(friends.sweets.prefix(5)) { one in if let who = friends.friend(one.friend) { Seen(glimpse: one.seen, by: who, model: model).modifier(InARow()) } } } } }
    }

    /// Once you've said sweet, that's what it says.
    private func card(_ walk: FriendWalk, _ who: Friend) -> some View {
        let words = model.words
        return Placard(paint: walk.seen.kind.purpose.paint) {
            Beside {
                HStack(spacing: 12) {
                    FriendFace(picture: who.picture).frame(width: 48, height: 48)
                    Text(who.name).font(.system(.title, design: .rounded, weight: .black)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(words.day(walk.seen.day, now: model.now)).aside()
            }
            // The card stays as tall as it was, so the button is still where the finger is.
            WideSign(lines: walk.seen.kind.sign, tallest: 0.44).fill(.clear).overlay {
                if walk.isSweet { WideSign(lines: Shout.sweet.lines, tallest: 0.44).fill(.clear).overlay { Painted(lines: Shout.sweet.lines, spoken: "") }.transition(.identity) } else { WideSign(lines: walk.seen.kind.sign, tallest: 0.44).transition(.asymmetric(insertion: .fade, removal: .identity)) }
            }
            .animation(.quick, value: walk.isSweet).accessibilityHidden(true)
            Text(words.outFor(walk.seen.kind)).sentence()
            Button(walk.isSweet ? say("You said sweet") : say("Say sweet!")) { cheer(walk) }.buttonStyle(PaintedButton()).disabled(isUnderWay(walk))
            NotThrough(book: book, deeds: [.sweet(walk.id, true), .sweet(walk.id, false)])
        }
    }
    @ViewBuilder private func row(_ walk: FriendWalk) -> some View {
        let name = friends.friend(walk.friend)?.name ?? walk.seen.name, what = model.words.line(walk.seen, now: model.now)
        VStack(alignment: .leading, spacing: 4) {
        Beside {
            FriendFace(picture: walk.seen.picture).frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.system(.body, design: .rounded, weight: .black))
                Text(what).font(.system(.callout, design: .rounded, weight: .medium))
            }
            .fixedSize(horizontal: false, vertical: true)
            .readsAsOne([name, what]).frame(maxWidth: .infinity, alignment: .leading)
            Button(say("Sweet!")) { cheer(walk) }.buttonStyle(OutlinedButton(chosen: walk.isSweet, wide: false, tight: true)).disabled(isUnderWay(walk))
                .accessibilityLabel(say("Say sweet to \(walk.seen.name)")).accessibilityAddTraits(walk.isSweet ? .isSelected : [])
        }
        NotThrough(book: book, deeds: [.sweet(walk.id, true), .sweet(walk.id, false)])
        }
        .modifier(InARow())
    }
    private func cheer(_ walk: FriendWalk) { Task { await book.does(.sweet(walk.id, !walk.isSweet)) } }
    private func isUnderWay(_ walk: FriendWalk) -> Bool { book.underWay.contains(.sweet(walk.id, !walk.isSweet)) }
}

/// Whoever had your link could say yes to it. So you hear who did, by the name they gave, and can undo it right here. That's asked about first, as it is everywhere: nobody loses a friend to a finger that slipped.
private struct SaidYes: View {
    let who: Friend, book: FriendBook, model: StallModel
    @State private var isRemoving = false
    var body: some View {
        Placard(paint: .box) {
            HStack(spacing: 12) { FriendFace(picture: who.picture).frame(width: 48, height: 48); Text(who.name).font(.system(.title, design: .rounded, weight: .black)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader) }
            if isRemoving {
                RemoveThem(who: who, model: model) { yes in if yes { Task { await book.does(.remove(who.id)) } } else { withAnimation(.quick) { isRemoving = false } } }.disabled(book.underWay.contains(.remove(who.id)))
            } else {
                Text(say("\(who.name) said yes to your link, so you're friends now. Not who you gave it to?")).sentence()
                Button(say("Remove \(who.name)")) { withAnimation(.quick) { isRemoving = true } }.buttonStyle(OutlinedButton())
            }
            NotThrough(book: book, deeds: [.remove(who.id)])
        }
    }
}
/// A friend's link that didn't lead to anybody, and why.
private struct NoWay: View {
    let why: NotDone.Why
    let book: FriendBook
    var body: some View {
        Hoarding {
            switch why {
            case .away: SignText(say("NO"), say("SIGNAL"), spoken: say("No signal"))
            case .yours: SignText(say("YOUR OWN"), say("LINK"), spoken: say("Your own link"))
            case .usedUp, .full: SignText(say("USED"), say("UP"), spoken: say("Used up"))
            }
        } panel: {
            VStack(alignment: .leading, spacing: 14) {
                switch why {
                case .away: Text(say("Nobody's answering, so there's no telling who that link is from. It works for a week.")).sentence()
                case .yours: Text(say("This one's from you. Give it to somebody, and once they say yes, you're friends.")).sentence()
                case .usedUp, .full: Text(say("That link has made a friend already, or it's more than a week old. Ask for a new one.")).sentence()
                }
                if why == .away, let link = book.opening { Button(say("Try again")) { Task { await book.open(link) } }.buttonStyle(PaintedButton()) }
                Button(say("My friends")) { withAnimation(.quick) { book.closeLink() } }.buttonStyle(PaintedButton(quiet: why == .away))
            }
        }
    }
}

// MARK: - This week

private struct ThisWeek: View {
    let friends: Friends
    let book: FriendBook
    let model: StallModel

    var body: some View {
        let you = Set(model.stall.week(now: model.now, calendar: model.calendar).map { Stall.key($0.when, model.calendar) }).count
        let rows = friends.week(with: you, now: model.now, calendar: model.calendar)
        PageTitle(say("THIS WEEK"))
        Text(say("Days out, not distance. Everyone starts over on Monday.")).sentence()
        if rows.isEmpty { Text(say("A new week. The first walk is anybody's.")).sentence() } else {
            RowBox {
                ForEach(rows) { person in
                    Beside {
                        Text(person.name).heading().frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 14) { Tally(done: person.days, of: 7, height: 30); Text("\(person.days)").heading().frame(minWidth: 20, alignment: .trailing) }
                    }
                    .modifier(InARow())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(person.days == 1 ? say("\(person.name), out one day this week") : say("\(person.name), out \(person.days) days this week"))
                }
            }
        }
        // Whoever has been out least is the one who'd most like to be asked.
        if let who = rows.compactMap(\.friend).last ?? friends.people.first { AskAlong(who: who) }
    }
}

/// The way to a walk with somebody. They're asked along to a plan, because before there's one nobody knows what to, where or when.
struct AskAlong: View {
    let who: Friend
    @Environment(\.pages) private var pages
    var body: some View { Button(say("Find a walk with \(who.name)")) { pages.wrappedValue = [.mood(Draft(words: who.name, kind: .person))] }.buttonStyle(PaintedButton()) }
}

// MARK: - What they all share

/// Somebody, by the picture they've picked. Never a photo.
struct FriendFace: View {
    let picture: Int
    var isFilled = true
    @Environment(\.paint) private var paint
    static let symbols = ["cup.and.saucer.fill", "leaf.fill", "dog.fill", "cat.fill", "bird.fill", "bicycle", "music.note", "book.fill"]
    static var names: [String] { [say("A cup"), say("A leaf"), say("A dog"), say("A cat"), say("A bird"), say("A bike"), say("A tune"), say("A book")] }
    var body: some View {
        GeometryReader { space in
            let size = min(space.size.width, space.size.height)
            ZStack {
                Circle().fill(paint.paintColor.opacity(isFilled ? 1 : 0)).overlay { Circle().strokeBorder(paint.paintColor, lineWidth: 2) }
                // A newer copy may have more pictures than this one.
                Image(systemName: Self.symbols.indices.contains(picture) ? Self.symbols[picture] : "person.fill").resizable().scaledToFit().frame(width: size * 0.5, height: size * 0.5).foregroundStyle(isFilled ? paint.groundColor : paint.paintColor)
            }
            .frame(width: size, height: size)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Right under what you tapped, when that didn't get through.
struct NotThrough: View {
    let book: FriendBook
    let deeds: [Deed]
    var body: some View {
        if let failed = book.failed, deeds.contains(failed.deed) { Text(failed.why == .full ? say("There's no room for one more, so nothing has changed.") : say("That didn't get through, so nothing has changed.")).aside().bold().transition(.fade) }
    }
}
