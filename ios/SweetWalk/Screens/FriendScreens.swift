import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// What somebody's on the way to when they're asked what to call them.
enum FriendStep: Hashable { case add, answer(Friend.ID), show(Outing.ID), change }

extension FriendBook {
    /// The way into anything friends will see. First whatever they'd have to sign in to, then what to call you if that isn't known, and then the thing itself.
    func begin(_ step: FriendStep, on pages: Binding<[RootView.Page]>) async {
        guard await isReady() else { return }
        if friends?.me == nil { pages.wrappedValue.append(.me(step)) } else { await carryOn(step, on: pages) }
    }
    func carryOn(_ step: FriendStep, on pages: Binding<[RootView.Page]>) async {
        var open = pages.wrappedValue; if case .me? = open.last { open.removeLast() }
        // What they'd see comes up again with your name on it, before it goes anywhere.
        switch step { case .add: open.append(.addFriend); case .show(let id): if !open.isEmpty { open[open.count - 1] = .share(id, toFriends: true) }; case .answer, .change: break }
        if open != pages.wrappedValue { pages.wrappedValue = open }
        if case .answer(let id) = step { await does(.answer(id, true)) }
    }
}

// MARK: - Somebody would like to be friends

struct Invited: View {
    let who: Friend
    let book: FriendBook
    let model: StallModel
    @Environment(\.pages) private var pages
    @State private var isBlocking = false
    private var isUnderWay: Bool { !book.underWay.isEmpty }
    var body: some View {
        Hoarding {
            VStack(alignment: .leading, spacing: 14) {
                FriendFace(picture: who.picture).frame(width: 72, height: 72)
                SignText(lines: [say("HELLO FROM"), who.name.uppercased()], spoken: say("Hello from \(who.name)"))
            }
        } panel: {
            VStack(alignment: .leading, spacing: 12) {
                if isBlocking { blocking } else { asking }
            }
            .disabled(isUnderWay)
        }
    }
    private var asking: some View {
        Group {
            Text(say("\(who.name) would like to be friends. You'd see what each other's walks were for and on which day, and nothing else about them.")).sentence()
            NotThrough(book: book, deeds: [.answer(who.id, true), .answer(who.id, false)])
            Button(say("Yes, be friends")) { Task { await book.begin(.answer(who.id), on: pages) } }.buttonStyle(PaintedButton())
            Button(say("No thanks")) { Task { await book.does(.answer(who.id, false)) } }.buttonStyle(PaintedButton(quiet: true)).accessibilityHint(say("\(who.name) isn't told"))
            Button(say("Decide later")) { withAnimation(.quick) { book.putOff(who.id) } }.buttonStyle(PlainButton())
            Button(say("Block or report")) { withAnimation(.quick) { isBlocking = true } }.buttonStyle(PlainButton())
        }
    }
    /// Nobody has to be somebody's friend first to be rid of them, or to tell us about them.
    private var blocking: some View {
        Group {
            NotThrough(book: book, deeds: [.block(who.id, true)])
            AreYouSure(asks: say("Block \(who.name)?"), means: say("They can't add you any more, and you won't see anything of theirs. \(who.name) isn't told."), yes: say("Block"), no: say("Not now")) { yes in if yes { Task { await book.does(.block(who.id, true)) } } else { withAnimation(.quick) { isBlocking = false } } }
            WriteAbout(who: who, model: model)
        }
    }
}

/// A mail to us about somebody. We can't look anybody up, so what it says is all we'd know.
private struct WriteAbout: View {
    let who: Friend
    let model: StallModel
    var body: some View {
        if model.postbox != nil {
            Button(say("Write to us about \(who.name)")) { model.write(about: who.name) }.buttonStyle(PlainButton())
            Text(say("We can't see anybody's name or picture. Blocking helps at once, and a mail tells us what happened.")).aside()
        }
    }
}

// MARK: - Who they are

/// The invitation, and the one painted button wherever it is. It says "your friends" to whoever has none yet.
struct AddFriends: View {
    let book: FriendBook
    @Environment(\.pages) private var pages
    var body: some View { Button(say("Share my friend link")) { book.addSomeone(on: pages) }.buttonStyle(PaintedButton()) }
}
extension FriendBook {
    /// The one way to an invitation, wherever its button is.
    func addSomeone(on pages: Binding<[RootView.Page]>) { Task { await begin(.add, on: pages) } }
}

