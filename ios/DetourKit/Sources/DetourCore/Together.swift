import Foundation

// A walk with a friend who has the app as well. `Along.swift` is what goes to them, `Letters.swift` takes it there, and this is what the plan knows about it.
// Nothing here talks to anybody. And a friend never hears what a tap with their name on it hasn't said: `ask`, `tell`, `join` and `reply` are those taps, and no other step ever changes a `word`.

/// A friend and a walk: one of yours that they're asked along to, or one of theirs that they've asked you to.
public struct Together: Codable, Hashable, Identifiable, Sendable {
    /// Which invitation it is.
    public internal(set) var id: Along.ID
    public let friend: Friend.ID
    /// What they were called the last time anybody looked.
    public internal(set) var name: String
    /// The walk on this phone that it's about. Nil when there's none, because it's too far or because you can't.
    public internal(set) var plan: Outing.ID?
    /// They asked, and you were asked.
    public let isTheirs: Bool
    /// The last thing a tap has told them. Nil while they've only been picked, and then they don't know of anything.
    public internal(set) var word: Word?
    public internal(set) var state = State.picked
    /// The time a walk to one of theirs goes by.
    var meet: Date?
    /// They can't, and somebody else was asked after that. So the plan is about those now.
    var isReplaced: Bool?

    public enum Word: Codable, Hashable, Sendable { case asks(Along), off(Along), says(Along.Answer) }
    /// How far that has got. Nobody ever hears that somebody has seen something and not answered.
    public enum State: String, Codable, Sendable {
        /// Picked, and nobody has told them anything.
        case picked
        /// Said here, and it hasn't got to them yet.
        case waiting
        /// It's in the letter, so they see it when they open the app. With `told` their phone has said so as well.
        case asked, told
        case isIn, cant
        /// One of theirs that's at another time or place by now, and either's that was called off.
        case moved, off
        /// They aren't a friend in here any more, while others still come along. They haven't been told anything since.
        case gone
    }

    /// Whoever comes after "with" in what somebody typed: "coffee with Maya".
    static func named(in words: String) -> String? {
        let all = words.split(whereSeparator: \.isWhitespace).map(String.init)
        guard let i = all.firstIndex(where: { ["with", "con"].contains($0.lowercased()) }), i + 1 < all.count else { return nil }
        return all[(i + 1)...].joined(separator: " ")
    }
}

// MARK: - Who that is

extension Friends {
    /// Who somebody means by the name they typed.
    public enum Meant: Hashable, Sendable {
        /// Nobody who's a friend in here. They're asked the way it always worked, with the sign.
        case nobody
        case one(Friend)
        /// More than one goes by that name, or it's "a friend" and any of them would do. Nobody guesses, so they're asked which.
        case some([Friend])
    }
    /// "Maya", "maya", "with Maya" and "my friend Maya" are all her.
    public func meant(by words: String?) -> Meant {
        guard let words, !people.isEmpty else { return .nobody }
        // Whoever is called Maya Lin goes by Maya, too. Only the other way round it could be somebody else.
        func called(_ said: [String]) -> [Friend] { said.isEmpty ? [] : people.filter { Gist.words($0.name).starts(with: said) } }
        let who = Together.named(in: words) ?? words, whole = called(Gist.words(who))
        let said = Gist.first(who).split { ",&+".contains($0) }.flatMap { Gist.words(String($0)).split { ["and", "y", "e"].contains($0) } }
        let some = whole.isEmpty ? said.flatMap { called($0.filter { !Gist.small.contains($0) && !Typed.people.contains($0) && !["old", "best", "dear"].contains($0) }) } : whole
        let found = people.filter(some.contains)
        if found.isEmpty { return Gist.words(who).contains(where: Self.anybody.contains) ? .some(people) : .nobody }
        return found.count == 1 ? .one(found[0]) : .some(found)
    }
    private static let anybody: Set<String> = ["friend", "friends", "buddy", "buddies", "pal", "pals", "mate", "mates", "group", "someone", "somebody", "amigo", "amiga", "amigos", "amigas", "grupo", "alguien"]
}

