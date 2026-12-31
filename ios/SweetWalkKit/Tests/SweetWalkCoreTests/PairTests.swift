import Foundation
import Testing
@testable import SweetWalkCore

/// What gets someone out and what that takes the place of: from the two questions at setup to the first sign, the same things in their own words everywhere, and what comes of it.
struct PairTests {
    private let climbing = Joy("Climbing", Joy.ready[0].kinds)!, words = Words(calendar: cal, locale: Locale(identifier: "en_US"))
    /// Somebody halfway through setup.
    private func meeting(_ wants: [Want] = [], _ joys: [Joy] = [], _ habits: [String] = []) -> Stall {
        var s = Stall(now: at(9), secret: secret); s.meet(); for w in wants { s.add(w) }; for j in joys { s.enjoy(j, j.kinds) }
        s.trade(habits.map { Swap($0) }, calendar: cal); return s
    }
    /// One walk to each of these, at each of these hours.
    private func walks(_ s: Stall, _ leaves: [Date] = [at(12), at(15), at(18, 30)], minutes: Int = 14) -> [Outing] {
        s.wants.enumerated().flatMap { i, w in leaves.map { Outing(want: w, spot: spot("Place \(i)", minutes + i), leave: $0, hour: clear().hours[12]) } }
    }

    @Test func aHabitIsPaintedWithWhatItGoesWith() {
        let park = want("a park", .place), friend = want("a friend", .person), order = Swap("ordering in"), tv = Swap("TV")
        #expect(order.partner(in: [park, dumplings, bread]) == dumplings && tv.partner(in: [dumplings, bread, friend, park]) == friend, "the first of the kind it goes with")
        #expect(order.partner(in: [park, friend]) == park && tv.partner(in: [dumplings, bread]) == dumplings, "whatever's there, when that's all")
        #expect(order.partner(in: []) == nil && Swap("biting my nails").partner(in: [dumplings, park]) == park)
        let s = meeting([park, dumplings], [climbing], ["TV", "ordering in"])
        #expect(s.pair()! == ("dumplings", "ordering in") && s.pair(with: "TV")! == ("a park", "TV") && meeting([park]).pair() == nil && meeting([], [], ["TV"]).pair() == nil)
        #expect(words.pair("dumplings", "ordering in") == ["DUMPLINGS", "INSTEAD OF", "ORDERING IN"])
        #expect(Tongue.$pretend.withValue(.spanish) { Words(calendar: cal, locale: Locale(identifier: "es_US")).pair("dumplings", "ordering in") } == ["DUMPLINGS", "EN VEZ DE", "PEDIR A DOMICILIO"])
    }

