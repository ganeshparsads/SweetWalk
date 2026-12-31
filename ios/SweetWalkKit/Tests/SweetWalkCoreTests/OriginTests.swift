import Foundation
import Testing
@testable import SweetWalkCore

/// The page somebody's words are from. An address that comes with an answer is a stranger's, so it's followed to where those words can be from, and nowhere else.
struct OriginTests {
    private static func tip(_ source: Tip.Source, _ page: String? = nil) -> Tip { Tip(.art, "mural", "There's a mural round the corner.", from: source, asOf: at(9), until: at(23), page: page) }
    private static func url(_ source: Tip.Source, _ page: String? = nil, site: String? = "http://luckyfold.example/menu") -> String? { Origin(tip(source, page), site: site)?.url.absoluteString }

    @Test func eachLeadsToWhoeverSaidIt() {
        #expect(Self.url(.encyclopedia, "https://en.wikipedia.org/wiki/Cloud_Gate") == "https://en.wikipedia.org/wiki/Cloud_Gate"); #expect(Self.url(.sightings, "https://www.inaturalist.org/observations/4711") == "https://www.inaturalist.org/observations/4711")
        #expect(Self.url(.map) == "https://www.openstreetmap.org/copyright"); #expect(Self.url(.sun) == nil, "that was worked out on the phone")
        for page in ["https://luckyfold.example/specials", "https://www.luckyfold.example/specials?day=tue"] { #expect(Self.url(.theirs, page) == page) }
        #expect(Self.url(.theirs) == "https://luckyfold.example/menu", "without a page of its own it's the one the map lists, and that over https"); #expect(Self.url(.theirs, site: nil) == nil && Self.url(.encyclopedia) == nil && Self.url(.sightings) == nil)
    }
    /// Somebody else's name in front, another door, another way there, or a name that only looks like it.
    @Test func nothingElseIsEverOpened() {
        for (source, host) in [(Tip.Source.encyclopedia, "en.wikipedia.org"), (.sightings, "www.inaturalist.org"), (.theirs, "luckyfold.example")] {
            for bad in ["http://\(host)/a", "https://\(host).madeup.example/a", "https://madeup.example/\(host)", "https://\(host)@madeup.example/a", "https://me:pw@\(host)/a", "https://\(host):8443/a", "https://x\(host)/a", "https://a.\(host)/a", "https://madeup.example\\@\(host)/a", "https://\(host)/a b",
                        "javascript:alert(1)//\(host)", "sweetwalk://\(host)/a", "//\(host)/a", "/a", "https:\(host)", "https://203.0.113.5/a", "https://\(host)/\(String(repeating: "a", count: 500))", ""] {
                // Their own words lead to their own first page then.
                #expect(Self.url(source, bad) == (source == .theirs ? "https://luckyfold.example/menu" : nil), "\(source): \(bad)")
            }
        }
        for page in ["https://luckyfold.example/", "https://en.wikipedia.org/wiki/Cloud_Gate", "https://www.inaturalist.org/observations/4711"] {
            for source in [Tip.Source.encyclopedia, .sightings] where Self.url(source, page) != nil { #expect(page.contains(source == .encyclopedia ? "wikipedia" : "inaturalist"), "one of them never speaks for the other") }
            #expect(Self.url(.map, page) == "https://www.openstreetmap.org/copyright" && Self.url(.sun, page) == nil)
        }
        for site in ["ftp://luckyfold.example", "https://luckyfold.example:8443/", "https://me@luckyfold.example/", "luckyfold", "https://203.0.113.5/", "javascript:alert(1)", ""] { #expect(Self.url(.theirs, site: site) == nil, "\(site)") }
    }

    /// The article a sentence is from, however it's called. A title is a stranger's too, and it can't lead anywhere but to an article there.
    @Test func aSentenceFromWikipediaOpensItsArticle() throws {
        func page(_ title: String) throws -> String? {
            let record = try JSONSerialization.data(withJSONObject: ["query": ["pages": [["title": title, "extract": "Fern Fountain is a bronze fountain in Chicago.", "coordinates": [["lat": 41.88, "lon": -87.62]]]]]])
            return try Sights.stories(record, near: Dot(41.88, -87.62), named: "Lucky Fold", now: at(9)).first.flatMap { Origin($0, site: nil)?.url.absoluteString }
        }
        #expect(try page("Fern Fountain") == "https://en.wikipedia.org/wiki/Fern_Fountain"); #expect(try page("Fern Fountain (Chicago)") == "https://en.wikipedia.org/wiki/Fern_Fountain_(Chicago)")
        #expect(try page("Fern Fountain?") == "https://en.wikipedia.org/wiki/Fern_Fountain%3F"); #expect(try page("Fern Fountain, Café #1") == "https://en.wikipedia.org/wiki/Fern_Fountain,_Caf%C3%A9_%231")
        for odd in ["@madeup.example/", "//madeup.example/", "\\madeup.example", ":8443/", "Fern Fountain\n.madeup.example"] { let there = try page(odd); #expect(there == nil || there!.hasPrefix("https://en.wikipedia.org/wiki/"), "\(odd): \(there ?? "")") }
        let real = try Sights.stories(fixture("encyclopedia/millennium-park.json"), near: Dot(41.8827, -87.6233), named: "Millennium Park", now: at(9))
        #expect(real.compactMap { Origin($0, site: nil)?.url.absoluteString } == ["https://en.wikipedia.org/wiki/Cloud_Gate", "https://en.wikipedia.org/wiki/Crown_Fountain"])
    }
    @Test func theLicenseIsNamedWithIt() {
        let words = Words(calendar: cal); #expect(words.source(Self.tip(.encyclopedia), now: at(9)) == "Wikipedia, CC BY-SA 4.0, today"); #expect(words.source(Self.tip(.encyclopedia), now: at(9), inFull: true) == "Wikipedia, CC BY-SA 4.0, today", "on the front of a plan too")
    }
    /// Where nothing can be tapped, all three who had a part in the map are named with the tip itself. Elsewhere they're named once, below all of them.
    @Test func whoeverMadeTheMapIsNamed() {
        let words = Words(calendar: cal), tip = Self.tip(.map); #expect(words.source(tip, now: at(9)) == "OpenStreetMap, today"); #expect(words.source(tip, now: at(9), inFull: true) == "OpenFreeMap \u{00A9} OpenMapTiles Data from OpenStreetMap, today")
        #expect(words.source(Self.tip(.sun), now: at(9), inFull: true) == "Worked out here")
    }

    /// Hours off the map lead to whoever made it, and what the place says itself leads to its website. A show leads to its page at the shop for tickets, a menu at Square to Square, and what nobody said leads nowhere.
    @Test func hoursAndMenusLeadThereToo() throws {
        func to(_ by: PlaceCard.Source?, _ page: String? = nil) -> String? { Origin(Words.Saying(text: "Open until 9:30.", source: by?.name, by: by, page: page), site: "luckyfold.example")?.url.absoluteString }
        #expect(to(.map) == "https://www.openstreetmap.org/copyright" && to(.site) == "https://luckyfold.example" && to(nil) == nil && to(nil, "https://www.ticketmaster.com/event/1") == nil)
        #expect(to(.square) == "https://squareup.com/" && Origin.weather.url.absoluteString == "https://www.weather.gov/")
        #expect(to(.tickets, "https://www.ticketmaster.com/event/G5vYZ9") == "https://www.ticketmaster.com/event/G5vYZ9" && to(.tickets) == "https://www.ticketmaster.com/")
        for odd in ["http://www.ticketmaster.com/event/1", "https://madeup.example/event/1", "https://ticketmaster.com.madeup.example/1", "https://luckyfold.example/", "https://me@www.ticketmaster.com/1", "https://www.livenation.com/1"] { #expect(to(.tickets, odd) == "https://www.ticketmaster.com/", "\(odd)") }
    }

    /// What's saved from before has no page in it, and opens all the same. One that has gets it back.
    @Test func whatWasSavedBeforeStillOpens() throws {
        let old = Data(#"{"kind":"story","thing":"mill","line":"The mill is from 1881.","source":"encyclopedia","asOf":800000000,"until":800086400}"#.utf8), tip = try JSONDecoder().decode(Tip.self, from: old)
        #expect(tip.page == nil && Origin(tip, site: nil) == nil); #expect(try !String(decoding: JSONEncoder().encode(tip), as: UTF8.self).contains("page"))
        let new = Self.tip(.encyclopedia, "https://en.wikipedia.org/wiki/Mill"); #expect(try JSONDecoder().decode(Tip.self, from: JSONEncoder().encode(new)) == new)
    }
}
