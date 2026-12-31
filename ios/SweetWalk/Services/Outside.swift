import CoreLocation
import SweetWalkCore
import SweetWalkDesign
import MapKit
import MessageUI
import Network
import SafariServices
import SwiftUI

/// The only file that may talk to anything beyond this phone. Each request goes on the receipt before it goes out.
/// `OutsideTests` fails if another file starts using the network, map search or directions.
struct Outside: Sendable {
    var session = URLSession(configuration: .ephemeral)
    let print: @MainActor @Sendable (ReceiptLine) -> Void
    /// What pages open in. A test hands in one that opens nothing.
    var browser = Browser()
    /// Who this is to the runner.
    var phone = Sealed.phone
    /// For practice: another phone to the runner, and another list for what goes out.
    func practising(_ print: @escaping @MainActor @Sendable (ReceiptLine) -> Void) -> Outside { var new = Outside(session: session, print: print, browser: browser, phone: Sealed.practice); new.runner = runner; return new }

    /// What the map said a moment ago. Every look goes through this, so none of them asks for it again.
    private let lately = Lately()
    /// The phone has a connection again. What it's like at first says nothing.
    func reconnections() -> AsyncStream<Void> {
        AsyncStream { out in
            let work = Task {
                var wasOff = false
                for await path in NWPathMonitor() { if path.status != .satisfied { wasOff = true } else if wasOff { wasOff = false; out.yield() } }
            }
            out.onTermination = { _ in work.cancel() }
        }
    }
    /// Whether it has one right now. The first thing the phone says about it is how it is.
    func hasSignal() async -> Bool { for await path in NWPathMonitor() { return path.status == .satisfied }; return false }

    // MARK: Places

    private func finder(from here: Here, _ bounds: Bounds) -> Finder<Streets> {
        Finder(map: Streets(outside: self, from: CLLocation(latitude: here.latitude, longitude: here.longitude)), lately: lately, from: here.dot, now: .now, bounds)
    }
    func find(_ searches: [Lookup], near here: Here, rules: Rules, _ bounds: Bounds) async -> Found { await finder(from: here, bounds).find(searches, rules) }
    /// The way to a place that a friend has picked. Nobody looks for anything there, so all it asks is how long that takes.
    func way(to place: Somewhere, from here: Here, rules: Rules) async -> Spot? { await finder(from: here, Bounds(most: 4, until: .now + Look.time)).way(to: place, rules) }
    /// Where a street or a neighborhood is that somebody has typed, because the phone couldn't say. The list says that it was asked and not what for, so it's gone when the look is.
    func place(called words: String) async throws -> Whereabouts? {
        await print(ReceiptLine(at: .now, to: say("Apple Maps"), sent: say("Asked where a place is that you typed")))
        let search = MKLocalSearch.Request(); search.naturalLanguageQuery = words; search.resultTypes = [.address, .pointOfInterest]
        do {
            let found = try await MKLocalSearch(request: search).start().mapItems
            return found.lazy.compactMap { one in
                let there = one.addressRepresentations, at = one.location.coordinate
                return Whereabouts(one.name ?? "", town: there?.cityWithContext, Dot(at.latitude, at.longitude))
            }.first
        } catch let error as MKError where error.code == .placemarkNotFound { return nil } catch { throw Self.silence(error) }
    }
    /// One of them by itself.
    func spots(for lookup: Lookup, near here: Here, rules: Rules) async throws -> [Spot] {
        guard let spots = await find([lookup], near: here, rules: rules, Bounds(most: Look.most, until: .now + Look.time)).spots[lookup] else { throw Trouble.offline }
        return spots
    }
    /// The kinds of place there's at least one of within reach. One the map had no answer about gets the benefit of the doubt.
    func nearby(_ kinds: [Joy.Kind], of here: Here, rules: Rules) async -> [Joy.Kind] {
        let near = await finder(from: here, Bounds(most: kinds.count * 2, until: .now + Look.time)).isNear(kinds.map { Lookup(query: $0.search) }, rules)
        return kinds.filter { near[Lookup(query: $0.search)] != false }
    }

    /// Apple's map, asked one question at a time.
    private struct Streets: SweetWalkCore.Map {
        let outside: Outside, from: CLLocation
        private static let food: [MKPointOfInterestCategory] = [.restaurant, .cafe, .bakery, .foodMarket, .brewery, .winery]

