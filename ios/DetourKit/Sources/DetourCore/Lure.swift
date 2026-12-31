import Foundation

/// "What gets you out?" Six tiles with a few things to tap on each. Whatever somebody taps goes on their list at once, and what a tile shows is read back from there.
public enum Lure: Int, CaseIterable, Sendable {
    case food, green, friend, shows, books, games

    /// In English, and what goes on the list when any of it will do. `Joy.anyOfIt` has the places that can mean.
    var called: String { switch self { case .food: "Good food"; case .green: "Green places"; case .friend: "See a friend"; case .shows: "Live shows"; case .books: "Books & art"; case .games: "Games & sport" } }
    public var name: String { say(kept: called) }
    /// Painted on half a row, so it's on two lines.
    public var sign: [String] { Self.halves(name.uppercased(with: Tongue.current.locale)) }
    /// What the walks are for that it leads to. Once something on it is picked, the tile has that color, which is where people first meet the five.
    public var purpose: Purpose { switch self { case .food: .food; case .green: .outdoors; case .friend: .people; case .shows, .books, .games: .activity } }
    /// What their own words are, when nothing in them says so.
    var typed: Typed { switch self { case .food: .food; case .green: .place; case .friend: .person; case .shows, .books, .games: .toDo } }

    // MARK: What there is to tap

    public struct Chip: Hashable, Sendable {
        /// What it says, and what goes on the list for it: a word or two on a tile, and something that fits into a sentence everywhere else.
        public var name, words: String, typed: Typed
        /// The whole tile is meant, so nothing else on it is picked.
        public var isAny = false
        /// However it's typed, and whichever tile it's on.
        public func isSame(as other: Chip) -> Bool { words.caseInsensitiveCompare(other.words) == .orderedSame }
    }
    /// Every one of these is in `Typed.prepared` under its second name, and leads somewhere real.
    var ready: [(name: String, words: String)] {
        switch self {
        case .food: [("Coffee", "good coffee"), ("Bakeries", "a bakery"), ("Noodles", "noodles"), ("Ice cream", "ice cream")]
        case .green: [("Parks", "a park"), ("Gardens", "a garden"), ("Views", "a good view"), ("Water", "the water")]
        case .friend: [("A friend", "a friend"), ("A group", "a group"), ("A dog", "Dogs")]
        case .shows: [("Live music", "Live music"), ("Comedy", "Comedy"), ("Theater", "Theater")]
        case .books: [("Books", "Books"), ("Art", "Art"), ("Museums", "Museums")]
        case .games: [("Climbing", "Climbing"), ("Dancing", "Dancing"), ("Swimming", "Swimming"), ("Board games", "Board games")]
        }
    }
    public var chips: [Chip] { ready.compactMap { chip in Typed.prepared.first { $0.words == chip.words }.map { Chip(name: say(kept: chip.name), words: say(kept: chip.words), typed: $0.typed) } } }
    /// What setup leaves out, so its tiles stay short. Whoever comes back for more finds these too.
    var later: [String] { switch self { case .food: ["dumplings"]; case .green: ["somewhere new"]; case .games: ["Yoga", "Skating", "Ball games"]; case .friend, .shows, .books: [] } }
    public var more: [Chip] { later.map { words in Chip(name: say(kept: words).capitalizedFirst, words: say(kept: words), typed: Typed.prepared.first { $0.words == words }?.typed ?? .toDo) } }
    /// What a tap on the tile itself picks. Any friend is just a friend.
    public var first: Chip { self == .friend ? chips[0] : Chip(name: say("Any of it"), words: name, typed: .toDo, isAny: true) }
    /// What whoever listens hears after the name of a tile: what's picked on it, and once it's open only that. From then on each pick has a chip of its own, and a tile that said it too would sound like two things to choose.
    public func state(_ picked: [Chip], isOpen: Bool) -> String { isOpen ? say("Open") : picked.map(\.name).joined(separator: ", ") }
    /// Everything there's a chip for on the open tile, and there's more of it after the first walk.
    public var choices: [Chip] { first.isAny ? chips + [first] : chips }
    public var allChoices: [Chip] { first.isAny ? chips + more + [first] : chips + more }
    /// All of that with their own, and any of it last. "Gardens" was something else once, and whoever has that one on their list isn't shown two of the same name.
    public func offers(_ ready: [Chip], and theirs: [Chip]) -> [Chip] { ready.filter { one in !one.isAny && !theirs.contains { $0.name == one.name } } + theirs + ready.filter(\.isAny) }

