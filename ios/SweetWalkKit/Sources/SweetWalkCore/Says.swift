import Foundation

// What a place says about itself, in words. A suggestion says in front until when they're open. The other side says it as well, with who says so. A place somebody named themselves can be up without that, and then that's what stands there.

extension Words {
    /// Something that's known about where they're going, and who says so.
    public struct Saying: Hashable, Sendable {
        public var text: String, source: String?, by: PlaceCard.Source?
        /// The page that's on, for a show that has one.
        var page: String?
        init(text: String, source: String? = nil, by: PlaceCard.Source? = nil, page: String? = nil) { self.text = text; self.source = source; self.by = by; self.page = page }
    }

    /// The same for a plan, in one go. On an ordinary day that's nil.
    public func says(_ o: Outing, isExpected: Bool = false, now: Date) -> String? { unusual(o.asOf(now), isExpected, now: now).joined(separator: " ").nonEmpty }
    /// What isn't as usual, a line for each: who's on, that they don't have what they're after, that nobody knows when they're open, or that it rains. When they're shut, that's all there is to say.
    /// Whoever has a table there knows that they're open then, so nothing is said about that.
    /// There's no room in front for everybody who says something, but these two want to be named wherever their facts are. The rest, and the way to their pages, is on the other side.
    func unusual(_ o: Outing, _ isExpected: Bool = false, now: Date) -> [String] {
        let all = known(o, isExpected, now).filter { !$0.isExtra }, shown = all.last.map { $0.text == shut ? [$0] : o.showing == nil ? all : Array(all.prefix(1)) } ?? []; var lines = shown.map(\.text)
        if let last = shown.lastIndex(where: { $0.by == .map || $0.by == .tickets }) { lines[last] += " " + say("\(shown[last].by == .map ? Tip.Source.map.name : PlaceCard.Source.tickets.name) says so.") }
        // On a holiday it says to check, and once is enough. What's known to be on is said by name.
        let check = mayBeShut(o, now: now), isAnybodysGuess = !hasNoTimes(o, isExpected) && !isPractice && o.kind.hasShows && check == nil && o.showing == nil && !isExpected && shown.isEmpty
        return lines + [hasNoTimes(o, isExpected) ? untimed : nil, isAnybodysGuess ? say("Check what's on.") : nil, wet(o), check].compactMap(\.self)
    }
    private var shut: String { say("They're shut when you'd get there.") }
    /// Over a movie theater there's one sentence for both, because its hours are when its films are. It stands for what's said about any other door, and never beside that.
    private var untimed: String { say("We don't know what's playing or when.") }
    private func hasNoTimes(_ o: Outing, _ isExpected: Bool) -> Bool { !isPractice && !isExpected && gone(o) == nil && o.hasNoTimes(calendar) }
    /// All of it for the details, with who says so, and when somebody last read that. What comes from the same place is said in one go. Whether they're open isn't in it: that's in `hours`, and stands above all this.
    public func sayings(_ o: Outing, now: Date) -> [Saying] {
        inside(o.asOf(now), now).reduce(into: []) { all, new in
            let one = saying(new, o, now: now)
            if let last = all.last, last.source == one.source { all[all.count - 1].text += " " + one.text } else { all.append(one) }
        }
    }
    private func saying(_ known: Known, _ o: Outing, now: Date) -> Saying {
        Saying(text: known.text, source: known.by.flatMap { by in o.card.map { source(by, of: $0, now: now) } }, by: known.by, page: known.by == .tickets ? o.card?.on?.all.first { $0.name == o.showing?.name }?.url : nil)
    }
    /// How far it is: "14 minutes on foot." With whether they're open, that's what most people turn a card over for.
    public func far(_ o: Outing) -> String { say("\(o.minutes) minutes \(o.way.how).") }
    /// Whether they're open when somebody gets there, and until when, with who says so. It's only ever called open where somebody says that it is, and never because most places like it are.
    /// Nil when it's plain already: they're expected, or something is on there and nobody says when the doors are open.
    public func hours(_ o: Outing, isExpected: Bool = false, now: Date) -> Saying? {
        let o = o.asOf(now); guard !isPractice else { return nil }
        if let gone = gone(o) { return saying(gone, o, now: now) }
        let untimed = hasNoTimes(o, isExpected) ? untimed : nil
        if let text = [untimed, mayBeShut(o, now: now)].compactMap(\.self).joined(separator: " ").nonEmpty { return Saying(text: text) }
        if let card = o.card, case .open(let end)? = o.opening(calendar) { return saying((open(o, card, until: end), card.says(o.arrive, calendar.timeZone), true), o, now: now) }
        if let door = door(o, isExpected, now) { return saying(door, o, now: now) }
        guard !isExpected, o.showing == nil else { return nil }
        return Saying(text: o.hasDoor ? unfound : outdoors(o))
    }
    /// Nobody asks about a park, because it has no door. What's sure is that it's out in the open, and until when it's light, by the sunset the planner goes by. It may still be shut at night, so it isn't called open.
    private func outdoors(_ o: Outing) -> String {
        guard let dusk = Daylight.on(o.arrive, latitude: o.spot.latitude, longitude: o.spot.longitude, calendar: calendar)?.end, o.arrive < dusk else { return say("Out in the open.") }
        return say("Out in the open. Light \(say("until \(starting(dusk))")).")
    }
    /// "Open when you get there, until 9:30 PM." Somewhere that never shuts has no such time.
    private func open(_ o: Outing, _ card: PlaceCard, until end: Date) -> String { until(o, card, end).map { say("Open when you get there, \($0).") } ?? say("Open when you get there.") }
    /// It says which half of the day that's in, because "until 2" at ten in the morning could be either.
    private func until(_ o: Outing, _ card: PlaceCard, _ end: Date) -> String? {
        // A day that ends at midnight goes on into the next one where that begins right then.
        var end = end; while let more = card.doors(calendar.timeZone)?.open.first(where: { $0.lowerBound <= end && end < $0.upperBound }) { end = more.upperBound }
        guard end.timeIntervalSince(o.arrive) < 86400 else { return nil }
        let t = starting(end); return calendar.startOfDay(for: end) == end ? say("until midnight") : isOne(end) && Tongue.current == .spanish ? say("until one \(t)") : say("until \(t)")
    }
    /// The same in front: "Open until 9:30 PM." Nil where that's no news or nobody's word: on a holiday it says to check, a show has times of its own, and a park has no door.
    func openUntil(_ o: Outing, now: Date) -> String? {
        guard !isPractice, gone(o) == nil, o.hasDoor, o.showing?.isAllDay != false, mayBeShut(o, now: now) == nil, let card = o.card, case .open(let end)? = o.opening(calendar) else { return nil }
        return until(o, card, end).map { say("Open \($0).") } ?? say("Open day and night.")
    }
    /// That it rains, with who says so. On the front that's plain, and on the other side it leads to them.
    public func sky(_ o: Outing) -> Saying? { wet(o).map { Saying(text: $0, source: say("US weather service"), by: nil) } }
    /// Whether it's up to them to find out if it's open then. Nobody says, or it's one of the days when most doors are shut, whatever they say about the others. With a table there they know already.
    public func nobodySays(_ o: Outing, isExpected: Bool = false, now: Date) -> Bool {
        let o = o.asOf(now)
        return hasNoTimes(o, isExpected) || !isExpected && o.card != nil && o.showing == nil && o.hasDoor && (mayBeShut(o, now: now) != nil || o.opening(calendar) == nil)
    }