struct PeoplePage: View {
    let book: FriendBook
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        LongBoard(spacing: 18) {
            if book.friends?.people.isEmpty != true { PageTitle(say("MY FRIENDS")) }
            if let friends = book.friends {
                if friends.people.isEmpty { NobodyYet(book: book) } else {
                    let days = Dictionary(friends.week(with: 0, now: model.now, calendar: model.calendar).compactMap { row in row.friend.map { ($0.id, row.days) } }) { a, _ in a }
                    RowBox { ForEach(friends.people) { who in
                        Button { pages.wrappedValue.append(.friend(who.id)) } label: {
                            HStack(spacing: 14) {
                                FriendFace(picture: who.picture).frame(width: 44, height: 44)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(who.name).font(.system(.body, design: .rounded, weight: .heavy))
                                    if let out = days[who.id], out > 0 { Text(out == 1 ? say("Out one day this week") : say("Out \(out) days this week")).font(.system(.subheadline, design: .rounded, weight: .semibold)) }
                                }
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.system(.body, weight: .black)).accessibilityHidden(true)
                            }
                            .modifier(InARow()).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    } }
                }
                if !friends.people.isEmpty { AddFriends(book: book) }
                YouToThem(friends: friends, book: book, model: model)
            } else if book.isAway {
                Text(say("Nobody's answering, so your friends can't be shown. Walks work without them.")).sentence()
                Button(say("Try again")) { Task { await book.look() } }.buttonStyle(PaintedButton())
            }
        }
    }
}

/// What friends see of you, with the way to another name or picture, and whom you've blocked. It's under the names of your friends, and right on the first page while there are none.
struct YouToThem: View {
    let friends: Friends
    let book: FriendBook
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        if let me = friends.me {
            Open(title: say("What they see of you")) {
                RowBox { Seen(glimpse: Glimpse(name: me.name, picture: me.picture, kind: .food, day: Stall.key(model.now, model.calendar)), model: model).modifier(InARow()) }
                Text(say("Only for walks you've shown them. Never where, what time or how long.")).aside()
                Text(say("Whoever you ask along also hears what for, where and when to meet.")).aside()
                Button(say("Change my name or picture")) { pages.wrappedValue.append(.me(.change)) }.buttonStyle(PlainButton())
            }
        }
        if !friends.blocked.isEmpty {
            Open(title: say("Blocked"), text: say("They can't add you, and you don't see each other's walks.")) { RowBox { ForEach(friends.blocked) { who in
                Beside {
                    Text(who.name).font(.system(.body, design: .rounded, weight: .bold)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    Button(say("Unblock")) { Task { await book.does(.block(who.id, false)) } }.buttonStyle(OutlinedButton(wide: false, tight: true)).accessibilityLabel(say("Unblock \(who.name)"))
                }
                .modifier(InARow())
            } } }
            NotThrough(book: book, deeds: friends.blocked.map { .block($0.id, false) })
        }
    }
}

/// One walk, just as a friend has it. With `by` it's what that friend said sweet to.
struct Seen: View {
    let glimpse: Glimpse
    var by: Friend?
    let model: StallModel
    var body: some View {
        let name = by?.name ?? glimpse.name, what = model.words.line(glimpse, now: model.now)
        HStack(spacing: 14) {
            FriendFace(picture: by?.picture ?? glimpse.picture).frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.system(.body, design: .rounded, weight: .black))
                Text(what).font(.system(.callout, design: .rounded, weight: .medium))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .readsAsOne([name, what])
    }
}

/// Whoever is about to let a friend go reads the same words everywhere.
struct RemoveThem: View {
    let who: Friend, model: StallModel
    let answer: (Bool) -> Void
    var body: some View {
        let it = model.words.lettingGo(of: who); AreYouSure(asks: it.spoken, means: it.text, yes: say("Remove"), no: say("Stay friends"), isFinal: false, answer: answer)
    }
}

/// The same question from a friend's own page, on a board of its own. What didn't get through is said here, and they can try again or stay friends.
struct RemoveBoard: View {
    let who: Friend, book: FriendBook, model: StallModel
    static let paint = Paint.page
    @Environment(\.pages) private var pages
    var body: some View {
        Plainly(trouble: model.words.lettingGo(of: who)) {
            NotThrough(book: book, deeds: [.remove(who.id)])
            Button(say("Stay friends"), action: stay).buttonStyle(PaintedButton())
            Button(say("Remove \(who.name)")) { Task { if await book.does(.remove(who.id)) { pages.wrappedValue.removeAll { [.letGo(who), .friend(who.id)].contains($0) } } } }.buttonStyle(OutlinedButton()).disabled(book.underWay.contains(.remove(who.id)))
        }
        .environment(\.paint, Self.paint).environment(\.goBack, stay)
    }
    private func stay() { pages.wrappedValue.removeAll { $0 == .letGo(who) } }
}

/// One friend: ask them along, or let them go. Both of those are asked about first.
struct FriendPage: View {
    let id: Friend.ID
    let book: FriendBook
    let model: StallModel
    @State private var isBlocking = false
    @Environment(\.pages) private var pages
    var body: some View {
        // Once they're gone, so is their page.
        if let friends = book.friends, let who = friends.friend(id) {
            LongBoard(spacing: 18) {
                FriendFace(picture: who.picture).frame(width: 96, height: 96).frame(maxWidth: .infinity)
                PageTitle(breaking: who.name)
                if let walk = friends.latest.first(where: { $0.friend == id }) { Text(model.words.line(walk.seen, now: model.now)).sentence() }
                AskAlong(who: who)
                Open {
                    NotThrough(book: book, deeds: [.block(id, true)])
                    if !isBlocking {
                        Button(say("Remove \(who.name)")) { pages.wrappedValue.append(.letGo(who)) }.buttonStyle(PlainButton())
                        Button(say("Block \(who.name)")) { withAnimation(.quick) { isBlocking = true } }.buttonStyle(PlainButton())
                        WriteAbout(who: who, model: model)
                    } else {
                        AreYouSure(asks: say("Block \(who.name)?"), means: say("You won't see each other's walks any more, and \(who.name) can't add you again. \(who.name) isn't told."), yes: say("Block"), no: say("Stay friends")) { answer($0, .block(id, true)) }
                    }
                }
            }
        } else { PeoplePage(book: book, model: model) }
    }
    private func answer(_ yes: Bool, _ deed: Deed) {
        guard yes else { return withAnimation(.quick) { isBlocking = false } }
        Task { if await book.does(deed), pages.wrappedValue.last == .friend(id) { _ = pages.wrappedValue.popLast() } else { isBlocking = false } }
    }
}

