import Foundation
import Testing
@testable import SweetWalkCore

/// How far and what for are two halves of one question. Either is enough, and both can be said.
struct BothTests {
    private let view = want("a view", .place), words = Words(calendar: cal, locale: Locale(identifier: "en_US")), espanol = Words(calendar: cal, locale: Locale(identifier: "es_US"))
    private static let views = query(for: "a view"), water = Kind.water.standIn!.lookup.query, trail = Kind.trail.standIn!.lookup.query
    private func by(_ way: Way, _ all: [(search: String, name: String, minutes: Int)]) -> [Town.Shop] { all.map { Town.Shop(search: $0.search, name: $0.name, minutes: $0.minutes, way: way) } }
    private func rider(_ list: [Want] = [dumplings], _ change: (inout Stall) -> Void = { _ in }) -> Stall { somebody(list) { $0.rules.pay = .bike; change(&$0) } }
    private func up(_ s: Stall) -> [Outing] { [s.current].compactMap(\.self) + s.others }
    /// What each one on the board says it gives up.
    private func gives(_ s: Stall, _ words: Words? = nil) -> [String?] { up(s).map { ($0.gives == nil ? nil : (words ?? self.words).apart($0, limit: s.limits.longestWalk)) } }

    // MARK: Both travel together

    /// "What if I want to go on a 120 minute bike ride to see a view?" It took the view, and dropped the 120 without a word.
    @Test func upTo120MinutesEachWayByBikeToAView() async throws {
        var s = rider(); let around = Around(town: Town(by(.bike, [(Self.views, "Kite Hill", 105), ("dumplings", "Lucky Fold", 9)])))
        await s.ask(.want(view, .tomorrow, within: 120), around)
        let o = try #require(s.current); #expect(o.spot.name == "Kite Hill" && o.want.words == "a view" && o.way == .bike && o.minutes == 105 && o.miss == nil && o.gives == nil, "\(o)")
        #expect(s.limits.longestWalk == 120 && s.rules.longestWalk == 25, "it's for this once"); #expect(cal.isDate(o.leave, inSameDayAs: at(9, day: 13)))
        #expect(words.title(of: s) == "A view, up to 120 minutes by bike, tomorrow")
        #expect(Tongue.$pretend.withValue(.spanish) { espanol.asked(s.ask!.what, .bike) } == "A view, hasta 120 minutos en bici")
        #expect(s.ask?.what == .want(view, within: 120) && s.ask?.isBoth == true)
    }
    @Test func eitherHalfIsEnough() {
        #expect(Ask.What.minutes(40).at(.now) == .minutes(40, .now) && Ask.What.want(view).at(.now) == .want(view, .now) && Ask.What.want(view, within: 40).at(.now) == .want(view, .now, within: 40))
        #expect(!Ask.minutes(40, .now).isBoth && !Ask.want(view, .now).isBoth && Ask.want(view, .now, within: 40).isBoth)
        #expect(Ask.What.want(view).within(60) == .want(view, within: 60) && Ask.What.minutes(20).within(60) == .minutes(60))
        #expect(words.asked(.minutes(40), .run) == "Up to 40 minutes running" && words.asked(.want(view), .bike) == "A view" && words.asked(.want(view, within: 40), .foot) == "A view, up to 40 minutes")
    }

    // MARK: What they leave out