extension Outing {
    /// The same walk with this friend in it, by the name they go by in here. They take the place of whoever was.
    func with(_ who: String) -> Outing {
        var o = self; guard want.kind != .person else { o.want.words = who; o.company = nil; return o }
        // "Coffee with Maya" is coffee, with Maya. Fish with chili stays what it is.
        let named = Together.named(in: want.words).map(Gist.words) ?? []
        if !named.isEmpty, ([who] + Words.apart(who)).contains(where: { Gist.words($0).starts(with: named) }) || named.contains(where: Typed.people.contains) { o.want.words = Gist.alone(want.words) }
        o.called = called.map(Gist.alone)
        o.company = who; return o
    }
    /// What a friend is asked along to: what for, the place, and when they'd meet there. Where this walk begins isn't in it, nor how long it takes from there.
    func along(_ id: Along.ID, _ calendar: Calendar) -> Along {
        let minute = (arrive.timeIntervalSince1970 / 60).rounded(.up) * 60
        return Along(id: id, what: want.kind == .person ? nil : Gist.alone(words), place: spot.name, at: spot.at, meet: Date(timeIntervalSince1970: minute), zone: calendar.timeZone.identifier)
    }
}

extension Stall {
    public var together: [Together] { mates ?? [] }
    /// Everybody who's in on this one, or was asked to be, by the last tap that asked anybody.
    public func mates(on o: Outing) -> [Together] { mates(of: o.id) }
    private func mates(of plan: Outing.ID) -> [Together] { together.filter { $0.plan == plan && $0.isReplaced != true } }
    /// The one who says the most about how it stands: somebody who has been asked and hasn't said no, if there is one.
    public func mate(on o: Outing) -> Together? { let all = mates(on: o); return all.last { $0.word != nil && $0.state != .cant } ?? all.last { $0.word != nil } ?? all.last }
    /// Which friend this one is with: whoever was picked for it, or else whoever goes by the name they typed.
    public func meant(on o: Outing, _ friends: Friends?) -> Friends.Meant {
        guard let friends, isPractice != true, !isHeldBack else { return .nobody }
        if let one = mate(on: o) { return friends.friend(one.friend).map(Friends.Meant.one) ?? .nobody }
        return friends.meant(by: o.friend ?? Together.named(in: o.want.words))
    }
    /// Who a yes to this one asks along, so the button says so. It's nobody, too, when nobody can say which friend that would be.
    public func asks(on o: Outing, _ friends: Friends?, now: Date) -> [Friend] {
        guard let friends, !isHeldBack, hasRoom(on: o, now: now) else { return [] }
        let own = mates(on: o); if !own.isEmpty { return own.filter { $0.state != .cant }.compactMap { friends.friend($0.friend) } }
        let ticked = ticked(for: o, friends); if !ticked.isEmpty { return ticked }
        // The names of everybody who came along are on the walk, so it's clear who that was when it's back on after all.
        return switch meant(on: o, friends) { case .one(let who): [who]; case .some(let all) where Words.isAll(all.map(\.name), in: o.friend): all; case .some, .nobody: [] }
    }
    /// Whether anybody can still be asked along: nobody has been yet, or none of those who were can. Once it's time to be there it's too late for that.
    public func hasRoom(on o: Outing, now: Date) -> Bool { isPractice != true && o.asOf(now).arrive > now && mates(on: o).allSatisfy { !$0.isTheirs && ($0.word == nil || $0.state == .cant) } }
    /// Who'd hear of it if this was off, because they go by it.
    public func counts(on o: Outing, now: Date) -> [Together] {
        mates(on: o).filter { one in
            switch one.word { case .asks(let along)?: along.meet > now && one.state != .cant; case .says(let said)?: said.isIn && said.meet > now && one.state != .off; default: false }
        }
    }
    /// The walk that's on: a plan, also while something's in its way, or the one they're out on.
    private var walk: Outing? { if case .walking(let o, _) = phase { o } else { plan } }
    mutating func change(_ id: Outing.ID?, _ how: (Outing) -> Outing) {
        if let o = current, o.id == id { phase = phase.with(how(o)) } else if let i = alternatives?.firstIndex(where: { $0.id == id }) { alternatives![i] = how(alternatives![i]) }
        if let o = storm?.plan, o.id == id { storm!.plan = how(o) }
        for i in upcoming.indices where upcoming[i].plan?.id == id { if let o = upcoming[i].plan { waiting![i].phase = upcoming[i].phase.with(how(o)); waiting![i].storm?.plan = how(o) } }
    }
    /// Every walk that's on: what's planned, and the one they're out on.
    private var walks: [Outing] { [walk].compactMap(\.self) + upcoming.compactMap(\.plan) }