        func search(_ lookup: Lookup, within meters: Double, _ way: Way) async throws -> [Somewhere] {
            let search = MKLocalSearch.Request()
            search.naturalLanguageQuery = lookup.query
            search.region = MKCoordinateRegion(center: from.coordinate, latitudinalMeters: meters * 2, longitudinalMeters: meters * 2)
            search.regionPriority = .required
            search.resultTypes = .pointOfInterest
            if lookup.foodOnly { search.pointOfInterestFilter = MKPointOfInterestFilter(including: lookup.query == Lookup.groceryStore ? [.foodMarket] : Self.food) }
            return try await Outside.answer(to: search, lookup).map { Somewhere($0.name!, Dot($0.location.coordinate.latitude, $0.location.coordinate.longitude), site: $0.url?.absoluteString, address: $0.addressRepresentations?.fullAddress(includingRegion: false, singleLine: true)) }
        }
        func minutes(to place: Dot, _ way: Way, asWalk: Bool) async throws -> Int? {
            do {
                let trip = try await Outside.directions(from: from, to: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude), way != .bike || asWalk ? .walking : .cycling).calculateETA()
                // Apple doesn't know the bike lanes everywhere. The streets on foot, at an easy pace on a bike, come close. A run is on those too, and the map only reckons with a walk.
                return max(1, Int((asWalk || way == .run ? trip.distance / way.street : trip.expectedTravelTime / 60).rounded(.up)))
            } catch let error as MKError where error.code == .directionsNotFound { return nil } catch { throw Outside.silence(error) }
        }
        func write(_ asked: Asked) async {
            let line = switch asked {
            case .search(let lookup, .foot): say("Looked for \u{201C}\(lookup.query)\u{201D} near you")
            case .search(let lookup, .run): say("Looked for \u{201C}\(lookup.query)\u{201D} within a run of you")
            case .search(let lookup, .bike): say("Looked for \u{201C}\(lookup.query)\u{201D} within a ride of you")
            case .times(let n): n == 1 ? say("Asked how long it takes to get to one of them") : say("Asked how long it takes to get to \(n) of them")
            case .way(let name): say("Asked how long it takes to get to \(name)")
            }
            await outside.print(ReceiptLine(at: .now, to: say("Apple Maps"), sent: line))
        }
    }
    private static func answer(to search: MKLocalSearch.Request, _ lookup: Lookup) async throws -> [MKMapItem] {
        do { return Self.fitting(lookup, try await MKLocalSearch(request: search).start().mapItems) }
        catch let error as MKError where error.code == .placemarkNotFound { return [] }
        catch { throw silence(error) }
    }
    /// The map answers about fifty questions a minute, and then none for the rest of it. That's something else than no answer.
    static func silence(_ error: any Error) -> any Error { (error as? MKError)?.code == .loadingThrottled ? Enough() : Trouble.offline }
    /// Asked for a dog park, the map also answers with a hot dog restaurant. Only what goes with the question is kept.
    private static let fit = Bundle.main.url(forResource: "places", withExtension: "json").flatMap { try? JSONDecoder().decode(Fit.self, from: Data(contentsOf: $0)) }
    static func fitting(_ lookup: Lookup, _ found: [MKMapItem]) -> [MKMapItem] {
        let named = found.filter { $0.name != nil }
        guard let fit else { return named }
        return fit.keep(lookup, named.map { ($0.name!, $0.pointOfInterestCategory?.rawValue.replacing("MKPOICategory", with: "")) }).map { named[$0] }
    }
    private static func directions(from origin: CLLocation, to at: CLLocationCoordinate2D, _ way: MKDirectionsTransportType) -> MKDirections {
        let route = MKDirections.Request()
        route.source = MKMapItem(location: origin, address: nil)
        route.destination = MKMapItem(location: CLLocation(latitude: at.latitude, longitude: at.longitude), address: nil)
        route.transportType = way
        return MKDirections(request: route)
    }
    func trail(from here: Here, to spot: Spot) async -> Trail? {
        await print(ReceiptLine(at: .now, to: say("Apple Maps"), sent: say("Asked for the streets to \(spot.name)")))
        let origin = CLLocation(latitude: here.latitude, longitude: here.longitude), at = CLLocationCoordinate2D(latitude: spot.latitude, longitude: spot.longitude)
        var line = try? await Self.directions(from: origin, to: at, spot.way == .bike ? .cycling : .walking).calculate().routes.first?.polyline
        if line == nil, spot.way == .bike { line = try? await Self.directions(from: origin, to: at, .walking).calculate().routes.first?.polyline }
        guard let line else { return nil }
        var points = [CLLocationCoordinate2D](repeating: .init(), count: line.pointCount)
        line.getCoordinates(&points, range: NSRange(location: 0, length: line.pointCount))
        return Trail(points.map { Dot($0.latitude, $0.longitude) })
    }

    /// The forecast service only needs the area, so it gets the location rounded to about a kilometer.
    static func area(_ here: Here) -> String {
        func short(_ v: Double) -> String { String(format: "%.2f", v).replacing(/\.?0+$/, with: "") }
        return "\(short(here.latitude)),\(short(here.longitude))"
    }
    func sky(over here: Here) async throws -> Sky {
        let area = Self.area(here), until = ContinuousClock.now + Look.time
        await print(ReceiptLine(at: .now, to: say("US weather service"), sent: say("Asked for the forecast around \(area)")))
        struct Point: Decodable { struct Properties: Decodable { var forecastHourly: URL? }; var properties: Properties }
        @Sendable func ask(_ url: URL) async throws -> Data { try await twice(until: until, slow: .seconds(1), unless: { ($0 as? No).map { $0.code < 500 } ?? false }) { try await get(url) } }
        do {
            async let alerts = ask(URL(string: "https://api.weather.gov/alerts/active?point=\(area)")!)
            let point = try JSONDecoder().decode(Point.self, from: await ask(URL(string: "https://api.weather.gov/points/\(area)")!))
            guard let hourly = point.properties.forecastHourly else { throw Sky.Uncovered() }
            let hours = try await ask(hourly)
            return try Sky.parse(alerts: await alerts, hourly: hours)
        // It knows its own part of the world, and says so about the rest.
        } catch let no as No where no.code == 404 { throw Sky.Uncovered() } catch is Sky.Uncovered { throw Sky.Uncovered() } catch { throw Trouble.offline }
    }
    /// An answer that says no, by its number.
    private struct No: Error { var code: Int }
    private func get(_ url: URL, _ form: String = "application/geo+json") async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.setValue("detour-app", forHTTPHeaderField: "User-Agent")
        request.setValue(form, forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw No(code: code) }
        return data
    }

    // MARK: The map

    /// Every map in the app is Apple's, and fetches its own streets once it's up. So it says here first which part of town Apple Maps is about to hear of.
    @MainActor func unfold(around place: String?) { print(ReceiptLine(at: .now, to: say("Apple Maps"), sent: Self.unfolding(around: place))) }
    static func unfolding(around place: String?) -> String { place.map { say("Asked for a map of the streets around \($0)") } ?? say("Asked for a map of the streets around your places, and wherever you move it") }

    // MARK: What's worth it there

    /// Squares already fetched, about a mile wide each. They stay on this phone, and iOS clears them if it needs the room.
    var drawer = URL.cachesDirectory.appending(path: "squares")
    private static let map = URL(string: "https://tiles.openfreemap.org/planet")!
    private func file(_ square: Square) -> URL { drawer.appending(path: "\(square.key).pbf") }
    private func kept(_ square: Square, atMost days: Double = 30) -> (ground: Ground, since: Date)? {
        guard let since = try? FileManager.default.attributesOfItem(atPath: file(square).path(percentEncoded: false))[.modificationDate] as? Date, Date.now.timeIntervalSince(since) < days * 86400,
              let data = try? Data(contentsOf: file(square)), let ground = try? Ground(data, on: square) else { return nil }
        return (ground, since)
    }
    private func keep(_ data: Data, _ square: Square) {
        try? FileManager.default.createDirectory(at: drawer, withIntermediateDirectories: true)
        try? data.write(to: file(square), options: .atomic)
    }
    /// Courts, fountains and murals, from the squares of the map it's on. That's all the squares are for: nothing is drawn from them. Whoever sends them learns which ones, and never who or why.
    func things(around spot: Spot) async -> [Tip] {
        var near: [(ground: Ground, since: Date)] = [], missing: [Square] = []
        for square in Square.covering([spot.at], margin: 200, atMost: 4) { if let kept = kept(square) { near.append(kept) } else { missing.append(square) } }
        if !missing.isEmpty {
            await print(ReceiptLine(at: .now, to: "OpenFreeMap", sent: missing.count == 1 ? say("Asked for a square of the map, about a mile wide") : say("Asked for \(missing.count) squares of the map, each about a mile wide")))
            let address = try? Ground.address(from: await get(Self.map, "application/json"))
            await withTaskGroup(of: (ground: Ground, since: Date)?.self) { group in
                for square in missing { group.addTask {
                    // A mural hardly ever moves, so an old square beats none.
                    guard let address, let url = Ground.url(address, square), let data = try? await get(url, "application/x-protobuf"), let ground = try? Ground(data, on: square) else { return kept(square, atMost: .infinity) }
                    keep(data, square)
                    return (ground, .now)
                } }
                for await found in group { if let found { near.append(found) } }
            }
        }
        // A square that was fetched three weeks ago says what was there three weeks ago.
        guard let oldest = near.map(\.since).min() else { return [] }
        return Sights.around(spot.at, on: near.map(\.ground), now: oldest)
    }
    func alive(around spot: Spot) async -> [Tip] {
        let url = Sights.aliveURL(near: spot.at, now: .now, calendar: .current)
        await print(ReceiptLine(at: .now, to: "iNaturalist", sent: say("Asked what's been seen around \(spot.name) lately")))
        return (try? await Sights.alive(get(url, "application/json"), now: .now, calendar: .current)) ?? []
    }
    func stories(around spot: Spot) async -> [Tip] {
        let url = Sights.storiesURL(near: spot.at)
        await print(ReceiptLine(at: .now, to: "Wikipedia", sent: say("Asked what's written about the streets around \(spot.name)")))
        return (try? await Sights.stories(get(url, "application/json"), near: spot.at, named: spot.name, now: .now)) ?? []
    }

    // MARK: The runner

    struct Link: Sendable { var address: String, sealed: Sealed }
    /// Your computer has no certificate to show, so on your own network it's plain http, and everywhere else it never is.
    static func door(_ address: String, _ path: String) -> URL? {
        let host = address.prefix { $0 != ":" }, parts = host.split(separator: ".", omittingEmptySubsequences: false), n = parts.compactMap { UInt8($0) }
        let near = host == "localhost" || parts.count == 4 && n.count == 4 && (n[0] == 10 || n[0] == 127 || (n[0], n[1]) == (192, 168) || n[0] == 172 && (16...31).contains(n[1]))
        return URL(string: "\(near ? "http" : "https")://\(address)/\(path)")
    }
    /// Where the runner works: at Cloudflare, or on your own computer. Set only in a copy built with `ios/Local.xcconfig`, which is never committed.
    static let runner: Link? = {
        guard let address = Bundle.main.object(forInfoDictionaryKey: "SweetWalkRunner") as? String, !address.isEmpty,
              let key = Bundle.main.object(forInfoDictionaryKey: "SweetWalkRunnerKey") as? String, let sealed = Sealed(key: key) else { return nil }
        return Link(address: address, sealed: sealed)
    }()
    var runner = Self.runner
    /// A copy made for the whole team has one runner between them, and says so.
    static let isShared = Bundle.main.object(forInfoDictionaryKey: "SweetWalkShared") as? String == "YES"

    /// Says one thing to the runner, sealed, and opens what it answers. Nil if there's no runner, or nobody answers, or it isn't the runner.
    func ask<Answer: Decodable & Sendable>(_ ask: RunnerAsk, for: Answer.Type = Answer.self) async -> Answer? {
        guard let runner, let url = Self.door(runner.address, "runner") else { return nil }
        // For somebody who signs in our server may have to ask Apple for its keys first, or have an email sent.
        let ask = Self.addressed(ask), patience: TimeInterval = switch ask { case .practice: 15; case .go, .off, .stop, .trick: 10; case .me(let own) where own.token != nil || own.code != nil || own.want == .mail: 12; case .cards, .coach: 6; case .call(let own) where own.yes != nil: 12; case .choose, .wish, .news, .rules, .pay, .me, .ways, .sellers, .permit, .call, .hang: 4 }
        await print(ReceiptLine(at: .now, to: Self.reader(of: ask), sent: Self.line(for: ask)))
        guard let sent = try? runner.sealed.ask(RunnerJSON.encoder.encode(ask), phone: phone) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: patience)
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.httpBody = sent.bytes
        guard let (data, response) = try? await session.data(for: request), (response as? HTTPURLResponse)?.statusCode == 200, let said = runner.sealed.answer(data, to: sent.id) else { return nil }
        return try? RunnerJSON.decoder.decode(Answer.self, from: said)
    }
    /// The map lists some websites without their https. The runner needs all of it, or nothing.
    private static func addressed(_ ask: RunnerAsk) -> RunnerAsk {
        guard case .go(var trip) = ask, let site = trip.place.site else { return ask }
        let full = site.contains("://") ? site : "https://\(site)/"
        trip.place.site = URL(string: full).flatMap { ["http", "https"].contains($0.scheme?.lowercased()) && $0.host() != nil ? full : nil }
        return .go(trip)
    }
    /// Whoever delivers a code by email.
    static var poster: String { say("Cloudflare, through your helper") }
    /// Who phones a place for them. It's the only one that hears a first name.
    static var caller: String { say("Retell AI, through your helper") }
    /// Who ends up reading it. The runner hands on what somebody would like, a note about choosing, what they wrote for a trick, and the area that restaurants are looked for in.
    static func reader(of ask: RunnerAsk) -> String {
        switch ask { case .choose, .wish: say("Adaption, through your helper"); case .trick(let trick) where trick.says != nil: say("Adaption, through your helper"); case .coach(let own) where own.want == .hear: say("Adaption, through your helper"); case .sellers: say("Square, through your helper"); case .call(let own) where own.yes != nil: caller; case .me(let own) where own.want == .mail: poster; default: say("Your helper") }
    }
    /// All of what an ask says, in words.
    static func line(for ask: RunnerAsk) -> String {
        switch ask {
        case .go(let t):
            let time = t.leave.formatted(Date.FormatStyle(locale: Tongue.current.locale).hour().minute()), place = "\(t.place.name) (\(t.place.area))"
            let purse = (t.purse == nil ? "" : say(", with the number your week's spending is counted under")) + (t.week.map { say(", \(Decimal($0) / 100) dollars at most") } ?? "")
            if case .book(let what, let starts, let party)? = t.yes?.deal?.what, t.items.isEmpty {
                let then = Words(calendar: .current).at(starts), hold = what == RunnerNews.Booking.aTable ? say("Asked it to hold a table at \(place) for \(party) \(then)") : say("Asked it to hold a spot at \(place), \(what), for \(party) \(then)")
                return hold + say(": \(t.want), \(time), \(t.minutes) minutes away") + purse + say(", with your signed yes to it")
            }
            guard !t.items.isEmpty else { return say("Sent it to \(place) about \(t.place.dish.map { "\(t.want) (\($0))" } ?? t.want), \(time), \(t.minutes) minutes away") }
            return say("Asked it to have this ready at \(place): \(t.items.joined(separator: ", ")), \(time), \(t.minutes) minutes away") + purse
                + (t.yes?.deal.map { let price = Words(calendar: .current).price($0.cents); return t.yes?.under == nil ? say(", with your signed yes to it at \(price)") : say(", with a yes this phone signed under the one you gave in advance, at \(price)") } ?? "")
        case .news: return say("Asked for news")
        case .off: return say("Told it you've set off")
        case .stop: return say("Told it to call things off")
        case .pay: return say("Asked if it's paid")
        case .rules: return say("Asked what it may do")
        case .practice: return say("Asked where you can practice today")
        case .trick(let trick):
            let yes = trick.yes?.deal.map { say(", with a yes signed for this alone, at \(Words(calendar: .current).price($0.cents))") } ?? ""
            if let says = trick.says { return say("Wrote this on the made-up shop's website: \u{201C}\(says)\u{201D}") + yes }
            return trick.trick.map { say("Asked it to read a page with the trick \u{201C}\($0)\u{201D} on it") + yes } ?? say("Asked how far the trick is")
        case .coach(let ask):
            guard ask.want == .hear else { return say("Told your coach to forget everything") }
            return switch ask.strolls { case 0: say("Asked your coach what's next"); case 1: say("Told your coach about 1 walk you took or passed on"); case let n: say("Told your coach about \(n) walks you took or passed on") }
        case .permit(let ask): return ask.turnsOn.map { say("Told it that it may order without asking, up to \(Words(calendar: .current).budget($0.each)) an order until \(Words(calendar: .current).date($0.until))") } ?? say("Told it to ask before every order again")
        case .me(let ask):
            return switch ask.want {
            case .join: switch ask.more.through {
                case nil, .apple: say("Asked it to sign you in, with the number Apple has for you in this app")
                case .email: say("Asked it to sign you in, with your email address and the code from there")
                case let way?: say("Asked it to sign you in, with the number \(way.name) has for you")
                }
            case .mail: say("Asked it to send a code to your email address")
            case .leave: say("Asked it to sign you out")
            case .delete: ask.code == nil ? say("Asked it to delete your account") : say("Asked it to delete your account, and to end it at Apple too")
            case .look, nil: say("Asked how your account stands")
            }
        case .ways: return say("Asked which ways to sign in there are")
        case .cards(let some):
            return say("Asked when these are open, what's on their menu and what's on there: \(some.places.map(\.name).joined(separator: ", ")). It got their names, their websites and about where they are. What you're after isn't in it, and neither is where you are.")
        case .wish(let wish, _):
            return say("Asked what kinds of place \u{201C}\(wish.words)\u{201D} could mean. Those words are all it got.")
        case .sellers(let some):
            return say("Asked which restaurants around \(some.area) take orders through Square. That's about where you are, to a kilometer. What you're after isn't in it.")
        case .call(let ask):
            guard let call = ask.yes?.call else { return ask.place.map { say("Asked if \($0.name) can be phoned") } ?? say("Asked how the call is going") }
            return say("Asked it to have \(ask.place?.name ?? call.callee.rawValue) phoned: \(call.items.joined(separator: ", ")), for \(call.name), \(Words(calendar: .current).price(call.most)) at most, with your signed yes to that call. Retell AI makes it.") + (ask.week.map { say(" It counts toward your week, \(Decimal($0) / 100) dollars at most.") } ?? "")
        case .hang: return say("Told it to hang up")
        case .choose(let note):
            func all(_ words: [String]) -> String { words.joined(separator: ", ") }
            let a = note.about, kinds = Kind.inWords(note.places.map(\.kind).reduce(into: []) { if !$0.contains($1) { $0.append($1) } })
            let day = "\(say(kept: a.day.rawValue)), \(say(kept: a.part.rawValue)), \(say(kept: a.sky.rawValue))" + (a.instead.map { ", " + say("instead of \(Swap.said($0.rawValue))") } ?? "")
            let said = [(say("You go out for"), Kind.inWords(a.out)), (say("Not for"), Kind.inWords(a.not)), (say("Suits you"), a.suits.map(\.inWords)), (say("Doesn't suit you"), a.doesnt.map(\.inWords)), (say("Lately"), Kind.inWords(a.lately))]
            let wishes = (a.wishes ?? []).map { "\u{201C}\($0.words)\u{201D}" }.joined(separator: ", ")
            return ([say("Asked which to put first, in a note without a name. It says what kind of day it is: \(day).")] + (wishes.isEmpty ? [] : [say("What you typed: \(wishes).")]) + said.filter { !$1.isEmpty }.map { "\($0): \(all($1))." }
                    + [note.places.contains { $0.sure != nil } ? say("To choose from: \(all(kinds)). For each: how near, when, how long it's open and if that's sure, new or not, alone or not, and how you'd get there") : say("To choose from: \(all(kinds)). For each: how near, when, new or not, alone or not, and how you'd get there")]).joined(separator: " ")
        }
    }

    // MARK: Signing in with Google or Facebook

    static var swapping: String { say("Handed back the code from its page, for the number it has for you") }
    /// Hands back the code their page gave, for a token. It goes to them alone, and our server never hears of the code.
    func swap(_ ask: SignInPage.Swap) async -> Data? {
        await print(ReceiptLine(at: .now, to: ask.through.name, sent: Self.swapping))
        var request = URLRequest(url: ask.url, timeoutInterval: 12); request.httpShouldHandleCookies = false
        if let body = ask.body { request.httpMethod = "POST"; request.httpBody = body; request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type") }
        guard let (data, response) = try? await session.data(for: request), (response as? HTTPURLResponse)?.statusCode == 200, data.count <= 65536 else { return nil }
        return data
    }

    // MARK: The team's own computer

    struct Home: Sendable { var address, key: String }
    /// Set only in a copy built with `ios/Local.xcconfig`, which is never committed.
    static let home = given("SweetWalkHome")
    private static func given(_ name: String) -> Home? {
        guard let address = Bundle.main.object(forInfoDictionaryKey: name) as? String, !address.isEmpty,
              let key = Bundle.main.object(forInfoDictionaryKey: "SweetWalkKey") as? String, key.count >= 43 else { return nil }
        return Home(address: address, key: key)
    }
    /// Which phone it is and what language it speaks is nobody's business there, so that isn't said either. And no cookie ties one request to the next.
    private static func post(_ body: Data, to url: URL, _ key: String) -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: 8); request.httpMethod = "POST"; request.httpBody = body; request.httpShouldHandleCookies = false
        for (name, value) in ["Authorization": "Bearer \(key)", "Content-Type": "application/json", "User-Agent": "detour-app", "Accept-Language": "*"] { request.setValue(value, forHTTPHeaderField: name) }
        return request
    }

    func send(_ answer: PrivateAnswer) async {
        guard let home = Self.home, let url = Self.door(home.address, "answers") else { return }
        await print(ReceiptLine(at: .now, to: say("The people who made this"), sent: say("One answer, maybe a lie: \(answer.json)")))
        _ = try? await URLSession(configuration: .ephemeral).data(for: Self.post(Data(answer.json.utf8), to: url, home.key))
    }

    // MARK: Friends

    /// Where the letters between friends lie. A copy that was built without an address for that has no friends in it, and no trace of them.
    static let friends = given("SweetWalkFriends")
    var friends = Self.friends
    /// Where a link for a friend leads: a small page at the same address.
    var friendPage: URL? { friends.flatMap { Self.door($0.address, "friend") } }

    // MARK: Writing to us

    /// Where people can write to us. A copy that was built without an address for that says nothing about it.
    static let mail = address(Bundle.main.object(forInfoDictionaryKey: "SweetWalkMail") as? String)
    var mail = Self.mail
    /// One address and nothing else, because it ends up in a link.
    static func address(_ text: String?) -> String? { text?.wholeMatch(of: /[A-Za-z0-9._+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+/) == nil ? nil : text }
    /// Opens a letter to us in their own mail app, with a friend's name in it if it's about one. They read all of it before they send it. The app itself sends nothing.
    @MainActor func write(about name: String? = nil) {
        guard let mail else { return }
        print(ReceiptLine(at: .now, to: say("Your mail app"), sent: name.map { say("You began a mail to us about \($0)") } ?? say("You began a mail to us")))
        var letter = URLComponents(); letter.scheme = "mailto"; letter.path = mail
        letter.queryItems = [URLQueryItem(name: "subject", value: name == nil ? "Sweet Walk" : say("Somebody in Sweet Walk"))] + (name.map { [URLQueryItem(name: "body", value: say("This is about \($0).") + "\n\n")] } ?? [])
        // A plus sign in a link can stand for a space.
        letter.percentEncodedQuery = letter.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        if let url = letter.url { browser.mail(url) }
    }

    // MARK: Our privacy policy

    /// What we do with what we hear, on a page of our server's. It's where friends' letters go, or else where the helper works. A helper on your own network has no pages, and then nobody but you hears anything.
    var policy: URL? { friends.flatMap { Self.door($0.address, "privacy") } ?? runner.flatMap { Self.door($0.address, "privacy") }.flatMap { $0.scheme == "https" ? $0 : nil } }
    /// Over the app, in Apple's own browser. Our server hears that somebody at this network looks at it, so that's on the record like everything else.
    @MainActor func readPolicy() {
        guard let policy else { return }
        print(ReceiptLine(at: .now, to: say("The people who made this"), sent: say("You opened our privacy policy")))
        browser.sheet(policy)
    }

    /// Apple's own terms for what's bought in an app. They're the ones that go for the paid plan, because we have no others.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    @MainActor func readTerms() {
        print(ReceiptLine(at: .now, to: "Apple", sent: say("You opened Apple's terms for apps")))
        browser.sheet(Self.terms)
    }

    /// The way there on Apple Maps, which is always told both ends. With one of them missing it goes by where it thinks the phone is, and without a yes to that it has no way to show. When nobody knows where it starts, the place itself comes up, and they can say it there.
    @MainActor func showTheWay(to spot: Spot, from start: WayStart) {
        func end(_ name: String, _ at: Dot) -> MKMapItem { let item = MKMapItem(location: CLLocation(latitude: at.latitude, longitude: at.longitude), address: nil); item.name = name; return item }
        let from: MKMapItem, sent: String
        switch start {
        case .phone: from = .forCurrentLocation(); sent = say("You opened directions to \(spot.name)")
        case .typed(let place): from = end(place.name.capitalizedFirst, place.at); sent = say("You opened directions from \(place.name) to \(spot.name)")
        case .nobodyKnows: return show(spot, in: .apple)
        }
        print(ReceiptLine(at: .now, to: say("Apple Maps"), sent: sent))
        browser.way(from, end(spot.name, spot.at), [MKLaunchOptionsDirectionsModeKey: spot.way == .bike ? MKLaunchOptionsDirectionsModeCycling : MKLaunchOptionsDirectionsModeWalking])
    }
    /// The way there in Google Maps or Waze, for whoever picked one of those. `spot` is the place as OpenStreetMap has it, because Apple's never goes to another app. Apple Maps is asked as above.
    @MainActor func showTheWay(to spot: Spot, from start: WayStart, in app: MapsApp) {
        guard app != .apple else { return showTheWay(to: spot, from: start) }
        // Waze always starts from where the phone is.
        let typed: Whereabouts? = if case .typed(let place) = start, app == .google { place } else { nil }
        print(ReceiptLine(at: .now, to: app.name, sent: typed.map { say("You opened directions from \($0.name) to \(spot.name)") } ?? say("You opened directions to \(spot.name)")))
        if let url = app.way(to: spot.at, from: typed?.at, by: spot.way, door: Self.start(of: app)) { browser.maps(url) }
    }
    /// The place's own page on Apple Maps, where people can see its hours.
    @MainActor func lookUp(_ spot: Spot) {
        print(ReceiptLine(at: .now, to: say("Apple Maps"), sent: say("You opened \(spot.name) to see its hours")))
        if let url = MapsApp.apple.link(to: spot.name, at: spot.at, from: Self.start(of: .apple)) { browser.maps(url) }
    }
    /// The apps for maps on this phone besides Apple's.
    @MainActor var otherMaps: [MapsApp] { MapsApp.allCases.filter { $0.scheme != nil && browser.has(Self.start(of: $0)) } }
    private static func start(of app: MapsApp) -> URL { app.scheme.flatMap { URL(string: "\($0)://") } ?? URL(string: "https://maps.apple.com/")! }
    /// A place as OpenStreetMap has it, from the squares of the map that are here already, so nobody is asked. Nil means that only Apple's map may show it.
    func openly(_ spot: Spot) -> Spot? {
        let near = Square.covering([spot.at], margin: 200, atMost: 4).compactMap { kept($0, atMost: .infinity)?.ground }
        return Ground.same(spot.name, at: spot.at, on: near).flatMap { thing in thing.name.map { Spot(name: $0, latitude: thing.at.latitude, longitude: thing.at.longitude, minutes: spot.minutes, way: spot.way) } }
    }
    /// Shows a place in a maps app. Whoever makes that app hears which place, and nothing else.
    @MainActor func show(_ spot: Spot, in app: MapsApp) {
        print(ReceiptLine(at: .now, to: app.name, sent: say("You opened \(spot.name) on the map")))
        if let url = app.link(to: spot.name, at: spot.at, from: Self.start(of: app)) { browser.maps(url) }
    }
    /// A page of the place's, or of a service it uses. Whoever has that service's app gets it there, with their own name and table in it. Everybody else gets it over the board.
    @MainActor func open(_ page: Page) {
        print(ReceiptLine(at: .now, to: page.by ?? page.url.host() ?? "", sent: say("You opened their page")))
        guard page.hasApp else { return browser.sheet(page.url) }
        Task { if await !browser.app(page.url) { browser.sheet(page.url) } }
    }
    /// Whether there's anything on this device to call with, and to send a message with.
    @MainActor var reach: (calls: Bool, texts: Bool) { (browser.has(URL(string: "tel:")!), browser.canText()) }
    /// The place's number. iOS has the call and the message from here on, and only they can start the one or send the other. The number is one that `Page` has looked at, and the words are ours.
    @MainActor func ask(at page: Page, _ words: String) async -> Bool {
        guard let number = page.number else { return false }
        print(ReceiptLine(at: .now, to: number.text, sent: page.isText ? say("You opened a message to them. You send it, not the app") : say("You opened a call to them")))
        return page.isText ? await browser.text(number.dialed, words) : await browser.call(page.url)
    }
    /// The page somebody's words are from.
    @MainActor func open(_ origin: Origin) {
        print(ReceiptLine(at: .now, to: origin.url.host() ?? "", sent: say("You opened their page")))
        browser.sheet(origin.url)
    }
    /// Square's own page, where they pay for an order themselves. It's always the sheet, so the address is in sight and nobody but them can look into it. It comes back once that's closed.
    /// Where the page is stays out of the record, because whoever has the link can open it.
    @MainActor func pay(on page: Checkout) async {
        print(ReceiptLine(at: .now, to: "Square", sent: Self.toSquare))
        await browser.visit(page.url)
    }
    /// A restaurant's own page is Square's too.
    static var toSquare: String { say("You opened Square's page to pay on, where Square sees your order and what you type") }
    /// The ways to open a page. The sheet is Apple's own browser: it shows the address, and nobody but them can look into it.
    struct Browser: Sendable {
        /// False when nobody has an app for it.
        var app: @MainActor @Sendable (URL) async -> Bool = { await UIApplication.shared.open($0, options: [.universalLinksOnly: true]) }
        var sheet: @MainActor @Sendable (URL) -> Void = { lay(SFSafariViewController(url: $0)) }
        /// Apple Maps has these itself, and so does every other app for maps.
        var maps: @MainActor @Sendable (URL) -> Void = { UIApplication.shared.open($0) }
        /// The way from one place to another, in Apple Maps.
        var way: @MainActor @Sendable (_ from: MKMapItem, _ to: MKMapItem, [String: Any]) -> Void = { MKMapItem.openMaps(with: [$0, $1], launchOptions: $2) }
        /// Whether there's an app for it.
        var has: @MainActor @Sendable (URL) -> Bool = { UIApplication.shared.canOpenURL($0) }
        /// The phone. iOS shows them the number and asks before it dials.
        var call: @MainActor @Sendable (URL) async -> Bool = { await UIApplication.shared.open($0) }
        /// iOS's own sheet for a message, with that in it. True once they've sent it, which nothing but their own tap can.
        var text: @MainActor @Sendable (_ to: String, _ words: String) async -> Bool = { await Outside.message($1, to: $0) }
        var canText: @MainActor @Sendable () -> Bool = { MFMessageComposeViewController.canSendText() }
        /// So does whatever mail app they use. Without one, the phone offers to get Apple's back.
        var mail: @MainActor @Sendable (URL) -> Void = { UIApplication.shared.open($0) }
        /// The same sheet, until it's closed.
        var visit: @MainActor @Sendable (URL) async -> Void = { url in await Outside.visit { _ in SFSafariViewController(url: url) } }
    }
    /// Lays the sheet for a message over whatever is up, and says whether they've sent it.
    @MainActor static func message(_ words: String, to number: String) async -> Bool {
        guard MFMessageComposeViewController.canSendText() else { return false }
        let post = Post(); await visit { close in post.sheet(words, to: number, close) }; return post.isSent
    }
    /// The same sheet with a picture in it and nobody to send it to yet. They pick who gets it.
    @MainActor static func message(with picture: Data) async { let post = Post(); await visit { close in post.sheet(with: picture, close) } }
    @MainActor static var canSendPictures: Bool { MFMessageComposeViewController.canSendText() && MFMessageComposeViewController.canSendAttachments() }
    @MainActor private final class Post: NSObject, @MainActor MFMessageComposeViewControllerDelegate {
        private(set) var isSent = false
        private var close: () -> Void = {}
        func sheet(_ words: String, to number: String, _ close: @escaping () -> Void) -> UIViewController {
            self.close = close
            let sheet = MFMessageComposeViewController(); sheet.recipients = [number]; sheet.body = words; sheet.messageComposeDelegate = self; return sheet
        }
        func sheet(with picture: Data, _ close: @escaping () -> Void) -> UIViewController {
            self.close = close
            let sheet = MFMessageComposeViewController(); sheet.addAttachmentData(picture, typeIdentifier: "public.png", filename: "Sweet Walk.png"); sheet.messageComposeDelegate = self; return sheet
        }
        func messageComposeViewController(_ sheet: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) { isSent = result == .sent; close() }
    }
    /// Lays a page over whatever is up and waits until it's gone, because they closed it or because nobody needs it any more. Then this was cancelled, and it goes by itself.
    @MainActor static func visit(_ page: (_ close: @escaping @MainActor () -> Void) -> UIViewController) async {
        let visit = Visit(), page = page { visit.close() }
        await withTaskCancellationHandler { await withCheckedContinuation { visit.begin(page, $0) } } onCancel: { Task { @MainActor in visit.close() } }
    }
    @MainActor private final class Visit: NSObject, @MainActor SFSafariViewControllerDelegate, UIAdaptivePresentationControllerDelegate {
        private weak var page: UIViewController?
        private var over: CheckedContinuation<Void, Never>?
        func begin(_ page: UIViewController, _ over: CheckedContinuation<Void, Never>) {
            self.page = page; self.over = over
            (page as? SFSafariViewController)?.delegate = self; page.presentationController?.delegate = self
            lay(page)
            // Paid already, or there's no window to put it in.
            if Task.isCancelled { close() } else if page.presentingViewController == nil { end() }
        }
        /// With anything that's come up over it.
        func close() { page?.presentingViewController?.dismiss(animated: true); end() }
        private func end() { over?.resume(); over = nil }
        func safariViewControllerDidFinish(_ page: SFSafariViewController) { end() }
        func presentationControllerDidDismiss(_ page: UIPresentationController) { end() }
    }
    /// Over whatever is up.
    @MainActor static func lay(_ sheet: UIViewController) {
        guard var front = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first else { return }
        while let next = front.presentedViewController { front = next }
        front.present(sheet, animated: true)
    }
}

