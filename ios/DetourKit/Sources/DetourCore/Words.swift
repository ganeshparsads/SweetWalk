import Foundation

/// Every sentence that names an outing. The reward always comes first, and exercise never comes up.
public struct Words: Sendable {
    var calendar: Calendar
    public var locale: Locale
    public var degrees: Degrees
    let isPad: Bool
    /// Every board says that it's practice, and nothing sends them to a shop that isn't there. See `Practice.swift`.
    public let isPractice: Bool
    /// What it's running on, for "this phone". An iPad isn't one.
    public var device: String { isPad ? "iPad" : say("phone") }
    public init(calendar: Calendar = .current, locale: Locale = Tongue.current.locale, degrees: Degrees = .fahrenheit, isPad: Bool = false, isPractice: Bool = false) { self.calendar = calendar; self.locale = locale; self.degrees = degrees; self.isPad = isPad; self.isPractice = isPractice }

    /// Starts a new line in words that stand on a board. With "\n" it looks the same, but iOS then tells VoiceOver and Apple's check that the last line has no size, as if it were cut off.
    public static let newLine = "\u{2028}"

    public func time(_ date: Date) -> String {
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        style = style.hour(.defaultDigits(amPM: .omitted)).minute()
        let said = date.formatted(style)
        #if !canImport(Darwin)
        // Linux writes "07:31" where iOS writes "7:31". A clock with twenty-four hours keeps its zero.
        if said.hasPrefix("0"), [.oneToTwelve, .zeroToEleven].contains(locale.hourCycle) { return String(said.dropFirst()) }
        #endif
        return said
    }
    /// Spanish says "a la 1:30" and "a las 2:30".
    func isOne(_ date: Date) -> Bool { let t = time(date); return t.hasPrefix("1:") || t.hasPrefix("01:") }
    /// "at 12:30"
    public func at(_ date: Date) -> String { let t = time(date); return isOne(date) && Tongue.current == .spanish ? say("at one \(t)") : say("at \(t)") }
    /// "until 12:30"
    func until(_ date: Date) -> String { let t = time(date); return isOne(date) && Tongue.current == .spanish ? say("until one \(t)") : say("until \(t)") }
    /// "home by 12:30"
    public func homeBy(_ date: Date) -> String { let t = time(date); return isOne(date) && Tongue.current == .spanish ? say("home by one \(t)") : say("home by \(t)") }
    /// "for 12:30", and with the day if it isn't today: "for Saturday at 12:30"
    public func planned(_ date: Date, now: Date? = nil) -> String {
        if let now, let day = day(of: date, now: now) { return day == say("tomorrow") ? say("for tomorrow \(at(date))") : say("for \(day) \(at(date))") }
        let t = time(date); return isOne(date) && Tongue.current == .spanish ? say("for one \(t)") : say("for \(t)")
    }
    /// What goes with the plan that's up, for whoever is about to let go of it. Nil when that's nothing but the walk.
    public func costs(_ s: Stall) -> String? {
        guard let o = s.plan else { return nil }
        let run = s.run.flatMap { $0.id == o.id && !$0.isOff ? $0 : nil }, isOrdered = run?.isStillOn == true, isHeld = run?.mayHaveSeat == true
        let first = if isOrdered { say("Without it your order at \(o.spot.name) gets called off.") } else if isHeld { run?.news?.booking?.isTable == false ? say("Without it your spot at \(o.spot.name) is given back.") : say("Without it your table at \(o.spot.name) is given back.") } else { "" }
        let all = [first, isOrdered && isHeld ? say("So is your table.") : "", stays(o) ?? "", s.isNoted && s.noted?.whose == .theirs ? staysIn : ""].filter { !$0.isEmpty }
        return all.isEmpty ? nil : all.joined(separator: " ")
    }
    /// Two walks at the same time: where, when, and until when they'd be out.
    public func span(_ o: Outing, now: Date) -> String { [o.spot.name, when(o.leave, now: now), homeBy(o.home)].joined(separator: ", ") }
    /// Over those. Nobody is at both, so it's one or the other.
    public func eitherOr(_ count: Int) -> String { count == 2 ? say("These two are at the same time. Which one do you keep?") : say("These are at the same time. Which one do you keep?") }
    /// What they did on somebody's page or by phone, once the plan it was for is gone. Nil if there's nothing like that.
    func stays(_ o: Outing) -> String? {
        guard !o.done.isEmpty else { return o.asked.map { _ in say("You asked them, so tell them if you're not coming.") } }
        return o.done.contains { $0.number == nil } ? say("What you arranged on their site stays on until you cancel it there.") : say("What you arranged by phone stays on until you tell them.")
    }
    /// What's in their calendar and isn't ours to take out.
    private var staysIn: String { say("What's in your calendar stays there until you take it out.") }
    /// The plan as it goes in there: from leaving until they're home. What the helper has booked, or they have, goes in with its own time instead. A show without a known end gets an hour, because a calendar wants one.
    public func entry(_ o: Outing, _ run: Run?) -> Entry {
        let seat = run.flatMap { $0.id == o.id && !$0.isOff && $0.booking == .booked ? $0 : nil }, mine = seat == nil ? o.has : nil, starts = seat?.news?.booking?.starts ?? (o.isTimed ? nil : mine?.seat.starts), theirs = seat.map { held($0.news!.booking!, $0) } ?? mine.map { got($0.page, $0.seat) }
        let note = starts.map { [theirs!, say("Leave \(at($0 - Double(o.minutes) * 60)). It's \(o.minutes) minutes \(o.way.how).")] } ?? (o.showing.map { [playing($0, nil)] } ?? []) + [theirs].compactMap(\.self) + [say("\(o.minutes) minutes \(o.way.how), and the same back.")]
        let home = o.showing.map { $0.isAllDay || $0.ends != nil ? o.home : max(o.home, $0.starts + 3600 + Double(o.minutes) * 60) } ?? o.home
        return Entry(title: say("Sweet Walk: \(title(o))"), place: [o.spot.name, o.spot.address].compactMap(\.self).joined(separator: ", "), at: o.spot.at, from: starts ?? o.leave, to: starts.map { $0 + Outing.stay + Double(o.minutes) * 60 } ?? home,
                     note: (note + [say("From Sweet Walk.")]).joined(separator: "\n"))
    }
    public func month(_ day: Date) -> String {
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        style = style.month(.wide)
        return day.formatted(style)
    }
    public func sign(_ o: Outing) -> [String] { sign(o.want.items.count > 1 ? o.words : title(o)) }
    /// "Dumplings with Maya"
    public func title(_ o: Outing) -> String { o.company.map { say("\(o.words) with \(Self.short($0))") } ?? o.words }
    /// The first word on a line of its own, and the rest on the other.
    func two(_ sign: String) -> [String] { sign.split(separator: " ", maxSplits: 1).map(String.init) }
    /// The same where the first word doesn't say anything alone: it breaks where the two lines are nearest to the same length.
    func halves(_ sign: String) -> [String] {
        let words = sign.split(separator: " ")
        let all = (1..<max(words.count, 2)).map { [words.prefix($0), words.dropFirst($0)].map { $0.joined(separator: " ") } }
        return all.min { abs($0[0].count - $0[1].count) < abs($1[0].count - $1[1].count) } ?? [sign]
    }
    /// A list gets a line for each thing. Anything else is broken to fit the board.
    public func sign(_ words: String) -> [String] {
        let items = Want.items(in: words)
        if items.count > 1 { return (items.count > 4 ? Array(items.prefix(3)) + [say("+ \(items.count - 3) more")] : items).map { $0.uppercased(with: locale) } }
        return [(items.first ?? words).uppercased(with: locale)]
    }
    /// The sign and its price, for whoever hears it instead of seeing it.
    public func spoken(_ o: Outing) -> String { say("\(title(o).capitalizedFirst), \(o.minutes) minutes \(o.way.how)") }
    /// Beside the minutes, under the name of the place: until when they're open, how long somebody's there and when they're home, and after that only what isn't as usual.
    /// On most days that's two lines. That it's nice out goes without saying, or it wouldn't be up. The day is said in the words over it or in the yes. Who says until when they're open is on the other side, and so is what's on the menu.
    public func facts(_ o: Outing, isExpected: Bool = false, now: Date) -> [String] {
        let o = o.asOf(now); var back = o
        // Where the words over it say that it's after dark, once is enough.
        if case .plays(_, true, _, _)? = o.miss { back.dark = nil }
        // With only the day known, nobody can say when they're home, or how light it is then. The same goes for a film that nobody knows the time of.
        if o.showing?.isAllDay == true || o.hasNoTimes(calendar) { return [openUntil(o, now: now)].compactMap(\.self) + unusual(o, isExpected, now: now) }
        return [openUntil(o, now: now), home(back), o.way == .bike && (o.dark == true || o.isBeforeSunrise == true) ? say("Bring your bike lights.") : nil].compactMap(\.self) + unusual(o, isExpected, now: now)
    }
    /// "Stay 20 minutes, home by 1:18.", and whether it's dark by then, or still is when they leave. Nine minutes there and 38 until they're home look like a mistake to whoever doesn't know that there's time to be there in between.
    /// With something on, the line about that has from when to when, so this doesn't say it again.
    public func home(_ o: Outing) -> String {
        let line = o.showing != nil ? back(o) : say("Stay \(o.minutesThere) minutes, \(back(o))")
        let all = say("\((o.dark == true ? say("\(line), after dark") : line).capitalizedFirst).")
        return o.isBeforeSunrise == true ? "\(all) \(say("It's dark when you leave."))" : all
    }
    /// What the dark asks of them, for the other side. Nil as long as the sun is up all the way.
    public func inTheDark(_ o: Outing) -> String? {
        if o.dark == true { return say("It'll be dark on the way back, so bring a light.") }
        return o.isBeforeSunrise == true ? say("It's dark when you leave, so bring a light.") : nil
    }
    /// Up to this chance of rain it's called dry.
    static let dry = 20.0
    /// Whoever goes out in the rain has said that it's fine with them, and still hears that it rains. A good day is nothing to read about.
    /// With only the day known, nobody can say what it's like out then.
    func wet(_ o: Outing) -> String? { (o.hour?.rainPct ?? 0) > 50 && o.showing?.isAllDay != true ? out(o) : nil }
    /// What it's like out. Nil when nobody knows.
    public func out(_ o: Outing) -> String? {
        guard let warm = o.hour?.tempF.map(degrees.write) else { return nil }
        guard let rain = o.hour?.rainPct else { return say("\(warm) out.") }
        return rain > 50 ? say("Wet and \(warm).") : rain > Self.dry ? say("Mostly dry and \(warm).") : say("Dry and \(warm).")
    }
    /// What the suggestions that are up are: a better answer to the last ones, what they asked for and when, or the one that goes up by itself. Another time for what they asked for is still for that, and says which.
    /// It's the time they picked, in the words they picked it by, also where that half of the day goes on into the evening. "Tomorrow evening" over it looked like a mistake. Which hour it is stands on the yes.
    public func title(of s: Stall) -> String { if s.isReplacing { return say("Pick a new walk") }; let what = subject(s); return titled(s).map { say("\(what), \(inWords($0))") } ?? what }
    /// When they asked for, if the title says it. The first asks that were saved didn't say when, or said something there's no longer a choice for.
    private func titled(_ s: Stall) -> Ask.When? {
        switch s.wish { case .tooFar?: nil; case .notInTheMood? where s.ask?.want == nil: nil; default: s.isAnyDay == true || s.ask?.when == .soon ? nil : s.ask?.when }
    }
    private func subject(_ s: Stall) -> String {
        switch (s.wish, s.ask) {
        case (.tooFar?, _): return say("Closer")
        case (.notInTheMood?, nil), (.notInTheMood?, .minutes?): return say("Something different")
        case (.badTime?, nil): return say("Another time")
        case (nil, nil), (.gone?, nil): return s.current?.isCoached == true ? say("Suggestion from coach") : say("Today's suggestion")
        case (_, let ask?):
            return asked(ask.what, s.rules.pay)
        }
    }
    /// What they've asked for, in as many halves as they've said: "A view", "Up to 25 minutes", or "A view, up to 120 minutes by bike".
    public func asked(_ what: Ask.What, _ pay: Pay) -> String {
        let far = what.minutes.map { upTo($0, pay) }
        guard let want = what.words?.capitalizedFirst else { return far ?? "" }
        return far.map { say("\(want), \($0.lowercasedFirst)") } ?? want
    }
    public func upTo(_ most: Int, _ pay: Pay) -> String { switch pay { case .bike: say("Up to \(most) minutes by bike"); case .run: say("Up to \(most) minutes running"); case .foot, .either: say("Up to \(most) minutes") } }
    /// What will be looked for if they tap now, over the button that does. What they've left out is in it too: how far they usually go for that, or that it's for the app to find something.
    public func willLookFor(_ what: Ask.What, _ s: Stall) -> String {
        let far = upTo(s.longest(what), s.rules.pay).lowercasedFirst
        return what.words.map { say("\($0.capitalizedFirst), \(far)") } ?? say("Somewhere good, \(far)")
    }
    /// The button that goes looking: "Find dumplings", or only a walk while nobody has said what for. Nobody is found, so with somebody it's a walk too, and so it is when their words wouldn't fit on it.
    public func finds(_ what: Ask.What?) -> String {
        guard let what, let words = what.words, what.want?.kind != .person, words.count <= 22 else { return say("Find a walk") }
        return say("Find \(Lookup.isName(words) ? words : words.lowercasedFirst)")
    }
    /// Whose number that is before they've touched it, in the place where it says that it's each way. With a guest nobody knows what's usual, so it's our guess.
    public func usual(for want: Want?, _ s: Stall) -> String { !s.mayGetToKnow ? say("Our guess") : s.usual(for: want) == s.rules.longestWalk ? say("Your usual") : say("Your usual for this") }
    /// What leads from there back to when. How long can be changed on the same board, whatever it's for.
    public var change: String { say("Change how long, or when") }
    /// What a day in the calendar says about the walks that are planned for it. The square only has room for the first, so whoever listens hears how many there are, and for what. Two for the same thing are named once.
    public func planned(_ all: [Outing]) -> String? {
        let what = list(all.map(title).reduce(into: []) { if !$0.contains($1) { $0.append($1) } })
        return all.isEmpty ? nil : all.count == 1 ? say("planned, \(what)") : say("\(all.count) planned, \(what)")
    }
    /// The next walk on the start board, under its place: "12:30, 14 minutes on foot".
    public func next(_ o: Outing, now: Date) -> String { say("\(when(o.leave, now: now)), \(o.minutes) minutes \(o.way.how)").capitalizedFirst }
    /// What a friend sees, or what the poster says: "24 minutes for the view at sunset".
    public func earned(_ s: Stall.Slice) -> String {
        if s.spot?.way == .run { return s.with == s.words ? say("\(s.minutes) minutes running with \(s.words)") : say("\(s.minutes) minutes running for \(s.words)") }
        guard s.spot?.way == .bike else { return s.with == s.words ? say("\(s.minutes) minutes with \(s.words)") : say("\(s.minutes) minutes for \(s.words)") }
        return s.with == s.words ? say("\(s.minutes) minutes by bike with \(s.words)") : say("\(s.minutes) minutes by bike for \(s.words)")
    }
    /// Said right after a walk: "You walked 18 minutes for lemons, basil and pasta."
    public func went(_ s: Stall.Slice) -> String {
        let long = s.minutes == 1 ? say("one minute") : say("\(s.minutes) minutes"), isToSomebody = s.with == s.words, what = isToSomebody ? s.words : list(Want.items(in: s.words))
        return switch s.spot?.way {
        case .run: isToSomebody ? say("You ran \(long) with \(what).") : say("You ran \(long) for \(what).")
        case .bike: isToSomebody ? say("You rode \(long) with \(what).") : say("You rode \(long) for \(what).")
        default: isToSomebody ? say("You walked \(long) with \(what).") : say("You walked \(long) for \(what).")
        }
    }
    /// Which day of the streak today is, once today has a walk in it.
    public func day(_ s: Streak) -> String { s.count == 1 ? say("That's day one.") : say("That's day \(s.count).") }
    /// How long a look takes before it says something else, and how long that stays.
    public static let patience = 3.0
    /// A warm word for whoever has waited so many times that long, one after the other. After the last of them it's nil once, and then the board says what it's checking. A quick look never gets that far.
    public func meanwhile(_ turns: Int) -> String? {
        let kind = [say("Nearly there. Good walks take a moment to find."), say("Fresh air is on its way."), say("Getting started is the hardest part."), say("Any walk counts. Even a short one."), say("Something good is just around the corner."), say("A little daylight goes a long way."), say("You'll be glad you went."), say("Shoes on? We're almost ready.")]
        return turns % (kind.count + 1) == 0 ? nil : kind[turns % (kind.count + 1) - 1]
    }
    /// What happens to the streak if someone stays in today. Nil when there's nothing at stake.
    public func stayingIn(_ s: Streak, now: Date) -> String? {
        guard s.count > 0 else { return nil }
        return switch s.days[Stall.key(now, calendar)] {
        case .weather: say("The weather made today free, so your streak is safe.")
        case nil where s.passes > 0: say("A pass covers today, so your streak is safe.")
        default: nil
        }
    }
    public func date(_ day: Date) -> String {
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        style = style.month(.wide).day()
        return day.formatted(style)
    }
    public func yes(_ o: Outing, now: Date) -> String { o.goesNow ? say("Let's go") : day(of: o.leave, now: now).map { $0 == say("tomorrow") ? say("I'll go tomorrow \(at(o.leave))") : say("I'll go \($0) \(at(o.leave))") } ?? say("I'll go \(at(o.leave))") }
    /// The same on the board they're put up on. Once is enough for a day, so where the title says "tomorrow" the yes is only about the hour.
    public func yes(_ o: Outing, in s: Stall, now: Date) -> String {
        let isSaid = titled(s)?.isTomorrow == true && day(of: o.leave, now: now) == say("tomorrow")
        return isSaid && !o.goesNow ? say("I'll go \(at(o.leave))") : yes(o, now: now)
    }
    public func invitation(_ o: Outing, now: Date) -> String {
        let when = when(o.leave, now: now), rides = o.way == .bike, runs = o.way == .run
        let what = o.want.kind != .person ? o.words.capitalizedFirst : rides ? say("You, me and a bike ride") : runs ? say("You, me and a run") : say("You, me and a walk")
        if runs { return say("\(what)? I'm running to \(o.spot.name) \(when). Come with me.") }
        return rides ? say("\(what)? I'm riding my bike to \(o.spot.name) \(when). Come with me.") : say("\(what)? I'm walking to \(o.spot.name) \(when). Come with me.")
    }