    @Test func theListSaysWhatTheySaid() {
        var s = meeting([dumplings], [climbing]); s.add(bread)
        #expect(s.wants.count == 5 && s.list.map(\.words) == ["dumplings", "Climbing", "bread"], "three kinds of climbing are one thing")
        s.enjoy(Joy("Pottery", [])!, []); #expect(s.list.map(\.words) == ["dumplings", "Climbing", "bread", "Pottery"], "even while its places are still being worked out")
        #expect(s.listed("climbing")?.isWhole == true && s.listed("Dumplings") == dumplings && s.listed("a climbing wall") == nil && s.listed("bagels") == nil)
    }
    /// The start board has room for three of them. With the oldest three on it, whatever somebody added in the settings never showed there (S18).
    @Test func whatTheyAddedLastComesFirst() {
        var s = meeting([dumplings, bread], [climbing]); #expect(s.newest.map(\.words) == ["Climbing", "bread", "dumplings"])
        s.add(want("the water", .place)); #expect(s.newest.map(\.words) == ["the water", "Climbing", "bread", "dumplings"])
        // Another place for something that's there already makes it the newest, and what's taken off and put back is new too.
        let fewer = Array(climbing.kinds.prefix(1)); s.enjoy(climbing, fewer); s.enjoy(climbing, climbing.kinds); #expect(s.newest.first?.words == "Climbing")
        s.remove(dumplings.id); s.add(dumplings); #expect(s.newest.first == dumplings)
        s.enjoy(Joy("Pottery", [])!, []); #expect(s.newest.first?.words == "Pottery", "even while its places are still being worked out")
        #expect(Set(s.newest) == Set(s.list) && s.newest.count == s.list.count, "nothing is lost, and nothing is there twice")
    }
    /// "With a friend", and the three on the start board were the newest of all, with nobody among them. Whoever they'd like to see is what they mean by that, however long they've been on the list.
    @Test func withAFriendWhoeverTheyWantToSeeComesFirst() {
        let s = meeting([want("Maya", .person), dumplings, bread, want("the water", .place)], [])
        #expect(s.ideas(withFriend: true).map(\.words) == ["Maya", "the water", "bread", "dumplings"]); #expect(s.ideas(withFriend: false).map(\.words) == ["the water", "bread", "dumplings"], "just them, and nobody's brought up")
    }
    /// Somebody typed "pho" once to see what's near, and it came up at the top of their list ever after.
    @Test func whatTheyTypeOnceIsOnlyThereWhileTheyAsk() throws {
        let pho = want("pho"); var s = meeting([dumplings], [climbing]), r = SplitMix(1); let theirs = s.list
        func ask(_ one: Want, _ s: inout Stall) { s.whileAsking { $0.add(one) }; s.look(for: .want(one), now: at(9), calendar: cal); s.found(.success([Outing(want: s.ask!.want!, spot: spot(), leave: at(12, 30), hour: clear().hours[12])]), now: at(9), calendar: cal, using: &r) }
        ask(pho, &s); #expect(s.wants.contains(pho) && s.list == theirs && s.newest.count == theirs.count && !s.listed.contains(pho) && s.current?.want == pho, "it's looked for like anything else, and their list doesn't show it")
        // A no to it, going back to the start, and asking for something else: any of them ends it, and what the no taught goes along.
        var no = s; no.no(nil, now: at(9), calendar: cal); for _ in 0..<40 { let next = no.tease(now: at(9), calendar: cal, using: &r); #expect(next?.want != pho) }; #expect(!no.daily.wants.contains(pho), "tomorrow isn't for it either")
        no.back(now: at(9)); #expect(no.current?.want == pho, "and Back still leads to it"); no.no(nil, now: at(9), calendar: cal); no.look(now: at(9, 0, day: 13), calendar: cal); #expect(!no.wants.contains(pho) && no.list == theirs && no.passing.isEmpty)
        var left = s; left.leave(now: at(9)); #expect(!left.wants.contains(pho)); var other = s; ask(want("ramen"), &other); #expect(!other.wants.contains(pho) && other.current?.want.words == "ramen" && other.list == theirs)
        var again = s; ask(pho, &again); #expect(again.wants.contains(pho) && again.list == theirs, "the same once more is still only a question")
        // A yes makes it theirs for good, and so does putting it on the list.
        var yes = s; yes.yes(now: at(9), calendar: cal); #expect(yes.list == theirs + [pho] || Set(yes.list) == Set(theirs + [pho])); yes.changeOfPlan(now: at(9)); yes.look(now: at(9), calendar: cal); #expect(yes.wants.contains(pho))
        var put = s; let isOn = put.add(want("Pho")); #expect(isOn); put.leave(now: at(9)); #expect(put.list.contains(pho))
        // Yes to something else that came up beside it isn't a yes to this.
        var beside = s; beside.no(.notInTheMood, now: at(9), calendar: cal); beside.look(for: .minutes(25, .soon), now: at(9), calendar: cal); beside.found(.success([outing()]), now: at(9), calendar: cal, using: &r); beside.yes(now: at(9), calendar: cal); #expect(!beside.wants.contains(pho))
    }
    /// The same for something to do, with all its places, and for somebody's name.
    @Test func soIsSomethingToDoAndSomebody() throws {
        let gym = try #require(Joy("Bouldering", [.init("a climbing gym", "climbing gym"), .init("a park", "park")])); var s = meeting([dumplings]), r = SplitMix(1)
        s.whileAsking { $0.enjoy(gym, gym.kinds) }; let first = try #require(s.wants.first { $0.joy == gym.id }); s.look(for: .want(first), now: at(9), calendar: cal)
        #expect(s.wants.count == 3 && s.list == [dumplings]); s.enjoy(gym, gym.kinds); #expect(s.list == [dumplings], "whoever works out its places later doesn't make it theirs")
        var left = s; left.leave(now: at(9)); #expect(left.wants == [dumplings] && left.joys.isEmpty)
        s.found(.success([Outing(want: first, spot: spot(), leave: at(12, 30), hour: clear().hours[12])]), now: at(9), calendar: cal, using: &r); s.yes(now: at(9), calendar: cal); #expect(Set(s.list.map(\.words)) == ["dumplings", "Bouldering"])
        // Something they had as a place already stays theirs when it turns out to be something to do.
        var had = meeting([dumplings, want("bouldering", .place)]); had.whileAsking { $0.enjoy(gym, gym.kinds) }; had.leave(now: at(9)); had.look(now: at(9), calendar: cal); #expect(had.list.contains { $0.words.lowercased() == "bouldering" })
        let maya = want("Maya", .person); var two = meeting([dumplings]); two.whileAsking { $0.add(maya) }; two.look(for: .want(maya), now: at(9), calendar: cal)
        two.found(.success([outing(company: "Maya")]), now: at(9), calendar: cal, using: &r); #expect(!two.list.contains(maya)); two.yes(now: at(9), calendar: cal); #expect(two.list.contains(maya), "a yes to dumplings with Maya is one to Maya")
    }
    /// Its places come and go, and only the words for it are on the chip, so a tap on that is about all of them.
    @Test func askingForSomethingToDoLooksForItsPlaces() throws {
        var s = meeting([dumplings], [climbing]), r = SplitMix(1); let chip = try #require(s.listed("Climbing"))
        s.look(for: .want(chip), now: at(9), calendar: cal)
        #expect(s.ask == .want(chip)); #expect(Set(s.toLookFor(atMost: 4, using: &r).map(\.words)) == Set(climbing.kinds.map(\.words)) && s.toLookFor(atMost: 2, using: &r).count == 2)
        // With a place that's called the same, it's still all of them.
        var typed = meeting([], [Joy("Bird watching", [.init("bird watching", "park"), .init("a lake", "lake")])!]); let birds = try #require(typed.listed("bird watching"))
        typed.look(for: .want(birds), now: at(9), calendar: cal); #expect(typed.toLookFor(atMost: 4, using: &r).count == 2)
        var early = meeting([], [Joy("Pottery", [])!]); let pots = try #require(early.listed("Pottery"))
        early.look(for: .want(pots), now: at(9), calendar: cal); #expect(early.toLookFor(atMost: 4, using: &r) == early.wants && early.wants.map(\.joy) == [pots.joy], "its own words, until there's more")
    }

    /// Two or three of six things used to be looked for, and a joy pushed everything else aside.
    @Test func whateverTheyPickedCanLead() {
        let s = meeting([dumplings, want("a park", .place), want("the water", .place)], [climbing]); var leads = Set<String>(), looked = Set<String>()
        for seed in 0..<80 as Range<UInt64> {
            var s = s, r = SplitMix(seed); s.welcome(); s.look(now: at(9), calendar: cal)
            let some = s.toLookFor(atMost: 4, using: &r).map { $0.joy == nil ? $0.words : "Climbing" }; #expect(Set(some.prefix(3)).count == 3, "\(some): one of each before two of any"); looked.formUnion(some)
            s.found(.success(walks(s)), now: at(9), calendar: cal, using: &r); let lead = s.current!.want; leads.insert(lead.joy == nil ? lead.words : "Climbing")
        }
        #expect(looked == ["dumplings", "a park", "the water", "Climbing"] && leads == looked, "\(leads)")
    }
    /// The first sign is what the two questions were for.
    @Test func theFirstSignIsAPair() {
        for seed in 0..<60 as Range<UInt64> {
            var r = SplitMix(seed), food = meeting([want("a park", .place), want("the water", .place), want("a view", .place), want("a friend", .person), dumplings], [climbing], ["ordering in"])
            food.welcome(); food.look(now: at(9), calendar: cal); #expect(food.toLookFor(atMost: 4, using: &r)[0] == dumplings, "what it goes with is always looked for")
            food.found(.success(walks(food, [at(12), at(15)])), now: at(9), calendar: cal, using: &r); #expect(food.current!.want == dumplings)
            // Of two pairs it's the one that was painted last. With nowhere to go for that, it's the other.
            let both = meeting([dumplings, bread, want("a park", .place), want("the water", .place)], [climbing], ["ordering in", "scrolling"]); #expect(both.pair()! == ("a park", "scrolling"))
            for (habits, gone, lead) in [(["ordering in", "scrolling"], "nothing", "a park"), (["ordering in"], "nothing", "dumplings"), (["ordering in"], "dumplings", "bread")] {
                var s = both; s.trade(habits.map { Swap($0) }, calendar: cal); s.welcome(); s.look(now: at(9), calendar: cal)
                s.found(.success(walks(s, [at(12), at(15)]).filter { $0.want.words != gone }), now: at(9), calendar: cal, using: &r)
                #expect(s.current!.want.words == lead, "with nowhere for \(gone), it's \(s.current!.want.words)")
            }
            // Going out in the evening is the one that's instead of TV.
            var tv = meeting([dumplings, want("a park", .place)], [], ["TV"]); tv.welcome(); tv.look(now: at(9), calendar: cal)
            tv.found(.success(walks(tv)), now: at(9), calendar: cal, using: &r); #expect(tv.habit(for: tv.current!, calendar: cal)?.habit == "TV" && tv.current!.want.words == "a park")
            // From the second one on it's a head start, and nothing more.
            tv.yes(now: at(9), calendar: cal); tv.look(now: at(9, 0, day: 13), calendar: cal); #expect(tv.inPairs(walks(tv), cal).count == 6)
        }
        var none = meeting([dumplings], [], ["TV"]), r = SplitMix(1); none.welcome(); none.look(now: at(9), calendar: cal)
        none.found(.success(walks(none, [at(12)])), now: at(9), calendar: cal, using: &r); #expect(none.current != nil, "with none that fits, it's still a sign")
        // Somebody who helps choose has their own order, and then any of the pairs will do.
        let all = meeting([dumplings, want("a park", .place)], [], ["ordering in", "scrolling"]), options = walks(all, [at(12)]); #expect(Set(all.inPairs(options, cal).map(\.want.words)) == ["a park"] && all.inPairs(options, cal, isAdvised: true).count == 2)
    }
    @Test func setupIsFinishedOnlyAtItsEnd() throws {
        var s = Stall(now: at(9), secret: secret); #expect(s.isNew); s.meet(); s.add(dumplings); #expect(s.isNew, "one pick isn't the end of it")
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); s.wake(now: at(20), calendar: cal); #expect(s.isNew && s.phase == .empty && s.wants == [dumplings], "closed halfway")
        s.welcome(); #expect(!s.isNew); s.meet(); #expect(!s.isNew && s.welcomed)
        // Someone from before there was such a question has answered it, one way or another.
        #expect(!offered().isNew); var walked = KeepTests.walked(); walked.remove(walked.wants[0].id); #expect(!walked.isNew)
    }
    @Test func anotherLanguageLosesNothing() {
        var s = meeting([want("a park", .place), want("tortas ahogadas")], [climbing], ["TV"]); let ids = s.wants.map(\.id)
        Tongue.$pretend.withValue(.spanish) {
            #expect(s.listed("un parque")?.words == "a park" && s.listed("Escalada")?.isWhole == true, "a chip in Spanish knows it's been picked")
            s.speak(.spanish); #expect(s.list.map(\.words) == ["un parque", "tortas ahogadas", "Escalada"] && s.wants.map(\.id) == ids && s.habits.map(\.habit) == ["TV"])
            #expect(s.taken(s.joys[0]).count == 3, "its places are the same ones")
        }
        s.speak(.english); #expect(s.list.map(\.words) == ["a park", "tortas ahogadas", "Climbing"], "and back again")
    }
    /// iOS starts the app again when its language changes. The board that's up, the ones beside it, what was asked for and the walks they took are said in the new one too, and somebody's own words nowhere.
    @Test func theBoardThatsUpIsSaidAgain() throws {
        let park = want("a park", .place), view = want("a good view", .place), own = want("tortas ahogadas"); var s = meeting([park, view, own]), r = SplitMix(3); s.welcome(); s.speak(.english)
        func walk(_ w: Want, _ leave: Date, with company: String? = "a friend", to place: String = "Heron Park") -> Outing { Outing(want: w, company: company, spot: spot(place), leave: leave, hour: clear().hours[12]) }
        for (w, start) in [(park, 9), (own, 13)] {
            s.look(now: at(start), calendar: cal); s.found(.success([walk(w, at(start, 30))]), now: at(start), calendar: cal, using: &r); s.yes(now: at(start), calendar: cal)
            s.setOff(now: at(start, 30)); s.arrive(now: at(start, 44), calendar: cal); s.say(.sweet, now: at(start, 45), calendar: cal)
        }
        s.look(for: .want(view), now: at(15), calendar: cal); s.found(.success([walk(view, at(15, 30)), walk(view, at(15, 30), with: nil, to: "Kite Hill")]), now: at(15), calendar: cal, using: &r)
        func all(_ s: Stall) -> [String] {
            let up = [s.current].compactMap(\.self) + (s.alternatives ?? []), asked: [String] = s.ask?.want.map { [$0.words] } ?? []
            return asked + up.flatMap { [$0.want.words, $0.company].compactMap(\.self) } + s.crate.flatMap { [$0.words, $0.with].compactMap(\.self) }
        }
        let english = all(s); #expect(english.count == 8 && english.filter { $0 == "a good view" }.count == 3 && english.suffix(4) == ["a park", "a friend", "tortas ahogadas", "a friend"], "\(english)")
        Tongue.$pretend.withValue(.spanish) { s.speak(.spanish); #expect(all(s) == english.map { ["a good view": "una buena vista", "a friend": "un amigo", "a park": "un parque"][$0] ?? $0 }) }
        s.speak(.english); #expect(all(s) == english, "and back again")
    }

    /// Typed a moment ago, and through setup before anybody has worked out where it happens.
    @Test func whatHasNoPlacesYetIsStillALook() {
        var s = meeting([], [Joy("Pottery", [])!], ["scrolling"]), r = SplitMix(1); s.welcome(); s.look(now: at(9), calendar: cal)
        #expect(s.phase == .looking && s.toLookFor(atMost: 4, using: &r).map(\.words) == ["pottery"], "its own words, until it has places of its own")
        var nothing = meeting(); nothing.welcome(); nothing.look(now: at(9), calendar: cal); #expect(nothing.phase == .empty, "with nothing at all there's nothing to look for")
    }

    // MARK: Walking or biking?

    /// Whoever goes either way sees one of each, as long as there is one.
    @Test(arguments: [Ask.minutes(25, .soon), .want(dumplings), nil]) func eitherWayIsOneOfEach(_ ask: Ask?) {
        for seed in 0..<60 as Range<UInt64> {
            var s = offered(), r = SplitMix(seed); for w in ["a park", "live music", "a view"] { s.add(want(w, .place)) }
            s.rules.pay = .either; s.look(for: ask, now: at(9), calendar: cal)
            let feet = options(s, [at(12), at(12, 30)]), rides = s.toLookFor(atMost: 4, using: &r).suffix(2).map { Self.ride(for: $0) }
            s.found(.success(feet + rides), now: at(9), calendar: cal, using: &r)
            #expect(s.others.count == 2 && Set(up(s).map(\.way)) == [.foot, .bike], "\(up(s).map { "\($0.want.words) \($0.way)" })")
            // With none by bike it's three on foot, and nobody has to hear that there's none.
            s.look(for: ask, now: at(9), calendar: cal); s.found(.success(feet), now: at(9), calendar: cal, using: &r); #expect(s.others.count == 2)
        }
    }
    private static func ride(for want: Want) -> Outing { var o = Outing(want: want, spot: spot("The Wall", 12), leave: at(12), hour: clear().hours[12]); o.spot.way = .bike; return o }
    /// A goal that got one of the three keeps it, and so does whatever leads.
    @Test func theRideTakesAPlaceNoGoalNeeds() {
        let things = ["a park", "live music", "a museum", "books"].map { want($0, .place) }, feet = things.map { Outing(want: $0, spot: spot($0.words, 14), leave: at(12), hour: clear().hours[12]) }
        var meet = feet[3]; meet.company = "Maya"
        for (goals, rides, up) in [([], [2, 3], ["live music", "a museum by bike"]), ([.withAFriend], [1, 2], ["books with Maya", "live music by bike"]), ([.withAFriend], [0, 3], ["live music", "books with Maya"]), ([], [0, 1], ["a museum", "live music by bike"]), ([], [0], ["live music", "a museum"])] as [([Goal], [Int], [String])] {
            let others = Planner.others(besides: feet[0], from: feet.dropLast() + [meet] + rides.map { Self.ride(for: things[$0]) }, ask: .minutes(25, .soon), goals: goals, been: [], cal) { $0.first }
            #expect(others.map { "\($0.want.words)\($0.company.map { " with \($0)" } ?? "")\($0.way == .bike ? " by bike" : "")" } == up)
        }
    }

    // MARK: One board for every suggestion

    @Test func theDailySignHasOthersToo() {
        var s = offered(), r = SplitMix(3); for w in ["a park", "live music", "a view"] { s.add(want(w, .place)) }
        s.look(now: at(9, 0, day: 13), calendar: cal); s.found(.success(walks(s, [at(12, 0, day: 13), at(15, 0, day: 13)])), now: at(9, 0, day: 13), calendar: cal, using: &r)
        let all = [s.current!] + s.others; #expect(all.count == 3 && Set(all.map(\.want.id)).count == 3 && !all.contains { $0.want == dumplings }, "three different things, and not yesterday's")
        // Whichever they put first is the one that isn't up tomorrow.
        let other = s.others[0]; s.prefer(other); #expect(s.current == other); s.look(now: at(9, 0, day: 14), calendar: cal)
        s.found(.success([other.want, all[0].want].map { Outing(want: $0, spot: spot(), leave: at(12, 0, day: 14), hour: clear().hours[60 - 24]) }), now: at(9, 0, day: 14), calendar: cal, using: &r); #expect(s.current!.want == all[0].want)
        // Nowhere they avoid, and nothing beside it when there's nothing else.
        var one = offered(); one.look(now: at(9), calendar: cal); one.found(.success(walks(one)), now: at(9), calendar: cal, using: &r); #expect(one.others.isEmpty)
        var two = offered(); two.add(want("a park", .place)); two.avoid(spot("Place 1", 15).key, true); two.look(now: at(9), calendar: cal); two.found(.success(walks(two)), now: at(9), calendar: cal, using: &r); #expect(two.others.isEmpty)
    }
    @Test func whatWasPromisedOnlyLeads() {
        var s = offered(), r = SplitMix(4); for w in ["a park", "live music"] { s.add(want(w, .place)) }; s.enjoy(climbing, climbing.kinds)
        s.look(now: at(9), calendar: cal); s.found(.success(walks(s)), now: at(9), calendar: cal, using: &r)
        #expect(s.current!.want.joy == climbing.id && s.others.count == 2 && s.others.allSatisfy { $0.want.joy == nil }, "\(s.others.map(\.want.words))")
        var only = Stall(now: at(9), secret: secret); only.enjoy(climbing, climbing.kinds); only.look(now: at(9), calendar: cal); only.found(.success(walks(only)), now: at(9), calendar: cal, using: &r)
        #expect(only.others.count == 2, "with nothing else on the list, other kinds of it will do")
    }

    // MARK: Something better

    private static let near = [("Lucky Fold", 14), ("Corner Market", 9), ("Heron Park", 6), ("Small Hours", 22), ("Heron Hill", 24)]
    /// A sign for what they asked for, with two others.
    private func asked(_ ask: Ask?, _ leaves: [Date] = [at(12), at(12, 30)]) -> Stall {
        var s = offered(), r = SplitMix(5); for w in ["a park", "live music", "a view"] { s.add(want(w, .place)) }
        s.look(for: ask, now: at(9), calendar: cal); s.found(.success(options(s, leaves)), now: at(9), calendar: cal, using: &r); return s
    }
    private func options(_ s: Stall, _ leaves: [Date]) -> [Outing] {
        var r = SplitMix(8); return s.toLookFor(atMost: 4, using: &r).flatMap { w in Self.near.filter { $0.1 <= s.limits.longestWalk }.flatMap { place, minutes in leaves.map { Outing(want: w, spot: spot(place, minutes), leave: $0, hour: clear().hours[12]) } } }
    }
    private func up(_ s: Stall) -> [Outing] { [s.current!] + s.others }
    private func again(_ s: inout Stall, _ reason: Taste.Reason, _ leaves: [Date] = [at(12), at(12, 30)]) {
        var r = SplitMix(6); s.better(reason, now: at(9, 1), calendar: cal); #expect(s.phase == .looking && s.wish == reason, "no board in between")
        s.found(.success(options(s, leaves)), now: at(9, 1), calendar: cal, using: &r)
    }

    @Test(arguments: [Ask.minutes(25, .soon), .want(dumplings), nil]) func closerIsCloser(_ ask: Ask?) {
        var s = asked(ask), before = s.taste; let was = up(s); before.learn(Taste.features(of: was[0], been: [], calendar: cal), yes: false, because: .tooFar)
        var looks = s; looks.better(.tooFar, now: at(9, 1), calendar: cal); #expect(looks.limits.longestWalk == max(3, was[0].minutes - 1), "nothing as far as that is even looked for")
        again(&s, .tooFar); #expect(s.taste == before, "it teaches what Too far did")
        #expect(s.current!.minutes < was[0].minutes || was[0].minutes == 6, "\(was[0].minutes), then \(s.current!.minutes)")
        #expect(s.wish == .tooFar, "the board says so until it's answered")
        #expect(s.rules.longestWalk == 25, "their own limit is theirs to change")
        s.back(now: at(9, 2)); #expect(up(s) == was && s.taste == asked(ask).taste && s.ask == asked(ask).ask && s.wish == nil && !s.canGoBack, "the same three, as if nothing was said")
    }
    @Test func anotherTimeIsNotInTheSameTwoHours() {
        var s = asked(.minutes(25, .soon)); s.better(.badTime, now: at(9), calendar: cal); #expect(s.ask == .minutes(25, .laterToday))
        var r = SplitMix(2); s.found(.success(options(s, [at(12), at(15)])), now: at(9), calendar: cal, using: &r); #expect(cal.component(.hour, from: s.current!.leave) == 15)
        s.better(.badTime, now: at(9), calendar: cal); #expect(s.ask == .minutes(25, .tomorrow)); s.back(now: at(9)); s.back(now: at(9)); #expect(s.ask == .minutes(25, .soon))
        // Something they named has no such window, so it's another part of the day, today or the day after.
        var named = asked(.want(dumplings)); named.better(.badTime, now: at(9), calendar: cal); #expect(named.ask == .want(dumplings) && named.limits.spared == [.midday] && named.rules.spared.isEmpty)
        func times(_ rules: Rules, from now: Date) -> Set<String> {
            let found = Planner.options(wants: [dumplings], spots: [dumplings.id: [spot()]], sky: clear(), busy: [], latitude: 40.7, longitude: -74, rules: rules, now: now, calendar: cal)
            return Set(((try? found.get()) ?? []).map { "\(cal.component(.day, from: $0.leave)) \($0.part(cal))" })
        }
        #expect(times(named.rules, from: at(11)).contains("12 midday") && !times(named.limits, from: at(11)).contains("12 midday") && times(named.limits, from: at(11)).contains("12 afternoon"), "the same day, a little later")
        #expect(times(named.limits, from: at(19, 30)).allSatisfy { $0.hasPrefix("13 ") && $0 != "13 midday" } && !times(named.limits, from: at(19, 30)).isEmpty, "and tomorrow, when today has none left")
        // Said again, it leaves out both. When that's every part of the day they like, only the last one, and never all there is.
        named.found(.success([Outing(want: dumplings, spot: spot("Lucky Fold", 14), leave: at(15), hour: clear().hours[15])]), now: at(9), calendar: cal, using: &r); named.better(.badTime, now: at(9), calendar: cal)
        #expect(named.limits.spared == [.midday, .afternoon]); named.rules.parts = [.afternoon]; #expect(named.limits.spared == [.afternoon])
        named.rules.parts = [.evening]; named.found(.success([Outing(want: dumplings, spot: spot("Lucky Fold", 14), leave: at(18), hour: clear().hours[18])]), now: at(9), calendar: cal, using: &r); named.better(.badTime, now: at(9), calendar: cal); #expect(named.limits.spared.isEmpty)
    }
    /// They liked it. Only the hour was wrong.
    @Test(arguments: [Ask.minutes(25, .soon), .want(dumplings), nil]) func anotherTimeIsTheSameWalk(_ ask: Ask?) {
        for seed in 0..<40 as Range<UInt64> {
            var s = asked(ask, [at(12), at(12, 30)]), r = SplitMix(seed); let was = s.current!, others = s.others; #expect(was.part(cal) == .midday)
            s.better(.badTime, now: at(9), calendar: cal); #expect(s.toLookFor(atMost: 3, using: &r).contains { $0.id == was.want.id }, "what it was for is always looked for")
            s.found(.success(options(s, [at(12), at(15), at(18)])), now: at(9), calendar: cal, using: &r); let lead = s.current!
            #expect(lead.want == was.want && lead.spot == was.spot && lead.company == was.company && lead.part(cal) != .midday, "\(was.want.words) at \(was.spot.name), then \(lead.want.words) at \(lead.spot.name)")
            #expect(s.others.count == 2 && s.others.allSatisfy { $0.part(cal) == lead.part(cal) }, "with two others at that time")
            s.back(now: at(9)); #expect(s.current == was && s.others == others)
            // With no other time for it, it's something else at another time.
            s.better(.badTime, now: at(9), calendar: cal); s.found(.success(options(s, [at(15)]).filter { !($0.want == was.want && $0.spot == was.spot) }), now: at(9), calendar: cal, using: &r); #expect(s.current.map { $0.part(cal) == .afternoon } == true)
        }
        // Somebody whose list is only people meets the same one.
        var friends = Stall(now: at(9), secret: secret), r = SplitMix(1); friends.add(want("Maya", .person)); friends.add(want("Sam", .person)); friends.go(withFriend: true); friends.look(now: at(9), calendar: cal)
        friends.found(.success(walks(friends, [at(12)])), now: at(9), calendar: cal, using: &r); let who = friends.current!.want; friends.better(.badTime, now: at(9), calendar: cal); #expect(friends.toLookFor(atMost: 4, using: &r) == [who])
    }
    @Test func somethingDifferentIsNoneOfThose() {
        for ask in [Ask.minutes(25, .soon), nil] {
            var s = asked(ask); s.add(bread); let was = Set(up(s).map(\.want.id)); s.better(.notInTheMood, now: at(9), calendar: cal)
            var r = SplitMix(7); #expect(s.toLookFor(atMost: 6, using: &r).allSatisfy { !was.contains($0.id) } && s.toLookFor(atMost: 6, using: &r).count >= 3, "the rest of the list, and what most people like")
            s.found(.success(options(s, [at(12)]) + walks(s)), now: at(9), calendar: cal, using: &r); #expect(was.isDisjoint(with: up(s).map(\.want.id)) && up(s).count == 3)
            s.back(now: at(9)); #expect(s.ask == ask && Set(up(s).map(\.want.id)) == was)
        }
        // Only one place they named by its name can't be somewhere else. Then it's something else at the time they said.
        var named = asked(.want(want("the Grotto", .place), .now)); named.better(.notInTheMood, now: at(9), calendar: cal); #expect(named.ask == .minutes(25, .now), "\(String(describing: named.ask))")
        // With nothing else in the world, it's what there is.
        var only = offered(), r = SplitMix(1); only.better(.notInTheMood, now: at(9), calendar: cal); only.found(.success(walks(only)), now: at(9), calendar: cal, using: &r); #expect(only.current?.want == dumplings)
    }
    @Test func eachStepBackIsOneOfTheirs() throws {
        var s = asked(.minutes(25, .soon)); let first = s; again(&s, .tooFar); let second = s; again(&s, .badTime, [at(15)]); let third = s; again(&s, .notInTheMood, [at(15)])
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); s.wake(now: at(9, 5), calendar: cal)
        for was in [third, second, first] { #expect(s.canGoBack); s.back(now: at(9, 5)); #expect(up(s) == up(was) && s.taste == was.taste && s.ask == was.ask && s.wish == was.wish) }
        #expect(!s.canGoBack && s.phase == first.phase)
    }
    /// A plan they've called off gets the same question. One step back is the board that says it's off, and only from there it's the plan itself.
    @Test(arguments: [false, true]) func aPlanTheyCalledOffGetsTheSameQuestion(_ isOut: Bool) throws {
        var s = asked(.minutes(25, .laterToday)), r = SplitMix(4); s.yes(now: at(9), calendar: cal); if isOut { s.setOff(now: at(12)) }
        let plan = s.phase, o = try #require(s.current), now = isOut ? at(12, 5) : at(9, 1); #expect(s.notThis == nil, "a plan isn't in question by itself")
        s.changeOfPlan(now: now); let off = s; #expect(off.notThis?.id == o.id)
        for reason in Taste.Reason.allCases {
            var other = off; other.better(reason, now: now, calendar: cal); #expect(other.phase == .looking && other.wish == reason && other.wasUp.map(\.id) == (reason == .gone ? [] : [o.id]))
            other = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(other))
            let things = other.toLookFor(atMost: 6, using: &r).map(\.id)
            switch reason {
            case .tooFar: #expect(other.limits.longestWalk == max(3, o.minutes - 1))
            case .badTime: #expect(other.ask == .minutes(25, .tomorrow) && things.contains(o.want.id)); other.found(.success(options(other, [at(12, day: 13)])), now: now, calendar: cal, using: &r); #expect(other.current?.spot == o.spot && other.current?.want == o.want, "they liked it, and only the hour was wrong")
            case .notInTheMood: #expect(!things.contains(o.want.id))
            case .gone: #expect(other.closed.map(\.id) == [o.spot.key])
            }
            other.back(now: now); #expect(other.phase == off.phase && other.isCalledOff && other.taste == off.taste && other.ask == off.ask && other.closed.isEmpty, "as if nothing was said")
            other.back(now: now); #expect(other.phase == plan && !other.canGoBack)
        }
        // "Not today" is what they've said already, so nothing learns from it twice.
        var again = off; again.no(nil, now: now, calendar: cal); #expect(again == off)
    }
    /// What they planned yesterday, for tomorrow, is for today by now. So is whatever they'd like instead.
    @Test func yesterdaysTomorrowIsToday() {
        var s = asked(.minutes(25, .tomorrow), [at(12, day: 13)]); s.yes(now: at(9), calendar: cal); let dawn = at(9, day: 13)
        var early = s; early.changeOfPlan(now: at(10)); #expect(early.instead(.want(dumplings), now: at(10), calendar: cal) == .want(dumplings, .tomorrow), "called off the day before, it's still for tomorrow")
        s.wake(now: dawn, calendar: cal); #expect(s.plan != nil); s.changeOfPlan(now: dawn); #expect(s.instead(.want(dumplings), now: dawn, calendar: cal) == .want(dumplings, .laterToday))
        var different = s; different.better(.notInTheMood, now: dawn, calendar: cal); #expect(different.ask == .minutes(25, .laterToday)); different.back(now: dawn); #expect(different.ask == .minutes(25, .tomorrow))
        var later = s; later.better(.badTime, now: dawn, calendar: cal); #expect(later.ask == .minutes(25, .tomorrow), "another time than today is tomorrow")
        #expect(asked(nil).instead(.want(dumplings), now: at(9), calendar: cal) == nil, "whoever never said when is asked")
    }
    /// The app going to the back is not an answer, and nothing near isn't the end.
    @Test func whateverComesOfItTheyCanGoBack() {
        var s = asked(.want(dumplings)), r = SplitMix(1); let was = up(s); s.better(.tooFar, now: at(9), calendar: cal); s.wake(now: at(9, 1), calendar: cal); #expect(s.phase == .looking && s.wish == .tooFar)
        s.found(.failure(.init(why: .nearby)), now: at(9, 2), calendar: cal, using: &r); #expect(s.phase == .closed(.nearby) && s.canGoBack); s.back(now: at(9, 3)); #expect(up(s) == was)
        s.better(.badTime, now: at(9), calendar: cal); s.couldNotLook(.offline, now: at(9)); #expect(s.canGoBack); s.back(now: at(9)); #expect(up(s) == was)
        // "Not today" is still the way to stop, and Back from there is still the way on.
        again(&s, .tooFar); let better = up(s); s.no(nil, now: at(9), calendar: cal); #expect(s.phase == .closed(.declined(nil)) && s.wish == nil); s.back(now: at(9)); #expect(up(s) == better && s.wish == .tooFar); s.back(now: at(9)); #expect(up(s) == was)
        // A yes, or something else they ask for, is a new start.
        for step: (inout Stall) -> Void in [{ $0.yes(now: at(9), calendar: cal) }, { $0.look(for: .minutes(10, .soon), now: at(9), calendar: cal) }, { $0.look(now: at(9), calendar: cal) }, { $0.leave(now: at(9)) }, { $0.forgetEverything() }, { $0.remove(dumplings.id) }] {
            var one = s; one.better(.tooFar, now: at(9), calendar: cal); one.found(.success(walks(one, minutes: 6)), now: at(9), calendar: cal, using: &r); #expect(one.canGoBack); step(&one); #expect(!one.canGoBack && one.earlier == nil)
        }
        var fresh = Stall(now: at(9), secret: 1); fresh.better(.tooFar, now: at(9), calendar: cal); #expect(fresh == Stall(now: at(9), secret: 1), "there's nothing up to be better than")
    }
    @Test func rubbedOutStaysRubbedOut() {
        var s = asked(.minutes(25, .soon)); s.yes(now: at(9), calendar: cal); s.look(for: .minutes(25, .soon), now: at(9), calendar: cal); var r = SplitMix(5)
        s.found(.success(options(s, [at(12)])), now: at(9), calendar: cal, using: &r); again(&s, .tooFar); again(&s, .tooFar); let known = s.taste.beliefs.keys.filter { $0.hasPrefix("far/") }; #expect(!known.isEmpty)
        for belief in known { s.forget(belief) }; while s.canGoBack { s.back(now: at(9)); #expect(known.allSatisfy { s.taste.beliefs[$0] == nil }) }
    }

    // MARK: Whether it was instead of something

    private func there(_ habits: [String] = ["ordering in"]) -> Stall {
        var s = offered(); s.trade(habits.map { Swap($0) }, calendar: cal); s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal); return s
    }
    @Test func theQuestionIsOnTheSameBoard() throws {
        var s = there(); let on = s.phase; #expect(s.crate[0].insteadOf == "ordering in")
        s.tookItsPlace(true, now: at(12, 46)); s.tookItsPlace(false, now: at(12, 46)); #expect(s.phase == on && s.crate[0].tookItsPlace == false, "nothing moves, and they can think again")
        s.tookItsPlace(nil, now: at(12, 46)); #expect(s.crate[0].tookItsPlace == nil); s.tookItsPlace(true, now: at(12, 46))
        s.say(.sweet, now: at(12, 47), calendar: cal); #expect(s.phase == .closed(.finished) && s.crate[0].tookItsPlace == true && s.crate[0].worthIt == true)
        var quiet = there(); quiet.say(.sweet, now: at(12, 47), calendar: cal); #expect(quiet.phase == .closed(.finished) && quiet.crate[0].tookItsPlace == nil, "left alone, it wasn't asked")
        var none = there([]); none.tookItsPlace(true, now: at(12, 46)); #expect(none.crate[0].tookItsPlace == nil, "there was nothing it could take the place of")
        var late = quiet; late.tookItsPlace(true, now: at(13, 0, day: 14)); #expect(late.crate[0].tookItsPlace == nil)
        // A file from when the question came after the word, on a board of its own.
        var old = there(); old.pick(.worthIt); var file = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any]), crate = file["crate"] as! [[String: Any]]
        crate[0]["worthIt"] = true; file["crate"] = crate; old = try JSONDecoder().decode(Stall.self, from: JSONSerialization.data(withJSONObject: file))
        guard case .paid = old.phase else { Issue.record("not there"); return }; #expect(old.crate[0].worthIt == true); old.say(.sweet, now: at(12, 47), calendar: cal); #expect(old.phase == .closed(.finished) && old.crate[0].shout == .worthIt, "it can be finished, and the word stays")
    }
    /// Somebody who put the phone away on the board that says SWEET! isn't asked about it that evening.
    @Test func sweetThatNobodyAnsweredIsGoneAfterAnHour() {
        var s = there(); let taste = s.taste; s.wake(now: at(13, 40), calendar: cal); guard case .paid = s.phase else { Issue.record("not an hour yet"); return }
        s.wake(now: at(13, 46), calendar: cal); #expect(s.phase == .closed(.finished) && s.crate.count == 1 && s.crate[0].worthIt == nil && s.crate[0].tookItsPlace == nil && s.taste == taste, "the walk counts, and nothing is learned")
        #expect(s.hasBeen(to: s.crate[0].spot!) && s.streak(now: at(14), calendar: cal).count == 1); s.wake(now: at(19), calendar: cal); #expect(s.phase == .closed(.finished), "and nothing is asked")
        var late = there(); late.wake(now: at(9, 0, day: 13), calendar: cal); #expect(late.phase == .looking, "the next day has a sign of its own")
    }
    /// So the board can say what became of a plan, and doesn't talk about tomorrow after a suggestion they didn't want.
    @Test func aPlanCalledOffIsNotASuggestionTurnedDown() {
        var s = offered(); #expect(!s.isCalledOff); s.no(nil, now: at(9), calendar: cal); #expect(!s.isCalledOff); s.back(now: at(9))
        s.yes(now: at(9), calendar: cal); s.changeOfPlan(now: at(9)); #expect(s.isCalledOff); s.back(now: at(9)); #expect(!s.isCalledOff); s.setOff(now: at(12)); s.changeOfPlan(now: at(12)); #expect(s.isCalledOff)
    }
    /// After a yes the pair is painted once more, in the words it had at setup: CLIMBING, and not A CLIMBING WALL.
    @Test func whatCameTrueIsSaidTheWayTheySaidIt() throws {
        var s = meeting([dumplings], [climbing]); let wall = Outing(want: try #require(s.wants.first { $0.joy != nil }), spot: spot(), leave: at(12), hour: clear().hours[12])
        #expect(wall.want.words != "Climbing" && s.said(for: wall) == "Climbing" && s.said(for: outing()) == "dumplings"); s.drop(climbing); #expect(s.said(for: wall) == wall.want.words)
    }
    @Test func aYesMakesThePairStronger() {
        func after(_ did: Bool?) -> Taste { var s = there(); s.tookItsPlace(did, now: at(12, 46)); s.say(.sweet, now: at(12, 46), calendar: cal); return s.taste }
        let yes = after(true), no = after(false), left = after(nil), want = "want/\(dumplings.id)"
        #expect(yes.belief(want).mean > left.belief(want).mean && yes.belief("time/midday").mean > left.belief("time/midday").mean)
        #expect(no == left, "and a no isn't held against anything")
    }
    @Test func whatIsSharedClaimsOnlyWhatHappened() {
        var s = there(); #expect(s.crate[0].tookThePlaceOf == nil, "nobody has said so yet")
        s.tookItsPlace(false, now: at(12, 46)); #expect(s.crate[0].tookThePlaceOf == nil); s.tookItsPlace(true, now: at(12, 46)); #expect(s.crate[0].tookThePlaceOf == "ordering in")
    }
    /// It used to be asked only of somebody with nothing to do on their list. Now setup puts that there.
    @Test func whatElseIsAskedOnceAfterAGoodOne() {
        var s = offered(asked: false); s.enjoy(climbing, climbing.kinds); s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal); s.say(.sweet, now: at(12, 46), calendar: cal)
        #expect(s.phase == .asking); s.answerJoys(now: at(12, 47)); #expect(s.phase == .closed(.finished))
        s.look(now: at(13), calendar: cal); var r = SplitMix(1); s.found(.success(walks(s, [at(15)])), now: at(13), calendar: cal, using: &r); s.yes(now: at(13), calendar: cal); s.setOff(now: at(15)); s.arrive(now: at(15, 20), calendar: cal); s.say(.sweet, now: at(15, 21), calendar: cal)
        #expect(s.phase == .closed(.finished), "once")
    }

    // MARK: Words

    @Test func aFriendIsSomebodyNobodyHasNamed() {
        #expect(outing(company: "a friend").named == nil && outing(company: "Maya").named == "Maya" && outing("a friend", kind: .person).named == nil && outing("Maya", kind: .person).named == "Maya" && outing().named == nil)
        #expect(words.title(outing(company: "a friend")) == "dumplings with a friend" && Goal.withAFriend.fits(outing(company: "a friend"), been: []))
        Tongue.$pretend.withValue(.spanish) { #expect(outing(company: "un amigo").named == nil && outing(company: "a friend").named == nil) }
    }
    /// A plan can be for any of the next few days.
    @Test func aPlanSaysItsDay() {
        var o = outing(); o.leave = at(15, 30); #expect(words.plan(o, now: at(9)) == ["Leave at 3:30.", "Stay 20 minutes, home by 4:18."] && words.plan(o, now: at(23, 0, day: 11))[0] == "Leave tomorrow at 3:30." && words.plan(o, now: at(15, 15))[0] == "Time to go.")
        o.leave = at(13, 30, day: 14); #expect(words.plan(o, now: at(9))[0] == "Leave Thursday at 1:30.")
        #expect(Tongue.$pretend.withValue(.spanish) { Words(calendar: cal, locale: Locale(identifier: "es_US")).plan(o, now: at(9)) } == ["Sal el jueves a la 1:30.", "Quédate 20 minutos, en casa a las 2:18."])
    }
    /// On foot it's about looking up. By bike it's about both hands.
    @Test func whoeverRidesPutsThePhoneAwayToo() {
        var o = outing(); o.spot.name = "Lucky Fold"; #expect([14, 1, 0].map { words.onTheWay(o, left: $0) } == ["Phone away, eyes up.\u{2028}Lucky Fold in 14 minutes.", "Phone away, eyes up.\u{2028}Lucky Fold in a minute.", "You should be at Lucky Fold about now."])
        o.spot.way = .bike; #expect(words.onTheWay(o, left: 14) == "Phone away while you ride.\u{2028}Lucky Fold in 14 minutes." && words.onTheWay(o, left: 1) == "Phone away while you ride.\u{2028}Lucky Fold in a minute.")
    }
    /// Whoever sees the picture knows how they got there. On foot goes without saying.
    @Test func whatIsSharedSaysByBike() throws {
        var s = offered(), o = s.current!; #expect(Words.coming(o) == "Phone away. \(o.spot.name) is coming up."); o.spot.way = .bike; #expect(Words.coming(o) == "Phone away. Riding to \(o.spot.name).", "on the lock screen too")
        s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal); #expect(words.earned(s.crate[0]) == "14 minutes for dumplings" && words.went(s.crate[0]) == "You walked 14 minutes for dumplings.")
        var ride = s.crate[0]; ride.spot!.way = .bike; #expect(words.earned(ride) == "14 minutes by bike for dumplings"); ride.words = "Maya"; ride.with = "Maya"; #expect(words.earned(ride) == "14 minutes by bike with Maya")
    }
    @Test func pricesAndPasses() {
        #expect(words.price(1200) == "$12" && words.price(950) == "$9.50" && words.price(1205) == "$12.05")
        let s = Streak(outs: [Stall.key(at(9, 0, day: 11), cal)], stayedIn: [], first: at(9, 0, day: 11), now: at(9), calendar: cal)
        #expect(words.stayingIn(s, now: at(9)) == "A pass covers today, so your streak is safe.")
        #expect([Ask.When.now, .laterToday, .tonight, .tomorrow, .tomorrowFrom(540)].map(words.name) == ["Right now", "Later today", "Tonight", "Tomorrow", "Tomorrow"])
    }
}
