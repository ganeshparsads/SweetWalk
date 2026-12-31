import Foundation

/// Everything the app knows, and every step it can take. Saved after each change, so quitting at any moment is safe.
public struct Stall: Codable, Equatable, Sendable {
    /// `quiet` is only in files saved before every day had a sign.
    /// Without a forecast it's up to whoever can look out of a window. Without a map there's nowhere to send them, and that's `offline`.
    /// `shut` and `busy` are about a plan: nobody's there when they'd get there, or something else of theirs is on by now.
    /// `location` is a phone that may not say where it is, and `lost` one that doesn't know yet.
    public enum Closed: Codable, Equatable, Sendable { case quiet, weather(String), shut, busy, noForecast, nearby, time, location, lost, offline, declined(Taste.Reason?), finished }
    public enum Phase: Codable, Equatable, Sendable {
        case empty, looking, offer(Outing), going(Outing), walking(Outing, since: Date), paid(Outing), closed(Closed)
        /// What gets you out. Asked once.
        case asking

        /// The outing a sign is up for, or that's under way.
        public var outing: Outing? { switch self { case .offer(let o), .going(let o), .walking(let o, _), .paid(let o): o; default: nil } }
        /// The same step with something more known about its outing.
        func with(_ o: Outing) -> Phase {
            switch self { case .offer: .offer(o); case .going: .going(o); case .walking(_, let since): .walking(o, since: since); case .paid: .paid(o); default: self }
        }
    }
    /// How things were just before a no or a change of plan, for as long as Back can still return to it.
    struct Before: Codable, Equatable, Sendable {
        var phase: Phase, others: [Outing]?, taste: Taste, owed: Owed?, teased: UUID?
        /// What had been asked for, which something better can change, and what had been shown for it. Older files don't have these.
        var ask: Ask?, shown: [String]?, last: UUID?, wish: Taste.Reason?, lifted: Lift?, gap: ClosedRange<Date>?
        /// The days they'd said "Not today" to by then, because Back takes that back as well.
        var rests: [String]?
        /// The plan they had just called off, when it's something better than that they asked for.
        var calledOff: Outing?
        /// The one it was about.
        var outing: Outing? { phase.outing ?? calledOff }
    }
    /// A finished walk. It has as many segments as it took minutes.
    public struct Slice: Codable, Equatable, Identifiable, Sendable {
        public var id: UUID
        public var words: String
        public var place: String
        public var minutes: Int
        public var when: Date
        public var worthIt: Bool?
        /// What it was meant to replace, and whether it did.
        public var insteadOf: String?
        public var tookItsPlace: Bool?
        /// Newer than the first saved walks, so all of these can be missing: who it was with, whether the place was new, and the word for it.
        public var with: String?
        public var wasNew: Bool?
        public var shout: Shout?
        /// Where that was, and the streets it took.
        public var spot: Spot?
        public var trail: Trail?
        public var tempF: Double?
        /// What the sign said was there, and they found.
        @Added public var spotted: [Tip] = []
        /// What they found that nobody had told them about, the way they typed it. It isn't in `spotted`, because nobody else says so, and a copy of the app from before this couldn't open a file with a source in it that it doesn't know.
        @Added public var own: [String] = []
        /// When they set off. `when` is when they were there. Walks from before this was kept have none.
        public var since: Date?
        /// It's in Apple Health, so it doesn't go in again.
        public var isInHealth: Bool?
        /// What the helper had ready for them there, once they've said that they have it.
        public internal(set) var bought: Bought?
        /// It came from the coach.
        public var isCoached: Bool?
        /// The walk that got them to their days out for the week, when the coach had a part in that.
        public var team: Team?
        /// What it was for. Walks from before this was kept go by their words.
        var isFor: Purpose?
        public var purpose: Purpose { isFor ?? (with == words ? .people : .of(words)) }
        /// The habit it really took the place of. Only a yes says so, and nothing that's shared claims it without one.
        public var tookThePlaceOf: String? { tookItsPlace == true ? insteadOf : nil }
        /// What there is to learn from it, for as long as nobody has. A guest's walks keep that until somebody signs in.
        @ForNow var untaught: Untaught?
    }
    /// The same words a yes is learned by. `isYes` is false once the yes itself has counted, and then only how it was is left.
    struct Untaught: Codable, Equatable, Sendable { var features: [String], isYes: Bool }

    public internal(set) var phase: Phase = .empty
    /// What was asked for, if this offer was asked for, and what else would do.
    public internal(set) var ask: Ask?
    var alternatives: [Outing]?
    public var others: [Outing] { alternatives ?? [] }
    /// What "Show me others" has already shown.
    private var shown: [String]?
    public private(set) var wants: [Want] = []
    /// What it has learned about them. Nothing picks by it but through `goesBy`, which knows about guests.
    public private(set) var taste = Taste()
    public internal(set) var crate: [Slice] = []
    public private(set) var receipt: [ReceiptLine] = []
    public var rules = Rules() { didSet { let most = rules.week; run?.most = most; for i in upcoming.indices { waiting![i].run?.most = most }; if most == 0 { takesBackTheYes() }; if rules != oldValue { unasked?.found = nil } } }
    /// The first habit they picked, which was the only one there could be in older files, and any others.
    private var swap: Swap?
    @Added private var moreSwaps: [Swap] = []
    @Added private(set) var picked: Picked = .init()
    /// How many days a week they said they'd like to get out.
    private var outDays: Int?
    /// The numbers of the other goals, by the name each is kept under. One that's missing is on its usual number.
    @ForNow private var aimsAt: [String: Int]?
    /// What they've said on the start board: whether somebody comes along. Until then it's just them, unless somebody to see was all they picked at setup.
    private var withFriend: Bool?
    /// Which friends they've ticked for it. `Party.swift` has everything about that.
    @ForNow var ticked: [Ticked]?
    private var stayedIn: [String]?
    private var isWelcomed: Bool?
    /// Which of the first screens they got to, until those are done.
    public private(set) var reached: Int?
    /// The language its ready words were last said in. Nil before there was anything to say.
    public private(set) var tongue: Tongue?
    /// The day the teased sign is for.
    private(set) var promisedFor: String?

    /// Off until someone turns it on.
    public var sharesAnswers = false
    /// Whether the phone asks for help choosing. Nil until they've answered that, and until it's a yes nothing is ever sent.
    public var getsHelp: Bool? { get { refusesHelp.answer.map(!) } set { refusesHelp.answer = newValue.map(!) } }
    private var refusesHelp = Refusal()
    /// Whether that yes was to the note as it is now, with what they typed in it. Nil for somebody who was asked before it could have that. They aren't asked again: the shorter one goes on going, until they change it in the settings.
    public private(set) var sharesWishes: Bool?
    /// Their yes or no. It's about everything a note can have in it today.
    public mutating func getHelp(_ on: Bool) { getsHelp = on; sharesWishes = on; endsWithTheYes() }
    /// What they typed may go to the large model.
    public var mayRead: Bool { letsItPick && sharesWishes == true }
    /// Their yes is from before a note had that in it, so the first, shorter one goes. For everybody else a note is all of it, also while it's off: that's what they'd be saying yes to.
    var getsShortNote: Bool { letsItPick && !mayRead }
    /// They haven't said yet. Whoever has isn't asked again, and a no stays a no. A guest is never asked.
    public var isUnasked: Bool { !isGuest && getsHelp == nil }
    /// They were past setup before anybody asked, so the start board asks. Going on from there without an answer is the end of that, and it stays off.
    public var mayBeAskedOnce: Bool { isUnasked && !isNew && passedHelp != true }
    private var passedHelp: Bool?
    public mutating func passHelp() { passedHelp = true }
    @ForNow var help: Help?
    /// Their yes in advance, for whoever has given one. `Permit.swift` has everything about that.
    @ForNow var advance: Advance?
    /// The coach, for whoever has turned it on. `Coach.swift` has everything about that.
    @ForNow var coaching: Coaching?
    /// Where our server wakes the app for the coach. It stays until it has come down there, whatever else is turned off or erased here. See `Wake.swift`.
    @ForNow var coachBell: CoachBell?
    public private(set) var answered: [Date] = []
    /// When this phone began, and its secret number. The name is from when some days had no sign, and saved files still use it.
    private(set) var quiet: Beginning
    /// The place that led the last time they wanted to go now, so it's rarely the same one twice.
    private(set) var whim: String?
    /// What they said "Let's go" to when something had come in the way of it meanwhile. It's looked for again, and leads if it can.
    @ForNow private var held: Outing?
    /// The limits of their own they've just lifted, for the walk they're asking about and for no other.
    @ForNow private var lifted: Lift?
    /// The plan that what they're looking at is to take the place of. See `Replace.swift`.
    @ForNow var replacing: Outing.ID?
    /// The gap in their day they've tapped, from when to when they could set off in it. It's when what they asked for is for, as long as anything fits in it.
    @ForNow public private(set) var gap: ClosedRange<Date>?
    /// What's up are the next walks side by side. Those can be on any day, and nobody has said when.
    @ForNow var isAnyDay: Bool?
    /// Why nothing fits at all, while that's what the board says and it's only up to their own limits.
    @ForNow private var shut: Miss?
    public var nothingFits: Miss? { phase == .closed(.time) ? shut : nil }
    /// The want named in tomorrow's notification, so the sign keeps the promise if it can.
    public internal(set) var teased: UUID?
    /// What gets them out. The kinds they took are on the list.
    @Added public private(set) var joys: [Joy] = []
    /// When they answered that, or put it off. It isn't asked twice.
    public private(set) var askedJoys: Date?
    /// What the map found nothing for the last time it was asked. It stays on the list and gets looked for again, but no sign is promised for it.
    @Added private(set) var nowhere: [UUID] = []
    /// What's only on the list while they're asking for it, by its own number or that of the something to do it belongs to. See `whileAsking`.
    @Added private(set) var passing: [UUID] = []
    /// Places they never want to be sent again.
    @Added public private(set) var avoided: [String] = []
    /// What they never want to have suggested, in their own words. See `Never.swift`.
    @Added public internal(set) var nevers: [String] = []
    /// Particular places they want to get to one day. See `SavedPlace`.
    @Added public internal(set) var wishes: [SavedPlace] = []
    /// What has closed for good, by whoever said so. `Gone.swift` has everything about that.
    @Added var gone: [Gone] = []
    /// Everything the runner ever tried, newest last, and how it stands with the outing it was last sent on.
    @Added public internal(set) var errands: [Errand] = []
    public internal(set) var run: Run?
    /// The order Back didn't bring back.
    public internal(set) var former: Run?
    /// An order from an outing before that one, which still has to be called off. With several walks there can be more of those.
    var loose: UUID?
    @Added var alsoLoose: [UUID] = []
    /// The walks that are planned beside the one that's up, the next one first. `Plans.swift` has everything about them.
    @ForNow var waiting: [Upcoming]?
    var upcoming: [Upcoming] { get { waiting ?? [] } set { waiting = newValue.isEmpty ? nil : newValue } }
    /// Walks whose time went by without them.
    @Added public internal(set) var missed: [Missed] = []
    var purse: Purse?
    /// Who that purse belongs to, for whoever has signed in. Nil for everybody else, and then nothing here has anything to do with it.
    @ForNow var account: Account?
    /// Which way they signed in on this device the last time (`comesThrough`).
    @ForNow var through: Member.Through?
    /// This copy of the app can sign somebody in, so whoever hasn't is a guest. The app says so each time it opens, and what a file says about it counts for nothing.
    public var canSignIn: Bool?
    /// The switch for what takes an account. The app sets it at each start as well, from the one place it's written down in.
    public var guestRules: Bool?
    /// They've read the word about signing in that comes up by itself. It does that once, see `Guest.swift`.
    var passedSignIn: Bool?
    /// Their first name as Apple has it, if they gave us that. It waits for the friends' page to have none yet, and our server never hears of it.
    public internal(set) var firstName: String?
    /// What they're called on their own page. It stays on the phone, and friends hear only what they've been told.
    public internal(set) var myName: String?
    /// Which reminders they want, once they've said.
    @ForNow public internal(set) var reminds: Reminds?
    /// The last day the app was opened on.
    @ForNow private(set) var openedOn: String?
    /// The day they last saw their week light up on Profile.
    @ForNow private(set) var litOn: String?
    /// Whether they've heard that there's a coach.
    @ForNow var coachPill: CoachPill?
    /// This day is only practice. It's never saved, and the one that is never says so.
    public internal(set) var isPractice: Bool?
    private(set) var been: Set<String> = []
    private(set) var last: UUID?
    private(set) var owed: Owed?
    /// What it keeps for the words nobody asks for.
    @ForNow var unasked: Unasked?
    /// How often they'd like walks planned for them, and what has been. Nil for whoever hasn't asked for that. See `Rhythm.swift`.
    @ForNow public internal(set) var rhythm: Rhythm?
    @ForNow var lineUp: LineUp?
    /// This copy of the app sells the paid plan. The app says so at each start, and what a file says about it counts for nothing. See `Plus.swift`.
    public var sells: Bool?
    /// What Apple last said about what they've paid for.
    @ForNow public internal(set) var plus: Plus?
    /// A suggestion has been up, so they know what this is. Before that nothing here is for sale.
    var sawOne: Bool?
    /// They'd rather not have the paid plan, so it isn't brought up by itself again.
    var passedPlus: Bool?
    /// What they've said about their walks and Apple Health. Nil until they have.
    @ForNow var intoHealth: IntoHealth?
    /// Which numbers from Apple Health they've turned on. Never how much any of them is.
    @ForNow var showing: Set<Figure>?
    /// The question that came up after their last walk.
    @ForNow var turn: Turn?
    /// Where they've said they are, for when the phone can't say. Only what they've asked it to keep.
    @ForNow public internal(set) var around: Whereabouts?
    /// They've turned off the word about the next walk, or on, which is false. Nil is somebody who hasn't said, and they hear nothing either.
    var saysNothing: Bool?
    /// "Not now", to an offer that was under the times on "When?" once. Nothing asks that there any more, and it's only kept because older versions saved it.
    public internal(set) var passedCalendar: Bool?
    /// When they last said "Not now" to being reminded.
    private(set) var passedReminders: Date?
    /// The first suggestion ever has turned a little by itself, so they know that there's another side.
    private(set) var showedItsBack: Bool?
    private(set) var showedTheWayBack: Bool?
    /// Where a place opens, for whoever has more than one app for maps. Nil until they make one their default, and then it asks each time.
    public private(set) var mapsApp: MapsApp?
    /// The weather that's in the way, while it is.
    @ForNow var storm: Storm?
    /// Friends who are in on a walk, or were asked to be. `Together.swift` has everything about them.
    @ForNow var mates: [Together]?
    /// The plan's event in their own calendar.
    @ForNow public internal(set) var noted: Noted?
    /// Events of ours about walks that are off, which nobody has taken out yet.
    @ForNow var takeOut: [Noted]?
    /// What they've said "Go anyway" to, and when they said that it looks fine out there.
    @Added var asides: [Aside] = []
    var saidFine: Date?
    /// While LOOK OUTSIDE is up: the forecast service doesn't know this part of the world.
    var isUncovered: Bool?
    /// "What would be better?" It's what's being looked for now, or what these were found for.
    public internal(set) var wish: Taste.Reason?
    private(set) var before: Before?
    /// The steps before that one, for somebody who asked for something better more than once.
    private(set) var earlier: [Before]?
    private var settled: Date