    /// Under the sign on a friend's picture: "Lucky Fold, 12:30", or "Lucky Fold, Saturday at 10:30".
    public func card(_ o: Outing, now: Date) -> String { "\(o.spot.name), \(day(of: o.leave, now: now) == nil ? time(o.leave) : when(o.leave, now: now))" }

    /// How well you know somewhere, the way a neighbor would put it.
    public func known(_ place: Place?, _ name: String) -> String {
        guard let place else { return say("You and \(name) haven't met.") }
        return switch place.known {
        case .met: say("You've met once, for \(place.usual).")
        case .familiar: say("You're on nodding terms, usually for \(place.usual).")
        case .regular: say("You're a regular. The usual is \(place.usual).")
        }
    }
    public func known(_ how: Place.Known) -> String { switch how { case .met: say("Met once"); case .familiar: say("On nodding terms"); case .regular: say("A regular") } }

    /// A tip the way it's written on a board. What's off a menu says so.
    public func line(_ tip: Tip) -> String { tip.menu == true ? onTheirMenu(tip.line.hasSuffix(".") ? String(tip.line.dropLast()) : tip.line) + "." : tip.line }
    /// What there is to find, by name, for whoever hears it.
    public func found(_ tip: Tip) -> String { tip.menu == true ? onTheirMenu(tip.thing.capitalizedFirst) : tip.thing.capitalizedFirst }
    func onTheirMenu(_ words: String) -> String { say("\(words), from their menu") }

    /// Why the advice put this one first. It only gives us words like "far", and code turns them into a line, leaving out any that isn't true here.
    /// Nil when it had no hand in it. `known` is whether they've been there, and `habit` is what this one could take the place of.
    /// Where nobody could find out when they're open, nobody knows whether it's a good time either.
    /// When it was asked and didn't answer in time, that's what is said here.
    public func advised(_ o: Outing, known: Bool, habit: Swap? = nil, now: Date) -> String? {
        guard let why = o.why else { return o.isByPhone == true ? say("No answer came in time, so this \(device) chose by itself.") : nil }
        let isSure = !nobodySays(o, now: now)
        let reasons = why.compactMap { word -> String? in
            switch word {
            case .kind: say("your kind of thing")
            case .part: isSure ? say("a good time of day for it") : nil
            case .far: Taste.distance(o.minutes) == "far/short" ? say("close") : nil
            case .sky: say("right for the weather")
            case .new: known ? nil : say("somewhere new")
            case .known: known ? say("somewhere you know") : nil
            case .together: o.friend.map { say("with \(Self.short($0))") }
            case .instead: habit.map { say("there instead of \(Swap.said($0.habit))") }
            }
        }.prefix(Advice.most)
        guard let first = reasons.first else { return say("Picked with help from a large model.") }
        return reasons.count == 1 ? say("Picked because it's \(first).") : say("Picked because it's \(first), and \(reasons[1]).")
    }

