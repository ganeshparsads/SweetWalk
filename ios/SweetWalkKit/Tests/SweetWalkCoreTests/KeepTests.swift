import Foundation
import Testing
@testable import SweetWalkCore

/// An update must never cost anyone their list, their crate or what the phone has learned.
struct KeepTests {
    enum Tree: Decodable, Equatable {
        case null, yes(Bool), number(Decimal), text(String), list([Tree]), fields([String: Tree])
        init(from decoder: any Decoder) throws {
            let c = try decoder.singleValueContainer()
            if c.decodeNil() { self = .null } else if let v = try? c.decode(Bool.self) { self = .yes(v) } else if let v = try? c.decode(Decimal.self) { self = .number(v) }
            else if let v = try? c.decode(String.self) { self = .text(v) } else if let v = try? c.decode([Tree].self) { self = .list(v) } else { self = .fields(try c.decode([String: Tree].self)) }
        }
        private static let sets: Set = [".been", ".rules.parts", ".help.asked.seen", ".keys", ".silent"]
        subscript(_ key: String) -> Tree? { if case .fields(let f) = self { f[key] } else { nil } }
        /// The hours somebody is out are kept to the minute now, under other names. This is an old file with the same hours said the new way, so all of it can be compared.
        var inMinutes: Tree {
            guard case .fields(var all) = self, case .fields(var rules)? = all["rules"] else { return self }
            for (hour, minute) in [("earliestHour", "earliest"), ("latestHour", "latest")] { if case .number(let n)? = rules.removeValue(forKey: hour) { rules[minute] = .number(n * 60) } }
            all["rules"] = .fields(rules); return .fields(all)
        }
        /// Every place where the other tree has lost or changed something this one says.
        func lost(in other: Tree?, at path: String = "") -> [String] {
            switch (self, other) {
            // A walk was once given its colors by chance and kept them. Now they follow from what it's for.
            case (.fields(let a), .fields(let b)?): a.filter { $0.key != "coat" }.flatMap { $1.lost(in: b[$0], at: "\(path).\($0)") }
            // A set has no order, so two files can list it differently.
            case (.list(let a), .list(let b)?) where Self.sets.contains(path): a.filter { !b.contains($0) }.map { "\(path): \($0)" }
            case (.list(let a), .list(let b)?): a.count == b.count ? zip(a, b).enumerated().flatMap { $1.0.lost(in: $1.1, at: "\(path)[\($0)]") } : ["\(path): \(a.count) became \(b.count)"]
            case (.number(let a), .number(let b)?): abs(a - b) < 0.000_001 ? [] : ["\(path): \(a) became \(b)"]
            default: self == other ? [] : ["\(path): \(self) became \(other.map { "\($0)" } ?? "nothing")"]
            }
        }
    }
    static func tree(_ value: some Encodable) throws -> Tree { try JSONDecoder().decode(Tree.self, from: JSONEncoder().encode(value)) }

