import Foundation

/// A finished walk as a picture, in words that are ready to be painted.
///
/// This is all the picture is given. There's no position in it, no time on a clock, no day, no name of a friend and nothing about what the walk took the place of, so none of that can end up on one, unless somebody types it there. Steps and calories are only on it once somebody has added them to this one.
public struct Poster: Equatable, Sendable {
    /// The shape of wherever it's going, in the pixels it's sent in.
    public enum Cut: CaseIterable, Sendable {
        case tall, post, square, wide
        public var size: CGSize {
            switch self { case .tall: CGSize(width: 1080, height: 1920); case .post: CGSize(width: 1080, height: 1350); case .square: CGSize(width: 1080, height: 1080); case .wide: CGSize(width: 1600, height: 900) }
        }
    }
    /// The minutes do what the thing does: they rise off dumplings, and off a band they're as loud as it is.
    public enum Figure: CaseIterable, Sendable { case steam, drips, sound, sun, grass, waves, books, record, rain, burst }
    /// What somebody can put on it and take off again. What they went for is always there.
    public enum Part: CaseIterable, Sendable {
        case place, minutes, line, word, own
        /// What's on one before anybody has touched anything. Where it says where, that's one of them too.
        public static let usual: Set<Part> = [.minutes, .line, .word]
    }
    /// The one line that only fits this walk, on a card of its own. Their own words come before anything the app has to say.
    public struct Line: Equatable, Sendable {
        public var tag: String?
        public var words: String
        /// In smaller letters under words of their own: what they found, or that it was practice.
        public var under: String?
        /// Whether they've typed the large ones for this picture.
        public var isOwn = false
        /// For whoever hears it.
        public var spoken: String
        public var paint: Paint
    }

    /// What they went for, a line for each thing, and the same for whoever hears it.
    public var sign: [String], thing: String
    /// Where that was. Nil while it isn't said, and where the sign has the name already.
    public var place: String?
    public var minutes: Int
    /// "18 minutes on foot", or "18 minutes, 2,300 steps, 95 calories" with what they've just added. Nil when they've taken all of it off.
    public var fact: String?
    public var line: Line?
    /// The word they picked for it. Nobody else picks one for them.
    public var shout: Shout?
    public var figure: Figure
    /// Whether it's plum with the walk's color on it, and not the other way round.
    public var isDark: Bool
    /// The color of what the walk was for, and plum.
    public var paint: Paint

    /// Right under the thing, as it's painted.
    public var at: String? { place.map { say("AT \($0.uppercased(with: Tongue.current.locale))") } }
    /// The picture for whoever hears it: what's on it, in the same order.
    public var spoken: String {
        var all = place.map { say("\(thing) at \($0)") } ?? thing
        for next in [fact, line?.spoken, shout?.name].compactMap(\.self) { all += (all.last?.isPunctuation == true ? " " : ". ") + next.capitalizedFirst }
        return all.capitalizedFirst
    }
}

extension Poster {
    /// The most letters that words of their own can have.
    public static let mostOwn = 60
    /// What they've typed for the picture, on one line. Nil when there's nothing in it that can be painted. The signs have no letters for little pictures, so those are left out.
    public static func own(_ typed: String) -> String? {
        let words = typed.filter { !$0.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value == 0xFE0F } }.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return words.contains { $0.isLetter || $0.isNumber } ? words : nil
    }
    public static func isTooLong(_ typed: String) -> Bool { (own(typed)?.count ?? 0) > mostOwn }
}

extension Stall {
    /// Whether a picture of this walk says where it went before anybody has touched the switch. It does for a place the app found as one of a kind. It doesn't for one they named or saved themselves, for what looks like an address, or for a walk to somebody, and not where nothing tells which of those it was.
    public func saysWhere(_ walk: Slice) -> Bool {
        guard let spot = walk.spot, walk.with != walk.words, spot.name.first?.isNumber == false, !Poster.names(walk.with, spot.name) else { return false }
        return !isSaved(spot) && !Poster.givesAway(walk.words, spot.name) && spot.address?.lowercased().hasPrefix(spot.name.lowercased()) != true
    }
}