    /// Whether a board has no room for one of the things they typed.
    public static func isTooLong(_ words: String) -> Bool { Want.items(in: words).contains(where: Want.isTooLong) }
    /// Their own words, typed on this tile. Commas make several. What there's a chip for is that chip, and what nobody can place is whatever the tile is about.
    public func chips(for words: String) -> [Chip] {
        // Two things in turn are two on a list.
        (Want.inTurn(words).map { [$0.first, $0.later] } ?? [words]).flatMap { Want.items(in: $0) }.compactMap { item in
            guard let tidy = Want(item, typed.kind)?.words else { return nil }
            func isSame(_ other: String) -> Bool { other.compare(tidy, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
            return allChoices.first { isSame($0.name) || isSame($0.words) } ?? Chip(name: tidy.capitalizedFirst, words: tidy, typed: Typed.guess(tidy) ?? typed)
        }
    }

    // MARK: What's painted

    /// What's painted across the tile: what's picked on it, and what they're typing. More than four lines would be too small to read, so the rest are counted.
    public func sign(for picked: [Chip], typing: String = "") -> [String] {
        let typing = Want.items(in: typing), words = picked.filter { !$0.isAny || typing.isEmpty }.map { $0.isAny ? name : $0.name } + typing, each = words.map(Self.lines)
        guard each.joined().count > 4 else { return Array(each.joined()) }
        var lines: [String] = [], painted = 0
        for one in each { guard lines.count + one.count <= 3 else { break }; lines += one; painted += 1 }
        return lines + ["+ \(words.count - painted)"]
    }
    private static func lines(_ words: String) -> [String] { let said = words.uppercased(with: Tongue.current.locale); return said.count > 14 ? halves(said) : [said] }
    /// Something long goes on two lines, broken where they come out most alike.
    public static func halves(_ words: String) -> [String] {
        let all = words.split(separator: " ").map(String.init)
        return (1..<max(all.count, 1)).map { [all[..<$0].joined(separator: " "), all[$0...].joined(separator: " ")] }.min { $0.map(\.count).max()! < $1.map(\.count).max()! } ?? [words]
    }
}

extension Stall {
    /// What's picked on each tile, in the order it was put on the list. `typed` says on which one they typed words of their own, for as long as anybody remembers. After that it's the one those are most about.
    public func tiles(typed: [String: Lure] = [:]) -> [Lure: [Lure.Chip]] {
        let ready = Lure.allCases.flatMap { lure in lure.allChoices.map { (lure: lure, chip: $0, words: Typed.inEnglish($0.words)) } }
        var all: [Lure: [Lure.Chip]] = [:]
        for want in list {
            let words = Typed.inEnglish(want.words), known = ready.first { $0.words.caseInsensitiveCompare(words) == .orderedSame }
            let lure = typed[want.words.lowercased()] ?? known?.lure ?? about(want)
            all[lure, default: []].append(known.flatMap { $0.lure == lure ? $0.chip : nil } ?? Lure.Chip(name: want.words.capitalizedFirst, words: want.words, typed: want.isWhole ? .toDo : want.kind == .food ? .food : want.kind == .person ? .person : .place))
        }
        return all
    }
    /// What a walk was for, by the tile it belongs on. Who came along is their business, unless seeing them was all of it.
    public func kind(of walk: Slice) -> Lure {
        if walk.with == walk.words { return .friend }
        let words = Typed.inEnglish(walk.words)
        if let ready = Lure.allCases.first(where: { lure in lure.allChoices.contains { Typed.inEnglish($0.words).caseInsensitiveCompare(words) == .orderedSame } }) { return ready }
        if let want = wants.first(where: { $0.words == walk.words }) { return about(want) }
        // It's off their list again, so its words have to do.
        guard let typed = Typed.guess(walk.words) else { return .green }
        return typed == .toDo ? .games : typed == .food ? .food : typed == .person ? .friend : .green
    }
    private func about(_ want: Want) -> Lure {
        guard want.kind == .place else { return want.kind == .food ? .food : .friend }
        // Where a mood leads when nobody has read it says nothing about which tile it belongs on.
        let joy = joys.first { $0.id == want.joy }, isUnread = joy.map { $0.isGuess && $0.wish == nil && $0.kinds == Joy.rules(for: $0.words) } == true
        let places = (isUnread ? [] : joy?.kinds.map(\.search) ?? [Lookup.known(for: want)?.query].compactMap(\.self)).compactMap { Venue(search: $0)?.lure }
        // Chess is played in a café, and that doesn't make it food.
        return places.first { $0 != .food } ?? (want.isWhole ? .games : .green)
    }
    /// What a tap on a chip does. One that's picked comes off the list. "Any of it" goes on in place of everything else on its tile, and anything else in place of "Any of it".
    public func tapped(_ chip: Lure.Chip, among picked: [Lure.Chip]) -> (off: [Want], goesOn: Bool) {
        let isOn = picked.contains(where: chip.isSame)
        return ((isOn ? [chip] : picked.filter { chip.isAny || $0.isAny }).compactMap { listed($0.words) }, !isOn)
    }
}

private extension Venue {
    /// The tile that's most about it.
    var lure: Lure {
        switch self {
        case .park, .playground, .trail, .communityGarden, .marina, .dogPark, .landmark, .statue, .campus, .florist, .plantShop: .green
        case .musicVenue, .theater, .comedyClub, .cinema, .church, .recordShop, .musicShop: .shows
        case .museum, .historyMuseum, .childrensMuseum, .gallery, .library, .bookshop, .comicShop, .artShop, .potteryStudio, .antiqueShop, .vintageShop, .postOffice: .books
        case .ballField, .tennisCourt, .soccerField, .golfCourse, .stadium, .communityCenter, .escapeRoom, .arcade, .gym, .climbingGym, .yogaStudio, .danceStudio, .pool, .iceRink, .martialArts, .spa, .skateShop, .bikeShop, .hardwareStore: .games
        case .cafe, .teaHouse, .bakery, .iceCreamShop, .chocolateShop, .restaurant, .foodHall, .foodTruck, .deli, .brewery, .pub, .sportsBar, .wineShop, .groceryStore, .farmersMarket, .market: .food
        }
    }
}
