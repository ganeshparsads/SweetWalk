import Foundation
import Testing
@testable import SweetWalkCore

/// What the boards say about a place: what it says itself, and that nobody knows where nobody does.
struct SaysTests {
    private static let english = Words(calendar: cal, locale: Locale(identifier: "en_US")), spanish = Words(calendar: cal, locale: Locale(identifier: "es_US"))
    private static let music = want("live music", .place)
    private static func menu(_ all: [String: Any]..., whole: Bool = true) -> [String: Any] { ["menu": (whole ? ["whole": true] : [:]).merging(["all": all] as [String: Any]) { $1 }] }
    private static func both(_ some: [String: Any]...) -> [String: Any] { some.reduce([:]) { $0.merging($1) { $1 } } }
    private static var pork: [String: Any] { ["name": "Pork dumplings", "in": "Small plates", "cents": 950] }
    private static var jo: [String: Any] { ["name": "Jo & the Slow Dogs", "starts": "2026-05-12T20:00", "cents": 1500] }
    /// A walk the way the planner makes one, also to a door that it would never send anybody to.
    private static func walk(_ says: [String: Any]?, for want: Want = dumplings, leave: Date = at(12, 30), from day: String = "2026-05-12") -> Outing {
        let there = spot(), deck = deck(says.map { [(there, card($0, from: day))] } ?? []); var o = Outing(want: want, spot: there, leave: leave, hour: clear().hours[12])
        o.card = deck.card(there, for: want)
        if o.kind.hasShows { switch deck.bill(there, on: leave) { case .sometime(let show): o.showing = show; case .at(let all): o.showing = all.first; case .unsaid: break } }
        return o
    }