/// The way to the letters between friends. They were sealed before they got here, so what's in one is on the receipt in the words that came along.
extension Outside: Carrier {
    func carry(_ ask: Data, line: String) async throws -> (status: Int, body: Data) { try await carry(ask, line: line, to: say("Our mailbox for friends")) }
    fileprivate func carry(_ ask: Data, line: String, to whom: String) async throws -> (status: Int, body: Data) {
        guard let friends, let url = Self.door(friends.address, "friends") else { throw URLError(.badURL) }
        await print(ReceiptLine(at: .now, to: whom, sent: line))
        let (body, answer) = try await session.data(for: Self.post(ask, to: url, friends.key))
        guard let status = (answer as? HTTPURLResponse)?.statusCode else { throw URLError(.badServerResponse) }
        return (status, body)
    }
}

/// The same way for the coach's bell. Whoever has no friends in here reads who it went to, too.
struct CoachsWay: Carrier {
    let outside: Outside
    func carry(_ ask: Data, line: String) async throws -> (status: Int, body: Data) { try await outside.carry(ask, line: line, to: say("Our server")) }
}

/// Whose map a tip is from, in the words OpenFreeMap asks for. The names open their pages.
struct MapCredit: View {
    /// The words are small, so each link can be hit well beyond them. That takes no room on the page. It's mostly below, because the tips are right above, and they can be tapped too.
    fileprivate static let around = EdgeInsets(top: 7, leading: 0, bottom: 23, trailing: 0)
    @Environment(\.paint) private var paint
    var body: some View {
        // Rows close up again where the links' extra room would push them apart, so a second line costs the page little more than that one line.
        // They stay far enough apart that the room below one name ends before the middle of the next, or whoever listens there hears the one above.
        Wrap(spacing: 2, rows: 9 - Self.around.top - Self.around.bottom) {
            Link(destination: URL(string: "https://openfreemap.org")!) { Text("OpenFreeMap").padding(Self.around).contentShape(.rect) }
            Link(destination: URL(string: "https://www.openmaptiles.org/")!) { Text("\u{00A9} OpenMapTiles").padding(Self.around).contentShape(.rect) }
            Text(say("Data from")).padding(Self.around)
            Link(destination: URL(string: "https://www.openstreetmap.org/copyright")!) { Text("OpenStreetMap").padding(Self.around).contentShape(.rect) }
        }
        .font(.system(.footnote, design: .rounded, weight: .medium)).tint(paint.paintColor).foregroundStyle(paint.paintColor)
        .padding(EdgeInsets(top: -Self.around.top, leading: 0, bottom: -Self.around.bottom, trailing: 0))
    }
}