    /// `isExtra` is good to know and changes nothing, so it's only on the other side.
    private typealias Known = (text: String, by: PlaceCard.Source?, isExtra: Bool)
    private func known(_ o: Outing, _ isExpected: Bool, _ now: Date) -> [Known] {
        let o = o.asOf(now); return gone(o).map { [$0] } ?? inside(o, now) + [door(o, isExpected, now)].compactMap(\.self)
    }
    private func gone(_ o: Outing) -> Known? { o.card.flatMap { card in card.isGone ? (say("\(o.spot.name) has closed for good."), card.still!.by, false) : nil } }
    /// Who's on, and what's on the menu.
    private func inside(_ o: Outing, _ now: Date) -> [Known] {
        guard gone(o) == nil else { return [] }
        var all: [Known] = []
        if let show = o.showing { all.append((playing(show, now, isNext: isNext(o)), show.by, false)) }
        let menu = o.card?.menu?.by ?? .site
        if let dish = o.dish { all.append((onTheirMenu(dish.cents.map { "\(dish.name), \(price($0))" } ?? dish.name) + ".", menu, true)) }
        if o.isOffTheMenu { all.append((o.want.after.nameable.map { say("Their menu doesn't have \(bare($0)).") } ?? say("It isn't on their menu."), menu, false)) }
        return all
    }
    /// What there is to say about the door, where that isn't simply open. On a holiday another line says to check. With something on, somebody will be there to open.
    private func door(_ o: Outing, _ isExpected: Bool, _ now: Date) -> Known? {
        guard let card = o.card, o.hasDoor, mayBeShut(o, now: now) == nil, !o.hasNoTimes(calendar) else { return nil }
        return switch o.opening(calendar) {
        case .open?: nil
        case _ where isExpected: nil
        case .shut?: (shut, card.says(o.arrive, calendar.timeZone), false)
        case nil: o.showing != nil ? nil : (card.doors(calendar.timeZone) == nil ? unfound : say("We don't know if they're open that day."), nil, false)
        }
    }
    private var unfound: String { say("We couldn't find their hours.") }
    /// It goes up in place of the time they meant, so the words over it don't say which day it's on.
    private func isNext(_ o: Outing) -> Bool { switch o.miss?.inside { case .plays?, .quiet(_, _, _, false)?, .time?: true; default: false } }
    /// "Jo & the Slow Dogs, 8 PM, $15.", or "8–10 PM" where somebody says when it's over, and "tomorrow, 8 PM" for the next one there is. Where the day is there already, `now` is nil.
    func playing(_ show: Showing, _ now: Date?, isNext: Bool = false) -> String {
        let on = now.map { day(of: show.starts, now: $0) ?? say("today") }
        let what = [show.name, show.isAllDay || isNext ? on : nil, show.isAllDay ? nil : span(show), show.cents.map { $0 == 0 ? say("free") : price($0) }].compactMap(\.self).joined(separator: ", ")
        return show.state == .sold ? say("\(what). It's sold out.") : show.isAllDay ? say("\(what). The time is on their page.") : say("\(what).")
    }
    /// "8–10 PM", and "11 PM–1 AM" where the half of the day changes.
    private func span(_ show: Showing) -> String {
        let from = starting(show.starts); guard let to = show.ends.map(starting) else { return from }
        let start = from.split(whereSeparator: \.isWhitespace), end = to.split(whereSeparator: \.isWhitespace)
        return "\(start.count > 1 && start.dropFirst() == end.dropFirst() ? String(start[0]) : from)\u{2013}\(to)"
    }
    /// "8 PM" and "8:30 PM", or "20:00" where hours go up to 24. A show has a time of its own, so it says which half of the day that's in.
    func starting(_ date: Date) -> String {
        guard !is24 else { return time(date) }
        let hour = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).hour(.defaultDigits(amPM: .abbreviated))
        return date.formatted(calendar.component(.minute, from: date) == 0 ? hour : hour.minute())
    }
    /// Over a plan when nobody's there after all: since when or until when, or that what they were going for was called off, and who says so.
    func nobodyThere(_ o: Outing, leaving: Date, _ run: Run?, _ gone: Stall.Gone?, now: Date) -> Turned {
        func by(_ source: PlaceCard.Source?) -> String? { source.flatMap { by in o.card.map { self.source(by, of: $0, now: now) } } }
        if let gone { return Turned(sign: [say("CLOSED"), say("FOR GOOD")], spoken: say("Closed for good"), text: closed(gone).text, source: by(gone.by) ?? gone.by?.name, means: run?.isWanted == true ? say("Nothing was ordered.") : nil) }
        if let show = o.showing, show.state == .off {
            return Turned(sign: [say("IT'S"), say("OFF")], spoken: say("It's off"), text: say("\(show.name) was called off."), source: by(show.by), means: stays(o))
        }
        let arrive = leaving + Double(o.minutes) * 60, doors = o.card?.doors(calendar.timeZone), there = at(arrive)
        let isOpen = doors?.open.last { $0.lowerBound <= arrive }.flatMap { arrive < $0.upperBound || calendar.isDate($0.upperBound, inSameDayAs: arrive) ? $0.upperBound : nil }
        let opens = doors?.next(after: arrive).flatMap { calendar.isDate($0, inSameDayAs: arrive) ? $0 : nil }, day = day(of: arrive, now: now)
        let text = if let opens, isOpen.map({ $0 <= arrive }) ?? true { say("\(o.spot.name) opens \(when(opens, now: now)), and you'd get there \(there).") }
            else if let isOpen { say("\(o.spot.name) shuts \(when(isOpen, now: now)), and you'd get there \(there).") }
            else { day.map { $0 == say("tomorrow") ? say("\(o.spot.name) is shut tomorrow.") : say("\(o.spot.name) is shut on \($0).") } ?? say("\(o.spot.name) is shut today.") }
        return Turned(sign: [say("THEY'RE"), say("SHUT")], spoken: say("They're shut"), text: text, source: by(o.card?.says(arrive, calendar.timeZone)), means: run?.isWanted == true ? say("Nothing was ordered.") : nil)
    }
    /// Who says so, and when we read that. What the map and the list say was copied before we got to read it, sometimes weeks before, and nobody tells us how long ago. So there's no day with it.
    private func source(_ by: PlaceCard.Source, of card: PlaceCard, now: Date) -> String { by == .map || by == .list ? by.name : source(by.name, asOf: card.read.starts(calendar.timeZone), now: now) }
    /// "home by 12:30". From something without a known end nobody can say when.
    public func back(_ o: Outing) -> String { o.hasOpenEnd ? say("home when it's over") : homeBy(o.home) }
}

extension PlaceCard.Source {
    /// Whoever shows OpenStreetMap's hours says whose they are, in these words.
    /// Overture wants to be named as well, by the name of its foundation.
    var name: String { switch self { case .list: "Overture Maps Foundation"; case .site: Tip.Source.theirs.name; case .map: say("\u{00A9} OpenStreetMap contributors"); case .tickets: rawValue; case .square: "Square" } }
}
