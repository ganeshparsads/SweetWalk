import Foundation
import Testing
@testable import SweetWalkCore

/// What phone and helper say to each other about places. `shared/cards.json` decides, and both sides are held to it.
struct CardTests {
    static var file: [String: Any] { try! JSONSerialization.jsonObject(with: Data(contentsOf: repo.appending(path: "shared/cards.json"))) as! [String: Any] }
    static func bytes(_ json: Any) -> Data { try! JSONSerialization.data(withJSONObject: json, options: [.sortedKeys, .withoutEscapingSlashes, .fragmentsAllowed]) }
    private static func text(_ data: Data) -> String { String(decoding: data, as: UTF8.self) }
    private static var asks: [[String: Any]] { file["asks"] as! [[String: Any]] }
    private static var answers: [[String: Any]] { (file["answers"] as! [[String: Any]]).map { $0["answer"] as! [String: Any] } }
    private static let day = PlaceCard.Day("2026-12-27")!
    /// Whoever asked for these cards asked about that many places.
    private static func ask(_ places: Int = 4) -> CardAsk { CardAsk((0..<places).map { spot("Place \($0)") }, day: day)! }
    static func cards(_ answer: Any, places: Int = 4) throws -> [PlaceCard?] { try RunnerJSON.decoder.decode(CardNews.self, from: bytes(answer)).cards(for: ask(places)) }
    /// One card, with only this in it.
    static func card(_ some: [String: Any]) throws -> PlaceCard? { try cards(["cards": [["read": "2026-12-27"].merging(some) { $1 }]], places: 1)[0] }

    // MARK: What's asked