    // MARK: Yours

    /// They've picked somebody for what's up. Nobody is told by that. The yes to it is what asks them, and it says so.
    public mutating func bring(_ who: Friend, on id: Outing.ID) {
        guard !isHeldBack, case .offer(let lead) = phase, ([lead] + others).contains(where: { $0.id == id }) else { return }
        change(id) { $0.with(who.name) }
        mates = together.filter { $0.plan != id || $0.word != nil } + [Together(id: Along.newID(), friend: who.id, name: who.name, plan: id, isTheirs: false)]
    }
    /// A tap with their name on it asks them along to the walk that's on, the way it is now. What they were asked to before has moved here, so they hear that and not of a second one. Another walk that's still planned is one of its own, and they stay asked to that.
    public mutating func ask(_ who: Friend, now: Date, calendar: Calendar) { ask([who], now: now, calendar: calendar) }
    /// With several names on it the same tap asks each of them, with an invitation of their own. Nobody reads there who else was asked.
    public mutating func ask(_ all: [Friend], now: Date, calendar: Calendar) {
        guard !all.isEmpty, !isHeldBack, let was = walk, hasRoom(on: was, now: now) else { return }
        change(was.id) { $0.with(Words.names(all.map(\.name))) }; guard let o = walk?.asOf(now) else { return }
        // Whoever was only picked gives way to them, and whoever can't has nothing more to do with it.
        var left = together.filter { $0.plan != o.id || $0.word != nil }; for i in left.indices where left[i].plan == o.id { left[i].isReplaced = true }
        for who in all {
            let old = left.last { one in if case .asks(let along)? = one.word { one.friend == who.id && along.meet > now && (one.plan == o.id || !walks.contains { $0.id == one.plan }) } else { false } }
            let along = o.along(old?.id ?? Along.newID(), calendar)
            left = left.filter { $0.id != old?.id } + [Together(id: along.id, friend: who.id, name: who.name, plan: o.id, isTheirs: false, word: .asks(along), state: .waiting)]
        }
        mates = left
    }