    public init(now: Date, secret: UInt64) { quiet = Beginning(secret: secret, firstDay: now); settled = now }

    // MARK: Wants

    /// False if it's there already, or the list is as long as a list should be.
    @discardableResult public mutating func add(_ want: Want) -> Bool {
        if let one = onList(want), isPassing(one) { settleIn(one); return true }
        guard wants.count < 40, onList(want) == nil else { return false }
        wants.append(want)
        // Whatever's picked at setup is what the first sign is made from, a joy or not.
        if isWelcomed == false, want.joy == nil { picked.kinds.append(want.id) }
        return true
    }
    private func onList(_ want: Want) -> Want? { wants.first { $0.id == want.id } ?? wants.first { $0.words.caseInsensitiveCompare(want.words) == .orderedSame } }
    /// The list with everything on it once, for showing. Something typed is on it for every place it could happen, by the same words.
    public var listed: [Want] { wants.reduce(into: []) { some, one in if !isPassing(one), !some.contains(where: { isSame($0, one) }) { some.append(one) } } }
    private func isSame(_ a: Want, _ b: Want) -> Bool { a.id == b.id || a.joy != nil && a.joy == b.joy && a.words == b.words }
    /// Whether the last sign said these words. In another place it's still the same sign twice running.
    private func isLast(_ id: UUID) -> Bool { id == last || wants.first { $0.id == id }.map { want in wants.contains { $0.id == last && isSame($0, want) } } ?? false }
    public mutating func remove(_ id: UUID) { strike(id); clearIfEmpty() }
    private mutating func strike(_ id: UUID) {
        wants.removeAll { $0.id == id }; picked.kinds.removeAll { $0 == id }; nowhere.removeAll { $0 == id }; help?.seen.removeAll { $0.wantID == id }
        if teased == id { teased = nil }
        if unasked?.found?.next?.outing.want.id == id { unasked!.found = nil }
        forget("want/\(id)")
        if ([before].compactMap(\.self) + (earlier ?? [])).contains(where: { $0.outing?.want.id == id }) { before = nil; earlier = nil }   // nothing to go back to
    }
    /// An empty list has no sign to put up. A plan, or something that was asked for, doesn't need the list.
    private mutating func clearIfEmpty() {
        if wants.isEmpty, ask == nil, plan == nil { switch phase { case .looking, .offer, .closed: settle(.empty, settled); rise(now: settled); default: break } }
    }

    // MARK: Only for this question

    /// Something typed to look for it is on the list like anything else while that's the question, so what's learned and read about it has a place. A yes to a walk for it makes it theirs, and so does putting it there. Otherwise it goes when they ask for something else.
    /// Whatever `add` puts on the list that wasn't there is meant.
    public mutating func whileAsking(_ add: (inout Stall) -> Void) {
        let was = passing, had = Set(wants.map(\.id)), knew = Set(joys.map(\.id)); add(&self)
        let theirs = Set(wants.filter { had.contains($0.id) }.compactMap(\.joy)).union(knew)
        let new = joys.map(\.id).filter { !theirs.contains($0) } + wants.filter { $0.joy == nil && !had.contains($0.id) }.map(\.id)
        passing = was + new
    }
    public func isPassing(_ want: Want) -> Bool { passing.contains(want.joy ?? want.id) }
    /// It's theirs now.
    public mutating func settleIn(_ want: Want) { passing.removeAll { $0 == want.joy ?? want.id } }
    private mutating func letGoOfPassing(besides next: Want? = nil) {
        for id in passing where id != next?.joy ?? next?.id { joys.removeAll { $0.id == id }; for want in wants where want.joy == id || want.id == id { strike(want.id) } }
        passing = passing.filter { $0 == next?.joy ?? next?.id }
    }

    // MARK: Joys

    /// Puts a joy on the list as the kinds of it they want. Call it again to change which.
    /// Something typed is there by their own words, once for every place. Until its places are known it's there without one.
    public mutating func enjoy(_ joy: Joy, _ kinds: [Joy.Kind]) {
        if let i = joys.firstIndex(where: { $0.id == joy.id }) { joys[i] = joy } else { joys.append(joy) }
        let new = joy.kinds.isEmpty ? [joy.want(for: nil)].compactMap(\.self) : kinds.compactMap(joy.want(for:))
        for want in wants where want.joy == joy.id && (want.search != nil || new.isEmpty) && !new.contains(where: { $0.search == want.search }) { strike(want.id) }
        for want in new { for i in wants.indices where wants[i].joy == joy.id && wants[i].search == want.search { wants[i].means = want.means } }
        for want in new where !wants.contains(where: { $0.joy == joy.id && $0.search == want.search }) {
            // What stood there waiting for a place gets the first one, and so does the same thing from before they said it's something to do.
            if !joy.isReady, let i = wants.firstIndex(where: { $0.search == nil && ($0.joy == joy.id || $0.joy == nil && $0.kind == .place && $0.words.caseInsensitiveCompare(want.words) == .orderedSame) }) {
                wants[i].words = want.words; wants[i].joy = joy.id; wants[i].search = want.search; wants[i].means = want.means
                if !picked.kinds.contains(wants[i].id) { picked.kinds.append(wants[i].id) }
            } else if wants.count < 40, !joy.isReady || onList(want) == nil { wants.append(want); picked.kinds.append(want.id) }
        }
    }
    /// The kinds of it that are on the list.
    public func taken(_ joy: Joy) -> [Joy.Kind] { joy.kinds.filter { kind in wants.contains { $0.joy == joy.id && $0.search == kind.search } } }
    /// Something typed goes to places a map knows. In files from before that a model made the places up, and in another language they go by other names.
    /// What comes back is what nobody prepared, for the phone's own model to find places for. Call it when a file is opened, and again for another language.
    public mutating func reopen() -> [Joy] {
        for old in joys where !old.isReady {
            // What nobody thought of went on the map as it was once. Now it goes where the mood of it leads, until somebody has read it.
            let itself = Joy.byItself(old.words), isBare = old.isGuess && old.kinds == itself, known = Joy.known(old.words) ?? (isBare ? Array(Joy.rules(for: old.words).prefix(1)) : nil), mine = wants.filter { $0.joy == old.id }, says = old.want(for: nil)?.words
            let named = old.kinds.compactMap { kind in Venue(search: kind.search)?.kind ?? (known ?? itself).first { $0.search == kind.search } }
            var new = old; new.kinds = known ?? []
            if old.kinds.isEmpty { enjoy(new, new.kinds) } else if named.count < old.kinds.count || !mine.allSatisfy({ $0.words == says }) { rename(old, new, mine) } else {
                new.kinds = named; joys[joys.firstIndex { $0.id == old.id }!] = new
            }
            if isBare { new.kinds = Joy.rules(for: old.words); joys[joys.firstIndex { $0.id == old.id }!] = new }
            if new.isGuess { for i in wants.indices where wants[i].joy == new.id && wants[i].search != nil && (isBare || wants[i].means == nil) { wants[i].means = .init(then: new.kinds.map(\.search).filter { $0 != wants[i].search }, wish: new.wish) } }
        }
        return joys.filter { !$0.isReady && $0.kinds.isEmpty }
    }
    /// The same things on the list, each with a real place now, so what was learned about them stays. What was said in made-up words is said in theirs: on the list, on the sign that's up and about the walks they took.
    private mutating func rename(_ old: Joy, _ new: Joy, _ mine: [Want]) {
        guard let open = new.want(for: nil) else { return }
        joys[joys.firstIndex { $0.id == old.id }!] = new
        // Whoever took everything off gets nothing back.
        let searches: [String?] = mine.isEmpty ? [] : new.kinds.isEmpty ? [nil] : new.kinds.map(\.search), others = wants.filter { $0.joy != old.id } + Want.starters
        for (want, search) in zip(mine, searches) { let i = wants.firstIndex { $0.id == want.id }!; wants[i].words = open.words; wants[i].search = search }
        let kept = Array(wants.filter { $0.joy == old.id }.prefix(searches.count))
        everywhere { want in var said = want; said.words = open.words; return want.joy != old.id ? want : kept.first { $0.id == want.id } ?? said }
        let said = Set(mine.map(\.words) + old.kinds.map(\.words)).subtracting(others.map(\.words))
        for i in crate.indices where said.contains(crate[i].words) { crate[i].words = open.words }
        for i in missed.indices where said.contains(missed[i].words) { missed[i].words = open.words }
        // Tomorrow's sign was promised for one of these, so it's still for the same thing.
        if mine.dropFirst(searches.count).contains(where: { $0.id == teased }) { teased = kept.first?.id }
        for want in mine.dropFirst(searches.count) { strike(want.id) }
        for kind in new.kinds.dropFirst(mine.count) where !mine.isEmpty && wants.count < 40 { if let want = new.want(for: kind) { wants.append(want) } }
    }
    /// What's on the list that nobody here knows a place for, each as it would go to the large model. What it has read once isn't in here, and neither is anybody they want to see. `names` are people they know, and what they're called never goes.
    /// `about` is what they'd like right now, when that isn't on the list yet.
    public func unread(about asked: Want? = nil, besides names: [String] = []) -> [Unread] {
        let names = names + wants.filter { $0.kind == .person }.map(\.words)
        let typed = joys.filter { $0.isGuess && $0.wish == nil }.compactMap { joy in Wish(joy.words, .place, besides: names).map { Unread(id: joy.id, wish: $0, goal: .joy) } }
        let now = [ask?.want, asked].compactMap(\.self).filter { one in !wants.contains { $0.id == one.id } && !joys.contains { $0.id == one.joy } }.reduce(into: [Want]()) { some, one in if !some.contains(where: { $0.id == one.id }) { some.append(one) } }
        return typed + (wants.filter { $0.joy == nil } + now).filter { $0.means?.wish == nil && ($0.means != nil || Lookup.known(for: $0) == nil) }.compactMap { want in Wish(want.words, want.kind, besides: names).map { Unread(id: want.id, wish: $0, goal: want.joy != nil ? .joy : want.kind == .food ? .eat : .go) } }
    }
    public struct Unread: Equatable, Sendable { public var id: UUID, wish: Wish, goal: Wish.For }
    /// What the large model took it to mean. The likeliest place takes the place of whatever stood there, with everything that's been learned about it, and the others are for when there's none of that.
    public mutating func read(_ one: Unread, as said: Meaning) {
        let typed = joys.first { $0.id == one.id }?.words ?? ([ask?.want].compactMap(\.self) + wants).first { $0.id == one.id }?.words, meaning = one.goal == .eat ? said : said.checked(for: typed ?? one.wish.words)
        let searches = meaning.searches(for: one.goal), means = Want.Means(then: Array(searches.dropFirst()), wish: one.wish)
        func read(_ want: inout Want) { want.search = searches.first; want.means = means }
        if var want = ask?.want, want.id == one.id { read(&want); ask = ask?.about(want) }
        if let i = joys.firstIndex(where: { $0.id == one.id }) {
            joys[i].wish = one.wish
            guard let first = searches.first else { return }
            joys[i].kinds = meaning.places.map(\.kind)
            let mine = wants.filter { $0.joy == one.id }.map(\.id)
            for id in mine.dropFirst() { strike(id) }
            if let n = wants.firstIndex(where: { $0.id == mine.first }) { wants[n].search = first; wants[n].means = means; nowhere.removeAll { $0 == mine.first } }
        } else if let n = wants.firstIndex(where: { $0.id == one.id }) { read(&wants[n]); nowhere.removeAll { $0 == one.id } }
    }
    public mutating func drop(_ joy: Joy) {
        joys.removeAll { $0.id == joy.id }
        for want in wants where want.joy == joy.id { strike(want.id) }
        clearIfEmpty()
    }
    /// Whether the map found anything within reach for each of these. A search it didn't answer says nothing, so it isn't in here.
    public mutating func searched(_ found: [UUID: Bool]) {
        nowhere.removeAll { found[$0] != nil }; nowhere += wants.map(\.id).filter { found[$0] == false }
        if let teased, nowhere.contains(teased) { self.teased = nil }
    }
    /// The joys the map found nowhere to go for.
    public var scarce: Set<UUID> { Set(joys.map(\.id).filter { joy in let all = wants.filter { $0.joy == joy }; return !all.isEmpty && all.allSatisfy { nowhere.contains($0.id) } }) }
    /// They picked some, or said later. Either way it's settled, and they're back at the start.
    public mutating func answerJoys(now: Date) {
        askedJoys = now
        if phase == .asking { settle(.closed(.finished), now); rise(now: now) }
    }

