import Foundation

// "With a friend": whom they've ticked for the next walk. Until the yes that's only a pick. It changes nothing about what's looked for or found, and no server and no helper hears that somebody was picked.
// What a plan knows about whoever was asked is in `Together.swift`.

/// A friend they've ticked on the start board.
public struct Ticked: Codable, Hashable, Identifiable, Sendable {
    public let id: Friend.ID
    /// What they were called the last time anybody looked.
    public internal(set) var name: String
    /// They aren't a friend in here any more. They're off the list, and the suggestion that was up says that nobody asks them.
    var isGone: Bool?
    init(_ who: Friend) { id = who.id; name = who.name }
}

extension Stall {
    /// Whoever is ticked. With nobody it's anyone, and then everything goes on as if there were no ticks at all.
    /// Friends in the app take an account, so a guest ticks nobody.
    public var ticks: [Ticked] { isWithFriend && !isHeldBack ? (ticked ?? []).filter { $0.isGone != true } : [] }
    /// The names of those who were ticked and can't be asked any more.
    public var leftOut: [String] { isWithFriend && !isHeldBack ? (ticked ?? []).filter { $0.isGone == true }.map(\.name) : [] }

    /// It's for this walk, whichever one it gets to be. So somebody who was picked for one suggestion alone gives way to it.
    public mutating func tick(_ who: Friend, _ isOn: Bool) {
        guard isWithFriend, !isHeldBack else { return }
        for o in offers where mates(on: o).contains(where: { $0.word == nil }) {
            change(o.id) { $0.with(Self.anyFriend.words) }
            let left = together.filter { $0.plan != o.id || $0.word != nil }; mates = left.isEmpty ? nil : left
        }
        let all = ticks.filter { $0.id != who.id } + (isOn ? [Ticked(who)] : []); ticked = all.isEmpty ? nil : all
    }
    /// They've said yes to something new, so whom it was with is settled as well.
    public mutating func untick() { ticked = nil }
    /// The app has started anew. The words they'd typed and the minutes they'd set are gone by then, and so is whom they'd ticked. Only a suggestion that's up or being looked for keeps them, because its yes has their names on it.
    public mutating func startsAnew() { switch phase { case .offer, .looking: break; default: untick() } }
    /// Goes by who's a friend now, and by what they're called.
    mutating func checkTicks(_ friends: Friends) {
        let all = (ticked ?? []).compactMap { one -> Ticked? in
            var one = one; if let who = friends.friend(one.id) { one.name = who.name; one.isGone = nil; return one }
            // With a suggestion up they may have read the name on it, so that has to say what became of it.
            one.isGone = true; return offers.isEmpty ? nil : one
        }
        ticked = all.isEmpty ? nil : all
    }

    private var offers: [Outing] { if case .offer(let lead) = phase { [lead] + others } else { [] } }
    /// Everybody they've ticked, and whoever they've named in what they asked for, in the order of their friends. Only a suggestion goes by that. A plan knows its own.
    func ticked(for o: Outing, _ friends: Friends) -> [Friend] {
        let ids = ticks.map(\.id); guard !ids.isEmpty, offers.contains(where: { $0.id == o.id }) else { return [] }
        let said = ask?.want.flatMap { $0.kind == .person ? $0.words : Together.named(in: $0.words) }, named: Friend? = if case .one(let who) = friends.meant(by: said) { who } else { nil }
        return friends.people.filter { ids.contains($0.id) || $0 == named }
    }
    /// A suggestion with the names of everybody its yes asks. It's only shown like that. The one that was found stays as it was until they've said yes.
    public func named(_ o: Outing, _ friends: Friends?, now: Date) -> Outing {
        guard let friends, !ticked(for: o, friends).isEmpty else { return o }
        let who = asks(on: o, friends, now: now); return who.isEmpty ? o : o.with(Words.names(who.map(\.name)))
    }
    /// The yes takes them along into the plan. That tells nobody anything. The tap that does has their names on it, and comes after this.
    mutating func takesAlong(_ o: Outing, _ friends: Friends?) -> Outing {
        let all = friends.map { ticked(for: o, $0).map { ($0.id, $0.name) } } ?? ticks.map { ($0.id, $0.name) }; untick()
        guard !all.isEmpty, mates(on: o).isEmpty, isPractice != true else { return o }
        mates = together + all.map { Together(id: Along.newID(), friend: $0.0, name: $0.1, plan: o.id, isTheirs: false) }
        return o.with(Words.names(all.map(\.1)))
    }
    /// How many are going, as far as anybody knows: they, and whoever comes along. That's what a table is asked about first.
    public func party(for o: Outing) -> Int {
        let along = mates(on: o).count { $0.state != .cant }; return min(Openings.people.upperBound, 1 + max(along, o.friend == nil ? 0 : 1))
    }
}

extension Words {
    /// "Maya", "Maya and Sam", "Maya, Priya and Sam". Every one of them, because a button that tells somebody something has their name on it.
    public static func names(_ all: [String]) -> String {
        guard all.count > 1, let last = all.last else { return all.joined() }
        let first = all.dropLast().joined(separator: ", "), begins = Gist.words(last).first ?? ""
        // Spanish says "Maya e Irene", but "pan y hielo".
        if Tongue.current == .spanish, begins.hasPrefix("i") || begins.hasPrefix("hi") && !begins.hasPrefix("hie") { return "\(first) e \(last)" }
        return say("\(first) and \(last)")
    }
    /// The same names one by one again.
    static func apart(_ names: String) -> [String] {
        var all = names.components(separatedBy: ", "); let last = all.removeLast()
        for word in [" and ", " y ", " e "] { if let at = last.range(of: word, options: .backwards) { return all + [String(last[..<at.lowerBound]), String(last[at.upperBound...])] } }
        return all + [last]
    }
    /// Whether these are the names in there, whoever comes first and whichever language they were joined in.
    static func isAll(_ some: [String], in names: String?) -> Bool { names.map { $0 == Self.names(some) || apart($0).sorted() == some.sorted() } ?? false }
    /// The first of them and how many more, once there are three. A sign with commas on it would read as a list of things to go for.
    private static func short(_ all: [String]) -> String { all.count < 3 ? names(all) : say("\(all[0]) and \(all.count - 1) more") }
    static func short(_ names: String) -> String { let all = apart(names); return all.count < 3 ? names : short(all) }
    /// Who's ticked, on the one line that opens the list: "Anyone", "Maya", "Maya and Sam", "Maya and 2 more".
    public static func ticked(_ all: [String]) -> String { all.isEmpty ? say("Anyone") : short(all) }
    /// Somebody who was ticked isn't a friend any more. It's said, because their name was just on the button.
    public static func leftOut(_ all: [String]) -> String? {
        all.isEmpty ? nil : all.count == 1 ? say("\(all[0]) isn't a friend in here any more, so nobody asks them.") : say("\(names(all)) aren't friends in here any more, so nobody asks them.")
    }
}