    /// A friend who goes by something that isn't so any more, because a step that didn't name them has changed the walk. They hear of it by a tap of its own.
    public struct Loose: Hashable, Identifiable, Sendable {
        public let mate: Together
        /// The time they go by.
        public let meet: Date
        /// The place they go by, if it's at another one now.
        public let place: String?
        /// How it is now. Nil when it's off.
        public let now: Along?
        /// Whoever else was asked to the same walk and goes by the same thing. One tap has asked them, so one tells them, too.
        public internal(set) var also: [Together] = []
        public var id: Along.ID { mate.id }
        public var all: [Together] { [mate] + also }
    }
    public func loose(now: Date, calendar: Calendar) -> [Loose] {
        // While they're choosing nothing's settled, and the yes to the next one may well be what tells them.
        switch phase { case .offer, .looking: return []; default: break }
        return together.compactMap { one -> Loose? in
            // Whoever has been there has nothing left to tell.
            guard let word = one.word, !crate.contains(where: { $0.id == one.plan }) else { return nil }
            let o = walks.first { $0.id == one.plan }, new = o?.along(one.id, calendar)
            switch word {
            case .asks(let told):
                guard told.meet > now, one.state != .cant else { return nil }
                guard let new else { return Loose(mate: one, meet: told.meet, place: nil, now: nil) }
                // Off sooner than the plan said, they still meet when they said they would.
                if case .walking(let out, _) = phase, out.id == one.plan { return nil }
                return told.at == new.at && Along.isClose(told.meet, new.meet) ? nil : Loose(mate: one, meet: told.meet, place: told.at == new.at ? nil : told.place, now: new)
            // They know that it's off. When the walk comes back, its yes asks them once more.
            case .off: return nil
            // In, and there's no walk to it any more. Or they can't, and it has come back.
            case .says(let said): return said.meet > now && one.plan != nil && one.state != .off && said.isIn == (o == nil) ? Loose(mate: one, meet: said.meet, place: nil, now: new) : nil
            }
        }.reduce(into: []) { all, one in
            if !one.mate.isTheirs, let i = all.firstIndex(where: { !$0.mate.isTheirs && $0.mate.plan == one.mate.plan && $0.meet == one.meet && $0.place == one.place }) { all[i].also.append(one.mate) } else { all.append(one) }
        }
    }
    /// The tap that tells them how it is now.
    public mutating func tell(_ id: Along.ID, now: Date, calendar: Calendar) {
        guard loose(now: now, calendar: calendar).contains(where: { $0.all.contains { $0.id == id } }), let i = mates?.firstIndex(where: { $0.id == id }) else { return }
        guard let new = walks.first(where: { $0.id == mates![i].plan })?.along(id, calendar) else { return tellItsOff(id) }
        if case .says(let said)? = mates![i].word { mates![i].word = .says(.init(id: said.id, isIn: true, meet: said.meet, at: said.at)) } else { mates![i].word = .asks(new) }
        mates![i].state = .waiting
    }
    /// The tap that drops a plan and says so to whoever goes by it. It's called before the plan is gone.
    /// One of theirs still knows which walk it was, so when that comes back there's a way to say so. One of yours is over for them, and asking again is another one.
    public mutating func tellItsOff(_ id: Along.ID) {
        guard let i = mates?.firstIndex(where: { $0.id == id }) else { return }
        switch mates![i].word {
        case .asks(let told)?: mates![i].word = .off(told); mates![i].plan = nil
        case .says(let said)?: mates![i].word = .says(.init(id: said.id, isIn: false, meet: said.meet, at: said.at))
        case .off?, nil: return
        }
        mates![i].state = .waiting
    }
    /// Whoever was told last that nothing comes of it, and everybody who was asked to the same walk. The board that's up then says how far that has got.
    public func without(now: Date) -> [Together] {
        guard let last = together.last(where: { one in switch one.word { case .off(let told)?: told.meet > now; case .says(let said)?: !said.isIn && said.meet > now; case .asks?, nil: false } }) else { return [] }
        guard case .off(let told)? = last.word else { return [last] }
        let all = together.filter { if case .off(let other)? = $0.word { other.meet == told.meet && other.at == told.at } else { false } }
        // Somebody who was asked a second time and called off again is in there twice.
        return all.enumerated().filter { i, one in !all[(i + 1)...].contains { $0.friend == one.friend } }.map(\.element)
    }

    // MARK: Theirs

