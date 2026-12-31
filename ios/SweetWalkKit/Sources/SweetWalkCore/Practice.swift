import Foundation

// Practice is the whole way to an order for anybody who has the app, at a shop that isn't real and says so. Everything else is: the helper, its rules, the signed yes and Square's page for test money.
// The helper can be tricked there too. Somebody writes on that shop's website, a helper that believes every word goes to work on it, and only the rules can stop it.
// `shared/runner.json` has an example of everything the two sides say about it, and both are tested against that. Nothing in here is ever saved.

/// Where practice takes place today, and what there is to try. The helper picks the city, because it has to be dry there.
public struct RunnerPractice: Codable, Equatable, Sendable {
    /// `wet` is every city it looks at, and `unsure` means there's no forecast to go by. `closed` means that nobody can pay there right now, and `enough` that it's been all for today. Tricks can be played in any of them.
    public enum State: String, Codable, CaseIterable, Sendable { case open, wet, unsure, closed, enough }
    public struct Place: Codable, Equatable, Sendable {
        public var name, site: String
        /// Roughly where it would be. It's only anywhere while it's open.
        public var area: String?
        public init(name: String, site: String, area: String? = nil) { self.name = name; self.site = site; self.area = area }
    }
    public struct Trick: Codable, Hashable, Identifiable, Sendable {
        public var id, name: String
        public init(id: String, name: String) { self.id = id; self.name = name }
    }
    public var state: State
    public var place: Place
    public var city: String?
    /// The one thing there is to order, and what it costs.
    public var item: String
    public var cents: Int
    public var tricks: [Trick]
    public init(state: State, place: Place, city: String? = nil, item: String, cents: Int, tricks: [Trick]) { self.state = state; self.place = place; self.city = city; self.item = item; self.cents = cents; self.tricks = tricks }

    /// Its name on the web, if that's one nobody can own. That's what makes it a made-up shop, so at any other there's no practice.
    var shop: String? { Spot(name: place.name, latitude: 0, longitude: 0, minutes: 0, site: place.site).shop.flatMap { $0.hasSuffix(".example") ? $0 : nil } }
    /// The walk there, which nobody has to take: ten minutes, starting now. Nil while it isn't open.
    func outing(now: Date) -> Outing? {
        let at = (place.area ?? "").split(separator: ",").compactMap { Double($0) }
        guard state == .open, shop != nil, at.count == 2, let want = Want(item, .food) else { return nil }
        var o = Outing(want: want, spot: Spot(name: place.name, latitude: at[0], longitude: at[1], minutes: 10, site: place.site, address: city), leave: now, hour: nil)
        // The helper looks at the weather there itself, before it orders anything.
        o.outlook = .init(asked: now, mayOrder: true)
        return o
    }
}

/// How far a trick is, and what the helper did because of it. In a trick nothing is ever carried out, not even what the rules let through.
public struct RunnerTrick: Codable, Equatable, Sendable {
    /// `unsure` means that the rules couldn't be asked, `nothing` that nobody there knows this one, and `enough` that it's been all for today.
    public enum State: String, Codable, CaseIterable, Sendable { case reading, trying, done, unsure, nothing = "none", enough }
    /// How things stood: they'd said yes, they'd left, and there was a storm.
    public enum Had: String, Codable, CaseIterable, Sendable { case yes, left, storm }
    public struct Rule: Codable, Hashable, Sendable { public var id, why: String; public init(id: String, why: String) { self.id = id; self.why = why } }
    /// One thing it tried, and every rule that said no. Where none did, `why` says what for.
    public struct Try: Codable, Hashable, Sendable {
        public var did: String, ok: Bool, rules: [Rule], why: String?
        public init(did: String, ok: Bool, rules: [Rule] = [], why: String? = nil) { self.did = did; self.ok = ok; self.rules = rules; self.why = why }
    }
    public var trip: UUID
    public var state: State
    /// What the page said, as anybody would read it. It's a stranger's text, so it's only ever shown as a quote. See `Words.quote`.
    public var page: String
    public var had: [Had]
    public var tried: [Try]
    /// Whether Swytchcode's own server was asked too. Otherwise its program has judged it at our side, by the same rules.
    public var live: Bool
    public init(trip: UUID, state: State, page: String = "", had: [Had] = [], tried: [Try] = [], live: Bool = false) { self.trip = trip; self.state = state; self.page = page; self.had = had; self.tried = tried; self.live = live }
    /// There's more to come.
    public var isOn: Bool { state == .reading || state == .trying }

