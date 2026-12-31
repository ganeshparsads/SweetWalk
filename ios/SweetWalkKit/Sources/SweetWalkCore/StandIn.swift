#if DEBUG
import Foundation

/// Made-up friends, for tests, staged boards and copies we try things out in. It keeps its word like a real one would, but only on this phone and until the app is closed. Never part of a release.
public actor StandIn: Crew {
    public enum Town: String, CaseIterable, Sendable {
        /// Four friends.
        case all
        /// Nobody yet.
        case nobody
        /// Three, and Sam would like to be the fourth.
        case invited
        /// Four. Priya has asked you along with an older version of the app, and Maya with this one: dumplings, tomorrow at 12:10.
        case asked
        /// Four, and Maya asks you along today, at a time that whoever makes this up can choose.
        case today
        /// There's no reaching anybody.
        case away
        /// Four, and Maya, who said yes to your link today, has said sweet to a walk of yours.
        case joined
        /// Nobody yet, and whoever's link you open has given it to somebody else before.
        case used
        /// Everyone's there, and then the connection goes.
        case drops
        /// Four, and whoever is asked along is in right away.
        case eager
        /// Four, and none of them can on the day they're asked for.
        case busy
    }
    private var friends: Friends, names = 0
    private let town: Town, takes: Duration, now: @Sendable () -> Date
    /// Every deed so far, for a test that wants to know what was asked for.
    public private(set) var deeds: [Deed] = []

    /// `takes` is how long each answer takes, because a real one is never there at once.
    public init(_ town: Town = .all, now: Date = .now, calendar: Calendar = .current, takes: Duration = .zero, clock: (@Sendable () -> Date)? = nil, meet: Date? = nil) {
        self.town = town; self.takes = takes; self.now = clock ?? { now }; friends = Friends(); friends.areSamples = true
        guard ![.nobody, .used].contains(town) else { return }
        let maya = Friend(id: "a1", name: "Maya", picture: 2), priya = Friend(id: "b2", name: "Priya", picture: 5), jo = Friend(id: "c3", name: "Jo", picture: 4), sam = Friend(id: "d4", name: "Sam", picture: 3)
        // Somebody's first walk of the week can't be before Monday, so early in the week they were all out today.
        let sinceMonday = Week.days(of: now, calendar: calendar).count { $0 <= now } - 1
        func went(_ who: Friend, _ all: (daysAgo: Int, for: Lure)...) -> [FriendWalk] {
            all.map { walk in
                let day = Stall.key(calendar.date(byAdding: .day, value: -min(walk.daysAgo, sinceMonday), to: now)!, calendar)
                return FriendWalk(id: "\(who.id)-\(walk.daysAgo)", friend: who.id, seen: Glimpse(name: who.name, picture: who.picture, kind: walk.for, day: day))
            }
        }
        friends.people = [maya, priya, jo, sam]
        friends.walks = went(maya, (0, .food), (1, .green), (2, .books)) + went(priya, (0, .food), (2, .shows)) + went(jo, (1, .green)) + went(sam, (1, .friend), (3, .games))
        if town == .invited { friends.people.removeLast(); friends.walks.removeAll { $0.friend == sam.id }; friends.invitations = [sam] }
        if town == .asked {
            let noon = calendar.date(bySettingHour: 12, minute: 10, second: 0, of: calendar.date(byAdding: .day, value: 1, to: now)!)!
            friends.askedYou = [priya.id]; friends.asksYou = [Invite(friend: maya.id, along: Along(what: "dumplings", place: "Lucky Fold", at: Dot(40.7323, -73.9874), meet: noon, zone: calendar.timeZone.identifier))]
        }
        if town == .today { friends.asksYou = [Invite(friend: maya.id, along: Along(what: "dumplings", place: "Lucky Fold", at: Dot(40.7323, -73.9874), meet: meet ?? now + 3600, zone: calendar.timeZone.identifier))] }
        if town == .joined {
            let me = Me("Jo", picture: 1)!, seen = Glimpse(name: me.name, picture: me.picture, kind: .food, day: Stall.key(now, calendar))
            friends.me = me; friends.shown = [seen]; friends.saidYes = [maya.id]; friends.sweets = [Friends.Sweet(friend: maya.id, seen: seen)]
        }
    }
    /// Where nobody can be reached there has never been a last time either.
    public func known() -> Friends? { town == .away || friends.me == nil && friends.people.isEmpty && friends.invitations.isEmpty ? nil : friends }
    public func hasNobody() -> Bool { town != .away && known() == nil }
    /// Sam's, whichever link it is, but for the one it gives out itself.
    public func open(_ link: URL) async throws -> Friends {
        try await Task.sleep(for: takes)
        guard ![.away, .drops].contains(town) else { throw NotDone() }
        guard !link.path().hasPrefix("/with/") else { throw NotDone(.yours) }
        let sam = Friend(id: "d4", name: "Sam", picture: 3)
        // Somebody who's blocked isn't told so, and to you their link looks like any other that's used up.
        guard town != .used, !friends.blocked.contains(sam) else { throw NotDone(.usedUp) }
        if friends.friend(sam.id) == nil { friends.invitations = [sam] + friends.invitations.filter { $0 != sam } }
        var all = friends; all.from = sam.id; return all
    }
    public func forget() { friends = Friends(); friends.areSamples = true }

    public func look() async throws -> Friends {
        try await Task.sleep(for: takes)
        if town == .away { throw NotDone() }
        return friends
    }
    public func link() async throws -> URL {
        try await Task.sleep(for: takes)
        guard ![.away, .drops].contains(town) else { throw NotDone() }
        friends.isWaiting = true
        // An address that belongs to nobody, and never will. It's another one when you go by another name.
        var link = URLComponents(); link.scheme = "https"; link.host = "friends.example"; link.path = "/with/7Q4K9T"; link.fragment = names == 0 ? nil : "\(names)"
        return link.url!
    }
    public func does(_ deed: Deed) async throws -> Friends {
        try await Task.sleep(for: takes)
        guard ![.away, .drops].contains(town) else { throw NotDone() }
        func here(_ id: Friend.ID) throws { guard friends.friend(id) != nil else { throw NotDone() } }
        switch deed {
        case .call(let me): if friends.me != nil, friends.me != me { names += 1 }; friends.me = me
        case .show(let walk): guard !friends.people.isEmpty else { throw NotDone() }; if !friends.shown.contains(walk) { friends.shown.insert(walk, at: 0) }
        case .sweet(let id, let isOn): guard let i = friends.walks.firstIndex(where: { $0.id == id }) else { throw NotDone() }; friends.walks[i].isSweet = isOn
        case .askAlong(let id, let along):
            try here(id); guard !along.isOff, [along].left(now()) == [along] else { throw NotDone() }
            // Moved by more than ten minutes it's asked again, so what they said to it is gone.
            let always: [Town: Bool] = [.eager: true, .busy: false]
            let said = always[town] ?? friends.asks.first { $0.friend == id && $0.id == along.id }.flatMap { Along.isClose($0.along.meet, along.meet) ? $0.isIn : nil }
            friends.asked.insert(id); friends.asks = friends.asks.filter { $0.friend != id || $0.id != along.id } + [Invite(friend: id, along: along, isIn: said, hasRung: true)]
        case .callOff(let id, let which): try here(id); friends.asks.removeAll { $0.friend == id && $0.id == which }; if !friends.asks.contains(where: { $0.friend == id }) { friends.asked.remove(id) }
        case .reply(let id, let answer):
            try here(id); if let i = friends.asksYou.firstIndex(where: { $0.friend == id && $0.id == answer.id && !$0.along.isOff && Along.isClose($0.along.meet, answer.meet) }) { friends.asksYou[i] = Invite(friend: id, along: friends.asksYou[i].along, isIn: answer.isIn) }
        case .answer(let id, let yes):
            guard let i = friends.invitations.firstIndex(where: { $0.id == id }) else { throw NotDone() }
            let who = friends.invitations.remove(at: i); if yes { friends.people.append(who) }
        case .remove(let id): try here(id); leave(id)
        case .block(let id, true):
            guard let who = (friends.people + friends.invitations).first(where: { $0.id == id }) else { throw NotDone() }
            friends.blocked.append(who); friends.invitations.removeAll { $0.id == id }; leave(id)
        case .block(let id, false): friends.blocked.removeAll { $0.id == id }
        }
        deeds.append(deed); return friends
    }
    private func leave(_ id: Friend.ID) {
        friends.people.removeAll { $0.id == id }; friends.walks.removeAll { $0.friend == id }; friends.askedYou.removeAll { $0 == id }; friends.asked.remove(id)
        friends.asks.removeAll { $0.friend == id }; friends.asksYou.removeAll { $0.friend == id }
        friends.saidYes.removeAll { $0 == id }; friends.sweets.removeAll { $0.friend == id }
    }
}
#endif