    /// What friends have asked and nobody has said anything to yet, or not since it moved. What's soonest comes first.
    public func questions(_ friends: Friends?, now: Date) -> [Invite] {
        guard let friends, isPractice != true, !isHeldBack else { return [] }
        return friends.asksYou.filter { one in
            guard one.isIn == nil, !one.along.isOff, one.along.meet > now, friends.friend(one.friend) != nil else { return false }
            // What's been said is only on its way.
            return !together.contains { if $0.isTheirs, case .says(let said)? = $0.word { said.isAbout(one.along) } else { false } }
        }
    }
    /// What they've said yes to without it being a plan here: it's too far to walk, or they were out when they said so.
    public func coming(_ friends: Friends?, now: Date) -> [Invite] {
        guard let friends else { return [] }
        return friends.asksYou.filter { one in one.isIn == true && !one.along.isOff && one.along.meet > now && friends.friend(one.friend) != nil && !together.contains { $0.id == one.id && ($0.plan != nil || $0.word.map { if case .says(let said) = $0 { !said.isIn } else { false } } ?? false) } }
    }
    /// Whether it can become the plan. Out on a walk there's no room for another one, and a guest signs in first.
    public var mayJoin: Bool { switch phase { case .walking, .paid: false; default: isPractice != true && !isHeldBack } }
    /// What a yes to one of theirs makes of it: a walk from where they are, leaving in time to be there when the friend is. `spot` is the place with how long it takes them. Nil once it's over.
    /// Whatever else they have on then goes with it, so the board can say so before anybody taps.
    public func trip(_ invite: Invite, of who: Friend, at spot: Spot, trail: Trail? = nil, busy: [DateInterval] = [], now: Date, calendar: Calendar) -> Outing? {
        let along = invite.along; guard !along.isOff, along.meet > now else { return nil }
        let want = along.what.flatMap { words in Want(Typed.again(words), Typed.guess(words)?.kind ?? .place) } ?? Want(who.name, .person), leave = max(now, along.meet - Double(spot.minutes) * 60)
        guard var o = want.map({ Outing(want: $0, company: $0.kind == .person ? nil : who.name, spot: spot, leave: along.meet, hour: nil) }) else { return nil }
        // It's still the same walk when only its time has moved, with everything they know about it. What's arranged for it was for the old time, though, so then it's another one.
        if let old = planned(together.first(where: { $0.id == along.id })?.plan), old.spot.at == spot.at, !isArranged(old) { o = old; o.spot.minutes = spot.minutes; o.spot.way = spot.way }
        o.trail = trail ?? o.trail; o = o.moved(to: leave, calendar); o.over = nil
        let on = (about(o.id) ?? self).landed(on: o, in: busy); o.over = on.isEmpty ? nil : on; return o
    }
    /// They're in on something a friend has asked them to, so it's a plan of their own, beside the ones they have. The walk they had to it before it moved goes for this one.
    @discardableResult public mutating func join(_ invite: Invite, of who: Friend, at spot: Spot, trail: Trail? = nil, insteadOf ids: Set<Outing.ID> = [], busy: [DateInterval] = [], now: Date, calendar: Calendar) -> Bool {
        guard mayJoin, let o = trip(invite, of: who, at: spot, trail: trail, busy: busy, now: now, calendar: calendar), makesRoom(for: o, insteadOf: ids, now: now) else { return false }
        if planned(o.id) != nil { show(o.id, now: now) } else { if let old = together.first(where: { $0.id == invite.id })?.plan { drop(old, now: now) }; if plan == nil { callOff() }; putAside(); letGo(of: run); run = nil }
        // What was up before was about something else, so there's no step back to it.
        letGoOfFormer(); ask = nil; wish = nil; untick(); settle(.going(o), now)
        mates = together.filter { $0.id != invite.id } + [Together(id: invite.id, friend: who.id, name: who.name, plan: o.id, isTheirs: true, word: .says(.init(true, to: invite.along)), state: .waiting, meet: invite.along.meet)]
        return true
    }
    /// What they say to one without making it their plan: that they can't, or that they're in although it's too far to walk.
    /// The walk they had to it, before it moved, goes with that. When something's arranged for that one it stays, because nobody lets go of an order without having read it.
    public mutating func reply(_ answer: Along.Answer, to friend: Friend.ID, _ name: String, now: Date) {
        let was = together.first { $0.id == answer.id }?.plan
        mates = together.filter { $0.id != answer.id } + [Together(id: answer.id, friend: friend, name: name, plan: answer.isIn ? nil : was, isTheirs: true, word: .says(answer), state: .waiting, meet: answer.meet)]
        if let plan, plan.id == was, !isArranged(plan) { changeOfPlan(now: now) } else if let was, let old = about(was), let it = old.plan, !old.isArranged(it) { drop(was, now: now) }
    }

    // MARK: Out and back

