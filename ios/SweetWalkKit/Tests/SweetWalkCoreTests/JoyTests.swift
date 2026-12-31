import Foundation
import Testing
@testable import SweetWalkCore

struct JoyTests {
    let climbing = Joy("Climbing", Joy.ready[0].kinds)!
    /// Someone on their first day with one want and a sign up.
    func newcomer() -> Stall {
        var s = Stall(now: at(9), secret: secret), r = SplitMix(3)
        s.add(dumplings); s.look(now: at(9), calendar: cal)
        s.found(.success([Outing(want: dumplings, spot: spot(), leave: at(12, 30), hour: clear().hours[12])]), now: at(9), calendar: cal, using: &r)
        return s
    }
    func went(_ worthIt: Bool) -> Stall { var s = newcomer(); s.yes(now: at(9), calendar: cal); s.setOff(now: at(12, 30)); s.arrive(now: at(12, 45), calendar: cal); s.rate(worthIt, now: at(12, 46), calendar: cal); return s }

    @Test func itAsksRightAfterTheFirstOneThatWasWorthIt() {
        #expect(went(true).phase == .asking)
        #expect(went(false).phase == .closed(.finished), "not the moment")
    }
    @Test func andAtNoOtherTime() {
        var s = newcomer(); s.no(nil, now: at(9), calendar: cal)
        for day in 13...16 { s.wake(now: at(7, 30, day: day), calendar: cal); #expect(s.phase == .looking, "another day is for a sign, not for questions"); s.couldNotLook(.offline, now: at(7, 31, day: day)) }
    }
    /// It used to wait for ever, and so did every sign after it.
    @Test func leavingItOpenDoesntCostTomorrowsSign() throws {
        var s = went(true), r = SplitMix(4); let promised = try #require(s.tease(now: at(12, 46), calendar: cal, using: &r))
        s.wake(now: at(20), calendar: cal); #expect(s.phase == .asking, "today it stays up")
        s.wake(now: at(9, 0, day: 13), calendar: cal); #expect(s.phase == .looking && s.askedJoys != nil && s.next == promised.want)
        s.found(.success([Outing(want: dumplings, spot: spot(), leave: at(12, 30, day: 13), hour: clear().hours[12])]), now: at(9, 0, day: 13), calendar: cal, using: &r); #expect(s.current != nil)
    }
    /// "The map found none of these within reach," and the next board said "Next up: somewhere for bird watching."
    @Test func whatTheMapCantFindIsNeverPromised() throws {
        let birds = Joy("Bird watching", [.init("a quiet hide", "bird hide"), .init("somewhere for bird watching", "bird watching")])!
        var s = went(true); s.enjoy(birds, birds.kinds); s.answerJoys(now: at(13))
        let nowhere = s.wants.filter { $0.joy == birds.id }
        func promised(_ s: Stall) -> [UUID?] { (0..<40).map { var s = s, r = SplitMix(UInt64($0)); let said = s.tease(now: at(13), calendar: cal, using: &r); #expect(said?.want == s.next); return said?.want.id } }
        #expect(promised(s).allSatisfy { id in nowhere.contains { $0.id == id } }, "new kinds go first")
        s.searched(Dictionary(uniqueKeysWithValues: nowhere.map { ($0.id, false) })); #expect(s.scarce == [birds.id])
        #expect(promised(s).allSatisfy { $0 == dumplings.id }, "while there's something else, it's that")
        s = try JSONDecoder().decode(Stall.self, from: JSONEncoder().encode(s)); #expect(s.scarce == [birds.id], "also after quitting")
        // A promise made before the map was asked is taken back.
        var early = went(true), r = SplitMix(1); early.enjoy(birds, birds.kinds); _ = early.tease(now: at(13), calendar: cal, using: &r)
        early.searched(Dictionary(uniqueKeysWithValues: early.wants.map { ($0.id, false) }))
        #expect(early.next == nil && promised(early).allSatisfy { $0 == nil }, "with nothing else, there's no promise")
        // And when a later search does find it, it counts again.
        s.searched([nowhere[0].id: true]); #expect(s.scarce.isEmpty && promised(s).allSatisfy { $0 == nowhere[0].id })
        s.drop(birds); #expect(s.nowhere.isEmpty, "nothing's left of something that's off the list")
    }
    @Test func itIsAskedOnceWhateverTheySay() {
        for later in [true, false] {
            var s = went(true)
            if !later { s.enjoy(climbing, climbing.kinds) }
            s.answerJoys(now: at(12, 50)); #expect(s.phase == .closed(.finished), "they've been out today already")
            for day in 13...30 { s.wake(now: at(9, 0, day: day), calendar: cal); #expect(s.phase != .asking) }
        }
        // Nor does an answer from the You page move anybody off the board they're on.
        var plan = newcomer(); plan.yes(now: at(9), calendar: cal); plan.enjoy(climbing, climbing.kinds); plan.answerJoys(now: at(10)); if case .going = plan.phase {} else { Issue.record("a plan was lost") }
    }
    @Test func anAnswerShowsOnTheNextSign() {
        for seed in 0..<40 as Range<UInt64> {
            var s = went(true), r = SplitMix(seed); s.add(bread); s.enjoy(climbing, climbing.kinds); s.answerJoys(now: at(13))
            let kinds = Set(s.wants.filter { $0.joy == climbing.id }.map(\.id)); #expect(kinds.count == 3)
            // Half of them never got an evening teaser, so the sign has to know by itself.
            if seed % 2 == 0 { #expect(kinds.contains(s.tease(now: at(13), calendar: cal, using: &r)!.want.id)) }
            s.look(now: at(9, 0, day: 13), calendar: cal)
            let looked = s.toLookFor(atMost: 4, using: &r); #expect(looked.prefix(3).allSatisfy { kinds.contains($0.id) } && !kinds.contains(looked[3].id), "and something to fall back on")
            s.found(.success(s.wants.map { Outing(want: $0, spot: spot($0.words), leave: at(12, 0, day: 13), hour: clear().hours[36]) }), now: at(9, 0, day: 13), calendar: cal, using: &r)
            #expect(kinds.contains(s.current!.want.id))
            // Once is enough. After that they're wants like any other.
            #expect(s.picked.kinds.isEmpty)
        }
    }
    @Test func aJoyIsOnTheListAsItsKinds() {
        var s = newcomer(); s.enjoy(climbing, Array(climbing.kinds.prefix(2)))
        #expect(s.wants.map(\.words) == ["dumplings", "a climbing wall", "a bouldering cave"] && s.taken(climbing).count == 2)
        #expect(Lookup.rules(for: s.wants[1]) == Lookup(query: "climbing gym"), "what a map calls it, not what we do")
        let kept = s.wants[2].id; s.enjoy(climbing, [climbing.kinds[1], climbing.kinds[2]])
        #expect(s.joys.count == 1 && s.taken(climbing) == Array(climbing.kinds.dropFirst()) && s.wants.contains { $0.id == kept }, "what they kept keeps what it learned")
        s.drop(climbing); #expect(s.joys.isEmpty && s.wants == [dumplings])
    }
    @Test func theReadyOnesAreRealChoices() {
        #expect(Joy.ready.count == 16 && Set(Joy.ready.flatMap(\.kinds).map(\.words)).count == 42)
        for (words, kinds) in Joy.ready {
            #expect((1...3).contains(kinds.count) && words.count <= 12 && Set(kinds.map(\.search)).count == kinds.count && kinds.allSatisfy { Want($0.words, .place)?.words == $0.words }, "\(words)")
            #expect(Joy(words, kinds)!.isReady && Joy.known(words.lowercased()) == kinds, "typed by hand it's the same thing")
        }
    }
    @Test func aTypedJoyOpensWithoutAModel() {
        #expect(Joy.rules(for: " Pottery. ") == [.init("at a pottery studio", "pottery"), .init("at an art gallery", "art gallery")])
        #expect(Joy.rules(for: "live music") == Joy.ready.first { $0.words == "Live music" }!.kinds)
        #expect(Joy.rules(for: " ...").isEmpty && Joy("?!", []) == nil)
        // What isn't in every city goes by its own name, and what nobody thought of where most people like to go. How something is never goes on a map.
        #expect(Joy.known("bowling with Maya") == [.init("at a bowling alley", "bowling alley")])
        #expect(Joy.known("falconry") == nil && Joy.rules(for: "Falconry").map(\.search) == ["park", "cafe", "bookstore"])
    }
    @Test func aTreatFromTheMenuLeadsWhenTheyGoForFood() {
        var s = offered(); #expect(s.current!.want.kind == .food)
        let fair = Tip(.on, "fair", "A street fair, until six.", from: .map, asOf: at(8), until: at(20)), bird = Tip(.alive, "robin", "A robin was here today.", from: .sightings, asOf: at(8), until: at(20)), mural = Tip(.art, "mural", "A mural covers the wall.", from: .map, asOf: at(8), until: at(20))
        let bao = Tip(.taste, "Pork belly bao", "Pork belly bao, $9.", from: .theirs, asOf: at(8), until: at(20), quote: "Pork belly bao $9"), heard = Tip(.taste, "a bakery", "There's a bakery next door.", from: .map, asOf: at(8), until: at(20))
        s.enjoy(Joy("Street art", Joy.rules(for: "street art"))!, []); s.enjoy(Joy("Live music", Joy.rules(for: "live music"))!, []); s.enjoy(Joy("Gardens", Joy.rules(for: "gardens"))!, [])
        s.learn([fair, bird, mural, heard, bao], about: s.current!.id)
        #expect(s.best(for: s.current!, now: at(9)).map(\.thing) == ["Pork belly bao", "fair", "robin"], "even when they like all the rest")
        var walk = s.current!; walk.want = Want("a heron", .place)!; #expect(s.best(for: walk, now: at(9)).first == fair, "and only when they go for food")
    }
    @Test func whatTheyLikeComesFirstAtEveryPlace() {
        var s = offered(); let mural = Tip(.art, "mural", "A mural covers the wall.", from: .map, asOf: at(8), until: at(20)), bird = Tip(.alive, "robin", "A robin was here today.", from: .sightings, asOf: at(8), until: at(20))
        s.learn([mural, bird], about: s.current!.id)
        #expect(s.best(for: s.current!, now: at(9)).first == bird, "what won't wait, by default")
        s.enjoy(Joy("Street art", Joy.rules(for: "street art"))!, []); #expect(s.best(for: s.current!, now: at(9)).first == mural)
        #expect(Tip.Kind.leaning("Climbing") == [.play] && Tip.Kind.leaning("Live music") == [.on] && Tip.Kind.leaning("Gardens") == [.alive] && Tip.Kind.leaning("karaoke").isEmpty)
        #expect(Joy.ready.allSatisfy { !Tip.Kind.leaning($0.words).isEmpty })
        // Or by what they keep finding.
        var finder = blank(); for day in 12...13 { goOut(&finder, on: day, tips: [mural]) }; #expect(finder.likes(mural) && !finder.likes(bird))
    }
}

struct RideTests {
    @Test func aBikeReachesFartherForTheSamePrice() {
        #expect(Reach.meters(in: 10, .bike) > 2.5 * Reach.meters(in: 10))
        let meters = [300, 900, 1400, 2600, 3900, 9000].map(Double.init)
        #expect(Reach.pick(meters, longest: 25, paying: .foot).allSatisfy { $0.way == .foot && meters[$0.index] < 1600 })
        #expect(Reach.pick(meters, longest: 25, paying: .bike).allSatisfy { $0.way == .bike && meters[$0.index] < 5000 })
        let either = Reach.pick(meters, longest: 25, paying: .either)
        #expect(either.filter { $0.way == .foot }.count == 2 && either.filter { $0.way == .bike }.allSatisfy { meters[$0.index] > 1600 } && either.count == 4, "nobody rides to what they could walk to")
        #expect(Set(either.map(\.index)).count == either.count)
        #expect(Reach.pick([300, 900, 1400, 2600], longest: 25, paying: .either).filter { $0.way == .bike }.map(\.index) == [3], "even when there's only one place worth riding to")
        #expect(Reach.pick([3000], longest: 25, paying: .either).map(\.way) == [.bike] && Reach.pick([], longest: 25, paying: .either).isEmpty)
    }
    @Test func aRideIsCalledARide() {
        let w = Words(calendar: cal, locale: Locale(identifier: "en_US")); var o = outing(); o.spot.way = .bike
        for text in [w.spoken(o), w.practising(w.spoken(o)), w.invitation(o, now: at(9))] { #expect(!text.lowercased().contains("walk") && !text.contains("on foot") && text.firstMatch(of: /rid|bike/) != nil, "\(text)") }
        o.spot.way = .foot
        for text in [w.spoken(o), w.invitation(o, now: at(9))] { #expect(text.firstMatch(of: /rid|bike/) == nil, "\(text)") }
    }
    /// Whoever runs isn't told that they walk or ride.
    @Test func aRunIsCalledOne() {
        let w = Words(calendar: cal, locale: Locale(identifier: "en_US")); var o = outing(); o.spot.way = .run
        for text in [w.spoken(o), w.practising(w.spoken(o)), w.invitation(o, now: at(9)), Words.coming(o)] { #expect(text.lowercased().contains("running") && text.firstMatch(of: /[Ww]alk|on foot|[Rr]iding|bike/) == nil, "\(text)") }
        // Beside the ring that says RUN there's only when. That names no way of getting there, and no wrong one either.
        for text in w.facts(o, now: at(9)) + w.plan(o, now: at(9)) { #expect(text.firstMatch(of: /[Ww]alk|on foot|[Rr]id(?:e|ing)|bike/) == nil, "\(text)") }
        var s = Stall(now: at(9), secret: secret); s.rules.pay = .run; #expect(w.title(of: s) == "Today's suggestion" && w.suits(s.rules) == "Run, up to 25 minutes"); s.look(for: .minutes(25, .tonight), now: at(9), calendar: cal); #expect(w.title(of: s) == "Up to 25 minutes running, tonight")
        #expect(w.tooFar(90_000, paying: .run, inMiles: false).hasSuffix("too far to run."))
        // The server and the large model hear what they've always heard.
        #expect(Note.Place(o, .dumplings, been: [], cal).way == .foot && Note.Way(rawValue: "run") == nil)
    }
    /// "Ride" can mean a car, so nobody is asked whether they do that.
    @Test func howTheyGetThereIsAskedInPlainWords() {
        #expect(Pay.allCases.map(\.name) == ["Walk", "Run", "Bike", "Any"]); #expect(Tongue.$pretend.withValue(.spanish) { Pay.allCases.map(\.name) } == ["A pie", "Corriendo", "En bici", "Cualquiera"])
    }
    @Test func whetherTheyLikeRidingIsLearned() {
        var taste = Taste(), ride = outing(); ride.spot.way = .bike
        #expect(abs(taste.chance(Taste.features(of: ride, been: [], calendar: cal)) - taste.chance(Taste.features(of: outing(), been: [], calendar: cal))) < 0.01, "no opinion to start with")
        for _ in 0..<4 { taste.learn(["way/bike"], yes: true) }
        #expect(taste.opinions(wants: []).map(\.words) == ["You like going by bike."])
        #expect(!Taste.features(of: outing(), been: [], calendar: cal).contains { $0.hasPrefix("way/") })
    }
}