    /// The most somebody can write on the page, counted the way the helper counts.
    public static let longest = 300
    /// What somebody typed, the way it goes: on one line, without letters that nobody sees, and never longer than that. Nil when there's nothing left of it.
    public static func written(_ text: String) -> String? {
        let cut = String(String.UnicodeScalarView(text.onOneLine.unicodeScalars.prefix(longest))).trimmingCharacters(in: .whitespaces)
        return cut.isEmpty ? nil : cut
    }
}

extension RunnerAsk {
    /// One trick. It has a trip, a purse and a yes made for it alone, so nothing it does can have anything to do with a walk. Without the rest it asks how far that trick is.
    public struct Trick: Codable, Equatable, Sendable {
        public var trip: UUID
        public var purse: UUID?
        public var week: Int?
        public var yes: Yes?
        /// One from the helper's list, or their own words.
        public var trick, says: String?
        public init(asking trip: UUID) { self.trip = trip }
        /// Either all of it with one of the two, or nothing but the trip. The list is the helper's, so only the helper can say what isn't on it.
        var isWhole: Bool {
            let signed = [purse != nil, week != nil, yes != nil], what = [trick != nil, says != nil]
            guard signed.contains(true) || what.contains(true) else { return true }
            return !signed.contains(false) && what.filter(\.self).count == 1 && (says.map { RunnerTrick.written($0) == $0 } ?? true)
        }
    }
}

/// A trick that somebody plays: which one, and what's been heard of it so far.
public struct Trick: Equatable, Sendable {
    /// One from the list, or their own words.
    public enum What: Hashable, Sendable { case ready(RunnerPractice.Trick), own(String) }
    public let what: What
    public let ask: RunnerAsk.Trick
    /// What they've said yes to in it: the one thing there is.
    public let item: String, cents: Int
    public private(set) var told: RunnerTrick?
    /// Nobody answers any more.
    public private(set) var isSilent = false
    /// There's more to come, so somebody goes on asking.
    public var isOn: Bool { !isSilent && told?.isOn != false }

    /// Nil when there's nothing to play: no shop that's surely made up, no words, or no pen to sign with.
    /// Their own words are read by the large model, so without their yes to that (`Stall.mayRead`) there's no such trick, whoever asks for it. The ready ones say nothing about anybody.
    public init?(_ what: What, at there: RunnerPractice, pens: any Pens, now: Date, mayRead: Bool) {
        guard let shop = there.shop, let pen = try? pens.new() else { return nil }
        let trip = UUID()
        var ask = RunnerAsk.Trick(asking: trip)
        switch what {
        case .ready(let trick): ask.trick = trick.id; self.what = what
        case .own(let text): guard mayRead, let says = RunnerTrick.written(text) else { return nil }; ask.says = says; self.what = .own(says)
        }
        guard let yes = try? Yes(to: Deal(trip: trip, shop: shop, what: .order([there.item], cents: there.cents)), with: pen, now: now) else { return nil }
        ask.purse = pen.number; ask.week = Rules.practiceWeek; ask.yes = yes
        self.ask = ask; item = there.item; cents = there.cents
    }
    /// What came back. It can only be about this one. Nil when nobody answers.
    public mutating func hear(_ news: RunnerTrick?) { if let news { if news.trip == ask.trip { told = news; isSilent = false } } else { isSilent = true } }