    /// What still has to go out: whatever a tap has said, and only what isn't in the letters yet. After the time to meet that's nothing.
    /// What was there once doesn't go out a second time. When the letters say something else after that, it was said on another device of theirs, and two of them would never stop correcting each other.
    public func toTell(_ friends: Friends, now: Date) -> [Deed] {
        together.compactMap { one in
            guard friends.friend(one.friend) != nil, isPractice != true, one.state == .waiting else { return nil }
            func isTheSame(_ invite: Invite) -> Bool { invite.friend == one.friend && invite.id == one.id }
            switch one.word {
            case .asks(let along)?: return along.meet > now && friends.asks.first(where: isTheSame)?.along.isSame(as: along) != true ? .askAlong(one.friend, along) : nil
            case .off(let along)?: return along.meet > now && friends.asks.contains(where: isTheSame) ? .callOff(one.friend, one.id) : nil
            case .says(let answer)?:
                guard answer.meet > now, let there = friends.asksYou.first(where: isTheSame), !there.along.isOff, answer.isAbout(there.along), there.isIn != answer.isIn else { return nil }
                return .reply(one.friend, answer)
            case nil: return nil
            }
        }
    }
    /// What the letters say by now. It changes what stands there about a friend, and never what a tap has said.
    public mutating func hear(_ friends: Friends, now: Date, calendar: Calendar) {
        checkTicks(friends)
        for one in together where friends.friend(one.friend) == nil { lose(one) }
        func along(_ plan: Outing.ID) -> [String] { mates(of: plan).filter { $0.state != .cant }.map(\.name) }
        let before = Dictionary(together.compactMap(\.plan).map { ($0, along($0)) }) { $1 }
        for one in together {
            guard let who = friends.friend(one.friend) else { continue }
            var new = one; new.name = who.name
            switch one.word {
            case .asks(let told)? where told.meet > now:
                let there = friends.asks.first { $0.friend == who.id && $0.id == one.id }, isKnown = one.state != .waiting
                // Moved or called off on another device of theirs, and that's newer than what was said here.
                if isKnown, let there, !there.along.isSame(as: told) { new.word = .asks(there.along) } else if isKnown, there == nil { new.word = .off(told); new.plan = nil; new.state = .off; break }
                if let there, isKnown || there.along.isSame(as: told) { new.state = there.isIn.map { $0 ? .isIn : .cant } ?? (there.hasRung ? .told : .asked) } else { new.state = .waiting }
            case .off(let told)? where told.meet > now: new.state = friends.asks.contains { $0.friend == who.id && $0.id == one.id } ? .waiting : .off
            case .says(let said)? where said.meet > now:
                // When it's gone from their letter nobody says why, so nothing's claimed about it.
                guard let there = friends.asksYou.first(where: { $0.friend == who.id && $0.id == one.id }) else { break }
                if there.along.isOff { new.state = .off; break }
                // Something else was said to it on another device of theirs, and that's newer. The walk here is still to the place it was to.
                var said = said; if one.state != .waiting, said.at.map({ $0 == there.along.at }) ?? true, let isIn = there.isIn, isIn != said.isIn || !said.isAbout(there.along) { said = .init(isIn, to: there.along); new.word = .says(said) }
                guard said.isAbout(there.along) else { new.state = .moved; break }
                new.state = there.isIn == said.isIn ? (said.isIn ? .isIn : .cant) : .waiting
                // A few minutes are nothing to ask about. The walk just goes by them.
                if said.isIn, let meet = one.meet, meet != there.along.meet, one.plan.flatMap(about).map({ if case .going = $0.phase { true } else { false } }) == true { change(one.plan) { $0.moved(to: max(now, $0.leave + there.along.meet.timeIntervalSince(meet)), calendar) }; new.meet = there.along.meet }
            default: break
            }
            if let i = mates?.firstIndex(where: { $0.id == one.id }) { mates![i] = new }
        }
        // The sign has the names of whoever comes along, by what they're called now. Whoever can't isn't on it any more, and nothing about the walk says that they came.
        for (plan, was) in before where !mates(of: plan).isEmpty {
            let now = along(plan); guard now != was else { continue }
            change(plan) { o in
                if now.isEmpty { var o = o; if Words.isAll(was, in: o.company) { o.company = nil }; return o }
                return was.isEmpty || Words.isAll(was, in: o.friend) ? o.with(Words.names(now)) : o
            }
        }
        // What's left is about a walk that's on or up, or about a time that's still to come.
        let up = Set(([current].compactMap(\.self) + plans + others).map(\.id))
        let left = together.filter { one in
            if let plan = one.plan, up.contains(plan) { return true }
            return switch one.word { case .asks(let along)?, .off(let along)?: along.meet > now; case .says(let said)?: said.meet > now; case nil: false }
        }
        mates = left.isEmpty ? nil : left
    }
    /// They aren't friends any more, so nothing goes out to them. The names on the plan stay, and it says that they have to be asked some other way. With nobody else on it that's what it says by itself.
    private mutating func lose(_ one: Together) {
        guard let plan = one.plan, !one.isTheirs, one.state != .cant, mates(of: plan).count > 1, let i = mates?.firstIndex(where: { $0.id == one.id }) else { mates?.removeAll { $0.id == one.id }; return }
        mates![i].word = nil; mates![i].state = .gone
    }
    /// Whether none of those who were asked along can come. Then nothing about the walk says that they did.
    func isWithout(_ o: Outing) -> Bool { let all = mates(on: o); return !all.isEmpty && all.allSatisfy { !$0.isTheirs && $0.state == .cant } }
}