extension Poster {
    /// Whether these words have something of the place's own name in them. "A park" says nothing about Heron Park, and "Heron" does.
    static func givesAway(_ words: String, _ place: String) -> Bool { !Set(Kind.besides(words)).isDisjoint(with: Kind.besides(place)) || !words.isEmpty && Stall.isSame(words, place) }
    /// Whether these words name whoever came along, and that includes "Maya's lost hat".
    static func names(_ who: String?, _ words: String) -> Bool {
        guard let who, ![Typed.aFriend, Typed.aGroup].contains(Typed.inEnglish(who)) else { return false }
        return !Set(Gist.words(words)).isDisjoint(with: Set(Gist.words(who)).subtracting(Gist.small).flatMap { [$0, $0 + "s"] })
    }
    /// Whether everything in these words is in the name, as it is for "a park" and Heron Park. Over a longer name the thing stands all the same, or nobody would see at a glance what it was for.
    fileprivate static func isIn(_ words: String, _ place: String) -> Bool {
        let name = Gist.words(place).map(Gist.stem), said = Gist.words(words).filter { !Gist.small.contains($0) }.map(Gist.stem)
        return Stall.isSame(words, place) || name.count < 3 && !said.isEmpty && said.allSatisfy(name.contains)
    }
}

extension Words {
    /// What goes on the picture of a walk: only these parts of it. How often they've gone there comes from the other walks. Until they've said light or dark, it goes by whether the walk was after dark.
    public func poster(of walk: Stall.Slice, in stall: Stall, with parts: Set<Poster.Part>, adding numbers: Walked? = nil, own typed: String = "", isDark picked: Bool? = nil) -> Poster {
        let sayingWhere = parts.contains(.place)
        let way = walk.spot?.way ?? .foot, name = walk.place, isToSomebody = walk.with == walk.words
        let day = walk.spot.flatMap { Daylight.on(walk.when, latitude: $0.latitude, longitude: $0.longitude, calendar: calendar) }
        // What they went for. Whoever it was with stays in here, and so does the name of a place while it isn't said.
        let items = isToSomebody ? [Self.apart(walk.words).count > 1 ? say("friends") : say(kept: Typed.aFriend)] : Want.items(in: walk.words).map { Gist.company($0) == nil ? Gist.alone($0) : say(kept: Typed.aFriend) }
        let told = isToSomebody ? items : items.compactMap { Poster.names(walk.with, $0) || !sayingWhere && Poster.givesAway($0, name) ? Kind.named(in: $0)?.standIn?.words : $0 }
        let bare = switch way { case .foot: say("a walk"); case .run: say("a run"); case .bike: say("a ride") }
        let some = told.isEmpty ? [bare] : told
        // Where the name says what it was for, it's the sign.
        let isTheName = sayingWhere && some.count == 1 && !isToSomebody && Poster.isIn(some[0], name), thing = isTheName ? name : some.joined(separator: ", ")
        // Its color says what the walk was for, as its card and its day on the calendar do. The other one is always plum.
        let pair = walk.purpose.paint, isDark = picked ?? day.map { !$0.contains(walk.when) } ?? false, paint = isDark ? pair.turned : pair
        // With what they've added it's all on one line, and then how they went would be too much.
        let added = numbers.map(each) ?? [], walked = walk.minutes == 1 ? say("One minute \(way.how)") : say("\(walk.minutes) minutes \(way.how)"), short = walk.minutes == 1 ? say("One minute") : say("\(walk.minutes) minutes")
        let facts = (parts.contains(.minutes) ? [added.isEmpty ? walked : short] : []) + added, does = isToSomebody ? nil : items.compactMap { Kind.named(in: $0)?.figure }.first
        return Poster(sign: sign(thing), thing: thing, place: sayingWhere && !isTheName && !name.isEmpty ? name : nil, minutes: walk.minutes,
                      fact: facts.isEmpty ? nil : facts.joined(separator: ", "),
                      line: line(for: walk, in: stall, with: parts, own: parts.contains(.own) ? Poster.own(typed) : nil, on: paint, sunset: day?.end), shout: parts.contains(.word) ? walk.shout : nil, figure: walk.shout == .soggy ? .rain : does ?? .burst, isDark: isDark, paint: paint)
    }