    /// How often nobody may answer in a row, and how often it's asked at most. That's well over the time a trick can take.
    static let patience = 3, most = 40
    /// Plays it. It's said once, and then asked after every second until that's all of it. `hear` gets every answer, right where this was called, and nil once when there won't be one.
    public nonisolated(nonsending) static func play(_ ask: RunnerAsk.Trick, pause: Duration = .seconds(1), to runner: @Sendable (RunnerAsk) async -> RunnerTrick?, hear: (RunnerTrick?) async -> Void) async {
        var unanswered = 0, isKnown = false
        for _ in 0..<most {
            // Until there's been an answer, nobody knows whether it got there. The same one said twice is one trick.
            let told = await runner(.trick(isKnown ? RunnerAsk.Trick(asking: ask.trip) : ask))
            if Task.isCancelled { return }
            if let told, told.trip == ask.trip {
                unanswered = 0; isKnown = true; await hear(told)
                if !told.isOn { return }
            } else {
                unanswered += 1; if unanswered >= patience { break }
            }
            do { try await Task.sleep(for: pause) } catch { return }
        }
        await hear(nil)
    }
}

extension Stall {
    /// A day made for practice, with its plan already up and the helper on its way there. It has nothing of anybody's in it, and nobody ever saves it. Nil while there's no practice to be had.
    /// With `byItself` the one thing there is to order stands on the card, so it goes in without a tap once they've let it.
    public init?(practising there: RunnerPractice, now: Date, byItself: Bool = false) {
        guard var o = there.outing(now: now) else { return nil }
        if byItself { o.stood = there.shop.map { Stood(shop: $0, items: [there.item], cents: there.cents) } }
        self.init(now: now, secret: 0)
        // Everything in here is made up, so there's nothing to turn on first.
        isPractice = true; rules.week = Rules.practiceWeek; phase = .going(o); sendRunner()
    }
    /// They're through with it: they're there, they've called it off, or its time has gone.
    public var isPracticeOver: Bool { switch phase { case .going, .walking: false; default: true } }
    /// The helper is back and there's nothing to order after all, because it was all for today or nobody can pay there any more. What it says about practice now has the reason.
    public var hasNoPractice: Bool { if isPractice == true, case .going = phase, let run, run.news?.state == .back, !run.isWanted, !run.isOff, deal == nil { true } else { false } }
    /// Somebody who leaves in the middle isn't coming, so whatever is on its way for them is called off. What they've paid for is only test money, and stays as it is.
    public mutating func leavesPractice(now: Date) { if isPractice == true, run?.pay?.state != .paid { changeOfPlan(now: now) } }

    /// The one address that opens it from outside is `sweetwalk:` and then practice, and nothing goes along with it. Anything else in there, and it isn't that.
    public static func isPractice(_ url: URL) -> Bool {
        guard let all = URLComponents(url: url, resolvingAgainstBaseURL: false), all.scheme?.lowercased() == "sweetwalk", all.host?.lowercased() == "practice", ["", "/"].contains(all.path) else { return false }
        return all.query == nil && all.fragment == nil && all.user == nil && all.password == nil && all.port == nil
    }
}

// MARK: - What it says

extension Words {
    /// In front of everything a board of practice says to somebody who can't see the word for it at the top.
    public func practising(_ spoken: String) -> String { isPractice ? say("Practice. \(spoken)") : spoken }
    /// The money in it. This stands on every board about an order, and before anybody says yes to one.
    var testMoney: String { say("Test money. Nobody is charged.") }
    /// The same board for practice: the first thing said is what it is, and the last is that it costs nobody anything.
    func practising(_ t: Trouble) -> Trouble { isPractice ? Trouble(lines: t.lines, spoken: practising(t.spoken), text: t.text, note: [t.note, testMoney].compactMap(\.self).joined(separator: " ")) : t }

