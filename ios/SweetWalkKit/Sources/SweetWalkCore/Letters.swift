import Foundation
#if canImport(CryptoKit)
import CryptoKit

/// Your friends, by sealed letters. There's no account: whoever has the key has the friends. Each of you leaves the other a letter with everything you show them right now, and a server that can open none of them keeps it until the other one looks. `docs/friends.md` tells all of it.
///
/// Everything here comes to the same when it's done twice, so an answer that gets lost does no harm. What the server has is never the only copy, so one that was emptied fills again. And nothing is believed before it has been looked at, because it may come from anybody.
public actor Letters: Crew {
    private let page: URL, ring: any Keyring, post: Post, drawer: any Drawer, now: @Sendable () -> Date, calendar: @Sendable () -> Calendar
    private var kept = Kept(), left: [OnFile.Leftover] = [], own: [Own] = [], hasRead = false, hasLoaded = false
    /// What was sealed in the file, until there's a key to open it with. And whether everything is to be forgotten, which waits for whatever is on its way.
    private var sealed: Data?, isOver = false
    /// The boxes with letters that only count once everything around them has worked, too.
    private var sent: Set<String> = []
    private var last: Task<Void, Never>?

    /// `page` is where a link leads. What makes it a link comes after the #, and no browser sends that anywhere.
    public init(page: URL, ring: any Keyring, carrier: any Carrier, drawer: any Drawer, now: @escaping @Sendable () -> Date = { .now }, calendar: @escaping @Sendable () -> Calendar = { .current }) {
        self.page = page; self.ring = ring; post = Post(carrier: carrier); self.drawer = drawer; self.now = now; self.calendar = calendar
    }

    // MARK: What the screens ask for

    public func known() -> Friends? {
        // Without a file there's nothing to know, and then nobody goes to the keychain for it either.
        read(); guard isKept, !isOver else { return nil }
        do { try ready() } catch { return nil }
        return kept.book == Book() && kept.invitations.isEmpty ? nil : kept.friends(days)
    }
    /// Whoever has the key has the friends, so without one there are none. One from another device can be here before anything else is.
    public func hasNobody() -> Bool { read(); return isOver || known() == nil && (try? ring.keys())?.isEmpty == true }
    public func look() async throws -> Friends { try await inTurn { try await self.looked() } }
    public func link() async throws -> URL { try await inTurn { try await self.linked() } }
    public func open(_ link: URL) async throws -> Friends { try await inTurn { try await self.opened(link) } }
    /// It's written down before it takes its turn. Something may still be waiting for an answer, and the app may be closed by then.
    public func forget() async { read(); isOver = true; if isKept { save() }; _ = try? await inTurn {} }
    public func finish() async { _ = try? await inTurn { await self.finished() } }
    public func does(_ deed: Deed) async throws -> Friends { try await inTurn { try await self.done(deed) } }

    /// One after another. Whoever asked may have gone to another page by the time it's done, and it's done all the same, because half of it would be worse.
    private func inTurn<T: Sendable>(_ work: @escaping @Sendable () async throws -> T) async throws -> T {
        let before = last, mine = Task { await before?.value; await self.overWith(); return try await work() }
        last = Task { _ = try? await mine.value }
        do { return try await mine.value } catch let no as NotDone { throw no } catch { throw NotDone() }
    }
    private func done(_ deed: Deed) async throws -> Friends {
        switch deed {
        case .call(let me):
            try await begin()
            return try await change({ Array($0.friends.keys) }) { book, _, _ in
                if let old = book.me, old.name == me.name, old.picture == me.picture { return }
                book.me = Book.Name(name: me.name, picture: me.picture, turn: (book.me?.turn ?? 0) + 1)
            }
        case .show(let seen):
            return try await change({ Array($0.friends.keys) }) { book, _, days in
                guard !book.friends.isEmpty, let day = days.written(seen.day) else { throw NotDone() }
                book.walks.insert("\(day) \(seen.kind)")
            }
        case .sweet(let id, let isOn):
            try ready(); let parts = id.split(separator: " ", maxSplits: 1).map(String.init)
            guard parts.count == 2, kept.friends(days).walks.contains(where: { $0.id == id }) else { throw NotDone() }
            return try await change({ $0.ties(with: parts[0]) }, mustReach: true) { _, yours, _ in
                for tie in yours.keys { yours[tie]!.sweet.removeAll { $0 == parts[1] }; if isOn { yours[tie]!.sweet.append(parts[1]) } }
            }
        case .askAlong(let id, let along):
            try ready(); guard kept.friends(days).friend(id) != nil, !along.isOff, [along].left(now()) == [along] else { throw NotDone() }
            _ = try await change({ $0.ties(with: id) }, mustReach: true) { _, yours, days in for tie in yours.keys { yours[tie]!.asked = days.today; yours[tie]!.along = yours[tie]!.along.with(along) } }
            return await knock(.asks, along, to: id)
        case .callOff(let id, let which):
            try ready(); guard let one = kept.friends(days).asks.first(where: { $0.friend == id && $0.id == which }) else { return kept.friends(days) }
            var along = one.along; along.isOff = true; let off = along
            _ = try await change({ $0.ties(with: id) }, mustReach: true) { _, yours, _ in for tie in yours.keys { yours[tie]!.along = yours[tie]!.along.with(off) } }
            return await knock(.off, off, to: id)
        case .reply(let id, let answer):
            // Somebody who answers a notification hasn't read the letter yet, and it may have changed since they were told. What's called off or at another time or place by now needs no answer to how it was.
            let all = try await looked(); guard let one = all.asksYou.first(where: { $0.friend == id && $0.id == answer.id }), !one.along.isOff, answer.isAbout(one.along) else { return all }
            let answer = Along.Answer(id: answer.id, isIn: answer.isIn, meet: answer.meet, at: one.along.at)
            _ = try await change({ $0.ties(with: id) }, mustReach: true) { _, yours, _ in for tie in yours.keys { yours[tie]!.answers = yours[tie]!.answers.with(answer) } }
            return await knock(answer.isIn ? .isIn : .cant, one.along, to: id)
        case .answer(let id, true): return try await befriended(id)
        case .answer(let id, false):
            // They aren't told, so nothing goes out.
            try ready(); guard kept.invitations.contains(where: { $0.id == id }) else { throw NotDone() }
            kept.invitations.removeAll { $0.id == id }; save(); return kept.friends(days)
        case .remove(let id): return try await parted(from: id, isBlocked: false)
        case .block(let id, true): return try await parted(from: id, isBlocked: true)
        case .block(let id, false): return try await change({ _ in [] }) { book, _, _ in if book.isBlocked(id) { book.blocked[id]!.turn += 1 } }
        }
    }

    // MARK: Yours

    private var days: Days { Days(now(), calendar()) }
    private var isKept: Bool { hasLoaded || drawer.load() != nil }
    private func read() {
        guard !hasRead else { return }; hasRead = true
        let file = drawer.load().flatMap { try? JSONDecoder().decode(OnFile.self, from: $0) }; left = file?.left ?? []; isOver = file?.isOver ?? false; sealed = file?.sealed
    }
    /// Reads your keys, and the first time what's on this phone. When the keychain doesn't answer that's an error, because it isn't the same as having none.
    private func ready() throws {
        sent = []; own = try ring.keys().sorted { $0.open.lexicographicallyPrecedes($1.open) }.map { try Own($0) }
        read(); hasLoaded = true; if let bytes = sealed { kept = own.lazy.compactMap { $0.opened(bytes) }.first ?? Kept(); sealed = nil }
        if !kept.keys.isSubset(of: own.map(\.print)) { kept = Kept() }
        kept.keys = Set(own.map(\.print)); tidy()
    }
    /// The same, with a key made if there's none. Only somebody who goes by a name or has opened a friend's link needs one.
    private func begin() async throws { try ready(); if own.isEmpty { _ = try await ring.new(); try ready() } }
    private func tidy() { kept.tidy(boxes: Set(everywhere().map(\.base64url)), bells: Set(kept.book.friends.values.map { Self.bells($0).here.at.base64url })) }
    private func save() {
        tidy(); let file = OnFile(sealed: sealed ?? own.first?.sealed(kept), left: left, isOver: isOver ? true : nil)
        if file == OnFile() { drawer.clear() } else if let bytes = try? JSONEncoder().encode(file) { try? drawer.save(bytes) }
    }
    private func leftover(_ box: Box, last: Data? = nil) -> OnFile.Leftover { OnFile.Leftover(at: box.at, word: box.word, day: today, last: last) }
    private func discard(_ boxes: Box...) { for box in boxes where !left.contains(where: { $0.at == box.at }) { left.append(leftover(box)) } }
    /// Both boxes of a friendship that's over, and the bell they'd ring this phone with. The other one hangs at theirs, and nobody has its word any more who'd ring it.
    private func discard(_ tie: Book.Tie) {
        let (yours, theirs) = Self.boxes(tie), bell = Self.bells(tie).here; discard(yours, theirs)
        if !left.contains(where: { $0.at == bell.at }) { left.append(OnFile.Leftover(at: bell.at, word: bell.word, day: today, isBell: true)) }
    }

    // MARK: Boxes

    /// Where your letter to a friend lies, and theirs to you.
    private static func boxes(_ tie: Book.Tie) -> (yours: Box, theirs: Box) {
        let maker = Box(tie.secret, .fromMaker), guest = Box(tie.secret, .fromGuest); return tie.maker ? (maker, guest) : (guest, maker)
    }
    /// The bell that hangs here, beside their box, and the one there, beside yours.
    private static func bells(_ tie: Book.Tie) -> (here: Box, there: Box) {
        let guest = Box(tie.secret, .ringsGuest), maker = Box(tie.secret, .ringsMaker); return tie.maker ? (maker, guest) : (guest, maker)
    }
    /// Where everything lies that there is to look at.
    private func everywhere() -> [Data] {
        let ties = Array(kept.book.friends.values) + kept.yeses.values.compactMap { try? tie($0) }
        var all = own.map(\.box.at); for tie in ties { let (yours, theirs) = Self.boxes(tie); all += [yours.at, theirs.at] }
        for link in kept.book.links.values { all += [Box(link.secret, .hello).at, Box(link.secret, .answer).at] }
        for yes in kept.yeses.values { all.append(Box(yes.to.link, .answer).at) }
        for one in kept.invitations { all.append(Box(one.link, .hello).at) }
        return all
    }
    private enum Lying { case nothing, older, strange, text(Data, Int) }
    /// What lies in a box, and whether it's anything. A letter with a lower number than one that was there before is an old one that somebody has put back.
    private func lying(in box: Box, _ found: Post.Found) -> Lying {
        guard let letter = found.letters[box.at] else { return .nothing }
        guard letter.n >= kept.seen[box.at.base64url] ?? 0 else { return .older }
        return box.opened(letter.bytes, letter.n).map { .text($0, letter.n) } ?? .strange
    }
    private func isUnsure(_ box: Box, _ found: Post.Found) -> Bool { kept.unsure[box.at.base64url].map { $0 == found.letters[box.at]?.print } ?? false }
    /// Days since 1970, wherever this phone is. The server counts by the same ones.
    private var today: Int { Int((now().timeIntervalSince1970 / 86_400).rounded(.down)) }
    /// Letters are thrown away when nobody has written them for 60 days, so each is written again after half of that.
    private func isFresh(_ box: Box) -> Bool { kept.wrote[box.at.base64url].map { (0..<30).contains(today - $0) } ?? false }
    /// Seals a letter with a number that's higher than anything ever was in its box, also when neither the server nor this phone remembers what that was.
    private func letter(_ text: some Lettered, in box: Box, _ found: Post.Found, _ line: String) throws -> Post.Sent {
        let n = max(found.letters[box.at]?.n ?? 0, kept.seen[box.at.base64url] ?? 0, today * 1_000_000) + 1
        return Post.Sent(try box.sealed(text.text(n), n), n, in: box, line)
    }
    /// True when all of them are there. False when another device of yours was faster with one, and then it's all to be looked at again. None of them counts before `settle`: somebody who hears that it didn't work has to find everything as it was, whatever got through.
    private func leave(_ all: [Post.Sent]) async throws -> Bool {
        guard !all.isEmpty else { return true }
        for one in all { kept.unsure[one.at.base64url] = Post.print(of: one.letter); sent.insert(one.at.base64url) }; save()
        var isThere = true, trouble: (any Error)?
        for (one, said) in await post.leave(all) {
            switch said {
            case .success(.written): kept.seen[one.at.base64url] = one.n; kept.wrote[one.at.base64url] = today
            case .success: isThere = false
            case .failure(let error): trouble = error
            }
        }
        if let trouble { save(); throw trouble }
        return isThere
    }
    private func settle() { for at in sent { kept.unsure[at] = nil }; sent = []; save() }

    // MARK: Taking in what's there

    /// What your own devices have written, put together with what this one knows.
    private func take(_ found: Post.Found) {
        let notes = own.compactMap { one -> (Own, Book, Int)? in if case .text(let text, let n) = lying(in: one.box, found), let book = Book(text, n) { (one, book, n) } else { nil } }
        let over = notes.filter(\.1.over).map(\.0)
        if !over.isEmpty {
            // Everything was forgotten on another device of yours. The keychain may take a while to say so here, and this one may know somebody that one didn't.
            for one in over { try? ring.lose(one.key) }
            discardAll(); own.removeAll { one in over.contains { $0.print == one.print } }; kept = Kept(); kept.keys = Set(own.map(\.print))
        }
        let before = kept.book
        for (one, book, n) in notes where !book.over && !isUnsure(one.box, found) { kept.book = kept.book.joined(with: book); kept.seen[one.box.at.base64url] = n }
        // This phone may have written to somebody since it was over with them on another, so those boxes are emptied once more.
        for (id, tie) in before.friends where kept.book.gone[id] != nil { discard(tie) }
        tidy()
    }
    private func discardAll() {
        for tie in Array(kept.book.friends.values) + kept.yeses.values.compactMap({ try? tie($0) }) { discard(tie) }
        for link in kept.book.links.values { discard(Box(link.secret, .hello), Box(link.secret, .answer)) }
        for yes in kept.yeses.values { discard(Box(yes.to.link, .answer)) }
    }

    /// Whoever has said yes to a link of yours is a friend now. A link is good for one yes, whoever it's from.
    private func welcome(_ found: Post.Found) {
        for (id, link) in kept.book.links {
            let hello = Box(link.secret, .hello), answer = Box(link.secret, .answer); guard found.asked.contains(answer.at) else { continue }
            // Neither letter is there, so it has had its week.
            guard let letter = found.letters[answer.at] else { if found.letters[hello.at] == nil { kept.book.end([id], days.today) }; continue }
            // One that can't be opened may be for a key that only another device of yours has so far.
            guard let (key, said) = own.lazy.compactMap({ one in answer.answered(letter.bytes, link: link.secret, to: one.key).flatMap { Hello($0, 1) }.map { (one.key, $0) } }).first else { continue }
            discard(hello, answer); let print = Box.print(of: said.key)
            // Somebody you've blocked doesn't get in by a link you gave to somebody else, and isn't told so.
            guard !kept.keys.contains(print), !kept.book.isBlocked(print), let agreed = try? Box.agreed(key, said.key) else { kept.book.end([id], days.today); continue }
            kept.book.links[id] = nil
            kept.book.friends[id] = Book.Tie(maker: true, name: said.name, picture: said.picture, print: print, secret: Box.shared(agreed, link: link.secret, maker: key.open, guest: said.key), since: days.today)
        }
    }
    private func tie(_ yes: Kept.Yes) throws -> Book.Tie {
        guard let one = own.first(where: { $0.key.open == yes.key }) else { throw NotDone() }
        let from = yes.to.from, secret = Box.shared(try Box.agreed(one.key, from.key), link: yes.to.link, maker: from.key, guest: yes.key)
        return Book.Tie(maker: false, name: from.name, picture: from.picture, print: yes.to.id, secret: secret, since: days.today)
    }
    /// A yes that nobody answered for. Either it did get there, and then it counts, because it's what you wanted, or it never will.
    private func settleYeses(_ found: Post.Found) {
        for (id, yes) in kept.yeses {
            guard let tie = try? tie(yes), kept.book.gone[id] == nil else { kept.yeses[id] = nil; continue }
            let answer = Box(yes.to.link, .answer), theirs = Self.boxes(tie).theirs; guard found.asked.contains(answer.at), found.asked.contains(theirs.at) else { continue }
            var isThere = found.letters[answer.at]?.bytes == yes.letter; if case .text = lying(in: theirs, found) { isThere = true }
            if isThere { befriend(id, tie, yes.to.link) } else { kept.yeses[id] = nil }
        }
        // Somebody else was faster with these, or they've had their week.
        kept.invitations.removeAll { one in let hello = Box(one.link, .hello); return found.asked.contains(hello.at) && found.letters[hello.at].flatMap { hello.opened($0.bytes, 1) } == nil }
    }
    private func befriend(_ id: String, _ tie: Book.Tie, _ link: Data) {
        kept.book.friends[id] = kept.book.friends[id] ?? tie; kept.yeses[id] = nil; kept.invitations.removeAll { $0.id == tie.print }; discard(Box(link, .hello))
    }
    /// What friends show you, and what they have from you.
    private func receive(_ found: Post.Found) {
        for (id, tie) in kept.book.friends {
            let (yours, theirs) = Self.boxes(tie)
            if found.asked.contains(theirs.at) { switch lying(in: theirs, found) {
            case .text(let text, let n):
                kept.silent.remove(id); kept.seen[theirs.at.base64url] = n; kept.unsure[theirs.at.base64url] = nil
                if var said = Shown(text, n) { said.name = said.name ?? kept.theirs[id]?.name; kept.theirs[id] = said }
            case .older: break
            case .nothing where kept.unsure[theirs.at.base64url] == Kept.emptied: break
            case .nothing, .strange: kept.silent.insert(id); if let was = kept.theirs[id] { kept.theirs[id] = Shown(name: was.name, picture: was.picture) }
            } }
            if case .text(let text, let n) = lying(in: yours, found), !isUnsure(yours, found), let said = Shown(text, n) { kept.yours[id] = said; kept.seen[yours.at.base64url] = n }
        }
    }

    // MARK: Leaving word

    /// Leaves your other devices a note with all of this, unless the one that's there already says so. False when one of them was faster.
    private func note(_ book: Book, _ found: Post.Found) async throws -> Bool {
        let book = book.tidied(), line = say("Left a note only your own devices can open: who your friends are, and the walks you've shown them")
        return try await leave(own.compactMap { one in
            if case .text(let text, let n) = lying(in: one.box, found), !isUnsure(one.box, found), isFresh(one.box), Book(text, n)?.tidied() == book { return nil }
            return book == Book() && found.letters[one.box.at] == nil ? nil : try letter(book, in: one.box, found, line)
        })
    }
    /// Leaves these friends the letters they should have, unless that's what's there. False when another device of yours was faster.
    private func tell(_ ids: [String], _ next: Kept, _ found: Post.Found) async throws -> Bool {
        guard next.book.me != nil else { return true }; let days = days
        return try await leave(ids.compactMap { id in
            guard let tie = next.book.friends[id], canReach(tie, found) else { return nil }; let box = Self.boxes(tie).yours, should = next.shown(to: id, days)
            if case .text(let text, let n) = lying(in: box, found), isFresh(box), Shown(text, n)?.now(days) == should { return nil }
            return try letter(should, in: box, found, Self.line(should, to: kept.theirs[id]?.name ?? tie.name))
        })
    }
    /// Both of you have the word to your box, so a friend could put something there that isn't a letter, or a number nothing comes after. That only keeps them from hearing of you, and it mustn't keep your other friends from it.
    private func canReach(_ tie: Book.Tie, _ found: Post.Found) -> Bool {
        let box = Self.boxes(tie).yours; if case .strange = lying(in: box, found) { return false }
        return max(found.letters[box.at]?.n ?? 0, kept.seen[box.at.base64url] ?? 0) < Post.highest
    }
    /// What the receipt says of a letter.
    static func line(_ letter: Shown, to name: String) -> String {
        var all = [say("your name"), say("your picture")]
        if !letter.walks.isEmpty { all.append(letter.walks.count == 1 ? say("1 walk") : say("\(letter.walks.count) walks")) }
        if !letter.sweet.isEmpty { all.append(say("what you said sweet to")) }
        if !letter.along.isEmpty { all.append(say("what you've asked them along to, where and when")) } else if letter.asked != nil { all.append(say("that you'd like them along")) }
        if !letter.answers.isEmpty { all.append(say("whether you're in")) }
        return say("Left a letter only \(name) can open: \(all.joined(separator: ", "))")
    }
    /// And what it says of a knock.
    static func line(_ news: Knock.News, to name: String) -> String {
        let what = switch news { case .asks: say("what, where and when"); case .moved: say("the new place or time"); case .off: say("that it's called off"); case .isIn: say("that you're in"); case .cant: say("that you can't") }
        return say("Told \(name)'s phone, and only \(name) can read it: \(what)")
    }

    // MARK: Bells

    public func hears(as phone: PhoneName?) async { _ = try? await inTurn { try await self.heard(as: phone) } }
    private func heard(as phone: PhoneName?) async throws {
        // Whoever has no friends yet has no bell either, and then this is only remembered until the app is closed.
        if isKept { try ready() }; kept.phone = phone; if !own.isEmpty { save(); await hang() }
    }
    /// Sees to it that every friend can ring this phone for as long as it may show anything, and not any longer. Whatever doesn't work now works the next time.
    private func hang() async {
        let hung = Dictionary((kept.hung ?? []).map { ($0.bell, $0) }) { $1 }, bells = kept.book.friends.map { id, tie in (bell: Self.bells(tie).here, name: kept.theirs[id]?.name ?? tie.name) }.sorted { $0.name < $1.name }
        // Apple may call a phone something else one day, and then nobody rings it by the old name.
        let old = bells.compactMap { one in hung[one.bell.at.base64url].flatMap { $0.phone == kept.phone ? nil : (bell: one.bell, phone: $0.phone, line: say("\(one.name)'s phone can't ring yours any more")) } }
        func forget(_ gone: [Box]) { kept.hung?.removeAll { one in gone.contains { $0.at.base64url == one.bell } } }
        if !old.isEmpty { forget(await post.takeDown(old)) }
        if let phone = kept.phone {
            // The server throws a phone away after 60 days, so once a week is more than enough.
            let due = bells.filter { one in hung[one.bell.at.base64url].map { $0.phone != phone || !(0..<7).contains(today - $0.day) } ?? true }.map { (bell: $0.bell, line: say("Let \($0.name)'s phone ring this one")) }
            if !due.isEmpty { let there = await post.hang(phone, on: due); forget(there); kept.hung = (kept.hung ?? []) + there.map { Kept.Hung(bell: $0.at.base64url, phone: phone, day: today) } }
        }
        save()
    }
    /// The letter is there, and it says everything. A knock only says it sooner, so nothing goes wrong without one.
    private func knock(_ news: Knock.News, _ along: Along, to id: Friend.ID) async -> Friends {
        if let tie = kept.tie(with: id) { kept.owe(news, along, in: tie); save(); await ring() }
        return kept.friends(days)
    }
    /// Rings for everything a friend's phone hasn't been told yet. When there's no answer it's tried again at the next look, three times in all, because it may have rung there each time.
    private func ring() async {
        // Put together first and written down after that: nothing may be read while it's being changed.
        let left = kept.rings?.filter { $0.along.meet > now() && ($0.hasRung != nil || kept.isStillSo($0)) }; kept.rings = left
        for one in kept.rings ?? [] where one.hasRung == nil {
            guard let tie = kept.book.friends[one.tie] else { continue }
            let bell = Self.bells(tie).there, about = bell.about(one.along.id), name = kept.theirs[one.tie]?.name ?? tie.name; var said = one; said.tries += 1
            if let knock = try? bell.knock(Knock(one.news, one.along).text(1), about: about), let hasRung = try? await post.ring(bell, about: about, knock, Self.line(one.news, to: name)) { said.hasRung = hasRung } else if said.tries == 3 { said.hasRung = false }
            if let i = kept.rings?.firstIndex(of: one) { kept.rings?[i] = said }
        }
        save()
    }
    public func knockers() async -> [Knocker]? { try? await inTurn { try await self.whoKnocks() } }
    private func whoKnocks() throws -> [Knocker] {
        guard isKept else { return [] }; try ready()
        return kept.book.friends.sorted { $0.key < $1.key }.map { Knocker(name: kept.theirs[$0]?.name ?? $1.name, key: Self.bells($1).here.key) }
    }
    public func whose(about: String?, knock: String?) async -> Friend.ID? { try? await inTurn { try await self.rang(about, knock) } }
    private func rang(_ about: String?, _ knock: String?) throws -> Friend.ID? {
        guard isKept, let about = about.flatMap({ Data(base64url: $0, count: 16) }), let knock = knock.flatMap({ Data(base64url: $0, count: Box.knocked) }) else { return nil }; try ready()
        return kept.book.friends.values.first { Box.heard(knock, about: about, with: Self.bells($0).here.key) != nil }?.print
    }

    /// Reads what's there, changes it and leaves it, until no other device of yours gets in between. Friends come first and your own note last, so if it breaks off, the next look puts back whatever got through.
    /// With `mustReach` it's about one friend, and it hasn't happened when there's no way to them.
    private func change(_ whose: (Book) -> [String], mustReach: Bool = false, _ turn: (inout Book, inout [String: Shown], Days) throws -> Void) async throws -> Friends {
        func yours() -> [Data] { whose(kept.book).compactMap { kept.book.friends[$0].map { Self.boxes($0).yours.at } } }
        for _ in 0..<5 {
            try ready(); var found = Post.Found(), next = own.map(\.box.at) + yours()
            while !next.isEmpty { found.add(try await post.read(next, say("Looked at what your friends have from you"))); take(found); next = yours().filter { !found.asked.contains($0) } }
            receive(found); save()
            let reached = whose(kept.book).filter { kept.book.friends[$0].map { canReach($0, found) } ?? false }
            // Another device of yours may have ended it while this one was looking.
            guard !own.isEmpty, !mustReach || !reached.isEmpty else { throw NotDone() }
            let days = days; var then = kept, letters = Dictionary(uniqueKeysWithValues: reached.map { ($0, kept.shown(to: $0, days)) })
            try turn(&then.book, &letters, days); then.book = then.book.tidied(); then.yours.merge(letters) { $1 }
            guard try await tell(reached, then, found) else { continue }
            if then.book != kept.book { guard try await note(then.book, found) else { continue } }
            kept.book = then.book; for id in reached { kept.yours[id] = then.shown(to: id, days) }
            settle(); return kept.friends(days)
        }
        throw NotDone()
    }

    // MARK: Looking

    private func looked() async throws -> Friends {
        try ready(); guard !own.isEmpty else { await clearUp(); return kept.friends(days) }
        var found = Post.Found(), next = everywhere()
        // What comes back can lead to more: somebody has said yes, or another device of yours knows somebody this one doesn't.
        while !next.isEmpty {
            found.add(try await post.read(next, say("Looked for letters from your friends")))
            take(found); welcome(found); settleYeses(found); next = everywhere().filter { !found.asked.contains($0) }
        }
        receive(found); endDoubles(); save(); await catchUp(Array(kept.book.friends.keys), found); return kept.friends(days)
    }
    /// Somebody who removed you and came back with another link has left the old friendship behind. Once that has been silent for a week there's no need for it.
    private func endDoubles() {
        for (id, tie) in kept.book.friends where kept.silent.contains(id) && days.ago(tie.since) ?? 99 > 7 {
            guard kept.tie(with: tie.print) != id else { continue }
            discard(tie); kept.book.end([id], days.today)
        }
    }
    /// Puts right whatever isn't the way it should be, your own note first. What doesn't work now works the next time, and nobody has to hear about it.
    private func catchUp(_ ids: [String], _ found: Post.Found) async {
        defer { save() }
        do { guard try await note(kept.book, found), try await tell(ids, kept, found) else { return } } catch { return }
        settle()
        // Only now: somebody whose yes was never answered for finds out by the letter that took its place.
        await clearUp(); await hang(); await ring()
    }
    private func finished() async {
        guard isKept else { return }
        do { try ready() } catch { return }
        // Somebody with friends has a look for that, which knows what has to come first.
        if own.isEmpty { await clearUp() }
    }
    /// Empties what nobody needs any more. What couldn't be reached waits for the next time.
    private func clearUp() async {
        guard !left.isEmpty else { return }; defer { save() }; left.removeAll { today - $0.day > Post.days.friends }
        let done = await post.clear(left.map { ($0, $0.isBell == true ? say("Took down a bell nobody may ring any more") : $0.last == nil ? say("Emptied a box nobody needs any more") : say("Left word for your other devices that all of it is forgotten")) }).filter { $1 != .no }.map(\.0)
        left.removeAll(where: done.contains)
    }

    // MARK: Becoming friends

    /// Yours if it can still be used, says who you are now and has a few days left. Otherwise a new one.
    private func linked() async throws -> URL {
        func newest() -> Book.Link? { let days = days; return kept.book.links.values.filter { $0.turn == kept.book.me?.turn && days.ago($0.day) ?? 9 < 4 }.max { ($0.day, $0.secret.base64url) < ($1.day, $1.secret.base64url) } }
        func ats(_ link: Book.Link) -> [Data] { [Box(link.secret, .hello).at, Box(link.secret, .answer).at] }
        var fresh: Data?; let line = say("Looked if anybody has used your link yet")
        for _ in 0..<5 {
            try ready(); guard !own.isEmpty else { throw NotDone() }
            var found = try await post.read(own.map(\.box.at) + (newest().map(ats) ?? []), line); take(found)
            if let link = newest(), !found.asked.isSuperset(of: ats(link)) { found.add(try await post.read(ats(link), line)) }
            save(); guard let me = kept.book.me, let key = own.first?.key.open else { throw NotDone() }
            if let link = newest(), case .text = lying(in: Box(link.secret, .hello), found), found.letters[ats(link)[1]] == nil { return url(link.secret) }
            guard kept.book.friends.count < Book.friendsAtMost else { throw NotDone(.full) }
            // The letter first: a link without one would lead nowhere.
            let secret = fresh ?? SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }, hello = Box(secret, .hello)
            if fresh == nil {
                let text = try Hello(name: me.name, picture: me.picture, key: key).text(1)
                guard try await post.leave(Post.Sent(hello.sealed(text, 1), 1, in: hello, days: Post.days.link, say("Left a letter for whoever opens your link: your name and your picture"))) == .written else { throw NotDone() }
                fresh = secret
            }
            var book = kept.book; book.links[Box.name(of: secret)] = Book.Link(day: days.today, secret: secret, turn: me.turn)
            let old = book.links.sorted { ($0.value.day, $0.value.turn) < ($1.value.day, $1.value.turn) }.prefix(max(0, book.links.count - Book.linksAtMost)); book.end(old.map(\.key), days.today)
            guard try await note(book, found) else { continue }
            for (_, link) in old { discard(Box(link.secret, .hello), Box(link.secret, .answer)) }
            kept.book = book; settle(); return url(secret)
        }
        throw NotDone()
    }
    private func url(_ secret: Data) -> URL { URL(string: "\(page.absoluteString)#\(secret.base64url)")! }

    private func opened(_ link: URL) async throws -> Friends {
        guard let secret = Friends.secret(in: link) else { throw NotDone(.usedUp) }; try ready()
        let hello = Box(secret, .hello); var found = try await post.read(own.map(\.box.at) + [hello.at], say("Looked who a friend's link is from")); take(found); save()
        guard kept.book.links[Box.name(of: secret)] == nil else { throw NotDone(.yours) }
        guard let letter = found.letters[hello.at], let from = hello.opened(letter.bytes, 1).flatMap({ Hello($0, 1) }) else { throw NotDone(.usedUp) }
        let print = Box.print(of: from.key); guard !kept.keys.contains(print) else { throw NotDone(.yours) }
        // To somebody you've blocked nothing says so, and to you their link looks used.
        guard !kept.book.isBlocked(print) else { throw NotDone(.usedUp) }
        // Somebody who's a friend already is just that. When there's nothing from them any more, they may want to start again.
        let ties = kept.book.ties(with: print).flatMap { let (yours, theirs) = Self.boxes(kept.book.friends[$0]!); return [yours.at, theirs.at] }
        if !ties.isEmpty { found.add(try await post.read(ties, say("Looked for letters from your friends"))); receive(found) }
        if kept.tie(with: print).map(kept.silent.contains) ?? true {
            // What's on this phone is sealed with your key, and a friend's link is a reason to have one.
            try await begin(); kept.invitations.removeAll { $0.id == print }
            kept.invitations = Array(([Kept.Invitation(id: print, link: secret, from: from)] + kept.invitations).prefix(10))
        }
        save(); var all = kept.friends(days); all.from = print; return all
    }
    private func befriended(_ id: Friend.ID) async throws -> Friends {
        try await begin(); guard let to = kept.invitations.first(where: { $0.id == id }) else { throw NotDone() }
        let name = Box.name(of: to.link), hello = Box(to.link, .hello), answer = Box(to.link, .answer)
        let found = try await post.read(own.map(\.box.at) + [hello.at, answer.at], say("Looked if \(to.from.name)'s link still works")); take(found); save()
        guard let me = kept.book.me, let key = own.first?.key.open else { throw NotDone() }
        func usedUp() -> NotDone { kept.invitations.removeAll { $0.id == id }; kept.yeses[name] = nil; save(); return NotDone(.usedUp) }
        guard !kept.book.isBlocked(id) else { throw usedUp() }
        // Another device of yours may have said it already.
        if kept.book.friends[name] == nil {
            guard kept.book.friends.count < Book.friendsAtMost else { throw NotDone(.full) }
            if kept.yeses[name] == nil {
                guard let letter = found.letters[hello.at], hello.opened(letter.bytes, 1) != nil, found.letters[answer.at] == nil else { throw usedUp() }
                let text = try Hello(name: me.name, picture: me.picture, key: key).text(1)
                kept.yeses[name] = Kept.Yes(to: to, key: key, letter: try answer.answer(text, link: to.link, to: to.from.key, once: ring.once()))
            }
            // It's written down here before it goes out. If the answer gets lost, the very same letter goes out again, and that's as good as once.
            save(); let yes = kept.yeses[name]!, line = say("Left a yes only \(to.from.name) can open: your name and your picture")
            guard try await post.leave(Post.Sent(yes.letter, 1, in: answer, days: Post.days.link, line)) == .written, let tie = try? tie(yes) else { throw usedUp() }
            befriend(name, tie, to.link)
        } else { kept.invitations.removeAll { $0.id == id } }
        save(); await catchUp([name], found); return kept.friends(days)
    }

    // MARK: Parting

    /// Both boxes are emptied before anything else, so when this returns there's nothing left to see for either of you. Nobody is told: it looks as if there was nothing new.
    /// Somebody who has only given you their link can be blocked, too. There are no boxes with them yet, and it's written down for your other devices all the same.
    private func parted(from id: Friend.ID, isBlocked: Bool) async throws -> Friends {
        try ready(); let all = kept.friends(days); guard let who = all.friend(id) ?? (isBlocked ? all.invitations.first { $0.id == id } : nil) else { throw NotDone() }
        for _ in 0..<5 {
            let found = try await post.read(own.map(\.box.at), say("Looked at what your other devices know about your friends")); take(found); save()
            var book = kept.book; let ids = book.ties(with: id)
            if isBlocked, !book.isBlocked(id) {
                guard book.blocked.values.count(where: Book.isBlocked) < Book.blockedAtMost else { throw NotDone(.full) }
                book.blocked[id] = Book.Name(name: who.name, picture: who.picture, turn: (book.blocked[id]?.turn ?? 0) + 1)
            }
            let boxes = ids.flatMap { tie -> [(OnFile.Leftover, String)] in
                let (yours, theirs) = Self.boxes(book.friends[tie]!), bell = Self.bells(book.friends[tie]!).here
                return [(OnFile.Leftover(at: bell.at, word: bell.word, day: today, isBell: true), say("\(who.name)'s phone can't ring yours any more")),
                        (leftover(yours), say("Emptied the box with your letter to \(who.name)")), (leftover(theirs), say("Emptied the box with \(who.name)'s letter to you"))]
            }
            // If this breaks off nothing has happened, and then what they showed you is still there, although their letter isn't until they look again.
            for tie in ids { kept.unsure[Self.boxes(book.friends[tie]!).theirs.at.base64url] = Kept.emptied; kept.hung?.removeAll { $0.bell == Self.bells(book.friends[tie]!).here.at.base64url } }; save()
            let cleared = await post.clear(boxes); guard !cleared.contains(where: { $1 == .no }) else { throw NotDone() }
            book.end(ids, days.today); guard try await note(book, found) else { continue }
            // Somebody with a changed app can put a word of their own on a box, and mustn't stay your friend by that. It's tried once more later, in case it was something else.
            for (one, said) in cleared where said == .notOurs { left.append(one) }
            kept.book = book; kept.invitations.removeAll { isBlocked && $0.id == id }; settle(); return kept.friends(days)
        }
        throw NotDone()
    }
    /// It's over on this phone before anybody is asked: the keys are gone and so is the file. What's left are boxes to empty, and a last word for your other devices that nothing can come after, because it has the highest number there is.
    private func overWith() async {
        read(); guard isOver else { return }
        guard isKept || (try? ring.keys())?.isEmpty != true else { isOver = false; return }
        // As long as the keychain doesn't answer, nobody can throw the keys away, so it stays written down.
        do { try ready() } catch { return }
        let was = own; var last = Book(); last.over = true
        discardAll(); for one in was { try? ring.lose(one.key) }
        for one in was { if let word = try? one.box.sealed(last.text(Post.highest), Post.highest) { left.append(leftover(one.box, last: word)) } }
        own = []; kept = Kept(); isOver = false; save(); guard !was.isEmpty else { return }
        // Another device of yours may have made friends this one never heard of.
        if let found = try? await post.read(was.map(\.box.at), say("Looked at what your other devices know about your friends")) {
            for one in was { if let letter = found.letters[one.box.at], let text = one.box.opened(letter.bytes, letter.n), let book = Book(text, letter.n) { kept.book = kept.book.joined(with: book) } }
            discardAll(); kept = Kept(); save()
        }
        await clearUp()
    }
}
#endif

extension Friends {
    /// What makes a link one: 32 bytes after the #. Nil for anything else, such as a link that was cut short on the way.
    static func secret(in link: URL) -> Data? { link.fragment(percentEncoded: true).flatMap { Data(base64url: $0, count: 32) } }
    /// Whether an address that opened the app is a friend's link. Whether that one still works is another question.
    public static func isLink(_ url: URL) -> Bool {
        let parts = URLComponents(url: url, resolvingAgainstBaseURL: false), scheme = parts?.scheme?.lowercased() ?? ""
        return scheme == "sweetwalk" ? parts?.host?.lowercased() == "friend" : ["https", "http"].contains(scheme) && parts?.path == "/friend"
    }
}