// MARK: - Another one

/// The way in for a friend: a link, handed to whatever the phone shares with. The app never learns who got it, so it doesn't say that anybody did.
struct AddFriendPage: View {
    let book: FriendBook
    let model: StallModel
    var body: some View {
        LongBoard(spacing: 18) {
            PageTitle(say("ADD"), say("A FRIEND"))
            Text(say("Give somebody your link. Once they say yes, you're friends.")).sentence()
            if let me = book.friends?.me {
                Open(title: say("What they'd see of you")) {
                    RowBox { Seen(glimpse: Glimpse(name: me.name, picture: me.picture, kind: .food, day: Stall.key(model.now, model.calendar)), model: model).modifier(InARow()) }
                    Text(say("Only for walks you've shown them. Never where, what time or how long.")).aside()
                    Text(say("Whoever you ask along also hears what for, where and when to meet.")).aside()
                }
            }
            if let link = book.link {
                AddButton(link: link, model: model)
                Text(say("It works for one person, and nothing in it says who you are.")).aside()
                if book.friends?.areSamples == true { Text(say("This one's made up and leads nowhere.")).aside().bold() }
            } else if book.noLink == .full {
                Text(say("There's room for \(Friends.atMost) friends, and you have that many. Once you remove one there's a link again.")).sentence()
            } else if book.noLink != nil {
                Text(say("There's no link right now, because nobody's answering.")).sentence()
                Button(say("Try again")) { Task { await book.getLink() } }.buttonStyle(PaintedButton())
            } else { Text(say("Getting your link\u{2026}")).sentence() }
        }
        .task { await book.getLink() }
    }
}

// MARK: - You

/// What friends call you, and your picture. It's asked the first time a friend would see either.
struct MePage: View {
    let step: FriendStep
    let book: FriendBook
    let model: StallModel
    @State private var name: String
    @State private var picture: Int
    @Environment(\.pages) private var pages
    init(step: FriendStep, book: FriendBook, model: StallModel) {
        self.step = step; self.book = book; self.model = model
        // Whoever signed in with Apple may have given it their first name, and then nobody has to type that. It can be changed like any other.
        _name = State(initialValue: book.friends?.me?.name ?? model.stall.firstName ?? ""); _picture = State(initialValue: book.friends?.me?.picture ?? 0)
    }
    private var me: Me? { Me(name, picture: picture) }
    /// The name on the board, as of the last pause.
    @State private var painted = ""
    var body: some View {
        Hoarding(least: 110) {
            let me = Me(painted, picture: picture)
            let hello = say("HI, I'M")
            SignText(lines: me.map { [hello, $0.name.uppercased()] } ?? [hello], spoken: me.map { say("Hi, I'm \($0.name)") } ?? say("What do your friends call you?"))
        } panel: {
            VStack(alignment: .leading, spacing: 14) {
                PillField(label: say("What your friends call you"), example: say("Type anything"), text: $name, isName: true, goes: true, opens: name.isEmpty, painted: $painted, done: go)
                    .staysAboveTheKeyboard("name", while: name, painted: painted)
                VStack(spacing: 10) { ForEach([0, Me.pictures / 2], id: \.self) { from in HStack(spacing: 0) {
                    ForEach(from..<from + Me.pictures / 2, id: \.self) { n in
                        if n > from { Spacer(minLength: 8) }
                        Button { withAnimation(.quick) { picture = n } } label: { FriendFace(picture: n, isFilled: n == picture).frame(width: 60, height: 60).contentShape(.circle) }
                            .buttonStyle(.plain).accessibilityLabel(FriendFace.names[n]).accessibilityAddTraits(n == picture ? .isSelected : [])
                    }
                } } }
                .accessibilityElement(children: .contain).accessibilityLabel(say("Your picture"))
                if !Me.isKind(name) { Text(say("That one won't do. Friends would read it.")).aside().bold() }
                Text(say("That's all they know you by. Your photo stays on this \(model.words.device).")).aside()
                if let me { NotThrough(book: book, deeds: [.call(me)]) }
                Button(say("That's me"), action: go).buttonStyle(PaintedButton()).disabled(me == nil || !book.underWay.isEmpty)
            }
        }
    }
    private func go() {
        guard let me else { return }
        Task { if await book.does(.call(me)) { await book.carryOn(step, on: pages) } }
    }
}