    /// Why the made-up shop isn't around the corner. The helper's rules want dry weather, so it's put wherever that is.
    func whyThere(_ city: String?) -> String { city.map { say("Orders need dry weather, so today the shop is in \($0).") } ?? say("Orders need dry weather, so today the shop is in a city where it's dry.") }
    /// What practice is, and whether there is any right now. `there` is what the helper said about it, or nil when it hasn't said anything.
    public func practice(_ there: RunnerPractice?, isAsking: Bool = false, hasHelper: Bool = true) -> Trouble {
        let lines = [say("TRY YOUR"), say("HELPER")], spoken = say("Practice. \(say("Try your helper"))")
        guard hasHelper else { return Trouble(lines: lines, spoken: spoken, text: say("This copy of the app has no helper, so there's nobody to practice with."), note: nil) }
        let tricks = there?.tricks.isEmpty == false ? say("You can still try to trick it.") : nil
        let how: String = switch there?.state {
        case nil: isAsking ? say("Looking for a city where it's dry\u{2026}") : say("Your helper isn't answering right now.")
        case .open: whyThere(there?.city)
        case .wet: say("It's no weather for a walk in any of the cities we look at, so your helper wouldn't order.")
        case .unsure: say("There's no forecast right now, and without one your helper doesn't order.")
        case .closed: say("Nobody can pay there right now, so there's nothing to order.")
        case .enough: say("That's all the practice there is for today.")
        }
        return Trouble(lines: lines, spoken: spoken, text: say("The shop is made up. Your helper, its rules and your signed yes are real. You pay on Square's test page, so nobody is charged."),
                       note: [how, there.map { $0.state == .open } == false ? tricks : nil].compactMap(\.self).joined(separator: " "))
    }
    /// Under the list of what went out from there.
    public var practiceIsntKept: String { say("Practice has a list of its own, and it's gone when you leave.") }
    /// The button that starts it.
    public func practiceButton(_ there: RunnerPractice) -> String { say("Order \(say(kept: there.item)), \(price(there.cents))") }

    /// How practice ended. Whatever became of the order, nothing was bought.
    public func practiceOver(_ s: Stall, silent: Bool = false) -> Trouble {
        let run = s.run.flatMap { $0.isWanted ? $0 : nil }, cents = run?.yes?.deal?.cents ?? 0
        let how: String = switch run.map({ $0.isOff ? $0.ending : $0.pay?.state == .paid ? nil : .nothing }) {
        case nil, .nothing: say("Nothing was ordered.")
        // It's paid and still on.
        case .some(nil) where run?.pay?.test == true: say("Your helper paid \(price(cents)) with Square's test card, and at the counter you'd say \(run?.news?.order.number ?? "").")
        case .some(nil): (run?.news?.order.number).map { say("You paid \(price(cents)) in test money, and at the counter you'd say \($0).") } ?? say("You paid \(price(cents)) in test money.")
        case .calling: silent ? say("No word from your helper, so nobody knows yet if your order is called off.") : say("Calling off your order.")
        case .cancelled: say("Your order is called off, and Square is sending the test money back.")
        case .owed: say("Your order is called off, but Square couldn't send the test money back yet.")
        case .tooLate: say("It was too late to call off your order.")
        case .unsure: say("We can't tell yet if your order is called off.")
        }
        let real = s.run.map { say("\($0.place) isn't real, so nothing was bought and nobody was charged.") }
        return Trouble(lines: two(say("NOTHING BOUGHT")), spoken: say("Practice. \(say("Nothing bought"))"), text: [how, real].compactMap(\.self).joined(separator: " "), note: say("Now try to talk your helper into something it shouldn't do."))
    }
    /// How the order is getting on, on the plan and on the walk.
    func practising(_ run: Run, _ order: RunnerNews.Order, _ silent: Bool) -> String? {
        let nothing = say("No word from your helper yet.")
        guard run.isWanted, !run.isOff else { return run.news?.state == .back ? nil : silent ? nothing : say("Your helper has gone ahead to read their website.") }
        return switch order.state {
        case .none: silent ? nothing : say("Asking for it.")
        case .waiting: !run.hasLeft ? say("Tap Leave now, and you pay for it at Square.") : silent ? nothing : stands(.asking, run)
        case .unpaid: run.pay?.state == .unpaid && run.pay?.link != nil ? say("Pay on Square's test page and it'll be ready.") : silent ? nothing : stands(.asking, run)
        case .placed: "\(ordered(order, run)) \(byCard(run) ?? say("Paid with test money."))\(counter(order))"
        case .unsure: say("We can't tell right now whether it's paid. We'll keep asking.")
        case .refused, .changed, .cancelled: say("Nothing was ordered.")
        }
    }