extension Reach {
    /// How somebody could get to one place: on foot, or by bike if they ride. Empty when it's too far for either.
    public static func ways(to meters: Double, paying pay: Pay, within minutes: Int = farthest) -> [Way] { pay.ways.filter { meters <= Self.meters(in: minutes, $0) } }
    /// The same for whoever goes farther than most.
    static func ways(to meters: Double, for rules: Rules) -> [Way] { ways(to: meters, paying: rules.pay, within: farthest(for: rules)) }
}

// MARK: - In words

extension Words {
    /// The yes to a walk with a friend, or with several. It names both things it does, and everybody it asks.
    public func yes(_ o: Outing, asking who: [Friend]) -> String { let names = Self.names(who.map(\.name)); return o.goesNow ? say("Let's go, ask \(names)") : say("I'm in, ask \(names)") }
    /// The same yes without telling anybody.
    public func yes(_ o: Outing, notAsking who: [Friend]) -> String {
        guard let one = who.first, who.count == 1 else { return o.goesNow ? say("Let's go, they know") : say("I'm in, they know") }
        return o.goesNow ? say("Let's go, \(one.name) knows") : say("I'm in, \(one.name) knows")
    }

    /// What's known of whoever comes along. When it isn't clear that somebody was told, it doesn't say so.
    public func together(_ one: Together) -> String {
        switch one.state {
        case .picked: say("\(one.name) hasn't been asked yet.")
        case .waiting: say("\(one.name) doesn't know yet. That goes out once there's a connection.")
        case .asked: say("\(one.name) sees it when they open the app.")
        case .told: say("Asked \(one.name).")
        case .isIn: one.isTheirs ? say("\(one.name) knows you're in.") : say("\(one.name)'s in.")
        case .cant: one.isTheirs ? say("\(one.name) knows you can't.") : say("\(one.name) can't.")
        case .moved: say("\(one.name) moved it.")
        case .off: one.isTheirs ? say("\(one.name) called it off.") : say("\(one.name) knows it's off.")
        case .gone: say("You ask \(one.name) yourself, with the sign.")
        }
    }
    /// The same for several: a sentence for all it's the same with. Who's in comes first.
    public func together(_ all: [Together]) -> [String] {
        [Together.State.isIn, .told, .asked, .waiting, .picked, .cant, .moved, .off, .gone].flatMap { state -> [String] in
            let some = all.filter { $0.state == state }; guard some.count > 1, !some.contains(where: \.isTheirs), let said = several(Self.names(some.map(\.name)), are: state) else { return some.map(together) }
            return [said]
        }
    }
    private func several(_ names: String, are state: Together.State) -> String? {
        switch state {
        case .picked: say("\(names) haven't been asked yet.")
        case .waiting: say("\(names) don't know yet. That goes out once there's a connection.")
        case .asked: say("\(names) see it when they open the app.")
        case .told: say("Asked \(names).")
        case .isIn: say("\(names) are in.")
        case .cant: say("\(names) can't come.")
        case .off: say("\(names) know it's off.")
        // These say it one by one.
        case .moved, .gone: nil
        }
    }
    /// What a friend still goes by, and the button that tells them how it is.
    public func loose(_ one: Stall.Loose, now: Date) -> (text: String, button: String) {
        let name = Self.names(one.all.map(\.name)), then = when(one.meet, now: now)
        if one.all.count > 1 {
            guard let new = one.now else { return (say("\(name) still think it's on, \(then)."), say("Tell \(name) it's off")) }
            if let place = one.place, let to = new.place { return (say("\(name) still think it's at \(place)."), say("Tell \(name) it's at \(to)")) }
            return (say("\(name) still think it's \(then)."), say("Tell \(name) it's \(when(new.meet, now: now))"))
        }
        guard let new = one.now else { return one.mate.isTheirs ? (say("\(name) still thinks you're coming \(then)."), say("Tell \(name) you can't")) : (say("\(name) still thinks it's on, \(then)."), say("Tell \(name) it's off")) }
        if one.mate.isTheirs { return (say("\(name) thinks you can't come."), say("Tell \(name) you're in")) }
        if let place = one.place, let to = new.place { return (say("\(name) still thinks it's at \(place)."), say("Tell \(name) it's at \(to)")) }
        return (say("\(name) still thinks it's \(then)."), say("Tell \(name) it's \(when(new.meet, now: now))"))
    }
    /// Before a plan is dropped that a friend goes by, or several do.
    public func drops(_ all: [Together]) -> (text: String, button: String) {
        guard let one = all.first, all.count == 1 else { let names = Self.names(all.map(\.name)); return (say("\(names) hear that it's off."), say("Drop it, tell \(names)")) }
        return one.isTheirs ? (say("\(one.name) hears that you can't."), say("Drop it, tell \(one.name)")) : (say("\(one.name) hears that it's off."), say("Drop it, tell \(one.name)"))
    }