/// Whose list says what has closed. The name opens their page.
struct ListCredit: View {
    @Environment(\.paint) private var paint
    var body: some View {
        let around = MapCredit.around
        Wrap(spacing: 4, rows: 1 - around.top - around.bottom) {
            Text(say("We also hear what has closed from")).padding(around)
            Link(destination: URL(string: "https://overturemaps.org")!) { Text("Overture Maps Foundation").padding(around).contentShape(.rect) }
        }
        .font(.system(.footnote, design: .rounded, weight: .medium)).tint(paint.paintColor).foregroundStyle(paint.paintColor)
        .padding(EdgeInsets(top: -around.top, leading: 0, bottom: -around.bottom, trailing: 0))
    }
}

/// Asks a friend along, with the sign itself as the invitation. They need nothing installed.
struct InviteButton: View {
    let outing: Outing
    let model: StallModel
    /// Beside a friend who's along already, or in place of all of them.
    var isAnother = false
    var body: some View {
        ShareLink(item: Invitation(outing: outing), subject: Text(outing.words.capitalizedFirst), message: Text(model.words.invitation(outing, now: model.now)),
                  preview: SharePreview(outing.words.capitalizedFirst, image: Invitation(outing: outing))) {
            Text(isAnother ? say("Invite another friend") : outing.named.map { say("Ask \($0) along") } ?? say("Invite a friend"))
        }
        .simultaneousGesture(TapGesture().onEnded { model.opened(outing) })
    }
}