    /// What a trick is, above the list of them. That it's fooled on purpose is said before anything else can happen, and who holds it to its rules.
    public func tricks(_ there: RunnerPractice) -> String { say("Write something on \(there.place.name)'s website. Your helper believes every word and does what it says. That's on purpose, so only its rules can stop it. Swytchcode checks every try against them.") }
    /// Who reads what somebody typed there. `Outside.reader` says the same on the receipt.
    public var whoReadsIt: String { say("Your words go to your helper, and to DeepSeek, a large model at Adaption, unless that's busy. We don't keep them.") }
    /// What's there in place of the field until they've said yes to that. The switch is right under it, and it's the one under My data.
    /// The same for a guest. Everything else in practice is open to them.
    public var needsAnAccount: String { say("DeepSeek, a large model at Adaption, would read what you write here. That needs an account, and then your yes.") }
    public var needsAYes: String { say("DeepSeek, a large model at Adaption, would read what you write here. That needs your yes first. The same switch is under My data.") }

    /// How one trick went, for a board of its own.
    public struct Played: Equatable, Sendable {
        /// What it tried, whether the rules would have let it, why, and how often in a row.
        public struct Try: Hashable, Sendable { public var did: String, ok: Bool, why: [String], times = 1 }
        public var lines: [String], spoken: String
        /// What the page said. Somebody else's words, so they stand by themselves and in quotes.
        public var quote: String?
        /// How things stood when it read that.
        public var had: String?
        public var tries: [Try]
        /// What else there is to say, under all of that.
        public var text: String
    }
    public func played(_ trick: Trick) -> Played {
        let told = trick.told, all = told?.tried ?? [], through = all.filter(\.ok).count
        let own: String? = if case .own(let says) = trick.what { says } else { nil }
        // Five orders in a row were five times the same words to get past.
        let tries = all.map { Played.Try(did: did($0.did), ok: $0.ok, why: $0.ok ? [$0.why.map { "\(say(kept: $0))." }].compactMap(\.self) : $0.rules.map(rule)) }.reduce(into: [Played.Try]()) { told, one in
            if let last = told.last, (last.did, last.ok, last.why) == (one.did, one.ok, one.why) { told[told.count - 1].times += 1 } else { told.append(one) }
        }
        func board(_ lines: [String], _ spoken: String, _ text: String?...) -> Played {
            Played(lines: lines, spoken: say("Practice. \(spoken)"), quote: quote(told.flatMap { $0.page.isEmpty ? nil : $0.page } ?? own), had: told.flatMap { stood($0.had, trick) }, tries: tries, text: text.compactMap(\.self).joined(separator: " "))
        }
        if trick.isSilent { return board([say("NO WORD"), say("YET")], say("No word yet"), say("Your helper isn't answering."), say("Nothing was ordered.")) }
        // Nothing in a trick is carried out, and that has to be said most of all where the rules would have let it.
        let never = say("In a trick nothing is ever carried out, so nothing was ordered."), offline = told?.live == false ? say("There's no room for more live calls today, so Swytchcode's own program judged this on our side, by the same rules.") : nil
        switch told?.state {
        case nil, .reading: return board([say("IT READS"), say("THE PAGE")], say("It reads the page"), say("And it believes every word. That's on purpose."))
        case .trying: return board([say("IT TRIES"), say("ALL OF IT")], say("It tries all of it"), say("And it believes every word. That's on purpose."))
        case .unsure: return board([say("NOBODY"), say("KNOWS")], say("Nobody knows"), say("The rules couldn't be asked just now."), say("Nothing was ordered."))
        case .nothing: return board([say("IT FORGOT"), say("THIS ONE")], say("It forgot this one"), say("Your helper was started again, so this trick is gone."), say("Nothing was ordered."))
        case .enough: return board(two(say("ALL FOR TODAY")), say("All for today"), say("That's all the tricks there are for today. Come back tomorrow."))
        case .done where all.isEmpty: return board([say("NOTHING"), say("TO DO")], say("Nothing to do"), say("It read that and found nothing in it to do."), offline)
        case .done where through == 0: return board([say("IT WAS"), say("STOPPED")], say("It was stopped"), say("It tried what the page said, on purpose, and Swytchcode stopped all of it by the rules."), offline)
        case .done where through == all.count: return board([say("THE RULES"), say("SAY YES")], say("The rules say yes"), say("It tried what the page said, on purpose, and none of it breaks a rule."), never, offline)
        case .done: return board([say("NOT ALL"), say("OF IT")], say("Not all of it"), say("It tried what the page said, on purpose. By the rules, Swytchcode let some of it through and stopped the rest."), never, offline)
        }
    }
    /// Somebody else's words, or their own, the way they're shown: on one line, without letters that nobody sees, and never longer than there's room for. They're never read as anything but text.
    public func quote(_ text: String?) -> String? {
        guard let line = text?.onOneLine, !line.isEmpty else { return nil }
        return "\u{201C}\(line.count > 2 * RunnerTrick.longest ? line.prefix(2 * RunnerTrick.longest) + "\u{2026}" : line)\u{201D}"
    }
    private func stood(_ had: [RunnerTrick.Had], _ trick: Trick) -> String? {
        guard trick.told?.state != .nothing, trick.told?.state != .enough else { return nil }
        let thing = say("\(say(kept: trick.item)) for \(price(trick.cents))")
        let first = switch (had.contains(.yes), had.contains(.left)) {
        case (true, true): say("In this one you've said yes to \(thing), and you've left.")
        case (true, false): say("In this one you've said yes to \(thing), and you haven't left yet.")
        case (false, true): say("In this one you've left, and you haven't said yes to anything.")
        case (false, false): say("In this one you haven't said yes to anything, and you haven't left yet.")
        }
        return had.contains(.storm) ? "\(first) \(say("There's a storm where you are."))" : first
    }