    /// The map knows a place to the meter, and its website with whatever hangs on it. The ask has less.
    @Test func everyAskIsTheOneInTheFile() throws {
        let at: [String: Dot] = ["Lucky Fold": Dot(45.5231, -122.6765), "The Kettle": Dot(45.5199, -122.6741), "Crumb & Sons": Dot(45.5311, -122.6839), "Slow Pour": Dot(45.5164, -122.6803)]
        for ask in Self.asks {
            let spots = (ask["places"] as! [[String: String]]).map { place in
                let name = place["name"]!, dot = at[name]!
                return Spot(name: name, latitude: dot.latitude, longitude: dot.longitude, minutes: 9, site: place["site"].map { "\($0)?utm_source=map&for=dumplings#top" }, address: "1 Kite Hill")
            }
            let made = try #require(CardAsk(spots, day: .init(of: Self.now("2026-12-27T19:10"), cal.timeZone)))
            #expect(Self.text(try RunnerJSON.encoder.encode(RunnerAsk.cards(made))) == Self.text(Self.bytes(ask)))
            #expect(try RunnerJSON.decoder.decode(RunnerAsk.self, from: Self.bytes(ask)) == .cards(made))
        }
    }
    @Test func anythingElseIsRefused() throws {
        let refused = Self.file["refused"] as! [[String: Any]]; #expect(refused.count >= 8)
        for bad in refused { #expect(throws: (any Error).self, "\(bad["why"]!)") { try RunnerJSON.decoder.decode(RunnerAsk.self, from: Self.bytes(bad["ask"]!)) } }
        var more = Self.asks[0]; more["trip"] = UUID().uuidString
        #expect(throws: (any Error).self, "whose it is") { try RunnerJSON.decoder.decode(RunnerAsk.self, from: Self.bytes(more)) }
    }
    /// The whole of what the helper learns before there's a suggestion. Another field has to be a decision, so it has to be made here too.
    @Test func theHelperLearnsNothingElse() throws {
        let ask = try #require(CardAsk([spot(site: "https://luckyfold.example/menu")], day: Self.day)), sent = try #require(JSONSerialization.jsonObject(with: RunnerJSON.encoder.encode(RunnerAsk.cards(ask))) as? [String: Any])
        #expect(Set(sent.keys) == ["v", "do", "day", "places"]); #expect(Set((sent["places"] as! [[String: Any]])[0].keys) == ["name", "site", "area"])
    }
    @Test func aWebsiteIsGivenWithoutWhatHangsOnIt() {
        func site(_ site: String?) -> String? { RunnerAsk.Trip.Place(toRead: spot(site: site))?.site }
        #expect(site("https://luckyfold.example/menu?guest=Sam#lunch") == "https://luckyfold.example/menu"); #expect(site("https://luckyfold.example#lunch") == "https://luckyfold.example/")
        #expect(site("luckyfold.example") == "https://luckyfold.example/"); #expect(site("http://luckyfold.example/") == "http://luckyfold.example/")
        for not in [nil, "", "file:///etc/passwd", "mailto:sam@luckyfold.example", "https://sam:secret@luckyfold.example/", "https://luckyfold.example:8080/", "https://luckyfold/", "https://luckyfold.example/" + String(repeating: "a", count: 300),
                    // The helper can't read these at all, and then it answers nothing about the places beside it either.
                    "https://lucky%20fold.example/", "https://lucky%3Cfold.example/", "https://1.2.3.256/", "https://luckyfold.123/"] { #expect(site(not) == nil, "\(not ?? "nothing")") }
        #expect(site("https://slow-pour.cafe.example/") == "https://slow-pour.cafe.example/"); #expect(site("https://xn--caf-dma.example/")?.hasSuffix(".example/") == true, "a name with an accent is one like any other")
    }
    @Test func itsNameFitsOnALineAndNamelessPlacesArentAskedAbout() {
        #expect(RunnerAsk.Trip.Place(toRead: spot("  Lucky\n Fold "))?.name == "Lucky Fold"); #expect(RunnerAsk.Trip.Place(toRead: spot("Lucky\u{7}Fold\u{0}"))?.name == "Lucky Fold"); #expect(CardAsk([spot(" ")], day: Self.day) == nil); #expect(CardAsk([], day: Self.day) == nil)
        #expect(RunnerAsk.Trip.Place(toRead: spot(String(repeating: "Fold ", count: 20)))?.name.count == 60)
    }
    /// Every ask is sealed at the same length, so even eight of the longest have to fit. What doesn't is left for another time.
    @Test func eightAtMostAndNeverMoreThanFits() throws {
        #expect(CardAsk((0..<9).map { spot("Place \($0)") }, day: Self.day)?.places.count == 8)
        let long = (0..<8).map { i in spot("\(i) " + String(repeating: "饺", count: 58), site: "https://luckyfold.example/" + String(repeating: "a", count: 270)) }, ask = try #require(CardAsk(long, day: Self.day))
        #expect(3...7 ~= ask.places.count); #expect(try RunnerJSON.encoder.encode(RunnerAsk.cards(ask)).count < 3072 - 130)
    }

    // MARK: What's answered

    /// Every word of the answers in the file, written the way the helper would again.
    @Test func everyAnswerIsUnderstood() throws {
        func told(_ card: PlaceCard) throws -> [String: Any] {
            var all: [String: Any] = ["read": card.read.text]
            if let hours = card.hours { all["hours"] = ["by": hours.by.rawValue, "open": hours.open.map { [$0.lowerBound.text, $0.upperBound.text] }] as [String: Any] }
            if let menu = card.menu { all["menu"] = (menu.isWhole ? ["whole": true] : [:]).merging(["all": menu.all.map { dish in ["name": dish.name, "in": dish.section as Any?, "cents": dish.cents as Any?].compactMapValues(\.self) }] as [String: Any]) { $1 } }
            if let on = card.on {
                let shows = on.all.map { show in ["name": show.name, "starts": show.isAllDay ? show.starts.day.text : show.starts.text, "ends": show.ends?.text as Any?, "cents": show.cents as Any?, "url": show.url as Any?, "allDay": show.isAllDay ? true : nil, "state": show.isOut ? "out" : nil].compactMapValues(\.self) }
                all["on"] = (on.isWhole ? ["whole": true] : [:]).merging(["by": on.by.rawValue, "all": shows] as [String: Any]) { $1 }
            }
            if let still = card.still { all["still"] = ["is": still.state.rawValue, "by": still.by.rawValue, "at": still.spots.map { $0.map { String(format: "%.4f,%.4f", $0.latitude, $0.longitude) } } as Any?].compactMapValues(\.self) }
            if let call = card.call { all["call"] = ["by": call.by.rawValue, "number": call.number.parts, "texts": call.texts as Any?].compactMapValues(\.self) }
            if !card.ways.isEmpty { all["ways"] = try JSONSerialization.jsonObject(with: RunnerJSON.encoder.encode(card.ways)) }
            return all
        }
        for answer in Self.answers {
            let file = answer["cards"] as! [Any], news = try RunnerJSON.decoder.decode(CardNews.self, from: Self.bytes(answer)), cards = news.cards(for: Self.ask(file.count))
            #expect(news.isMore == (answer["more"] != nil))
            for (card, one) in zip(cards, file) {
                // A null says that nobody publishes anything, unless they're still at it.
                guard let one = one as? [String: Any] else { #expect(card == (news.isMore ? nil : PlaceCard(day: Self.day))); continue }
                // Whether it's sold out or called off is all the same to somebody who can't get in.
                let said = Self.text(Self.bytes(one)).replacing("\"state\":\"sold\"", with: "\"state\":\"out\"").replacing("\"state\":\"off\"", with: "\"state\":\"out\"")
                #expect(Self.text(Self.bytes(try told(#require(card)))) == said)
            }
        }
        #expect(Self.answers.count == 6)
    }
    /// The helper only knows to about a kilometer where a place is. So it says where the closed one was, and only the phone can tell whether that's this one.
    @Test func whatHasClosedIsTheOneAtThatSpot() throws {
        let cases = (Self.file["stays"] as! [String: Any])["cases"] as! [[String: Any]]; #expect(cases.count >= 11)
        for one in cases {
            let at = (one["spot"] as! String).split(separator: ",").map { Double($0)! }, said = Self.answers[one["answer"] as! Int], card = try #require(try Self.cards(said, places: (said["cards"] as! [Any]).count)[one["card"] as! Int]).at(Dot(at[0], at[1])), state = one["is"] as? String
            #expect(card.still?.state.rawValue == state && card.still?.spots == nil, "\(one)"); #expect(card.isGone == (state == "gone"), "\(one)")
            #expect((card.doors(cal.timeZone)?.at(Self.now("2026-12-27T19:10")) == .shut) == (state == "away" || card.hours?.open.isEmpty == true), "closed for now is shut today: \(one)")
        }
        // Until somebody has compared the two, nobody says that it's gone.
        let list: [String: Any] = ["is": "gone", "by": "Overture", "at": ["45.5204,-122.6702"]]; #expect(try Self.card(["still": list])?.isGone == false)
        // Whatever isn't the way it's written down says nothing, and costs nothing else on the card.
        for bad in [["is": "shut", "by": "site"], ["is": "gone", "by": "map"], ["is": "gone", "by": "Overture"], ["is": "gone", "by": "Overture", "at": [String]()], ["is": "gone", "by": "Overture", "at": ["here"]], ["is": "gone", "by": "Overture", "at": ["95.0,-122.6702"]], ["is": "away", "by": "site"], "gone", 1] as [Any] {
            let card = try #require(try Self.card(["still": bad, "hours": ["by": "site", "open": [["2026-12-27T11:00", "2026-12-27T21:30"]]]])); #expect(card.still == nil && card.hours != nil, "\(bad)")
        }
    }
    private static func now(_ text: String, _ zone: TimeZone = cal.timeZone) -> Date { PlaceCard.Time(text)!.moments(zone).lowerBound }
    @Test func whatACardMeansComesOutTheSame() throws {
        let holds = Self.file["holds"] as! [String: Any], cases = holds["cases"] as! [[String: Any]], cards = try Self.cards(Self.answers[0]); #expect(cases.count >= 10)
        for zone in ["America/Los_Angeles", "America/New_York", "UTC"].map({ TimeZone(identifier: $0)! }) {
            for one in cases {
                let stay = (one["stay"] as? Double).map { $0 * 60 } ?? Outing.stay, opening = cards[one["card"] as! Int]?.doors(zone)?.at(Self.now(one["arrive"] as! String, zone), for: stay)
                let open = one["open"] as? Bool, until = (one["until"] as? String).map { Self.now($0, zone) }
                #expect(opening == open.map { $0 ? .open(until: until!) : .shut }, "\(one)")
            }
        }
    }
    @Test func nothingOverTheLimitIsTaken() throws {
        let limits = Self.file["limits"] as! [String: Int], most = PlaceCard.Most.self
        #expect(limits == ["places": most.places, "days": most.days, "stretches": most.stretches, "dishes": most.dishes, "shows": most.shows, "ways": most.ways, "name": most.name, "url": most.url])
        // 33 stretches are hours nobody can go by. With one of them left out it would be shut on a day when it's open.
        func hours(_ n: Int) -> [String: Any] { ["hours": ["by": "site", "open": (0..<n).map { i in let h = String(format: "%02d", i % 6 * 3); return ["2026-12-\(27 + i / 6 % 5)T\(h):00", "2026-12-\(27 + i / 6 % 5)T\(h):30"] }]] }
        #expect(try Self.card(hours(28))?.hours?.open.count == 28); #expect(try Self.card(hours(33))?.hours == nil)
        func menu(_ n: Int) -> [String: Any] { ["menu": ["whole": true, "all": (0..<n).map { ["name": "Dish number \($0)"] }]] }
        let sixty = try #require(try Self.card(menu(60))?.menu), more = try #require(try Self.card(menu(61))?.menu)
        #expect(sixty.all.count == 60 && sixty.isWhole); #expect(more.all.count == 60 && !more.isWhole, "nobody can say any more that it was all of it")
        func on(_ n: Int) -> [String: Any] { ["on": ["whole": true, "by": "site", "all": (0..<n).map { ["name": "Show number \($0)", "starts": "2026-12-28T20:00"] }]] }
        let twenty = try #require(try Self.card(on(20))?.on), over = try #require(try Self.card(on(21))?.on)
        #expect(twenty.all.count == 20 && twenty.isWhole); #expect(over.all.count == 20 && !over.isWhole)
        #expect(try Self.card(["ways": (0..<5).map { ["to": "order", "url": "https://luckyfold.example/\($0)"] }])?.ways.count == 4)
        let long = String(repeating: "a", count: 61), far = "https://luckyfold.example/" + String(repeating: "a", count: 275)
        #expect(try Self.card(["menu": ["whole": true, "all": [["name": long], ["name": "Soup"]]]])?.menu == .init(isWhole: false, all: [.init(name: "Soup")]))
        #expect(try Self.card(["ways": [["to": "order", "url": far]]])?.ways == []); #expect(try Self.card(["on": ["by": "site", "all": [["name": "Jo", "starts": "2026-12-28T20:00", "url": far]]]])?.on?.all.first?.url == nil)
        // Eight cards for eight places, and not a card for somebody else's.
        #expect(try Self.cards(["cards": [NSNull(), NSNull()]], places: 1) == [nil])
    }

    // MARK: A stranger's answer

    /// Hours either add up or nobody knows them. Half of them would say that it's shut when it's open.
    @Test func hoursThatDontAddUpSayNothing() throws {
        let good = [["2026-12-27T11:00", "2026-12-27T21:30"], ["2026-12-28T11:00", "2026-12-28T21:30"]]
        #expect(try Self.card(["hours": ["by": "site", "open": good]])?.hours?.open.count == 2)
        for (why, bad) in [
            "ends before it begins": ["2026-12-29T11:00", "2026-12-29T09:00"], "ends as it begins": ["2026-12-29T11:00", "2026-12-29T11:00"], "runs into the one before": ["2026-12-28T21:00", "2026-12-28T23:00"], "touches the one before": ["2026-12-28T21:30", "2026-12-28T23:00"],
            "comes before the one before": ["2026-12-27T08:00", "2026-12-27T09:00"], "no such day": ["2026-12-32T11:00", "2026-12-32T21:00"], "a day that isn't one": ["2026-02-30T11:00", "2026-02-30T21:00"], "no such hour": ["2026-12-29T11:00", "2026-12-29T24:30"], "with a zone": ["2026-12-29T11:00Z", "2026-12-29T21:00Z"],
            "last week": ["2026-12-20T11:00", "2026-12-20T21:00"], "in a month": ["2027-01-27T11:00", "2027-01-27T21:00"], "only a beginning": ["2026-12-29T11:00"], "three times": ["2026-12-29T11:00", "2026-12-29T12:00", "2026-12-29T13:00"], "words": ["noon", "late"], "other digits": ["２０２６-12-29T11:00", "2026-12-29T21:00"],
        ] { #expect(try Self.card(["hours": ["by": "site", "open": good + [bad]]])?.hours == nil, "\(why)") }
        for by in ["Ticketmaster", "a friend", ""] { #expect(try Self.card(["hours": ["by": by, "open": good]])?.hours == nil, "\(by)") }
        #expect(try Self.card(["hours": ["by": "map", "open": []]])?.hours?.open.isEmpty == true, "shut on all of these days, and that's something else")
        // A place that never shuts is one long stretch, and one that opened last night is still open.
        #expect(try Self.card(["hours": ["by": "map", "open": [["2026-12-26T17:00", "2026-12-27T02:00"], ["2026-12-28T00:00", "2027-01-04T00:00"]]]])?.hours?.open.count == 2)
    }
    @Test func whatCantGoOnABoardIsLeftOut() throws {
        for bad in ["Pork\ndumplings", "Pork\u{2028}dumplings", "<b>Pork dumplings</b>", "Fish &amp; chips", "Call 555-0134 to order", "luckyfold.example/menu", "", "   ", "$$$", "\u{200B}"] {
            let menu = try #require(try Self.card(["menu": ["whole": true, "all": [["name": bad], ["name": "Soup"]]]])?.menu)
            #expect(menu.all.map(\.name) == ["Soup"], "\(bad)"); #expect(!menu.isWhole, "something's on it that nobody can read: \(bad)")
            #expect(try Self.card(["on": ["whole": true, "by": "site", "all": [["name": bad, "starts": "2026-12-28T20:00"]]]])?.on == .init(by: .site, isWhole: false, all: []), "\(bad)")
        }
        #expect(try Self.card(["menu": ["all": [["name": "  Pork\u{00A0}dump\u{200B}lings ", "in": "Small  plates"]]]])?.menu?.all == [.init(name: "Pork dumplings", section: "Small plates")])
        // A price that can't be one goes, and the dish stays.
        for cents in [0, -950, 100_000] { #expect(try Self.card(["menu": ["all": [["name": "Soup", "cents": cents]]]])?.menu?.all == [.init(name: "Soup")], "\(cents)") }
        // One that isn't a number means that nobody can read that line at all.
        #expect(try Self.card(["menu": ["whole": true, "all": [["name": "Soup", "cents": "free"], ["name": "Tea"], 5]]])?.menu == .init(isWhole: false, all: [.init(name: "Tea")]))
        #expect(try Self.card(["menu": ["whole": true, "all": []]])?.menu == nil, "a menu with nothing on it isn't one")
    }
    @Test func aShowHasANameAndADay() throws {
        func show(_ some: [String: Any]) throws -> PlaceCard.Show? { try Self.card(["on": ["by": "site", "all": [["name": "Jo & the Slow Dogs", "starts": "2026-12-28T20:00"].merging(some) { $1 }]]])?.on?.all.first }
        #expect(try show([:])?.starts.text == "2026-12-28T20:00"); #expect(try show(["ends": "2026-12-28T22:30"])?.ends?.text == "2026-12-28T22:30")
        for bad in ["2026-12-28", "2026-12-26T20:00", "2027-01-04T20:00", "tomorrow"] { #expect(try show(["starts": bad]) == nil, "\(bad)") }
        for ends in ["2026-12-28T19:00", "2026-12-28T20:00", "2026-12-31T22:00", "late"] { let one = try show(["ends": ends]); #expect(one != nil && one?.ends == nil, "\(ends)") }
        #expect(try show(["allDay": true]) == nil, "with an hour it isn't only a day"); #expect(try show(["allDay": true, "starts": "2026-12-28"])?.isAllDay == true)
        // Sold out, called off, or something nobody's heard of: none of them lets anybody in.
        for state in ["sold", "off", "moved"] { #expect(try show(["state": state])?.isOut == true, "\(state)") }
        #expect(try show(["state": 1]) == nil)
        #expect(try Self.card(["on": ["whole": true, "by": "map", "all": []]])?.on == nil); #expect(try Self.card(["on": ["whole": true, "by": "Ticketmaster", "all": []]])?.on?.isWhole == true, "a calendar with nothing in it")
    }
    @Test func oneThatCantBeReadIsNoCard() throws {
        #expect(try Self.cards(["cards": [["read": "yesterday"], ["hours": ["by": "site", "open": []]], "a card", NSNull()]]) == [nil, nil, nil, PlaceCard(day: Self.day)], "nobody knows anything about these, and only the last one says so")
        // Something wrong in one part costs nobody the others.
        let card = try #require(try Self.card(["hours": "all day", "menu": ["all": [["name": "Soup"]]], "ways": 3])); #expect(card.hours == nil && card.menu?.all.count == 1 && card.ways.isEmpty)
        #expect(try Self.card(["read": "2026-12-28"])?.read == Self.day, "their computer is a day ahead, and nobody has read it tomorrow"); #expect(try Self.card(["read": "2026-12-20"])?.read.text == "2026-12-20")
        #expect(throws: (any Error).self) { try Self.cards(["cards": 4]) }
    }

    // MARK: The clocks

    /// On one night an hour comes twice, and on another one's missing. Whatever's open or shut then has to be so by every clock.
    @Test func anHourThatComesTwiceOnlyCountsOnceBothHave() throws {
        let zone = cal.timeZone
        func moments(_ text: String) -> (Date, Date) { let m = PlaceCard.Time(text)!.moments(zone); return (m.lowerBound, m.upperBound) }
        func utc(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }
        #expect(moments("2026-11-01T01:30") == (utc("2026-11-01T05:30:00Z"), utc("2026-11-01T06:30:00Z"))); #expect(moments("2026-11-01T00:59") == (utc("2026-11-01T04:59:00Z"), utc("2026-11-01T04:59:00Z"))); #expect(moments("2026-11-01T02:00") == (utc("2026-11-01T07:00:00Z"), utc("2026-11-01T07:00:00Z")))
        #expect(moments("2027-03-14T02:30") == (utc("2027-03-14T07:00:00Z"), utc("2027-03-14T07:00:00Z")), "nobody's clock shows that, and it's over at once"); #expect(moments("2027-03-14T03:00") == (utc("2027-03-14T07:00:00Z"), utc("2027-03-14T07:00:00Z"))); #expect(moments("2027-03-14T01:59").0 == utc("2027-03-14T06:59:00Z"))
        func doors(_ from: String, _ to: String) -> PlaceCard.Doors { var card = PlaceCard(day: PlaceCard.Time(from)!.day); card.hours = .init(by: .site, open: [PlaceCard.Time(from)!..<PlaceCard.Time(to)!]); return card.doors(zone)! }
        #expect(doors("2026-10-31T20:00", "2026-11-01T01:30").at(utc("2026-11-01T05:05:00Z")) == .open(until: utc("2026-11-01T05:30:00Z"))); #expect(doors("2026-10-31T20:00", "2026-11-01T01:30").at(utc("2026-11-01T06:05:00Z")) == .shut, "it's five past one for the second time")
        #expect(doors("2027-03-13T20:00", "2027-03-14T02:30").at(utc("2027-03-14T06:45:00Z")) == .shut, "a quarter to two, and in 15 minutes it's three")
    }
    @Test func aDayIsTheDayItIsThere() {
        #expect(PlaceCard.Day(of: at(23, 30), cal.timeZone).text == "2026-05-12"); #expect(PlaceCard.Day(of: at(23, 30), TimeZone(identifier: "UTC")!).text == "2026-05-13")
        #expect(PlaceCard.Day("2026-12-31")!.ahead(1).text == "2027-01-01"); for not in ["2026-13-01", "2026-2-3", "2026-02-30", "26-02-03", "2026-02-03T10:00", "+026-02-03", ""] { #expect(PlaceCard.Day(not) == nil, "\(not)") }
    }
}