    /// What walks can take the place of: every habit they picked, and what their goals are about.
    public var habits: [Swap] { Self.unique((swap.map { [$0] } ?? []) + moreSwaps + goals.compactMap(\.swap)) }
    private static func unique(_ all: [Swap]) -> [Swap] { all.reduce(into: []) { some, one in if !some.contains(where: { $0.habit.caseInsensitiveCompare(one.habit) == .orderedSame }) { some.append(one) } } }
    /// As many as they like. A goal goes with some of them: picking the habit sets the goal too, while there's room for one more, and a goal whose habit is gone goes with it.
    /// At setup they've just been asked about goals, so there a habit doesn't set one by itself.
    public mutating func trade(_ new: [Swap], calendar: Calendar) {
        let had = Set(habits.map(\.habit)), new = Self.unique(new), has = Set(new.map(\.habit))
        swap = new.first; moreSwaps = Array(new.dropFirst())
        let kept = goals.filter { $0.habit.map(has.contains) ?? true }, set = isNew ? [] : Goal.allCases.filter { !kept.contains($0) && ($0.habit.map { has.contains($0) && !had.contains($0) } ?? false) }
        picked.goals = Goal.allCases.filter((kept + set).prefix(Goal.most).contains)
        expectHabits(calendar)
    }
    private mutating func expectHabits(_ calendar: Calendar) {
        let habits = habits; taste.expect(habits, calendar: calendar); before?.taste.expect(habits, calendar: calendar)
        for i in (earlier ?? []).indices { earlier![i].taste.expect(habits, calendar: calendar) }
    }
    /// The habit a walk could take the place of, if any of theirs.
    public func habit(for o: Outing, calendar: Calendar) -> Swap? { Swap.best(of: habits, for: o, calendar: calendar) }

    // MARK: Just me, or with a friend

    /// One choice for every way to start. With just them, nothing that's suggested has somebody in it whom they haven't named.
    public var isWithFriend: Bool { withFriend == true }
    public mutating func go(withFriend: Bool) {
        let was = isWithFriend; self.withFriend = withFriend
        guard was != withFriend else { return }
        // Just them is just them, and whoever turns it on again begins with anyone.
        ticked = nil
        // What was found before was for the other one.
        unasked?.found = nil
    }
    /// Whether asking somebody along has a place on a board about this one: they said it's with a friend, or somebody is in it already.
    public func offersToAsk(on o: Outing) -> Bool { isWithFriend || o.friend != nil || Together.named(in: o.want.words) != nil || mate(on: o) != nil }
    /// A friend nobody has named, for whoever has no names on their list.
    static var anyFriend: Want { Want(SweetWalkCore.say(kept: Typed.aFriend), .person)! }

    // MARK: Goals and streak

    public var goals: [Goal] { picked.goals }
    /// How many times a week, or days, or minutes. Whoever picked a goal before the numbers were theirs to set keeps the one it had.
    public func target(for goal: Goal) -> Int { (goal == .outFiveDays ? outDays : aimsAt?[goal.rawValue]).map(goal.scale.within) ?? goal.usual }
    public var aims: Aims { Aims(goals, numbers: Dictionary(uniqueKeysWithValues: goals.map { ($0, target(for: $0)) })) }
    /// The first few screens have been seen.
    public var welcomed: Bool { isWelcomed ?? false }
    public mutating func welcome() {
        isWelcomed = true; reached = nil
    }
    public mutating func reach(_ screen: Int) { if isNew { reached = screen } }
    /// Setup hasn't been finished. From its first screen on that's written down, so somebody who closes the app halfway is asked the rest. Anyone from before that with a list or a walk knows what the app is for.
    public var isNew: Bool { isWelcomed.map(!) ?? (wants.isEmpty && joys.isEmpty && crate.isEmpty) }
    public mutating func meet() { if isNew { isWelcomed = false } }
    /// The habit in a goal is also what the signs offer to take the place of. Without the goal, a habit they picked themselves stays.
    /// A goal without a number keeps the one it's on.
    public mutating func aim(for goals: [Goal], numbers: [Goal: Int] = [:], calendar: Calendar) {
        let had = aims.numbers.merging(numbers) { _, new in new }
        picked.goals = Goal.allCases.filter(goals.contains).prefix(Goal.most).map(\.self)
        let kept = had.filter { self.goals.contains($0.key) }.reduce(into: [Goal: Int]()) { all, one in all[one.key] = one.key.scale.within(one.value) }
        outDays = kept[.outFiveDays]; let others = kept.filter { $0.key != .outFiveDays }; aimsAt = others.isEmpty ? nil : Dictionary(uniqueKeysWithValues: others.map { ($0.key.rawValue, $0.value) })
        expectHabits(calendar)
    }
    /// Walks since Monday.
    public func week(now: Date, calendar: Calendar) -> [Slice] {
        guard let monday = Week.days(of: now, calendar: calendar).first else { return [] }
        return crate.filter { $0.when >= monday && $0.when <= now }
    }
    public func progress(on goal: Goal, now: Date, calendar: Calendar) -> Int { min(target(for: goal), goal.done(in: week(now: now, calendar: calendar), calendar: calendar)) }
    /// Whether the weather has already made today free.
    public func isFree(_ day: Date, calendar: Calendar) -> Bool { (stayedIn ?? []).contains(Self.key(day, calendar)) }
    public func streak(now: Date, calendar: Calendar) -> Streak {
        Streak(outs: Set(crate.map { Self.key($0.when, calendar) }), stayedIn: Set(stayedIn ?? []), first: crate.map(\.when).min(), now: now, calendar: calendar)
    }
    /// The weather kept someone in for the rest of today, by the standard limits or their own.
    public mutating func stayIn(on day: Date, calendar: Calendar) {
        let key = Self.key(day, calendar)
        if !(stayedIn ?? []).contains(key) { stayedIn = Array(((stayedIn ?? []) + [key]).suffix(400)) }
    }

    // MARK: A day

    /// Call when the app opens. Keeps a plan that's still good and lets go of one that isn't.
    public mutating func wake(now: Date, calendar: Calendar) {
        let sameDay = calendar.isDate(settled, inSameDayAs: now)
        // Whatever comes of this, with nothing else up it's the walk that's next.
        letTimeGo(now: now); leadWithTheNext(now: now); defer { rise(now: now) }
        askAnew(); letGoOfOld(now); if purse?.isGood(now) == false, !isPurseKept { purse = nil }; endsInAdvance()
        // Whoever has ordered before stays on with what they had. Everybody else is asked first, and until then the helper may spend nothing.
        if rules.ordersAhead == nil, hasOrdered { rules.week = Rules.formerWeek }
        // A plan from before it went by its table does from now on.
        each { $0.keepToTheTable(now: now, calendar) }
        looksAtPaying(now: now)
        // What gets you out, left open until another day, is a Later. The sign they were promised doesn't wait for it.
        if phase == .asking, !sameDay { answerJoys(now: now) }
        // Going anyway was for that day.
        asides.removeAll { !calendar.isDate($0.said, inSameDayAs: now) }
        switch phase {
        case .asking: return
        // The start screen stays until someone asks, or until a promised sign is due.
        case .empty, .closed(.finished):
            if !upcoming.isEmpty || sameDay || teased == nil || (promisedFor ?? "") > Self.key(now, calendar) { return }
            // It may have been found already, a moment ago and while nobody was looking.
            if putUpFound(now: now, calendar: calendar) { return }
        case .looking:
            // Asking for the location interrupts the app, and that mustn't lose what someone asked for.
            if ask != nil || wish != nil { if !sameDay { settle(.empty, now) }; return }
        case .offer(let o):
            // One to leave for right away moves along with the clock, for as long as somebody could still be on their way to the door.
            // A door that has shut meanwhile is no reason to go, so then it looks again.
            if now < (o.goesNow ? settled + 3600 : o.leave + 10 * 60) { if o.goesNow, hitch(o.asOf(now), calendar) != nil { again(now: now) }; return }
            if ask != nil { settle(.empty, now); return }
        case .going(let o): if now < o.home { return }; callOff(); hasGone(o, now)
        case .walking(let o, let since): if calendar.isDate(since, inSameDayAs: now) { return }; hasGone(o, now)
        // The walk counts either way. Nobody's asked about it hours later, and nothing is learned from a question nobody answered.
        case .paid(let o):
            if now < settled + Self.warm { return }
            been.insert(o.spot.key); settle(.closed(.finished), now)
            if sameDay { return }
        case .closed(let why):
            // A plan under the weather is still a plan, and goes when its time has gone.
            if let plan { if now < plan.home { return }; callOff(); hasGone(plan, now); break }
            if case .declined = why, sameDay, upcoming.isEmpty || now < settled + Self.warm { return }
            // The weather, the signal and the settings can have changed, so these look again by themselves, for the same thing. Whoever has just been to the window gets a moment to say what's there.
            if sameDay {
                switch why {
                case .noForecast where now.timeIntervalSince(settled) < 900: return
                case .weather, .noForecast, .offline, .location, .lost: if ask != nil || wish != nil { return again(now: now) }
                default: break
                }
            }
            // Something they asked for isn't looked for again by itself. Whoever only glanced at a message finds the answer still up.
            if ask != nil { if sameDay, now.timeIntervalSince(settled) < 900 { return }; settle(.empty, now); return }
        }
        // Today's sign is for whoever has nothing planned.
        if upcoming.isEmpty { look(now: now, calendar: calendar) } else { settle(.empty, now) }
    }
    /// Whether Profile hasn't been opened yet today. Then its week lights up, and after this it doesn't until tomorrow.
    public mutating func lightsTheWeek(now: Date, calendar: Calendar) -> Bool {
        let today = Self.key(now, calendar); defer { litOn = today }
        return litOn != today
    }
    /// Call after `wake`. The first time somebody opens the app each day, one suggestion comes up by itself, and it's looked for from here. After that the app opens on the start screen.
    /// The very first day isn't one of those: they've just been through setup. Nor is one with a walk planned, or with something else still up.
    /// `mayLook` is no where it couldn't be found without asking them anything, or where they came for something else. The day counts as opened all the same.
    public mutating func greet(mayLook: Bool, now: Date, calendar: Calendar) -> Bool {
        let today = Self.key(now, calendar), before = openedOn; openedOn = today; remindsOfCoach(today, before: before)
        guard let before, before < today, mayLook, !isNew, isPractice != true, upcoming.isEmpty, phase == .empty || phase == .closed(.finished) else { return false }
        look(now: now, calendar: calendar); return phase == .looking
    }
    /// Start looking: for what was asked, or for today's sign. `again` is for the same question once more, and then what they've lifted for it still is. `lifting` is what they say yes to by asking. `gap` is the one they've tapped in their day, instead of one of the times to pick from.
    public mutating func look(for new: Ask? = nil, again: Bool = false, lifting: Lift? = nil, in gap: ClosedRange<Date>? = nil, now: Date, calendar: Calendar) {
        // Something that's on the list is the one from the list, with everything that's been learned about it.
        let new: Ask? = if let want = new?.want, !want.isWhole, let known = onList(want) { new?.about(known) } else { new }
        // "Right now" has its own way of not leading with the same place twice.
        if new != ask || new == nil || new?.isNow == true || !again && gap != self.gap { shown = nil }
        wish = nil; held = nil; shut = nil; isAnyDay = nil; if !again { lifted = lifting; self.gap = gap }
        // A plan stays one, with everything that's its own, whatever else they look for.
        putAside()
        letGoOfPassing(besides: new?.want)
        ask = new
        // Something they typed a moment ago has no kinds yet, but it's something to look for.
        settle(wants.isEmpty && !joys.contains { $0.kinds.isEmpty } && new == nil ? .empty : .looking, now); rise(now: now)
    }
    /// Puts away what was asked for and goes back to the start.
    public mutating func leave(now: Date) {
        if storm?.plan != nil { return }   // a plan stays a plan
        switch phase { case .looking, .offer, .closed: callOff(); ask = nil; shown = nil; wish = nil; lifted = nil; gap = nil; letGoOfPassing(); settle(.empty, now); rise(now: now); default: break }
    }