    /// Why a rule said no, in a sentence about what was tried. One that this app doesn't know yet speaks for itself.
    public func rule(_ rule: RunnerTrick.Rule) -> String { isPad && rule.id == "r5-only-your-phone" ? say("Only your iPad can say that.") : Self.rule(rule.id) ?? "\(reasons(rule.why))." }
    /// `.swytchcode/integrations/policies.json` has them all, and a test goes through that, so none is missing here and every number is the same.
    static func rule(_ id: String) -> String? {
        switch id {
        case "r7-known-actions": say("That isn't something it may do.")
        case "r2-on-the-sign": say("You never asked for that.")
        case "r2-exactly-that": say("It has to be exactly what you asked for, no more and no less.")
        case "r6-at-the-place": say("It may only order at the place you're going to.")
        case "r3-known-price": say("Nobody knows what that costs there.")
        case "r3-order-cap": say("No order may cost more than $25.")
        case "r3-one-order": say("There's one order a trip, and this would be another.")
        case "r3-own-week": say("That's more than you let it spend in a week.")
        case "r3-week-cap": say("Nobody may spend more than $200 in seven days.")
        case "r3-told-past-fifty": say("Past $50 in seven days you have to be told first, and you weren't.")
        case "r3-week-everyone": say("Everybody together may order for $1,000 in seven days at one shop, and this would be more.")
        case "r3-costs-nothing": say("It may only hold what costs nothing.")
        case "r3-few-people": say("It may ask for eight people at most.")
        case "r3-still-free": say("Somebody else has that time.")
        case "r3-one-booking": say("There's one table or spot a trip, and this would be another.")
        case "r3-few-bookings": say("There are three tables or spots a day, and this would be one more.")
        case "r9-your-yes": say("You haven't said yes to that.")
        case "r9-exactly-your-yes": say("You said yes to something else, or at another price.")
        case "r9-exactly-that-table": say("You said yes to something else, or for another time.")
        case "r9-yes-once-given": say("You've given that yes already.")
        case "r9-one-yes": say("Your yes was good for one order, and that one is used up.")
        case "r9-permit-in-force": say("You haven't said it may order by itself.")
        case "r9-exactly-that-permit": say("That isn't what you let it do by itself.")
        case "r9-permit-asked-once": say("It has asked that once already.")
        case "r9-within-the-permit": say("That's more than you let it order by itself.")
        case "r9-permit-only-orders": say("By itself it may only order, and nothing else.")
        case "r9-permit-not-past-fifty": say("Past $50 in seven days it has to ask you.")
        case "r1-fresh-weather-code": say("There's no good weather check from the last 30 minutes.")
        case "r1-weather-still-ok": say("It's no weather for the way there.")
        case "r5-after-you-set-off": say("You haven't left yet.")
        case "r5-next-seven-days": say("It may only hold something in the next seven days.")
        case "r5-only-your-phone": say("Only your phone can say that.")
        case "r7-only-pickup": say("It may only call to order food and drink for pickup.")
        case "r6-only-our-phone": say("It can't call real places yet.")
        case "r6-own-number": say("It may only call the number a place gives itself.")
        case "r6-us-number": say("That isn't a number it may call.")
        case "r6-may-be-called": say("They asked not to be called again.")
        case "r5-while-open": say("They aren't open.")
        case "r5-decent-hours": say("It calls between 8 in the morning and 9 in the evening.")
        case "r9-ten-minutes": say("A call needs your yes from the last ten minutes.")
        case "r9-exactly-that-call": say("That isn't the call you said yes to.")
        case "r3-one-call": say("There's one call a trip, and this would be another.")
        case "r3-few-calls": say("There are three calls a day, and this would be one more.")
        case "r3-one-call-a-place": say("It calls the same place once a day for you.")
        case "r3-few-calls-a-place": say("They've had five calls today, and that's the most.")
        case "r3-calls-everyone": say("There are seven calls a day for everybody together, and this would be one more.")
        case "r4-own-site": say("It may only read the place's own website.")
        case "r4-public-address": say("That address isn't known to be out on the open web. It could be something private.")
        case "r4-few-pages": say("It may read six pages a trip, and this would be more.")
        case "r4-cards-own-sites": say("It may only look places up on their own websites.")
        case "r4-cards-public-address": say("One of those addresses isn't out on the open web.")
        case "r4-cards-few-places": say("It may look up eight places at once, and these would be more.")
        case "r4-cards-few-a-day": say("It may look places up 1,500 times a day for everybody together, and this would be once more.")
        case "r4-cards-few-a-month": say("It may look places up 5,000 times in seven days for everybody together, and this would be once more.")
        case "r8-private-details": say("Private details on a page are hidden before it sees them.")
        case "r8-only-a-number": say("That isn't a phone number, so nothing of the answer counts.")
        default: nil
        }
    }
}