    /// Who says so, and when. `inFull` names everybody who had a part in a map, in the words OpenFreeMap asks for.
    public func source(_ tip: Tip, now: Date, inFull: Bool = false) -> String {
        if tip.source == .sun { return tip.source.name }
        let makers = inFull && tip.source == .map ? ["OpenFreeMap", "\u{00A9} OpenMapTiles", say("Data from")] : []
        return source((makers + [tip.source.name]).joined(separator: " "), asOf: tip.asOf, now: now)
    }
    func source(_ name: String, asOf then: Date, now: Date) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: then), to: calendar.startOfDay(for: now)).day ?? 0
        return "\(name), \(days <= 0 ? say("today") : days == 1 ? say("yesterday") : then.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day()))"
    }
    /// When something went out or was tried: "Dec 24 at 9:20 PM".
    public func moment(_ date: Date) -> String { date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated).day().hour().minute()) }
    /// An amount to choose, in whole dollars. A week begins at $0, and that's what it says.
    public func budget(_ cents: Int) -> String { (Decimal(cents) / 100).formatted(.currency(code: "USD").precision(.fractionLength(0)).locale(locale)) }
    public func money(_ cents: Int) -> String { (Decimal(cents) / 100).formatted(.currency(code: "USD").locale(locale)) }

    /// How the runner is getting on, once they've said yes. `silent` means it isn't answering just now. Nil when there's nothing worth saying.
    /// What went wrong has had a board of its own, `trouble`, so here it's one short line.
    public func runner(_ run: Run, silent: Bool = false) -> String? {
        let order = run.news?.order ?? .init(state: .none), tell = say("Tell \(run.place) if you're not coming.")
        if isPractice { return practising(run, order, silent) }
        if run.isAtSquare == true, let said = atSquare(run, order, silent) { return said }
        if run.isOff {
            guard run.isWanted else { return nil }
            return switch run.ending {
            case .tooLate: say("The order couldn't be cancelled.") + " " + tell
            case .calling: silent ? say("No word from your helper, so the order may still be on.") + " " + tell : say("Calling off the order.")
            case .unsure: say("No telling if the order went in.") + " " + tell
            case .cancelled, .owed: say("\(run.place) knows you're not coming.")
            case .nothing: say("Nothing was ordered.")
            }
        }
        let nothing = say("No word from your helper, so don't count on it being ready.")
        return switch order.state {
        // Nobody asked for one, or they've said they'd rather go without.
        case _ where run.isLapsed == true: run.hasLeft ? say("Nothing was ordered.") : say("Your yes to the order would run out before you leave, so nothing's ordered yet.")
        case _ where !run.isWanted && order.state != .none: nil
        case .none where run.isWanted: silent ? nothing : say("Asking for it.")
        case .none: run.news?.state == .out ? say("Your helper is reading their website.") : nil
        case .waiting: !run.hasLeft ? say("Your helper places the order when you set off.") : silent ? nothing : say("The order's going in.")
        case .unpaid: run.isLetGo == true ? nil : silent ? nothing : stands(.asking, run)
        case .placed: "\(ordered(order, run)) \(say("You pay when you get there."))\(counter(order))"
        case .refused, .changed: say("Nothing was ordered.")
        case .unsure: say("Ask at \(run.place) before you order again.")
        case .cancelled: say("The order is cancelled.")
        }
    }
    /// The same where they pay for it themselves, on Square's page. Nil when that makes no difference. Only something that Square says is paid is ever called ordered, bought or paid.
    private func atSquare(_ run: Run, _ order: RunnerNews.Order, _ silent: Bool) -> String? {
        guard run.isWanted, run.hasLeft else { return order.state == .waiting && !run.isOff ? say("When you set off, you pay for it at Square.") : nil }
        if run.isOff {
            return switch run.ending {
            case .nothing: stands(.off, run)
            case .cancelled: stands(.back, run)
            case .owed: stands(.owed, run)
            case .tooLate: stands(.kept, run)
            case .unsure: run.sale != nil ? stands(.theirs, run) : say("We can't tell yet if it's called off. We'll keep asking.")
            case .calling: nil
            }
        }
        return switch order.state {
        case .unpaid where run.pay?.state == .unpaid && run.pay?.link != nil: stands(.unpaid, run)
        case .none where !silent, .waiting where !silent: stands(.asking, run)
        case .placed: "\(ordered(order, run)) \(byCard(run) ?? say("It's paid."))\(counter(order))"
        case .refused where run.pay != nil: say("Nothing was bought. You can still get it there.")
        case .unsure: stands(.unsure, run)
        case .cancelled: stands(run.pay?.state == .owed ? .owed : .back, run)
        case .none, .waiting, .unpaid, .refused, .changed: nil
        }
    }
    /// How paying for it stands, in a sentence that's true wherever it's said.
    func stands(_ state: RunnerPay.State, _ run: Run) -> String {
        if run.sale != nil { return stands(theirs: state, run) }
        return switch state {
        case .nothing, .refused: say("They couldn't sell it, so nothing was bought.")
        case .asking where run.pay?.test == true: say("Paying with Square's test card.")
        case .asking where run.alone != nil: say("The order's going in.")
        case .asking: say("Getting Square's page to pay on.")
        case .unpaid: say("Pay at Square and it'll be ready when you're there.")
        case .paid: ([run.news?.order.number.map { say("Say \($0) at the counter.") }, run.news?.order.ready.map { say("Ready \(at($0)).") }].compactMap(\.self) as [String]).joined(separator: " ")
        case .late: say("Time's up, so nothing was bought.")
        case .off: say("Called off. Nothing was bought.")
        case .back where isPractice: say("Your order is called off, and Square is sending the test money back.")
        case .back: say("Called off. Square is sending all of your money back. That can take a few days.")
        case .kept: run.news?.order.number.map { say("It's too late to call it off. It's still yours: say \($0).") } ?? say("It's too late to call it off. It's still yours.")
        case .owed where isPractice: say("Your order is called off, but Square couldn't send the test money back yet.")
        case .owed: say("Called off, but Square couldn't send your money back yet. We've been told.")
        case .unsure, .theirs: say("We can't tell right now whether it's paid. We'll keep asking.")
        }
    }
    /// The same at a real restaurant. Square gives us the page and never another word, so there's nothing here about a number, about when it's ready, or that anybody paid.
    private func stands(theirs state: RunnerPay.State, _ run: Run) -> String {
        switch state {
        case .asking: say("Getting their page at Square.")
        case .unpaid: say("Pay on their page at Square and they make it.")
        case .nothing, .refused: say("They couldn't take it just now, so nothing was bought.")
        case .late: say("Time's up, so nothing was bought.")
        case .off: say("Called off. Nothing was bought.")
        case .paid, .back, .kept, .owed, .unsure, .theirs: run.isOff ? say("If you paid, only \(run.place) can call it off. Call them.") : say("We can't see whether you paid. If you did, \(run.place) has your order.")
        }
    }
    /// A board about paying: what it is, how it stands, and until when. What it costs is in the largest letters while there's something to pay.
    public func paying(_ state: RunnerPay.State, _ run: Run, now: Date) -> Trouble {
        let order = run.news?.order ?? .init(state: .none), page = run.checkout(now: now), test = run.isTest == true && !isPractice ? say("Test money, nothing is charged.") : nil
        // Whatever this is asked for, no board says more than anybody can know.
        let nothing = two(say("NOTHING BOUGHT")), state = run.believed(state)
        func board(_ lines: [String], _ spoken: String, _ text: String, _ notes: String?...) -> Trouble { Trouble(lines: lines, spoken: spoken, text: text, note: notes.contains { $0 != nil } ? notes.compactMap(\.self).joined(separator: " ") : nil) }
        let says: Trouble = switch state {
        case .asking: board(two(say("ONE MOMENT")), say("One moment"), stands(state, run), "\(thing(order)).")
        case .unpaid where run.sale != nil: board([price(order.cents), say("ON THEIR PAGE")], say("\(price(order.cents)) on their page"), "\(list(order.items).capitalizedFirst). \(stands(state, run))", say("Tax and fees are added there. Only \(run.place) can cancel or refund it."), run.pay?.until.map { say("You have \(until($0)).") }, run.alone.map(gotReady))
        case .theirs: board([say("ASK THEM"), say("FIRST")], say("Ask them first"), stands(state, run))
        case .unpaid: board([price(order.cents), say("AT SQUARE")], say("\(price(order.cents)) at Square"), "\(list(order.items).capitalizedFirst). \(stands(state, run))", run.pay?.until.map { say("You have \(until($0)).") }, run.alone.map(gotReady), test)
        case .paid: board(two(say("ALL PAID")), say("All paid"), stands(state, run), "\(thing(order)).", test)
        case .late: board(nothing, say("Nothing bought"), stands(state, run), isPractice ? nil : say("You can still get it there."))
        case .nothing, .refused, .off: board(nothing, say("Nothing bought"), stands(state, run))
        case .back: board([say("ORDER"), say("CANCELLED")], say("Order cancelled"), stands(state, run))
        case .kept: board(two(say("STILL YOURS")), say("Still yours"), stands(state, run))
        case .owed: board(two(say("MONEY'S STUCK")), say("Money's stuck"), stands(state, run))
        case .unsure: board(two(say("NOT SURE YET")), say("Not sure yet"), stands(state, run), page == nil ? nil : say("Your page is still open."), page == nil ? nil : test)
        }
        return practising(says)
    }
    /// For the card on the lock screen. Nobody has to open the app at the counter for it.
    public func inPocket(_ run: Run?) -> String? {
        guard let run, run.isAtSquare == true, run.isWanted, let order = run.news?.order, order.state == .placed else { return nil }
        return order.number.map { say("Say \($0) at the counter.") }
    }
    /// The same for a table or a spot, on the plan and on the way there. Nil when there's nothing worth saying, and what went wrong has had its board here too.
    public func seat(_ run: Run, silent: Bool = false) -> Line? {
        guard run.seat != nil, !run.isOff, let booking = run.news?.booking else { return nil }
        let isTable = booking.isTable
        switch booking.state {
        case .none: return Line(text: silent ? say("No word from your helper, so don't count on it being held.") : isTable ? say("Asking them for your table.") : say("Asking them for your spot."))
        case .booked: return Line(heading: isTable ? say("They have your table") : say("They have your spot"), text: held(booking, run))
        case .unsure: return Line(text: isTable ? say("Ask \(run.place) if they have a table for you.") : say("Ask \(run.place) if they have a spot for you."))
        case .refused, .cancelled: return nil
        }
    }
    /// "For 2 at 6:30. Your number is T7." What's on comes first, if it's a spot at something.
    private func held(_ booking: RunnerNews.Booking, _ run: Run) -> String {
        let (starts, party) = if case .book(_, let starts, let party)? = run.seat?.deal?.what { (booking.starts ?? starts, booking.party ?? party) } else { (booking.starts ?? .distantPast, booking.party ?? 1) }
        let first = booking.isTable ? say("For \(party) \(at(starts)).") : party > 1 ? say("\(booking.what.capitalizedFirst), for \(party) \(at(starts)).") : "\(booking.what.capitalizedFirst) \(at(starts))."
        return ([first] + (booking.number.map { [say("Your number is \($0).")] } ?? [])).joined(separator: " ")
    }
    /// Something that stands on the board about what's been arranged.
    public struct Line: Hashable, Sendable { public var heading: String?, text: String; public init(heading: String? = nil, text: String) { self.heading = heading; self.text = text } }

    /// Above that, once an order is set or in: what it is, and then when it's ready.
    public func heading(_ run: Run) -> String? {
        guard run.isWanted, !run.isOff, let order = run.news?.order else { return nil }
        return switch order.state {
        case .waiting where !run.hasLeft: thing(order)
        // Nobody tapped for this one, so that it was ordered, and where, is the news. When it's ready stands under it.
        case .placed where run.alone != nil: say("Ordered at \(run.place)")
        case .placed: order.ready.map { say("Ready \(at($0))") } ?? say("It's ordered")
        case .unpaid where run.alone != nil && run.sale != nil && run.pay?.state == .unpaid: say("Your cart at \(run.place) is ready")
        default: nil
        }
    }
    /// The same as a sentence, for what has been ordered. One that nobody tapped for says so, and when it's ready.
    func ordered(_ order: RunnerNews.Order, _ run: Run) -> String { "\(thing(order))\(run.alone.map { ", " + limit($0) } ?? "").\(run.alone == nil ? "" : order.ready.map { " " + say("Ready \(at($0)).") } ?? "")" }
    /// "Dumplings, $9.50"
    func thing(_ order: RunnerNews.Order) -> String { "\(list(order.items).capitalizedFirst), \(price(order.cents))" }
    /// What to say so they know which one it is, on a line of its own.
    func counter(_ order: RunnerNews.Order) -> String { order.number.map { Self.newLine + say("Say \($0) at the counter.") } ?? "" }

    /// What could be ready for them, next to the button that says yes to it. What it is, what it costs and where it's paid are never apart from each other or from the button.
    /// In very large words there's no room for all of that at once. So then it's said in two parts, and the second one has what counts.
    public struct Offer: Equatable, Sendable { public var text, button: String, parts: [String] }
    /// `theirs` is what a real restaurant is called. It gets the order once they've paid on its page, and from then on it's between the two of them. So everything we can't do for them is said before the yes.
    public func offer(_ deal: Deal, atSquare: Bool = false, theirs: String? = nil) -> Offer {
        let price = price(deal.cents), thing = ["\(list(deal.items).capitalizedFirst), \(price).", comes(to: deal.told)].compactMap(\.self).joined(separator: " ")
        if isPractice { return Offer(text: "\(thing) \(say("You pay on Square's test page, once you've set off.")) \(testMoney)", button: say("Have it ready, \(price)"), parts: [say("You pay on Square's test page, once you've set off."), "\(thing) \(testMoney)"]) }
        if let theirs {
            let then = say("You pay there once you've set off. After that \(theirs) tells you when it's ready, and only they can cancel or refund it."), first = "\(thing) \(say("Tax and fees are added on Square's page."))"
            return Offer(text: "\(first) \(then)", button: say("Have it ready, \(price)"), parts: [first, then])
        }
        if atSquare { return Offer(text: "\(thing) \(say("You pay for it yourself at Square, once you've set off."))", button: say("Have it ready, \(price)"), parts: [thing, say("You pay for it yourself at Square, once you've set off.")]) }
        return Offer(text: "\(thing) \(say("Your helper orders it when you set off, and you pay there."))", button: say("Have it ready, \(price)"), parts: [say("Your helper orders it when you set off."), "\(thing) \(say("You pay there."))"])
    }
    /// "That makes $57.50 this week." It stands with the price, above the button that says yes to both.
    private func comes(to told: Int?) -> String? { told.map { say("That makes \(price($0)) this week.") } }
    /// On the helper's page, once a week can come to more than they're used to. Nil below that.
    public func tellsPast(_ rules: Rules) -> String? { rules.week > Rules.toldPast ? say("That's more than \(budget(Rules.toldPast)) a week. Before an order takes you past that, it tells you what your week comes to.") : nil }
    /// What there is to do ahead, above the button for it. Where nothing can be done there's no button either.
    public struct Proposal: Equatable, Sendable { public var heading, text: String, button: String?, parts: [String] = [] }
    /// `canCall` is whether this device can. Where it can't they ask from another one, so the number is in the words.
    public func proposal(_ ahead: Ahead, for o: Outing, _ run: Run? = nil, canCall: Bool = true, now: Date? = nil) -> Proposal {
        let off = run?.isOffThisMonth == true ? say("Your helper can't order until next month.") : nil
        switch ahead {
        case .ready(let deal, _): let offer = offer(deal, atSquare: run?.isAtSquare == true, theirs: run?.sale == nil ? nil : o.spot.name); return Proposal(heading: say("It could be waiting for you"), text: offer.text, button: offer.button, parts: offer.parts)
        case .byItself(let deal):
            let thing = "\(list(deal.items).capitalizedFirst), \(price(deal.cents)).", pays = isPractice ? testMoney : run?.sale != nil ? say("It gets your cart ready, and you pay on their page at Square.") : run?.isAtSquare == true ? say("It's paid at Square, once you've set off.") : say("You pay there.")
            return Proposal(heading: say("Your helper orders this when you leave"), text: "\(thing) \(pays)", button: nil, parts: [thing, pays])
        case .turnOn: return Proposal(heading: say("It could be waiting for you"), text: say("Your helper can order ahead for you once you say how much it may spend in a week. It asks you before every order."), button: say("Set a weekly limit"))
        case .signIn(let open?, _): return Proposal(heading: open.isTable ? say("Want a table?") : open.what.capitalizedFirst, text: open.isTable ? say("Your helper can hold one once you've signed in. It costs nothing.") : say("Your helper can hold your spot once you've signed in. It costs nothing."), button: say("Sign in"))
        case .signIn(nil, _): return Proposal(heading: say("It could be waiting for you"), text: say("Your helper can order ahead for you once you've signed in. It asks you before every order."), button: say("Sign in"))
        case .early(let deal, let from):
            let thing = "\(list(deal.items).capitalizedFirst), \(price(deal.cents)).", then = calendar.isDate(from, inSameDayAs: o.leave) ? say("You can say yes on the morning you go.") : say("You can say yes from the evening before.")
            return Proposal(heading: say("It could be waiting for you"), text: "\(thing) \(then)", button: nil, parts: [thing, then])
        case .hold(let open) where open.isTable: return Proposal(heading: say("Want a table?"), text: say("Your helper can hold one for you. It costs nothing."), button: say("Hold a table"))
        case .hold(let open): return Proposal(heading: open.times.count == 1 ? "\(open.what.capitalizedFirst) \(at(open.times[0]))" : open.what.capitalizedFirst, text: say("Your helper can hold your spot. It costs nothing."), button: say("Hold my spot"))
        case .page(let page), .could(let page):
            let heading = page.to == .order ? say("Order ahead?") : page.to == .table ? say("Want a table?") : say("Want a spot?")
            // Nobody has read there that it takes a ticket. It's only the page about what's on.
            if page.by == nil, page.url.absoluteString == o.showing?.url { return Proposal(heading: heading, text: say("It has a page of its own on their site. If you need a ticket you get it there, then come back here."), button: say("Open its page")) }
            return Proposal(heading: heading, text: theirs(page), button: button(page))
        case .ask(let page, let seat):
            let heading = page.to == .table ? say("Want a table?") : say("Want a spot?"), question = asks(page, seat, now: now)
            if page.isText { return Proposal(heading: heading, text: say("Your message says this, and you send it: \(question)"), button: button(page)) }
            return canCall ? Proposal(heading: heading, text: say("Call and ask them: \(question)"), button: button(page)) : Proposal(heading: heading, text: say("This \(device) can't call, so ask at \(page.number?.text ?? ""): \(question)"), button: say("I asked them"))
        case .asked(let page, let seat): return Proposal(heading: say("You asked them"), text: say("No answer yet.") + " " + asks(page, seat, now: now), button: say("They answered"))
        case .maybe(let page) where page.to == .table: return Proposal(heading: say("Want a table?"), text: say("If \(o.spot.name) takes bookings, you'll find that on their site. Then come back here."), button: say("Open their site"))
        case .maybe(let page): return Proposal(heading: say("Order ahead?"), text: [off, say("If \(o.spot.name) takes orders online, you order and pay on their site, then come back here.")].compactMap(\.self).joined(separator: " "), button: button(page))
        case .there where o.friend != nil && o.kind.keeps == .table: return Proposal(heading: say("Just walk in"), text: say("We found no way to book a table at \(o.spot.name)."), button: nil)
        case .there: return Proposal(heading: say("Buy it there"), text: off ?? say("We couldn't find a website for \(o.spot.name), so there's no ordering ahead."), button: nil)
        }
    }
    private func theirs(_ page: Page) -> String {
        switch page.to {
        case .order: page.by.map { say("You order and pay on \($0), then come back here.") } ?? say("You order and pay on their site, then come back here.")
        case .table: page.by.map { say("You book it on \($0), then come back here.") } ?? say("You book it on their site, then come back here.")
        case .spot: page.by.map { say("You sign up on \($0), and that page has the price. Then come back here.") } ?? say("You sign up on their site, and that page has the price. Then come back here.")
        }
    }
    /// What to ask somebody there, in our words and with nothing in it but what, for how many and when. "Do you have a table for 2 today at 7:00?"
    public func asks(_ page: Page, _ seat: Seat, now: Date?) -> String {
        let then = then(seat, now)
        return page.to == .table ? say("Do you have a table for \(seat.party) \(then)?") : say("Do you have room for \(seat.party) \(then)?")
    }
    /// The same as a message, ready to send. With `isOff` they have it and aren't coming. Nobody's name is in it, nor where they are, nor anything a page of theirs has said.
    public func message(_ page: Page, _ seat: Seat, isOff: Bool = false, now: Date) -> String {
        guard isOff else { return say("Hi! \(asks(page, seat, now: now))") }
        let then = then(seat, now)
        return page.to == .table ? say("Hi! We can't come, so please cancel the table for \(seat.party) \(then). Thank you!") : say("Hi! I can't come, so please cancel for \(seat.party) \(then). Thank you!")
    }
    /// "today at 7:00", "Saturday at 7:00". Whoever hears it isn't looking at the plan, so the day is always in it.
    private func then(_ seat: Seat, _ now: Date?) -> String { now.map { day(of: seat.starts, now: $0) == nil ? say("today \(at(seat.starts))") : when(seat.starts, now: $0) } ?? at(seat.starts) }
    /// Says whose page it opens, or which number.
    public func button(_ page: Page) -> String {
        if let number = page.number { return page.isText ? say("Text \(number.text)") : say("Call \(number.text)") }
        return switch page.to {
        case .order: page.by.map { say("Order on \($0)") } ?? say("Order on their site")
        case .table: page.by.map { say("Book a table on \($0)") } ?? say("Book a table on their site")
        case .spot: page.by.map { say("Sign up on \($0)") } ?? say("Sign up on their site")
        }
    }
    /// Which time, and for how many. The time is on the board in large letters, and both are on the button that says yes to it.
    public func holding(_ open: Openings, at starts: Date, for party: Int) -> Proposal {
        Proposal(heading: open.isTable ? say("A table \(at(starts))") : say("A spot \(at(starts))"), text: say("It costs nothing. Dropping the plan gives it back."),
                 button: open.isTable ? say("Hold it for \(party) \(at(starts))") : party == 1 ? say("Hold my spot \(at(starts))") : say("Hold \(party) spots \(at(starts))"))
    }
    /// What that time makes of the walk, and then all that's in the way of it, the weather first. Whoever holds it has read that.
    public func timed(_ then: Timed, now: Date) -> (when: String, against: String?) {
        let back = then.isDark ? say("\(homeBy(then.home)), after dark") : homeBy(then.home), leave = then.leave.map { say("Leave \(when($0, now: now)).") }
        let weather = then.weather.map { reason in let (why, source) = stay(reason); return (source.map { "\($0): \(why)" } ?? why) + (why.last?.isPunctuation == true ? "" : ".") }
        let against = weather + [then.isEarly ? say("That's earlier than you like to go out.") : nil, then.isLate ? say("That's later than you like to be home.") : nil, then.busy.map { say("You have something else \(at($0)).") }, then.isOut ? say("Nobody should be out in that.") : nil].compactMap(\.self)
        return ([leave, say("\(back.capitalizedFirst)."), then.isBeforeSunrise ? say("It's dark when you leave.") : nil].compactMap(\.self).joined(separator: " "), against.isEmpty ? nil : against.joined(separator: " "))
    }
    /// The same in large letters, on two lines.
    public func holdingSign(_ open: Openings, at starts: Date) -> [String] { [open.isTable ? say("A TABLE") : say("A SPOT"), at(starts).uppercased(with: locale)] }

    /// What the plan says in large letters, once something's been arranged: that it will be ready, that they've ordered or booked it themselves, or when their table is.
    public func plan(_ o: Outing, _ run: Run?) -> (lines: [String], spoken: String) {
        if run?.isSet == true, run?.sale == nil { return ([say("IT'LL BE"), say("READY")], say("It'll be ready")) }
        if isPractice { return ([say("TRY IT"), say("OUT")], say("Try it out")) }
        if o.did(.order) != nil { return (two(say("ALL ORDERED")), say("All ordered")) }
        if let run, !run.isOff, run.booking == .booked, let starts = run.news?.booking?.starts { return ([say("SEE YOU"), at(starts).uppercased(with: locale)], say("See you \(at(starts))")) }
        if let seat = o.has?.seat, !o.isTimed { return ([say("SEE YOU"), at(seat.starts).uppercased(with: locale)], say("See you \(at(seat.starts))")) }
        if o.did(.table) != nil { return (two(say("ALL BOOKED")), say("All booked")) }
        if o.did(.spot) != nil { return (two(say("YOU'RE IN")), say("You're in")) }
        return ([say("SEE YOU"), say("OUT THERE")], say("See you out there"))
    }

    /// They're back from a page, or have somebody there on the phone. Only they know what happened there. What to ask stands here too, because this is what's up while they call.
    public func asking(_ page: Page, _ o: Outing, now: Date? = nil) -> Trouble {
        if let number = page.number, let seat = o.seat(on: page) {
            let isTable = page.to == .table
            return Trouble(lines: [say("GOT A"), isTable ? say("TABLE?") : say("SPOT?")], spoken: isTable ? say("Got a table?") : say("Got a spot?"), text: say("\(asks(page, seat, now: now)) Tell us what they said."), note: "\(o.spot.name), \(number.text)")
        }
        return switch page.to {
        case .order: Trouble(lines: [say("DID YOU"), say("ORDER?")], spoken: say("Did you order?"), text: page.isCheckout ? say("We can't see whether you paid, so tell us.") : page.by.map { say("We can't see what you do on \($0), so tell us.") } ?? say("We can't see what you do on \(o.spot.name)'s site, so tell us."), note: nil)
        case .table: Trouble(lines: [say("GOT A"), say("TABLE?")], spoken: say("Got a table?"), text: say("We can't see your booking, so tell us how it went."), note: nil)
        case .spot: Trouble(lines: [say("GOT A"), say("SPOT?")], spoken: say("Got a spot?"), text: say("We can't see your sign-up, so tell us how it went."), note: nil)
        }
    }
    /// They have it, and only they know for when.
    public func forWhen(_ page: Page) -> Trouble {
        Trouble(lines: two(say("WHAT TIME?")), spoken: say("What time?"), text: say("Pick the time they gave you. Your plan goes by that, so you leave when it suits."), note: nil)
    }
    /// The answers to that. The second one goes on without it, or looks for something else where there's no point in going without.
    public func answers(_ page: Page) -> (yes: String, no: String) {
        switch page.to { case .order: (say("Yes, it's ordered"), say("No, I'll buy it there")); case .table: (say("Yes, it's booked"), say("No, I'll just go")); case .spot: (say("Yes, I'm in"), say("No, show me other plans")) }
    }
    /// Dropping the plan doesn't cancel what they did on somebody else's page.
    public func dropping(_ page: Page, _ o: Outing) -> Trouble {
        if let number = page.number {
            let isTable = page.to == .table
            return Trouble(lines: two(isTable ? say("CANCEL THE TABLE?") : say("CANCEL YOUR SPOT?")), spoken: isTable ? say("Cancel the table?") : say("Cancel your spot?"), text: say("They have you down, so only they can cancel it. Tell them at \(number.text) before you drop the plan."), note: nil)
        }
        let check = say("Check there before you drop the plan.")
        return switch page.to {
        case .order: Trouble(lines: two(say("CANCEL THE ORDER?")), spoken: say("Cancel the order?"), text: (page.by.map { say("You ordered on \($0), so only they can cancel it.") } ?? say("You ordered from \(o.spot.name), so only they can cancel it.")) + " " + check, note: nil)
        case .table: Trouble(lines: halves(say("GIVE UP THE TABLE?")), spoken: say("Give up the table?"), text: (page.by.map { say("You booked on \($0), so only they can cancel it.") } ?? say("You booked on their site, so only they can cancel it.")) + " " + check, note: nil)
        case .spot: Trouble(lines: halves(say("GIVE UP YOUR SPOT?")), spoken: say("Give up your spot?"), text: (page.by.map { say("You signed up on \($0), so only they can cancel it.") } ?? say("You signed up on their site, so only they can cancel it.")) + " " + check, note: nil)
        }
    }

    /// What went wrong with an order, or what's about to happen to it, on a board of its own.
    public struct Trouble: Equatable, Sendable { public var lines: [String], spoken, text: String, note: String? }
    /// `deal` is what they can say yes to now, if there's anything.
    public func trouble(_ snag: Run.Snag, _ run: Run, _ deal: Deal? = nil) -> Trouble {
        let nothing = (lines: [say("NOTHING"), say("ORDERED")], spoken: say("Nothing ordered")), buy = isPractice ? nil : say("You can still go and buy it there."), much = say("That's more than you let your helper spend this week.")
        let says: Trouble = switch snag {
        case .unsigned: Trouble(lines: nothing.lines, spoken: nothing.spoken, text: say("This \(device) couldn't sign your yes, so nobody was asked for anything."), note: buy)
        // Turned off while it was waiting to go in.
        case .refused where run.isOverWeek: Trouble(lines: nothing.lines, spoken: nothing.spoken, text: run.mayNotOrder ? say("Ordering ahead is off, so nothing was ordered.") : much, note: buy)
        case .refused: Trouble(lines: nothing.lines, spoken: nothing.spoken, text: run.order == .cancelled ? say("The order is cancelled.") : run.hasNoPrice ? noPrice(run.place) : run.refusal.map { "\(reasons($0))." } ?? say("Your helper couldn't order it."), note: buy)
        case .silent: Trouble(lines: [say("NO WORD"), say("YET")], spoken: say("No word yet"), text: say("Your helper isn't answering, so don't count on it being ready."), note: buy)
        // There's nobody to ask at a shop that isn't there.
        case .unsure where isPractice: Trouble(lines: two(say("NOT SURE YET")), spoken: say("Not sure yet"), text: say("We don't know if your order went through."), note: nil)
        case .unsure: Trouble(lines: [say("ASK ABOUT"), say("YOUR ORDER")], spoken: say("Ask about your order"), text: say("We don't know if your order went through."), note: say("Ask at \(run.place) before you order again."))
        // What they said yes to is read from the yes itself, so it can't be anything but that. What it is now stands last, right above the button that says yes to it.
        case .seatUnsigned: Trouble(lines: two(say("NOTHING HELD")), spoken: say("Nothing held"), text: say("This \(device) couldn't sign your yes, so nobody was asked for anything."), note: nil)
        case .seatRefused: seatGone(run)
        case .seatSilent: Trouble(lines: [say("NO WORD"), say("YET")], spoken: say("No word yet"), text: say("Your helper isn't answering, so don't count on it being held."), note: nil)
        case .seatUnsure: Trouble(lines: [say("ASK THEM"), say("FIRST")], spoken: say("Ask them first"), text: run.news?.booking?.isTable == false ? say("We don't know if they have your spot.") : say("We don't know if they have your table."), note: say("Ask \(run.place) before you count on it."))
        // Another device of theirs has ordered too, and this one has only just heard of it.
        case .changed where run.isAboutTheWeek:
            Trouble(lines: [say("PAST \(budget(Rules.toldPast))"), say("THIS WEEK")], spoken: say("Past \(budget(Rules.toldPast)) this week"), text: say("This \(device) didn't know about everything you've ordered this week, so nothing was ordered."),
                    note: ["\(thing(run.news!.order)).", comes(to: run.news!.order.week), run.isWithinLimit ? pays(run) : much].compactMap(\.self).joined(separator: " "))
        case .changed: Trouble(lines: [say("THE PRICE"), say("CHANGED")], spoken: say("The price changed"), text: run.yes?.deal.map { run.alone == nil ? say("You said yes to \(price($0.cents)), so nothing was ordered.") : say("It was \(price($0.cents)) when you said you'd go, so your helper didn't order it.") } ?? say("Nothing was ordered."),
                               note: say("\(list(run.news!.order.items).capitalizedFirst), now \(price(run.news!.order.cents)).") + " " + (comes(to: deal?.told).map { $0 + " " } ?? "") + (run.isWithinLimit ? pays(run) : much))
        }
        return practising(says)
    }
    /// Where they'd pay for it, now that it takes another yes.
    private func pays(_ run: Run) -> String { run.sale != nil ? say("Tax and fees are added on Square's page.") : run.isAtSquare == true ? say("You'd pay at Square.") : say("You'd still pay there.") }
    /// Somebody else has it, or the helper wasn't let. What's left is on the button.
    private func seatGone(_ run: Run) -> Trouble {
        let left = run.news?.booking?.times?.isEmpty == false, starts: Date? = if case .book(_, let starts, _)? = run.seat?.deal?.what { starts } else { nil }
        guard run.isTaken else { return Trouble(lines: two(say("NOTHING HELD")), spoken: say("Nothing held"), text: run.seatRefusal.map { "\(reasons($0))." } ?? say("Your helper couldn't hold it."), note: nil) }
        return Trouble(lines: [say("THAT TIME'S"), say("GONE")], spoken: say("That time's gone"), text: starts.map { say("Somebody else has \(time($0)) now, so nothing is held for you.") } ?? say("Nothing is held for you."), note: left ? nil : say("There's no other time either."))
    }
    /// Calling off a walk calls its order off too, so that comes first.
    public func cancelling(_ run: Run) -> Trouble {
        if isPractice { return practising(Trouble(lines: two(say("CANCEL THE ORDER?")), spoken: say("Cancel the order?"), text: say("Your helper can try to cancel your order at \(run.place)."), note: say("If it isn't ready yet, you get the test money back."))) }
        if run.sale != nil { return Trouble(lines: two(say("CANCEL THE ORDER?")), spoken: say("Cancel the order?"), text: say("If you paid, only \(run.place) can call it off. Call them."), note: nil) }
        return Trouble(lines: two(say("CANCEL THE ORDER?")), spoken: say("Cancel the order?"), text: say("Your helper can try to cancel your \(list(run.yes?.deal?.items ?? run.news?.order.items ?? [])) at \(run.place)."), note: (run.isAtSquare == true ? say("If it isn't ready yet, you get all of your money back.") + " " : "") + say("It still counts toward this week's spending."))
    }
    /// How the order stands: for the plan that's up, or for the one that was just called off. After Back, the one that was called off has the first word, because it isn't on any more.
    public func order(_ s: Stall, silent: Bool = false) -> String? {
        // They're going in weather that the runner's own rule won't have.
        if let run = s.run, run.isWanted, run.isSurelyOff, run.isOff, run.id == s.current?.id, s.current?.outlook?.mayOrder == false { return say("The shop won't make it ready in this weather. Get it there.") }
        // They're going without it, because of what it costs now. They know that.
        if let run = s.run, run.isOff, run.order == .changed, run.id == s.current?.id { return nil }
        let now = latest(s).flatMap { runner($0, silent: silent) }
        guard let former = s.former, s.run?.isWanted != true else { return now }
        // What became of their money is news for as long as there's nothing else on.
        if former.isAtSquare == true, former.hasLeft { return runner(former, silent: silent) }
        // Calling it off came too late, but they're going after all.
        if s.current != nil, former.order == .placed, former.isDone { return say("The order couldn't be cancelled, so it may still be waiting for you.") }
        if s.current != nil, former.order == .unsure { return say("We don't know if your order went through.") + " " + say("Ask at \(former.place) before you order again.") }
        guard former.isSurelyOff else { return runner(former, silent: silent) }
        return s.current == nil ? now : say("It isn't ordered any more.") + (now.map { " " + $0 } ?? "")
    }
    private func latest(_ s: Stall) -> Run? { s.run.flatMap { $0.id == s.current?.id || s.current == nil && $0.isOff ? $0 : nil } }
    /// The same for a table on the plan, on the walk and once they're there. And then what they did by themselves.
    public func seats(_ s: Stall, silent: Bool = false) -> [Line] {
        guard let o = s.current else { return [] }
        let isPlan = if case .going = s.phase { true } else { false }
        let mine = s.run.flatMap { $0.id == o.id ? seat($0, silent: silent) : nil } ?? (s.run?.seat != nil ? nil : s.former.flatMap { $0.seat == nil ? nil : after($0, silent: silent) })
        // On the plan itself there's more to say about that, and a button for it.
        let asked = isPlan ? nil : o.asked.flatMap { told in told.seat.map { Line(heading: say("You asked them"), text: say("No answer yet.") + " " + got($0)) } }
        return [mine, asked].compactMap(\.self) + o.done.map { did($0, o, isPlan: isPlan) }
    }
    /// Under the title once a plan is called off: how it ended for the order and for the table, the bigger news first. Nil if there was neither. What they did by themselves nobody here can call off.
    public func closing(_ s: Stall, silent: Bool = false) -> String? {
        let food = orderEnding(s)?.weight ?? 0, table = seated(s)?.seatEnding?.weight ?? 0
        // The one sentence that a shop knows they're not coming would be at odds with one that it may not.
        let ordered = food == 1 && table > 1 && latest(s)?.isAtSquare != true ? say("Your order is cancelled.") : order(s, silent: silent), held = givenBack(s, silent: silent)
        let all = (table > food ? [held, ordered] : [ordered, held]) + [s.before?.phase.outing.flatMap(stays), s.isLeftIn ? staysIn : nil]
        return all.contains { $0 != nil } ? all.compactMap(\.self).joined(separator: " ") : nil
    }
    /// They gave it up and came back to the plan after all.
    private func after(_ former: Run, silent: Bool) -> Line? {
        switch former.seatEnding {
        case .tooLate: Line(text: say("It couldn't be given back, so \(former.place) may still hold it for you."))
        case .unsure: Line(text: say("We don't know if they still hold it.") + " " + say("Ask \(former.place) before you count on it."))
        case .cancelled: Line(text: say("They don't hold it for you any more."))
        case .calling: Line(text: giving(former, silent: silent))
        case nil, .nothing, .owed: nil
        }
    }
    private func giving(_ run: Run, silent: Bool) -> String { silent ? say("No word from your helper, so they may still hold it.") + " " + say("Tell \(run.place) if you're not coming.") : say("Giving it back.") }
    /// For a table or a spot that goes back with the plan.
    private func givenBack(_ s: Stall, silent: Bool) -> String? {
        guard let run = seated(s), let ending = run.seatEnding else { return nil }
        let isTable = run.news?.booking?.isTable != false, tell = say("Tell \(run.place) if you're not coming.")
        return switch ending {
        case .nothing: say("Nothing was held.")
        case .calling: giving(run, silent: silent)
        case .cancelled: orderEnding(s) == nil ? say("\(run.place) knows you're not coming.") : isTable ? say("Your table is given back.") : say("Your spot is given back.")
        case .tooLate: (isTable ? say("Your table couldn't be given back.") : say("Your spot couldn't be given back.")) + " " + tell
        case .unsure, .owed: say("No telling if they still hold it.") + " " + tell
        }
    }
    /// The one whose table went back with the plan. If a table from before Back may still be held, it's that one.
    private func seated(_ s: Stall) -> Run? {
        let before = s.run?.seat == nil ? s.former.flatMap { $0.mayHaveSeat ? $0 : nil } : nil
        return (before ?? latest(s)).flatMap { $0.isOff ? $0 : nil }
    }
    /// "For 2 at 7:00."
    private func got(_ seat: Seat) -> String { say("For \(seat.party) \(at(seat.starts)).") }
    /// The same, with who has it from them.
    private func got(_ page: Page, _ seat: Seat) -> String { "\(got(seat)) \(how(page))" }
    private func how(_ page: Page) -> String {
        if page.number != nil { return say("You asked them by phone.") }
        return page.to == .table ? page.by.map { say("Booked on \($0).") } ?? say("Booked on their site.") : page.by.map { say("You signed up on \($0).") } ?? say("You signed up on their site.")
    }
    /// What they did on a page of the place's, or by phone, the way they told us.
    private func did(_ page: Page, _ o: Outing, isPlan: Bool) -> Line {
        switch (page.to, page.by) {
        case (.order, let by) where isPlan: Line(heading: o.words.capitalizedFirst, text: (by.map { say("Ordered on \($0).") } ?? say("Ordered from \(o.spot.name).")) + " " + say("They have your receipt and pickup time."))
        case (.order, let by): Line(heading: say("Pick up your order"), text: by.map { say("\(o.words.capitalizedFirst), ordered on \($0).") } ?? say("\(o.words.capitalizedFirst), ordered on their site."))
        case (.table, _), (.spot, _): Line(heading: page.to == .table ? say("They have your table") : say("They have your spot"), text: o.has.map { got($0.page, $0.seat) } ?? how(page))
        }
    }

    /// What stands on the board once a plan is called off. An order on its way is the news then, and it's never said to be cancelled before it is. If there's bigger news about a table, it's that.
    public func calledOff(_ s: Stall) -> [String] {
        let order = orderEnding(s)
        if let run = seated(s), let table = run.seatEnding, order.map({ $0.weight < table.weight }) ?? true {
            return switch table {
            case .nothing: [say("CALLED"), say("OFF")]
            case .calling: two(say("GIVING IT BACK"))
            case .cancelled: run.news?.booking?.isTable == false ? two(say("SPOT GIVEN BACK")) : two(say("TABLE GIVEN BACK"))
            case .tooLate: two(say("COULDN'T GIVE IT BACK"))
            case .unsure, .owed: two(say("STILL HELD?"))
            }
        }
        return switch order {
        case nil: [say("CHANGE"), say("OF PLAN")]
        case .nothing: [say("CALLED"), say("OFF")]
        case .calling: [say("CALLING"), say("IT OFF")]
        case .cancelled: [say("ORDER"), say("CANCELLED")]
        case .tooLate: [say("COULDN'T"), say("CANCEL")]
        case .unsure: [say("STILL"), say("ON?")]
        case .owed: two(say("MONEY'S STUCK"))
        }
    }
    /// How it ended for what the helper had for a plan that's called off. Nil if there was nothing.
    public func ending(_ s: Stall) -> Run.Ending? { [orderEnding(s), seated(s)?.seatEnding].compactMap(\.self).max { $0.weight < $1.weight } }
    private func orderEnding(_ s: Stall) -> Run.Ending? {
        // The same order that `order` talks about.
        let run = if let former = s.former, s.run?.isWanted != true, !former.isSurelyOff { former } else { latest(s) }
        return run.flatMap { $0.isOff && $0.isWanted ? $0.ending : nil }
    }
    /// What to pay at the counter, and what to say there. Nil unless the shop has said that there's an order.
    public func pickUp(_ run: Run?) -> String? {
        guard let run, run.order == .placed, !run.isOff, let order = run.news?.order else { return nil }
        return "\(thing(order)). \(byCard(run) ?? (run.isAtSquare == true ? say("It's paid.") : say("You pay here.")))\(counter(order))"
    }
    /// About their order, once they're there. Where they've paid for it at Square, or called that off, the money is news here too.
    public func atTheCounter(_ run: Run?) -> Line? {
        let isWaiting = say("There's an order waiting"); if run?.hasIt == nil, let text = pickUp(run) { return Line(heading: isWaiting, text: text) }
        // They've paid for it and went without it. What to say there is still theirs.
        if run?.hasIt == false, run?.isAtSquare == true, let text = pickUp(run) { return Line(heading: say("Still yours"), text: text) }
        guard let run, run.isAtSquare == true, run.isWanted, run.hasLeft else { return nil }
        guard run.isOff else { return run.order == .unsure || run.sale != nil && run.hasSeenPage == true ? Line(text: stands(.unsure, run)) : nil }
        return run.ending == .nothing || run.ending == .calling ? nil : runner(run).map { Line(heading: run.ending == .tooLate ? isWaiting : nil, text: $0) }
    }
    /// Something it tried that nobody asked for, and what that leaves them with. The rule that stopped it is on the page about its errands.
    public struct Blocked: Equatable, Sendable { public var tried, after: String }
    /// Nil when it only did its job.
    public func stopped(_ run: Run) -> Blocked? {
        guard let errand = run.overreach else { return nil }
        // The first thing anybody would wonder is what this means for what they did ask for. Without an order on, that's nothing at all.
        let left = run.isStillOn ? say("Your own order is still on.") : run.isWanted ? nil : say("Nothing was ordered.")
        return Blocked(tried: say("Your helper tried to \(did(errand).lowercasedFirst)."), after: [say("You didn't ask for that, so it was blocked."), left].compactMap(\.self).joined(separator: " "))
    }
    /// Under the walk. The phone goes away first, and for good on a bike.
    public func onTheWay(_ o: Outing, left: Int) -> String {
        if isPractice { return say("Nobody has to walk in practice.") + Self.newLine + say("Tap I'm there when you've seen enough.") }
        guard left > 0 else { return say("You should be at \(o.spot.name) about now.") }
        return (o.way == .bike ? say("Phone away while you ride.") : say("Phone away, eyes up.")) + Self.newLine + (left > 1 ? say("\(o.spot.name) in \(left) minutes.") : say("\(o.spot.name) in a minute."))
    }
    /// What the rules said about it. More than one can have something to say.
    public func why(_ errand: Errand) -> String? { errand.why.map(reasons) }
    /// One after another, and some of them are two sentences long.
    func reasons(_ why: String) -> String {
        var rest = why.components(separatedBy: ". ")[...], said: [String] = []
        while !rest.isEmpty {
            func line(_ n: Int) -> String { rest.prefix(n).joined(separator: ". ") }
            // The shortest there are words for. A warning has only its own name in front of it, so that's never part of a longer one.
            let n = (1...rest.count).first { ($0 == 1 || !line($0).hasSuffix(" in effect")) && say(kept: line($0)) != line($0) } ?? 1
            said.append(measured(line(n)) ?? say(kept: line(n))); rest = rest.dropFirst(n)
        }
        return said.joined(separator: ". ")
    }
    /// What it measured comes as "Chance of rain (%) is 92", and nobody talks like that.
    private func measured(_ why: String) -> String? {
        guard let m = why.wholeMatch(of: /(Chance of rain|Temperature|Wind) \((?:%|F|mph)\) is (unknown|-?[\d.]+)/) else { return nil }
        let number = Double(String(m.2)), whole = number.map { Int($0.rounded()) }
        return switch m.1 {
        case "Temperature": number.map { say("It's \(degrees.write($0)) out") } ?? say("The forecast doesn't say how warm it is")
        case "Wind": whole.map { say("The wind is at \($0) mph") } ?? say("The forecast doesn't say how windy it is")
        default: whole.map { say("The chance of rain is \("\($0)%")") } ?? say("The forecast doesn't say whether it'll rain")
        }
    }
    /// What it did or tried. The runner writes that in English, in a few set ways, so those can be said in any language.
    /// `shared/runner.json` has every one of them, and a test goes through that.
    public func did(_ errand: Errand) -> String { did(errand.did) + (errand.upTo.map { ", " + say("up to \(budget($0))") } ?? "") }
    func did(_ text: String) -> String {
        if let m = text.wholeMatch(of: /Read (.+?)(, which has moved)?/) { let site = say(kept: String(m.1)); return m.2 == nil ? say("Read \(site)") : say("Read \(site), which has moved") }
        if let m = text.wholeMatch(of: /Order (.+?)(?: for (\$[\d.,]+))?( somewhere else| by itself)?/) {
            let what = m.1 == "something else" ? say("something else") : times(String(m.1)), all = m.2.map { say("\(what) for \(String($0))") } ?? what
            return switch m.3 { case nil: say("Order \(all)"); case " by itself": say("Order \(all) by itself"); default: say("Order \(all) somewhere else") }
        }
        if let m = text.wholeMatch(of: /Note that it may order (.+) by itself/) { return say("Note that it may order \(held(String(m.1))) by itself") }
        if let m = text.wholeMatch(of: /Note your yes to (.+)/) { return say("Note your yes to \(held(String(m.1)))") }
        if let m = text.wholeMatch(of: /Hold (.+)/) { return say("Hold \(held(String(m.1)))") }
        return say(kept: text)
    }
    /// "a fortune cookie twice". What we have a word for is said in their language, and a dish that only the shop knows stays as it is.
    private func times(_ thing: String) -> String {
        if let m = thing.wholeMatch(of: /(.+) (\d+) times/) { return say("\(say(kept: String(m.1))) \(String(m.2)) times") }
        return thing.wholeMatch(of: /(.+) twice/).map { say("\(say(kept: String($0.1))) twice") } ?? say(kept: thing)
    }
    /// "a table for 2", "a spot at Folding night", "dumplings for $9.50"
    private func held(_ text: String) -> String {
        if let m = text.wholeMatch(of: /a table for (\d+)/) { return say("a table for \(String(m.1))") }
        if let m = text.wholeMatch(of: /a spot at (.+)/) { return say("a spot at \(m.1 == "something else" ? say("something else") : String(m.1))") }
        return text.wholeMatch(of: /(.+) for (\$[\d.,]+)/).map { say("\(times(String($0.1))) for \(String($0.2))") } ?? text
    }
    /// "dumplings and a milk bun". The same thing more than once is said once, with how many.
    func list(_ items: [String]) -> String { Self.names(Self.counted(items).map(Self.many)) }

    public struct Note: Equatable, Sendable {
        public var title, body: String
        /// A line between the two, for whom it comes from.
        public var subtitle: String?
        /// What it can be answered with right there, and the walk that's about.
        public var answers: [Answer] = [], about: Outing.ID?
        public init(title: String, body: String) { self.title = title; self.body = body }
    }
    /// A plan for another day than the one it was made on doesn't say to leave. Nobody has looked at the weather since.
    public func nudge(_ o: Outing, now: Date) -> Note {
        guard calendar.isDate(o.leave, inSameDayAs: now) else { return Note(title: say("\(heading(o)) \(at(o.leave))?"), body: say("Open me and I'll check the weather first.")) }
        return Note(title: heading(o), body: say("Leave in ten minutes. \(o.spot.name) is \(o.minutes) minutes away."))
    }
    /// On the last board of setup, before iOS asks whether it may send any: which ones a plan has, and what else there is. `friends` is for whoever has an account, because nobody else can be asked along.
    public func notices(friends: Bool) -> String { friends ? say("Two reminders for each plan: ten minutes before you leave, and when you should be there. More only if something gets in the way or a friend asks you along.") : say("Two reminders for each plan: ten minutes before you leave, and when you should be there. More only if something gets in the way.") }
    /// On the lock screen on the way there. Whoever rides is told about their ride.
    public static func coming(_ o: Outing) -> String { o.way == .bike ? say("Phone away. Riding to \(o.spot.name).") : o.way == .run ? say("Phone away. Running to \(o.spot.name).") : say("Phone away. \(o.spot.name) is coming up.") }
    public func arrival(_ o: Outing) -> Note { Note(title: heading(o), body: say("You should be at \(o.spot.name) about now.")) }
    public func teaser(_ w: Want) -> Note { Note(title: say("\(heading(w))?"), body: w.kind == .person ? say("See where you could go together today.") : say("See what it costs today, in minutes.")) }
}

// MARK: - When it isn't quite what was asked, and the weather

extension Words {
    /// "tomorrow" or "Saturday". Nil for today.
    func day(of date: Date, now: Date) -> String? {
        switch calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0 {
        case ..<1: nil
        case 1: say("tomorrow")
        default: date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(.wide))
        }
    }
    /// "at 10:30", "tomorrow at 10:30", "Saturday at 10:30"
    public func when(_ date: Date, now: Date) -> String { day(of: date, now: now).map { $0 == say("tomorrow") ? say("tomorrow \(at(date))") : say("\($0) \(at(date))") } ?? at(date) }

    /// What stands above the lead when there's something to say: why it isn't quite what they asked for, and under that what the weather service says about it.
    public struct Above: Equatable, Sendable { public var about: String?; public var weather: Weather? }
    /// Something about the weather. `sign` is ours and has six words at most, and one tap shows the rest: all the service says, in its own words. The gravest is up in full from the start.
    public struct Weather: Equatable, Sendable { public var sign, text: String; public var source: String?; public var isGrave = false }
    /// A warning, or one of the limits, which have few words anyway.
    func weather(_ reason: Sky.Reason, source: String?) -> Weather {
        guard case .warning(let alert) = reason else { return Weather(sign: say(kept: reason.words), text: say(kept: reason.words), source: source) }
        return Weather(sign: say("Weather warning"), text: say(kept: alert.words), source: source, isGrave: reason.isFinal)
    }
    /// "Coastal flood warning until 12 PM", or from when on for one that comes after `first`, when they could set off. It's the name the service gives it, and it can last a day, so a clock with twelve hours says which half.
    func warns(of alert: Sky.Alert, from first: Date, now: Date) -> String {
        // An English name stays one in any other language, the way it's written.
        let name = Tongue.current == .english ? alert.event.lowercased().capitalizedFirst : alert.event.inNormalLetters
        func hour(_ date: Date) -> String {
            // Whoever looks after midnight at a walk from last evening is on that day by now, and it needs no name.
            let t = starting(date), named = calendar.isDate(date, inSameDayAs: first) ? nil : self.day(of: date, now: now)
            guard let day = named else { return Tongue.current == .spanish ? (isOne(date) ? "la " : "las ") + t : t }
            let at = isOne(date) && Tongue.current == .spanish ? say("at one \(t)") : say("at \(t)")
            return day == say("tomorrow") ? say("tomorrow \(at)") : say("\(day) \(at)")
        }
        if let from = alert.from, from > first { return say("\(name) from \(hour(from))") }
        guard let end = alert.until else { return say("\(name) in effect") }
        if end == calendar.startOfDay(for: end), calendar.isDate(end - 1, inSameDayAs: first) { return say("\(name) until midnight") }
        return say("\(name) until \(hour(end))")
    }
    /// The warning that has moved a suggestion: the reason itself, what the service says, and when they'd have left without it.
    private func warning(behind miss: Miss?) -> (reason: Sky.Reason, alert: Sky.Alert, leave: Date)? {
        guard let warned = miss?.warned, let reason = warned.reasons.first(where: \.isWarning), case .warning(let alert) = reason else { return nil }
        return (reason, alert, warned.leave)
    }
    /// What such a suggestion says, before anything else that's true about it. That nothing was to be had at the time they meant isn't what has moved it on that same day, so nobody says that as well.
    private func moved(_ miss: Miss, _ o: Outing, _ now: Date) -> String? {
        guard let (_, alert, leave) = warning(behind: miss) else { return nil }
        let (who, warned): (String?, Miss) = if case .seeing(let who, let miss) = miss { (who, miss) } else { (nil, miss) }
        guard case .warned(_, _, let besides) = warned else { return nil }
        let rest = if let besides, !isOnlyWhen(besides, leave, now) { who.map { about($0, besides) } ?? nextBest(besides, o) ?? about(besides) } else { who.map { say("This is the next good time to see \($0).") } ?? say("This is the next good time.") }
        return say("\(warns(of: alert, from: leave, now: now)). \(rest)")
    }
    /// Whether it only says that there was nothing at the time they meant, and the warning is on that day.
    private func isOnlyWhen(_ miss: Miss, _ leave: Date, _ now: Date) -> Bool {
        let when: Ask.When? = switch miss { case .time(let when, _), .shut(_, let when, _, false), .quiet(_, let when, _, false): when; case .next(_, nil): .now; default: nil }
        switch miss { case .time, .shut(_, _, _, false), .quiet(_, _, _, false), .next(_, nil): break; default: return false }
        let ahead = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: leave)).day
        return when.map { ahead == ($0.isTomorrow ? 1 : 0) } ?? (0...1).contains(ahead ?? 2)
    }
    /// Nil when there's nothing. On a plan only the weather matters.
    public func above(_ o: Outing, isPlan: Bool = false, now: Date = .now) -> Above? {
        let said = isPlan ? [] : [o.isListed == true ? say("It's on your Want to go list.") : nil, o.miss.map { moved($0, o, now) ?? nextBest($0, o) ?? self.about($0) }, opens(o, now: now), later(o), unpicked(o), hoped(o).map { "\($0) \(say("Places like this often do."))" }].compactMap(\.self), about = said.isEmpty ? nil : said.joined(separator: " ")
        if let reason = o.outlook?.despite.first { return Above(about: about, weather: weather(reason, source: say("You said go anyway"))) }
        // What has moved it, small and with its end, and behind that in the service's own words.
        if !isPlan, let (reason, alert, leave) = warning(behind: o.miss) { return Above(about: about, weather: Weather(sign: warns(of: alert, from: leave, now: now), text: say(kept: alert.words), source: say("US weather service"), isGrave: reason.isFinal)) }
        if let news = o.outlook?.news { return Above(about: about, weather: Weather(sign: say("Weather news"), text: say(kept: news.words), source: say("US weather service"))) }
        return about.map { Above(about: $0) }
    }
    /// The same in four words at most, for the front of a card, where it's the largest thing. What they asked for is said over it. All of it is on the other side, and VoiceOver hears all of it right away.
    /// It's only ever about the place on this card. "They're all shut then" was about others, and next to a name that looked as if that one were shut.
    public func inShort(_ o: Outing) -> String? {
        // What stands in the way is the news, and that it's on their list is on the other side then.
        guard let miss = o.miss else { return (o.isHope ? nil : later(o, inShort: true)) ?? (o.isListed == true ? say("On your Want to go list.") : unpicked(o, inShort: true) ?? hoped(o, inShort: true)) }
        return switch miss.inside {
        case .plays: beyond(miss.inside)
        // After one half of a day comes the other, and that can be the one before it.
        case .time(.tomorrowMorning?, _), .time(.tomorrowAfternoon?, _), .gap: say("The closest good time.")
        // No button says it here, because nobody goes to a park in the dark.
        case .now(.tooDark), .next(_, .tooDark?): hurdle(.tooDark).map { "\($0.capitalizedFirst)." }
        case .now, .next, .time, .shut(_, _, _, false), .quiet(_, _, _, false), .warned: say("The next good time.")
        case .never: say("The next best thing.")
        // Within two hours by bike isn't nearby.
        case .near where o.gives != nil: say("The next best thing.")
        case .near, .other, .shut(_, _, _, true), .quiet(_, _, _, true): say("Something else nearby.")
        case .list, .unlisted: say("Not on your list.")
        case .far, .unfit, .again(.tooFar): say("This is the closest.")
        case .again: say("This one again.")
        case .unknown: say("This one's for now.")
        case .unsure: say("All the map found.")
        case .dark, .beforeSunrise, .late, .early, .seeing: nil
        }
    }
    /// There's none within how far they said, and that can be a long way. So nobody says that what goes up is close by.
    private func nextBest(_ miss: Miss, _ o: Outing) -> String? {
        guard o.gives != nil, case .near(let words, let most) = miss else { return nil }
        return words.map { say("No \(bare($0)) within \(most) minutes. This is the next best thing.") } ?? say("Nothing like that within \(most) minutes. This is the next best thing.")
    }
    /// Something else goes up while every door is shut that they asked about. Then they hear when the first of those opens.
    private func opens(_ o: Outing, now: Date) -> String? { if case .shut(_, _, let next?, true)? = o.miss?.inside { say("The first one opens \(when(next, now: now)).") } else { nil } }
    /// Of two things they typed, only the first is looked for, and nobody should have to wonder what became of the other.
    private func later(_ o: Outing, inShort: Bool = false) -> String? {
        guard let later = o.want.later else { return nil }
        if inShort { return later.split(separator: " ").count <= 3 ? say("Then \(later).") : say("The first of two.") }
        return say("\(later) comes after this. Ask for it then.").capitalizedFirst
    }
    /// What goes up in place of something they've named says that already.
    private func unpicked(_ o: Outing, inShort: Bool = false) -> String? {
        switch o.miss?.inside { case .list?, .unlisted?, .again?: nil; default: o.isUnpicked == true && o.isListed != true ? inShort ? say("Not on your list.") : say("This isn't on your list.") : nil }
    }
    /// It's only the kind of place that makes it, so nobody promises that it's there. In front there's room for two words of theirs, and what they typed stands over it anyway.
    private func hoped(_ o: Outing, inShort: Bool = false) -> String? {
        guard o.isHope else { return nil }
        guard let words = o.want.after.nameable, !inShort || words.split(separator: " ").count <= 2 else { return say("They may have it.") }
        return say("They may have \(words).")
    }
    private func about(_ miss: Miss) -> String {
        if case .seeing(let who, let miss) = miss { return about(who, miss) }
        guard let own = ownLimits(miss) else { return besides(miss) }
        switch miss.inside {
        case .now, .next, .time(.now, false): return notNow(own.map(\.now), miss.inside)
        case .never(let words?, _): return say("For \(words) \(wouldBe(miss, own)). This is the next best thing.")
        case .never(nil, _): return say("For that \(wouldBe(miss, own)). This is the next best thing.")
        case .time: return say("\(wouldBe(miss, own).capitalizedFirst). This is the next one.")
        case let miss: return besides(miss)
        }
    }
    /// "You'd be home after dark and after 8." It's what somebody asked for, and this is all there is against it. They say when they go, so nothing else is said about it and nothing is asked.
    func beyond(_ miss: Miss) -> String? {
        guard case .plays(_, let isDark, let after, let before) = miss else { return nil }
        let home = [isDark ? say("after dark") : nil, after.map { say("after \(clock($0))") }].compactMap(\.self)
        return [before.map { say("You'd leave before \(clock($0)).") }, home.isEmpty ? nil : say("You'd be home \(joined(home)).")].compactMap(\.self).joined(separator: " ").nonEmpty
    }
    /// What it says under NOTHING FITS.
    public func nothingFits(_ s: Stall, now: Date = .now) -> String {
        if let who = s.toSee?.words { return nothingFits(who, s, now: now) }
        let span = s.ask?.when.map(inWords) ?? say("today or tomorrow")
        switch s.nothingFits {
        case .shut(_, _, let next, _)?: return [shut(s.nothingFits!), next.map { say("The first one opens \(when($0, now: now)).") }].compactMap(\.self).joined(separator: " ")
        case .quiet(_, _, let next, _)?: return [shut(s.nothingFits!), next.map { say("The next one starts \(when($0, now: now)).") }].compactMap(\.self).joined(separator: " ")
        default: break
        }
        guard let miss = s.nothingFits, let own = ownLimits(miss) else { return s.limits.afterDark ? say("Nothing fits \(span).") : say("Nothing fits \(span) and gets you home before dark.") }
        return s.ask?.isNow == true ? notNow(own.map(\.now), miss.inside) : say("\(wouldBe(miss, own).capitalizedFirst), so nothing fits \(span).")
    }
    /// The limits of their own that are in the way: as a reason not to go now, and as when they'd be home. Nil when it's none of them.
    func ownLimits(_ miss: Miss) -> [(now: String, home: String)]? {
        switch miss {
        case .dark(let inner), .beforeSunrise(let inner):
            let then: Date? = switch inner.inside { case .now(.dark(let then)), .next(_, .dark(let then)?): then; default: nil }
            // Before the day has started, and before the sun is up, dark is what it still is.
            let isEarly = switch (miss, inner) { case (.beforeSunrise, _), (_, .early): true; default: false }
            return [(then.map { say("it gets dark \(at($0))") } ?? (isEarly ? say("it's still dark out") : say("it's dark out")), isEarly ? say("in the dark") : say("after dark"))] + (ownLimits(inner) ?? [])
        case .late(let hour, _): return [(say("you'd be home after \(clock(hour))"), say("after \(clock(hour))"))]
        case .early(let hour, _): return [(say("it isn't \(clock(hour)) yet"), say("before \(clock(hour))"))]
        case .seeing(_, let miss), .warned(_, _, let miss?): return ownLimits(miss)
        default: return nil
        }
    }
    /// What going would come to: home after dark or after their last hour, or out before the sun is.
    func wouldBe(_ miss: Miss, _ own: [(now: String, home: String)]) -> String {
        switch miss {
        case .seeing(_, let miss): wouldBe(miss, own)
        case .beforeSunrise: say("you'd be out \(joined(own.map(\.home)))")
        default: say("you'd be home \(joined(own.map(\.home)))")
        }
    }
    func joined(_ some: [String]) -> String { some.count == 2 ? say("\(some[0]) and \(some[1])") : some.joined() }
    /// One sentence about why it can't be now. Whoever named something hears that this is the next time for it.
    private func notNow(_ why: [String], _ miss: Miss) -> String {
        let why = joined(why).capitalizedFirst
        switch miss {
        case .next(let words, .tooEarly(let then)?): return say("Before \(clock(then)) is early for \(words ?? say("that")), so this is the next good time.")
        case .next(let words, .tooLate(let then)?): return say("After \(clock(then)) is late for \(words ?? say("that")), so this is the next good time.")
        case .next(let words?, _): return why.isEmpty ? say("This is the next good time for \(words).") : say("\(why), so this is the next good time for \(words).")
        case .next(nil, _): return why.isEmpty ? say("This is the next good time for that.") : say("\(why), so this is the next good time for that.")
        default: return say("\(why), so nothing fits right now.")
        }
    }
    func hurdle(_ hurdle: Miss.Hurdle) -> String? {
        switch hurdle {
        case .dark(let then?): say("it gets dark \(at(then))")
        case .dark(nil): say("it's dark out")
        case .busy(let then): say("you're busy \(at(then))")
        case .busyUntil(let then): say("you're busy \(until(then))")
        case .tooDark: say("it's too dark out")
        // Those are about what they named, so they're a sentence of their own.
        case .tooEarly, .tooLate: nil
        }
    }
    /// "After dark is fine": the button that lifts them.
    public func fine(_ miss: Miss?) -> String { say("\(joined((miss.flatMap(ownLimits) ?? []).map(\.home)).capitalizedFirst) is fine") }
    private func besides(_ miss: Miss) -> String {
        switch miss {
        case .near(let words?, let most): say("No \(bare(words)) within \(most) minutes. This is close by.")
        case .near(nil, let most): say("Nothing like that within \(most) minutes. This is close by.")
        case .other(let words?): say("No other \(bare(words)) nearby. This is close by.")
        case .other(nil): say("Nothing else like that nearby. This is close by.")
        case .list(let most): say("Nothing on your list within \(most) minutes. This is close by.")
        case .unlisted: say("This isn't on your list, and it's close by.")
        case .far(let most, false): say("Nothing within \(most) minutes. This is the closest.")
        case .far(let most, true): say("Nothing else within \(most) minutes. This is the closest.")
        case .unfit(let most): say("Nothing that fits within \(most) minutes. This is the closest.")
        case .time(nil, false): say("Nothing fits today or tomorrow. This is the next one.")
        case .time(.soon, false): say("Nothing fits in the next two hours. This is the next one.")
        case .time(.laterToday, false): say("Nothing fits later today. This is the next one.")
        case .time(.tomorrow, false): say("Nothing fits tomorrow. This is the next one.")
        case .time(nil, true): say("No other time fits today or tomorrow. This is the next one.")
        case .time(.soon, true): say("No other time fits in the next two hours. This is the next one.")
        case .time(.laterToday, true): say("No other time fits later today. This is the next one.")
        case .time(.tomorrow, true): say("No other time fits tomorrow. This is the next one.")
        case .time(.now, false): say("Nothing fits right now. This is the next one.")
        case .time(.now, true): say("Nothing else fits right now. This is the next one.")
        case .time(.tonight, false): say("Nothing fits tonight. This is the next one.")
        case .time(.tonight, true): say("No other time fits tonight. This is the next one.")
        // Only the halves of a day are left. The morning comes before the afternoon that has nothing, so "next" would be wrong.
        case .time(let half?, false) where half.isHalf: say("Nothing fits \(inWords(half)). This is the closest time.")
        case .time(let half?, true) where half.isHalf: say("No other time fits \(inWords(half)). This is the closest time.")
        // Nothing before the time they've said goes up, so whatever does comes after it.
        case .time(let when?, false): say("Nothing fits \(inWords(when)). This is the next one.")
        case .time(let when?, true): say("No other time fits \(inWords(when)). This is the next one.")
        case .gap(let gap): say("Nothing fits \(within(gap)). This is the closest time.")
        case .now(let why), .next(_, let why?): notNow([hurdle(why)].compactMap(\.self), miss)
        case .next(_, nil): notNow([], miss)
        case .never(let words?, false): say("No good time for \(words). This is the next best thing.")
        case .never(nil, false): say("No good time for that. This is the next best thing.")
        case .never(let words?, true): say("No other time for \(words). This is the next best thing.")
        case .never(nil, true): say("No other time for that. This is the next best thing.")
        case .again(.tooFar): say("There's nothing closer that fits.")
        case .again(.badTime): say("There's no other time that fits.")
        case .again(.notInTheMood), .again(.gone): say("There's nothing else that fits.")
        case .unknown(let when) where when.isTomorrow: say("No forecast for tomorrow. This one is for now.")
        case .unknown(.tonight): say("No forecast for tonight. This one is for now.")
        case .unknown: say("No forecast for later. This one is for now.")
        case .unsure: say("The map only answered part of it. This is what it found.")
        case .shut(_, _, _, let isOther): "\(shut(miss)) \(isOther ? say("This is close by.") : say("This is the next good time."))"
        // The weather or their calendar can be in the way of one before it.
        case .quiet(.known, _, _, false): "\(shut(miss)) \(say("This is the next good time."))"
        case .quiet(_, _, _, let isOther): "\(shut(miss)) \(isOther ? say("This is close by.") : say("This is the next one."))"
        case .plays(let why, _, _, _): [why.map { if case .quiet = $0 { shut($0) } else { besides($0) } }, beyond(miss)].compactMap(\.self).joined(separator: " ")
        case .dark(let miss), .beforeSunrise(let miss), .late(_, let miss), .early(_, let miss): besides(miss)
        case .warned(_, _, let miss): miss.map(besides) ?? say("This is the next good time.")
        case .seeing(let who, let miss): besides(who, miss)
        }
    }
    /// That there's nobody there at the time they meant, whatever goes up instead.
    private func shut(_ miss: Miss) -> String {
        switch miss {
        case .shut(let what, let when, _, _):
            let isKnown = what != .open && what != .openNear, span = when.map(inWords) ?? (isKnown ? say("today and tomorrow") : say("today or tomorrow"))
            return switch what {
            case .it(let words?): say("For \(words), everything near you is shut \(span).")
            case .it(nil): say("Everything like that near you is shut \(span).")
            case .list: say("Everything on your list that's near you is shut \(span).")
            case .all: say("Everything near you is shut \(span).")
            case .open: say("We know of nothing like that open \(span).")
            case .openNear: say("We know of nothing near you that's open \(span).")
            // What's on at certain hours is never said that way.
            case .known(let words, let ahead): unknown(words, ahead ? nil : span)
            }
        case .quiet(let what, let when, _, _):
            let span = when.map(inWords) ?? say("today or tomorrow")
            // "No theater near you" is said over the theater that plays tomorrow. So it's about what's on, and only as far as we know.
            return switch what { case .known(let words, let ahead): unknown(words, ahead ? nil : span); case .it(let words?): unknown(words, span); default: say("Nothing's on near you \(span).") }
        default: return ""
        }
    }
    /// Nobody we know of plays then. Without a time it's about the next seven days, which is as far as we look.
    private func unknown(_ words: String?, _ span: String?) -> String {
        let then = span ?? say("in the next seven days")
        return words.map { say("For \($0), we know of nothing that's on near you \(then).") } ?? say("We know of nothing like that on near you \(then).")
    }
    /// English says "no bookshop", and Spanish "no hay una librería".
    func bare(_ words: String) -> String { Tongue.current == .english ? words.replacing(#/^(?:an?|some)\s/#.ignoresCase(), with: "") : words }

    /// One of a few can be past their limit, when it's what they asked for. Nil if it isn't.
    /// Whoever has said both how far and what for hears which of the two it gives up: "12 minutes farther.", or "Not a view, but by bike and within 120."
    public func apart(_ o: Outing, limit: Int) -> String? {
        switch o.gives {
        case .far(let more)?: more == 1 ? say("One minute farther.") : say("\(more) minutes farther.")
        case .other(let words, let most)?: switch (o.way, words) {
            case (.bike, let words?): say("Not \(words), but by bike and within \(most).")
            case (.bike, nil): say("Something else, by bike and within \(most).")
            case (.run, let words?): say("Not \(words), but a run within \(most).")
            case (.run, nil): say("Something else, a run within \(most).")
            case (.foot, let words?): say("Not \(words), but within \(most) minutes.")
            case (.foot, nil): say("Something else, within \(most) minutes.")
            }
        case nil: o.minutes > limit ? say("Farther than your \(limit) minutes.") : nil
        }
    }

    /// Why it's later than they said they could leave, in one short line. Nil when it isn't, and when nobody knows why.
    public func waits(_ o: Outing) -> String? {
        switch o.waits {
        case .shut(let then)?: say("They open \(at(then)).")
        case .weather(let reason, let then)?: "\(say(kept: reason.words)) \(until(then))."
        case .busy(let then)?: say("You're busy \(until(then)).")
        case .dark(let then)?: say("It's dark \(until(then)).")
        case nil: nil
        }
    }

    /// Why to stay in, and who says so.
    public func stay(_ reason: Sky.Reason) -> (why: String, source: String?) { (say(kept: reason.words), reason.isWarning ? say("US weather service") : nil) }
    /// What's in the way besides that and only up to them: "It's dark out." or "You'd be home after dark and after 8." Nil when it's the weather alone.
    public func besidesTheWeather(_ s: Stall) -> String? {
        guard let miss = s.storm?.own, let own = ownLimits(miss) else { return nil }
        return "\((s.ask?.isNow == true ? joined(own.map(\.now)) : wouldBe(miss, own)).capitalizedFirst)."
    }
    /// The same for STAY IN: small as a sign, and in full behind it. Nil for what there's nothing more to read about.
    public func warning(_ reason: Sky.Reason) -> Weather? { if case .warning = reason { weather(reason, source: say("US weather service")) } else { nil } }
    /// Over a plan that was fine when they said yes to it: what's happened, and what that means for whatever's been arranged for it.
    public struct Turned: Equatable, Sendable {
        public var sign: [String], spoken, text: String
        /// Who says so, or their very words with who said them before that.
        public var source, means: String?
    }
    public func turned(_ s: Stall, now: Date = .now) -> Turned? {
        guard let storm = s.storm, let plan = storm.plan else { return nil }
        let run = s.run.flatMap { $0.id == plan.id && !$0.isOff ? $0 : nil }
        if let event = storm.clash?.first, storm.reasons.isEmpty {
            let text = [landed(event, on: plan), s.later.map { worksToo($0, insteadOf: plan, now: now) }].compactMap(\.self).joined(separator: " ")
            return Turned(sign: [say("SOMETHING"), say("CAME UP")], spoken: say("Something came up"), text: text, source: say("Your calendar"), means: arranged(plan, run))
        }
        guard let reason = storm.reasons.first else { return nobodyThere(plan, leaving: storm.walk, run, s.closing(plan.spot.key, plan.card, now), now: now) }
        let means = meaning(plan, reason, run)
        if reason.isRain { return Turned(sign: [say("RAIN'S"), say("COMING")], spoken: say("Rain's coming"), text: rain(storm, plan), source: nil, means: means) }
        guard case .warning(let alert) = reason else {
            let isWind = if case .limit(.wind, _) = reason { true } else { false }
            return Turned(sign: isWind ? two(say("WINDY OUT")) : [say("WEATHER"), say("TURNED")], spoken: isWind ? say("Windy out") : say("Weather turned"), text: "\(stay(reason).why).", source: nil, means: means)
        }
        // What it comes to is said in a plain sentence, and then in the service's own words.
        let isWind = alert.event.contains("Wind") && !alert.event.contains("Chill"), end = alert.until.map { until($0) }
        let what = isWind ? end.map { say("Strong wind is likely \($0).") } ?? say("Strong wind is likely.") : end.map { say("There's a weather warning \($0).") } ?? say("There's a weather warning.")
        let after = s.later.flatMap { later in alert.until != nil && calendar.isDate(later.leave, inSameDayAs: plan.leave) ? isWind ? say("It should be calm by \(clock(later.leave)).") : say("It should be over by \(clock(later.leave)).") : nil }
        return Turned(sign: isWind ? two(say("WINDY OUT")) : two(say("WEATHER WARNING")), spoken: isWind ? say("Windy out") : say("Weather warning"),
                      text: [what, after].compactMap(\.self).joined(separator: " "), source: say("US weather service: \"\(say(kept: alert.words))\""), means: means)
    }
    /// "It starts around 12, before you're home. It's dry again at 3."
    private func rain(_ storm: Storm, _ plan: Outing) -> String {
        guard let wet = storm.wet else { return say("Rain is likely before you're home.") }
        let start = wet.from > (storm.isLeaving ? storm.walk : plan.leave) ? say("It starts around \(clock(wet.from)), before you're home.") : say("Rain is likely when you'd leave.")
        return [start, wet.dry.map { say("It's dry again \(at($0)).") }].compactMap(\.self).joined(separator: " ")
    }
    /// "Go now anyway", or for a plan that's hours away "Go at 5:30 anyway".
    public func goAnyway(_ s: Stall, now: Date) -> String {
        guard let plan = s.plan, !s.wasLeaving, plan.leave.timeIntervalSince(now) > 900 else { return say("Go now anyway") }
        return say("Go \(when(plan.leave, now: now)) anyway")
    }
    /// The helper's own rule won't have this weather, and going anyway calls off what waits to be ordered. Nothing has been ordered before they leave.
    private func meaning(_ o: Outing, _ reason: Sky.Reason, _ run: Run?) -> String? {
        let food = o.done.contains { $0.to == .order } ? say("You've already ordered, so ask \(o.spot.name) if they can hold it.")
            // With a table held nothing's called off, and the shop doesn't mind what's only colder than they like.
            : run?.isWanted == true && !(run!.mayHaveSeat && reason.isTheirs) ? say("Nothing is ordered yet. The shop won't make it ready in this weather, so you'd get it there.") : nil
        let seat = seat(o, run); return food == nil && seat == nil ? nil : [food, seat].compactMap(\.self).joined(separator: " ")
    }
    private func seat(_ o: Outing, _ run: Run?) -> String? {
        o.asked != nil || o.done.contains { $0.to != .order } ? stays(o) : run?.booking == .booked ? run?.news?.booking?.isTable == false ? say("Your spot at \(o.spot.name) is still held.") : say("Your table at \(o.spot.name) is still held.") : nil
    }
    /// What there is for the plan when only its time is in question. An order waits for them to leave, whenever that is.
    private func arranged(_ o: Outing, _ run: Run?) -> String? {
        let food = o.done.contains { $0.to == .order } ? say("You've already ordered, so ask \(o.spot.name) if they can hold it.") : run?.isWanted == true && run?.mayHaveSeat != true ? say("Nothing is ordered yet. For another time you'd say yes to it again.") : nil, seat = seat(o, run)
        return food == nil && seat == nil ? nil : [food, seat].compactMap(\.self).joined(separator: " ")
    }
    /// One quiet word an hour before they'd leave, for a plan that's hours away. It says only what was known the last time anybody looked, and nothing when that was fine.
    public func warning(_ s: Stall, now: Date) -> (note: Note, at: Date)? {
        guard let o = s.plan, o.leave.timeIntervalSince(now) >= 7200, s.phase != .closed(.shut) else { return nil }
        let isWet = !s.rules.comfort.rainIsFine && o.outlook?.despite.isEmpty == true && (o.hour?.rainPct ?? 0) > Self.dry
        guard let body = s.reasonToStay.map({ $0.isRain ? say("It looked like rain. Open me and I'll look again.") : say("The weather didn't look good. Open me and I'll look again.") }) ?? (isWet ? say("It might rain. Open me and I'll look again.") : nil) else { return nil }
        return (Note(title: say("\(heading(o)) \(at(o.leave))?"), body: body), o.leave - 3600)
    }
    /// "Saturday at 11:00, dry and 44°"
    public func goodDay(_ o: Outing, now: Date) -> String {
        // With only the day known, there's no time to leave and none to say the weather for.
        if o.showing?.isAllDay == true { return (day(of: o.leave, now: now) ?? say("today")).capitalizedFirst }
        let when = when(o.leave, now: now).capitalizedFirst
        return [when, out(o).map { String($0.dropLast()).lowercasedFirst }].compactMap(\.self).joined(separator: ", ")
    }
    /// On STAY IN, why the first good time is more than a day away. Nil when there's one sooner or none at all, and for a plan, which says what comes of it.
    public func wait(_ s: Stall, now: Date) -> String? {
        guard let isAll = s.storm?.isAllWeather, let first = s.goodDays.map(\.leave).min(), first > now + 86400, let day = day(of: first, now: now) else { return nil }
        if day == say("tomorrow") { return isAll ? say("The bad weather stays until tomorrow.") : say("Until tomorrow it's bad weather or bad timing.") }
        return isAll ? say("The bad weather stays until \(day).") : say("Until \(day) it's bad weather or bad timing.")
    }
    /// On NOTHING NEAR. By then it has looked farther than their limit.
    public func nothingNear(_ s: Stall) -> String {
        let most = Reach.farthest(for: s.limits), how = s.rules.pay.how
        if let who = s.toSee?.words { return say("Nowhere to go with \(who) is within \(most) minutes \(how).") }
        return s.ask == nil ? say("Nothing on your list is within \(most) minutes \(how).") : say("Nothing like that is within \(most) minutes \(how).")
    }
    /// On LOOK OUTSIDE.
    /// For a time they've said it's no use to look out of the window now, so nobody is asked to.
    public func nobodyKnows(_ s: Stall) -> String {
        if let when = s.ask?.when, when.earliest != nil { return say("There's no forecast for \(inWords(when)).") }
        return s.isUncovered == true ? say("There's no forecast for where you are. How is it out there?") : say("The weather service isn't answering. How is it out there?")
    }
}
extension String { var nonEmpty: String? { isEmpty ? nil : self } }