    /// Out for it on that day, and back with a word about it.
    private func went(_ s: inout Stall, _ want: Want, _ minutes: Int, _ way: Way = .bike, day: Int, wasWorthIt: Bool = true) {
        let now = at(12, 0, day: day), spot = Spot(name: "Kite Hill \(day)", latitude: 40.71, longitude: -74, minutes: minutes, way: way)
        s.look(for: .want(want, .now), now: now, calendar: cal); s.putUp(Outing(want: want, spot: spot, leave: now, hour: clear().hours[12]), now: now)
        s.yes(now: now, calendar: cal); s.setOff(now: now); s.arrive(now: now + Double(minutes) * 60, calendar: cal); s.rate(wasWorthIt, now: now + Double(minutes) * 60 + 60, calendar: cal)
    }
    /// How far they've really gone for that sort of thing says more than one number for everything. With no such walks it's the number for everything.
    @Test func howFarIsWhatTheyReallyWentForIt() {
        var s = rider { $0.rules.longestWalk = 60 }; #expect(s.usual(for: view) == 60 && s.usual() == 60 && words.usual(for: view, s) == "Your usual"); #expect(words.willLookFor(.want(view), s) == "A view, up to 60 minutes by bike")
        went(&s, view, 52, day: 12); #expect(s.usual(for: view) == 60, "once is no habit")
        went(&s, want("the view at sunset", .place), 38, day: 13); #expect(s.usual(for: view) == 55, "the farthest of them, on the next step of the slider"); #expect(words.usual(for: view, s) == "Your usual for this" && words.willLookFor(.want(view), s) == "A view, up to 55 minutes by bike")
        #expect(s.usual(for: bread) == 60 && s.usual() == 60 && words.usual(for: nil, s) == "Your usual", "that says nothing about bread")
        // The slider ends at My kind of walk, so what they've gone before is never past that.
        for most in [40, 25] { s.rules.longestWalk = most; #expect(s.usual(for: view) == most && words.usual(for: view, s) == "Your usual" && words.willLookFor(.want(view), s) == "A view, up to \(most) minutes by bike") }; s.rules.longestWalk = 60
        s.look(for: .want(view, .tomorrow), now: at(9, day: 14), calendar: cal); #expect(s.limits.longestWalk == 55 && !s.ask!.isBoth, "and it's what the look goes by")
        s.look(for: .want(view, .tomorrow, within: 15), now: at(9, day: 14), calendar: cal); #expect(s.limits.longestWalk == 15, "their own number still wins")
        // On foot it's another matter, and so is what wasn't worth it.
        s.rules.pay = .foot; #expect(s.usual(for: view) == 60); s.rules.pay = .bike; went(&s, view, 90, day: 14, wasWorthIt: false); #expect(s.usual(for: view) == 55)
        for day in 15...17 { went(&s, view, 6, day: day) }; #expect(s.usual(for: view) == 10, "only the last three count, and a walk is ten minutes")
    }
    /// What's learned from walks is for whoever has signed in. For a guest it's the number they've set, and it says that it's our guess. A copy that can't sign anybody in has no guests.
    @MainActor @Test func aGuestIsGuessedForAndNotLearnedFrom() async {
        func says(_ s: Stall, _ most: Int, _ whose: String) { #expect(s.usual(for: view) == most && s.longest(.want(view)) == most && words.usual(for: view, s) == whose && words.willLookFor(.want(view), s) == "A view, up to \(most) minutes by bike", "\(words.willLookFor(.want(view), s)), \(words.usual(for: view, s))") }
        var s = rider { $0.rules.longestWalk = 60 }; went(&s, view, 52, day: 12); went(&s, view, 38, day: 13)
        #expect(!s.isGuest && s.mayGetToKnow); says(s, 55, "Your usual for this")
        // The same walks, in a copy where they could sign in and haven't.
        s.canSignIn = true; s.guestRules = true; #expect(s.isGuest && !s.mayGetToKnow); says(s, 60, "Our guess"); #expect(words.usual(for: nil, s) == "Our guess"); #expect(Tongue.$pretend.withValue(.spanish) { espanol.usual(for: view, s) } == "Lo que calculamos")
        var out = s; out.look(for: .want(view, .tomorrow), now: at(9, day: 14), calendar: cal); #expect(out.limits.longestWalk == 60); out.look(for: .want(view, .tomorrow, within: 120), now: at(9, day: 14), calendar: cal); #expect(out.limits.longestWalk == 120, "what they say counts the same")
        // And once they have.
        let keeper = PretendKeeper(); keeper.stall = s; #expect(await keeper.signIn() == nil); #expect(!keeper.stall.isGuest && keeper.stall.mayGetToKnow); says(keeper.stall, 55, "Your usual for this")
    }
    /// Nothing near, and "Look up to 55 minutes away" is the next tap. It's past what this look went for, and it goes for this walk too: a number of their own, or what they usually go for that, was less than My kind of walk and would have won.
    @Test func fartherIsForThisWalkToo() async {
        func after(_ what: Ask.What, _ s: Stall, _ minutes: Int, _ longest: Int, _ then: Ask.What) {
            var s = s; s.look(for: what.at(.tomorrow), now: at(9, day: 14), calendar: cal); #expect(s.farther == minutes, "\(String(describing: s.farther))"); guard let next = s.farther else { return }
            s.goFarther(to: next); #expect(s.rules.longestWalk == longest && s.limits.longestWalk == minutes && s.ask == then.at(.tomorrow), "\(String(describing: s.ask)), \(s.rules.longestWalk)")
        }
        var s = rider { $0.rules.longestWalk = 60 }; after(.minutes(20), s, 55, 60, .minutes(55)); after(.want(view, within: 20), s, 55, 60, .want(view, within: 55))
        after(.want(view), s, 75, 75, .want(view)); after(.minutes(60), s, 75, 75, .minutes(75)); after(.want(view, within: 60), s, 90, 90, .want(view, within: 90))
        went(&s, view, 52, day: 12); went(&s, view, 38, day: 13); after(.want(view), s, 70, 70, .want(view, within: 70))
        // Two hours is the end of it, and whoever has just said "Closer" isn't asked to go farther.
        after(.minutes(110), s, 120, 120, .minutes(120)); s = rider { $0.rules.longestWalk = 120 }; #expect(s.farther == nil); s.look(for: .minutes(120, .tomorrow), now: at(9), calendar: cal); #expect(s.farther == nil)
        s = rider(); _ = await ask(&s, [(Self.views, "Kite Hill", 60)], within: 80, when: .laterToday); #expect(s.farther == 115); s.better(.tooFar, now: at(9), calendar: cal); #expect(s.farther == nil)
    }
    /// On "When?" the slider ends at My kind of walk too. A number from before that was shorter comes down to it, and what they said nothing about stays so.
    @Test func whatTheySaidBeforeFitsOnTheSlider() {
        let s = rider(); #expect(s.asFarAsTheyGo(.minutes(60)) == .minutes(25) && s.asFarAsTheyGo(.want(view, within: 60)) == .want(view, within: 25))
        for what in [Ask.What.minutes(15), .minutes(25), .want(view, within: 15), .want(view)] { #expect(s.asFarAsTheyGo(what) == what) }
    }
    /// Whoever says nothing about what for gets what gets them out, as far as they usually go.
    @Test func whatForIsWhatGetsThemOut() async {
        var s = rider(); #expect(words.willLookFor(.usual(s.rules), s) == "Somewhere good, up to 25 minutes by bike" && s.longest(.usual(s.rules)) == 25)
        await s.ask(.minutes(120, .tomorrow), Around(town: Town(by(.bike, [("dumplings", "Lucky Fold", 80)])))); #expect(s.current?.want == dumplings && s.current?.gives == nil && up(s).allSatisfy { $0.gives == nil })
    }

    // MARK: In their words

    /// Somebody typed "live music", and the button said "A small stage". That's what the first place for it is called on the list, and it's what a map is asked for. Whoever reads the board has typed something else.
    @Test func theQuestionIsInTheirWords() async throws {
        let music = try #require(Joy("Live music", Joy.known("Live music")!)); let s = somebody([dumplings]) { $0.enjoy(music, music.kinds) }, stage = try #require(s.wants.first { $0.words == "a small stage" })
        func says(_ what: Ask.What, _ name: String, _ s: Stall) { #expect(what.words?.capitalizedFirst == name && words.willLookFor(what, s) == "\(name), up to 25 minutes" && words.asked(what, .foot) == name, "\(words.willLookFor(what, s))") }
        let typed = Ask.What.typed("Live music", for: stage); #expect(typed.want == stage); says(typed, "Live music", s)
        // One they've tapped, or typed by its own name, is called that.
        says(.want(stage), "A small stage", s); says(.typed("A small stage", for: stage), "A small stage", s); #expect(Ask.What.typed("A small stage ", for: stage) == .want(stage))
        // What isn't on the list has no other name, and "Climbing" on it is what they typed.
        let hammock = want("a hammock", .place); #expect(Ask.What.typed("A hammock", for: hammock, within: 40) == .want(hammock, within: 40)); says(.typed("a hammock", for: hammock), "A hammock", s)
        let whole = try #require(s.listed("live music")); #expect(whole.isWhole && Ask.What.typed("live music", for: whole) == .want(whole))
        // The first of two is what's looked for now.
        #expect(Ask.What.typed("live music and then dumplings", for: stage).words == "live music")
    }
    /// It stays so until there's an answer, whatever becomes of the question on the way. What's looked for, and what's on the list, is what it was.
    @Test func theirWordsStayWithTheQuestion() async throws {
        let music = try #require(Joy("Live music", Joy.known("Live music")!)), town = Town([("live music venue", "Small Hours", 12), ("live music venue", "The Cellar", 20), ("dumplings", "Lucky Fold", 9)])
        var s = somebody([dumplings]) { $0.enjoy(music, music.kinds) }; let list = s.wants, stage = try #require(list.first { $0.words == "a small stage" }), what = Ask.What.typed("live music", for: stage, within: 40); var plain = s
        await s.ask(what.at(.tomorrow), Around(town: town)); await plain.ask(.want(stage, .tomorrow, within: 40), Around(town: town))
        #expect(s.ask?.what == what && words.title(of: s) == "Live music, up to 40 minutes, tomorrow" && words.title(of: plain) == "A small stage, up to 40 minutes, tomorrow", "\(words.title(of: s))")
        #expect(!up(s).isEmpty && Set(up(s).map(\.spot.name)) == Set(up(plain).map(\.spot.name)) && up(s).allSatisfy { $0.want == stage } && s.wants == list, "\(up(s).map(\.spot.name)), \(up(plain).map(\.spot.name))")
        #expect(what.within(20).words == "live music" && what.within(20).minutes == 20)
        // Saved and opened again. A file from before has none, and then it's the one from the list.
        let file = try JSONEncoder().encode(s.ask), old = try JSONEncoder().encode(plain.ask); #expect(try JSONDecoder().decode(Ask.self, from: file) == s.ask); #expect(!String(decoding: old, as: UTF8.self).contains("said")); #expect(try JSONDecoder().decode(Ask.self, from: old).what.words == "a small stage")
        // Closer is for the same thing.
        var nearer = s; nearer.better(.tooFar, now: at(9), calendar: cal); #expect(nearer.ask?.what.words == "live music" && nearer.ask?.what.minutes != 40, "\(String(describing: nearer.ask))")
        // Somebody has read it in the meantime.
        var read = s; read.read(.init(id: stage.id, wish: try #require(Wish("live music", .place)), goal: .joy), as: Meaning(places: [.park])); #expect(read.ask?.what.words == "live music" && read.ask?.want?.search == Venue.park.search)
        // In another language the thing on the list has another name, and their words are still theirs.
        Tongue.$pretend.withValue(.spanish) {
            var es = s; es.speak(.spanish); #expect(es.ask?.want?.words == "un escenario peque\u{00F1}o" && es.ask?.what.words == "live music")
            let stage = es.wants.first { $0.id == stage.id }!, here = Ask.What.typed("M\u{00FA}sica en vivo", for: stage)
            #expect(espanol.willLookFor(here, es) == "M\u{00FA}sica en vivo, hasta 25 minutos" && espanol.willLookFor(.want(stage), es) == "Un escenario peque\u{00F1}o, hasta 25 minutos", "\(espanol.willLookFor(here, es))")
        }
    }

    // MARK: Three, and honest ones

    private func ask(_ s: inout Stall, _ shops: [(search: String, name: String, minutes: Int)], within most: Int? = 120, _ way: Way = .bike, when: Ask.When = .tomorrow) async -> Around {
        let around = Around(town: Town(by(way, shops))); await s.ask(.want(view, when, within: most), around); return around
    }
    @Test func threeThatAreBothNeedNothingElse() async {
        var s = rider(); _ = await ask(&s, [(Self.views, "Kite Hill", 30), (Self.views, "Heron Park", 60), (Self.views, "Kite Steps", 100), (Self.views, "Too Far", 130), (Self.water, "Heron Pond", 20)])
        #expect(Set(up(s).map(\.spot.name)) == ["Kite Hill", "Heron Park", "Kite Steps"] && gives(s) == [nil, nil, nil], "\(up(s).map(\.spot.name))")
    }
    /// What's both comes first. Then the same a little farther, and something else that's no farther than they said.
    @Test func theNextBestSaysWhichHalfItGivesUp() async {
        var s = rider(); _ = await ask(&s, [(Self.views, "Kite Hill", 30), (Self.views, "Heron Park", 60), (Self.views, "Far Hill", 132), (Self.water, "Heron Pond", 20)])
        #expect(up(s).last?.spot.name == "Far Hill" && gives(s) == [nil, nil, "12 minutes farther."], "\(up(s).map(\.spot.name))")
        s = rider(); _ = await ask(&s, [(Self.views, "Kite Hill", 30), (Self.views, "Far Hill", 132), (Self.water, "Heron Pond", 20)])
        #expect(up(s).map(\.spot.name) == ["Kite Hill", "Far Hill", "Heron Pond"] && gives(s) == [nil, "12 minutes farther.", "Not a view, but by bike and within 120."], "\(up(s).map(\.spot.name)), \(gives(s))")
        #expect(s.current?.miss == nil && line(s) == nil && s.current?.gives == nil, "what leads is what they asked for")
        #expect(Tongue.$pretend.withValue(.spanish) { gives(s, espanol) } == [nil, "12 minutos m\u{00E1}s lejos.", "En vez de a view, pero en bici y a no m\u{00E1}s de 120."])
        // Nothing much farther than they said is any use, and then it's two of something else.
        s = rider(); _ = await ask(&s, [(Self.views, "Kite Hill", 30), (Self.views, "Far Hill", 152), (Self.water, "Heron Pond", 20), (Self.trail, "Fern Trail", 40)])
        #expect(up(s).first?.spot.name == "Kite Hill" && Set(up(s).dropFirst().map(\.spot.name)) == ["Heron Pond", "Fern Trail"] && gives(s).dropFirst().allSatisfy { $0 == "Not a view, but by bike and within 120." }, "\(up(s).map(\.spot.name))")
    }
    @Test func onFootItSaysMinutesAndOneIsOne() {
        func says(_ half: Half, _ way: Way) -> String? { var o = outing(); o.spot.way = way; o.gives = half; return words.apart(o, limit: 25) }
        #expect(says(.far(by: 1), .foot) == "One minute farther." && says(.far(by: 5), .run) == "5 minutes farther.")
        #expect(says(.other(than: "dumplings", within: 25), .foot) == "Not dumplings, but within 25 minutes." && says(.other(than: "a view", within: 40), .run) == "Not a view, but a run within 40.")
        #expect(says(.other(than: nil, within: 25), .foot) == "Something else, within 25 minutes." && says(.other(than: nil, within: 25), .bike) == "Something else, by bike and within 25." && says(.other(than: nil, within: 25), .run) == "Something else, a run within 25.")
        var o = outing(minutes: 30); #expect(words.apart(o, limit: 25) == "Farther than your 25 minutes."); o.spot.minutes = 25; #expect(words.apart(o, limit: 25) == nil)
    }
    /// With nothing that's both the board is as full, and nothing on it passes for what they asked for. Two hours by bike isn't close by either.
    @Test func withNothingThatIsBothItSaysSo() async throws {
        var s = rider(); _ = await ask(&s, [(Self.views, "Far Hill", 132), (Self.water, "Heron Pond", 20), (Self.trail, "Fern Trail", 40)])
        #expect(up(s).count == 3 && Set(gives(s)) == ["12 minutes farther.", "Not a view, but by bike and within 120."] && gives(s)[0]?.hasPrefix("Not a view") == true, "\(gives(s))")
        let lead = try #require(s.current); #expect(line(s) == "No view within 120 minutes. This is the next best thing." && words.inShort(lead) == "The next best thing.", "\(line(s) ?? "")")
        s = rider(); _ = await ask(&s, [(Self.views, "Far Hill", 132)]); #expect(up(s).map(\.spot.name) == ["Far Hill"] && gives(s) == ["12 minutes farther."] && line(s) == "Nothing within 120 minutes. This is the closest.")
    }
    /// Whoever has said one of the two hears nothing about halves, and nobody is sent past forty minutes for it.
    @Test func oneHalfGivesNothingUp() async {
        var s = rider { $0.rules.longestWalk = 40 }; _ = await ask(&s, [(Self.views, "Kite Hill", 30), (Self.views, "Far Hill", 45), (Self.water, "Heron Pond", 20)], within: nil)
        #expect(up(s).map(\.spot.name) == ["Kite Hill"] && gives(s) == [nil], "\(up(s).map(\.spot.name))")
    }
    /// The next best are asked when they're open like any other. One that nobody knows about doesn't go up.
    @Test func theNextBestAreOpenToo() async {
        let soup = Kind.noodles.standIn!.lookup.query
        func look(_ rest: Bool) async -> Stall {
            var s = somebody([bread]); let town = Town(by(.foot, [("dumplings", "Lucky Fold", 14), ("dumplings", "The Kettle", 30), (soup, "Corner Market", 12)]))
            await s.ask(.want(dumplings, .tomorrow, within: 25), Around(town: town, helper: Helper(["Lucky Fold": usualHours(.dumplings, from: PlaceCard.Day(of: at(9), cal.timeZone))], theRestIsOpen: rest))); return s
        }
        let open = await look(true), silent = await look(false)
        #expect(Set(up(open).map(\.spot.name)) == ["Lucky Fold", "The Kettle", "Corner Market"] && gives(open).first == .some(nil) && gives(open).contains("5 minutes farther."), "\(up(open).map(\.spot.name))"); #expect(up(silent).map(\.spot.name) == ["Lucky Fold"])
    }

    // MARK: Far

    /// A map has room for so many, and asked for thirty kilometers around it names what everybody knows there. What's down the road is asked about by itself.
    @Test func farDoesntHideWhatIsNear() async {
        let far = (0..<30).map { (search: Self.views, name: "Hill \($0)", minutes: 90 + $0) }, town = Town(by(.bike, far + [(Self.views, "Kite Hill", 12)]), atMost: 25); var s = rider()
        let asked = await s.ask(.want(view, .tomorrow, within: 120), Around(town: town)); #expect(asked <= Look.most - Look.forecast - Look.streets, "\(asked)")
        #expect(up(s).contains { $0.minutes == 12 } && up(s).contains { $0.minutes > 85 } && up(s).allSatisfy { $0.minutes <= 120 }, "\(up(s).map(\.minutes))")
        // Nobody who stays closer is asked about twice.
        let near = Town(by(.bike, far + [(Self.views, "Kite Hill", 12)]), atMost: 25); s = rider(); await s.ask(.want(view, .tomorrow, within: 30), Around(town: near)); #expect(near.questions.count { $0.hasPrefix("\(Self.views),") } == 1)
    }
    /// One of three is about as far as they said, for whoever goes far.
    @Test func oneOfThreeIsFar() {
        func picked(_ minutes: [Double], _ longest: Int) -> [Double] { Reach.pick(minutes.map { $0 * Way.bike.metersPerMinute }, longest: longest, .bike).map { minutes[$0] } }
        #expect(picked([5, 12, 20, 30, 60, 105, 118], 120) == [12, 60, 105]); #expect(picked([5, 12, 20, 30], 40) == [12, 20, 5], "up to forty it's as it was"); #expect(picked([105], 120) == [105])
    }
    /// The way there, the time there and the way back all have to fit before they want to be home.
    @Test func itIsHomeInTimeOrItIsntUp() async throws {
        let shops = by(.bike, [(Self.views, "Kite Hill", 105), (Self.water, "Heron Pond", 20)]); var s = rider { $0.rules.out = 9 * 60...13 * 60 }
        await s.ask(.want(view, .tomorrow, within: 120), Around(town: Town(shops))); let o = try #require(s.current); #expect(o.spot.name == "Kite Hill" && o.leave == at(9, day: 13) && o.home == at(12, 50, day: 13), "\(o.leave) to \(o.home)")
        s = rider { $0.rules.out = 9 * 60...12 * 60 }; await s.ask(.want(view, .tomorrow, within: 120), Around(town: Town(shops))); #expect(up(s).allSatisfy { $0.spot.name == "Heron Pond" } && s.current != nil, "\(up(s).map(\.spot.name))")
    }
    /// Home after dark is only for whoever has said that it's fine. By bike it's said that it takes lights.
    @Test func inTheDarkItSaysLights() async throws {
        let around = Around(town: Town(by(.bike, [(Kind.dumplings.standIn!.lookup.query, "Lucky Fold", 85)])), now: at(16)); var s = rider(); await s.ask(.want(dumplings, .tonight, within: 90), around)
        #expect(s.current?.dark != true, "\(String(describing: s.current?.leave))"); s = rider { $0.rules.afterDark = true; $0.rules.latestHour = 23 }; await s.ask(.want(dumplings, .tonight, within: 90), around)
        var o = try #require(s.current); #expect(o.dark == true && words.facts(o, now: at(16)).contains("Bring your bike lights.") && words.facts(o, now: at(16)).contains { $0.hasSuffix(", after dark.") }, "\(words.facts(o, now: at(16)))")
        o.spot.way = .foot; #expect(!words.facts(o, now: at(16)).contains("Bring your bike lights.")); o.spot.way = .bike; o.dark = false; #expect(!words.facts(o, now: at(16)).contains("Bring your bike lights."))
    }

    // MARK: Wherever it goes

    /// "None of these", and both are still what they want.
    @Test func bothAreStillThereAfterANo() async {
        func asked() async -> Stall { var s = rider(); _ = await ask(&s, [(Self.views, "Kite Hill", 60)], when: .laterToday); return s }
        var s = await asked(); s.better(.tooFar, now: at(9), calendar: cal); #expect(s.ask == .want(view, .laterToday, within: 59) && s.limits.longestWalk == 59)
        s = await asked(); s.better(.badTime, now: at(9), calendar: cal); #expect(s.ask == .want(view, .tomorrow, within: 120)); s = await asked(); s.better(.notInTheMood, now: at(9), calendar: cal); #expect(s.ask == .want(view, .laterToday, within: 120) && s.limits.longestWalk == 120)
        // There's only one of that, so it's anything else, and still as far as they said.
        let one = want("The Kettle", .place); #expect(one.isOnePlace); s = rider(); await s.ask(.want(one, .laterToday, within: 60), Around(town: Town(by(.bike, [(query(for: "The Kettle"), "The Kettle", 45)])))); s.better(.notInTheMood, now: at(9), calendar: cal); #expect(s.ask == .minutes(60, .laterToday))
        s = await asked(); #expect(s.instead(.want(bread, within: 30), now: at(9), calendar: cal) == .want(bread, .laterToday, within: 30))
    }
    /// The one on their list goes with what's been learned about it, somebody who reads their words changes only what for, and another language changes only the words.
    @Test func whateverHappensToTheWordsTheMinutesStay() {
        var s = rider([dumplings]); s.look(for: .want(want("Dumplings"), .tomorrow, within: 60), now: at(9), calendar: cal); #expect(s.ask == .want(dumplings, .tomorrow, within: 60))
        s.speak(.spanish); #expect(s.ask?.what.minutes == 60); s.speak(.english)
        let odd = want("something weird", .place); s.look(for: .want(odd, .tomorrow, within: 60), now: at(9), calendar: cal)
        guard let one = s.unread().first(where: { $0.id == odd.id }) else { Issue.record("nobody has to read that"); return }
        s.read(one, as: Meaning(places: [])); #expect(s.ask?.what.minutes == 60 && s.ask?.want?.id == odd.id)
    }
    /// What's asked of DeepSeek has kinds and words from a list in it, and never a number of minutes. Saying both changes nothing about that.
    @Test func nobodyElseHearsHowFar() async throws {
        func note(_ most: Int?) async throws -> Data {
            var s = rider { $0.getsHelp = true }, note: Data?; _ = await s.ask(.want(view, .tomorrow, within: most), Around(town: Town(by(.bike, [(Self.views, "Kite Hill", 20), (Self.views, "Heron Park", 24)]))), advice: { note = try? JSONEncoder().encode($0); return Advice(order: [], because: []) }); return try #require(note)
        }
        let both = String(decoding: try await note(117), as: UTF8.self); #expect(!both.contains("117") && !both.contains("Kite Hill"))
        let one = try JSONSerialization.jsonObject(with: try await note(117)) as? NSDictionary, other = try JSONSerialization.jsonObject(with: try await note(nil)) as? NSDictionary; #expect(one != nil && one == other)
    }
    /// "Get me moving" with a view in it, as this version saves it.
    @Test func bothAreSaved() throws {
        for ask in [Ask.want(view, .tomorrow, within: 120), .want(view, .now), .want(view), .minutes(25, .tonight)] { #expect(try JSONDecoder().decode(Ask.self, from: JSONEncoder().encode(ask)) == ask) }
        var o = outing(); o.gives = .other(than: "a view", within: 120); #expect(try JSONDecoder().decode(Outing.self, from: JSONEncoder().encode(o)).gives == o.gives)
    }
    /// Somebody updates while something they asked for is up. The file is from the build that's on phones now, and it knows one half.
    @Test func whatWasAskedBeforeStillOpens() throws {
        let data = try Data(contentsOf: repo.appending(path: "ios/SweetWalkKit/Tests/Fixtures/stall-202612271442.json")), all = try JSONDecoder().decode(KeepTests.Left.self, from: data).stalls.filter { $0.ask != nil }, named = all.filter { $0.ask?.want != nil }
        #expect(!named.isEmpty && named.count < all.count)
        for s in named { #expect(s.ask?.what.minutes == nil && s.ask?.isBoth == false && s.limits.longestWalk <= s.rules.longestWalk && !words.title(of: s).contains("up to"), "\(s.ask!)") }
        for s in all where s.ask?.want == nil { #expect(s.ask?.what.minutes != nil) }
    }
}