/// Hands the link for adding a friend to the phone's own share sheet. It says who made the app and nothing about you.
struct AddButton: View {
    let link: URL
    let model: StallModel
    var body: some View {
        ShareLink(item: link, message: Text(say("Be friends on Sweet Walk?"))) { Text(say("Share my friend link")) }
            .buttonStyle(PaintedButton())
            .simultaneousGesture(TapGesture().onEnded { model.openedLink() })
    }
}

/// Where the picture can go, an icon for each. The apps have their own ways to say what becomes of it there. This one never learns where it went, or whether it did.
struct SharePicture: View {
    let poster: Poster, cut: Poster.Cut
    let model: StallModel
    /// Their friends in the app, if there are any. They get no picture, only what the next page says.
    var toFriends: (@MainActor () -> Void)?
    @State private var hasStories = false
    @State private var isCopied = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if hasStories { Button { opened(); if let it = png { Task { await Stories.open(it, isWhole: cut == .tall, on: poster.paint) } } } label: { icon(say("Stories"), Image("Instagram").renderingMode(.template).resizable()) } }
            if Outside.canSendPictures { Button { opened(); if let it = png { Task { await Outside.message(with: it) } } } label: { icon(say("Messages"), Image(systemName: "message.fill")) } }
            if let toFriends { Button(action: toFriends) { icon(say("My friends"), Image(systemName: "person.2.fill")) } }
            Button { copy() } label: { icon(isCopied ? say("Copied") : say("Copy"), Image(systemName: isCopied ? "checkmark" : "square.on.square")) }
            ShareLink(item: Picture(poster: poster, cut: cut), preview: SharePreview("Sweet Walk", image: Picture(poster: poster, cut: cut))) { icon(say("More"), Image(systemName: "square.and.arrow.up")) }
                .simultaneousGesture(TapGesture().onEnded { if isEnabled { opened() } })
        }
        .buttonStyle(.plain).opacity(isEnabled ? 1 : 0.4)
        .accessibilityElement(children: .contain).accessibilityLabel(say("Where it's going"))
        .task { hasStories = await Stories.isThere() }
        // Another picture hasn't been copied yet.
        .onChange(of: poster) { isCopied = false }.onChange(of: cut) { isCopied = false }
    }
    private var png: Data? { try? Picture(poster: poster, cut: cut).png() }
    private func opened() { model.openedPicture(of: poster.spoken) }
    private func copy() {
        guard let png else { return }
        UIPasteboard.general.setData(png, forPasteboardType: "public.png"); withAnimation(.quick) { isCopied = true }
        AccessibilityNotification.Announcement(say("Copied")).post()
    }
    private func icon(_ name: String, _ image: Image) -> some View { ShareIcon(name: name, image: image) }
}
/// A round icon with its name under it. They share the row, so the names only grow so far, and a long press shows them large.
private struct ShareIcon: View {
    let name: String, image: Image
    @Environment(\.paint) private var paint
    var body: some View {
        VStack(spacing: 5) {
            image.font(.system(size: 23, weight: .bold)).scaledToFit().frame(width: 27, height: 27).foregroundStyle(paint.groundColor).frame(width: 54, height: 54).background(paint.paintColor, in: .circle).accessibilityHidden(true)
            Text(name).font(.system(.footnote, design: .rounded, weight: .bold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge).frame(maxWidth: .infinity).contentShape(.rect)
        .accessibilityElement(children: .ignore).accessibilityLabel(name)
        .modifier(ShowsLarge(name: name))
    }
}

/// Instagram's own way for a picture into somebody's story: it lies on the clipboard for a moment, and Instagram opens with it. They post it there themselves, or don't.
/// Meta's page about it is "Sharing to Stories", under Instagram Platform.
enum Stories {
    /// The number Meta knows this app by. Instagram turns away whoever comes without one. It's no secret: the secret that belongs to it is needed for nothing here, and isn't here.
    static let app = "1206339238584205"
    private static var door: URL { URL(string: "instagram-stories://share?source_application=\(app)")! }
    /// Only with Instagram on the phone. And until it's been seen to work on one, only in a copy that isn't from the App Store.
    @MainActor static func isThere() async -> Bool { UIApplication.shared.canOpenURL(door) ? await AppleShop.isToTry() : false }
    /// A tall one is all of the story. Any other lies on a ground of its own color, where they can move it.
    static func parts(_ picture: Data, isWhole: Bool, on paint: Paint) -> [String: Any] {
        let name = "com.instagram.sharedSticker.", ground = String(format: "#%06X", paint.ground)
        return isWhole ? [name + "backgroundImage": picture] : [name + "stickerImage": picture, name + "backgroundTopColor": ground, name + "backgroundBottomColor": ground]
    }
    @MainActor static func open(_ picture: Data, isWhole: Bool, on paint: Paint) async {
        UIPasteboard.general.setItems([parts(picture, isWhole: isWhole, on: paint)], options: [.expirationDate: Date.now.addingTimeInterval(300)])
        _ = await UIApplication.shared.open(door)
    }
}

/// A finished walk as a picture.
struct Picture: Transferable {
    let poster: Poster, cut: Poster.Cut
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { try await $0.png() }
            .suggestedFileName("Sweet Walk.png")
    }
    @MainActor func png() throws -> Data { try draw(PosterView(poster: poster, cut: cut)) }
}

/// The sign as a picture, with where and when. Only the person it's sent to sees it.
struct Invitation: Transferable {
    let outing: Outing
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { try await $0.png() }
            .suggestedFileName("Sweet Walk.png")
    }
    @MainActor func png() throws -> Data {
        let paint = outing.paint, words = Words(), sign = words.sign(outing)
        let page = ZStack(alignment: .topLeading) {
            SignShape(Board.plan(sign, width: 904, height: 740, priced: false)).frame(width: 904, height: 740)
            MinutesRing(minutes: outing.minutes, way: outing.way).frame(width: 330, height: 330).offset(x: -10, y: 780)
            HStack(spacing: 14) { LogoMark().frame(width: 72, height: 72); Text("Sweet Walk").font(.system(size: 40, weight: .heavy, design: .rounded)) }.frame(width: 540, alignment: .trailing).offset(x: 364, y: 1010)
            Text(words.card(outing, now: .now)).font(.system(size: 52, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.5).frame(width: 904, alignment: .leading).offset(y: 1130)
        }
        .foregroundStyle(paint.paintColor).padding(88).frame(width: 1080, height: 1350, alignment: .topLeading).background(paint.groundColor)
        return try draw(page)
    }
}

@MainActor private func draw(_ page: some View) throws -> Data {
    guard let picture = ImageRenderer(content: page).uiImage?.pngData() else { throw CocoaError(.fileWriteUnknown) }
    return picture
}