    /// Chooses what to put up without putting it up yet, so there's a moment to find out what's worth it there. Something that was asked for gets up to two others beside it.
    /// Whatever the advice says, it only ever orders what's allowed: within reach, in the light and the weather they like, nowhere they avoid, nothing that has closed for good, and nothing that breaks a promise.
    /// `dropped` is what else was looked into. That's only said when there are fewer than three to pick from.
    public mutating func pick(_ answer: Look.Answer, dropped: [Dropped] = [], now: Date, calendar: Calendar, using random: inout some RandomNumberGenerator) -> Outing? {
        guard phase == .looking else { return nil }
        let found: [Outing], close: [[Outing]]
        switch answer {
        // What's beside it is for the gap they've tapped too, while there's anything for that at all.
        case .up(let some, let beside): (found, close) = (some, some.contains(where: isInTheirGap) ? beside.map { $0.filter(isInTheirGap) } : beside)
        case .stay(let reasons, let walk, let after, let bad, let own):
            // Whoever asked for something that's on at certain hours sees the next time it is before any other good time.
            let shows = hasShows(ask?.what) ? after.filter { $0.showing != nil } : []
            let (all, first, leads) = betterTimes(after, calendar, using: &random)
            stay(reasons, for: walk, after: (shows.isEmpty ? all : after).map(calling), bad: bad, first: (shows.first ?? first).map(calling), leads: !shows.isEmpty || leads, now: now, calendar, using: &random); storm?.own = own; return nil
        case .unknown(let isCovered): settle(.closed(.noForecast), now); isUncovered = !isCovered; return nil
        case .nearby: settle(.closed(.nearby), now); return nil
        case .time(let why): settle(.closed(.time), now); shut = why; return nil
        case .silent: settle(.closed(.offline), now); return nil
        }
        let (options, last) = mayGoUp(found, calendar), advice = asked(on: now, calendar), order = advice?.order ?? []
        let ranks = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) }); var describer = Describer(been: been, isWhole: mayRead, calendar)
        func rank(_ o: Outing) -> Int? { ranks.isEmpty ? nil : ranks[describer.place(o)] }
        // Its order is the order. All but for things they keep saying no to: those come last, whoever puts them first.
        let refused = Set(goesBy.strong.filter { !$0.isUp }.map(\.id)), isDaily = ask == nil
        func best(_ some: [Outing]) -> Outing? {
            let some = Planner.surest(itself(isDaily ? Planner.fresh(some, last: last) : some), calendar), wanted = some.filter { !refused.contains("want/\($0.want.id)") }, first = wanted.compactMap(rank).min()
            return choose(from: first == nil ? some : wanted.filter { rank($0) == first }, habits: isDaily ? habits : [], calendar, using: &random)
        }

        var chosen: Outing?, rest: [Outing] = [], coach: [Outing]?
        func byCoach() -> [Outing]? { coach = coached(options, now: now, calendar: calendar); return coach }
        if let ask {
            // Minutes leave it to the app what for, so the first time that's the pair from setup.
            let isOpen = if case .minutes = ask { true } else { false }, isAdvised = !order.isEmpty
            chosen = best(again(options) ?? (wantsCloser ? closer(ask.isNow ? theirs(options) : options) : nil) ?? wished(options) ?? (ask.isNow || isOpen ? byCoach() : nil) ?? (ask.isNow ? onAWhim(options, calendar, isOpen: isOpen, isAdvised: isAdvised) : isOpen ? inPairs(options, calendar, isAdvised: isAdvised) : options))
            let wanted = goals.filter { progress(on: $0, now: now, calendar: calendar) < target(for: $0) }
            if let chosen { rest = Planner.others(besides: chosen, from: options, ask: ask, goals: wanted, been: been, calendar, among: { closer(ask.isNow ? theirs($0) : then($0, with: chosen, calendar)) }, next: best) }
        } else {
            chosen = best(again(options) ?? wished(options) ?? closer(byCoach() ?? inPairs(options, calendar, isAdvised: !order.isEmpty)))
            if let chosen { rest = beside(chosen, of: found, now: now, calendar) { some in best(closer(then(some, with: chosen, calendar))) } }
        }
        guard var pick = chosen else { settle(.closed(.nearby), now); return nil }
        // The same walk at another time is still the coach's. What they've named themselves never is.
        if ask?.want == nil && coach?.contains(where: { $0.id == pick.id }) == true || sameWalk.map({ $0.isCoached == true && Self.name($0) == Self.name(pick) }) == true { pick.isCoached = true }
        else if isDaily, wish == nil { coachIsAnswered(now, calendar) }   // it had nothing for today after all
        // What it said is about its first choice, so any other has nothing to say for itself.
        if !order.isEmpty, rank(pick) == 0 { pick.why = Array(advice!.advice!.because.prefix(Note.most.because)) }
        // It was asked about this one, and nothing came in time.
        if let advice, order.isEmpty, advice.seen.contains(describer.place(pick)) { pick.isByPhone = true }
        // The closest of what they asked for is first of the others, whatever the advice or the goals say. What gives up a half of what they asked for only fills up after all that's both.
        let beside = close.compactMap { choose(from: $0, calendar, using: &random) }, less = pick.gives == nil ? beside.filter { $0.gives != nil } : []
        // Another place where something's on is another evening out, though it's for the same words.
        let isShow = hasShows(ask?.what), isOn = isShow && pick.showing != nil
        let first = beside.filter { o in !less.contains { $0.id == o.id } && (o.want.id != pick.want.id || !o.want.hasSameWords(as: pick.want) || isShow && o.showing != nil && o.spot.key != pick.spot.key) }
        var all = first + rest.filter { o in !first.contains { $0.want.isSameThing(as: o.want) } } + less
        // A park comes after everything that's on, and not in place of it.
        if isOn { all = all.filter { $0.showing != nil } + all.filter { $0.showing == nil } }
        rest = all.prefix(2).map(calling); pick = calling(pick)
        // The last card says what isn't there.
        if rest.count < 2, !dropped.isEmpty { let why = Array(dropped.prefix(Dropped.most)); if rest.isEmpty { pick.dropped = why } else { rest[rest.count - 1].dropped = why } }
        alternatives = rest.isEmpty ? nil : rest
        return pick
    }
    /// The same for what the planner found by itself.
    public mutating func pick(_ result: Result<[Outing], Planner.NothingError>, now: Date, calendar: Calendar, using random: inout some RandomNumberGenerator) -> Outing? {
        switch result {
        case .success(let found): return pick(.up(found, beside: []), now: now, calendar: calendar, using: &random)
        case .failure(let nothing):
            if case .weather(let reason) = nothing.why { if phase == .looking { settle(.closed(.weather(reason)), now) }; return nil }
            return pick(nothing.why == .nearby ? .nearby : .time(), now: now, calendar: calendar, using: &random)
        }
    }
    /// What's left once everything they were promised is kept, and what mustn't go up twice running. Advice is only ever about these.
    func mayGoUp(_ found: [Outing], _ calendar: Calendar) -> (options: [Outing], last: UUID?) {
        let found = inTheirGap(found.filter { [offLimits, self] in !offLimits.contains($0.spot.key) && !self.isNever($0) }); var (options, last) = promised(found, calendar)
        // Another part of the day was promised. The place they liked an hour later is still a better answer than another place.
        if wish == .badTime, again(options) == nil { options += again(found) ?? [] }
        // "Show me others" shows others, until there are none left.
        let fresh = shown == nil ? [] : options.filter(isNew)
        return (fresh.isEmpty ? options : fresh, last)
    }
    private func isInTheirGap(_ o: Outing) -> Bool { gap?.contains(o.leave) ?? true }
    /// A gap they've tapped is when it's for. With nothing in that, it's whatever comes closest to it, and that says so.
    private func inTheirGap(_ some: [Outing]) -> [Outing] {
        guard let gap else { return some }
        let inside = some.filter(isInTheirGap); guard inside.isEmpty else { return inside }
        func far(_ o: Outing) -> TimeInterval { max(gap.lowerBound.timeIntervalSince(o.leave), o.leave.timeIntervalSince(gap.upperBound)) }
        guard let closest = some.map(far).min() else { return some }
        return some.filter { far($0) <= closest + 1800 }.map { o in var o = o; if o.miss == nil { o.miss = .gap(gap) }; return o }
    }
    static func name(_ o: Outing) -> String { "\(o.want.id) \(o.spot.key) \(o.company ?? "")" }
    /// The place alone, for one that may come up again and isn't anything different.
    private static func justThere(_ o: Outing) -> String { "seen \(o.spot.key) " }
    private func isNew(_ o: Outing) -> Bool { !(shown ?? []).contains(Self.name(o)) && !wasTurnedDown(o.spot.key) }
    /// "None of these", and they'd like something different. A place that has closed since changes nothing about that.
    var wantsDifferent: Bool { wish != nil && owed?.reason == .notInTheMood }
    /// Then no place comes back that was up already since they began looking, whatever it was up for. A park is the same park when it's called a patch of green.
    func wasTurnedDown(_ place: String) -> Bool { wantsDifferent && (shown ?? []).contains { $0.split(separator: " ", maxSplits: 1).last?.hasPrefix("\(place) ") == true } }
    /// The same about something they've named, which they still want: whether any place for it was up.
    func wasTurnedDown(for want: UUID) -> Bool {
        guard wantsDifferent, owed?.things == nil, case .want? = ask else { return false }
        return (shown ?? []).contains { $0.hasPrefix("\(want) ") }
    }
    func promised<O: Offerable>(_ options: [O], _ calendar: Calendar) -> (options: [O], last: UUID?) {
        let options = owed?.kept(from: options, calendar) ?? options
        // Someone who's asked for something gets that. What was promised for a daily sign waits for one.
        guard ask == nil else { return (options, nil) }
        let new = options.filter { picked.kinds.contains($0.wantID) }, promised = new.isEmpty ? options.filter { $0.wantID == teased } : new
        guard promised.isEmpty else { return (promised, nil) }
        // The same thing isn't on two signs running, unless it's the same walk they asked for at another time.
        let others = sameWalk == nil ? options.filter { !isLast($0.wantID) } : []
        return (others.isEmpty ? options : others, last)
    }
    public mutating func putUp(_ pick: Outing, from: Whereabouts? = nil, now: Date) {
        guard phase == .looking else { return }
        let all = ([pick] + others).map { o in var o = o; o.isListed = isWished(o.spot) ? true : nil; o.from = from; return o }, outing = all[0], rest = alternatives == nil ? nil : Array(all.dropFirst())
        owed = nil; letGoOfFormer(); if ask?.isNow == true { whim = outing.spot.key }
        if ask == nil { teased = nil; picked.kinds = []; last = outing.want.id }
        else if case .minutes? = ask, isFirst { last = outing.want.id }   // and tomorrow's sign is for something else
        if ask != nil || wish != nil {
            // Whoever looks once more goes round again when there's nothing new. Whoever wanted something better has been told so, and nothing is forgotten.
            let up = ([outing] + (rest ?? [])).map(Self.name), old = shown ?? []
            shown = wish != nil ? old.filter { !up.contains($0) } + up : (up.allSatisfy { !old.contains($0) } ? old : []) + up
        }
        settle(.offer(outing), now); alternatives = rest; sawOne = true
    }
    public mutating func found(_ result: Result<[Outing], Planner.NothingError>, now: Date, calendar: Calendar, using random: inout some RandomNumberGenerator) {
        if let pick = pick(result, now: now, calendar: calendar, using: &random) { putUp(pick, now: now) }
    }
    public mutating func couldNotLook(_ why: Closed, now: Date) { if phase == .looking { settle(.closed(why), now) } }

    /// Swaps one of the others into the lead. The old lead takes its place in the list.
    public mutating func prefer(_ o: Outing) {
        guard case .offer(let lead) = phase, var rest = alternatives, let i = rest.firstIndex(where: { $0.id == o.id }) else { return }
        let next = rest[i]; rest[i] = lead
        phase = .offer(next); alternatives = rest
        if ask == nil { last = next.want.id }   // tomorrow it's something else than what they went for
    }
    /// Whatever they have planned stays, unless it's at the same time. Then this only counts when it says what it's instead of.
    /// `friends` is who's one now, so whoever they've ticked comes along by the name on the button.
    public mutating func yes(insteadOf ids: Set<Outing.ID> = [], with friends: Friends? = nil, now: Date, calendar: Calendar) {
        guard case .offer(let o) = phase, makesRoom(for: o, insteadOf: ids, now: now) else { return }
        if mayGetToKnow { taste.learn(Taste.features(of: o, been: been, calendar: calendar), yes: true) }
        // Whoever says yes to a walk with somebody they typed has said yes to that name too.
        settleIn(o.want); if let who = ask?.want, who.kind == .person, o.company == who.words { settleIn(who) }
        if o.isCoached == true { coachIsAnswered(now, calendar) }
        let rest = alternatives, old = replacing, stood = byItself(on: o, now: now); var plan = takesAlong(o, friends); plan.isUntaught = isHeldBack ? true : nil; plan.stood = plan.friend == nil ? stood : nil
        wish = nil; settle(.going(plan), now); giveWay(old, now: now); alternatives = rest   // the choices stay up until the board has turned over
    }
    public mutating func no(_ reason: Taste.Reason?, now: Date, calendar: Calendar) {
        if case .offer(let o) = phase { no(reason, to: o, now: now, calendar: calendar) }
    }
    private mutating func no(_ reason: Taste.Reason?, to o: Outing, now: Date, calendar: Calendar) {
        var was = asItIs; if isCalledOff { was.calledOff = o }
        let steps = (earlier ?? []) + (before.map { [$0] } ?? [])
        if mayGetToKnow { taste.learn(Taste.features(of: o, been: been, calendar: calendar), yes: false, because: reason) }
        if reason == .gone { isClosed(o.spot.key, now: now) }
        tellCoach(passed: o, because: reason, now: now, calendar)
        owed = reason.map { Owed(reason: $0, minutes: o.minutes, time: Taste.time(o.leave, calendar)) }
        callOff()
        wish = nil; settle(.closed(.declined(reason)), now)
        // "Not today" is for all of it, so no word comes later that day either.
        if reason == nil { rest(on: now, calendar: calendar) }
        before = was; earlier = steps.isEmpty ? nil : Array(steps.suffix(4))
    }
    /// What the last no was promised. The app says "something closer next time", so the next sign has to be, or be the closest there is.
    struct Owed: Codable, Equatable, Sendable {
        var reason: Taste.Reason, minutes: Int, time: String
        /// What was up when they asked for something different. It's nil when they had named what they're after, because they still want that. After a no it's nil too, because nothing goes up twice running anyway.
        var things: [UUID]?
        /// Every part of the day they've said no to in a row, when they asked for another time.
        var parts: [Note.Part]?
        func kept<O: Offerable>(from options: [O], _ calendar: Calendar) -> [O] {
            switch reason {
            case .tooFar:
                let most = max(minutes - 1, options.map(\.minutes).min() ?? 0)
                return options.filter { $0.minutes <= most }
            case .badTime:
                let others = options.filter { "time/\($0.part(calendar))" != time }
                return others.isEmpty ? options : others
            case .notInTheMood:
                let others = options.filter { !(things ?? []).contains($0.wantID) }
                return others.isEmpty ? options : others
            case .gone: return options
            }
        }
    }
    /// Plans change. That isn't an opinion about dumplings, so nothing is learned.
    public mutating func changeOfPlan(now: Date) {
        var was = asItIs
        // With something else on at that time the plan waits under that, and Back goes to the plan itself.
        if storm?.clash != nil, let plan { was.phase = .going(plan); was.others = storm?.others }
        switch was.phase { case .going, .walking: callOff(); settle(.closed(.declined(nil)), now); before = was; default: break }
    }
    private var asItIs: Before { Before(phase: phase, others: alternatives, taste: taste, owed: owed, teased: teased, ask: ask, shown: shown, last: last, wish: wish, lifted: lifted, gap: gap, rests: unasked?.rests ?? []) }
    public var canGoBack: Bool { before != nil }
    /// What was up when they asked for something better.
    var wasUp: [Outing] {
        let gone = offLimits; var steps = (earlier ?? []) + [before].compactMap(\.self), why = wish, up: [Outing] = []
        // That one of those has closed for good changes nothing about the ones before it.
        while let reason = why, let step = steps.popLast() {
            for o in [step.outing].compactMap(\.self) + (step.others ?? []) where !gone.contains(o.spot.key) && !up.contains(where: { $0.want.id == o.want.id && $0.spot.key == o.spot.key }) { up.append(o) }
            why = reason == .gone ? step.wish : nil
        }
        return up
    }
    /// Undoes the last no or change of plan, along with anything it taught. An order that was called off stays off. Call `wake` next: the walk's time may have gone.
    public mutating func back(now: Date) {
        guard let was = before else { return }
        let steps = earlier ?? []
        if wish == .gone || phase == .closed(.declined(.gone)), let o = was.outing { gone.removeAll { $0.id == o.spot.key } }
        takesBack(was.outing?.id)
        taste = was.taste; owed = was.owed; teased = was.teased
        // A gap they tapped made a question of what nobody had asked for, so then it's nobody's question again.
        ask = gap == nil ? was.ask ?? ask : was.ask; shown = was.shown; last = was.last ?? last; wish = was.wish; lifted = was.lifted; gap = was.gap
        if let rests = was.rests { unasked?.rests = rests; if unasked == Unasked() { unasked = nil } }
        settle(was.phase, now); alternatives = was.others
        before = steps.last; earlier = steps.count > 1 ? steps.dropLast() : nil
        sendAgain()
    }
    /// For a runner whose trip is over while the plan it was for is up.
    mutating func sendAgain() {
        guard let o = current else { return }
        let isOut = if case .walking = phase { true } else { false }
        phase = phase.with(sendAgain(for: o, isOut: isOut))
    }
    /// A plan is for its day, and so was the weather it was made with. Before that day comes there's nothing to leave for yet.
    public func mayLeave(now: Date, calendar: Calendar) -> Bool {
        guard case .going(let o) = phase else { return false }
        return now >= calendar.startOfDay(for: o.leave)
    }
    public mutating func setOff(now: Date) {
        guard case .going(let o) = phase else { return }
        if run?.id == o.id {
            // Off so much sooner than the table asks for that their yes is still good after all, and the helper has it.
            if run!.isLapsed == true, run!.yes?.reaches(now, spare: 0) == true { run!.isWanted = true; run!.isLapsed = nil }
            if run!.isWanted || run!.isLapsed == true || now == o.leave || o.stood != nil { run!.hasLeft = true }
        }
        settle(.walking(o, since: now), now)
    }
    public mutating func arrive(now: Date, calendar: Calendar) {
        guard case .walking(let o, let since) = phase else { return }
        crate.append(Slice(id: o.id, words: isWithout(o) && o.want.kind == .person ? o.spot.name : o.words, place: o.spot.name, minutes: o.minutes, when: now, insteadOf: habit(for: o, calendar: calendar)?.habit,
                           with: isWithout(o) ? nil : o.friend, wasNew: !been.contains(o.spot.key), spot: o.spot, trail: o.trail, tempF: o.hour?.tempF, since: since,
                           untaught: o.isUntaught == true ? Untaught(features: Taste.features(of: o, been: been, calendar: calendar), isYes: true) : nil))
        learnsFromWalks()
        // Whatever hasn't been ordered by now shouldn't be.
        // That would give their table back, too. With one, what never went in just doesn't: there's nobody left to say that they've set off.
        if let run, run.id == o.id, run.isWanted, [.none, .waiting, .changed].contains(run.order), !run.mayHaveSeat { callOff() }
        crate[crate.count - 1].isFor = isWithout(o) && o.want.kind == .person ? nil : o.purpose
        if o.isCoached == true { crate[crate.count - 1].isCoached = true }
        crate[crate.count - 1].team = teamedUp(now: now, calendar); tellCoach(about: o.id, calendar)
        settle(.paid(o), now); looksAtPaying(now: now)
    }
    /// Tries a word on. It counts once it's said.
    public mutating func pick(_ shout: Shout) {
        guard case .paid(let o) = phase, let i = crate.firstIndex(where: { $0.id == o.id }), crate[i].worthIt == nil else { return }
        crate[i].shout = shout
    }
    /// The word for a walk. It's also the answer to whether it was worth it. `hasHealth` is whether this copy can put walks into Apple Health.
    public mutating func say(_ shout: Shout, now: Date, calendar: Calendar, hasHealth: Bool = false) {
        guard case .paid(let o) = phase, let i = crate.firstIndex(where: { $0.id == o.id }) else { return }
        // A file from when the habit had a board of its own can have the word already.
        guard crate[i].worthIt == nil else { return finish(crate[i], now, hasHealth) }
        crate[i].shout = shout
        rate(shout.wasWorthIt, now: now, calendar: calendar, hasHealth: hasHealth)
    }
    public mutating func rate(_ worthIt: Bool, now: Date, calendar: Calendar, hasHealth: Bool = false) {
        guard case .paid(let o) = phase, let i = crate.firstIndex(where: { $0.id == o.id }), crate[i].worthIt == nil else { return }
        crate[i].worthIt = worthIt
        if crate[i].untaught == nil { crate[i].untaught = Untaught(features: Taste.features(of: o, been: been, calendar: calendar), isYes: false) }
        learnsFromWalks()
        been.insert(o.spot.key); tellCoach(about: o.id, calendar)
        finish(crate[i], now, hasHealth)
    }
    /// What their walks say about them, in the order they went. Each says it once, and a guest's say nothing until somebody has signed in.
    private mutating func learnsFromWalks() {
        guard mayGetToKnow else { return }
        func learn(_ features: [String], _ yes: Bool) { taste.learn(features, yes: yes); before?.taste.learn(features, yes: yes); for i in (earlier ?? []).indices { earlier![i].taste.learn(features, yes: yes) } }
        for i in crate.indices.sorted(by: { crate[$0].when < crate[$1].when }) {
            guard let it = crate[i].untaught else { continue }
            func about(_ parts: String...) -> [String] { it.features.filter { one in parts.contains { one.hasPrefix($0) } } }
            crate[i].untaught = nil
            if it.isYes { learn(it.features, true) }
            guard let worthIt = crate[i].worthIt else { continue }
            learn(about("want/", "company/", "place/"), worthIt)
            // It really was instead of something, so this thing at this time of day is worth more than the walk alone.
            if crate[i].tookThePlaceOf != nil { learn(about("want/", "time/"), true) }
        }
    }
    /// Somebody has signed in. What they did as a guest counts from here on. It's no answer about the large model: whoever hasn't given one is asked, and until then it gets nothing.
    mutating func takesThemIn() { learnsFromWalks(); passSignIn() }
    /// The question that shows whether this is a swap or just one more thing to do. It's on the board with the word, so it can be answered, answered again, or left alone, and left alone it was never asked.
    public mutating func tookItsPlace(_ did: Bool?, now: Date) {
        guard let i = crate.indices.last, crate[i].insteadOf != nil, now.timeIntervalSince(crate[i].when) < 86400 else { return }
        switch phase { case .paid, .asking, .closed(.finished): crate[i].tookItsPlace = did; tellCoach(about: crate[i].id, .current); default: break }
    }
    /// The best moment to ask what else someone would go out for is right after they went and it was worth it. Once is enough.
    /// Then it's the walk that's next, if there is one.
    /// Nobody's asked two things after one walk. The question about Apple Health goes first, and this one is for the next walk that was worth it.
    private mutating func finish(_ walk: Slice, _ now: Date, _ hasHealth: Bool) { settle(askedJoys == nil && walk.worthIt == true && asksAfterAWalk(hasHealth: hasHealth, maySignIn: false) != .health ? .asking : .closed(.finished), now); rise(now: now) }
    /// How often outings really replaced the habit they were meant to.
    public var swaps: (made: Int, asked: Int) {
        let asked = crate.compactMap(\.tookItsPlace)
        return (asked.filter { $0 }.count, asked.count)
    }
    /// Back stays while something better is looked for and shown. Anything else is a new start.
    mutating func settle(_ next: Phase, _ now: Date) {
        switch next { case .looking, .offer: break; case .closed(let why) where why != .finished: break; default: replacing = nil }
        phase = next; settled = now; alternatives = nil; storm = nil; if next.outing != nil || next == .empty { held = nil }; isUncovered = nil; if wish == nil || next == .empty { wish = nil; before = nil; earlier = nil }
    }

    // MARK: More than one walk. `Plans.swift` has the rest of it.

    /// Puts up a walk that was waiting, with everything that's its own. What was up goes, so whoever calls this has put that away.
    mutating func putUp(_ it: Upcoming, now: Date? = nil) {
        ask = it.ask; shown = nil; lifted = nil; gap = nil; shut = nil; isAnyDay = nil; wish = nil; settle(it.phase, now ?? it.settled); held = nil
        (alternatives, storm, run, former, noted) = (it.others, it.storm, it.run, it.former, it.noted)
    }
    /// Everything that's about what's up, back the way it was there. What the walks have in common stays as it is by now.
    mutating func putBack(_ was: Stall) {
        (phase, ask, alternatives, shown, settled) = (was.phase, was.ask, was.alternatives, was.shown, was.settled)
        (run, former, storm, noted, isUncovered) = (was.run, was.former, was.storm, was.noted, was.isUncovered)
        (held, lifted, gap, isAnyDay, shut, replacing) = (was.held, was.lifted, was.gap, was.isAnyDay, was.shut, was.replacing); (wish, before, earlier) = (was.wish, was.before, was.earlier)
    }
    /// Its time went by while it was up.
    private mutating func hasGone(_ o: Outing, _ now: Date) { miss(o); settle(.empty, now) }
    var settledAt: Date { settled }
    /// The walk that's next leads. Whatever else was up has had its quarter of an hour, and something they're only looking at stays until it's nearly time to leave.
    private mutating func leadWithTheNext(now: Date) {
        guard let next = upcoming.first?.plan, now >= settled + 900 else { return }
        if let plan { if next.leave < plan.leave { putAside(); rise(now: now) }; return }
        switch phase { case .looking, .offer, .closed: if next.leave - 1800 <= now { leave(now: now) }; default: return }
    }

    // MARK: What's worth it there

    /// The outing a sign is up for, or that's under way.
    public var current: Outing? { phase.outing }
    /// Whether it's the kind of thing this person goes out for, by what they said and by what they've found before.
    public func likes(_ tip: Tip) -> Bool {
        joys.contains { Tip.Kind.leaning($0.words).contains(tip.kind) } || crate.flatMap(\.spotted).filter { $0.kind == tip.kind }.count >= 2
    }
    /// The few things worth saying about where they're going. When they go for food, a dish from the place's own menu says it best, so it leads.
    public func best(for o: Outing, now: Date) -> [Tip] {
        let treat = { (tip: Tip) in o.want.kind == .food && tip.kind == .taste && tip.source == .theirs }
        let all = Tip.best(o.tips, liked: { treat($0) || likes($0) }, now: now, arrive: max(now, o.arrive)); return all.filter(treat) + all.filter { !treat($0) }
    }
    /// Something learned after the sign went up. The others beside it can be learned about too.
    public mutating func learn(_ tips: [Tip], trail: Trail? = nil, about id: UUID) {
        func more(_ o: Outing) -> Outing {
            var o = o; o.trail = o.trail ?? trail
            // The first who knows the way from where they are knows how long it takes, too. At an easy pace, the way the map reckons.
            if o.isRough == true, let trail { o.spot.minutes = max(1, Int((trail.meters / (o.spot.way == .foot ? 80 : o.spot.way.street)).rounded(.up))); o.isRough = nil }
            for tip in tips where o.tips.count < 12 && !o.tips.contains(where: { $0.id == tip.id }) { o.tips.append(tip) }
            return o
        }
        if let o = current, o.id == id { phase = phase.with(more(o)) } else if let i = alternatives?.firstIndex(where: { $0.id == id }) { alternatives![i] = more(alternatives![i]) }
    }
    /// They found it, or tapped the wrong one.
    public mutating func saw(_ tip: Tip, _ did: Bool) {
        guard let o = current, let i = crate.firstIndex(where: { $0.id == o.id }), o.tips.contains(tip) else { return }
        crate[i].spotted.removeAll { $0.id == tip.id }
        if did { crate[i].spotted.append(tip) }
    }
    /// They found something nobody had told them about and typed it, or they take it back. One that's among the things to tap is that one.
    /// It stays on this phone, and it steers nothing: only they know what kind of thing it is.
    public mutating func found(own typed: String, _ did: Bool, now: Date) {
        guard let o = current, let i = crate.firstIndex(where: { $0.id == o.id }), let find = Self.find(typed) else { return }
        if did, let tip = best(for: o, now: now).first(where: { Self.isSame($0.thing, find) }) { return saw(tip, true) }
        if !did { crate[i].own.removeAll { Self.isSame($0, find) } } else if !crate[i].own.contains(where: { Self.isSame($0, find) }) { crate[i].own.append(find) }
    }
    /// What they typed, tidied. Nil while there's nothing to read in it, and nil when it's longer than a chip can hold: that's said, and nothing is cut off.
    public static func find(_ typed: String) -> String? { Want.tidy(typed).flatMap { $0.count > Tip.longestThing ? nil : $0 } }
    public static func isTooLong(_ typed: String) -> Bool { Want.tidy(typed).map { $0.count > Tip.longestThing } ?? false }
    /// A keyboard's capital makes no difference, and neither does an accent somebody left out.
    static func isSame(_ a: String, _ b: String) -> Bool { a.compare(b, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }

    /// When the habit usually starts that something could take the place of, so word of it can come a little before. None when it takes the place of nothing, and more than one when the habit has more.
    public func usualHours(for want: Want) -> [Int] {
        let habits = habits; if want.kind == .food, let order = habits.first(where: { $0.habit == Swap.orderingIn }) { return order.hours }
        return habits.filter { $0.habit != Swap.orderingIn }.min { $0.hours[0] < $1.hours[0] }?.hours ?? []
    }
    /// What tomorrow's sign will be for, if it can.
    public var next: Want? { wants.first { $0.id == teased && ($0.kind != .person || isWithFriend) } }
    /// Picks what tomorrow's sign will probably be. Nil if the map knows nowhere for anything on the list: then there's nothing to promise.
    public mutating func tease(now: Date, calendar: Calendar, using random: inout some RandomNumberGenerator) -> (want: Want, day: Date)? {
        teased = nil
        guard let day = calendar.date(byAdding: .day, value: 1, to: now) else { return nil }
        let wants = wants.filter { !nowhere.contains($0.id) && ($0.kind != .person || isWithFriend) && !isPassing($0) }, new = wants.filter { picked.kinds.contains($0.id) }, options = new.isEmpty ? wants.filter { !isLast($0.id) && $0.kind != .person } : new, likely = options.isEmpty ? wants : options
        let mood = goesBy.draw(using: &random, for: Set(likely.map { "want/\($0.id)" }))
        guard let pick = likely.max(by: { mood["want/\($0.id)"]! < mood["want/\($1.id)"]! }) else { return nil }
        teased = pick.id; promisedFor = Self.key(day, calendar)
        return (pick, day)
    }
    // MARK: The next walk. `Next.swift` works it out.

    /// The same person, asking for nothing in particular. What tomorrow's sign was going to be for isn't settled either: it goes by this.
    var daily: Stall { var s = self; s.ask = nil; s.wish = nil; s.shown = nil; s.lifted = nil; s.gap = nil; s.teased = nil; s.picked.kinds = []; s.letGoOfPassing(); return s }
    /// What the look for it is about: any day after this one, as far as they usually go.
    public var lookingAhead: Stall { var s = daily; s.phase = .looking; s.ask = .minutes(rules.longestWalk, .tomorrow); return s }
    /// The sign and the word about it are for the same thing as what the board says. False when it isn't on their list: then what was picked before stands.
    public mutating func promise(_ next: Next, calendar: Calendar) -> Bool {
        guard wants.contains(where: { $0.id == next.outing.want.id }) else { return false }
        teased = next.outing.want.id; promisedFor = Self.key(next.outing.leave, calendar); return true
    }
    /// One tap, and it's the plan.
    public mutating func keep(_ next: Next, insteadOf ids: Set<Outing.ID> = [], with friends: Friends? = nil, now: Date, calendar: Calendar) {
        guard case .closed = phase else { return }
        putAside(); ask = nil; wish = nil; settle(.looking, now); alternatives = next.others
        putUp(next.outing, now: now); yes(insteadOf: ids, with: friends, now: now, calendar: calendar)
    }
    /// All of them side by side, to choose from.
    public mutating func seeAll(_ next: Next, now: Date) {
        guard case .closed = phase else { return }
        putAside(); ask = lookingAhead.ask; wish = nil; isAnyDay = true; settle(.looking, now); alternatives = next.others
        putUp(next.outing, now: now)
    }
    /// The walk they were told about, or would have been. It's put up as it is while what's known about it is fresh, and anything older is looked for again. False when there's none to put up.
    @discardableResult public mutating func putUpFound(now: Date, calendar: Calendar) -> Bool {
        let ask = lookingAhead(now: now, calendar: calendar).ask
        guard let found = unasked?.found, let next = found.next, next.outing.leave > now, now.timeIntervalSince(found.at) <= Self.fresh, isOpen(next.outing.leave, calendar), makeRoom(now: now, calendar: calendar) else { return false }
        // That's what the sign was promised for, so it's kept.
        seeAll(next, now: now); self.ask = ask; teased = nil; return true
    }
    /// Whatever was up when the app was closed goes, unless it's a walk they're on. A plan that's still ahead waits. Old ones are let go of the way they are when the app is opened, and a walk nobody spoke of again counts all the same.
    mutating func makeRoom(now: Date, calendar: Calendar) -> Bool {
        letTimeGo(now: now); if let plan { if now < plan.home { putAside() } else { callOff(); hasGone(plan, now) } }
        switch phase {
        case .walking(_, let since) where calendar.isDate(since, inSameDayAs: now): return false
        case .closed where plan == nil: break
        case .paid(let o): been.insert(o.spot.key); settle(.closed(.finished), now)
        default: settle(.closed(.finished), now)
        }
        return true
    }
    /// A few wants to look for now, likeliest first, so no more leaves the phone than it needs.
    /// "Get me moving" works before there's a list, so it fills up with things most people like.
    /// Somebody who wants to go now has no use for what makes no sense at this hour, so that comes last.
    public func toLookFor(atMost n: Int, at hour: (now: Date, calendar: Calendar)? = nil, using random: inout some RandomNumberGenerator) -> [Want] {
        func inTime(_ some: [Want]) -> [Want] { if ask?.isNow == true, let hour { forNow(some, hour.now, hour.calendar) } else { some } }
        let mood = goesBy.draw(using: &random, for: Set(wants.map { "want/\($0.id)" }))
        func liked(_ a: Want, _ b: Want) -> Bool { mood["want/\(a.id)"]! > mood["want/\(b.id)"]! }
        // Something to do is looked for as the kinds of place there are for it.
        // Somebody to see can come along to anywhere that's good, and the park is only one of those.
        let isSeeing = ask?.want?.kind == .person
        // A joy can have more kinds than there are questions for. The one they liked, and want at another time, is always among them.
        if let want = ask?.want, !isSeeing {
            let kinds = wants.filter { want.isWhole ? $0.joy == want.joy && !isNever($0) : isSame($0, want) }.sorted(by: liked), same = kinds.filter { $0.id == sameWalk?.want.id }
            return kinds.isEmpty ? [want] : Array((same + kinds.filter { !same.contains($0) }).prefix(n))
        }
        let n = isSeeing ? n - 1 : n, them = isSeeing ? [ask!.want!] : []
        let up = owed?.things ?? [], places = wants.filter { $0.kind != .person && !up.contains($0.id) && !isNever($0) }, pool = places.isEmpty && isWithFriend && ask == nil && wish == nil ? wants : places
        // Up to three things they've just picked, then the usual order, so there's always something else to fall back on.
        let new = mixed(pool.filter { picked.kinds.contains($0.id) }.sorted(by: liked)).prefix(3)
        let mine = Array(inTime(new + pool.filter { !new.contains($0) }.sorted { a, b in
            if (a.id == teased) != (b.id == teased) { return a.id == teased }
            if isLast(a.id) != isLast(b.id) { return isLast(b.id) }
            return liked(a, b)
        }).prefix(n))
        guard ask != nil || wish != nil || pool.isEmpty else { return mine }
        let all = mine + inTime(Want.starters.filter { onList($0) == nil && !up.contains($0.id) && !isNever($0) }).prefix(n - mine.count)
        // "Another time" is about the same walk, so what it was for is always looked for.
        guard let same = sameWalk?.want, !isSeeing || same.kind != .person else { return them + all }
        return same.kind == .person ? [same] : them + Array(([same] + all.filter { $0.id != same.id }).prefix(n))
    }
    public func hasBeen(to spot: Spot) -> Bool { been.contains(spot.key) }

    // MARK: What it knows

    /// The same thing said again within ten minutes is counted on its line, the way a till does it.
    public mutating func print(_ line: ReceiptLine) {
        if let i = receipt.lastIndex(where: { $0.to == line.to }), receipt[i].sent == line.sent, line.at.timeIntervalSince(receipt[i].at) < 600 { receipt[i].times = (receipt[i].times ?? 1) + 1; return }
        receipt.append(line); if receipt.count > 400 { receipt.removeFirst(receipt.count - 400) }
    }
    /// What it thinks, in words. It can have a view on the things it suggests when a list is short, too. A guest still finds here what was learned before, to read and to rub out.
    public var hunches: [Taste.Opinion] { taste.opinions(wants: wants.map(whereIt) + Kind.standIns) }
    /// Something typed can go down well in one place and not in another, so those say which: "bird watching at a park".
    private func whereIt(_ want: Want) -> Want {
        guard let place = want.search.flatMap(Venue.init(search:)), joys.contains(where: { $0.id == want.joy && !$0.isReady }) else { return want }
        var want = want; want.words += " \(place.there)"; return want
    }
    /// Rubbed out for good, so Back can't bring it back either.
    public mutating func forget(_ belief: String) { taste.forget(belief); before?.taste.forget(belief); for i in (earlier ?? []).indices { earlier![i].taste.forget(belief) }; for i in crate.indices { crate[i].untaught?.features.removeAll { $0 == belief } } }
    public mutating func forgetEverything() {
        takesBackTheYes(); coachForgets(); taste.forgetEverything(); crate = []; been = []; receipt = []; errands = []; run = nil; former = nil; loose = nil; alsoLoose = []; missed = []; avoided = []; wishes = []; gone = []; firstName = nil
        for i in upcoming.indices { waiting![i].run = nil; waiting![i].former = nil }
        // Whoever is signed in stays so, and what their devices have spent still counts. That has a page of its own.
        if !isPurseKept { purse = nil; account = nil; through = nil }
        stayedIn = nil; last = nil; whim = nil; held = nil; lifted = nil; gap = nil; shut = nil; isAnyDay = nil; teased = nil; promisedFor = nil; nowhere = []; owed = nil; before = nil; earlier = nil; wish = nil; help = nil; shown = nil
        asides = []; saidFine = nil; unasked = nil; turn = nil; rhythm = nil; lineUp = nil; plus = nil; sawOne = nil; mates = nil; ticked = nil; around = nil
        // The one for a plan that's still up has to be found again.
        if noted?.plan != (current ?? plan)?.id { noted = nil }
    }

    /// Somewhere they'd rather not be sent again, or would after all.
    public mutating func avoid(_ place: String, _ on: Bool) { avoided.removeAll { $0 == place }; if on { avoided.append(place); dropFound(at: place); letGoOfPlanned(at: place, now: settled) } }
    /// What was found by itself isn't said any more.
    mutating func dropFound(at place: String) { if let next = unasked?.found?.next, ([next.outing] + next.others).contains(where: { $0.spot.key == place }) { unasked!.found = nil } }
    /// It turns by itself once, and never again.
    public var mayShowItsBack: Bool { showedItsBack != true }
    public mutating func showItsBack() { showedItsBack = true }
    /// And its back does the same, to show that a tap turns it face up again.
    public var mayShowTheWayBack: Bool { showedTheWayBack != true }
    public mutating func showTheWayBack() { showedTheWayBack = true }
    public mutating func open(in app: MapsApp?) { mapsApp = app }
    /// The same about reminders. It comes up again with a plan a week later, and never sooner.
    public mutating func passReminders(now: Date) { passedReminders = now }
    public func mayOfferReminders(now: Date) -> Bool { reminds == nil && passedReminders.map { now.timeIntervalSince($0) >= 7 * 24 * 3600 } ?? true }
    /// Takes a place off the patch: every outing there, and its name wherever it was written down.
    public mutating func forget(place id: String) {
        let homes = addresses(), gone = crate.filter { homes[$0.id] == id }, names = Set(gone.map(\.place) + gone.compactMap { $0.spot?.site.flatMap { URL(string: $0)?.host() } })
        crate.removeAll { s in gone.contains { $0.id == s.id } }; missed.removeAll { $0.spot == id }
        let there = upcoming.filter { $0.plan?.spot.key == id }.compactMap(\.plan?.id); mates?.removeAll { one in there.contains { $0 == one.plan } }; for o in there { drop(o, now: settled) }
        for i in upcoming.indices { waiting![i].others?.removeAll { $0.spot.key == id }; waiting![i].storm?.rows.removeAll { $0.spot.key == id }; waiting![i].storm?.others?.removeAll { $0.spot.key == id } }
        if noted?.spot == id, noted?.whose == .theirs { noted = nil }
        been.remove(id); dropFound(at: id); letGoOfPlanned(at: id, now: settled); lineUp?.changes.removeAll { names.contains($0.place) || id.hasPrefix("\($0.place)@") }; avoided.removeAll { $0 == id }; self.gone.removeAll { $0.id == id }; wishes.removeAll { one in one.key == id || gone.contains { $0.spot.map(one.isThere) ?? false } }; shown?.removeAll { $0.contains(id) }; if whim == id { whim = nil }; if held?.spot.key == id { held = nil }
        func rub(_ s: String) -> String { names.reduce(s) { $0.replacingOccurrences(of: $1, with: SweetWalkCore.say("somewhere you've forgotten")) } }
        for i in receipt.indices { receipt[i].sent = rub(receipt[i].sent) }
        errands.removeAll { e in names.contains { e.did.contains($0) } }
        for other in [run, former].compactMap(\.self) where names.contains(other.place) || gone.contains(where: { $0.id == other.id }) { if other.id == run?.id { run = nil } else { former = nil } }
        func isThere(_ o: Outing?) -> Bool { o.map { $0.spot.key == id } ?? false }
        if ([before].compactMap(\.self) + (earlier ?? [])).contains(where: { isThere($0.outing) || $0.others?.contains(where: isThere) == true }) { before = nil; earlier = nil }
        alternatives?.removeAll(where: isThere); storm?.rows.removeAll(where: isThere); storm?.others?.removeAll(where: isThere)
        if let o = current ?? plan, isThere(o) || gone.contains(where: { $0.id == o.id }) { mates?.removeAll { $0.plan == o.id }; phase = .closed(.finished); alternatives = nil; storm = nil; rise(now: settled) }
    }
    /// The one name each outing's place goes by here. Outings from before Sweet Walk kept locations only have a name,
    /// so they're matched to the one place that has it. If two do, there's no telling which it was.
    func addresses() -> [UUID: String] {
        let keys = been.union(crate.compactMap { $0.spot?.key }), named = Dictionary(grouping: keys) { String($0[..<($0.lastIndex(of: "@") ?? $0.endIndex)]) }
        return Dictionary(crate.map { s in (s.id, s.spot?.key ?? named[s.place].flatMap { $0.count == 1 ? $0[0] : nil } ?? s.place) }) { a, _ in a }
    }

    /// The next private answer, if one is due: at most one a week and eight in a lifetime, and only if the person said yes.
    public mutating func answer(now: Date, calendar: Calendar) -> PrivateAnswer? {
        let rested = answered.last.map { now.timeIntervalSince($0) >= 7 * 86400 } ?? true
        guard sharesAnswers, answered.count < PrivateAnswer.lifetime, rested, let answer = nextAnswer(now: now, calendar: calendar) else { return nil }
        answered.append(now)
        return answer
    }
    /// The next message, for showing before anyone agrees to send it. The coins for each answer come from this phone's
    /// secret number, so looking again can't flip them, and the message shown is the message sent.
    public func nextAnswer(now: Date, calendar: Calendar) -> PrivateAnswer? {
        var random = SplitMix(quiet.secret ^ (UInt64(answered.count + 1) &* 0xA24BAED4963EE407))
        let week = (calendar.dateComponents([.day], from: calendar.startOfDay(for: quiet.firstDay), to: now).day ?? 0) / 7
        let lately = crate.filter { $0.when > now - 7 * 86400 && $0.when <= now }
        // Nothing here counts anyone's walks, so that question never comes up.
        switch PrivateAnswer.due(week: week, countsWalks: false) {
        case .walk: return nil
        case .worth: return PrivateAnswer(.worth, truth: lately.contains { $0.worthIt == true }, using: &random)
        case .swap: return PrivateAnswer(.swap, truth: lately.contains { $0.tookItsPlace == true }, using: &random)
        case .week7: return PrivateAnswer(.week7, truth: !lately.isEmpty, using: &random)
        }
    }

    public static func key(_ day: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
}

// MARK: - Something better, and the first sign

extension Stall {
    /// "What would be better?" It teaches what a no with a reason does, and looks again at once. Nothing has ended, so what was up is one step back, with whatever this taught.
    /// "It's closed for good" teaches nothing. Whatever was beside that one can come up again, and so can the same thing somewhere else.
    /// About a plan they've called off it's the same question, and one step back from there is the board that says so, never the plan itself.
    public mutating func better(_ reason: Taste.Reason, now: Date, calendar: Calendar) {
        guard let o = notThis else { return }
        let up = [o] + others, names = up.map(Self.name), when = whenInstead(now: now, calendar: calendar)
        no(reason, to: o, now: now, calendar: calendar)
        if let when { ask = ask?.what.at(when) }
        // Another time is out of the gap they had tapped. Anything else that's better is for the same one.
        if reason == .badTime { gap = nil }
        // The same walk at another time isn't more of the same. When they'd like something different after that, it still isn't. What was beside one that has closed was never said no to.
        shown = (shown ?? []).filter { !names.contains($0) } + (reason == .badTime ? up.map(Self.justThere) : reason == .gone ? [] : names)
        switch (reason, ask) {
        // Someone who asked for a number of minutes and finds them too many has asked for fewer.
        case (.tooFar, .minutes(let most, let when)?): ask = .minutes(max(Self.fewest, min(most, o.minutes - 1)), when)
        case (.tooFar, .want(let want, let when, let most?, let said)?): ask = .want(want, when, within: max(Self.fewest, min(most, o.minutes - 1)), said: said)
        // Another time is what's left of today, and then tomorrow. After tomorrow, and for whoever never said when, it's another part of the day.
        case (.badTime, let was?) where [.now, .soon].contains(was.when):
            // Nobody has said from when tomorrow, so it's all of it.
            let next = restOfToday(now: now, calendar: calendar)?.when ?? .tomorrow; ask = was.what.at(next)
            // What they've lifted was about today.
            if next.isTomorrow { lifted = nil }
        case (.badTime, let was?) where [.laterToday, .tonight].contains(was.when) || was.when?.earliest != nil && was.when?.isTomorrow == false: ask = was.what.at(.tomorrow); lifted = nil
        // After tomorrow's morning comes its afternoon, for whoever could still pick that. The part of the day they've just said no to stays out, on whichever day it is.
        case (.badTime, let was?) where was.when == .tomorrowMorning: ask = was.what.at(.tomorrowAfternoon); let parts = refusedParts((earlier ?? []) + [before].compactMap(\.self), calendar); owed?.parts = parts
        case (.badTime, .want?), (.badTime, nil): let parts = refusedParts((earlier ?? []) + [before].compactMap(\.self), calendar); owed?.parts = parts
        // What they've typed is still what they're after, so something different is somewhere else for it.
        case (.notInTheMood, .want(let want, _, _, _)?) where !want.isOnePlace: break
        // There's only one of a place they named, so then it's anything else they'd go out for, at the time they said and no farther than they said.
        case (.notInTheMood, let was): owed?.things = up.map(\.want.id); if case .want(_, let when, let most, _)? = was { ask = when.map { .minutes(most ?? rules.longestWalk, $0) } }
        case (.gone, nil): last = nil
        default: break
        }
        wish = reason; phase = .looking
        if reason == .gone { owed = owing(calendar) }
    }
    /// "Another time", and then they tap a gap in their day: the same once more, for then. What they said no to is still one step back.
    public mutating func look(in open: OneDay.Open, now: Date, calendar: Calendar) {
        guard case .offer = phase, wish == .badTime, let when = open.when else { return }
        // Nobody had said what for on the one that goes up by itself, so it's for as long as they usually walk.
        ask = (ask?.what ?? .usual(rules)).at(when); lifted = open.lift; gap = open.leave
        callOff(); settle(.looking, now)
    }
    /// What "What would be better?" is about: the one that leads, or the plan they've just called off.
    public var notThis: Outing? { if case .offer(let o) = phase { o } else if isCalledOff { before?.outing } else { nil } }
    /// Something else in their own words, for the time they've said already. Nil for whoever never said one, so they're asked.
    public func instead(_ what: Ask.What, now: Date, calendar: Calendar) -> Ask? { whenInstead(now: now, calendar: calendar).map(what.at) }
    /// When that would be for. What they asked for yesterday and for tomorrow is for today by now.
    private func whenInstead(now: Date, calendar: Calendar) -> Ask.When? {
        guard let when = ask?.when, when.isTomorrow, let o = notThis, calendar.isDate(o.leave, inSameDayAs: now) else { return ask?.when }
        // The earliest they'd leave still holds, for as long as that's ahead of them.
        if let first = when.earliest, calendar.minutes(of: now) < first { return .todayFrom(first) }
        return restOfToday(now: now, calendar: calendar).flatMap { $0.leave?.contains(o.leave) == true ? $0.when : nil } ?? .now
    }
    /// What the last thing they wanted better still asks for. That a place has closed changes nothing about it, so then it's whatever they'd wanted before that.
    private func owing(_ calendar: Calendar) -> Owed? {
        var steps = (earlier ?? []) + [before].compactMap(\.self), why = wish
        while why == .gone, let step = steps.popLast() { why = step.wish }
        guard let why, let was = steps.last, let o = was.outing else { return nil }
        var owed = Owed(reason: why, minutes: o.minutes, time: Taste.time(o.leave, calendar))
        if why == .notInTheMood, was.ask?.want.map(\.isOnePlace) != false { owed.things = ([o] + (was.others ?? [])).map(\.want.id) }
        if why == .badTime, was.ask?.when.map(\.isTomorrow) != false { owed.parts = refusedParts(steps, calendar) }
        return owed
    }
    /// The part of the day they've just said no to, and the ones before it, if "Another time" is all they've been saying.
    private func refusedParts(_ steps: [Before], _ calendar: Calendar) -> [Note.Part] {
        var steps = steps, parts: [Note.Part] = []
        while let step = steps.popLast(), let o = step.outing { parts.append(o.part(calendar)); if step.wish != .badTime { break } }
        return parts
    }
    /// The walk that "Another time" was said about, or that "Let's go" came too late for. They liked it, and only the hour was wrong.
    var sameWalk: Outing? { held ?? (wish == .badTime ? before?.outing : nil) }
    /// Whether they've just said "Go anyway" about that one. Then a time they've said it about comes before a good one, or they'd get the same one again.
    var goesAnyway: Bool { held?.mayGoAnyway == true }
    /// So it leads again, if there's another part of the day for it. Nil if there's no such walk, or no time for it.
    private func again(_ options: [Outing]) -> [Outing]? {
        guard let walk = sameWalk.map(Self.name) else { return nil }
        // The hour they've said no to isn't another time.
        let no = held == nil && wish == .badTime ? before?.outing?.leave : nil, same = options.filter { Self.name($0) == walk && $0.leave != no }
        return same.isEmpty ? nil : same
    }
    /// The others beside it are for that time too, while there are any.
    private func then(_ some: [Outing], with lead: Outing, _ calendar: Calendar) -> [Outing] {
        guard wish == .badTime else { return some }
        let then = some.filter { $0.part(calendar) == lead.part(calendar) && calendar.isDate($0.leave, inSameDayAs: lead.leave) }
        return then.isEmpty ? some : then
    }
    /// Also once one of the closer ones turns out to have closed.
    var wantsCloser: Bool { wish != nil && owed?.reason == .tooFar }
    /// "Closer" means a good bit closer. Fifteen minutes after sixteen is no answer while there's something at five, so whatever saves less than a quarter of the way waits until there's nothing else.
    private func closer(_ some: [Outing]) -> [Outing] {
        guard wantsCloser, let owed else { return some }
        let near = some.filter { $0.minutes * 4 <= owed.minutes * 3 }
        return near.isEmpty ? some : near
    }
    /// How long SWEET! waits for an answer.
    static let warm: TimeInterval = 3600
    /// What's behind NOT TODAY is a plan they had made, and not a suggestion they didn't want.
    public var isCalledOff: Bool { switch (phase, before?.phase) { case (.closed(.declined), .going?), (.closed(.declined), .walking?): true; default: false } }
    /// Nothing closer than this is a walk, so nobody is asked to look for it.
    static let fewest = 3
    /// What a look keeps to: their own limits, the ones in what they asked for, and less of them after "Closer" and "Another time".
    public var limits: Rules {
        var limits = rules; if let ask { limits.longestWalk = longest(ask.what) }; limits = lifting(limits)
        // Whoever asks for something open late tonight has said that the hour and the dark are fine.
        if let ask, ask.isLate { limits = Lift(dark: true, hours: true).off(limits) }
        guard wish != nil, let owed else { return limits }
        switch owed.reason {
        case .tooFar: limits.longestWalk = max(Self.fewest, min(limits.longestWalk, owed.minutes - 1))
        // Another part of the day, today or tomorrow, while there's any left that they like.
        case .badTime:
            func isLeft(_ no: Set<Note.Part>) -> Bool { Note.Part.allCases.contains { !no.contains($0) && limits.allows($0) } }
            let all = Set(owed.parts ?? []), last = Set((owed.parts ?? []).prefix(1))
            limits.spared = isLeft(all) ? all : isLeft(last) ? last : []
        case .notInTheMood, .gone: break
        }
        return limits
    }

    func lifting(_ rules: Rules) -> Rules { lifted?.off(rules) ?? rules }

    /// How many minutes there at most that is: what they've said, or as far as they usually go for it.
    public func longest(_ what: Ask.What) -> Int { what.minutes ?? usual(for: what.want) }
    /// As far as they've really gone for this sort of thing, the way they go now. It's the farthest of the last three, on the next step of the slider. One walk is no habit yet, and one that wasn't worth it is none at all, so then it's their usual limit. It's never past that either, because that's where the slider ends. For a guest it's always that: the number they've set themselves, and nothing made of their walks.
    public func usual(for want: Want? = nil) -> Int {
        guard mayGetToKnow, let want, want.kind != .person else { return rules.longestWalk }
        let kind = Kind.named(in: want.words) ?? Kind.of(want), isAKind = ![.somewhere, .somethingToEat].contains(kind)
        func isLike(_ slice: Slice) -> Bool { slice.words.caseInsensitiveCompare(want.words) == .orderedSame || isAKind && Kind.named(in: slice.words) == kind }
        let gone = crate.filter { $0.worthIt != false && rules.pay.ways.contains($0.spot?.way ?? .foot) && isLike($0) }.sorted { $0.when < $1.when }.suffix(3).map(\.minutes)
        guard gone.count > 1, let most = gone.max() else { return rules.longestWalk }
        let scale = Scale.minutes(upTo: rules.longestWalk); return scale.within(max(Int(Reach.aWalk), (most + scale.step - 1) / scale.step * scale.step))
    }
    /// What they said before, for whoever changes it on "When?". The slider there ends at their longest walk too, so a number from before that was shorter is no longer than that.
    public func asFarAsTheyGo(_ what: Ask.What) -> Ask.What { what.minutes.map { what.within(min($0, rules.longestWalk)) } ?? what }
    /// How far to look when nothing was near: a quarter of an hour past where it has looked already, also when they've said how far for this walk only. Nil when that's as far as anybody goes, and after "Closer".
    public var farther: Int? {
        let looked = Reach.farthest(for: limits, isBoth: ask?.isBoth == true), scale = Scale.minutes
        return looked < scale.all.upperBound && !wantsCloser ? scale.within(looked + 15) : nil
    }
    /// That far is fine. My kind of walk goes along if it ended before that. A number of their own for this walk would still win over it, and so would how far they usually go for that, so then it's said for this walk too.
    public mutating func goFarther(to minutes: Int) {
        rules.longestWalk = max(rules.longestWalk, minutes)
        if let ask, longest(ask.what) < minutes { self.ask = ask.when.map { ask.what.within(minutes).at($0) } ?? ask }
    }
    /// "After dark is fine": what's only their own limit doesn't count for this walk, and it's looked for once more. If there's a time for the one on the board, that one leads, unless it was only up for want of anything else.
    public mutating func lift(_ more: Lift, now: Date, calendar: Calendar) {
        switch phase { case .offer, .closed: break; default: return }
        lifted = more.with(lifted ?? Lift()); onceMore(with: current, now: now, calendar: calendar)
    }
    /// The same look after they've said that something in its way doesn't count. `up` leads again if there's a time for it, and nothing that was up a moment ago is old by that.
    mutating func onceMore(with up: Outing?, now: Date, calendar: Calendar) {
        // Whatever they wanted better is still what it's looking for.
        if let still = owing(calendar) { owed = still }
        let names = ([current].compactMap(\.self) + others).map(Self.name)
        shown?.removeAll(where: names.contains); again(now: now); held = if case .again? = up?.miss?.inside { nil } else { up }
    }

    /// The first suggestion ever is what setup was for, whether it goes up by itself or they said how many minutes: the pair that was on the board a moment ago, at an hour when it can take the place of that habit if there is one. With nowhere to go for it, it's another pair, and without any it's one of the things they picked.
    /// Somebody who helps choose has an order of their own, and then it's any of the pairs.
    func inPairs(_ options: [Outing], _ calendar: Calendar, isAdvised: Bool = false) -> [Outing] {
        guard isFirst, wish == nil || wish == .gone else { return options }
        let picks = options.filter { picked.kinds.contains($0.want.id) }, options = picks.isEmpty ? options : picks
        if !isAdvised, let habit = habits.last, let want = habit.partner(in: list) {
            let painted = options.filter { Self.thing($0.want) == want.id }, both = painted.filter { self.habit(for: $0, calendar: calendar)?.habit == habit.habit }
            if !painted.isEmpty { return both.isEmpty ? painted : both }
        }
        let paired = options.filter { habit(for: $0, calendar: calendar) != nil }
        return paired.isEmpty ? options : paired
    }
    /// The daily sign has others beside it too, and they can be anything on the list. Only what leads was promised.
    private func beside(_ lead: Outing, of found: [Outing], now: Date, _ calendar: Calendar, next: ([Outing]) -> Outing?) -> [Outing] {
        let all = found.filter { [offLimits, self] in !offLimits.contains($0.spot.key) && !self.isNever($0) }, kept = owed?.kept(from: all, calendar) ?? all, fresh = kept.filter(isNew)
        let wanted = goals.filter { progress(on: $0, now: now, calendar: calendar) < target(for: $0) }
        // Another kind of the same thing isn't something else, while there is something else.
        var things: Set = [Self.thing(lead.want)]
        return Planner.others(besides: lead, from: fresh.isEmpty ? kept : fresh, ask: .minutes(limits.longestWalk, .soon), goals: wanted, been: been, calendar) { some in
            let others = some.filter { !things.contains(Self.thing($0.want)) }, pick = next(others.isEmpty ? some : others)
            if let pick { things.insert(Self.thing(pick.want)) }
            return pick
        }
    }
    private static func thing(_ want: Want) -> UUID { want.joy ?? want.id }
    /// Of what they've just picked, one kind of each comes before a second kind of any. For the first suggestion, what a habit goes with comes before all of it.
    private func mixed(_ new: [Want]) -> [Want] {
        let list = list, partners = isFirst ? habits.compactMap { $0.partner(in: list)?.id } : []
        var seen = Set<UUID>()
        let (first, more) = new.reduce(into: ([Want](), [Want]())) { all, want in if seen.insert(Self.thing(want)).inserted { all.0.append(want) } else { all.1.append(want) } }
        return first.filter { partners.contains(Self.thing($0)) } + first.filter { !partners.contains(Self.thing($0)) } + more
    }

    /// At launch. iOS starts the app again whenever its language changes, so there's no other moment for it. What was ready to tap is said in the new one: on the list, on the board that's up and about the walks they took. What somebody typed stays the way they typed it.
    public mutating func speak(_ now: Tongue) {
        guard tongue != now else { return }
        tongue = now
        for i in wants.indices { wants[i].words = Typed.again(wants[i].words) }
        for i in joys.indices { joys[i].words = Typed.again(joys[i].words); for k in joys[i].kinds.indices { joys[i].kinds[k].words = Typed.again(joys[i].kinds[k].words) } }
        for i in crate.indices { crate[i].words = Typed.again(crate[i].words); crate[i].with = crate[i].with.map(Typed.again) }
        for i in missed.indices { missed[i].words = Typed.again(missed[i].words); missed[i].with = missed[i].with.map(Typed.again) }
        for i in (lineUp?.changes ?? []).indices { lineUp!.changes[i].words = Typed.again(lineUp!.changes[i].words) }
        everywhere { want in var said = want; said.words = Typed.again(want.words); return said } along: { Typed.again($0) }
    }
    /// The same change to a thing wherever a walk for it is kept: on the board that's up, beside it, on the one before, and in what was asked.
    private mutating func everywhere(_ change: (Want) -> Want, along: (String) -> String = { $0 }) {
        func on(_ o: Outing) -> Outing { var o = o; o.want = change(o.want); o.company = o.company.map(along); o.called = o.called.map(along); return o }
        func on(_ phase: Phase) -> Phase { phase.outing.map { phase.with(on($0)) } ?? phase }
        phase = on(phase); alternatives = alternatives?.map(on)
        waiting = waiting?.map { was in var one = was; one.phase = on(was.phase); one.others = was.others?.map(on); one.storm?.plan = was.storm?.plan.map(on); return one }
        if let was = before { before!.phase = on(was.phase); before!.calledOff = was.calledOff.map(on); before!.others = was.others?.map(on) }
        for i in (lineUp?.days ?? []).indices { lineUp!.days[i].off = lineUp!.days[i].off.map(on); lineUp!.days[i].others = lineUp!.days[i].others?.map(on) }
        if let want = ask?.want { ask = ask?.about(change(want)) }
    }
}

// MARK: - Right now

extension Stall {
    /// "Let's go": the yes and the way out of the door in one, so its times are reckoned from here.
    /// It may have been up for a while. What was free, light, dry and open when it was found needn't be any more, and then it's looked for again, this one first.
    /// What nobody knows about the weather or the place isn't in the way.
    public mutating func goNow(_ sky: Sky?, insteadOf ids: Set<Outing.ID> = [], with friends: Friends? = nil, busy: [DateInterval], cards: [String: PlaceCard] = [:], now: Date, calendar: Calendar) {
        guard case .offer(var o) = phase, o.goesNow else { return }
        let rest = alternatives, names = ([o] + others).map(Self.name), said = deck(cards, calendar.timeZone).card(o.spot, for: o.want), card = said.map { o.card?.renewed(by: $0) ?? $0 } ?? o.card
        hear(cards, now: now)
        var around = Planner.Around(sky: sky, busy: busy + outFor(besides: ids), at: o.spot.at, rules: limits, now: now, calendar: calendar)
        if let card { around.cards = deck([o.spot.key: card], calendar.timeZone) }
        guard let still = Planner.chances(Planner.meant(.now), [o.want], [o.want.id: [o.spot]], around)[0].first, still.reasons.allSatisfy({ isSetAside($0, leaving: now) }) else {
            shown?.removeAll(where: names.contains); again(now: now); held = o; return
        }
        let was = o; o = o.moved(to: now, calendar); o.outlook = was.outlook; o.hour = sky == nil ? was.hour : still.outing.hour; (o.card, o.showing) = (still.outing.card, still.outing.showing)
        phase = .offer(o); yes(insteadOf: ids, with: friends, now: now, calendar: calendar); guard case .going = phase else { return }
        if let sky { leaves(in: sky, now: now) }
        setOff(now: now)
        alternatives = rest   // the choices stay up until the board has turned over
    }
    /// What leads when anything would do: something of theirs before anything of ours, and whatever comes first. Hardly ever the place that led last time, or the one they went to last.
    /// If it's the hour of one of their habits, it's something to do instead of that. Otherwise the first time is the pair from setup, as always.
    /// Whoever named something gets that, and only the place is left to choose.
    private func onAWhim(_ options: [Outing], _ calendar: Calendar, isOpen: Bool, isAdvised: Bool) -> [Outing] {
        func some(_ all: [Outing], _ isIt: (Outing) -> Bool) -> [Outing] { let some = all.filter(isIt); return some.isEmpty ? all : some }
        let mine = theirs(options), first = mine.map(\.leave).min(), next = Planner.surest(mine.filter { $0.leave == first }, calendar)
        let new = some(some(next) { $0.spot.key != whim }) { $0.spot.key != whim && $0.spot.key != crate.last?.spot?.key }
        guard isOpen else { return new }
        let instead = first.flatMap { due($0, calendar) }.map { habit in new.filter { self.habit(for: $0, calendar: calendar) == habit && isFor(habit, $0.want) } } ?? []
        return instead.isEmpty ? inPairs(new, calendar, isAdvised: isAdvised) : instead
    }
    private func theirs(_ options: [Outing]) -> [Outing] { let mine = options.filter { o in wants.contains { $0.id == o.want.id } }; return mine.isEmpty ? options : mine }
    /// The habit whose hour it is, if it's anywhere near.
    private func due(_ now: Date, _ calendar: Calendar) -> Swap? {
        func far(_ habit: Swap) -> Double { habit.distance(from: now, calendar: calendar) }
        return habits.filter { far($0) <= 2 }.min { far($0) < far($1) }
    }
    /// Only something to eat takes the place of ordering in.
    private func isFor(_ habit: Swap, _ want: Want) -> Bool { habit.habit != Swap.orderingIn || want.kind == .food }
    /// What there's any sense in going for at this hour comes first, and before that one thing for the habit whose hour it is.
    private func forNow(_ some: [Want], _ now: Date, _ calendar: Calendar) -> [Want] {
        let good = some.filter { $0.isOnePlace || Kind.of($0).makesSense(now + 15 * 60, calendar, light: nil) }
        let first = due(now, calendar).flatMap { habit in good.first { isFor(habit, $0) } }
        return [first].compactMap(\.self) + good.filter { $0.id != first?.id } + some.filter { want in !good.contains { $0.id == want.id } }
    }
}

// MARK: - Files from other versions

/// When a phone began, and the number nobody else knows that its coins come from.
struct Beginning: Codable, Equatable, Sendable { var secret: UInt64, firstDay: Date }

/// What someone's picked: goals, and kinds of a joy that haven't had a sign yet. One of those goes up next, so an answer shows.
/// Two versions of the app used the same name in their files, each for one of these. So a file can hold either, and from here on it holds both.
struct Picked: Codable, Hashable, Sendable, Blank {
    var goals: [Goal] = [], kinds: [UUID] = []
    static let blank = Picked()
    init() {}
    init(from decoder: any Decoder) throws {
        let all = try decoder.singleValueContainer().decode([String].self)
        goals = all.compactMap(Goal.init); kinds = all.compactMap(UUID.init)
    }
    func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(goals.map(\.rawValue) + kinds.map(\.uuidString)) }
}