    /// The card on the picture. That it was practice is always on it, whatever they've taken off. With words of their own there's only what they found under those, and nothing the app has to say.
    private func line(for walk: Stall.Slice, in stall: Stall, with parts: Set<Poster.Part>, own: String?, on paint: Paint, sunset: Date?) -> Poster.Line? {
        let isPractice = stall.isPractice == true, line = isPractice || parts.contains(.line) ? line(for: walk, in: stall, sayingWhere: parts.contains(.place), on: paint, sunset: sunset) : nil
        guard let own else { return line }
        guard let line, isPractice || line.tag != nil else { return .init(words: own, isOwn: true, spoken: own, paint: paint.turned) }
        let stop = own.last?.isPunctuation == true ? " " : ". "
        return .init(words: own, under: isPractice ? line.words : [line.tag, line.words].compactMap(\.self).joined(separator: " "), isOwn: true, spoken: own + stop + line.spoken, paint: line.paint)
    }
    /// What the card has to say about this walk by itself, for the button that takes it off. Nil when there's nothing.
    public func line(for walk: Stall.Slice, in stall: Stall, sayingWhere: Bool) -> Poster.Line? { stall.isPractice == true ? nil : poster(of: walk, in: stall, with: sayingWhere ? [.place, .line] : [.line]).line }
    /// The first of these that's true, so the same walk always has the same one: what they found, what happened on the way, how often they've gone there, when it was. Nil when there's nothing to say, and nothing is made up for it.
    private func line(for walk: Stall.Slice, in stall: Stall, sayingWhere: Bool, on paint: Paint, sunset: Date?) -> Poster.Line? {
        func plain(_ words: String, tag: String? = nil) -> Poster.Line { .init(tag: tag, words: words, spoken: words, paint: paint.turned) }
        if stall.isPractice == true { return sayingWhere ? plain(String(say("\(walk.place) isn't a real shop.").dropLast()), tag: say("PRACTICE")) : plain(say("Practice")) }
        if let find = (walk.own + walk.spotted.map(\.thing)).first(where: { !Poster.names(walk.with, $0) && (sayingWhere || !Poster.givesAway($0, walk.place)) }) {
            return .init(tag: say("FOUND"), words: find, spoken: say("Found: \(find)"), paint: paint.turned)
        }
        if let since = walk.since, let sunset, since < sunset, sunset <= walk.when { return plain(say("The sun went down on the way")) }
        let isWithSomebody = walk.with != nil && walk.with != walk.words
        if sayingWhere, let visit = theirs(walk, in: stall) {
            guard isWithSomebody else { return plain(visit.words) }
            return plain(visit.isTheFirstWithSomebody ? say("\(visit.words), the first with a friend") : say("\(visit.words), with a friend"))
        }
        if isWithSomebody { return plain(say("With a friend")) }
        if (4..<9).contains(calendar.component(.hour, from: walk.when)) { return plain(say("Out before nine")) }
        return walk.tempF.map { $0 < 40 } == true ? plain(say("Out in the cold")) : nil
    }
    /// "Third walk there". A ride is counted with the rides. Nil when they'd been there before anything was counted.
    private func theirs(_ walk: Stall.Slice, in stall: Stall) -> (words: String, isTheFirstWithSomebody: Bool)? {
        let homes = stall.addresses(), there = stall.crate.prefix { $0.id != walk.id }.filter { homes[$0.id] == homes[walk.id] } + [walk], way = walk.spot?.way, same = there.filter { $0.spot?.way == way }
        guard walk.spot != nil, there[0].wasNew != false else { return nil }
        let nth = [say("First"), say("Second"), say("Third"), say("Fourth"), say("Fifth"), say("Sixth"), say("Seventh"), say("Eighth"), say("Ninth"), say("Tenth")]
        let words = if same.count > nth.count { say("\(same.count) times there") } else { switch way ?? .foot { case .foot: say("\(nth[same.count - 1]) walk there"); case .run: say("\(nth[same.count - 1]) run there"); case .bike: say("\(nth[same.count - 1]) ride there") } }
        return (words, same.count > 1 && same.dropLast().allSatisfy { $0.with == nil })
    }
}

extension Kind {
    /// What a walk's minutes do on its picture. Nil for a kind without anything of its own.
    var figure: Poster.Figure? {
        switch self {
        case .bakery, .coffee, .tea, .breakfast, .soup, .noodles, .dumplings, .pizza, .tacos, .burgers, .curry: .steam
        case .iceCream, .chocolate: .drips
        case .liveMusic, .dancing: .sound
        case .view: .sun
        case .park, .garden, .trail, .playground, .dogPark, .plantShop, .flowers: .grass
        case .water, .beach, .swimming: .waves
        case .bookshop, .library: .books
        case .recordShop: .record
        default: nil
        }
    }
}