    /// On the friends' page, for as long as iOS doesn't show what a friend asks. What it's good for, and the one button that goes with it.
    public func needs(friends said: Lets.Leave) -> Needs? {
        switch said {
        case .unasked: Needs(say("When a friend asks you along, your \(device) can say so."), .notices)
        case .no: Needs(say("You'll see what a friend asks when you open the app, because its notifications are off in Settings."), .switches)
        case .yes: nil
        }
    }

    /// "Maya asks you along: Dumplings at Lucky Fold, tomorrow at 12:10."
    public func asks(_ invite: Invite, of who: Friend, hasMoved: Bool, now: Date) -> String { let plan = meeting(invite.along, now: now); return hasMoved ? say("\(who.name) moved it: \(plan).") : say("\(who.name) asks you along: \(plan).") }
    /// What it takes to be there when the friend is. Somebody who can't be there by then hears when they would.
    public func wayThere(_ along: Along, of who: Friend, at spot: Spot, now: Date) -> String {
        let leave = along.meet - Double(spot.minutes) * 60
        if leave >= now - 60 { return say("It's \(spot.minutes) minutes \(spot.way.how) for you. Leave \(at(leave)) and you're there together.") }
        return say("It's \(spot.minutes) minutes \(spot.way.how) for you, so you'd be there \(at(now + Double(spot.minutes) * 60)). \(who.name) is there \(at(along.meet)).")
    }
    /// Something of their own is on then. It's said and not hidden, and going all the same is up to them.
    public func alsoOn(_ trip: Outing) -> String? { trip.over?.first.map { say("You have something else \(at($0.start)).") } }
    /// "That's about 4 miles from you, too far to walk." Nil for `meters` is when nobody knows where they are.
    public func tooFar(_ meters: Double?, paying pay: Pay = .foot, inMiles: Bool = Locale.current.measurementSystem != .metric) -> String {
        guard let meters else { return say("We don't know where you are, so we can't say how far that is.") }
        let far = meters / (inMiles ? 1609.344 : 1000), step = far < 20 ? 1.0 : far < 200 ? 10 : 100, n = max(2, Int((far / step).rounded() * step)), much = inMiles ? say("\(n) miles") : say("\(n) kilometers")
        if pay == .run { return say("That's about \(much) from you, too far to run.") }
        return pay == .foot ? say("That's about \(much) from you, too far to walk.") : say("That's about \(much) from you, too far to walk or ride.")
    }
}