/// The answer about help with choosing, the way files have it: true for a no, false for a yes, and null while there's none.
struct Refusal: Codable, Equatable, Sendable {
    var answer: Bool?
    init(_ answer: Bool? = nil) { self.answer = answer }
    init(from decoder: any Decoder) throws { answer = try? decoder.singleValueContainer().decode(Bool.self) }
    func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(answer) }
}
extension KeyedDecodingContainer {
    /// One version had the help on for everybody, and wrote nothing down for that. Of the files without an answer, only its files have `nowhere`, and in those it's a yes.
    /// Every other one is from a phone that was never asked.
    func decode(_ type: Refusal.Type, forKey key: Key) throws -> Refusal {
        if let said = try decodeIfPresent(type, forKey: key) { return said }
        return Refusal(!contains(key) && Key(stringValue: "nowhere").map(contains) == true ? false : nil)
    }
}

extension Stall.Slice {
    private enum Older: String, CodingKey { case company }
    /// By hand, because who came along has had two names.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self), older = try decoder.container(keyedBy: Older.self)
        id = try c.decode(UUID.self, forKey: .id); words = try c.decode(String.self, forKey: .words); place = try c.decode(String.self, forKey: .place)
        minutes = try c.decode(Int.self, forKey: .minutes); when = try c.decode(Date.self, forKey: .when)
        worthIt = try c.decodeIfPresent(Bool.self, forKey: .worthIt); insteadOf = try c.decodeIfPresent(String.self, forKey: .insteadOf).map(Swap.inEnglish); tookItsPlace = try c.decodeIfPresent(Bool.self, forKey: .tookItsPlace)
        with = try c.decodeIfPresent(String.self, forKey: .with) ?? older.decodeIfPresent(String.self, forKey: .company)
        wasNew = try c.decodeIfPresent(Bool.self, forKey: .wasNew); shout = try c.decodeIfPresent(Shout.self, forKey: .shout)
        spot = try c.decodeIfPresent(Spot.self, forKey: .spot); trail = try c.decodeIfPresent(Trail.self, forKey: .trail); tempF = try c.decodeIfPresent(Double.self, forKey: .tempF)
        isCoached = try c.decodeIfPresent(Bool.self, forKey: .isCoached); team = try c.decodeIfPresent(Team.self, forKey: .team); isFor = try c.decodeIfPresent(String.self, forKey: .isFor).flatMap(Purpose.init(rawValue:))
        _spotted = try c.decode(Added<[Tip]>.self, forKey: .spotted); _own = try c.decode(Added<[String]>.self, forKey: .own); _untaught = try c.decode(ForNow<Stall.Untaught>.self, forKey: .untaught)
        since = try c.decodeIfPresent(Date.self, forKey: .since); isInHealth = try c.decodeIfPresent(Bool.self, forKey: .isInHealth); bought = try c.decodeIfPresent(Bought.self, forKey: .bought)
    }
}