    /// These files were written by the code that's on people's phones now. `Fixtures/README.md` says how.
    @Test(arguments: ["declined", "offer", "walking"]) func whatsOnAPhoneTodayStillOpens(_ name: String) throws {
        let data = try Data(contentsOf: repo.appending(path: "ios/SweetWalkKit/Tests/Fixtures/stall-0.1.0-\(name).json"))
        var s = try JSONDecoder().decode(Stall.self, from: data)
        // The days with a walk went with the quiet days they were compared to.
        #expect(try JSONDecoder().decode(Tree.self, from: data).inMinutes.lost(in: Self.tree(s)).filter { !$0.hasPrefix(".walked") } == [])
        #expect(s.getsHelp == nil, "nobody asked them yet")
        let twice = name == "declined"   // the other two were saved during the third outing
        #expect(s.wants.map(\.words) == ["dumplings", "the pond", "Maya"] && s.crate.map(\.minutes) == (twice ? [14, 24, 14] : [14, 24]) && s.sharesAnswers && s.rules.longestWalk == 30)
        #expect(s.quiet.secret == 9223372036854788167, "too big for most ways of reading a number, and every private answer hangs on it")
        // Places they walked to before Sweet Walk kept locations are still places they know.
        let places = s.places(calendar: cal)
        #expect(places.map(\.name) == (twice ? ["Lucky Fold", "Heron Pond"] : ["Heron Pond", "Lucky Fold"]) && places.map(\.visits.count) == (twice ? [2, 1] : [1, 1]))
        #expect(places.allSatisfy { ($0.at?.meters(to: Dot(40.71, -74)) ?? .infinity) < 100 })
        #expect(s.place(at: spot(), calendar: cal)?.known == (twice ? .familiar : .met))
        s.look(now: at(9, 0, day: 1, month: 6), calendar: cal); #expect(s.phase == .looking)
    }
    static func opened(_ name: String) throws -> (stall: Stall, lost: [String]) {
        let data = try Data(contentsOf: repo.appending(path: "ios/SweetWalkKit/Tests/Fixtures/stall-\(name).json")), s = try JSONDecoder().decode(Stall.self, from: data)
        #expect(try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) == s, "and once more")
        return (s, try JSONDecoder().decode(Tree.self, from: data).inMinutes.lost(in: tree(s)).filter { !$0.hasPrefix(".walked") && !$0.hasPrefix(".askedAnyway") })
    }
    /// The version with the runner. The help with choosing was on for everybody there until they turned it off, so on is a yes and off is a no.
    @Test(arguments: [("asking", true), ("helped", true), ("declined", true), ("ordered", false)]) func whatTheRunnersVersionSavedStillOpens(_ name: String, _ help: Bool) throws {
        let (s, lost) = try Self.opened("next-\(name)")
        #expect(lost.filter { !$0.hasPrefix(".crate[0].company") } == [], "only the name for who came along changed")
        #expect(s.getsHelp == help); #expect(s.goals.isEmpty && !s.welcomed)
        guard name != "asking" else { #expect(s.phase == .asking && s.joys.isEmpty); return }
        #expect(s.crate.map(\.with) == ["Maya", nil] && s.crate[1].spotted.map(\.thing) == ["great blue heron"] && s.crate[1].spot?.way == .bike)
        #expect(s.wants.map(\.words) == ["dumplings", "the pond", "Maya", "a climbing wall", "a bouldering cave", "a used bookshop"] && s.joys.map(\.words) == ["Climbing", "Books"] && s.picked.kinds == [s.wants[5].id])
        #expect(s.rules.pay == .either && s.rules.week == 2500 && s.avoided.count == 1 && s.errands.count == 2 && s.receipt.map(\.times) == [nil, 2] && s.run?.place == "Lucky Fold")
        if name == "ordered" { #expect(s.run!.isWanted && s.run!.order == .waiting && s.loose != nil && s.purse != nil) }
        if name == "declined" { #expect(s.owed?.reason == .tooFar && !s.canGoBack && s.teased != nil) }
    }
    /// The version with the goals, used in Spanish. It wrote down habits in whatever language they were picked in.
    @Test(arguments: ["arrived", "asked", "declined"]) func whatTheGoalsVersionSavedStillOpens(_ name: String) throws {
        var (s, lost) = try Self.opened("sweet-walk-app-\(name)")
        #expect(lost.filter { !$0.contains("insteadOf:") && !$0.hasPrefix(".swap.habit:") && !$0.hasPrefix(".degrees") } == [], "only °F or °C is iOS's to know now")
        #expect(s.getsHelp == nil, "nobody asked them yet"); #expect(s.welcomed && s.tongue == .spanish)
        #expect(s.goals == [.scrollLess, .orderLess, .withAFriend] && s.picked.kinds.isEmpty)
        #expect(s.crate.prefix(2).map(\.with) == ["Maya", nil] && s.crate.prefix(2).map(\.shout) == [.sweet, .soggy] && s.crate.prefix(2).map(\.insteadOf) == ["ordering in", "scrolling"] && s.habits.map(\.habit) == ["scrolling", "ordering in"], "the one it wrote down, and the one in the other goal")
        #expect(Tongue.$pretend.withValue(.spanish) { SweetWalkCore.say(kept: s.crate[0].insteadOf!) } == "pedir a domicilio", "and it's still said in Spanish")
        #expect(s.isFree(at(9, 0, day: 14), calendar: cal) && s.streak(now: at(9, 0, day: 14), calendar: cal).count == 2)
        #expect(s.rules.parts == [.morning, .afternoon] && s.rules.comfort.coldest == 32 && s.rules.comfort.rainIsFine && s.rules.ordersAhead == nil && s.rules.most == 0 && s.rules.pay == .foot)
        switch name {
        case "arrived": guard case .paid = s.phase else { Issue.record("not there"); return }; #expect(s.crate[2].shout == .neededThat && s.crate[2].worthIt == nil)
        case "asked": #expect(s.current != nil && s.others.count == 2 && s.ask == .minutes(25, .soon))
        default: #expect(s.canGoBack && s.owed?.reason == .badTime); s.back(now: at(9, 2, day: 15)); #expect(s.current != nil && s.others.count == 2 && s.owed == nil)
        }
    }

    /// The version where a model made up the kinds of place for something typed. "Bird watching" was on its signs as "a shaded area and a glance".
    /// It's opened again the new way: their own words, places a map knows, and nothing learned is lost.
    @Test(arguments: ["offer", "declined"]) func whatWasTypedBeforeThereWasAListOpensAgain(_ name: String) throws {
        let (old, lost) = try Self.opened("typed-\(name)"); #expect(lost == [])
        let made = ["a shaded area and a glance", "riverbank or path", "hillside or perch"], birds = old.joys[0], pottery = old.joys[2]
        #expect(old.joys.map(\.words) == ["Bird watching", "Climbing", "Pottery"] && birds.kinds.map(\.words) == made && old.crate.map(\.words) == [made[0]])
        var s = old; #expect(s.reopen() == [], "the table knows both, so no model has to be asked")
        #expect(s.joys[0].kinds == [.init("at a park", "park"), .init("on a trail", "trail")] && s.joys[1] == old.joys[1] && s.joys[2].kinds == [.init("at a pottery studio", "pottery"), .init("at an art gallery", "art gallery")])
        func kinds(_ s: Stall, _ joy: Joy) -> [Want] { s.wants.filter { $0.joy == joy.id } }
        #expect(kinds(s, birds).map(\.words) == ["bird watching", "bird watching"] && kinds(s, birds).map(\.search) == ["park", "trail"] && kinds(s, pottery).map(\.words) == ["pottery", "pottery"])
        #expect(kinds(s, birds).map(\.id) == kinds(old, birds).prefix(2).map(\.id) && kinds(s, old.joys[1]) == kinds(old, old.joys[1]), "the same wants, so what was learned about them stays")
        #expect(s.taste.belief("want/\(kinds(s, birds)[0].id)") == old.taste.belief("want/\(kinds(s, birds)[0].id)") && s.taste.belief("want/\(kinds(s, birds)[0].id)") != Taste().belief("want/\(UUID())"))
        #expect(s.wants.filter { $0.joy == nil } == old.wants.filter { $0.joy == nil } && s.crate.map(\.words) == ["bird watching"] && s.crate.map(\.place) == ["Heron Pond"])
        if name == "offer" { #expect(s.current?.want.words == "bird watching" && s.current?.spot == old.current?.spot && s.others.map(\.want.words) == ["bird watching", "dumplings"]) } else {
            let next = try #require(s.next); #expect(old.next?.words == "a pottery shop" && next.words == "pottery" && s.wants.contains(next), "what was promised for tomorrow still is")
            s.back(now: old.crate[0].when + 86400); #expect(s.current?.want.words == "bird watching")
        }
        let text = String(decoding: try JSONEncoder().encode(s), as: UTF8.self); for words in made + ["forest or glade", "a pottery shop"] { #expect(!text.contains(words), "\(words) is still in the file") }
        let once = s; #expect(s.reopen() == [] && s == once, "the second time there's nothing left to do")
        // In another language the places go by other names, and nothing else changes.
        Tongue.$pretend.withValue(.spanish) { _ = s.reopen() }
        #expect(s.joys[0].kinds == [.init("en un parque", "park"), .init("en un sendero", "trail")] && s.wants == once.wants && s.crate == once.crate)
    }
    /// The version where something they named had no time, and "Go now" was a card of its own.
    @Test(arguments: ["offer", "another", "now"]) func whatWasWishedForBeforeItHadATimeStillOpens(_ name: String) async throws {
        var (s, lost) = try Self.opened("wish-\(name)"); let words = Words(calendar: cal, locale: Locale(identifier: "en_US")), up = [try #require(s.current)] + s.others
        #expect(lost == [] && s.wants.map(\.words) == ["dumplings", "bread", "a park"] && s.crate.map(\.words).count == 1 && s.rules.pay == .either)
        #expect(s.ask == (name == "now" ? .minutes(25, .now) : .want(s.wants[0])) && s.ask?.when == (name == "now" ? .now : nil))
        #expect(words.title(of: s) == (name == "now" ? "Up to 25 minutes, right now" : "Dumplings"))
        // The board from before still has its way back, and the next thing they say has a time.
        if name == "another" { s.back(now: at(9, 2, day: 13)); #expect(s.current != nil && s.ask == .want(s.wants[0])) } else { #expect(s.current?.id == up[0].id) }
        s.look(for: .want(s.wants[0], .tonight), now: at(16, day: 13), calendar: cal); #expect(s.ask == .want(s.wants[0], .tonight) && s.phase == .looking)
    }

    /// What nobody prepared waits for the phone's own model, and until it has answered it's there by its own words.
    @Test func whatNobodyPreparedIsAskedAgain() throws {
        var s = Stall(now: at(9), secret: secret); let id = UUID()
        let old = #"{"id":"\#(id)","words":"Falconry","kinds":[{"words":"a hide with a view","search":"bird hide"},{"words":"an open field","search":"field"}]}"#
        let joy = try JSONDecoder().decode(Joy.self, from: Data(old.utf8)); var tree = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as? [String: Any])
        tree["joys"] = [try JSONSerialization.jsonObject(with: JSONEncoder().encode(joy))]
        tree["wants"] = try joy.kinds.map { try JSONSerialization.jsonObject(with: JSONEncoder().encode(Want($0.words, .place, joy: id, search: $0.search)!)) }
        s = try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: tree)); #expect(s.wants.map(\.words) == ["a hide with a view", "an open field"])
        #expect(s.reopen().map(\.words) == ["Falconry"] && s.wants.map(\.words) == ["falconry"] && s.wants[0].search == nil && s.joys[0].kinds.isEmpty)
        // The versions before put the words themselves on the map when no model answered. Now it's where most people like to go, it keeps its place on the list, and somebody reads it the first chance they get.
        var by = s.joys[0]; by.kinds = Joy.byItself("Falconry"); s.enjoy(by, by.kinds); let was = s.wants.map(\.id)
        #expect(s.wants.map(\.search) == ["falconry"] && s.reopen().isEmpty && s.wants.map(\.search) == ["park"] && s.wants.map(\.id) == was && s.wants[0].means?.then == ["cafe", "bookstore"])
        #expect(s.unread().map(\.wish.words) == ["falconry"]); s.read(s.unread()[0], as: Meaning(places: [.trail, .park], food: [])); #expect(s.wants.map(\.search) == ["trail"] && s.wants.map(\.id) == was && s.unread().isEmpty)
        by = s.joys[0]
        by.kinds = [Venue.park.kind]; s.enjoy(by, by.kinds); #expect(s.reopen().isEmpty && s.wants.map(\.search) == ["park"])
        // Somebody who took every place off it gets none back.
        s.enjoy(by, []); #expect(s.reopen().isEmpty && s.wants.isEmpty)
    }

    /// Stalls with something in every field between them, because a sign that's up settles what the last no was owed, and there's no way back from a finished walk.
    static func full() -> [Stall] {
        var out = walked(), no = offered(), r = SplitMix(1)
        no.avoid("Corner Market@40.71,-74.0", true); no.isClosed("Slow Pour@40.71,-74.0", now: at(9)); no.hear(["The Kettle@40.71,-74.0": card(["still": ["is": "gone", "by": "site"]])], now: at(9)); no.rest(on: at(9, 0, day: 14), calendar: cal); no.no(.tooFar, now: at(9), calendar: cal); no.look(now: at(9), calendar: cal); no.searched([dumplings.id: false])
        out.getsHelp = false; out.trade([Swap("TV"), Swap("ordering in")], calendar: cal); _ = NoteTests.fill(&out)
        // A joy and a thing to eat that nobody here knew a place for, and what they were taken to mean.
        out.getHelp(false); let odd = Joy("Something weird", Joy.rules(for: "Something weird"))!; out.enjoy(odd, [odd.kinds[0]]); out.add(want("something cozy")); out.whileAsking { $0.add(want("pho")) }; out.aim(for: out.goals + [.outFiveDays], numbers: [.outFiveDays: 4], calendar: cal)
        for one in out.unread() { out.read(one, as: Meaning(places: [.arcade, .bookshop], food: ["ramen", "hot pot"])) }
        // Two things in one sentence, of which one comes later.
        out.add(Want.typed("a park and then an ice cream", .place)!)
        // Signed in with Apple, and the friends' page is still waiting for the name. The word about signing in has come up before that.
        out.canSignIn = true; out.guestRules = true; out.passSignIn()
        out.loose = UUID(); out.purse = Purse(asked: at(9), spent: [.init(trip: UUID(), cents: 950, at: at(9))]); out.account = Account(purse: out.purse!.number, since: at(8), looked: at(9)); out.cameThrough(.google); out.firstName = "Sam"; out.call(me: "Sam"); out.remind(Reminds(before: true, there: false)); _ = out.greet(mayLook: false, now: at(9), calendar: cal); out.welcome(); out.speak(.spanish); out.keep(around: Whereabouts("Elm Street", town: "Riverside", home)); out.stayIn(on: at(9, 0, day: 14), calendar: cal)
        var rose = SavedPlace("Rose Garden", latitude: 40.72, longitude: -74.01, added: at(9))!; rose.site = "https://rosegarden.example"; rose.address = "12 Elm Street"; out.save(rose)
        out.sharesAnswers = true; out.go(withFriend: true); out.tellsMe = false; out.passedCalendar = true; out.passHelp(); out.passReminders(now: at(9)); out.showItsBack(); out.showTheWayBack(); out.open(in: .google); out.cameUp(.health, byItself: true); out.show(.steps, true); out.putInHealth(true, now: at(9)); out.isInHealth(out.crate[0].id); out.looked(from: home, now: at(9)); out.print(ReceiptLine(at: at(9), to: "Apple Maps", sent: "dumplings"))
        out.rules.pay = .either; out.rules.longestWalk = 31; out.rules.afterDark = true; out.rules.earliestHour = 7; out.rules.latestHour = 21; out.rules.week = 2500; out.rules.parts = [.morning]; out.rules.comfort.rainIsFine = true
        // Their helper may order by itself, and our server hasn't heard yet that the one before is off.
        out.advance = advance(for: out.purse!.number)
        out.enjoy(Joy("Climbing", Joy.ready[0].kinds)!, [Joy.ready[0].kinds[0]]); _ = out.tease(now: at(9), calendar: cal, using: &r); _ = out.answer(now: at(9, 0, day: 28), calendar: cal)
        // Asked for something with others beside it, then a no, with the way back.
        let some = (0..<8).map { Outing(want: want("thing \($0)"), spot: spot("Place \($0)", 10 + $0), leave: at(13, 30), hour: clear().hours[13]) }
        var asked = walked(); asked.look(for: .minutes(25, .soon), now: at(13), calendar: cal); asked.found(.success(some), now: at(13), calendar: cal, using: &r)
        // Two steps for something better, and then a no.
        var declined = asked; for reason in [Taste.Reason.tooFar, .notInTheMood] { declined.better(reason, now: at(13), calendar: cal); declined.found(.success(some), now: at(13), calendar: cal, using: &r) }
        declined.no(.tooFar, now: at(13), calendar: cal)
        // A plan that Back brought back, without its order.
        var better = asked; better.better(.tooFar, now: at(13), calendar: cal)
        // Something they did on the place's own page, and something they said no to.
        var arranged = AheadTests.plan(links: [AheadTests.order, AheadTests.resy]); for (link, did) in [(AheadTests.order, true), (AheadTests.resy, false)] { let page = Page(link, for: arranged.current!.spot)!; arranged.opens(page); arranged.tells(page.to, did) }
        // Somebody on the third of the first screens.
        var halfway = Stall(now: at(9), secret: secret); halfway.meet(); halfway.reach(3)
        // A plan that's to be replaced, while they look for another.
        var swapping = PlansTests.two().0; swapping.replacesPlan()
        // Nobody ever saves a day of practice. It would come back as one all the same.
        // They've asked to have walks planned for them, and pay for that.
        out.sells = true; out.hears(.plus(Plus(.on, until: at(9, 0, day: 15), isTrial: true, heard: at(9), price: Cost("$4.99", each: Term(1, .month))))); out.passPlus(); out.sawOne = true
        out.setRhythm(Rhythm(times: 2, never: [1], notAt: [.evening]), now: at(9), calendar: cal); out.lineUp!.days = [.init(day: "2026-05-14", walk: UUID(), off: outing(), others: [outing("bread")])]
        return [out, no, asked, declined, OrderTests.back(), better, arranged, halfway, try! PracticeTests.agreed(), swapping] + weathered() + withFriends() + several() + inAHurry()
    }
    static func advance(for purse: UUID) -> Advance {
        func one(_ each: Int) -> Advance.One { let id = UUID(); return .init(permit: Permit(id: id, each: each, until: at(9) + Permit.lasts), off: try! .off(id, with: FakePens.Pen(number: purse), now: at(9))) }
        return Advance(purse: purse, on: one(1500), asked: one(2000), owed: [one(500)])
    }
    /// A walk one friend can't come to and another one was asked along to, and then one that a friend has asked them to.
    static func withFriends() -> [Stall] {
        var s = offered(), r = SplitMix(1); let maya = Friend(id: "a1", name: "Maya", picture: 2), jo = Friend(id: "c3", name: "Jo", picture: 4); s.look(for: .want(dumplings), now: at(9), calendar: cal); s.found(.success([outing(leave: at(12, 30))]), now: at(9), calendar: cal, using: &r)
        s.yes(now: at(9), calendar: cal); s.ask(maya, now: at(9), calendar: cal); var all = Friends(); all.people = [maya, jo]; for case .askAlong(let id, let along) in s.toTell(all, now: at(9)) { all.asks = [Invite(friend: id, along: along, isIn: false)] }; s.hear(all, now: at(9), calendar: cal); s.ask(jo, now: at(9), calendar: cal)
        var theirs = offered(); theirs.join(Invite(friend: jo.id, along: lunch()), of: jo, at: spot("Lucky Fold", 14), now: at(9), calendar: cal)
        // Two of them are ticked for the one that's up, and one isn't a friend any more.
        var up = offered(); up.go(withFriend: true); up.tick(maya, true); up.tick(jo, true); up.putUp(outing(leave: at(12, 30)), now: at(9)); all.people = [maya]; up.hear(all, now: at(9), calendar: cal); return [s, theirs, up]
    }
    /// Lunch, dinner with the weather in its way, and something in between. Two that were ordered are off before the helper heard about either, one of them is still in their calendar, and one didn't happen.
    static func several() -> [Stall] {
        let words = Words(calendar: cal); var (s, lunch, dinner) = PlansTests.two(), r = SplitMix(1); let third = PlansTests.order(&s, at(15)), fourth = PlansTests.order(&s, at(20))
        for id in [lunch, dinner, third] { s.on(id) { $0.noted = Noted(Jot(plan: id, spot: $0.plan!.spot.key, entry: words.entry($0.plan!, $0.run)), .ours("\(id)")) } }
        s.on(dinner) { $0.check(clear(hours: 48) { $0.rainPct = $0.start > at(16) ? 95 : 0 }, asked: at(9), busy: [], at: home, now: at(9), calendar: cal, using: &r) }
        s.drop(third, now: at(9)); s.drop(fourth, now: at(9)); s.wake(now: at(14), calendar: cal); PlansTests.suggest(&s, at(15), "bread", at: "Two Scoops", site: nil, now: at(14)); return [s]
    }
    /// Somewhere without a forecast, and then a plan under a warning, by somebody who has looked out of the window and gone anyway before.
    static func weathered() -> [Stall] {
        var s = offered(), r = SplitMix(1); s.look(for: .want(dumplings), now: at(9), calendar: cal)
        _ = s.pick(.unknown(isCovered: false), now: at(9), calendar: cal, using: &r); let uncovered = s
        s.looksFine(now: at(9)); s.putUp(outing(leave: at(12, 30)), now: at(9)); s.yes(now: at(9), calendar: cal)
        func turn(_ rain: Double) { s.check(clear(hours: 156, change: { $0.rainPct = $0.start < at(20) ? rain : 0 }, alerts: [.init(event: "Wind Advisory", severity: "Moderate", from: at(8), until: at(20), headline: "WINDY")]), asked: at(9), busy: [], at: Dot(40.7, -74), now: at(9), calendar: cal, using: &r) }
        turn(0); s.goAnyway(now: at(9), calendar: cal); turn(90); s.putIn(Words(calendar: cal).entry(s.plan!, nil))
        return [uncovered, s]
    }
    /// Two walks for the same thing that can be left for right now, and somebody who said "Let's go" when the day had filled up.
    static func inAHurry() -> [Stall] {
        var s = offered(), r = SplitMix(1); s.look(for: .minutes(25, .now), now: at(9), calendar: cal)
        s.found(.success([14, 18].map { var o = outing(minutes: $0, leave: at(9)); o.spot.name += " \($0)"; o.isNow = true; return o }), now: at(9), calendar: cal, using: &r); let up = s
        s.goNow(nil, busy: [DateInterval(start: at(9), end: at(12))], now: at(9, 5), calendar: cal)
        // And somebody who tapped a gap in their day, said that after dark and after their last hour is fine, and then asked for another time.
        var late = offered(); late.look(for: .want(dumplings, .now), in: at(21)...at(21, 30), now: at(21), calendar: cal); var next = outing(leave: at(11, 0, day: 13)); next.miss = .dark(.late(at(20), .next("dumplings", .dark(nil))))
        late.putUp(next, now: at(21)); late.lift(next.lift!, now: at(21), calendar: cal); let lifted = late
        var dark = outing(leave: at(21)); dark.isNow = true; late.putUp(dark, now: at(21)); late.better(.badTime, now: at(21), calendar: cal)
        // And one with nothing to put up, because of the same two.
        var shut = offered(); shut.look(for: .want(dumplings, .now), now: at(21), calendar: cal); _ = shut.pick(.time(.dark(.late(at(20), .now(.dark(nil))))), now: at(21), calendar: cal, using: &r)
        // The next walks side by side, for which nobody has said a time.
        var ahead = offered(); ahead.no(nil, now: at(9), calendar: cal); ahead.seeAll(Next(outing: outing(leave: at(12, 0, day: 14)), others: []), now: at(9))
        return [up, s, lifted, shut, ahead, late]
    }
    static func walked() -> Stall {
        var s = Stall(now: at(9), secret: secret), r = SplitMix(3), o = Outing(want: Want("soup", .food, joy: UUID(), search: "soup")!, company: "Maya", spot: Spot(name: "Lucky Fold", latitude: 40.71, longitude: -74, minutes: 12, way: .bike, site: "https://luckyfold.example", address: "12 Example Street, Oldtown"), leave: at(12, 30), hour: clear().hours[12]); o.outlook = .init(asked: at(9), mayOrder: true); o.spot.square = Sellers.word(1); s.rules.week = 1500
        let bird = Tip(.alive, "great blue heron", "A great blue heron was here on Sunday.", from: .sightings, asOf: at(8), until: at(20), quote: "a quote")
        o.trail = Trail([Dot(40.7, -74), Dot(40.71, -74)]); o.tips = [bird]; o.isCoached = true
        s.answerJoys(now: at(9)); s.getHelp(true); s.getCoached(true, now: at(9), calendar: cal); s.add(o.want); s.aim(for: [.orderLess, .withAFriend, .outFiveDays], numbers: [.outFiveDays: 1], calendar: cal); s.look(now: at(9), calendar: cal)
        s.found(.success([o]), now: at(9), calendar: cal, using: &r); s.yes(now: at(9), calendar: cal)
        s.sendRunner(); s.hear(RunnerNews(trip: o.id, state: .back, errands: [Errand(at: at(9), did: "Read luckyfold.example", ok: true)], order: .init(state: .none, items: ["soup"], cents: 900)), to: .news(o.id), now: at(9), calendar: cal)
        s.haveItReady(); s.hear(RunnerNews(trip: o.id, state: .back, order: .init(state: .waiting, items: ["soup"], cents: 900)), to: .news(o.id), now: at(9), calendar: cal)
        s.setOff(now: at(12, 30)); s.arrive(now: at(12, 42), calendar: cal); s.saw(bird, true); s.found(own: "a dog in a hat", true, now: at(12, 42)); s.say(.sweet, now: at(12, 43), calendar: cal); s.tookItsPlace(true, now: at(12, 44)); s.never("karaoke", true); _ = s.lightsTheWeek(now: at(13), calendar: cal)
        s.coachBell = CoachBell(at: Data(repeating: 1, count: 16), word: Data(repeating: 2, count: 32), phone: PhoneName(Data(repeating: 3, count: 32), isTest: true), half: 34, on: at(9), again: at(9, day: 13), missed: at(9), mayHang: true, isOver: true)
        return s
    }
    /// What's remembered about friends: one of them, somebody who is one no more, somebody blocked, a link that's out, and one of somebody else's with a yes to it.
    static func friendly() -> Kept {
        func some(_ n: UInt8, _ count: Int = 32) -> Data { Data(repeating: n, count: count) }
        func id(_ n: UInt8) -> String { some(n, 8).base64url }
        let walk = "2026-05-12 \(Lure.allCases[0])", sam = some(1, 16).base64url, hers = Kept.Invitation(id: id(5), link: some(6), from: Hello(name: "Priya", picture: 2, key: some(7)))
        var book = Book(); book.me = Book.Name(name: "Sam", picture: 1, turn: 2); book.walks = [walk]; book.links = [id(3): Book.Link(day: "2026-05-11", secret: some(3), turn: 2)]
        book.friends = [id(2): Book.Tie(maker: true, name: "Maya", picture: 3, print: some(2, 16).base64url, secret: some(2), since: "2026-05-10")]; book.gone = [id(4): "2026-05-09"]; book.blocked = [some(4, 16).base64url: Book.Name(name: "Jo", picture: 0, turn: 1)]
        let lunch = lunch(), phone = PhoneName(some(6), isTest: true), says = [Along.Answer(true, to: lunch)]
        return Kept(keys: [sam], book: book, seen: [id(2): 4], wrote: [id(2): 20_585], theirs: [id(2): Shown(name: "Maya", picture: 3, walks: [walk], sweet: [walk], asked: "2026-05-12", along: [lunch], answers: says)], yours: [id(2): Shown(name: "Sam", picture: 1, walks: [walk], sweet: [walk], asked: "2026-05-12", along: [lunch], answers: says)],
                    silent: [id(2)], unsure: [id(2): sam], invitations: [hers], yeses: [id(5): .init(to: hers, key: some(8), letter: some(9, 40))], phone: phone, hung: [.init(bell: some(7, 16).base64url, phone: phone, day: 20_585)], rings: [.init(tie: id(2), news: .asks, along: lunch, hasRung: true, tries: 1)])
    }

    /// All that one version of the app can have on a phone, written by its own code.
    struct Left: Codable { var stalls: [Stall]; var friends: Kept? }
    private static let fixtures = repo.appending(path: "ios/SweetWalkKit/Tests/Fixtures")
    /// Everybody who tests had one of these builds on their phone and updates from it. `release.test.mjs` asks for a file from each that went out by hand.
    @Test(arguments: try! FileManager.default.contentsOfDirectory(atPath: fixtures.path).filter { $0.contains(/^stall-\d+\.json$/) }.sorted()) func whatABuildThatWentOutSavedStillOpens(_ file: String) throws {
        struct Old: Decodable { var stalls: [Tree]; var friends: Tree? }
        let data = try Data(contentsOf: Self.fixtures.appending(path: file)), old = try JSONDecoder().decode(Old.self, from: data), now = try JSONDecoder().decode(Left.self, from: data)
        #expect(old.stalls.count > 10 && now.stalls.count == old.stalls.count)
        for (was, s) in zip(old.stalls, now.stalls) {
            #expect(was.inMinutes.lost(in: try Self.tree(s)) == []); #expect(try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)) == s, "and once more")
            // They open it again two days later, and everything they've done is still there. Only what they'd just looked for once is gone.
            var next = s; next.wake(now: at(9, day: 14), calendar: cal); #expect(next.crate.count >= s.crate.count && next.wants == s.wants.filter(s.listed.contains) && next.joys == s.joys && (next.rules.most == s.rules.most || s.rules.ordersAhead == nil && next.rules.most == Rules.formerWeek))
            // Ordering ahead wasn't theirs to turn on in those builds. Whoever had picked an amount or ordered something stays on, with the same amount, and the others are asked.
            guard case .some(let rules) = was["rules"], rules["ordersAhead"] == nil else { continue }
            #expect((s.rules.ordersAhead == true) == (rules["spend"] != nil)); #expect(next.rules.ordersAhead == (rules["spend"] != nil || s.run?.yes != nil || s.former?.yes != nil ? true : nil)); #expect(next.rules.week == (next.rules.ordersAhead == true ? rules["spend"] == nil ? Rules.formerWeek : s.rules.most : 0))
        }
        if let friends = old.friends { #expect(friends.lost(in: try Self.tree(#require(now.friends))) == []) }
        // Their goals have the numbers they had, although every one of them can be set now. The word about the next walk is as on or off as it was, and so are the reminders. Where a build couldn't ask yet which ones they want, nobody has said. The first opening after the update isn't one of a new day.
        let raw = try #require((JSONSerialization.jsonObject(with: data) as? [String: Any])?["stalls"] as? [[String: Any]])
        for (was, s) in zip(raw, now.stalls) {
            let before: [Goal: Int] = [.outFiveDays: was["outDays"] as? Int ?? 5, .scrollLess: 2, .orderLess: 2, .withAFriend: 1, .somewhereNew: 1]; #expect(s.goals.allSatisfy { s.target(for: $0) == before[$0] }, "\(s.goals)")
            for said in [nil, true, false] { var one = was; one["saysNothing"] = said; let then = try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: one)); #expect(then.tellsMe == (said == false)); #expect(was["reminds"] is [String: Any] ? then.reminds != nil && then.reminds == s.reminds : then.reminds == nil && then.remindsBefore && then.remindsThere) }
            var next = s; next.wake(now: at(9, day: 14), calendar: cal); let phase = next.phase, greets = next.greet(mayLook: true, now: at(9, day: 14), calendar: cal); #expect(!greets && next.phase == phase)
        }
        #expect(now.stalls.contains { !$0.goals.isEmpty })
    }
    /// For the versions after this one. `docs/releasing.md` says when.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["KEPT_OUT"] != nil)) func thisVersionWritesDownWhatItSaves() throws {
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        try e.encode(Left(stalls: Self.full(), friends: Self.friendly())).write(to: URL(filePath: #require(ProcessInfo.processInfo.environment["KEPT_OUT"])))
    }

    /// Adding something to what's saved means filling it in above, or this fails.
    @Test func everythingIsSavedAndComesBack() throws {
        func check<T: Codable & Equatable & Sendable>(_ full: [T], blank: T, _ what: String, but isFine: (String) -> Bool = { _ in false }) throws {
            let saved = try full.map(Self.tree), empty = try Self.tree(blank), back = try full.map { try JSONDecoder().decode(T.self, from: JSONEncoder().encode($0)) }
            for field in Mirror(reflecting: full[0]).children.map({ String($0.label!.trimmingPrefix("_")) }) where !isFine(field) {
                #expect(saved.contains { $0[field] != nil && $0[field] != empty[field] }, "\(what).\(field) isn't saved, or is still blank here")
            }
            let same = back == full
            #expect(same, "\(what) came back different")
        }
        let all = Self.full(); var slice = all[0].crate[0]; slice.untaught = .init(features: ["want/dumplings"], isYes: true); slice.bought = .init(items: ["dumplings", "dumplings"], cents: 1900); let before = try #require(all[3].before)
        try check(all, blank: Stall(now: at(8), secret: 1), "Stall")
        // One that waits has the same as one that's up, so what was filled in for those does for it.
        let waits = all.flatMap(\.upcoming); #expect(!waits.isEmpty); var one = waits[0]; let up = all[4]; one.others = [outing()]; one.ask = .minutes(25, .soon); one.former = up.run ?? waits.lazy.compactMap(\.run).first
        try check(waits + [one], blank: Upcoming(phase: .empty, storm: nil, others: nil, ask: nil, run: nil, former: nil, noted: nil, settled: at(0)), "Upcoming")
        var gone = try #require(all.flatMap(\.missed).first); gone.with = "Maya"; var none = outing(); none.want.words = ""; none.spot.name = ""; none.spot.minutes = 0; none.leave = at(0); try check([gone], blank: Missed(none), "Missed")
        var off = before; off.calledOff = outing(); try check([before, try #require(all.last?.before), off], blank: Stall.Before(phase: .empty, others: nil, taste: Taste(), owed: nil, teased: nil), "Before") { ["owed", "teased"].contains($0) }
        // What "Another time" leaves out is worked out again from what was up.
        try check([all[0].rules], blank: Rules(), "Rules") { ["spared", "anyHour", "overCalendar"].contains($0) }
        try check([slice], blank: Stall.Slice(id: UUID(), words: "", place: "", minutes: 0, when: at(0)), "Slice")
        try check([slice.spot!], blank: Spot(name: "", latitude: 0, longitude: 0, minutes: 0), "Spot")
        try check(all[0].joys, blank: Joy("x", [])!, "Joy")
        try check(all[0].wishes, blank: SavedPlace("x", latitude: 0, longitude: 0, added: at(0), id: UUID())!, "SavedPlace")
        var run = try #require(all[0].run); run.isUnsigned = true; run.read = [.silent]; run.isDone = true; run.told = 1500; run.news?.order.number = "D42"; run.news?.order.ready = at(12, 44); run.news?.order.pay = true; run.news?.order.week = 5750
        run.isAtSquare = true; run.pay = PayFile.pay[2]; run.isPayOld = true; run.isLetGo = true; run.isTest = true; run.payRead = .late; run.isPractice = true; run.sale = Sale(square: Sellers.word(1), dish: "Pork dumplings", carts: true); run.hasSeenPage = true; run.hasIt = false; run.isNotThere = true; run.alone = 1500; run.isAnnounced = true
        run.seat = run.yes; run.isSeatUnsigned = true; run.isOut = true; run.heardLeave = at(12, 30); run.despite = [.limit(.rain, isTheirs: false)]; run.isLapsed = true; run.news?.links = [AheadTests.resy]; run.news?.booking = .init(state: .booked, what: "Folding night", times: [at(18)], starts: at(18), party: 2, number: "T7"); var nowhere = outing(); nowhere.spot.name = ""
        try check([run], blank: Run(nowhere, most: 0), "Run"); try check([run.news!.order], blank: .init(state: .none), "Order"); try check([run.news!.booking!], blank: .init(state: .none), "Booking"); try check([run.news!], blank: .init(trip: UUID(), state: .out), "News") { ["errands", "tips"].contains($0) }; try check([Purse(asked: at(9), pen: Data([1]), spent: [.init(trip: UUID(), cents: 950, at: at(9))])], blank: Purse(asked: at(8)), "Purse")
        var over = try #require(all[0].account); over.over = .apple; over.isUntold = true; try check([over], blank: Account(purse: UUID(), since: at(0), looked: at(0)), "Account")
        try check(all[0].wants, blank: want("x", .place), "Want")
        var noted = try #require(all.compactMap(\.noted).last), blank = noted; noted.entry.hasMore = true; blank.plan = UUID(); blank.spot = ""; blank.entry = Entry(title: "", place: "", at: Dot(0, 0), from: at(0), to: at(0), note: ""); blank.whose = .out
        try check([noted], blank: blank, "Noted"); try check([noted.entry], blank: blank.entry, "Entry")
        var offer = offered(); offer.learn([slice.spotted[0]], about: offer.current!.id); var o = offer.current!; o.company = "Maya"; o.isCoached = true; o.gives = .other(than: "a view", within: 120); o.called = "live music"; o.isUntaught = true; o.trail = slice.trail; o.why = [.far, .new]; o.dark = true; o.isBeforeSunrise = true; o.isNow = true
        o.miss = .warned([.warning(SeeingTests.flood)], at(9), .near("dumplings", within: 25)); o.outlook = .init(asked: at(9), news: .init(event: "Special Weather Statement", severity: "Minor", from: at(8), until: nil, headline: "SLICK"), despite: [.limit(.rain, isTheirs: false)], mayOrder: true); o.told = [.init(page: Page(AheadTests.order, for: spot(site: AheadTests.site))!, said: true)]
        let says = open("11-21:30").merging(on(["name": "Jo & the Slow Dogs", "starts": "2026-05-12T20:00", "ends": "2026-05-12T22:00", "cents": 1500, "url": "https://thekettle.example/jo"]).merging(["today": [["2026-05-12T11:00", "2026-05-12T21:30"]], "takes": true, "carts": true, "menu": ["by": "square", "whole": true, "all": [["name": "Pork dumplings", "in": "Small plates", "cents": 950]]], "ways": [["to": "order", "url": "https://luckyfold.example/order"]], "still": ["is": "there", "by": "site"]]) { $1 }) { $1 }
        o.rather = "Fried rice"; o.over = [DateInterval(start: at(13), duration: 3600)]; o.isRough = true; o.isPlanned = true; o.isListed = true; o.waits = .busy(at(12)); o.isUnpicked = true; o.isByPhone = true; o.isCoached = true; o.dropped = [Dropped("a museum", .far(40))]; o.from = Whereabouts("Elm Street", town: "Riverside", home); o.card = card(says); o.showing = Showing(name: "Jo & the Slow Dogs", starts: at(20), ends: at(22), isAllDay: true, cents: 1500, by: .tickets)
        o.stood = Stood(shop: "luckyfold.example", items: ["dumplings"], cents: 950, asks: true); try check([o.stood!], blank: Stood(shop: "", items: [], cents: 0), "Stood"); try check([Self.advance(for: UUID())], blank: Advance(purse: UUID()), "Advance")
        o.card?.call = AskThemTests.text; o.card?.pages = .init(menu: "https://luckyfold.example/menu", shows: "https://luckyfold.example/calendar"); try check([try #require(o.card)], blank: PlaceCard(day: PlaceCard.Day("2026-05-11")!), "PlaceCard")
        try check([o], blank: Outing(want: want("x"), spot: spot("", 1), leave: at(0), hour: clear().hours[0]), "Outing")
        let asked = Unasked(area: .init(latitude: 40.71, longitude: -74.01, on: at(9)), found: .init(next: .init(outing: o, others: [o]), at: at(9), isDry: true), rings: [at(12)], heard: at(10), rests: ["2026-05-14"], looked: at(7), wasCut: true)
        let lined = LineUp(days: [.init(day: "2026-05-14", walk: UUID(), off: o, others: [o])], changes: [Change(id: UUID(), words: "dumplings", place: "Lucky Fold", when: at(12), why: .sky(.limit(.rain, isTheirs: false)), now: UUID())], looked: at(9))
        try check([lined], blank: LineUp(), "LineUp"); try check([lined.days[0]], blank: .init(day: "", walk: UUID()), "LineUp.Day"); try check([lined.changes[0]], blank: Change(id: UUID(), words: "", place: "", when: at(0), why: .shut), "Change"); try check([Rhythm(times: 2, never: [1], notAt: [.evening])], blank: Rhythm(times: nil), "Rhythm")
        var plus = Plus(.grace, until: at(9), renews: false, isTrial: true, isShared: true, heard: at(9), price: Cost("$4.99", each: Term(1, .month))); plus.seen = at(10); try check([plus], blank: Plus(.on, until: at(8), heard: at(8)), "Plus")
        try check([asked], blank: Unasked(), "Unasked"); try check([asked.found!], blank: .init(next: nil, at: at(8)), "Found")
        try check([Self.friendly()], blank: Kept(), "Kept"); try check([Self.friendly().book], blank: Book(), "Book") { $0 == "over" }   // the last word says nothing else
    }
    /// "Erase everything it learned" leaves what somebody chose, and the board that's up. Anything new that's saved has to be on this list, or go.
    @Test func erasingLeavesOnlyWhatTheyChose() throws {
        let stays: Set = ["wants", "nevers", "litOn", "passing", "rules", "withFriend", "outDays", "aimsAt", "swap", "moreSwaps", "picked", "joys", "askedJoys", "isWelcomed", "reached", "tongue", "sharesAnswers", "sharesWishes", "refusesHelp", "saysNothing", "passedCalendar", "passedHelp", "passedReminders", "mapsApp", "showedItsBack", "showedTheWayBack", "answered", "quiet", "phase", "ask", "alternatives", "settled", "storm", "isUncovered", "noted", "isPractice", "waiting", "takeOut", "replacing", "intoHealth", "showing", "canSignIn", "guestRules", "passedSignIn", "sells", "passedPlus", "myName", "reminds", "openedOn", "coachPill"]
        let empty = try Self.tree(Stall(now: at(8), secret: 1))
        for full in Self.full() {
            var s = full; s.forgetEverything(); let left = try Self.tree(s)
            let fields = Mirror(reflecting: s).children.map { String($0.label!.trimmingPrefix("_")) }; #expect(fields.count > 30 && stays.isSubset(of: fields))
            // The habit they chose gives its own time of day a head start. That's all there may be left of what it believes.
            #expect(left["taste"]?["beliefs"] == empty["taste"]?["beliefs"])
            // Whoever is signed in stays so, and what they've spent this week still counts. That's the account, which way they came in, and the key it goes by.
            let isIn = full.signedIn != nil; #expect(isIn == (s.signedIn != nil) && (!isIn || s.purse == full.purse))
            // The coach stays on or off, and our server still has to hear that it's all forgotten. That's signed with the key, so the key stays for it.
            #expect(s.coaching == full.coaching.map { Coaching(isOn: $0.isOn, owesBye: true) })
            // Nothing orders by itself any more, and our server still has to hear that. The words for it are signed already.
            #expect(s.advance?.on == nil && s.advance?.asked == nil && s.advance?.owed.count == full.advance.map { $0.owed.count + 2 })
            // The bell it's woken by for the coach still has to come down at our server. That takes its address and its word, so they stay until it has.
            #expect(s.coachBell == full.coachBell.map { var bell = $0; bell.isOver = true; return bell })
            for field in fields where !stays.contains(field) && !["taste", "coaching", "advance", "coachBell"].contains(field) && !(isIn && ["account", "through"].contains(field)) && !((isIn || s.coaching != nil) && field == "purse") { #expect(left[field] == empty[field], "\(field) is still there") }
        }
    }
    /// The other direction: a file from a phone that has none of the new fields opens with them blank.
    @Test func aMissingFieldOpensBlank() throws {
        struct Old: Codable { var name = "x", latitude = 1.0, longitude = 2.0, minutes = 3 }
        let spot = try JSONDecoder().decode(Spot.self, from: JSONEncoder().encode(Old()))
        #expect(spot.way == .foot && spot.site == nil)
        let rules = try JSONDecoder().decode(Rules.self, from: Data(#"{"longestWalk":30,"afterDark":true,"earliestHour":8,"latestHour":20}"#.utf8))
        #expect(rules.pay == .foot && rules.longestWalk == 30 && rules.parts.count == 3 && rules.comfort == Comfort() && rules.ordersAhead == nil && rules.week == 0 && rules.most == 0)
    }
}