    /// In front there's only what isn't as usual. That they're open, until when, and what's on their menu change nothing about going, so none of that is there.
    @Test func theBoardSaysWhatIsntAsUsual() {
        let open = open("11-21:30"), other: [String: Any] = ["name": "Fried rice"]
        for (says, line) in [
            (Self.both(open, Self.menu(Self.pork)), nil), (open, nil), (Self.both(open, Self.menu(["name": "Pork dumplings"])), nil), (Self.both(open, Self.menu(other, whole: false)), nil),
            (Self.both(open, Self.menu(other)), "Their menu doesn't have dumplings."), (Self.menu(Self.pork), "We couldn't find their hours."), ([:], "We couldn't find their hours."),
            (SweetWalkCoreTests.open("11-0"), nil), (SweetWalkCoreTests.open("11-2"), nil), (["hours": ["by": "map", "open": [["2026-05-12T00:00", "2026-05-20T00:00"]]]], nil), (Self.both(SweetWalkCoreTests.open("11-21:30", by: "map"), Self.menu(Self.pork)), nil),
            (SweetWalkCoreTests.open("17-22", by: "map"), "They're shut when you'd get there. OpenStreetMap says so."),
            (SweetWalkCoreTests.open("17-22"), "They're shut when you'd get there."), (Self.both(SweetWalkCoreTests.open("17-22", by: "map"), Self.menu(Self.pork)), "They're shut when you'd get there. OpenStreetMap says so."),
        ] as [([String: Any], String?)] { #expect(Self.english.says(Self.walk(says), now: at(9)) == line) }
        #expect(Self.english.says(Self.walk(nil), now: at(9)) == nil, "nobody has asked them anything, so nobody can say that they don't say")
        #expect(Self.english.says(Self.walk(nil, for: want("a park", .place)), now: at(9)) == nil && Self.english.says(Self.walk([:], for: want("a park", .place)), now: at(9)) == nil, "a park has no door")
    }
    /// Whoever goes out in the rain has said that it's fine, and still reads that it rains. Nobody has to read that it doesn't.
    @Test func onlyRainIsSaid() {
        func out(_ rain: Double?, _ warm: Double = 61) -> [String] { var o = Self.walk(nil); o.hour = .init(start: at(12), end: at(13), tempF: warm, windMph: 5, rainPct: rain); return Self.english.facts(o, now: at(9)) }
        for rain in [nil, 0, 20, 50] as [Double?] { #expect(out(rain) == ["Stay 20 minutes, home by 1:18."], "\(rain ?? -1)") }; #expect(out(80) == ["Stay 20 minutes, home by 1:18.", "Wet and 61°."])
        var wet = Self.walk(nil); #expect(Self.english.sky(wet) == nil); wet.hour?.rainPct = 80; #expect(Self.english.sky(wet) == .init(text: "Wet and 61°.", source: "US weather service", by: nil))
    }
    /// These two want to be named wherever their facts are, so they are in front as well, on every board that has them. The way to their pages is on the other side.
    @Test func whoeverWantsToBeNamedIsNamedInFrontToo() {
        let show = Self.walk(Self.both(open("17-2", by: "map"), on(Self.jo.merging(["url": "https://www.ticketmaster.com/event/G5vYZ9"]) { $1 }, by: "Ticketmaster")), for: Self.music, leave: at(19, 36)), hours = Self.walk(open("17-22", by: "map"))
        #expect(Self.english.says(show, now: at(9))?.plain == "Jo & the Slow Dogs, 8 PM, $15. Ticketmaster says so." && Self.english.facts(show, now: at(9)).contains { $0.hasSuffix("Ticketmaster says so.") })
        #expect(Self.english.sayings(show, now: at(9)).first.flatMap { Origin($0, site: nil)?.url.absoluteString } == "https://www.ticketmaster.com/event/G5vYZ9")
        Tongue.$pretend.withValue(.spanish) { #expect(Self.spanish.says(hours, now: at(9))?.hasSuffix("Lo dice OpenStreetMap.") == true) }
    }
    /// It has a name and a time, and says what it costs. Then nobody has to check what's on, or when they'd open for it.
    @Test func aShowIsSaidByName() {
        func line(_ change: [String: Any], leave: Date = at(19, 36), now: Date = at(9)) -> String? { Self.english.says(Self.walk(Self.both(open("17-2"), on(Self.jo.merging(change) { $1 })), for: Self.music, leave: leave), now: now)?.plain }
        #expect(line([:]) == "Jo & the Slow Dogs, 8 PM, $15." && line(["starts": "2026-05-12T20:30", "cents": 0]) == "Jo & the Slow Dogs, 8:30 PM, free.")
        #expect(line(["starts": "2026-05-12", "allDay": true, "cents": 1250]) == "Jo & the Slow Dogs, today, $12.50. The time is on their page.")
        #expect(line(["starts": "2026-05-13", "allDay": true], leave: at(19, 36, day: 13)) == "Jo & the Slow Dogs, tomorrow, $15. The time is on their page." && line(["starts": "2026-05-16", "allDay": true], leave: at(19, 36, day: 16)) == "Jo & the Slow Dogs, Saturday, $15. The time is on their page.")
        let o = Self.walk(on(Self.jo), for: Self.music, leave: at(19, 36)); #expect(Words(calendar: cal, locale: Locale(identifier: "en_GB")).says(o, now: at(9)) == "Jo & the Slow Dogs, 20:00, $15." || Words(calendar: cal, locale: Locale(identifier: "en_GB")).says(o, now: at(9))?.contains("20:00") == true, "where hours go up to 24")
        // With something on, somebody's there to open. Without it, it's still theirs to check what is.
        #expect(!Self.english.nobodySays(o, now: at(9)) && Self.english.facts(o, now: at(9)).map(\.plain) == ["Home when it's over.", "Jo & the Slow Dogs, 8 PM, $15."])
        #expect(Self.english.facts(Self.walk(open("17-2"), for: Self.music, leave: at(19, 36)), now: at(9)).last == "Check what's on.")
        // Whoever knows when it ends knows when they're home.
        let ends = Self.walk(on(Self.jo.merging(["ends": "2026-05-12T21:00"]) { $1 }), for: Self.music, leave: at(19, 36)); #expect(Self.english.facts(ends, now: at(9)).map(\.plain) == ["Home by 9:14.", "Jo & the Slow Dogs, 8\u{2013}9 PM, $15."] && Self.english.plan(ends, now: at(9)).last == "Home by 9:14." && Self.english.plan(o, now: at(9)).last == "Home when it's over.")
    }
    /// Nine minutes there and home in 38 looked like a mistake: the twenty minutes at the place were in it, and said nowhere. So the board says them, and what it says always adds up, whenever they look at it and whatever is on there.
    @Test func whatTheBoardSaysAddsUp() throws {
        func minutes(_ clock: String) -> Int { let parts = clock.plain.split(separator: ":").compactMap { Int($0) }; return parts[0] % 12 * 60 + parts[1] }
        var seen = 0
        for way in [1, 9, 14, 25] { for second in [0, 1, 29, 59] { for isDark in [false, true] {
            var o = Self.walk(nil, for: Self.music, leave: at(19, 36).addingTimeInterval(Double(second))); o.spot.minutes = way; o.dark = isDark; seen += 1
            for (tongue, words, form) in [(Tongue.english, Self.english, /^Stay (\d+) minutes, home by (\d+:\d+)(, after dark)?\.$/), (.spanish, Self.spanish, /^Quédate (\d+) minutos, en casa a las (\d+:\d+)(, de noche)?\.$/)] {
                try Tongue.$pretend.withValue(tongue) {
                    for line in [words.facts(o, now: at(9))[0], words.plan(o, now: at(9))[1]] {
                        let said = try #require(line.wholeMatch(of: form), "\(line)"), there = try #require(Int(said.1))
                        #expect(minutes(words.time(o.leave)) + way + there + way == minutes(String(said.2)), "\(way) minutes, and \(line)"); #expect(there >= 20 && (said.3 != nil) == isDark, "\(line)")
                    }
                }
            }
        } } }
        #expect(seen == 32)
        // With something on, the line about that says from when to when, and the way back comes after it.
        for (end, line, home) in [("21:00", "8\u{2013}9 PM", "9:14"), ("22:10", "8\u{2013}10:10 PM", "10:24")] {
            let o = Self.walk(on(Self.jo.merging(["ends": "2026-05-12T\(end)"]) { $1 }), for: Self.music, leave: at(19, 36))
            #expect(Self.english.facts(o, now: at(9)).map(\.plain) == ["Home by \(home).", "Jo & the Slow Dogs, \(line), $15."])
        }
        let late = Self.walk(on(Self.jo.merging(["starts": "2026-05-12T23:00", "ends": "2026-05-13T01:00"]) { $1 }), for: Self.music, leave: at(22, 36)); #expect(Self.english.says(late, now: at(9))?.plain == "Jo & the Slow Dogs, 11 PM\u{2013}1 AM, $15.")
        Tongue.$pretend.withValue(.spanish) { #expect(Words(calendar: cal, locale: Locale(identifier: "es_ES")).says(late, now: at(9))?.contains("23:00\u{2013}1:00") == true) }
    }
    @Test func theFactsSayOneThingToALine() {
        let o = Self.walk(Self.both(open("11-21:30"), Self.menu(Self.pork)))
        #expect(Self.english.facts(o, now: at(9)).map(\.plain) == ["Open until 9:30 PM.", "Stay 20 minutes, home by 1:18."] && Self.english.facts(Self.walk(nil), now: at(9)) == ["Stay 20 minutes, home by 1:18."], "on an ordinary day that's all")
        // Until midnight, all day and night, and by the clock of whoever reads it.
        func first(_ says: [String: Any], _ words: Words = Self.english, _ want: Want = dumplings, leave: Date = at(12, 30)) -> String? { words.facts(Self.walk(says, for: want, leave: leave), now: at(9)).first?.plain }
        #expect(first(open("11-0")) == "Open until midnight." && first(open("11-2")) == "Open until 2 AM." && first(["hours": ["by": "map", "open": [["2026-05-12T00:00", "2026-05-20T00:00"]]]]) == "Open day and night.")
        #expect(first(open("11-21:30"), Words(calendar: cal, locale: Locale(identifier: "en_GB"))) == "Open until 21:30.")
        Tongue.$pretend.withValue(.spanish) { #expect(first(open("11-0"), Self.spanish) == "Abierto hasta la medianoche." && first(open("11-13:30"), Self.spanish)?.hasPrefix("Abierto hasta la 1:30") == true) }
        // It's only about a door that's open when they'd get there. A park has none, a show has times of its own, and in practice there's no such place.
        #expect(first(open("17-22")) == "Stay 20 minutes, home by 1:18." && first(open("8-20"), Self.english, want("a park", .place)) == "Stay 20 minutes, home by 1:18.")
        #expect(first(Self.both(open("17-2"), on(Self.jo)), Self.english, Self.music, leave: at(19, 36))?.hasPrefix("Open") == false)
        #expect(first(open("11-21:30"), Words(calendar: cal, locale: Locale(identifier: "en_US"), isPractice: true))?.hasPrefix("Open") == false)
        #expect(Self.english.facts(Self.walk([:]), now: at(9)) == ["Stay 20 minutes, home by 1:18.", "We couldn't find their hours."])
    }

    /// Whatever anybody has read or hasn't: the front says until when a door is open exactly when somebody says so, once and without who that is. When nobody knows, the board says that, with a way to look. The other side says one or the other every time, and calls nothing open that nobody does.
    @Test func untilWhenTheyreOpenIsSaidWhereSomebodySaysIt() {
        let hours: [[String: Any]] = [[:], open("11-21:30"), open("11-0"), open("17-22"), open("12:50-13"), ["hours": ["by": "map", "open": [["2026-05-12T00:00", "2026-05-20T00:00"]]]], ["hours": ["by": "map", "open": []]]]
        let menus: [[String: Any]] = [[:], Self.menu(Self.pork), Self.menu(["name": "Dumplings"]), Self.menu(["name": "Fried rice"]), Self.menu(["name": "Fried rice"], whole: false)]
        let shows: [[String: Any]] = [[:], on(), on(whole: false), on(Self.jo), on(Self.jo.merging(["starts": "2026-05-12", "allDay": true]) { $1 }), on(Self.jo.merging(["ends": "2026-05-12T22:00", "cents": 0]) { $1 }, by: "Ticketmaster")]
        var seen = 0
        for hours in hours { for menu in menus { for show in shows { for want in [dumplings, Self.music, want("the Grotto", .place), want("a park", .place)] {
            let o = Self.walk(Self.both(hours, menu, show), for: want); seen += 1
            for (tongue, words, claim, unsaid, sky) in [(Tongue.english, Self.english, "Open ", /We (couldn't find|don't know)/, "Out in the open."), (.spanish, Self.spanish, "Abierto ", /No (encontramos|sabemos)/, "Al aire libre.")] { Tongue.$pretend.withValue(tongue) {
                let line = words.says(o, now: at(9)) ?? "", all = words.sayings(o, now: at(9)), hours = words.hours(o, now: at(9)), what = "\(tongue): \(line), \(all.map(\.text)), \(hours?.text ?? "nothing")"
                #expect(!line.contains(claim) && !all.contains { $0.text.contains(claim) }, "\(what)")
                let isOpen = if case .open? = o.opening(cal) { true } else { false }, front = words.facts(o, now: at(9)).filter { $0.contains(claim) }
                #expect(front.count == (isOpen && o.hasDoor && o.showing?.isAllDay != false ? 1 : 0) && front.allSatisfy { !$0.contains("OpenStreetMap") && !$0.contains("website") }, "\(what), in front \(front)")
                 #expect(hours?.text.hasPrefix(claim) == isOpen || hours == nil && !isOpen, "\(what)"); #expect(hours != nil || o.showing != nil, "\(what)")
                #expect(line.contains(unsaid) == words.nobodySays(o, now: at(9)) && words.nobodySays(o, now: at(9)) == (o.hasDoor && o.showing == nil && o.opening(cal) == nil), "\(what)")
                #expect(!line.contains(where: \.isNewline) && line.count <= 80 && !line.contains("..") && line == line.trimmingCharacters(in: .whitespaces), "\(what)")
                // Whatever they're told, they hear who says so, but for what nobody does. How long it's light we work out ourselves, and only for a place without a door.
                let isLight = hours.map { $0.text.hasPrefix(sky) } ?? false; #expect(!isLight || !o.hasDoor && hours?.source == nil, "\(what)")
                #expect((all + (isLight ? [] : [hours].compactMap(\.self))).allSatisfy { ($0.source == nil) == $0.text.contains(unsaid) } && !all.contains { $0.text.contains(unsaid) || $0.text.hasPrefix(sky) }, "\(what)")
            } }
        } } } }
        #expect(seen == 840)
    }
    /// With a table there they know better than any page. Nothing is said against it, and nobody's sent off to look.
    @Test func aTableSaysEnough() {
        for (says, line) in [([:], nil), (open("17-22"), nil), (Self.menu(Self.pork), "Pork dumplings, $9.50, from their menu.")] as [([String: Any], String?)] {
            let o = Self.walk(says); #expect(Self.english.says(o, now: at(9)) != nil && Self.english.says(o, isExpected: true, now: at(9)) == nil)
            #expect(!Self.english.nobodySays(o, isExpected: true, now: at(9)) && Self.english.sayings(o, now: at(9)).map(\.text) == [line].compactMap(\.self) && Self.english.hours(o, isExpected: true, now: at(9)) == nil)
        }
    }
    /// Their hours are about most weeks. On the three days when most doors are shut they may be wrong, so it says to check, and says nothing else about it.
    @Test func onAHolidayNobodySays() throws {
        let day = "2026-12-24", o = Self.walk(Self.both(open("11-21:30", from: day), Self.menu(Self.pork)), leave: at(12, 30, day: 25, month: 12), from: day)
        #expect(Self.english.facts(o, now: at(9, 0, day: 24, month: 12)) == ["Stay 20 minutes, home by 1:18.", "Tomorrow is Christmas Day, so check that they're open."] && Self.english.nobodySays(o, now: at(9, 0, day: 24, month: 12))); #expect(Self.english.hours(o, now: at(9, 0, day: 24, month: 12)) == .init(text: "Tomorrow is Christmas Day, so check that they're open."))
        var before = o; before.leave = at(12, 30, day: 24, month: 12); #expect(Self.english.says(before, now: at(9, 0, day: 24, month: 12)) == nil && !Self.english.nobodySays(before, now: at(9, 0, day: 24, month: 12)))
        // Without anybody to ask it's as it always was.
        #expect(!Self.english.nobodySays(Self.walk(nil, leave: at(12, 30, day: 25, month: 12)), now: at(9, 0, day: 24, month: 12)))
    }

    /// The details say who says so and when that was read. OpenStreetMap wants to be named in its own words, and how old its copy is nobody knows, so there's no day with that.
    @Test func theDetailsSayWhoSaysSo() {
        func all(_ says: [String: Any], _ want: Want = dumplings, leave: Date = at(12, 30), now: Date = at(9)) -> [[String?]] { Self.english.sayings(Self.walk(says, for: want, leave: leave), now: now).map { [$0.text.plain, $0.source] } }
        #expect(all(Self.both(open("11-21:30"), Self.menu(Self.pork))) == [["Pork dumplings, $9.50, from their menu.", "Their website, today"]])
        #expect(all(Self.both(open("11-21:30", by: "map"), Self.menu(Self.pork), ["read": "2026-05-11"])) == [["Pork dumplings, $9.50, from their menu.", "Their website, yesterday"]])
        #expect(all(Self.both(Self.menu(Self.pork), ["read": "2026-05-05"])) == [["Pork dumplings, $9.50, from their menu.", "Their website, May 5"]])
        #expect(all(Self.both(open("17-2"), on(Self.jo, by: "Ticketmaster")), Self.music, leave: at(19, 36)) == [["Jo & the Slow Dogs, 8 PM, $15.", "Ticketmaster, today"]])
        #expect(all([:]).isEmpty && Self.english.sayings(Self.walk(nil), now: at(9)).isEmpty)
        Tongue.$pretend.withValue(.spanish) { #expect(Self.spanish.hours(Self.walk(open("17-22", by: "map")), now: at(9))?.source == "\u{00A9} colaboradores de OpenStreetMap") }
    }
    /// Four of five people turned a card over to see whether it's open and how far it is, and found neither. Both are there in one sentence each. That it's open is only said with who says so, and where nobody does it says that.
    @Test func theOtherSideAnswersFirst() {
        func hours(_ says: [String: Any]?, _ want: Want = dumplings, leave: Date = at(12, 30)) -> [String?] { let said = Self.english.hours(Self.walk(says, for: want, leave: leave), now: at(9)); return [said?.text.plain, said?.source] }
        let park = want("a park", .place), always: [String: Any] = ["hours": ["by": "map", "open": [["2026-05-12T00:00", "2026-05-20T00:00"]]]], theirs = "Their website, today", unsaid: [String?] = ["We couldn't find their hours.", nil]
        #expect(hours(open("11-21:30")) == ["Open when you get there, until 9:30 PM.", theirs] && hours(open("11-14")) == ["Open when you get there, until 2 PM.", theirs] && hours(open("11-21", by: "map")) == ["Open when you get there, until 9 PM.", "\u{00A9} OpenStreetMap contributors"])
        #expect(hours(open("11-0")) == ["Open when you get there, until midnight.", theirs] && hours(open("11-2")) == ["Open when you get there, until 2 AM.", theirs] && hours(always) == ["Open when you get there.", "\u{00A9} OpenStreetMap contributors"])
        #expect(hours(open("17-22")) == ["They're shut when you'd get there.", theirs] && hours([:]) == unsaid && hours(nil) == unsaid && hours(nil, park) == ["Out in the open. Light until 8:02 PM.", nil])
        // By the sun where that park is, on the day they'd be there. When its hours are known, those stand there.
        #expect(hours(nil, park, leave: at(12, day: 28, month: 12)) == ["Out in the open. Light until 4:35 PM.", nil] && hours(nil, park, leave: at(20, 30)) == ["Out in the open.", nil] && hours(open("5-22", by: "map"), park) == ["Open when you get there, until 10 PM.", "\u{00A9} OpenStreetMap contributors"])
        Tongue.$pretend.withValue(.spanish) { #expect(Self.spanish.hours(Self.walk(nil, for: park), now: at(9))?.text.plain.hasPrefix("Al aire libre. Con luz hasta las 8:02") == true) }
        #expect(hours(open("11-21:30"), leave: at(12, 30, day: 25)) == ["We don't know if they're open that day.", nil], "nobody has read that far ahead")
        // A show says by itself that somebody's there. With their hours as well, both are there.
        #expect(hours(on(Self.jo), Self.music, leave: at(19, 36)) == [nil, nil] && hours(Self.both(open("17-2"), on(Self.jo)), Self.music, leave: at(19, 36)) == ["Open when you get there, until 2 AM.", theirs])
        for (way, line) in [(Way.foot, "14 minutes on foot."), (.run, "14 minutes running."), (.bike, "14 minutes by bike.")] { var o = Self.walk(nil); o.spot.way = way; #expect(Self.english.far(o) == line) }
        Tongue.$pretend.withValue(.spanish) {
            #expect(Self.spanish.hours(Self.walk(open("11-13:30")), now: at(9))?.text.plain.hasPrefix("Abierto cuando llegues, hasta la 1:30 p") == true && Self.spanish.hours(Self.walk(open("11-0")), now: at(9))?.text == "Abierto cuando llegues, hasta la medianoche."); #expect(Self.spanish.far(Self.walk(nil)) == "14 minutos a pie.")
        }
        // Where hours go up to 24 there's no half of the day to say.
        #expect(Words(calendar: cal, locale: Locale(identifier: "en_GB")).hours(Self.walk(open("11-21:30")), now: at(9))?.text == "Open when you get there, until 21:30.")
        // In practice nobody walks anywhere, and there's no such place.
        #expect(Words(calendar: cal, locale: Locale(identifier: "en_US"), isPractice: true).hours(Self.walk(open("11-21:30")), now: at(9)) == nil)
    }
    /// It's kept with the plan, so tomorrow it says the same, and says that it was read yesterday.
    @Test func itsKeptWithThePlan() throws {
        var o = Self.walk(Self.both(open("11-21:30"), Self.menu(Self.pork), on(Self.jo)), leave: at(12, 30, day: 13)); o.showing = Self.walk(on(Self.jo), for: Self.music).showing
        let again = try JSONDecoder().decode(Outing.self, from: JSONEncoder().encode(o)); #expect(again == o && again.card != nil && again.showing != nil)
        #expect(Self.english.sayings(Self.walk(Self.both(open("11-21:30"), Self.menu(Self.pork)), leave: at(12, 30, day: 13)), now: at(9, 0, day: 13)).map(\.source) == ["Their website, yesterday"])
        // A card nobody can read any more takes nothing else along.
        let broken = String(decoding: try JSONEncoder().encode(o), as: UTF8.self).replacing("\"read\":\"2026-05-12\"", with: "\"read\":\"someday\""); var left = o; left.card = nil
        #expect(try JSONDecoder().decode(Outing.self, from: Data(broken.utf8)) == left)
    }
    /// The calendar has who's on as well. It wants an end, so a show nobody knows the end of gets an hour.
    @Test func theirCalendarHasTheShowToo() {
        let o = Self.walk(on(Self.jo), for: Self.music, leave: at(19, 36)), entry = Self.english.entry(o, nil)
        #expect(entry.note.plain == "Jo & the Slow Dogs, 8 PM, $15.\n14 minutes on foot, and the same back.\nFrom Sweet Walk." && entry.from == at(19, 36) && entry.to == at(21, 14))
        let ends = Self.english.entry(Self.walk(on(Self.jo.merging(["ends": "2026-05-12T20:40"]) { $1 }), for: Self.music, leave: at(19, 36)), nil); #expect(ends.to == at(20, 54))
        #expect(Self.english.entry(Self.walk(on(Self.jo.merging(["starts": "2026-05-12", "allDay": true]) { $1 }), for: Self.music, leave: at(19, 36)), nil).note.hasPrefix("Jo & the Slow Dogs, $15. The time is on their page.\n"), "it's on its own day there")
    }
    /// The next walk is one tap from a plan, so that says it too.
    @Test func theNextWalkSaysItToo() { #expect(Self.english.nextInShort(Self.walk([:], leave: at(12, 30, day: 13)), now: at(20)) == "14 minutes on foot. We couldn't find their hours.") }
}
/// The systems put different spaces between a time and its half of the day.
extension String { var plain: String { replacing("\u{202F}", with: " ").replacing("\u{00A0}", with: " ") } }
