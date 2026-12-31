@testable import SweetWalkCore
import CryptoKit
import Foundation
import MapKit
import Synchronization
import Testing
@testable import SweetWalk

/// Catches every web request the app makes, and answers with a saved forecast, a saved square of the map, or whatever `runner` says.
/// Several come at once, each on a thread of its own, so everything it keeps is behind one lock. Without one some got lost, and now and then the whole app died of it.
final class Tap: URLProtocol, @unchecked Sendable {
    private struct Kept: Sendable {
        var requests: [URLRequest] = [], asks: [RunnerAsk] = [], letters: [String] = [], wire: [Data] = []
        var runner: @Sendable (Door.Ask) -> Data? = { _ in nil }, friends: @Sendable (Data) -> Data? = { _ in nil }, answers: @Sendable (URLRequest) -> (Int, Data)? = { _ in nil }, hangs: @Sendable (URLRequest) -> Bool = { _ in false }
    }
    private static let kept = Mutex(Kept())
    static var requests: [URLRequest] { get { kept.withLock(\.requests) } set { kept.withLock { $0.requests = newValue } } }
    /// What the runner was told, and what it answers. No answer is a 404, like the real one.
    static var asks: [RunnerAsk] { get { kept.withLock(\.asks) } set { kept.withLock { $0.asks = newValue } } }
    /// The same, to the letter, once it's unsealed. And what went over the wire.
    static var letters: [String] { kept.withLock(\.letters) }
    static var wire: [Data] { kept.withLock(\.wire) }
    static func clean() { kept.withLock { $0 = Kept(runner: $0.runner) } }
    static var runner: @Sendable (Door.Ask) -> Data? { get { kept.withLock(\.runner) } set { kept.withLock { $0.runner = newValue } } }
    /// What the mailbox for friends says.
    static var friends: @Sendable (Data) -> Data? { get { kept.withLock(\.friends) } set { kept.withLock { $0.friends = newValue } } }
    /// What Google and Facebook say to whoever swaps a code.
    static var answers: @Sendable (URLRequest) -> (Int, Data)? { get { kept.withLock(\.answers) } set { kept.withLock { $0.answers = newValue } } }
    /// A request that nobody ever answers.
    static var hangs: @Sendable (URLRequest) -> Bool { get { kept.withLock(\.hangs) } set { kept.withLock { $0.hangs = newValue } } }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let request = request; Self.kept.withLock { $0.requests.append(request) }
        if Self.hangs(request) { return }
        if request.url!.path() == "/runner" {
            let bytes = sent, ask = Door.open(bytes), letter = ask.map { _ in String(decoding: Sealed.open(bytes, Door.link.asks)!, as: UTF8.self) }
            Self.kept.withLock { $0.wire.append(bytes); if let ask, let letter { $0.asks.append(ask.say); $0.letters.append(letter) } }; return answer(ask.flatMap { Self.runner($0) })
        }
        if request.url!.path() == "/friends" { let bytes = sent; Self.kept.withLock { $0.wire.append(bytes) }; return answer(Self.friends(bytes)) }
        if request.url!.host() == "tiles.openfreemap.org" { return answer(request.url!.pathExtension == "pbf" ? try? Data(contentsOf: Self.square) : Data(#"{"tiles":["https://tiles.openfreemap.org/planet/1/{z}/{x}/{y}.pbf"]}"#.utf8)) }
        if ["oauth2.googleapis.com", "graph.facebook.com"].contains(request.url!.host()) { let said = Self.answers(request); return answer(said?.1, said?.0) }
        let url = request.url!, start = Calendar.current.startOfDay(for: .now), iso = ISO8601DateFormatter()
        let body: String = if url.path().contains("alerts") { #"{"features":[]}"# }
            else if url.path().contains("/points") { #"{"properties":{"forecastHourly":"https://api.weather.gov/gridpoints/ABC/1,2/forecast/hourly"}}"# }
            else { #"{"properties":{"periods":["# + (0..<48).map { #"{"startTime":"\#(iso.string(from: start + Double($0) * 3600))","endTime":"\#(iso.string(from: start + Double($0 + 1) * 3600))","temperature":61.0,"temperatureUnit":"F","windSpeed":"5 mph","probabilityOfPrecipitation":{"value":5},"shortForecast":"Sunny"}"# }.joined(separator: ",") + "]}}" }
        answer(Data(body.utf8))
    }
    private func answer(_ body: Data?, _ status: Int? = nil) {
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status ?? (body == nil ? 404 : 200), httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body ?? Data()); client?.urlProtocolDidFinishLoading(self)
    }
    /// By the time a request gets here, its body has been turned into a stream.
    private var sent: Data {
        guard let stream = request.httpBodyStream else { return request.httpBody ?? Data() }
        stream.open(); defer { stream.close() }
        var all = Data(), some = [UInt8](repeating: 0, count: 4096)
        while case let n = stream.read(&some, maxLength: some.count), n > 0 { all.append(contentsOf: some[..<n]) }
        return all
    }
    static let square = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../SweetWalkKit/Tests/Fixtures/squares/grant-park-14-4204-6089.pbf").standardizedFileURL
    override func stopLoading() {}
}

/// The runner's end of the link.
enum Door {
    struct Ask: Decodable { var id: UUID, say: RunnerAsk }
    static let link = Sealed(key: SealedTests.shared.key)!
    static func open(_ sent: Data) -> Ask? { Sealed.open(sent, link.asks).flatMap { try? RunnerJSON.decoder.decode(Ask.self, from: $0) } }
    static func seal(_ news: some Encodable, to id: UUID) -> Data { try! Sealed.seal(Sealed.padded(RunnerJSON.encoder.encode(news), to: 2048), link.answers, about: id.uuidString) }
}

@Suite(.serialized) @MainActor struct OutsideTests {
    static func session() -> URLSession { let c = URLSessionConfiguration.ephemeral; c.protocolClasses = [Tap.self]; return URLSession(configuration: c) }

    @Test func theForecastServiceOnlyLearnsTheArea() async throws {
        Tap.requests = []
        var lines: [(ReceiptLine, Int)] = []
        let outside = Outside(session: Self.session()) { lines.append(($0, Tap.requests.count)) }
        let sky = try await outside.sky(over: Here(latitude: 45.523062, longitude: -122.676482))
        #expect(sky.hours.count == 48)
        let sent = Tap.requests.map { $0.url!.absoluteString }.joined(separator: " ")
        #expect(sent.contains("45.52,-122.68") && !sent.contains("45.523") && !sent.contains("122.676"), "\(sent)")
        #expect(lines.count == 1 && lines[0].1 == 0, "the receipt is written before anything is sent")
        #expect(lines[0].0.sent.contains("45.52,-122.68") && lines[0].0.to == "US weather service")
        for r in Tap.requests { #expect(r.url?.host() == "api.weather.gov" && r.value(forHTTPHeaderField: "User-Agent") == "detour-app") }
    }
    /// Now and then the forecast service takes many seconds over one of the three questions, and answers the same one at once when it's asked again. Without its warnings there's no forecast, so nobody goes on without them either.
    @Test func aForecastThatHangsIsAskedForAgain() async throws {
        Tap.clean(); let first = Allowance(1); Tap.hangs = { $0.url!.path().contains("alerts") && first.take() }; defer { Tap.hangs = { _ in false } }
        let start = ContinuousClock.now, sky = try await Outside(session: Self.session()) { _ in }.sky(over: Here(latitude: 45.523062, longitude: -122.676482))
        #expect(sky.hours.count == 48 && ContinuousClock.now - start < .seconds(8) && Tap.requests.count { $0.url!.path().contains("alerts") } == 2 && Tap.requests.count == 4)
    }
    @Test func areasAreRoundedToAboutAKilometer() {
        #expect(Outside.area(Here(latitude: 40.0001, longitude: -74.9999)) == "40,-75"); #expect(Outside.area(Here(latitude: 45.5, longitude: -122.05)) == "45.5,-122.05")
    }
    @Test func thisCopyHasNowhereToSendAnswers() async {
        // Copies built without Local.xcconfig can't report anything, whatever the switch says.
        guard Outside.home == nil else { return }
        Tap.requests = []
        var r = SplitMix(1), lines = 0
        await Outside(session: Self.session()) { _ in lines += 1 }.send(PrivateAnswer(.worth, truth: true, using: &r))
        #expect(Tap.requests.isEmpty && lines == 0)
    }
    /// What's round the corner of a place comes from the one square of the map it's on. The phone keeps that, so asking again asks nobody.
    @Test func aSquareIsFetchedOnce() async {
        Tap.requests = []
        var lines: [(String, Int)] = [], outside = Outside(session: Self.session()) { lines.append(("\($0.to): \($0.sent)", Tap.requests.count)) }; outside.drawer = .temporaryDirectory.appending(path: "some squares \(UUID())")
        for _ in 0..<2 { let tips = await outside.things(around: Spot(name: "Kite Hill", latitude: 41.8758, longitude: -87.6189, minutes: 14)); #expect(tips.contains { $0.line == "Buckingham Fountain is close by." && $0.source == .map }) }
        #expect(Tap.requests.map { $0.url!.path() } == ["/planet", "/planet/1/14/4204/6089.pbf"], "the address and the square, once: \(Tap.requests.map { $0.url!.absoluteString })")
        #expect(lines.map(\.0) == ["OpenFreeMap: Asked for a square of the map, about a mile wide"] && lines.first?.1 == 0, "the receipt is written before anything is sent")
    }
    /// A map is Apple's own and fetches its streets itself. All the app does is say so, for each place once, and never where that is.
    @Test func theReceiptSaysWhichMapComesUp() {
        Tap.requests = []; var said: [String] = []; let outside = Outside(session: Self.session()) { said.append("\($0.to): \($0.sent)") }
        outside.unfold(around: "Lucky Fold"); outside.unfold(around: nil)
        #expect(said == ["Apple Maps: Asked for a map of the streets around Lucky Fold", "Apple Maps: Asked for a map of the streets around your places, and wherever you move it"]); #expect(Tap.requests.isEmpty)
    }
}

/// What crosses the Wi-Fi to the runner, and what counts as an answer.
extension OutsideTests {
    func outside(_ print: @escaping @MainActor @Sendable (ReceiptLine) -> Void = { _ in }) -> Outside { var o = Outside(session: Self.session(), print: print); o.runner = .init(address: "192.168.1.20:8790", sealed: Door.link); return o }
    private static func trip(_ site: String? = "https://luckyfold.example/") -> RunnerAsk.Trip { .init(trip: UUID(), want: "dumplings", items: [], place: .init(name: "Lucky Fold", site: site, area: "45.52,-122.68"), leave: Date(timeIntervalSince1970: 1_798_057_800), minutes: 14) }

    /// The app carries the words the judge goes by, and reads what the map says about a place.
    @Test func theMapsAnswersAreCheckedBeforeTheyCount() {
        func place(_ name: String, _ kind: MKPointOfInterestCategory?) -> MKMapItem { let item = MKMapItem(location: CLLocation(latitude: 45, longitude: -122), address: nil); item.name = name; item.pointOfInterestCategory = kind; return item }
        let found = [place("Hot Dog Harry", .restaurant), place("Elm Park Inn", .hotel), place("Riverside Dog Park", .park), place("River View Apartments", nil)]
        #expect(Outside.fitting(Lookup(query: "dog park"), found).map(\.name) == ["Riverside Dog Park"])
        #expect(Outside.fitting(Lookup(query: "river"), found).map(\.name) == ["Riverside Dog Park"])
        #expect(Outside.fitting(Lookup(query: "something hot", foodOnly: true), [found[0]]).map(\.name) == ["Hot Dog Harry"])
        #expect(Outside.fitting(Lookup(query: "park"), [found[2], place("The Elm Park Building", nil)]).map(\.name) == ["Riverside Dog Park"])
    }
    @Test func theRunnerGetsOneSealedMessage() async throws {
        Tap.requests = []; Tap.asks = []; var lines: [(String, Int)] = []
        let trip = Self.trip(), news = RunnerNews(trip: trip.trip, state: .out)
        Tap.runner = { Door.seal(news, to: $0.id) }
        #expect(await outside { lines.append(("\($0.to): \($0.sent)", Tap.requests.count)) }.ask(.go(trip)) == news)
        #expect(Tap.asks == [.go(trip)]); let request = try #require(Tap.requests.first)
        #expect(Tap.requests.count == 1 && request.url?.absoluteString == "http://192.168.1.20:8790/runner" && request.httpMethod == "POST")
        let line = try #require(lines.first); #expect(lines.count == 1 && line.1 == 0, "the receipt is written before anything is sent")
        for part in ["Your helper", "Lucky Fold", "45.52,-122.68", "dumplings", "14 minutes"] { #expect(line.0.contains(part), "\(part) was sent, so the receipt says so") }
        var order = trip; order.items = ["dumplings"]; #expect(!Outside.line(for: .go(order)).contains("number")); order.purse = UUID()
        #expect(Outside.line(for: .go(order)).contains("the number your week's spending is counted under"), "that was sent too")
        order.week = 1500; #expect(Outside.line(for: .go(order)).hasSuffix(", 15 dollars at most"), "and so was that")
        order.yes = try Yes(to: Deal(trip: trip.trip, shop: "luckyfold.example", what: .order(["dumplings"], cents: 950)), with: Staged.pens.new(), now: .now)
        #expect(Outside.line(for: .go(order)).hasSuffix(", 15 dollars at most, with your signed yes to it at $9.50"), "and the yes itself")
    }
    /// A table's yes goes to the helper too, with the same number beside it.
    @Test func theReceiptSaysWhatATableTook() throws {
        var hold = Self.trip(); hold.purse = UUID(); hold.week = 1500
        hold.yes = try Yes(to: Deal(trip: hold.trip, shop: "luckyfold.example", what: .book("a table", starts: hold.leave + 900, party: 2)), with: Staged.pens.new(), now: .now)
        let line = Outside.line(for: .go(hold)), then = Words(calendar: .current).at(hold.leave + 900)
        #expect(line.hasPrefix("Asked it to hold a table at Lucky Fold (45.52,-122.68) for 2 \(then): dumplings, ") && line.hasSuffix(", 14 minutes away, with the number your week's spending is counted under, 15 dollars at most, with your signed yes to it"), "\(line)")
        hold.yes = try Yes(to: Deal(trip: hold.trip, shop: "luckyfold.example", what: .book("open mic", starts: hold.leave + 900, party: 1)), with: Staged.pens.new(), now: .now)
        #expect(Outside.line(for: .go(hold)).hasPrefix("Asked it to hold a spot at Lucky Fold (45.52,-122.68), open mic, for 1 \(then): "))
    }
    /// Somebody who has the service's app has their name in there. Everybody else gets the page in Apple's browser, over the app, and so does every page that has no app. The phone itself sends nothing.
    @Test func aPageOpensInTheirAppOrOverOurs() async throws {
        Tap.requests = []
        for (link, by, hasApp) in [(RunnerNews.Link(to: .order, url: "https://luckyfold.example/order"), nil, false), (.init(to: .order, url: "https://www.toasttab.com/lucky-fold", by: "Toast"), "Toast", false),
                                   (.init(to: .table, url: "https://resy.com/lucky-fold", by: "Resy"), "Resy", true), (.init(to: .spot, url: "https://luma.com/open-mic", by: "Luma"), "Luma", true)] as [(RunnerNews.Link, String?, Bool)] {
            let page = try #require(Page(link, for: Spot(name: "Lucky Fold", latitude: 45.52, longitude: -122.68, minutes: 14, site: "https://luckyfold.example/")))
            for isInstalled in [true, false] {
                var said: [String] = [], went: [String] = [], one = outside { said.append("\($0.to): \($0.sent)") }
                one.browser = .init(app: { went.append("app \($0)"); return isInstalled }, sheet: { went.append("sheet \($0)") }); one.open(page)
                #expect(said == ["\(by ?? "luckyfold.example"): You opened their page"], "and that's on the receipt")
                let ways = hasApp ? isInstalled ? ["app \(link.url)"] : ["app \(link.url)", "sheet \(link.url)"] : ["sheet \(link.url)"]
                try await until { went.count >= ways.count }; #expect(went == ways)
            }
        }
        #expect(Tap.requests.isEmpty)
    }
    /// Where there's nothing to book on they call, or send a message themselves. iOS gets the number and our words, the receipt has the number, and the phone itself sends nothing.
    @Test func theirNumberGoesToTheDialerOrIntoAMessage() async throws {
        Tap.requests = []
        for (runner, url, sent) in [("call", "tel:+15035550142", "You opened a call to them"), ("text", "sms:+15035550142", "You opened a message to them. You send it, not the app")] {
            let ahead = try #require(Staged.model(["-staged", "going", "-want", "dumplings", "-with", "Maya", "-runner", runner])).ahead; guard case .ask(let page, _)? = ahead else { Issue.record("\(runner): \(String(describing: ahead))"); continue }
            for isDone in [true, false] {
                var said: [String] = [], went: [String] = [], one = outside { said.append("\($0.to): \($0.sent)"); #expect(went.isEmpty, "the receipt is written first") }
                one.browser = .init(app: { _ in Issue.record("another app"); return true }, sheet: { _ in Issue.record("a page") }, call: { went.append("\($0)"); return isDone }, text: { went.append("sms:\($0) \($1)"); return isDone })
                #expect(await one.ask(at: page, "Hi!") == isDone); #expect(went == [runner == "call" ? url : "\(url) Hi!"] && said == ["(503) 555-0142: \(sent)"] && page.url.absoluteString == url)
            }
        }
        // A page isn't somebody to call.
        let page = try #require(Page(.init(to: .table, url: "https://resy.com/lucky-fold", by: "Resy"), for: Spot(name: "Lucky Fold", latitude: 45.52, longitude: -122.68, minutes: 14))); var one = outside { _ in Issue.record("a receipt") }
        one.browser = .init(call: { _ in Issue.record("a call"); return true }, text: { _, _ in Issue.record("a message"); return true }); #expect(await one.ask(at: page, "Hi!") == false); #expect(Tap.requests.isEmpty)
    }
    /// What this device can do is asked of iOS, and of nobody else.
    @Test func aDeviceThatCantCallSaysSo() {
        for (calls, texts) in [(true, true), (true, false), (false, false)] { var one = outside { _ in }; one.browser = .init(has: { $0.scheme == "tel" && calls }, canText: { texts }); #expect(one.reach == (calls, texts)) }
    }
    /// Whoever wants to know who said something reads it on their page, in Apple's browser over the app. The phone itself sends nothing.
    @Test func whoeverSaidItHasAPageToo() throws {
        Tap.requests = []; let today = Date.now
        for (source, page, host) in [(.encyclopedia, "https://en.wikipedia.org/wiki/Fern_Fountain", "en.wikipedia.org"), (.sightings, "https://www.inaturalist.org/observations/4711", "www.inaturalist.org"), (.theirs, "https://luckyfold.example/specials", "luckyfold.example"), (.map, nil, "www.openstreetmap.org")] as [(Tip.Source, String?, String)] {
            let origin = try #require(Origin(Tip(.art, "mural", "There's a mural round the corner.", from: source, asOf: today, until: today + 60, page: page), site: "https://luckyfold.example/"))
            var said: [String] = [], went: [URL] = [], one = outside { said.append("\($0.to): \($0.sent)"); #expect(went.isEmpty, "the receipt is written first") }
            one.browser = .init(app: { _ in Issue.record("another app"); return true }, sheet: { went.append($0) }); one.open(origin)
            #expect(said == ["\(host): You opened their page"]); #expect(went.map(\.absoluteString) == [page ?? "https://www.openstreetmap.org/copyright"])
        }
        #expect(Tap.requests.isEmpty)
    }
    /// Where nobody says when they're open, one tap looks the place up on Apple Maps. That's a search for its name near where it is, and nothing about them goes with it.
    @Test func aTapLooksAPlaceUpOnAppleMaps() throws {
        Tap.requests = []
        for name in ["Lucky Fold", "Crumb & Sons", "Slow + Pour", "¿Heron? #1 = 100%"] {
            var said: [String] = [], went: [URL] = [], one = outside { said.append("\($0.to): \($0.sent)"); #expect(went.isEmpty, "the receipt is written first") }
            one.browser = .init(app: { _ in Issue.record("a browser"); return true }, sheet: { _ in Issue.record("a page over the app") }, maps: { went.append($0) })
            one.lookUp(Spot(name: name, latitude: 45.52, longitude: -122.68, minutes: 14, site: "https://luckyfold.example/", address: "1 Made-up Street"))
            #expect(said == ["Apple Maps: You opened \(name) to see its hours"]); let link = try #require(went.first), parts = try #require(URLComponents(url: link, resolvingAgainstBaseURL: false))
            #expect(went.count == 1 && link.scheme == "https" && link.host() == "maps.apple.com" && link.fragment() == nil && !link.absoluteString.contains("+"), "\(link)")
            #expect(parts.queryItems == [.init(name: "q", value: name), .init(name: "sll", value: "45.52,-122.68"), .init(name: "z", value: "17")])
        }
        #expect(Tap.requests.isEmpty, "the app itself asks nobody")
    }
    /// Apple Maps gets both ends of the way. Told only where it goes, it starts at "My Location", and without a yes to that it shows no way at all.
    @Test func theWayThereHasBothEnds() throws {
        let kettle = Spot(name: "The Kettle", latitude: 45.53, longitude: -122.67, minutes: 14), elm = try #require(Whereabouts("Elm Street", town: "Riverside", Dot(45.52, -122.68))), out = try #require(Whereabouts("where you set out", elm.at))
        for (start, way, name, line) in [(WayStart.typed(elm), Way.foot, "Elm Street, Riverside", "You opened directions from Elm Street, Riverside to The Kettle"), (.typed(out), .bike, "Where you set out", "You opened directions from where you set out to The Kettle"), (.phone, .run, nil, "You opened directions to The Kettle")] as [(WayStart, Way, String?, String)] {
            var said: [String] = [], went: [(from: MKMapItem, to: MKMapItem, how: [String: Any])] = [], one = outside { said.append("\($0.to): \($0.sent)"); #expect(went.isEmpty, "the receipt is written first") }, spot = kettle; spot.way = way
            one.browser = .init(maps: { _ in Issue.record("a place without a way") }, way: { went.append(($0, $1, $2)) }); one.showTheWay(to: spot, from: start)
            let it = try #require(went.first); #expect(went.count == 1 && said == ["Apple Maps: \(line)"], "\(said)")
            #expect(it.to.name == "The Kettle" && it.to.location.coordinate.latitude == 45.53 && it.to.location.coordinate.longitude == -122.67 && !it.to.isCurrentLocation)
            if let name { #expect(it.from.name == name && !it.from.isCurrentLocation && it.from.location.coordinate.latitude == 45.52 && it.from.location.coordinate.longitude == -122.68) } else { #expect(it.from.isCurrentLocation) }
            #expect(it.how[MKLaunchOptionsDirectionsModeKey] as? String == (way == .bike ? MKLaunchOptionsDirectionsModeCycling : MKLaunchOptionsDirectionsModeWalking))
        }
        // When nobody can say where it starts, the place itself comes up.
        var went: [URL] = [], said: [String] = [], one = outside { said.append("\($0.to): \($0.sent)") }; one.browser = .init(maps: { went.append($0) }, way: { _, _, _ in Issue.record("a way without a start") }); one.showTheWay(to: kettle, from: .nobodyKnows)
        #expect(went.count == 1 && went.first?.query()?.contains("Kettle") == true && said == ["Apple Maps: You opened The Kettle on the map"])
    }
    /// A tap on a place's name or on the map of the way there opens it in their maps app. Apple wants what comes from its map shown on no other, so another app only ever gets a place that OpenStreetMap has too, with that map's name for it and that map's point. Everything else opens on Apple Maps.
    @Test func aPlaceOpensInTheirMaps() async throws {
        Tap.requests = []; let spot = Dot(41.8758, -87.6189), square = Square(containing: spot), ground = try Ground(Data(contentsOf: Tap.square), on: square)
        let thing = try #require(ground.named.filter { ($0.name?.count ?? 0) > 6 }.min { spot.meters(to: $0.at) < spot.meters(to: $1.at) }), name = try #require(thing.name)
        // Apple's point for it is a few steps away from the open one, and that's how anybody could tell which of them went out.
        let known = Spot(name: name, latitude: thing.at.latitude + 0.0002, longitude: thing.at.longitude, minutes: 14), unknown = Spot(name: "Lucky Fold", latitude: thing.at.latitude, longitude: thing.at.longitude, minutes: 14)
        var said: [String] = [], went: [URL] = [], here: Set<String> = []
        func phone(with apps: Set<String>, after stall: Stall? = nil) async -> StallModel {
            here = apps; said = []; went = []; var one = outside { said.append("\($0.to): \($0.sent)"); #expect(went.count == said.count - 1 || $0.to == "OpenFreeMap", "the receipt is written first") }
            one.drawer = .temporaryDirectory.appending(path: "squares for maps"); one.browser = .init(app: { _ in Issue.record("a browser"); return true }, sheet: { _ in Issue.record("a page over the app") }, maps: { went.append($0) }, has: { here.contains($0.scheme ?? "") })
            _ = await one.things(around: known); said = []; Tap.requests = []; return StallModel(stall: stall) { [one] _ in RealWorld(phone: OnPhone(), outside: one) }
        }
        func query(_ url: URL?) -> [String: String] { Dictionary(url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems?.map { ($0.name, $0.value ?? "") } ?? []) { a, _ in a } }
        let apples = "\(known.latitude),\(known.longitude)", open = "\(thing.at.latitude),\(thing.at.longitude)"; try #require(apples != open)

        // With Apple's alone there's nothing to choose.
        var m = await phone(with: []); m.show(known); #expect(m.whichMaps == nil && m.mapsApp == nil && said == ["Apple Maps: You opened \(name) on the map"]); #expect(went.map { $0.host() } == ["maps.apple.com"] && query(went.first)["q"] == name && query(went.first)["sll"] == apples)

        // With others there they choose each time, until one is their default. Nothing opens before that.
        m = await phone(with: ["comgooglemaps", "waze"]); m.show(known); #expect(m.whichMaps?.apps == [.apple, .google, .waze] && went.isEmpty && said.isEmpty); m.keepMaps(); #expect(m.whichMaps == nil && went.isEmpty)
        m.show(known); m.show(in: .waze, always: false); #expect(m.mapsApp == nil && went.map(\.scheme) == ["waze"]); m.show(known); #expect(m.whichMaps != nil && went.count == 1, "one walk with it doesn't make it the default"); m.keepMaps(); said = []; went = []
        m.show(known); m.show(in: .google, always: true); #expect(m.whichMaps == nil && m.mapsApp == .google && said == ["Google Maps: You opened \(name) on the map"]); #expect(went.map(\.scheme) == ["comgooglemaps"] && query(went.first)["q"] == name && query(went.first)["center"] == open)
        m.show(known); #expect(went.count == 2 && went.last == went.first && m.whichMaps == nil, "it's their default")
        // A place that only Apple's map knows never goes to the others, whatever they've chosen.
        m.show(unknown); #expect(went.last?.host() == "maps.apple.com" && said.last == "Apple Maps: You opened Lucky Fold on the map" && m.mapsApp == .google)
        // The choice can be changed, and that by itself opens nothing.
        m.changeMaps(); let count = went.count; #expect(m.whichMaps?.apps == [.apple, .google, .waze]); m.show(in: .waze, always: false); #expect(went.count == count && m.mapsApp == .waze, "in the settings that's all a pick is for"); m.show(known); #expect(went.last?.scheme == "waze" && query(went.last)["ll"] == open)
        for url in went where url.scheme != "https" { #expect(!url.absoluteString.contains(apples) && !url.absoluteString.contains("Lucky")) }
        // It's still theirs after a restart, and without that app it's Apple's again.
        let after = m.stall; m = await phone(with: ["waze"], after: after); m.show(known); #expect(went.map(\.scheme) == ["waze"]); m = await phone(with: [], after: after); m.show(known); #expect(went.map { $0.host() } == ["maps.apple.com"] && m.mapsApp == nil)
        // Without a default it asks each time again.
        m = await phone(with: ["waze"], after: after); m.asksEveryTime(); #expect(m.mapsApp == nil); m.show(known); #expect(m.whichMaps?.apps == [.apple, .waze] && went.isEmpty)
        #expect(Tap.requests.isEmpty, "the app itself asks nobody")
    }
    /// Show the way opens in the same app for maps as a tap on the place's name, and asks the same way. Google Maps and Waze get the way there, to the place as OpenStreetMap has it. Apple Maps gets it as before.
    @Test func theWayOpensInTheirMaps() async throws {
        Tap.requests = []; let spot = Dot(41.8758, -87.6189), square = Square(containing: spot), ground = try Ground(Data(contentsOf: Tap.square), on: square)
        let thing = try #require(ground.named.filter { ($0.name?.count ?? 0) > 6 }.min { spot.meters(to: $0.at) < spot.meters(to: $1.at) }), name = try #require(thing.name)
        var known = Spot(name: name, latitude: thing.at.latitude + 0.0002, longitude: thing.at.longitude, minutes: 14)
        let unknown = Spot(name: "Lucky Fold", latitude: thing.at.latitude, longitude: thing.at.longitude, minutes: 14)
        var said: [String] = [], went: [URL] = [], ways = 0, here: Set<String> = []
        func phone(with apps: Set<String>) async -> StallModel {
            here = apps; said = []; went = []; ways = 0; var one = outside { said.append("\($0.to): \($0.sent)") }
            one.drawer = .temporaryDirectory.appending(path: "squares for maps"); one.browser = .init(app: { _ in Issue.record("a browser"); return true }, sheet: { _ in Issue.record("a page over the app") }, maps: { went.append($0) }, way: { _, _, _ in ways += 1 }, has: { here.contains($0.scheme ?? "") })
            _ = await one.things(around: known); said = []; Tap.requests = []; return StallModel(stall: nil) { [one] _ in RealWorld(phone: OnPhone(), outside: one) }
        }
        func query(_ url: URL?) -> [String: String] { Dictionary(url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems?.map { ($0.name, $0.value ?? "") } ?? []) { a, _ in a } }
        let apples = "\(known.latitude),\(known.longitude)", open = "\(thing.at.latitude),\(thing.at.longitude)"

        // With Apple's alone nothing is asked, and it goes as it always did.
        var m = await phone(with: []); m.showTheWay(known); #expect(m.whichMaps == nil && went.count + ways == 1 && said.first?.hasPrefix("Apple Maps: ") == true, "\(said)")
        // With others there they choose, and nothing opens before that.
        m = await phone(with: ["comgooglemaps", "waze"]); m.showTheWay(known); #expect(m.whichMaps?.apps == [.apple, .google, .waze] && went.isEmpty && ways == 0 && said.isEmpty); m.keepMaps(); #expect(went.isEmpty && ways == 0)
        m.showTheWay(known); m.show(in: .google, always: true); #expect(m.whichMaps == nil && m.mapsApp == .google && said == ["Google Maps: You opened directions to \(name)"], "\(said)")
        #expect(went.map(\.scheme) == ["comgooglemaps"] && query(went.first)["daddr"] == open && query(went.first)["directionsmode"] == "walking" && ways == 0)
        known.way = .bike; m.showTheWay(known); #expect(m.whichMaps == nil && went.count == 2 && query(went.last)["directionsmode"] == "bicycling", "they've chosen already")
        // A tap on the place's name goes to the same app, and so the other way round.
        m.show(known); #expect(went.count == 3 && went.last?.scheme == "comgooglemaps" && query(went.last)["q"] == name)
        // A place that only Apple's map knows never goes to the others.
        m.showTheWay(unknown); #expect(went.count + ways == 4 && went.last?.scheme != "comgooglemaps" && said.last?.hasPrefix("Apple Maps: ") == true && m.mapsApp == .google)
        // Waze gets where to go, and goes there from where it is.
        m.changeMaps(); m.show(in: .waze, always: true); m.showTheWay(known); #expect(went.last?.scheme == "waze" && query(went.last)["ll"] == open && query(went.last)["navigate"] == "yes" && said.last == "Waze: You opened directions to \(name)")
        // Somebody who picked Apple's gets Apple's way, with no link at all.
        m.changeMaps(); m.show(in: .apple, always: true); let before = went.count + ways; m.showTheWay(known); #expect(went.count + ways == before + 1 && m.whichMaps == nil)
        for url in went where url.scheme != "https" { #expect(!url.absoluteString.contains(apples) && !url.absoluteString.contains("Lucky")) }
        #expect(Tap.requests.isEmpty, "the app itself asks nobody")
    }
    /// Whoever writes to us does it in their own mail app, and reads all of it before it goes. Only somebody they want to tell us about is in it, and the app itself sends nothing.
    @Test func aLetterToUsIsTheirsToSend() throws {
        Tap.requests = []
        for name in [nil, "Maya", "Sam & Jo", "¿Priya? #1 + 100%"] as [String?] {
            var said: [String] = [], went: [URL] = [], one = outside { said.append("\($0.to): \($0.sent)"); #expect(went.isEmpty, "the receipt is written first") }; one.mail = "hello@sweetwalk.example"
            one.browser = .init(app: { _ in Issue.record("a browser"); return true }, sheet: { _ in Issue.record("a page over the app") }, mail: { went.append($0) }); one.write(about: name)
            #expect(said == ["Your mail app: You began a mail to us" + (name.map { " about \($0)" } ?? "")]); let link = try #require(went.first), parts = try #require(URLComponents(url: link, resolvingAgainstBaseURL: false))
            #expect(went.count == 1 && link.scheme == "mailto" && parts.path == "hello@sweetwalk.example" && link.fragment() == nil && !link.absoluteString.contains("+"), "\(link)")
            #expect(parts.queryItems == (name.map { [.init(name: "subject", value: "Somebody in Sweet Walk"), .init(name: "body", value: "This is about \($0).\n\n")] } ?? [.init(name: "subject", value: "Sweet Walk")]))
        }
        var none = outside { _ in Issue.record("a receipt") }; none.mail = nil; none.browser = .init(mail: { _ in Issue.record("a letter to nobody") }); none.write(); #expect(Tap.requests.isEmpty)
        for odd in [nil, "", "nobody", "hello@", "hello@madeup", "mailto:hello@sweetwalk.example", "hello@sweetwalk.example?cc=a@b.example", "a@b.example, c@d.example", "$(SWEETWALK_MAIL)"] as [String?] { #expect(Outside.address(odd) == nil, "\(odd ?? "nothing")") }
        #expect(Outside.address("hello@sweetwalk.example") == "hello@sweetwalk.example")
    }
    /// Our privacy policy is on our own server, over the app, and that it was opened is on the record first. A copy whose helper is at home has nobody who'd need one.
    @Test func ourPolicyIsOneTapAway() throws {
        Tap.requests = []; var one = outside(); #expect(one.policy == nil, "a helper at home has no pages")
        for (friends, runner, at) in [("walk.example.com", nil, "https://walk.example.com/privacy"), ("walk.example.com", "helper.example.com", "https://walk.example.com/privacy"), (nil, "helper.example.com", "https://helper.example.com/privacy"), ("192.168.1.20:8792", "192.168.1.20:8790", "http://192.168.1.20:8792/privacy"), (nil, "192.168.1.20:8790", nil), (nil, nil, nil)] as [(String?, String?, String?)] {
            var said: [String] = [], went: [String] = []; one = outside { said.append("\($0.to): \($0.sent)"); #expect(went.isEmpty, "the receipt is written first") }
            one.friends = friends.map { .init(address: $0, key: String(repeating: "k", count: 43)) }; one.runner = runner.map { .init(address: $0, sealed: Door.link) }; one.browser = .init(app: { _ in Issue.record("another app"); return true }, sheet: { went.append("\($0)") })
            one.readPolicy(); #expect(one.policy?.absoluteString == at && went == [at].compactMap(\.self) && said == (at == nil ? [] : ["The people who made this: You opened our privacy policy"]))
            let m = StallModel(clock: { Date(timeIntervalSince1970: 1_798_057_800) }) { [one] _ in RealWorld(phone: OnPhone(), outside: one) }; #expect(m.hasPolicy == (at != nil))
        }
        #expect(Tap.requests.isEmpty, "the app itself asks nobody")
    }
    /// Square's page is always over the app, in Apple's browser, where the address is in sight. That it was opened is written down, and where it is isn't.
    @Test func theirMoneyIsForSquareAlone() async throws {
        Tap.requests = []; let page = try #require(Checkout("https://square.link/u/EXAMPLE")); var said: [String] = [], went: [String] = [], one = outside { said.append("\($0.to): \($0.sent)") }
        one.browser = .init(app: { went.append("app \($0)"); return true }, sheet: { went.append("sheet \($0)") }, visit: { went.append("visit \($0)") }); await one.pay(on: page)
        #expect(went == ["visit https://square.link/u/EXAMPLE"] && said == ["Square: You opened Square's page to pay on, where Square sees your order and what you type"] && Tap.requests.isEmpty)
    }
    @Test func onlyTheRunnersOwnAnswerCounts() async {
        let trip = Self.trip(), news = RunnerNews(trip: trip.trip, state: .back)
        let answers: [(String, @Sendable (Door.Ask) -> Data?)] = [
            ("nothing", { _ in nil }), ("something else", { _ in Data("<html>Welcome to your router</html>".utf8) }),
            ("unsealed", { _ in try? RunnerJSON.encoder.encode(news) }), ("for another ask", { _ in Door.seal(news, to: UUID()) }),
        ]
        for (why, answer) in answers {
            Tap.runner = answer
            #expect(await outside().ask(.go(trip), for: RunnerNews.self) == nil, "\(why)")
        }
    }
    @Test(arguments: [("luckyfold.example", "https://luckyfold.example/"), ("http://luckyfold.example/menu?a=1", "http://luckyfold.example/menu?a=1"), ("ftp://luckyfold.example/", nil), ("", nil), (nil, nil)] as [(String?, String?)])
    func aWebsiteIsGivenInFullOrNotAtAll(_ site: String?, _ sent: String?) async {
        Tap.asks = []; Tap.runner = { _ in nil }
        let _: RunnerNews? = await outside().ask(.go(Self.trip(site)))
        guard case .go(let trip) = Tap.asks.first else { Issue.record("nothing arrived"); return }; #expect(trip.place.site == sent)
    }
    @Test func withoutARunnerNothingIsSaid() async {
        Tap.requests = []; var lines = 0, outside = Outside(session: Self.session()) { _ in lines += 1 }; outside.runner = nil
        let said: RunnerNews? = await outside.ask(.go(Self.trip())); #expect(said == nil && Tap.requests.isEmpty && lines == 0)
    }
}

/// Friends: what goes to their mailbox and who hears it, and that nobody has to do with any of it before they want to.
extension OutsideTests {
    private func mailbox(_ address: String? = "192.168.1.20:8792", _ print: @escaping @MainActor @Sendable (ReceiptLine) -> Void = { _ in }) -> Outside {
        var o = Outside(session: Self.session(), print: print); o.friends = address.map { .init(address: $0, key: String(repeating: "k", count: 43)) }; return o
    }
    @Test func aLetterIsOnTheReceiptBeforeItGoes() async throws {
        Tap.clean(); Tap.friends = { _ in Data("back".utf8) }; var said: [(line: String, sent: Int)] = []; let letter = Data(#"{"v":1,"do":"read"}"#.utf8)
        let way = mailbox { said.append(("\($0.to): \($0.sent)", Tap.requests.count)) }, back = try await way.carry(letter, line: "Looked for letters from your friends"), request = try #require(Tap.requests.first)
        #expect(back.status == 200 && back.body == Data("back".utf8) && Tap.wire == [letter]); #expect(said.count == 1 && said[0].line == "Our mailbox for friends: Looked for letters from your friends" && said[0].sent == 0)
        #expect(Tap.requests.count == 1 && request.url?.absoluteString == "http://192.168.1.20:8792/friends" && request.httpMethod == "POST")
        // Nothing beside it says who's asking, and nothing ties this time to the last one.
        let told = (request.allHTTPHeaderFields ?? [:]).filter { !["Content-Length", "Accept", "Accept-Encoding"].contains($0.key) }
        #expect(told == ["Authorization": "Bearer \(String(repeating: "k", count: 43))", "Content-Type": "application/json", "User-Agent": "detour-app", "Accept-Language": "*"] && !request.httpShouldHandleCookies)
        Tap.friends = { _ in nil }; let no = try await way.carry(letter, line: "The same"); #expect(no.status == 404)
    }
    @Test func thereAreFriendsExactlyWithAnAddressForThem() async {
        Tap.clean(); var lines = 0; let none = mailbox(nil) { _ in lines += 1 }, some = mailbox("walk.example.com")
        await #expect(throws: (any Error).self) { try await none.carry(Data("{}".utf8), line: "Nothing") }; #expect(lines == 0 && Tap.requests.isEmpty)
        // Nobody asks these for anything, so nobody goes to the keychain here. In a copy for trying things out the made-up ones stand in, and the ones people get have none, see FriendsTests.
        #expect(none.friendPage == nil && RealWorld(phone: OnPhone(), outside: none).crew is StandIn); #expect(some.friendPage?.absoluteString == "https://walk.example.com/friend" && RealWorld(phone: OnPhone(), outside: some).crew is Letters)
    }
    /// Nobody needs friends to go for a walk. A whole first one makes no key, asks nobody, writes no file, and there's no word of it on the receipt.
    @Test func aWholeFirstWalkHasNothingToDoWithFriends() async throws {
        Tap.clean(); var lines = 0; let nine = Calendar.current.startOfDay(for: .now) + 9 * 3600, folder = URL.temporaryDirectory.appending(path: "no friends \(UUID())"); defer { try? FileManager.default.removeItem(at: folder) }
        let safe = MadeUpSafe(), file = FriendFile(url: folder.appending(path: "friends.sealed")), way = mailbox { _ in lines += 1 }
        let crew = Letters(page: try #require(way.friendPage), ring: PhoneKeys(safe: safe.safe, print: way.print), carrier: way, drawer: file), m = StallModel(crew: crew, clock: { nine }) { _ in FakeWorld() }; m.moment = .milliseconds(50)
        await m.wake(); #expect(m.add("dumplings", .food)); await m.look(); await m.yes(); m.setOff(); m.arrive(); m.say(.sweet); m.tookItsPlace(true); await m.look(); await m.wake()
        try await Task.sleep(for: .milliseconds(200)); let book = try #require(m.friends); await book.knows()
        #expect(!m.stall.crate.isEmpty && book.friends == nil); #expect(safe.asked.isEmpty && Tap.requests.isEmpty && lines == 0 && file.load() == nil)
        // It would have shown: the first name makes a key, and then somebody's asked.
        await book.does(.call(Me("Jo", picture: 1)!)); #expect(safe.asked.contains { $0.what == "add" } && !Tap.requests.isEmpty && lines > 1)
    }
    @Test func erasingItAllLetsGoOfFriendsToo() async throws {
        let crew = CountedTown(.all), m = StallModel(crew: crew) { _ in FakeWorld() }, book = try #require(m.friends); await book.look(); #expect(book.friends?.people.count == 4)
        m.forgetEverything(); for _ in 0..<100 { if await crew.asked.contains("forget") { break }; try await Task.sleep(for: .milliseconds(10)) }; #expect(await crew.asked.contains("forget") && book.friends == nil)
    }
}

/// Help with choosing: what goes, who hears it and when.
extension OutsideTests {
    /// A phone full of things nobody else would type, and a runner that puts the second place first.
    /// `reads` is what the large model takes typed words to mean, and `before` is a yes from when it didn't get any. Whoever reads some answers all of them, because the real one does too: it says that it knows no place for the rest (`agent/wish.mjs`). Without any there's nobody to read them.
    private func telling(_ yes: Bool? = true, before: Bool = false, inSetup: Bool = false, reads: [String: Meaning] = [:], later: Kept<Double> = Kept(0)) async -> StallModel {
        Tap.clean(); Tap.runner = { ask in switch ask.say { case .choose: Door.seal(Advice(order: [2, 1], because: [.kind]), to: ask.id); case .wish(let wish, _): reads.isEmpty ? nil : Door.seal(reads[wish.words] ?? Meaning(places: []), to: ask.id); default: nil } }
        let nine = Calendar.current.startOfDay(for: .now) + 9 * 3600
        var s = Stall(now: nine, secret: 1); s.trade([Swap("biting my nails", around: 12)], calendar: .current); if before { s.getsHelp = true }
        // The first screen of setup writes down that it has begun, before anybody has picked a thing. A list without that is from before there was a setup.
        if inSetup { s.meet() }
        let m = StallModel(stall: s, clock: { nine + later.value }) { print in FakeWorld(link: outside { line in Self.early.append((line, Tap.asks)); print(line) }) }
        Self.early = []; m.moment = .seconds(60)
        for (words, kind) in [("Zebulon", .place), ("17 Quince Lane", .place), ("Mum's lasagna", .food), ("dumplings", .food), ("Wilhelmina", .person)] as [(String, Want.Kind)] { _ = m.add(words, kind) }
        if let yes { m.getHelp(yes) }; return m
    }
    /// Each receipt line, and what had gone out when it was written.
    private static var early: [(line: ReceiptLine, sent: [RunnerAsk])] = []
    private var notes: [Note] { Tap.asks.compactMap { if case .choose(let note) = $0 { note } else { nil } } }
    private var wishes: [String] { Tap.asks.compactMap { if case .wish(let wish, let goal) = $0 { "\(goal) \(wish.words)" } else { nil } } }

    @Test func theNoteOnThePageIsTheNoteThatGoes() async throws {
        let m = await telling(); m.getHelp(false); await m.look()
        #expect(notes.isEmpty, "off is off"); let shown = try #require(m.nextNote).json
        m.getHelp(true); #expect(notes.isEmpty && m.nextNote?.json == shown)
        await m.look()
        let sent = try #require(Tap.letters.last { $0.contains(#""do":"choose""#) }); #expect(notes.count == 1 && sent.contains("\"say\":\(shown)}"), "the page said \(shown), and this went: \(sent)")
        for word in ["Zebulon", "Quince", "17", "Mum", "lasagna", "Wilhelmina", "nails", "Lucky", "Fold", "40.7", "2026"] { #expect(!shown.localizedCaseInsensitiveContains(word), "\(word) got out") }
        // The receipt says so first, and who reads it.
        let line = try #require(Self.early.last { $0.line.sent.contains("which to put first") }); #expect(line.line.to == "Adaption, through your helper" && !line.sent.contains { if case .choose = $0 { true } else { false } } && m.stall.receipt.contains { $0.to == line.line.to })
        for part in ["which to put first", "without a name", "something to eat", "instead of something else", "how near"] { #expect(line.line.sent.contains(part), "\(part): \(line.line.sent)") }
        #expect(line.line.sent.firstMatch(of: #/\b(somewhere|short|middle|long|foot)[,.]/#) == nil, "no words out of the code: \(line.line.sent)")
        // And on the wire there's nothing to read.
        for bytes in Tap.wire { for word in ["choose", "something", "places"] { #expect(bytes.range(of: Data(word.utf8)) == nil) } }
    }
    @Test func theSameListIsAskedAboutOnceADay() async {
        let m = await telling(); await m.look(); #expect(notes.count == 1)
        m.no(.badTime); await m.look(); m.no(nil); await m.look(); #expect(notes.count == 1); guard case .offer = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
    }
    /// Nothing about choosing goes without a yes, whatever else somebody does all day. Not having been asked isn't a yes either.
    @Test(arguments: [nil, false]) func withoutAYesNothingGoesAllDay(_ answer: Bool?) async {
        let m = await telling(answer); #expect(m.stall.getsHelp == answer); await m.look()
        for why in Taste.Reason.allCases { m.no(why); await m.look() }
        await m.yes(); m.setOff(); m.arrive(); m.say(.sweet); m.tookItsPlace(true); await m.look(); await m.look(for: .minutes(25, .soon)); await m.wake()
        #expect(notes.isEmpty && wishes.isEmpty && !Self.early.contains { $0.line.to.contains("Adaption") } && !m.stall.receipt.contains { $0.to.contains("Adaption") })
        // It would have been heard here. The day itself may have had nothing else to say, because a busy Mac leaves out what isn't answered in time.
        let mine = UUID(); _ = await outside().ask(.news(mine), for: RunnerNews.self); #expect(Tap.asks.contains(.news(mine)))
    }
    /// Nobody has asked for the one that comes by itself on the first opening of a day, so there above all: without a yes the large model hears nothing, and with one it's asked the way it is about any other.
    @Test(arguments: [nil, false, true]) func theOneByItselfAsksNobodyBeforeAYes(_ answer: Bool?) async {
        let later = Kept(0.0), m = await telling(answer, later: later); await m.wake(); #expect(m.greets == 0 && notes.isEmpty); later.value = 86400; await m.wake(); #expect(m.greets == 1)
        #expect(notes.isEmpty == (answer != true)); if answer != true { #expect(wishes.isEmpty && !Self.early.contains { $0.line.to.contains("Adaption") }) }
    }
    /// A board of setup says who can help and what they get, and asks. Everything they've typed before it waits for the yes, and starting the first walk isn't one.
    @Test func nothingGoesBeforeAYesAtSetup() async throws {
        let m = await telling(nil, reads: ["zorbing": Meaning(places: [.arcade])]); m.pick("Zorbing by moonlight"); #expect(m.asksFirst)
        for board in Setup.order(goals: true, picks: true, extras: true) { m.reach(board.rawValue); try await Task.sleep(for: .milliseconds(20)) }
        #expect(notes.isEmpty && wishes.isEmpty && !Self.early.contains { $0.line.to.contains("Adaption") } && m.stall.getsHelp == nil)
        m.getHelp(true); m.welcome(); #expect(m.stall.mayRead && !m.asksFirst && !m.stall.isNew); try await until { wishes.contains("joy zorbing") }; #expect(!Tap.letters.contains { $0.contains("moonlight") }, "nobody knows that word, so it could be a name")
        // On a day of its own, and after the first one: each day brings its own helper, and this one's knows no words.
        let silent = await telling(nil, inSetup: true); silent.welcome(); await silent.look(); #expect(silent.stall.getsHelp == nil && notes.isEmpty && wishes.isEmpty, "starting out says nothing about it")
        // A no stays one, and starting out changes nothing about it.
        let no = await telling(nil); no.getHelp(false); no.welcome(); await no.look(); #expect(no.stall.getsHelp == false && notes.isEmpty && wishes.isEmpty)
        // Whoever had said yes to less before isn't asked again, and that's all that goes.
        let less = await telling(nil, before: true); less.welcome(); #expect(!less.asksFirst && !less.stall.mayRead); await less.look(); #expect(wishes.isEmpty && notes.allSatisfy { $0.about.wishes == nil })
    }
    /// Somebody who was past setup before there was anybody to pick is asked on the start board. Going on without an answer takes the question away and sends nothing, then or later. A copy without a helper has nobody to ask about, so it doesn't use that up.
    @Test func whoeverIsPastSetupIsAskedOnce() async throws {
        let m = await telling(nil, inSetup: true); #expect(m.asksFirst && !m.asksOnce, "they're still in setup"); m.welcome(); #expect(m.asksOnce); m.passHelp(); #expect(!m.asksOnce && m.asksFirst); await m.look(); #expect(notes.isEmpty && wishes.isEmpty && m.stall.getsHelp == nil)
        for yes in [true, false] { let said = await telling(nil, inSetup: true); said.welcome(); said.getHelp(yes); #expect(!said.asksOnce && said.stall.getsHelp == yes); said.passHelp(); #expect(said.stall.getsHelp == yes) }
        let alone = StallModel(stall: Stall(now: .now, secret: 1)) { _ in FakeWorld() }; alone.welcome(); alone.passHelp(); #expect(!alone.asksOnce && alone.stall.mayBeAskedOnce)
    }
    /// What the phone's own model is asked never leaves it.
    @Test func thePhonesOwnModelTellsNobody() async throws {
        Tap.clean(); var lines = 0; let real = RealWorld(phone: OnPhone(), outside: outside { _ in lines += 1 })
        #expect(real.hasRunner); _ = await within(.seconds(3)) { await real.kinds(of: "Quillfeather's pinball") }
        // A day from the test before may still be saying something. Nobody has these words but this one, so finding them means they got out.
        for word in ["Quillfeather", "pinball"] { let out = everything.filter { $0.localizedCaseInsensitiveContains(word) }; #expect(out.isEmpty, "\(word) got out: \(out)") }
        #expect(lines == 0)
    }
    /// Everything that has gone out, as far as anybody could read it.
    private var everything: [String] { Tap.requests.flatMap { [$0.url?.absoluteString ?? "", $0.httpBody.map { String(decoding: $0, as: UTF8.self) } ?? ""] } + Tap.letters }
    /// Typed in every place where that's possible, by somebody who said no, who was never asked, and who said yes when it didn't get any of it yet.
    @Test(arguments: [(nil, false), (false, false), (nil, true)] as [(Bool?, Bool)]) func whatYouTypeStaysHereWithoutAYesToIt(_ answer: Bool?, _ before: Bool) async throws {
        let m = await telling(answer, before: before, reads: ["zorbing": Meaning(places: [.arcade])]); #expect(m.asksFirst == (answer == nil && !before), "whoever has answered isn't asked again")
        m.pick("Zorbing by moonlight"); _ = m.add("something zorbish", .place); _ = m.add("late zorbish snack", .food); await m.look(); await m.look(for: .want(try #require(m.want("somewhere zorby", as: .place)))); await m.wake()
        try await until { m.joy("zorbing by moonlight")?.kinds.isEmpty == false }
        #expect(wishes.isEmpty && !Self.early.contains { $0.line.sent.localizedCaseInsensitiveContains("zorb") && $0.line.to.contains("Adaption") }); let out = Tap.letters.filter { $0.localizedCaseInsensitiveContains("zorb") }; #expect(out.isEmpty, "\(out)")
        #expect(notes.isEmpty != before && notes.allSatisfy { $0.about.wishes == nil }, "the note they did say yes to still goes")
        // They turn it on in the settings. Then it goes, up to the word nobody knows: "by moonlight" could just as well be somebody's name, so it stays here.
        m.getHelp(true); try await until { wishes.contains("joy zorbing") }; #expect(!m.asksFirst)
        try await until { m.joy("zorbing by moonlight")?.kinds.map(\.search) == ["arcade"] }; #expect(!wishes.contains { $0.contains("moonlight") } && !Tap.letters.contains { $0.contains("moonlight") }, "\(wishes)")
    }
    /// After a yes it's the words, what they're for, and nothing else. The receipt has them first, letter for letter.
    @Test func afterAYesOnlyTheWordsGo() async throws {
        let m = await telling(reads: ["something zorbish": Meaning(places: [.arcade, .bookshop])]); _ = m.add("Something zorbish!", .place); _ = m.add("zorbing with Wilhelmina, 212 555 0188", .place)
        try await until { m.stall.wants.contains { $0.search == "arcade" } }; let read = try #require(m.stall.wants.first { $0.search == "arcade" }); #expect(read.words.localizedCaseInsensitiveContains("zorbish") && read.means?.then == ["bookstore"])
        let sent = try #require(Tap.letters.first { $0.contains("zorbish") }), say = try #require(try JSONSerialization.jsonObject(with: Data(sent.utf8)) as? [String: Any])["say"] as? [String: Any]
        #expect(say?.count == 4 && say?["v"] as? Int == 1 && say?["do"] as? String == "wish" && say?["wish"] as? String == "something zorbish" && say?["for"] as? String == "go", "\(sent)")
        let line = try #require(Self.early.first { $0.line.sent.contains("zorbish") }); #expect(line.line.to == "Adaption, through your helper" && line.line.sent.contains("\u{201C}something zorbish\u{201D}") && !line.sent.contains { if case .wish(let wish, _) = $0 { wish.words == "something zorbish" } else { false } })
        for word in ["wilhelmina", "0188", "212"] { let out = Tap.letters.filter { $0.localizedCaseInsensitiveContains(word) }; #expect(out.isEmpty, "\(word) got out: \(out)") }
        // Turned off again, and nothing more goes.
        m.getHelp(false); let had = wishes.count; _ = m.add("something else zorbish", .place); await m.look(); #expect(wishes.count == had)
    }
    /// What their friends are called is known to the app and to nobody else.
    @Test func whatFriendsAreCalledIsCutOut() async throws {
        Tap.clean(); Tap.runner = { _ in nil }; let nine = Calendar.current.startOfDay(for: .now) + 9 * 3600, m = StallModel(crew: CountedTown(.all), clock: { nine }) { _ in FakeWorld(link: outside()) }; m.moment = .milliseconds(50)
        let book = try #require(m.friends); await book.look(); let friend = try #require(book.friends?.people.first).name; m.getHelp(true)
        #expect(m.add("\(friend.lowercased()) zorbing", .place)); try await until { !wishes.isEmpty }; #expect(wishes == ["go zorbing"], "\(wishes)")
    }
    /// Whoever counts the bytes can't tell the longest note from "any news?".
    @Test func everyAskIsAsLongAsAnyOther() throws {
        let longest = Kind.allCases.sorted { $0.rawValue.count > $1.rawValue.count }, traits = Note.Trait.allCases.sorted { $0.rawValue.count > $1.rawValue.count }.prefix(6)
        let about = Note.About(day: .weekday, part: .afternoon, sky: .damp, instead: .stayingAtMyDesk, out: Array(longest.prefix(8)), not: Array(longest.prefix(8)), suits: Array(traits), doesnt: Array(traits), lately: Array(longest.prefix(3)), wishes: (0..<Note.most.wishes).compactMap { Wish(String(repeating: ["zorbish ", "zorbing ", "zorbier "][$0 % 3], count: 6), .place) })
        let spots = Venue.allCases.sorted { $0.search.count > $1.search.count }, places = zip(longest, spots).prefix(12).map { Note.Place(kind: $0, far: .middle, part: .afternoon, known: .known, company: .together, way: .foot, spot: $1, till: .soon, sure: .unconfirmed) }
        let note = try #require(Note(about, places)); #expect(note.places.count == 12)
        let doors = (0..<8).map { Spot(name: String(repeating: "Wide Awake ", count: 5) + "\($0)", latitude: -45.52, longitude: -122.68, minutes: 14, site: "https://\(String(repeating: "wide-awake.", count: 24))example/\($0)") }, ask = try #require(CardAsk(doors, day: PlaceCard.Day(of: .now, .gmt)))
        let sizes = try [RunnerAsk.choose(note), .rules, .news(UUID()), .go(Self.trip()), .cards(ask)].map { try Door.link.ask(RunnerJSON.encoder.encode($0)).bytes.count }
        #expect(Set(sizes) == [Sealed.length + 28], "\(sizes)")
    }
}

actor Asked {
    private(set) var searches: [Lookup] = [], notes: [Note] = [], wishes: [String] = [], forecasts = 0
    func note(_ wish: Wish, _ goal: Wish.For) { wishes.append("\(goal) \(wish.words)") }
    func note(_ search: Lookup) { searches.append(search) }
    func note(_ note: Note) { notes.append(note) }
    func noteForecast() { forecasts += 1 }
}

/// A sky that can turn. Nil is a service that doesn't answer, and `takes` is how long it takes over it.
final class Weather: Sendable {
    private let now: Mutex<(sky: Sky?, takes: Duration)>
    init(_ sky: Sky?) { now = Mutex((sky, .zero)) }
    func turn(_ sky: Sky?, takes: Duration = .zero) { now.withLock { $0 = (sky, takes) } }
    var said: (sky: Sky?, takes: Duration) { now.withLock { $0 } }
    /// Mild and dry for three days, from today or another day on, with whatever's in force.
    static func fine(_ alerts: Sky.Alert..., rain: Double = 0, from day: Date = .now) -> Sky {
        let s = Calendar.current.startOfDay(for: day)
        return Sky(hours: (0..<72).map { Sky.Hour(start: s + Double($0) * 3600, end: s + Double($0 + 1) * 3600, tempF: 61, windMph: 5, rainPct: rain) }, alerts: alerts)
    }
}
/// A phone that loses its connection and gets it back.
final class Line: Sendable {
    private let state = Mutex<(isDown: Bool, waiting: [AsyncStream<Void>.Continuation])>((false, []))
    var isDown: Bool { state.withLock { $0.isDown } }
    /// Whether anybody's listening for it.
    var isHeard: Bool { state.withLock { !$0.waiting.isEmpty } }
    func cut() { state.withLock { $0.isDown = true } }
    func mend() { state.withLock { let all = $0.waiting; $0 = (false, []); return all }.forEach { $0.yield() } }
    var words: AsyncStream<Void> { AsyncStream { word in state.withLock { $0.waiting.append(word) } } }
}
/// Knows what would ring on the phone, and when.
final class Ears: Bell {
    private let rings = Mutex<[OnPhone.Kind: Date]>([:])
    subscript(_ kind: OnPhone.Kind) -> Date? { rings.withLock { $0[kind] } }
    func mayNotify() async -> Bool { true }
    func notify(_ kind: OnPhone.Kind, _ note: Words.Note, at date: Date) { rings.withLock { $0[kind] = date } }
    func cancel(_ kinds: OnPhone.Kind...) { rings.withLock { for kind in kinds { $0[kind] = nil } } }
}

extension StallModel {
    /// A tap on the price that's on the board, if there is one.
    func haveItReady() { if let deal = stall.deal { haveItReady(deal) } }
}

/// Says what the real runner said on the trip in shared/trips.json, unless it's away.
actor FakeRunner {
    /// Which one it is. See `Staged`.
    private let kind: String
    private var till = Staged.Till()
    init(_ kind: String = "plain") { self.kind = kind }
    private(set) var asks: [RunnerAsk] = []
    private(set) var isAway = false
    func go(away: Bool) { isAway = away }
    func tell(_ ask: RunnerAsk) -> RunnerNews? { asks.append(ask); return isAway ? nil : Staged.heard(ask, on: kind, &till) }
    /// When it was asked how it stands at Square, and what happens there from now on.
    private(set) var looks: [ContinuousClock.Instant] = []
    func says(_ state: RunnerPay.State) { till.said = state }
    func pay(_ trip: UUID) -> RunnerPay? { asks.append(.pay(trip)); looks.append(.now); return isAway ? nil : Staged.paying(trip, on: kind, &till) }
}

/// Four of whatever anybody looks for, each on a street of its own, by a map that takes this long over a search and over a time. Like Apple's, it may not know the bike lanes.
final class SlowStreets: SweetWalkCore.Map {
    let lately = Lately(), search: Duration, time: Duration, knowsBikes: Bool, nowhere: Set<String>
    private let count = Mutex(0)
    var asked: Int { count.withLock { $0 } }
    init(search: Duration, time: Duration, knowsBikes: Bool = true, nowhere: Set<String> = []) { self.search = search; self.time = time; self.knowsBikes = knowsBikes; self.nowhere = nowhere }
    func search(_ lookup: Lookup, within meters: Double, _ way: Way) async throws -> [Somewhere] {
        count.withLock { $0 += 1 }; try await Task.sleep(for: search); guard !nowhere.contains(lookup.query) else { return [] }
        let turn = Double(lookup.query.unicodeScalars.reduce(0) { $0 + Int($1.value) })
        return [8.0, 14, 19, 23].enumerated().map { i, minutes in
            let far = minutes * way.metersPerMinute, angle = turn + Double(i); return Somewhere("\(lookup.query) \(i + 1)", Dot(40.71 + far * cos(angle) / 111_320, -74 + far * sin(angle) / 84_400))
        }
    }
    func minutes(to place: Dot, _ way: Way, asWalk: Bool) async throws -> Int? {
        count.withLock { $0 += 1 }; try await Task.sleep(for: time)
        return way == .bike && !asWalk && !knowsBikes ? nil : max(1, Int((Dot(40.71, -74).meters(to: place) / way.metersPerMinute).rounded(.up)))
    }
    func write(_ asked: SweetWalkCore.Asked) async {}
}

/// A world that can be told what to say, and remembers what it was asked.
struct FakeWorld: World, Runner, Waking {
    let asked = Asked()
    var trouble: Trouble?
    /// Searches the map doesn't answer, and searches that find nothing.
    var unanswered: [String] = [], nowhere: [String] = []
    /// Whether every search finds a place of its own. Otherwise there's one, whatever is looked for.
    var isTown = false
    var minutes = 14
    var weather: Weather?, line: Line?
    /// What they have on. Nothing, without one.
    var diary: Jotter?
    var knowsWhere = true
    var runner: FakeRunner?
    /// What the places say about themselves. Without it every one of them is open day and night, because one that nobody knows about isn't suggested.
    var shops: Shops?
    func cards(_ ask: CardAsk) async -> CardNews? { if let link { await link.ask(.cards(ask)) } else if let shops { await shops.answer(ask) } else { Shops.neverShut(ask) } }
    /// How they'd get to a place that a friend has picked. Without it it's too far.
    var leads: (@Sendable (Somewhere) -> Spot?)?
    func way(to place: Somewhere, from here: Here, rules: Rules) async -> Spot? { leads?(place) }
    /// The coach at our server, and the door where the phone hangs its bell for that. Without them there's neither.
    var coach: CoachsDoor?
    var coachBells: CoachBells? { coach.map(CoachBells.init) }
    func coach(_ ask: CoachAsk) async -> CoachSays? { await coach?.says(ask) }
    /// The way to a real one.
    var link: Outside?
    /// Who's good at choosing, what they say and how long that takes them. Nil is nobody.
    var chooser: (@Sendable (Note) -> Advice?)?
    var chooserTakes = Duration.zero
    func advice(on note: Note) async -> Advice? {
        if let link { return await link.ask(.choose(note)) }
        await asked.note(note); if let chooser { if chooserTakes > .zero { if chooserTakes > .seconds(30) { await forEver() } else { try? await Task.sleep(for: chooserTakes) } }; return chooser(note) }
        return nil
    }
    /// What typed words mean to the large model, and how long it takes to say so. Nil is nobody to ask.
    var reads: (@Sendable (Wish) -> Meaning?)?, readsTake = Duration.zero
    func meaning(of wish: Wish, for goal: Wish.For) async -> Meaning? {
        if let link { return await link.ask(.wish(wish, goal)) }
        await asked.note(wish, goal); guard let reads else { return nil }
        if readsTake > .seconds(30) { await forEver() } else if readsTake > .zero { try? await Task.sleep(for: readsTake) }; return reads(wish)
    }
    /// The streets never come, and neither do the kinds of anything. The first tip is quick and the second is late.
    var isSlow = false
    /// What was opened, and nothing really is.
    var opens: @MainActor @Sendable (Page) -> Void = { _ in }
    @MainActor func open(_ page: Page) { opens(page) }
    /// Whom they've asked by phone, with which words, and whether that was sent.
    var asks: @MainActor @Sendable (Page, String) async -> Bool = { _, _ in true }, can: (calls: Bool, texts: Bool) = (true, true)
    @MainActor var reach: (calls: Bool, texts: Bool) { can }
    @MainActor func ask(at page: Page, _ words: String) async -> Bool { await asks(page, words) }
    /// The way that was opened, and where it starts.
    var shows: @MainActor @Sendable (Spot, WayStart) -> Void = { _, _ in }
    @MainActor func showTheWay(to spot: Spot, from start: WayStart) { shows(spot, start) }
    /// Square's page is up for as long as this takes.
    var visits: @MainActor @Sendable (Checkout) async -> Void = { _ in }
    @MainActor func pay(on page: Checkout) async { await visits(page) }
    func pay(_ trip: UUID) async -> RunnerPay? { if let link { await link.ask(.pay(trip)) } else { await runner?.pay(trip) } }
    var hasRunner: Bool { runner != nil || link != nil || shops != nil }
    func tell(_ ask: RunnerAsk) async -> RunnerNews? { if let link { await link.ask(ask) } else { await runner?.tell(ask) } }
    func rules() async -> RunnerRules? { nil }
    var pens: any Pens { Staged.pens }
    /// Something that doesn't listen when it's told to stop.
    private func forEver() async { await withCheckedContinuation { c in DispatchQueue.global().asyncAfter(deadline: .now() + 60) { c.resume() } } }
    /// How long the streets take, and each thing that's worth it there. Without it there are none.
    var streetsTake: Duration?, tipsTake: [Duration] = []
    func trail(from here: Here, to spot: Spot) async -> Trail? { if isSlow { await forEver() }; guard let streetsTake else { return nil }; try? await Task.sleep(for: streetsTake); return Trail([here.dot, spot.at]) }
    /// What comes to mind for anything, and which of it the map finds. Nil is a map that can't say.
    var ideas: [Joy.Kind] = [], ideasTake = Duration.zero
    var around: [String]?
    func kinds(of joy: String) async -> [Joy.Kind] { if isSlow { await forEver() }; if ideasTake > .zero { try? await Task.sleep(for: ideasTake) }; return ideas }
    func nearby(_ kinds: [Joy.Kind], rules: Rules) async -> [Joy.Kind]? { if isSlow { await forEver() }; return around.map { around in kinds.filter { around.contains($0.search) } } }
    static func tip(_ thing: String) -> Tip { Tip(.view, thing, "There's a \(thing).", from: .map, asOf: .now, until: .now + 86400) }
    func tips(for outing: Outing) -> AsyncStream<[Tip]> {
        AsyncStream { out in Task { if isSlow { out.yield([Self.tip("fountain")]); try? await Task.sleep(for: .seconds(3.2)); out.yield([Self.tip("view")]) }
            let start = ContinuousClock.now; for (i, takes) in tipsTake.enumerated() { try? await Task.sleep(until: start + takes, clock: .continuous); out.yield([Self.tip(["fountain", "mural", "pond"][i])]) }
            out.finish() } }
    }
    /// A map that takes its time, asked the way the app asks Apple's.
    var streets: SlowStreets?
    func find(_ searches: [Lookup], near here: Here, rules: Rules, _ bounds: Bounds) async -> Found {
        guard let streets else {
            return await withTaskGroup(of: (Lookup, [Spot]?).self) { group in
                for search in searches { group.addTask { (search, try? await spots(for: search, near: here, rules: rules)) } }
                return await group.reduce(into: Found(spots: [:], asked: searches.count)) { $0.spots[$1.0] = $1.1 }
            }
        }
        return await Finder(map: streets, lately: streets.lately, from: here.dot, now: .now, bounds).find(searches, rules)
    }
    /// Streets the map knows, by what somebody types.
    var streetsCalled: [String: Whereabouts] = [:]
    func place(called words: String) async throws -> Whereabouts? { if trouble == .offline { throw Trouble.offline }; return streetsCalled[words] }
    /// Whether anybody asked the phone where it is. On a phone that hasn't said, that's when iOS puts its question up.
    var isAskedWhere: @Sendable () -> Void = {}
    func here() async throws -> Here { isAskedWhere(); if let trouble, trouble != .offline { throw trouble }; return Here(latitude: 40.71, longitude: -74) }
    func spots(for search: Lookup, near here: Here, rules: Rules) async throws -> [Spot] { await asked.note(search); if trouble == .offline || line?.isDown == true || unanswered.contains(search.query) { throw Trouble.offline }; return nowhere.contains(search.query) ? [] : [Spot(name: isTown ? "The House of \(search.query)" : "Lucky Fold", latitude: 40.72, longitude: -74, minutes: minutes, site: hasRunner ? "https://luckyfold.example/" : nil)] }
    var rain = 0.0
    func reconnections() -> AsyncStream<Void> { line?.words ?? AsyncStream { $0.finish() } }
    /// Asks the weather service through that way too, and not only the helper.
    var asksForTheSky = false
    func sky(over here: Here) async throws -> Sky { await asked.noteForecast(); if asksForTheSky, let link { return try await link.sky(over: here) }; if let said = weather?.said { try? await Task.sleep(for: said.takes); if let sky = said.sky { return sky }; throw Trouble.offline }; let s = Calendar.current.startOfDay(for: .now); return Sky(hours: (0..<72).map { Sky.Hour(start: s + Double($0) * 3600, end: s + Double($0 + 1) * 3600, tempF: 61, windMph: 5, rainPct: rain) }, alerts: []) }
    /// What else is in their calendar. What's in the diary is only there to see for whoever may read it, the way it is on a phone.
    var taken: [DateInterval] = []
    func busy(_ span: DateInterval) async -> [DateInterval] { taken + (diary.map { $0.isOpen ? Array($0.all.values) : [] } ?? []).map { DateInterval(start: $0.from, end: $0.to) } }
}

@MainActor struct StallModelTests {
    func model(_ world: FakeWorld, vault: Vault? = nil) -> StallModel {
        let morning = Calendar.current.startOfDay(for: .now) + 9 * 3600
        return StallModel(vault: vault, clock: { morning }) { _ in world }
    }
    @Test func aWantBecomesASign() async {
        let m = model(FakeWorld()); #expect(m.add("  dumplings ", .food)); #expect(!m.add(" , ", .food))
        await m.look()
        guard case .offer(let o) = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        #expect(o.want.words == "dumplings" && o.spot.name == "Lucky Fold")
    }
    @Test func aQuickAnswerWaitsForTheBoardToLand() async {
        for world in [FakeWorld(), FakeWorld(trouble: .offline)] {
            let m = model(world), start = ContinuousClock.now; _ = m.add("pho", .food); await m.look()
            #expect(ContinuousClock.now - start > .seconds(0.75) && m.stall.phase != .looking)
        }
    }
    @Test func theMapIsAskedOncePerSearch() async {
        let world = FakeWorld(), m = model(world)
        for words in ["lemons, basil, pasta", "strawberries", "dumplings"] { _ = m.add(words, .food) }
        _ = m.add("a park", .place); _ = m.add("Maya", .person)
        await m.look()
        #expect(await world.asked.searches.map(\.query).sorted() == ["dumplings", "grocery store", "park"])
    }
    @Test func somewhereNewMeansNew() async {
        let m = model(FakeWorld()); _ = m.add("somewhere new", .place); await m.look(); await m.yes(); m.setOff(); m.arrive(); m.say(.sweet); await m.look()
        guard case .offer(let o) = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        #expect(o.want.words != "somewhere new" && m.words.above(o)?.about == "Nothing on your list within 25 minutes. This is close by.", "the only place around isn't new any more")
    }
    @Test func troubleIsSaidPlainly() async {
        let lost = model(FakeWorld(trouble: .noLocation)); _ = lost.add("pho", .food); await lost.look(); #expect(lost.stall.phase == .closed(.location))
        let offline = model(FakeWorld(trouble: .offline)); _ = offline.add("pho", .food); await offline.look(); #expect(offline.stall.phase == .closed(.offline))
        let far = model(FakeWorld(minutes: 48)); _ = far.add("pho", .food); await far.look(); #expect(far.stall.phase == .closed(.nearby))
        // A little farther than they said is something to choose, and it says that it is.
        let past = model(FakeWorld(minutes: 38)); _ = past.add("pho", .food); await past.look(); #expect(past.stall.current.flatMap { past.words.above($0)?.about } == "Nothing within 25 minutes. This is the closest.")
        // The map answers and the forecast doesn't. That's theirs to judge, and only after a second try.
        let sky = Weather(nil), blind = model(FakeWorld(weather: sky)); _ = blind.add("good coffee", .food); await blind.look(); #expect(blind.stall.phase == .closed(.noForecast))
        await blind.looksFine(); guard case .offer(let o) = blind.stall.phase else { Issue.record("\(blind.stall.phase)"); return }
        #expect(o.hour == nil && blind.nextNote == nil && o.outlook?.mayOrder != true)
    }
    /// A phone that may not say where it is, or doesn't know yet, isn't the end of it: they can type it. That's for this look, and the next one asks the phone again.
    @Test(arguments: [(Trouble.noLocation, Stall.Closed.location), (.noFix, .lost)]) func aTypedPlaceIsWhereItLooksFrom(_ trouble: Trouble, _ why: Stall.Closed) async throws {
        var world = FakeWorld(trouble: trouble); world.streetsCalled = ["elm street": try #require(Whereabouts("Elm Street", town: "Riverside", Dot(40.72, -74.01)))]
        let m = model(world); _ = m.add("pho", .food); await m.look(); #expect(m.stall.phase == .closed(why))
        await m.lookAround(" , ", keeping: true); #expect(m.placing == nil); await m.lookAround("the moon", keeping: true); #expect(m.placing == .unknown && m.stall.phase == .closed(why) && m.stall.around == nil)
        await m.lookAround(" elm  street ", keeping: false); #expect(m.stall.current?.spot.name == "Lucky Fold" && m.around?.name == "Elm Street, Riverside" && m.stall.around == nil && m.placing == nil)
        // So does the way there. With a yes it starts where the phone is.
        let there = try #require(m.stall.current?.spot), starts = Mutex<[WayStart]>([]); for knows in [false, true] {
            var world = world; world.knowsWhere = knows; world.shows = { _, start in starts.withLock { $0.append(start) } }; let m = model(world); m.add("pho", .food); await m.look(); await m.lookAround("elm street", keeping: false); m.showTheWay(there)
        }
        #expect(starts.withLock { $0 } == [.typed(try #require(m.around)), .phone])
        await m.better(.badTime); #expect(m.stall.phase != .closed(why), "it's still for the same thing")
        await m.look(); #expect(m.stall.phase == .closed(why) && m.around == nil, "and the next look asks the phone")
        // What they've told it to keep is for every time the phone can't say, until they rub it out.
        await m.lookAround("elm street", keeping: true); await m.look(); #expect(m.stall.current != nil && m.around?.name == "Elm Street, Riverside")
        m.forgetWhere(); await m.look(); #expect(m.stall.phase == .closed(why))
    }
    @Test func aMapThatDoesntAnswerSaysSo() async {
        var world = FakeWorld(trouble: .noLocation); let lost = model(world); _ = lost.add("pho", .food); await lost.look(); #expect(lost.stall.phase == .closed(.location))
        world = FakeWorld(trouble: .offline); let m = model(world); _ = m.add("pho", .food); await m.look(); await m.lookAround("elm street", keeping: true); #expect(m.placing == .silent && m.stall.around == nil)
    }
    /// Up to four things get looked up at once.
    @Test func oneSearchWithoutAnAnswerDoesntSpoilTheRest() async {
        let some = model(FakeWorld(unanswered: ["pho"])), none = model(FakeWorld(unanswered: ["pho"], nowhere: ["dumplings", "dim sum", "chinese restaurant", "asian restaurant", "polish restaurant", "vietnamese restaurant"]))
        for m in [some, none] { _ = m.add("pho", .food); _ = m.add("dumplings", .food); await m.look() }
        if case .offer(let o) = some.stall.phase { #expect(o.want.words == "dumplings" && some.words.above(o) == nil) } else { Issue.record("\(some.stall.phase)") }
        #expect(none.stall.current.flatMap { none.words.above($0)?.about } == "The map only answered part of it. This is what it found.", "the map didn't answer about pho, so \u{201C}no pho\u{201D} would be a guess")
        let named = model(FakeWorld(unanswered: ["pho"])); await named.look(for: .want(named.want("pho", .food)!)); #expect(named.stall.phase == .closed(.offline), "and if that's what they asked for, there's nothing to say about it")
    }
    @Test func backGoesOneStepAtATime() async {
        let m = model(FakeWorld()); _ = m.add("dumplings", .food); await m.look()
        guard case .offer(let o) = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        let taste = m.stall.taste
        m.no(.tooFar); #expect(m.stall.phase == .closed(.declined(.tooFar)))
        await m.back(); #expect(m.stall.phase == .offer(o) && m.stall.taste == taste, "back to the sign, and nothing was learned")
        await m.yes(); m.changeOfPlan(); await m.back(); #expect(m.stall.phase == .going(o))
        m.setOff(); m.changeOfPlan(); await m.back(); #expect(m.stall.phase == .walking(o, since: m.now))
    }
    /// Closer looks for less than there was, and only this once: the limit under My kind of walk is still theirs. When there's nothing closer it says so with the closest there is, and what was up is one step back.
    @Test func closerLooksForLessAndLeavesTheirLimitAlone() async {
        let m = model(FakeWorld()); _ = m.add("dumplings", .food); await m.look()
        guard case .offer(let o) = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        await m.better(.tooFar); #expect(m.stall.current.flatMap { m.words.above($0)?.about } == "Nothing within 13 minutes. This is the closest.", "everything here is fourteen minutes away: \(m.stall.phase)"); #expect(m.stall.rules.longestWalk == 25)
        await m.back(); #expect(m.stall.phase == .offer(o) && !m.stall.canGoBack)
        let town = model(FakeWorld(isTown: true)); _ = town.add("dumplings", .food); await town.look(); #expect(town.stall.current?.want.words == "dumplings", "\(town.stall.phase)")
        await town.better(.notInTheMood); #expect(town.stall.wish == .notInTheMood); if case .offer(let other) = town.stall.phase { #expect(other.want.words != "dumplings") } else { Issue.record("\(town.stall.phase)") }
    }
    /// "It's closed for good" is one tap, and the next one is up without learning anything about what they like. No later look has it, until one tap says that it's open after all.
    @Test func whatHasClosedForGoodStaysAway() async throws {
        let m = model(FakeWorld()); _ = m.add("dumplings", .food); await m.look(); let first = try #require(m.stall.current), taste = m.stall.hunches; #expect(first.canClose)
        await m.better(.gone); #expect(m.stall.closed.map(\.id) == [first.spot.key] && m.stall.current.map { $0.spot.key != first.spot.key } != false && m.stall.hunches == taste, "\(m.stall.phase)")
        for _ in 0..<4 { await m.look(); #expect(!([m.stall.current].compactMap(\.self) + m.stall.others).contains { $0.spot.key == first.spot.key }) }
        m.isClosed(first.spot.key, false); #expect(m.stall.closed.isEmpty); m.isClosed(first.spot.key, true); #expect(m.stall.closed.map(\.id) == [first.spot.key])
    }
    /// The first tap after setup finds what they picked, also when it was typed a moment ago and nobody has worked out yet where that happens.
    @Test func theFirstTapFindsWhatTheyTyped() async {
        let places: [Joy.Kind] = [.init("the river at low tide", "riverbank"), .init("the old docks", "harbor"), .init("a case of finds", "history museum")], m = model(FakeWorld(ideas: places, ideasTake: .seconds(1.5)))
        m.meet(); #expect(m.put("Mudlarking", as: .toDo)); m.trade(["scrolling"]); #expect(m.stall.isNew && m.stall.joys[0].kinds.isEmpty)
        m.welcome(); await m.look(for: .minutes(25, .soon)); guard case .offer(let o) = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        #expect(!m.stall.isNew && o.want.joy == m.stall.joys[0].id && places.map(\.search).contains(o.want.search) && m.habit(for: o)?.habit == "scrolling", "it's \(o.want.words), looked for as \(o.want.search ?? "itself")")
    }
    @Test func getMeMovingWorksBeforeThereIsAList() async {
        let world = FakeWorld(), m = model(world); await m.look(for: .minutes(25, .soon))
        guard case .offer(let lead) = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        #expect(m.stall.wants.isEmpty && m.stall.others.count == 2 && Set(([lead] + m.stall.others).map(\.want.id)).count == 3)
        #expect(await world.asked.searches.count == 3, "a park, coffee and a bookshop")
        await m.yes(); #expect(m.stall.phase == .going(lead))
    }
    @Test func whatYouTypeIsLookedForAndKept() async {
        let m = model(FakeWorld()), want = m.want("Dumplings", .food)!; #expect(want.words == "dumplings", "the keyboard's capital isn't yours")
        await m.look(for: .want(want)); #expect(m.stall.wants == [want]); guard case .offer(let o) = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }; #expect(o.want == want)
        #expect(m.want("DUMPLINGS", .food) == want && m.want("Maya", .person)?.words == "Maya" && m.want(" , ", .food) == nil)
    }
    @Test func leavingMeansTheAnswerIsIgnored() async {
        let m = model(FakeWorld()), looking = Task { await m.look(for: .minutes(25, .soon)) }; while !m.isLooking { await Task.yield() }
        m.leave(); #expect(m.stall.phase == .empty && !m.isLooking)
        await looking.value; #expect(m.stall.phase == .empty, "an answer nobody is waiting for changes nothing")
    }
    @Test func comingBackToTheAppDoesNotLoseTheQuestion() async {
        let m = model(FakeWorld()), looking = Task { await m.look(for: .minutes(15, .tomorrow)) }; while !m.isLooking { await Task.yield() }
        await m.wake(); #expect(m.stall.ask == .minutes(15, .tomorrow), "the phone asked where it is, and the app woke up again")
        await looking.value; guard case .offer = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
    }
    @Test func aRainyDayIsFreeEvenIfYouOnlyOpenTheApp() async {
        let wet = FakeWorld(rain: 90); var s = Stall(now: Date.now - 86400, secret: 1), r = SplitMix(1); let yesterday = Calendar.current.startOfDay(for: .now) - 6 * 3600
        s.look(for: .minutes(25, .soon), now: yesterday, calendar: .current)
        let o = Outing(want: Want.starters[0], spot: Spot(name: "Kite Steps", latitude: 40.72, longitude: -74, minutes: 11), leave: yesterday, hour: Sky.Hour(start: yesterday, end: yesterday + 3600, tempF: 61, windMph: 5, rainPct: 0))
        s.found(.success([o]), now: yesterday, calendar: .current, using: &r); s.yes(now: yesterday, calendar: .current); s.setOff(now: yesterday); s.arrive(now: yesterday, calendar: .current); s.say(.sweet, now: yesterday, calendar: .current)
        let morning = Calendar.current.startOfDay(for: .now) + 9 * 3600, m = StallModel(stall: s, clock: { morning }) { _ in wet }
        #expect(!m.stall.isFree(morning, calendar: .current)); await m.wake(); #expect(m.stall.isFree(morning, calendar: .current) && m.streak.count == 1 && m.streak.passes == 1)
        let fresh = model(wet); await fresh.wake(); #expect(await wet.asked.forecasts == 1, "nobody without a streak is looked up")
    }
    @Test func everythingIsSavedAndLeftOutOfBackups() async throws {
        let vault = Vault(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json"))
        let m = model(FakeWorld(), vault: vault); _ = m.add("dumplings", .food); await m.look(); await m.yes(); m.setOff()
        #expect(model(FakeWorld(), vault: vault).stall == m.stall)
        #expect(try vault.url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }
    @Test func aFileItCantReadIsSetAsideAndNotLost() throws {
        // iOS keeps the real one in a folder with a space in its name.
        let folder = URL.temporaryDirectory.appending(path: "Application Support \(UUID().uuidString)"), vault = Vault(url: folder.appending(path: "stall.json")), broken = Data("not json".utf8)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true); try broken.write(to: vault.url)
        let m = model(FakeWorld(), vault: vault); #expect(m.stall.phase == .empty, "it starts fresh instead of crashing"); _ = m.add("pho", .food)
        let aside = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).filter { $0.lastPathComponent.contains("set-aside") }
        #expect(aside.count == 1); #expect(try Data(contentsOf: #require(aside.first)) == broken); #expect(vault.load()?.wants.count == 1)
    }
    /// A map that takes its time, streets and tips that take theirs, and somebody who helps with choosing.
    private func slow(streets: Double = 3, tips: [Double] = [3], help: Double = 0) -> FakeWorld {
        var world = FakeWorld(runner: FakeRunner(), chooser: { Advice(order: Array(1...$0.places.count), because: [.kind]) }, chooserTakes: .seconds(help))
        world.streets = SlowStreets(search: .seconds(0.5), time: .seconds(0.4)); world.streetsTake = .seconds(streets); world.tipsTake = tips.map { .seconds($0) }; return world
    }
    /// The log says how long each part of a search took and nothing else: no place, none of their words, nothing about where they are.
    @Test func theLogSaysNothingAboutAnybody() async throws {
        let m = model(slow(help: 0.6)); m.getHelp(true); for words in ["dumplings", "soup", "pho"] { _ = m.add(words, .food) }
        var lines: [String] = []; m.log = { lines.append($0) }; await m.look()
        // Nobody knows where they are, and that's a search too.
        var lost = FakeWorld(); lost.trouble = .noLocation; let n = model(lost); _ = n.add("pho", .food); n.log = { lines.append($0) }; await n.look()
        #expect(lines.count == 2); for line in lines { #expect(line.wholeMatch(of: /LOOK \d+\.\d s: here \d+\.\d, map \d+\.\d \(\d+ asked\), help \d+\.\d, extras \d+\.\d/) != nil, "\(line)") }
    }
    @Test func aSlowWorldNeverHoldsASign() async throws {
        let m = model(FakeWorld(isSlow: true)), start = ContinuousClock.now; _ = m.add("pho", .food); await m.look()
        #expect(ContinuousClock.now - start < .seconds(2)); guard case .offer = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        #expect(m.stall.current?.tips.map(\.thing) == ["fountain"]); try await until { m.stall.current?.tips.count == 2 }
    }
    /// What's worth it there and the streets hold up nothing that's been chosen for more than half a second, and nothing at all when they're there already. What comes later is still added.
    @Test func streetsAndTipsHoldUpNothingForLong() async throws {
        func extras(_ world: FakeWorld) async throws -> (StallModel, Double, String) {
            let m = model(world); for words in ["dumplings", "soup", "pho"] { _ = m.add(words, .food) }; var line = ""; m.log = { line = $0 }; await m.look()
            return (m, try #require((line.firstMatch(of: /extras (\d+\.\d)/)?.1).flatMap { Double($0) }, "\(line)"), line)
        }
        let (_, none, quick) = try await extras(slow(streets: 0, tips: [0])); #expect(none <= 0.3, "\(quick)")
        let (m, some, late) = try await extras(slow(streets: 3, tips: [3])); #expect((0.4...1.5).contains(some), "\(late)")
        #expect(m.stall.current?.tips.isEmpty == true && m.stall.current?.trail == nil); try await until { m.stall.current?.tips.map(\.thing) == ["fountain"] && m.stall.current?.trail != nil }
        // Chosen before the board has arrived, so what they need of that costs nothing.
        var instant = slow(streets: 0.4, tips: [0.4]); instant.streets = nil; let (n, free, third) = try await extras(instant); #expect(free <= 0.1 && n.stall.current?.trail != nil && n.stall.current?.tips.count == 1, "\(third)")
    }
    /// Nobody thought of falconry, so the phone's own model is asked. It's on the list from the start, and if there's no answer it's somewhere most people like.
    @Test func aTypedJoyOpensEvenIfTheModelNeverAnswers() async throws {
        let m = model(FakeWorld(isSlow: true)), start = ContinuousClock.now; m.pick("Falconry")
        #expect(m.joy("falconry")?.kinds.isEmpty == true && m.stall.wants.map(\.words) == ["falconry"]); try await until(15) { m.joy("falconry")?.kinds.isEmpty == false }
        #expect(ContinuousClock.now - start < .seconds(12) && m.opening.isEmpty && m.joy("falconry")!.kinds == Joy.rules(for: "Falconry") && m.stall.taken(m.joy("falconry")!) == [Joy.rules(for: "Falconry")[0]] && !m.joy("falconry")!.kinds.map(\.search).contains("falconry"))
    }
    @Test func aTypedJoyOpensIntoWhatsReallyAround() async throws {
        // Whatever comes back, only places on the list get in, and in the list's words.
        let ideas = [Joy.Kind("a leafy glade", "park"), Joy.Kind("a shaded area and a glance", "forest or glade"), Joy.Kind("a trail with a view", "trail")]
        let both = ["at a park", "on a trail"]
        for (words, around, left, isScarce) in [
            ("Bird watching", ["park"], ["at a park"], false), ("Bird watching", [], both, true), ("Bird watching", nil, both, false),
            // Of what a model picked it's the first. The rest are for when a look finds none of that, so the map isn't asked about them here.
            ("Falconry", ["park", "trail"], both, false), ("Falconry", [], both, false), ("Falconry", nil, both, false),
        ] as [(String, [String]?, [String], Bool)] {
            let m = model(FakeWorld(ideas: ideas, around: around)); m.pick(words); #expect(m.joy(words)?.kinds.count == (words == "Falconry" ? 0 : 2), "what's in the table is there at once")
            try await until { m.joy(words)?.kinds.map(\.words) == left && m.opening.isEmpty && m.scarce.isEmpty != isScarce }
            #expect(m.stall.taken(m.joy(words)!).map(\.words) == (words == "Falconry" ? ["at a park"] : left) && Set(m.stall.wants.map(\.words)) == [words.lowercased()])
        }
    }
    @Test func whatTheyTakeOffMeanwhileStaysOff() async throws {
        let m = model(FakeWorld(isSlow: true)); m.pick("Bird watching"); m.pick("Falconry"); let birds = try #require(m.joy("bird watching"))
        m.take(birds, [birds.kinds[0]]); m.remove(m.stall.wants.last!); try await until(15) { m.joy("falconry")?.kinds.isEmpty == false }
        #expect(m.stall.taken(m.joy("bird watching")!) == [birds.kinds[0]] && m.stall.wants.map(\.words) == ["bird watching"])
    }
    /// From the finger to the map. "The water" used to ask for shops that sell it.
    @Test func whateverIsOfferedIsLookedForByItsPlace() async throws {
        // Somebody comes along to anywhere good, so they're looked for at a table, and what most people like is looked for as well. What they're called never goes on a map.
        for (words, typed, queries) in [("the water", .place, ["marina"]), ("a friend", .person, ["bookstore", "cafe", "coffee", "park"]), ("somewhere new", .place, ["park"]), ("good coffee", .food, ["coffee"]), ("Climbing", .toDo, ["climbing gym"])] as [(String, Typed, [String])] {
            let world = FakeWorld(), m = model(world); #expect(m.put(words, as: typed)); await m.look(for: .want(try #require(m.want(words, as: typed)))); let asked = await world.asked.searches.map(\.query).sorted(); #expect(asked == queries, "\(words): \(asked)")
        }
    }
    /// Asked for by name without being on the list: it's looked for everywhere it could happen, the sign says their words, and with a yes to it it's on the list once. Until then it's only for this question.
    @Test func somethingToDoIsLookedForWhereItHappens() async throws {
        let world = FakeWorld(), m = model(world), want = try #require(m.want("Bird watching", as: .toDo)); #expect(m.stall.wants.isEmpty && m.stall.joys.isEmpty, "asking what it would be changes nothing")
        await m.look(for: .want(want)); #expect(await Set(world.asked.searches.map(\.query)) == ["park", "trail"]); #expect(m.stall.current?.want.words == "bird watching")
        #expect(m.joy("bird watching")?.kinds.count == 2 && m.stall.listed.isEmpty && m.want("bird watching", as: .toDo)?.id == m.stall.wants[0].id)
        await m.yes(); #expect(m.stall.listed.map(\.words) == ["bird watching"]); #expect(m.put("Bird Watching ", as: .toDo) && m.stall.joys.count == 1 && m.stall.listed.count == 1)
        // What nobody thought of gets its place when the sign is up.
        let own = model(FakeWorld(ideas: [Venue.park, .trail].map(\.kind))); await own.look(for: .want(try #require(own.want("Falconry", as: .toDo))))
        #expect(own.stall.current?.want.words == "a park" && own.stall.wants.map(\.words) == ["falconry"] && own.joy("falconry")?.kinds.map(\.search) == ["park", "trail"] && own.stall.taken(own.joy("falconry")!).map(\.search) == ["park"] && own.stall.listed.isEmpty)
        await own.yes(); #expect(own.stall.listed.map(\.words) == ["falconry"])
    }
    /// A phone that still has "a shaded area and a glance" on its list, and something nobody thought of.
    @Test func whatWasTypedBeforeOpensAgainAtLaunch() async throws {
        let saved = try Data(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../SweetWalkKit/Tests/Fixtures/stall-typed-offer.json")), m = StallModel(stall: try JSONDecoder().decode(Stall.self, from: saved), clock: { Staged.opening }) { _ in FakeWorld() }
        #expect(m.joy("bird watching")?.kinds.map(\.words) == ["at a park", "on a trail"] && m.stall.current?.want.words == "bird watching" && m.stall.crate.map(\.words) == ["bird watching"])
        // Its own words used to be what the map was asked for. Now it's what most people like, until somebody has read it.
        var s = Stall(now: Staged.opening, secret: 1); let own = Joy("Falconry", Joy.byItself("Falconry"))!; s.enjoy(own, own.kinds)
        let again = StallModel(stall: s, clock: { Staged.opening }) { _ in FakeWorld() }; #expect(again.stall.wants.map(\.words) == ["falconry"] && again.stall.wants.map(\.search) == [Joy.rules(for: "Falconry")[0].search])
        // With a yes the large model reads it at launch, once, and what it said is there the next time.
        s.getHelp(true); let world = FakeWorld(runner: FakeRunner(), reads: { _ in Meaning(places: [.trail, .museum]) }), read = StallModel(stall: s, clock: { Staged.opening }) { _ in world }
        try await until { read.stall.wants.map(\.search) == ["trail"] }; #expect(read.joy("falconry")?.kinds == [Venue.trail, .museum].map(\.kind)); #expect(await world.asked.wishes == ["joy falconry"])
        let next = StallModel(stall: read.stall, clock: { Staged.opening }) { _ in world }; await next.look(); #expect(await world.asked.wishes == ["joy falconry"], "nobody asks twice")
    }
    /// It's read while they're still on the page where they typed it. The look finds the answer there, and goes to the next kind of place when there's none of the first.
    @Test func whatTheyTypeIsReadBeforeTheyLook() async throws {
        let world = FakeWorld(nowhere: ["antique shop"], runner: FakeRunner(), reads: { $0.words == "something weird" ? Meaning(places: [.antiqueShop, .arcade]) : nil }, readsTake: .seconds(0.3)), m = model(world); m.getHelp(true)
        #expect(m.add("something weird", .place)); try await until { m.stall.wants[0].search == "antique shop" }; #expect(await world.asked.searches.isEmpty); #expect(await world.asked.wishes == ["go something weird"])
        await m.look(for: .want(m.stall.wants[0])); let searched = await world.asked.searches.map(\.query); #expect(searched.first == "antique shop" && searched.contains("arcade") && !searched.contains { $0.contains("weird") }, "\(searched)")
        #expect(m.stall.current?.want.words == "an arcade" && m.stall.wants.map(\.words) == ["something weird"]); #expect(await world.asked.wishes.count == 1)
        // Something to do goes the same way, and the phone's own model is only asked when there's no answer.
        let joy = model(FakeWorld(runner: FakeRunner(), reads: { _ in Meaning(places: [.museum]) }, ideas: [Venue.park.kind])); joy.getHelp(true); joy.pick("Falconry"); try await until { joy.joy("falconry")?.kinds == [Venue.museum.kind] }
        for reads in [nil, { _ in nil }, { _ in Meaning(places: []) }] as [(@Sendable (Wish) -> Meaning?)?] { let alone = model(FakeWorld(runner: FakeRunner(), reads: reads, ideas: [Venue.park.kind])); alone.getHelp(true); alone.pick("Falconry"); try await until { alone.joy("falconry")?.kinds == [Venue.park.kind] } }
    }
    /// Whoever looks right away waits a moment for a reading, and never long.
    @Test func aReadingThatNeverComesHoldsUpNoSign() async throws {
        let m = model(FakeWorld(runner: FakeRunner(), reads: { _ in Meaning(places: [.arcade]) }, readsTake: .seconds(60))), start = ContinuousClock.now; m.getHelp(true); #expect(m.add("something weird", .place)); await m.look(for: .want(m.stall.wants[0]))
        let took = ContinuousClock.now - start; #expect(took < .seconds(4.5), "\(took)"); guard case .offer(let o) = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        #expect(o.want.search != "arcade" && !(o.want.search ?? "").contains("weird"))
    }
    @Test func inAnotherLanguageThePlacesAreSaidAgain() {
        let m = model(FakeWorld()), before = Tongue.current; defer { Tongue.current = before }
        func opened(_ stall: Stall, in tongue: Tongue) -> StallModel { StallModel(stall: stall, tongue: tongue, clock: { Staged.opening }) { _ in FakeWorld() } }
        m.pick("Bird watching"); let s = opened(m.stall, in: .spanish); #expect(s.joy("bird watching")?.kinds.map(\.words) == ["en un parque", "en un sendero"] && s.stall.taken(s.joy("bird watching")!).count == 2 && s.stall.listed.map(\.words) == ["bird watching"])
        #expect(opened(s.stall, in: .english).joy("bird watching")?.kinds.map(\.words) == ["at a park", "on a trail"])
    }
    /// A sign, and how long it took. The board needs 0.9 seconds by itself.
    private func sign(_ world: FakeWorld) async throws -> (StallModel, Duration) {
        let m = model(world); m.getHelp(true); for words in ["dumplings", "soup", "pho"] { _ = m.add(words, .food) }
        let start = ContinuousClock.now; await m.look(); let took = ContinuousClock.now - start
        guard case .offer = m.stall.phase else { Issue.record("no sign: \(m.stall.phase)"); return (m, took) }
        return (m, took)
    }
    /// Nobody answers, or somebody does and says nothing. Either way there's a sign as soon as ever, and its other side says who chose.
    @Test func withoutAnAnswerThePhoneChooses() async throws {
        for chooser in [nil, { _ in nil }, { _ in Advice(order: []) }] as [(@Sendable (Note) -> Advice?)?] {
            let world = FakeWorld(runner: FakeRunner(), chooser: chooser), (m, took) = try await sign(world)
            #expect(took < .seconds(2.5) && m.stall.current?.why == nil); #expect(m.advised(try #require(m.stall.current)) == "No answer came in time, so this \(m.words.device) chose by itself." && m.stall.others.allSatisfy { m.advised($0) == nil }); #expect(await world.asked.notes.count == 1)
        }
    }
    @Test func anAnswerThatNeverComesIsWaitedForForASecondAndAHalf() async throws {
        let (m, took) = try await sign(FakeWorld(runner: FakeRunner(), chooser: { _ in Advice(order: [1]) }, chooserTakes: .seconds(60)))
        #expect(took > .seconds(1.4) && took < .seconds(2.9) && m.stall.current?.why == nil, "\(took)")
    }
    /// It's asked while the looking board still arrives, so an answer that's quick costs nobody anything.
    @Test func anAnswerInTheUsualTimeMakesNoSignLate() async throws {
        let without = try await sign(FakeWorld(runner: FakeRunner(), isSlow: true)).1
        let (m, with) = try await sign(FakeWorld(runner: FakeRunner(), chooser: { Advice(order: Array(1...$0.places.count), because: [.kind]) }, chooserTakes: .seconds(0.7), isSlow: true))
        #expect(with < without + .seconds(0.7), "\(with) with, \(without) without"); #expect(m.stall.help?.asked?.order.isEmpty == false)
    }
    /// One that's too late for this sign is used for the next, without asking again.
    @Test func aLateAnswerIsForTheNextSign() async throws {
        let world = FakeWorld(runner: FakeRunner(), chooser: { Advice(order: Array(1...$0.places.count), because: [.kind]) }, chooserTakes: .seconds(5)), (m, _) = try await sign(world)
        #expect(m.stall.current?.why == nil); try await until { m.stall.help?.asked?.advice != nil }
        m.no(.badTime); await m.look(); #expect(await world.asked.notes.count == 1)
    }
    /// Quit while the board says it's looking, and the sign is there when you come back.
    @Test func quittingWhileItAsksLosesNothing() async throws {
        let vault = Vault(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")), slow = model(FakeWorld(runner: FakeRunner(), chooser: { _ in nil }, chooserTakes: .seconds(60)), vault: vault)
        // One place to go is nothing to choose from, so it takes more than one want before anybody is asked.
        slow.getHelp(true); for words in ["dumplings", "soup", "pho"] { _ = slow.add(words, .food) }; let asking = Task { await slow.look() }; try await until { slow.stall.help?.asked != nil }
        let world = FakeWorld(runner: FakeRunner(), chooser: { _ in Advice(order: [1]) }), again = model(world, vault: Vault(url: { let copy = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).json"); try? FileManager.default.copyItem(at: vault.url, to: copy); return copy }()))
        #expect(again.stall.phase == .looking && again.stall.wants.count == 3); await again.wake()
        guard case .offer = again.stall.phase else { Issue.record("\(again.stall.phase)"); return }
        #expect(await world.asked.notes.isEmpty, "that list has been asked about today"); await asking.value
    }
    /// "Bird watching" was nowhere near, and the next board promised it.
    @Test func whatTheMapCantFindIsntPromised() async throws {
        for (around, isPromised) in [([], false), (["park"], true)] as [([String], Bool)] {
            // Asked right after the first walk, which was for dumplings.
            let first = try #require(Staged.model(["-staged", "asking"])).stall, m = StallModel(stall: first, clock: { Staged.opening }) { _ in FakeWorld(around: around) }; #expect(m.stall.phase == .asking)
            m.pick("Bird watching"); try await until { isPromised ? m.joy("bird watching")?.kinds.count == 1 : !m.scarce.isEmpty }
            m.doneAsking(); #expect(m.stall.phase == .closed(.finished), "and then the start screen")
            #expect(m.scarce.isEmpty == isPromised); #expect(m.stall.next?.words == (isPromised ? "bird watching" : "dumplings"), "there has to be somewhere to go for it")
        }
    }
    /// It takes the phone a second or two, and it says the same every time. No answer is worth another try.
    @Test func thePhonesModelIsAskedAboutTheSameWordsOnce() async {
        let words = "somewhere \(UUID())", says = Mutex<(asked: Int, now: [Venue])>((0, []))
        func ask(from places: [Venue] = Venue.allCases) async -> [Venue] { await Reader.places(for: words, from: places) { _, _ in says.withLock { $0.asked += 1; return $0.now } } }
        #expect(await ask().isEmpty); says.withLock { $0.now = [.park] }; #expect(await ask() == [.park]); #expect(says.withLock(\.asked) == 2)
        #expect(await ask() == [.park]); #expect(says.withLock(\.asked) == 2)
        _ = await ask(from: Venue.withFood); #expect(says.withLock(\.asked) == 3, "from other places it can be another one")
    }
    /// The answer's shape is a list of names. There's no field in it where a model could write anything of its own.
    @Test func theModelsAnswerCanOnlyBeNamesFromTheList() throws {
        let shape = String(decoding: try JSONEncoder().encode(Reader.shape(of: Venue.allCases)), as: UTF8.self)
        for venue in Venue.allCases { #expect(shape.contains("\"\(venue.name)\""), "\(venue.name)") }
        #expect(shape.contains("\"enum\"") && shape.contains("\"maxItems\":\(Venue.most)"), "\(shape)")
    }
}

/// Nothing like it close by, and weather in the way. What goes up is worked out in the kit; this is whether the app asks, says so and keeps at it.
@MainActor struct NextBestTests {
    private let today = Calendar.current.startOfDay(for: .now)
    private func at(_ hour: Double) -> Date { today + hour * 3600 }
    private func wind(until: Date) -> Sky.Alert { Sky.Alert(event: "Wind Advisory", severity: "Moderate", from: nil, until: until, headline: "WIND ADVISORY REMAINS IN EFFECT") }
    private func model(_ world: FakeWorld, _ stall: Stall? = nil) -> StallModel { let nine = at(9), m = StallModel(stall: stall, clock: { nine }) { _ in world }; if stall == nil { _ = m.add("good coffee", .food) }; return m }
    /// Coffee at half past three, said yes to at nine.
    private func plan(_ weather: Weather) -> (StallModel, Outing, Ears) {
        var s = Stall(now: at(9), secret: 1); let coffee = Want("good coffee", .food)!, hour = Weather.fine().hours[15]
        s.add(coffee); s.welcome(); s.answerJoys(now: at(9)); s.look(now: at(9), calendar: .current)
        let o = Outing(want: coffee, spot: Spot(name: "Small Hours", latitude: 40.72, longitude: -74, minutes: 14), leave: at(15.5), hour: hour); s.putUp(o, now: at(9)); s.yes(now: at(9), calendar: .current)
        let m = model(FakeWorld(weather: weather), s), ears = Ears(); m.bell = ears; ears.notify(.nudge, m.words.nudge(o, now: at(9)), at: o.leave - 600); return (m, o, ears)
    }
    private func isWalking(_ m: StallModel) -> Bool { if case .walking = m.stall.phase { true } else { false } }

    @Test func lookingForSomethingElseIsSaid() async throws {
        let m = model(FakeWorld(nowhere: ["coffee"])), looking = Task { await m.look() }
        try await until { m.isLookingFurther }; #expect(m.stall.phase == .looking); await looking.value
        #expect(m.stall.current.flatMap { m.words.above($0)?.about } == "No good coffee within 25 minutes. This is close by.")
    }
    /// Four looks in a minute ask for the forecast once.
    @Test func theForecastDoesForAFewLooks() async {
        let world = FakeWorld(), m = model(world); await m.look()
        for reason in [Taste.Reason.notInTheMood, .badTime, .tooFar] { m.no(reason); await m.look() }
        #expect(await world.asked.forecasts == 1)
    }
    @Test func theWeatherIsTheirsToJudge() async throws {
        let m = model(FakeWorld(weather: Weather(Weather.fine(wind(until: at(48)))))); await m.look()
        #expect(m.stall.phase == .closed(.weather("Wind advisory remains in effect")) && m.stall.mayGoAnyway); let row = try #require(m.stall.goodDays.first); #expect(row.leave >= at(48))
        await m.goAnyway(); let lead = try #require(m.stall.current)
        #expect(lead.leave < at(48) && m.words.above(lead)?.weather?.source == "You said go anyway" && lead.outlook?.mayOrder != true)
        // One of the good days instead.
        let other = model(FakeWorld(weather: Weather(Weather.fine(wind(until: at(48)))))); await other.look(); let good = try #require(other.stall.goodDays.first)
        await other.take(good); #expect(other.stall.phase == .offer(good) && good.outlook?.mayOrder == true); await other.yes(); #expect(other.stall.plan?.id == good.id && !other.stall.mayLeave(now: other.now, calendar: other.calendar))
    }
    /// The plan waits while the weather's in its way, and its reminder is only there when the plan is.
    @Test func aPlanWaitsForTheWeather() async {
        let weather = Weather(Weather.fine(wind(until: at(18)))), (m, o, ears) = plan(weather); #expect(ears[.nudge] != nil); await m.wake()
        #expect(m.stall.phase == .closed(.weather("Wind advisory remains in effect")) && m.stall.plan?.id == o.id && ears[.nudge] == nil)
        // It's asked about again each time the app opens, and when it's turned the plan is back.
        weather.turn(Weather.fine()); await m.wake(); #expect(m.stall.plan?.id == o.id && m.stall.reasonToStay == nil && ears[.nudge] == o.leave - 600)
        let (other, same, bell) = plan(Weather(Weather.fine(wind(until: at(18))))); await other.wake(); await other.goAnyway()
        #expect(other.stall.reasonToStay == nil && other.stall.plan?.leave == same.leave && bell[.nudge] == same.leave - 600 && other.words.above(other.stall.plan!, isPlan: true)?.weather?.source == "You said go anyway")
        // Nobody knows, so nothing changes.
        let (silent, _, still) = plan(Weather(nil)); await silent.wake(); #expect(silent.stall.reasonToStay == nil && still[.nudge] != nil)
    }
    /// The same thing later moves the plan with one tap, because its button names the time, and what rings is for that time. One of the others would only be a suggestion. Nothing rings for the old one.
    @Test func whatTheyDoAboutItIsUpToThem() async throws {
        let (m, o, ears) = plan(Weather(Weather.fine(wind(until: at(18))))); await m.wake(); #expect(m.stall.hasTurned && ears[.weather] == o.leave - 3600 && ears[.nudge] == nil)
        let later = try #require(m.stall.later); await m.take(later); #expect(m.stall.plan?.id == o.id && m.stall.plan?.leave == later.leave && later.leave > o.leave && !m.stall.hasTurned && ears[.weather] == nil, "\(m.stall.phase)"); #expect(ears[.nudge].map { (o.leave...later.leave).contains($0) } == true, "it rings at \(ears[.nudge]?.description ?? "no time")")
        let (other, _, bell) = plan(Weather(Weather.fine(wind(until: at(18))))); await other.wake(); let was = other.stall; await other.seeOthers(); #expect(other.stall == was && bell[.weather] != nil, "there was nothing beside it, so it's still the plan")
        let (gone, _, rung) = plan(Weather(Weather.fine(wind(until: at(18))))); await gone.wake(); await gone.goAnyway(); #expect(rung[.weather] == nil && rung[.nudge] != nil); gone.changeOfPlan(); #expect(rung[.nudge] == nil)
    }
    /// Off at nine, with a plan for half past three. What counts is what it's like at nine, and nobody stands at the door for more than two seconds.
    @Test func leavingEarlyAsksFirst() async throws {
        let (m, o, _) = plan(Weather(Weather.fine(wind(until: at(12))))); m.setOff(); try await until { m.stall.reasonToStay != nil }
        #expect(m.stall.goodDays.first?.id == o.id, "it's fine by then"); await m.take(m.stall.goodDays[0]); #expect(m.stall.plan?.id == o.id && m.stall.reasonToStay == nil)
        m.setOff(); try await until { m.stall.reasonToStay != nil }; await m.goAnyway(); #expect(isWalking(m), "they were on their way")
        let slow = Weather(nil); slow.turn(Weather.fine(), takes: .seconds(30)); let (late, _, _) = plan(slow), start = ContinuousClock.now
        late.setOff(); late.setOff(); #expect(!isWalking(late)); try await until { late.isAtTheDoor }; #expect(late.says == "Checking the weather first.")
        try await until { isWalking(late) }; #expect((1.9...3).contains((ContinuousClock.now - start) / .seconds(1)) && !late.isAtTheDoor)
    }
    /// After "Another time", a second look is still for another time: with the calendar, or once after dark is fine. What was up is one step back all the same, and nothing is learned twice.
    @Test func aSecondLookIsForTheSameThing() async throws {
        let m = model(FakeWorld()); await m.look(); let first = try #require(m.stall.current); await m.better(.badTime); #expect(m.stall.wish == .badTime)
        let learned = m.stall.hunches; m.change { $0.afterDark = true }; await m.lookAgain()
        #expect(m.stall.wish == .badTime && m.stall.current != nil && m.stall.hunches == learned && m.stall.rules.afterDark)
        await m.back(); #expect(m.stall.current?.id == first.id && m.stall.wish == nil)
    }
    /// The connection comes back, and so does what they asked for.
    @Test func itLooksAgainWhenTheresASignal() async throws {
        let line = Line(); line.cut(); let m = model(FakeWorld(line: line)); await m.look(for: .minutes(25, .soon)); #expect(m.stall.phase == .closed(.offline))
        try await until { line.isHeard }; line.mend(); try await until { m.stall.current != nil }; #expect(m.stall.ask == .minutes(25, .soon))
    }
}

/// Going now. What fits this minute is worked out in the kit; this is what the phone does about it, and what it leaves alone.
@MainActor struct GoNowTests {
    private func at(_ hour: Double) -> Date { Calendar.current.startOfDay(for: .now) + hour * 3600 }
    private let hands = Hands()
    /// A clock that only moves when it's told to.
    private final class Hands: Sendable { private let time = Mutex(Date.distantPast); var now: Date { get { time.withLock { $0 } } set { time.withLock { $0 = newValue } } } }
    private func model(_ world: FakeWorld) -> (StallModel, Ears) {
        let hands = hands, m = StallModel(clock: { hands.now }) { _ in world }, ears = Ears(); hands.now = at(12); m.bell = ears; m.moment = .milliseconds(20); m.spend(1500); _ = m.add("dumplings", .food)
        m.change { $0.afterDark = true }   // where the made-up places are, the sun may be down while it's noon here
        return (m, ears)
    }
    private func isWalking(_ m: StallModel) -> Bool { if case .walking = m.stall.phase { true } else { false } }

    /// Nobody's reminded to leave when they've left, and nothing is ordered on the way out. The helper only has a look at the place, as it does for every suggestion.
    @Test func theyreOutAndNothingRings() async throws {
        let runner = FakeRunner(), (m, ears) = model(FakeWorld(runner: runner)); await m.look(for: .minutes(25, .now)); #expect(m.stall.current?.goesNow == true)
        try await until { m.stall.run?.canBeReady == true }; m.letsGo(); m.letsGo(); try await until { isWalking(m) }; try await until { m.stall.toSay == nil }
        #expect(ears[.nudge] == nil && m.stall.plan == nil)
        for ask in await runner.asks { if case .go(let trip) = ask { #expect(trip.items.isEmpty && trip.yes == nil) } }
        // A walk with a time is another matter, and it still is while they're out on one for now.
        let (planned, bell) = model(FakeWorld()); await planned.look(for: .minutes(25, .tomorrow)); await planned.yes(); #expect(bell[.nudge] != nil)
        let when = bell[.nudge]; await planned.look(for: .minutes(25, .now)); #expect(bell[.nudge] == when); planned.letsGo(); try await until { isWalking(planned) }; #expect(planned.stall.plans.count == 1); try await until { bell[.nudge] == when }
    }
    /// It's about this minute, so the forecast from a moment ago won't do.
    @Test func theWeatherIsAskedForInThisLook() async {
        let world = FakeWorld(), (m, _) = model(world); await m.look(for: .minutes(25, .soon)); await m.look(for: .minutes(25, .soon)); #expect(await world.asked.forecasts == 1)
        await m.look(for: .minutes(25, .now)); #expect(await world.asked.forecasts == 2)
    }
    /// The suggestion has been up for a while, and by now they'd be late. It looks again by itself and says why.
    @Test func whatCameUpMeanwhileIsntWalkedInto() async throws {
        let (m, _) = model(FakeWorld(taken: [DateInterval(start: at(13), end: at(14))])); await m.look(for: .minutes(25, .now)); #expect(m.stall.current?.goesNow == true)
        hands.now = at(12) + 20 * 60; m.letsGo(); try await until { m.stall.current?.goesNow == false }
        let lead = try #require(m.stall.current); #expect(!isWalking(m) && lead.leave >= at(14) && m.words.above(lead)?.about?.hasSuffix("so nothing fits right now.") == true, "\(m.words.above(lead)?.about ?? "")")
        // And the wind may have come up.
        let sky = Weather(Weather.fine()), (other, _) = model(FakeWorld(weather: sky)); await other.look(for: .minutes(25, .now)); #expect(other.stall.current?.goesNow == true)
        sky.turn(Weather.fine(Sky.Alert(event: "Wind Advisory", severity: "Moderate", from: nil, until: at(20), headline: "WIND ADVISORY REMAINS IN EFFECT"))); hands.now = at(12) + 20 * 60
        other.letsGo(); try await until { other.stall.phase == .closed(.weather("Wind advisory remains in effect")) }; #expect(other.stall.mayGoAnyway)
        await other.goAnyway(); #expect(other.stall.current?.goesNow == true); other.letsGo(); try await until { isWalking(other) }
    }
    /// Neither the calendar nor the weather keeps anybody standing at the door.
    @Test func nobodyStandsAtTheDoor() async throws {
        let slow = Weather(Weather.fine()), (m, _) = model(FakeWorld(weather: slow)); await m.look(for: .minutes(25, .now)); slow.turn(Weather.fine(), takes: .seconds(30)); hands.now = at(12) + 50 * 60
        let start = ContinuousClock.now; m.letsGo(); try await until { m.isAtTheDoor }; try await until { isWalking(m) }; #expect(ContinuousClock.now - start < .seconds(3) && !m.isAtTheDoor)
    }
}

/// A world with streets of its own, that keeps what they say the way the real one does. Every question is counted, and can take a while.
private struct Village: World, SweetWalkCore.Map {
    private final class Said: Sendable { let all = Mutex<(searches: [String], times: Int, skies: Int)>(([], 0, 0)) }
    private let said = Said(), lately = Lately()
    var takes = Duration.zero, weather = Weather(Weather.fine()), knowsWhere = true, shops: Shops?
    func cards(_ ask: CardAsk) async -> CardNews? { if let shops { await shops.answer(ask) } else { Shops.neverShut(ask) } }
    var searches: [String] { said.all.withLock { $0.searches } }
    var times: Int { said.all.withLock { $0.times } }
    var skies: Int { said.all.withLock { $0.skies } }

    func here() async throws -> Here { Here(latitude: 40.71, longitude: -74) }
    func find(_ searches: [Lookup], near here: Here, rules: Rules, _ bounds: Bounds) async -> Found { await Finder(map: self, lately: lately, from: here.dot, now: .now, bounds).find(searches, rules) }
    func spots(for search: Lookup, near here: Here, rules: Rules) async throws -> [Spot] { throw Trouble.offline }
    func sky(over here: Here) async throws -> Sky { said.all.withLock { $0.skies += 1 }; let now = weather.said; try? await Task.sleep(for: now.takes); if let sky = now.sky { return sky }; throw Trouble.offline }
    func busy(_ span: DateInterval) async -> [DateInterval] { [] }

    func search(_ lookup: Lookup, within meters: Double, _ way: Way) async throws -> [Somewhere] { said.all.withLock { $0.searches.append(lookup.query) }; try? await Task.sleep(for: takes); return [Somewhere("Lucky Fold", Dot(40.72, -74))] }
    func minutes(to place: Dot, _ way: Way, asWalk: Bool) async throws -> Int? { said.all.withLock { $0.times += 1 }; try? await Task.sleep(for: takes); return 14 }
    func write(_ asked: SweetWalkCore.Asked) async {}
}

/// The seconds somebody takes to say when are good for looking. The board they say it on doesn't wait for any of it.
@MainActor struct WhileTheySayWhenTests {
    /// It's noon and stays noon, unless time `moves`.
    private func model(_ world: Village, moves: Bool = false) -> StallModel {
        let noon = Calendar.current.startOfDay(for: .now) + 12 * 3600, start = ContinuousClock.now, m = StallModel(clock: { moves ? noon + (ContinuousClock.now - start) / .seconds(1) : noon }) { _ in world }; _ = m.add("dumplings", .food); _ = m.add("good bread", .food)
        m.change { $0.afterDark = true; $0.latestHour = 23 }; return m   // where the made-up places are, the sun may be down while it's noon here
    }
    private func dumplings(_ m: StallModel) -> Ask.What { .want(m.stall.wants[0]) }

    /// With the step or without it, it's the same questions. After the tap on a time there are none left.
    @Test func nothingIsAskedTwice() async throws {
        for (when, isNamed) in [(Ask.When.now, true), (.tomorrow, true), (.tomorrowFrom(13 * 60), true), (.now, false), (.laterToday, false)] {
            let straight = Village(), a = model(straight); await a.look(for: (isNamed ? dumplings(a) : .minutes(25)).at(when))
            let early = Village(), b = model(early), what = isNamed ? dumplings(b) : .minutes(25); b.lookEarly(for: what); b.lookEarly(for: what)
            try await until { early.searches.count == straight.searches.count && early.times == straight.times && early.skies == 1 }; try await Task.sleep(for: .milliseconds(50))
            #expect(b.stall.phase == .empty, "nothing goes up before they've said when")
            await b.look(for: what.at(when)); guard case .offer(let o) = b.stall.phase else { Issue.record("\(b.stall.phase)"); continue }
            #expect(o.goesNow == (when == .now) && early.searches.sorted() == straight.searches.sorted() && early.times == straight.times && early.skies == 1 && straight.skies == 1, "\(what), \(when): \(early.searches), \(straight.searches)")
        }
    }
    /// A tap while the first questions are still on their way waits for those, and for the forecast, which takes longer than the map.
    @Test func aQuickTapWaitsForWhatsOnItsWay() async {
        var slow = Village(); slow.takes = .seconds(0.6); slow.weather.turn(Weather.fine(), takes: .seconds(2.5)); let m = model(slow); m.lookEarly(for: dumplings(m)); try? await Task.sleep(for: .milliseconds(200))
        await m.look(for: dumplings(m).at(.now)); #expect(m.stall.current?.goesNow == true && slow.searches == ["dumplings"] && slow.times == 1 && slow.skies == 1, "\(slow.searches), \(slow.times), \(slow.skies)")
    }
    /// From the tap on a time to the board, with a map and a forecast that take their time over every question.
    @Test func theStepCostsNoTime() async throws {
        func slow() -> Village { var it = Village(); it.takes = .seconds(1.5); it.weather.turn(Weather.fine(), takes: .seconds(2)); return it }
        let clock = ContinuousClock(), a = model(slow()), b = model(slow()), without = await clock.measure { await a.look(for: dumplings(a).at(.now)) }
        b.lookEarly(for: dumplings(b)); try await Task.sleep(for: .seconds(3.5)); let with = await clock.measure { await b.look(for: dumplings(b).at(.now)) }
        print("from the tap on a time to the board: \(without) without the step, \(with) with it"); #expect(with + .seconds(1.5) < without && a.stall.current?.want.words == "dumplings" && b.stall.current?.want.words == "dumplings", "\(with), \(without)")
    }
    /// They've gone back. The question that's out comes back and is kept, and nothing else is asked.
    @Test func goingBackStopsIt() async throws {
        var slow = Village(); slow.takes = .seconds(0.3); let m = model(slow); m.lookEarly(for: dumplings(m)); try await until { slow.searches.count == 1 }; m.stopEarly()
        try await Task.sleep(for: .seconds(0.8)); #expect(slow.searches == ["dumplings"] && slow.times == 0 && m.stall.phase == .empty)
        // And forward again: it goes on where it was.
        m.lookEarly(for: dumplings(m)); try await until { slow.times == 1 }; #expect(slow.searches == ["dumplings"])
        // Something else stops it just the same.
        let other = Village(), n = model(other); n.lookEarly(for: dumplings(n)); n.lookEarly(for: .want(n.stall.wants[1])); try await until { other.times == 1 }; try await Task.sleep(for: .milliseconds(100)); #expect(other.searches == ["bakery"], "\(other.searches)")
    }
    /// Reading a board is no reason for iOS to ask where they are.
    @Test func nobodyIsAskedWhereTheyAreForIt() async throws {
        var shy = Village(); shy.knowsWhere = false; let m = model(shy); m.lookEarly(for: dumplings(m)); try await Task.sleep(for: .milliseconds(200)); #expect(shy.searches.isEmpty && shy.skies == 0 && m.times(for: dumplings(m), asOf: m.now).count == 3)
        await m.look(for: dumplings(m).at(.now)); #expect(m.stall.current?.goesNow == true)
    }
    /// The board is there with all its times before the forecast is. What the sky does comes in later, and the rest stays as it was.
    @Test func aSlowForecastAddsALineAndMovesNothing() async throws {
        let slow = Village(); slow.weather.turn(Weather.fine(rain: 90), takes: .seconds(1)); let m = model(slow), first = m.times(for: dumplings(m), asOf: m.now); m.lookEarly(for: dumplings(m))
        #expect(first.map(\.means.name) == ["Right now", "Later today", "Tomorrow"] && first.allSatisfy { $0.means.sky == nil && !$0.means.leave.isEmpty })
        try await until { m.times(for: dumplings(m), asOf: m.now)[0].means.sky != nil }; let then = m.times(for: dumplings(m), asOf: m.now)
        #expect(then.map(\.choice.when) == first.map(\.choice.when) && then.map(\.means.name) == first.map(\.means.name) && then.map(\.means.leave) == first.map(\.means.leave) && then.allSatisfy { $0.means.sky != nil }, "\(then.map(\.means.spoken))")
        // One that never answers holds nobody up either.
        let never = Village(); never.weather.turn(nil); let n = model(never); n.lookEarly(for: dumplings(n)); try await until { never.skies == 1 }; #expect(n.times(for: dumplings(n), asOf: n.now).map(\.means.leave) == first.map(\.means.leave))
    }
    /// A forecast from an hour before they came to say when is about that hour. Right now is about this minute.
    /// With the board up where they say when, the new one is asked for there, and nobody waits for it after the tap.
    @Test(arguments: [false, true]) func rightNowIsAboutThisMinute(_ isEarly: Bool) async throws {
        let world = Village(), m = model(world, moves: true); await m.look(for: dumplings(m).at(.tomorrow)); #expect(world.skies == 1); m.leave()
        if isEarly { m.lookEarly(for: dumplings(m)); try await until { world.skies == 2 } }
        await m.look(for: dumplings(m).at(.now)); #expect(world.skies == 2 && m.stall.current?.goesNow == true)
    }
    /// Home by five, and it's six. One tap lifts that for this walk, My kind of walk stays as it is, and so does the next question.
    @Test func whatsLiftedIsLiftedOnce() async throws {
        let evening = Calendar.current.startOfDay(for: .now) + 18 * 3600, m = StallModel(clock: { evening }) { _ in Village() }; _ = m.add("dumplings", .food); m.change { $0.afterDark = true; $0.latestHour = 17 }; let rules = m.stall.rules
        for _ in 0..<2 {
            await m.look(for: dumplings(m).at(.now)); let next = try #require(m.stall.current); #expect(!next.goesNow && next.lift == Lift(hours: true))
            await m.lift(next.lift!); #expect(m.stall.current?.goesNow == true && m.stall.current?.miss == nil && m.stall.rules == rules, "\(m.stall.phase)")
        }
    }
}

/// The line it's from, because a test has more than one thing to wait for.
struct TookTooLong: Error { var line = #line }
@MainActor func until(_ seconds: Double = 20, line: Int = #line, _ done: () -> Bool) async throws {
    let end = ContinuousClock.now + .seconds(seconds)
    while !done() { guard ContinuousClock.now < end else { throw TookTooLong(line: line) }; try await Task.sleep(for: .milliseconds(10)) }
}

/// Paying for an order on Square's page: when it's asked how that stands, and what happens to the page. How it can stand and what's said about it is tested in the kit. Two seconds are 40 milliseconds here.
@MainActor struct PayingTests {
    /// The page somebody has open, until they close it.
    @MainActor private final class Visit {
        private(set) var opened: [Checkout] = [], isOpen = false, wasPutAway = false
        func open(_ page: Checkout) async {
            opened.append(page); isOpen = true; wasPutAway = false
            while isOpen { do { try await Task.sleep(for: .milliseconds(2)) } catch { wasPutAway = true; isOpen = false } }
        }
        func close() { isOpen = false }
    }
    private let visit = Visit()
    private static let pace = Duration.milliseconds(40)
    private final class Watch: Sendable { private let at = Mutex(Staged.opening); var now: Date { get { at.withLock { $0 } } set { at.withLock { $0 = newValue } } } }
    private let watch = Watch()
    private func model(_ runner: FakeRunner, vault: Vault? = nil) -> StallModel {
        let visit = visit, watch = watch, m = StallModel(vault: vault, clock: { watch.now }) { _ in FakeWorld(runner: runner, visits: { await visit.open($0) }) }; m.moment = Self.pace / 2; m.spend(1500); return m
    }
    /// Out of the door, with something that has to be paid.
    private func out(_ runner: FakeRunner, vault: Vault? = nil) async throws -> StallModel {
        let m = model(runner, vault: vault); _ = m.add("dumplings", .food); await m.look(); await m.yes(); try await until { m.stall.deal != nil }
        m.haveItReady(); try await until { m.stall.run?.isSet == true }; m.setOff(); return m
    }
    /// How long there was between one ask and the next.
    private func gaps(_ runner: FakeRunner, from first: Int = 0) async -> [Duration] { let all = await runner.looks.dropFirst(first); return zip(all.dropFirst(), all).map { $0 - $1 } }
    /// A clock can be a hair early.
    private static let least = pace - .milliseconds(4)

    @Test func itAsksWhileThePageIsOpenAndNotMoreOften() async throws {
        let runner = FakeRunner("square"), m = try await out(runner); try await until { m.matter == .pay(.unpaid) }
        #expect(await gaps(runner).allSatisfy { $0 >= Self.least }, "it was asked again until there was a page"); let before = await runner.looks.count
        try await Task.sleep(for: Self.pace * 5); #expect(await runner.looks.count == before, "nobody has the page open, so nothing can have come of it")
        m.pay(); m.pay(); try await until { visit.isOpen }; try await Task.sleep(for: Self.pace * 8); let asks = await runner.looks.count - before
        #expect((3...9).contains(asks) && visit.opened.count == 1, "\(asks)"); #expect(await gaps(runner, from: before).allSatisfy { $0 >= Self.least })
        // The moment it's paid the page goes away by itself, the board says so, and nobody asks any more.
        await runner.says(.paid); try await until { !visit.isOpen }; #expect(visit.wasPutAway && m.matter == .pay(.paid) && m.words.inPocket(m.stall.run) == "Say 4207 at the counter.")
        try await Task.sleep(for: Self.pace * 2); let after = await runner.looks.count; try await Task.sleep(for: Self.pace * 12); #expect(await runner.looks.count == after)
    }
    /// Closing it proves nothing. It's asked at once, and once more when Square can really have been asked again. Then the board is what it was.
    @Test func comingBackAsksAtOnce() async throws {
        let runner = FakeRunner("square"), m = try await out(runner); try await until { m.matter == .pay(.unpaid) }; m.moment = .seconds(0.5)
        /// Waits until it's been asked again.
        func asked(since count: Int) async throws { for _ in 0..<2000 where await runner.looks.count == count { try await Task.sleep(for: .milliseconds(1)) } }
        let first = await runner.looks.count; m.pay(); try await asked(since: first); try await Task.sleep(for: .milliseconds(50)); let before = await runner.looks.count
        visit.close(); try await asked(since: before)
        #expect(await runner.looks.count == before + 1); #expect(try #require(await gaps(runner).last) < .seconds(1), "at once, although the two seconds aren't over"); #expect(m.matter == .pay(.unpaid))
        try await Task.sleep(for: .seconds(1.5)); #expect(await runner.looks.count == before + 2 && m.matter == .pay(.unpaid) && !visit.wasPutAway)
        // It was paid in that last moment.
        m.pay(); try await until { visit.isOpen }; await runner.says(.paid); visit.close(); try await until { m.matter == .pay(.paid) }
    }
    /// Nobody can tell, so the page they have open stays open.
    @Test func notKnowingLeavesThePageAlone() async throws {
        let runner = FakeRunner("square-open"), m = try await out(runner); try await until { m.matter == .pay(.unsure) }; m.pay(); try await until { visit.isOpen }
        try await Task.sleep(for: Self.pace * 5); #expect(visit.isOpen && !visit.wasPutAway); await runner.says(.late); try await until { m.matter == .pay(.late) && !visit.isOpen }; #expect(visit.wasPutAway)
    }
    /// They walk on with the page closed. When their time is up it's asked by itself, and with no answer to that the board stops saying that they may pay.
    @Test(arguments: [false, true]) func whenTheirTimeIsUpItsAskedOnceMore(_ isAway: Bool) async throws {
        let runner = FakeRunner("square"), m = try await out(runner); try await until { m.matter == .pay(.unpaid) }; let ends = try #require(m.stall.run?.pay?.until), before = await runner.looks.count
        watch.now = ends - 0.5; await m.wake(); for _ in 0..<2000 where await runner.looks.count == before { try await Task.sleep(for: .milliseconds(1)) }
        try await until { m.stall.toSay == nil }; await runner.says(.late); await runner.go(away: isAway); #expect(m.matter == .pay(.unpaid)); watch.now = ends
        guard isAway else { return try await until(5) { m.matter == .pay(.late) } }
        for _ in 0..<5000 where await runner.looks.count == before + 1 { try await Task.sleep(for: .milliseconds(1)) }
        // Nothing has been heard, so somebody has to tell the board.
        watch.now = ends + Run.grace; let told = Flag(); withObservationTracking { _ = m.matter } onChange: { Task { @MainActor in told.isUp = true } }; try await until(5) { told.isUp }; #expect(m.matter == .pay(.unsure)); m.rest()
    }
    @MainActor private final class Flag { var isUp = false }
    /// With the app closed nobody asks. Opened again it does, and a yes is never given twice for it.
    @Test func nobodyAsksInTheBackground() async throws {
        let vault = Vault(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")), runner = FakeRunner("square-asking"), m = try await out(runner, vault: vault); try await until { m.matter == .pay(.asking) }
        m.rest(); try await Task.sleep(for: Self.pace * 2); let before = await runner.looks.count; try await Task.sleep(for: Self.pace * 5); #expect(await runner.looks.count == before)
        await m.wake(); for _ in 0..<500 where await runner.looks.count == before { try await Task.sleep(for: .milliseconds(5)) }; #expect(await runner.looks.count > before); m.rest()
        let again = model(runner, vault: vault); #expect(again.matter == .pay(.asking)); await again.wake(); await runner.says(.unpaid); try await until { again.matter == .pay(.unpaid) }
        #expect(await runner.asks.filter { if case .go(let trip) = $0 { trip.yes != nil } else { false } }.count == 1); again.rest()
    }
    /// The helper is away right when they leave. It's said once, and as soon as there's an answer there's something to pay.
    @Test func aHelperThatWasAwayIsAskedAgain() async throws {
        let runner = FakeRunner("square"), m = model(runner); _ = m.add("dumplings", .food); await m.look(); await m.yes(); try await until { m.stall.deal != nil }; m.haveItReady(); try await until { m.stall.run?.isSet == true }
        await runner.go(away: true); m.setOff(); try await until { m.matter == .snag(.silent) }; m.goOn(after: .silent); #expect(m.matter == nil, "they've read it, and they're on their way")
        await runner.go(away: false); try await until { m.matter == .pay(.unpaid) }
    }
    /// A real restaurant's page never says what came of it, so nobody asks while it's open or after, and nothing here closes it. Back from there they're asked what they did, and until its time is up they can open it again.
    @Test func whatHappensOnTheirPageOnlyTheyKnow() async throws {
        let stall = try #require(Staged.model(["-staged", "theirpage"])).stall, runner = FakeRunner("square-theirs"), visit = visit, watch = watch
        let m = StallModel(stall: stall, clock: { watch.now }) { _ in FakeWorld(runner: runner, visits: { await visit.open($0) }) }; m.moment = Self.pace / 2
        #expect(m.matter == .pay(.unpaid)); m.pay(); m.pay(); try await until { visit.isOpen }; try await Task.sleep(for: Self.pace * 8)
        let looks = await runner.looks.count; #expect(looks == 0, "nobody asks how it went while their page is up"); #expect(visit.isOpen); #expect(visit.opened.map { $0.url.absoluteString } == ["https://cash.app/$luckyfold/checkout/EXAMPLE_-EXAMPLE0123456789abcdef"], "one page for two taps, and the one the shop gave"); visit.close()
        try await until { if case .told = m.matter { true } else { false } }; guard case .told(let page)? = m.matter else { return }; #expect(m.canOpen(page) && !visit.wasPutAway)
        // Once more, and it's the same page. When its time is up there's none to open, and the question stays.
        try await Task.sleep(for: Self.pace); m.turnTo(page); try await until { visit.opened.count == 2 }; visit.close(); #expect(visit.opened[0] == visit.opened[1]); watch.now = try #require(m.stall.run?.pay?.until); #expect(!m.canOpen(page) && m.matter == .told(page))
        m.tells(page, nil); #expect(m.matter == .pay(.theirs)); m.goOn(after: .theirs); #expect(m.matter == nil); #expect(await runner.looks.isEmpty)
    }
    /// Going without it says so at once, and what came of that is asked right after, however long ago Square was asked.
    @Test func whatCameOfItIsAskedRightAfter() async throws {
        let runner = FakeRunner("square-asking"), m = try await out(runner); for _ in 0..<2000 where await runner.looks.count < 2 { try await Task.sleep(for: .milliseconds(1)) }
        m.moment = .seconds(3); #expect(m.matter == .pay(.asking)); m.goWithout()
        try await until(2) { m.stall.run?.ending == .nothing && m.stall.toSay == nil }; #expect(m.matter == nil && m.says == "Called off. Nothing was bought."); let asks = await runner.asks.suffix(2); #expect(asks.first == .stop(m.stall.run!.id) && asks.last == .pay(m.stall.run!.id))
    }
    /// It's on the lock screen once it's paid, and a shop that's paid at the counter has nothing to say there.
    @Test func theNumberIsOnTheLockScreenOnceItsPaid() async throws {
        let runner = FakeRunner("square"), m = try await out(runner); try await until { m.matter == .pay(.unpaid) }; #expect(m.onCard == nil); m.pay(); await runner.says(.paid); try await until { m.matter == .pay(.paid) }; #expect(m.onCard == "Say 4207 at the counter.")
        let counter = try await out(FakeRunner("plain")); try await until { counter.stall.run?.news?.order.state == .placed }; #expect(counter.onCard == nil && counter.matter == nil)
    }
}

/// The plan in their own calendar. What's done about it is worked out in the kit; this is whether the app does it after everything that moves or drops a plan. The calendar is one in memory.
@MainActor struct CalendarTests {
    private static let theirs = ["dentist": Entry(title: "Dentist", place: "", at: Dot(0, 0), from: Staged.opening, to: Staged.opening + 1800, note: "")]
    private func model(_ diary: Jotter, _ world: FakeWorld = FakeWorld()) async -> StallModel {
        let m = StallModel(clock: { Staged.opening }) { _ in world }; m.diary = diary; _ = m.add("dumplings", .food); m.change { $0.afterDark = true; $0.latestHour = 23 }; await m.look(); return m
    }
    private func own(_ diary: Jotter) -> [Entry] { diary.all.filter { Self.theirs[$0.key] == nil }.map(\.value) }
    private func isTheirs(_ diary: Jotter) -> Bool { diary.all["dentist"] == Self.theirs["dentist"] }

    @Test func aYesPutsItInAndDroppingItTakesItOut() async throws {
        let diary = Jotter(Self.theirs), m = await model(diary); #expect(own(diary).isEmpty, "a suggestion isn't a plan")
        await m.yes(); let plan = try #require(m.stall.plan); try await until { m.stall.isNoted }; #expect(own(diary).map(\.from) == [plan.leave] && own(diary).map(\.to) == [plan.home] && !m.mayPutIn)
        m.changeOfPlan(); try await until { own(diary).isEmpty }; await m.back(); try await until { own(diary).map(\.from) == [plan.leave] }
        await m.look(for: .minutes(25, .soon)); #expect(own(diary).map(\.from) == [plan.leave], "and looking for something else leaves it there"); m.show(plan.id)
        m.setOff(); try await until { if case .walking = m.stall.phase { true } else { false } }; m.arrive(); m.say(.sweet); try await Task.sleep(for: .milliseconds(100)); #expect(own(diary).count == 1 && isTheirs(diary), "what they went for stays in there")
    }
    /// Quick taps, and a calendar that takes its time. Whatever it was asked first, it ends up saying what the plan says.
    @Test func itEndsUpRightHoweverQuickTheyAre() async throws {
        let diary = Jotter(Self.theirs), m = await model(diary); await m.yes(); m.changeOfPlan(); await m.back(); m.changeOfPlan(); try await until { m.stall.noted == nil }; try await Task.sleep(for: .milliseconds(100)); #expect(diary.all == Self.theirs)
        await m.back(); try await until { m.stall.isNoted }; #expect(own(diary).count == 1)
    }
    /// Whoever closes Apple's sheet without saving still has the button, and nothing says that it's in there. It's in once they've saved it, and only then.
    @Test func aSheetTheyCloseLeavesTheButton() async throws {
        let saves = Flag(), diary = Jotter(isOpen: false, Self.theirs) { _ in saves.isUp }, m = await model(diary); await m.yes(); #expect(m.mayPutIn)
        for _ in 0..<2 { await m.putIn(); #expect(m.mayPutIn && !m.stall.isNoted && m.stall.allNoted.isEmpty && m.words.costs(m.stall) == nil && diary.all == Self.theirs) }
        saves.isUp = true; await m.putIn(); #expect(!m.mayPutIn && m.stall.isNoted)
    }
    @MainActor private final class Flag { var isUp = false }
    /// What was written is found again after the app was closed.
    @Test func itsKeptWithThePlan() async throws {
        let vault = Vault(url: .temporaryDirectory.appending(path: "calendar \(UUID()).json")), diary = Jotter(Self.theirs), m = StallModel(vault: vault, clock: { Staged.opening }) { _ in FakeWorld() }; m.diary = diary
        _ = m.add("dumplings", .food); await m.look(); await m.yes(); try await until { m.stall.isNoted }
        let again = StallModel(vault: vault, clock: { Staged.opening }) { _ in FakeWorld() }; again.diary = diary; again.changeOfPlan(); try await until { diary.all == Self.theirs }
    }
    /// The plan is in there, so its own time is taken, and nothing else comes up for that hour while it's on. Once it's off that hour is free again, however long their calendar takes to let go of it.
    @Test func thePlanIsntInItsOwnWay() async throws {
        let diary = Jotter(takes: .seconds(1.5)), m = await model(diary, FakeWorld(diary: diary)); await m.look(for: .minutes(25, .soon)); await m.yes(); let plan = try #require(m.stall.plan); try await until { m.stall.isNoted }
        // They have something on before it and ten minutes after it, so that hour is all there is. The calendar takes longer to let go of it than the look does to ask.
        for (name, from, to) in [("before", plan.leave - 7200, plan.leave), ("after", plan.home + 600, plan.home + 90 * 3600)] { diary.all[name] = Entry(title: name, place: "", at: Dot(0, 0), from: from, to: to, note: "") }
        await m.look(for: .minutes(25, .soon)); #expect(m.stall.current == nil && m.stall.plans.map(\.id) == [plan.id], "they're out for the plan then")
        m.drop(plan.id); await m.look(for: .minutes(25, .soon)); #expect(!own(diary).isEmpty, "it's still in there"); #expect(m.stall.current?.leave == plan.leave)
    }
    /// Without access nothing is asked for and nothing is written. Apple's sheet comes filled in, and what they put in is theirs.
    @Test func withoutAccessTheyPutItInThemselves() async throws {
        let shown = Mutex<[Entry]>([]), puts = Mutex(false), diary = Jotter(isOpen: false, Self.theirs) { entry in shown.withLock { $0.append(entry) }; return puts.withLock { $0 } }
        let m = await model(diary); #expect(!m.mayPutIn, "there's nothing to put in yet"); await m.yes(); #expect(m.mayPutIn && diary.all == Self.theirs)
        await m.putIn(); #expect(m.mayPutIn && !m.stall.isNoted, "they thought better of it"); puts.withLock { $0 = true }; await m.putIn(); #expect(!m.mayPutIn && m.stall.isNoted)
        let plan = m.stall.plan!; #expect(shown.withLock { $0 } == Array(repeating: m.words.entry(plan, nil), count: 2) && diary.all == Self.theirs)
        m.changeOfPlan(); #expect(m.closing == "What's in your calendar stays there until you take it out.")
    }
}

/// The next walk, at the end of a day. Which one it is gets worked out in the kit; this is when the app looks, and that nothing comes of it without a tap.
@MainActor struct NextWalkTests {
    private func model(_ world: FakeWorld, _ diary: Jotter = Jotter()) async -> (StallModel, Ears, Jotter) {
        var asked = Stall(now: Staged.opening, secret: .random(in: .min ... .max)); asked.tellsMe = true
        let ears = Ears(), m = StallModel(stall: asked, clock: { Staged.opening }) { _ in world }; m.bell = ears; m.diary = diary; for words in ["dumplings", "good coffee"] { _ = m.add(words, .food) }; m.change { $0.afterDark = true; $0.latestHour = 23 }; await m.look(); return (m, ears, diary)
    }
    private func isTomorrow(_ m: StallModel, _ date: Date) -> Bool { Calendar.current.isDate(date, inSameDayAs: m.now + 86400) }

    @Test func afterANo() async throws {
        let (m, ears, diary) = await model(FakeWorld()); m.no(nil); #expect(m.next == nil); try await until { m.next != nil }; let next = try #require(m.next)
        #expect(isTomorrow(m, next.outing.leave) && m.stall.plan == nil && diary.all.isEmpty && m.stall.phase == .closed(.declined(nil)) && ears[.nudge] == nil)
        // The word about tomorrow is about the same thing. Then one tap, and it's a plan like any other.
        #expect(m.stall.next?.id == next.outing.want.id && ears[.teaser].map { isTomorrow(m, $0) } == true)
        // With this many on the list nobody gets that right by chance every time.
        let many = (0..<6).map { _ in StallModel(clock: { Staged.opening }) { _ in FakeWorld() } }
        for m in many { for words in ["dumplings", "good coffee", "good bread", "tacos", "ice cream"] { _ = m.add(words, .food) }; await m.look(); m.no(nil) }
        for m in many { try await until { m.next != nil }; #expect(m.stall.next != nil && m.stall.next?.id == m.next?.outing.want.id) }
        await m.keepNext(); #expect(m.stall.plan?.id == next.outing.id && m.next == nil && ears[.teaser] == nil && ears[.nudge] == next.outing.leave - 600); try await until { diary.all.count == 1 }
    }
    /// It starts from where they set out, not from the shop, and it's there by the time they're done.
    @Test func afterAWalk() async throws {
        let world = FakeWorld(), (m, _, diary) = await model(world); await m.yes(); m.setOff(); try await until { if case .walking = m.stall.phase { true } else { false } }; m.arrive(); try await Task.sleep(for: .milliseconds(300)); #expect(m.next == nil, "they're asked how it was first")
        m.say(.sweet); m.doneAsking(); let next = try #require(m.next); #expect(m.stall.phase == .closed(.finished) && isTomorrow(m, next.outing.leave)); try await until { diary.all.count == 1 }
        m.seeAllNext(); #expect(m.stall.phase == .offer(next.outing) && m.stall.others == next.others && m.stall.plan == nil)
        let (other, _, _) = await model(FakeWorld()); await other.yes(); other.setOff(); try await until { if case .walking = other.stall.phase { true } else { false } }; other.arrive(); try await Task.sleep(for: .milliseconds(300)); other.say(.sweet); other.doneAsking(); let was = other.stall; other.passNext(); #expect(other.next == nil && other.stall == was)
    }
    /// Somebody who looks on right away is asked about nothing, and neither is the map.
    @Test func itsNotInTheWay() async throws {
        let world = FakeWorld(), (m, _, _) = await model(world), asked = await world.asked.searches.count; m.no(nil); await m.back(); try await Task.sleep(for: .seconds(1.3)); #expect(m.next == nil); #expect(await world.asked.searches.count == asked)
        m.no(nil); await m.look(); try await Task.sleep(for: .seconds(1.3)); #expect(m.next == nil && m.stall.current != nil)
        // A walk that's called off has news of its own, also when the app comes back to it.
        await m.yes(); m.changeOfPlan(); #expect(m.stall.isCalledOff); let off = Vault(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")); off.save(m.stall)
        let back = StallModel(vault: off, clock: { Staged.opening }) { _ in FakeWorld() }; await back.wake(); try await Task.sleep(for: .seconds(1.3)); #expect(m.next == nil && back.next == nil && back.stall.isCalledOff)
        // The app was closed on that board, and comes back to it. iOS doesn't ask anybody anything for this.
        await m.look(); m.no(nil); #expect(!m.stall.isCalledOff); let vault = Vault(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")); vault.save(m.stall)
        for knows in [true, false] {
            var world = FakeWorld(); world.knowsWhere = knows; let again = StallModel(vault: vault, clock: { Staged.opening }) { _ in world }; await again.wake()
            if knows { try await until { again.next != nil } } else { try await Task.sleep(for: .seconds(0.5)); #expect(again.next == nil); #expect(await world.asked.searches.isEmpty) }
        }
        // It rains all week, so there's nothing to say.
        var wet = FakeWorld(); wet.rain = 90; let (stays, _, _) = await model(wet); stays.no(nil); try await Task.sleep(for: .seconds(1.3)); #expect(stays.next == nil)
    }
}

/// A day with a runner. What it's told and when is worked out in the kit; this is whether the app says it, hears it and keeps at it.
@MainActor struct RunnerDayTests {
    /// Somebody who has turned ordering ahead on, unless it says otherwise.
    private func model(_ runner: FakeRunner, vault: Vault? = nil, ahead: Bool? = true) -> StallModel {
        let m = StallModel(vault: vault, clock: { Staged.opening }) { _ in FakeWorld(runner: runner) }; m.moment = .milliseconds(20); if let ahead { m.spend(ahead ? 1500 : 0) }; return m
    }
    private func offered(_ runner: FakeRunner, vault: Vault? = nil) async -> StallModel { let m = model(runner, vault: vault); _ = m.add("dumplings", .food); await m.look(); return m }
    private func kinds(_ runner: FakeRunner) async -> [String] { await runner.asks.map { switch $0 { case .go(let t): t.items.isEmpty ? "look" : "order"; case .news: "news"; case .off: "off"; case .stop: "stop"; default: "?" } } }

    @Test func itGoesWhenTheSignGoesUp() async throws {
        let runner = FakeRunner(), m = await offered(runner); try await until { m.stall.run?.canBeReady == true }
        #expect(await kinds(runner) == ["look", "news"]); #expect(m.stall.current?.tips.map(\.line) == ["Pork and chive dumplings, $9.50.", "Crab soup dumplings, $12.50.", "Today: chili crisp wontons, until they run out."], "what it found is on the sign")
        #expect(m.stall.current?.tips.allSatisfy { $0.source == .theirs } == true); #expect(m.stall.best(for: m.stall.current!, now: m.now).first?.line == "Pork and chive dumplings, $9.50.", "and a dish from their menu leads")
    }
    /// Turning it on is one tap and orders nothing. The order is the next one, and off again it stays off.
    @Test func orderingAheadIsTheirsToTurnOn() async throws {
        let runner = FakeRunner(), m = model(runner, ahead: nil); _ = m.add("dumplings", .food); await m.look(); await m.yes()
        try await until { if case .turnOn? = m.ahead { true } else { false } }; #expect(m.stall.deal == nil); m.haveItReady(); m.spend(1500); try await until { m.stall.deal != nil }
        try await Task.sleep(for: .milliseconds(200)); #expect(await !kinds(runner).contains("order") && m.stall.purse == nil, "that alone asks for nothing")
        m.haveItReady(); try await until { m.stall.run?.news?.order.state == .waiting }; m.spend(0); try await until { m.stall.toSay == nil }
        #expect(await runner.asks.compactMap { ask -> Int? in if case .go(let t) = ask { t.week } else { nil } } == [1500, 0], "and what's waiting to go in hears at once that it's off")
    }
    /// 150 begins with a 1 and goes on with 15. The helper hears of neither, or it would turn down what's waiting.
    @Test func onlyTheAmountTheyStopAtIsSaid() async throws {
        let runner = FakeRunner(), m = await offered(runner); await m.yes(); try await until { m.stall.deal != nil }; m.haveItReady(); try await until { m.stall.run?.news?.order.state == .waiting }
        m.moment = .milliseconds(200); for week in [500, 1500, 15_000] { m.spend(week); #expect(m.stall.rules.week == week); try await Task.sleep(for: .milliseconds(20)) }
        try await until { m.stall.toSay == nil }; #expect(await runner.asks.compactMap { ask -> Int? in if case .go(let t) = ask { t.week } else { nil } } == [1500, 15_000])
    }
    @Test func nothingIsOrderedUntilYouLeave() async throws {
        let runner = FakeRunner(), m = await offered(runner); await m.yes(); try await until { m.stall.run?.canBeReady == true }
        m.haveItReady(); try await until { m.stall.run?.news?.order.state == .waiting }; #expect(await kinds(runner) == ["look", "news", "order"])
        let purses = await runner.asks.map { ask -> UUID? in if case .go(let t) = ask { t.purse } else { nil } }; #expect(purses.last! != nil && purses.dropLast().allSatisfy { $0 == nil }, "only the order has your number on it")
        #expect(await runner.asks.map { ask -> Int? in if case .go(let t) = ask { t.week } else { nil } } == [nil, nil, 1500], "and how much it may spend")
        m.spend(4000); try await until { m.stall.toSay == nil }; #expect(await kinds(runner) == ["look", "news", "order", "order"], "a change of mind is said right after")
        m.setOff(); try await until { m.stall.run?.news?.order.state == .placed }; #expect(await kinds(runner) == ["look", "news", "order", "order", "off"])
        // It's in, so calling off the walk is asked about first, and until there's an answer nothing changes.
        let o = m.stall.current!; m.changeOfPlan(); #expect(m.asksToCancel(o)); m.keepThePlan(); #expect(!m.asksToCancel(o) && m.stall.toSay == nil); guard case .walking = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        m.changeOfPlan(); m.changeOfPlan(isSure: true); #expect(!m.asksToCancel(o)); try await until { m.stall.run?.news?.order.state == .cancelled }; #expect(await kinds(runner).last == "stop")
    }
    /// Two of it from the last look, tapped twice, are one order for two. At the counter that's all there is until they have it, and the walk is asked about after that.
    @Test func twoOfItAreOneOrderAndTheCounterComesFirst() async throws {
        let runner = FakeRunner(), m = await offered(runner); m.spend(6000); await m.yes(); try await until { m.stall.deal != nil && m.stall.rules.week == 6000 }
        guard case .open(let two) = m.lastLook(of: 2) else { Issue.record("\(m.lastLook(of: 2))"); return }; #expect(two.cents == 1900 && two.items == ["dumplings", "dumplings"]); m.haveItReady(two); m.haveItReady(two); try await until { m.stall.run?.isSet == true }
        #expect(await kinds(runner).filter { $0 == "order" }.count == 1); #expect(m.lastLook(of: nil) == .gone); m.setOff(); try await until { m.stall.run?.news?.order.state == .placed }; #expect(m.matter == nil && m.stall.run?.news?.order.cents == 1900)
        m.arrive(); #expect(m.matter == .counter); m.hasIt(true); #expect(m.matter == nil && m.stall.crate.last?.bought?.cents == 1900); guard case .paid = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
    }
    /// Opened in the last minutes of the way there it's the first thing there is as well, unless they say that they aren't there yet.
    @Test func onTheLastStretchTheCounterIsUp() async throws {
        let opened = try #require(Staged.model(["-staged", "nearly"])); #expect(!opened.wantsTheCounter); await opened.wake(); #expect(opened.wantsTheCounter, "whichever page was open"); opened.wantsTheCounter = false; opened.hasIt(true); await opened.wake(); #expect(!opened.wantsTheCounter, "they have it")
        let m = try #require(Staged.model(["-staged", "nearly"])); #expect(m.matter == .counter); m.isNotThere(); #expect(m.matter == nil); m.arrive(); #expect(m.matter == .counter); m.hasIt(false); #expect(m.matter == nil && m.stall.crate.last?.bought == nil)
        let there = try #require(Staged.model(["-staged", "nearly"])); there.hasIt(true); #expect(there.matter == nil && there.stall.crate.last?.bought?.cents == 950); guard case .paid = there.stall.phase else { Issue.record("\(there.stall.phase)"); return }
    }
    /// Back brings back the plan. The shop has been told it's off, so the page says so and offers it again.
    @Test func backBringsThePlanBackAndNotTheOrder() async throws {
        let runner = FakeRunner(), m = await offered(runner); await m.yes(); try await until { m.stall.run?.canBeReady == true }
        m.haveItReady(); try await until { m.stall.run?.news?.order.state == .waiting }
        m.changeOfPlan(); try await until { m.stall.toSay == nil }; #expect(await kinds(runner).last == "stop" && m.says?.hasPrefix("It isn't") == false)
        await m.back(); guard case .going = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        #expect(m.says?.hasPrefix("It isn't ordered any more.") == true); try await until { m.stall.deal != nil }; #expect(await kinds(runner).filter { $0 == "order" }.count == 1, "nothing is ordered by itself")
        m.haveItReady(); try await until { m.stall.run?.news?.order.state == .waiting }; #expect(await kinds(runner).filter { $0 == "order" }.count == 2)
    }
    /// Asking for something else leaves the plan and its order what they are, and nobody tells the shop anything.
    @Test func askingForSomethingElseLeavesTheOrderAlone() async throws {
        let runner = FakeRunner(), m = await offered(runner); await m.yes(); try await until { m.stall.run?.canBeReady == true }
        m.haveItReady(); try await until { m.stall.run?.news?.order.state == .waiting }; let was = try #require(m.stall.run?.id)
        await m.look(for: .minutes(25, .soon)); try await until { m.stall.toSay == nil }
        #expect(await !runner.asks.contains { if case .stop = $0 { true } else { false } }); #expect(m.stall.run(for: was)?.isSet == true && m.stall.plans.map(\.id) == [was])
    }
    /// Another takes the lead, so that's where it's worth looking.
    @Test func theRunnerGoesToTheOneInTheLead() async throws {
        let runner = FakeRunner(), m = model(runner); await m.look(for: .minutes(25, .soon)); try await until { m.stall.run?.news?.state == .back }
        let other = try #require(m.stall.others.first); m.prefer(other); try await until { m.stall.run?.id == other.id && m.stall.run?.news?.state == .back }
        #expect(await runner.asks.contains { if case .go(let trip) = $0 { trip.trip == other.id } else { false } })
    }
    @Test func anOrderIsWorthTryingAgainAndATipIsnt() async throws {
        let runner = FakeRunner(); await runner.go(away: true); let m = await offered(runner)
        try await until { m.isRunnerSilent }; try await Task.sleep(for: .milliseconds(600)); #expect(await kinds(runner) == ["look", "look", "look"], "three tries, then it's left in peace")
        await runner.go(away: false); await m.wake(); try await until { m.stall.run?.canBeReady == true }; #expect(!m.isRunnerSilent)
        await m.yes(); m.haveItReady(); try await until { m.stall.run?.news?.order.state == .waiting }
        await runner.go(away: true); m.setOff(); try await until { m.isRunnerSilent }; #expect(m.says?.hasPrefix("No word from your helper") == true)
        try await Task.sleep(for: .milliseconds(600)); #expect(await kinds(runner).filter { $0 == "off" }.count > 4)
        await runner.go(away: false); try await until { m.stall.run?.news?.order.state == .placed }
    }
    /// The boards for trouble come up over the walk, and never twice for the same thing.
    @Test func whatWentWrongTakesTheBoardOnce() async throws {
        for (kind, snag) in [("unsure", Run.Snag.unsure), ("sorry", .refused), ("dearer", .changed), ("gone", .silent)] {
            let runner = FakeRunner(kind), m = await offered(runner); await m.yes(); try await until { m.stall.deal != nil }; m.haveItReady(); try await until { m.stall.run?.isSet == true }
            #expect(m.matter == nil, "\(kind)"); m.setOff(); try await until { m.matter == .snag(snag) }; #expect(await kinds(runner).filter { $0 == "order" }.count == 1)
            m.changeOfPlan(); #expect(m.matter == ([.unsure, .silent].contains(snag) ? .cancel : nil), "\(kind): with an order that may be on it asks first"); m.keepThePlan()
            guard m.stall.current != nil else { continue }
            #expect(m.matter == .snag(snag)); m.goOn(after: snag); #expect(m.matter == nil)
        }
    }
    @Test func anotherPriceIsAskedAboutAgain() async throws {
        let runner = FakeRunner("dearer"), m = await offered(runner); await m.yes(); try await until { m.stall.deal != nil }; let first = try #require(m.stall.deal); m.haveItReady(first); m.haveItReady(first)
        try await until { m.stall.run?.isSet == true }; #expect(await kinds(runner).filter { $0 == "order" }.count == 1, "two taps are one yes"); m.setOff(); try await until { m.matter == .snag(.changed) }
        m.haveItReady(first); #expect(m.matter == .snag(.changed) && m.stall.toSay == nil, "the old price isn't on offer any more"); let next = try #require(m.stall.deal); #expect(next.cents == 1050); m.haveItReady(next)
        try await until { m.stall.run?.news?.order.state == .placed }; #expect(m.stall.run?.news?.order.cents == 1050 && m.matter == nil); #expect(await kinds(runner).suffix(4) == ["order", "off", "order", "off"])
    }
    /// A helper from before every yes was signed doesn't answer one. It does answer everything else, so nobody waits for an order that won't come.
    @Test func anOlderRunnerKeepsNobodyWaiting() async throws {
        let runner = FakeRunner("old"), m = await offered(runner); await m.yes(); try await until { m.stall.deal != nil }; m.haveItReady(); try await until { m.matter == .snag(.refused) }
        #expect(m.stall.toSay == nil && !m.isRunnerSilent); #expect(await kinds(runner).drop { $0 != "order" } == ["order", "order", "order", "news", "order", "news"], "and it's asked for news before anybody gives up")
        // One that's away altogether is another matter. That may come back.
        let gone = FakeRunner(), other = await offered(gone); await other.yes(); try await until { other.stall.deal != nil }; await gone.go(away: true); other.haveItReady(); try await until { other.isRunnerGone }
        #expect(other.matter == nil && other.stall.toSay != nil); await gone.go(away: false); try await until { other.stall.run?.isSet == true }
    }
    /// The ordinary kind of pen. The one in the chip only works on a phone, and it isn't made anywhere else.
    @Test func aPenComesBackFromWhatWasSaved() throws {
        let pens = Staged.pens, pen = try pens.new(), again = try pens.pen(from: pen.saved), text = Data("yes".utf8); #expect(again.key == pen.key && again.number == pen.number && pen.key.count == 65)
        let key = try P256.Signing.PublicKey(x963Representation: pen.key); #expect(try key.isValidSignature(P256.Signing.ECDSASignature(rawRepresentation: again.sign(text)), for: text)); #expect(try pens.new().number != pen.number)
        #expect(throws: (any Error).self) { try pens.pen(from: Data("another phone's".utf8)) }
    }
    @Test func whatWasLeftUnsaidIsSaidAfterARestart() async throws {
        let vault = Vault(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")), runner = FakeRunner(), m = await offered(runner, vault: vault)
        await m.yes(); try await until { m.stall.run?.canBeReady == true }; m.haveItReady(); try await until { m.stall.run?.news?.order.state == .waiting }
        let gone = FakeRunner(); await gone.go(away: true); let closed = model(gone, vault: vault); closed.setOff(); try await until { if case .walking = closed.stall.phase { true } else { false } }
        let again = model(runner, vault: vault); await again.wake(); try await until { again.stall.run?.news?.order.state == .placed }
    }
}

/// What's done for a plan beforehand, by them on somebody else's page or by the helper. Which is offered when is worked out in the kit; this is whether the app opens it, asks, and keeps at it.
@MainActor struct AheadDayTests {
    private final class Opened { var pages: [Page] = [], matters: [StallModel.Matter?] = []; weak var model: StallModel? }
    private let opened = Opened()
    private func plan(_ kind: String, with company: String? = nil, vault: Vault? = nil) -> StallModel { plan(FakeRunner(kind), with: company, vault: vault) }
    private func plan(_ runner: FakeRunner, with company: String? = nil, vault: Vault? = nil, under weather: Weather? = nil) -> StallModel {
        let now = Staged.opening, spot = Spot(name: "Lucky Fold", latitude: 40.72, longitude: -74, minutes: 14, site: "https://luckyfold.example/")
        var o = Outing(want: Want("dumplings", .food)!, company: company, spot: spot, leave: now + 5400, hour: Sky.Hour(start: now, end: now + 7200, tempF: 61, windMph: 5, rainPct: 5)); o.outlook = .init(asked: now, mayOrder: true)
        var s = Stall(now: now, secret: 7); s.rules.week = 1500; s.add(o.want); s.phase = .going(o); s.sendRunner(); vault?.save(s); return model(runner, vault == nil ? s : nil, vault, under: weather)
    }
    private func model(_ runner: FakeRunner, _ stall: Stall?, _ vault: Vault?, under weather: Weather? = nil) -> StallModel {
        let m = StallModel(stall: stall, vault: vault, clock: { Staged.opening }) { [opened] _ in FakeWorld(weather: weather, runner: runner, opens: { opened.pages.append($0); opened.matters.append(opened.model?.matter) }) }
        opened.model = m; m.moment = .milliseconds(20); return m
    }
    private func page(_ m: StallModel) async throws -> Page {
        await m.wake(); try await until { m.ahead != nil }
        switch m.ahead { case .page(let page)?, .ready(_, let page?)?: return page; default: throw TookTooLong() }
    }
    private func kinds(_ runner: FakeRunner) async -> [String] { await runner.asks.map { switch $0 { case .go(let t): t.yes == nil ? "look" : t.items.isEmpty ? "hold" : "order"; case .news: "news"; case .off: "off"; case .stop: "stop"; default: "?" } } }

    /// A message that was sent has no answer yet, so nobody asks for one until they're back in the app, and then once. One that wasn't sent asked nobody. And what they have moves the plan, with everything that goes by it.
    @Test func aMessageIsAskedAboutOnce() async throws {
        var asked: [String] = [], isSent = false
        let stall = try #require(Staged.model(["-staged", "going", "-want", "dumplings", "-with", "Maya", "-runner", "text"])).stall, m = StallModel(stall: stall, clock: { Staged.opening }) { _ in FakeWorld(asks: { asked.append("\($0.url) \($1)"); return isSent }) }
        guard case .ask(let page, let seat)? = m.ahead else { Issue.record("nobody to ask"); return }; let words = "sms:+15035550142 Hi! Do you have a table for \(seat.party) today \(m.words.at(seat.starts))?"
        m.turnTo(page); #expect(m.matter == .told(page), "written down before it opens"); try await until { m.matter == nil && !asked.isEmpty }; #expect(asked == [words] && m.ahead == .ask(page, seat))
        isSent = true; m.turnTo(page); try await until { m.ahead == .asked(page, seat) }; #expect(m.matter == nil && asked.count == 2)
        await m.wake(); #expect(m.matter == .told(page)); m.waits(for: page); await m.wake(); #expect(m.matter == nil && m.ahead == .asked(page, seat), "and never again by itself"); m.theyAnswered(page); #expect(m.matter == .told(page))
        let later = seat.starts + 1800; m.has(page, at: later); #expect(m.stall.plan?.arrive == later && m.matter == nil && m.arranged.map(\.heading) == ["They have your table"])
        // To call it off it's the same number, with other words. The plan stays until they say so.
        m.changeOfPlan(); #expect(m.matter == .drop(page)); m.callOff(at: page); try await until { asked.count == 3 }; #expect(asked[2] == "sms:+15035550142 Hi! We can't come, so please cancel the table for \(seat.party) today \(m.words.at(later)). Thank you!" && m.matter == .drop(page) && m.stall.plan != nil)
    }
    /// Nothing to call with: what to ask is up all the same, and nothing is opened.
    @Test func withoutAPhoneNothingOpens() async throws {
        let stall = try #require(Staged.model(["-staged", "going", "-want", "dumplings", "-with", "Maya", "-runner", "text"])).stall, m = StallModel(stall: stall, clock: { Staged.opening }) { _ in FakeWorld(asks: { _, _ in Issue.record("opened"); return true }, can: (false, false)) }
        guard case .ask(let page, _)? = m.ahead else { Issue.record("nobody to ask"); return }; #expect(!page.isText); m.turnTo(page); try await Task.sleep(for: .milliseconds(40)); #expect(m.matter == .told(page))
    }
    /// The question is there before the page is, and still there when the app was closed in between.
    @Test func whatTheyDidThereIsAskedUntilTheySay() async throws {
        let vault = Vault(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/stall.json")), runner = FakeRunner("site"), m = plan(runner, vault: vault), page = try await page(m)
        #expect(m.matter == nil && opened.pages.isEmpty); m.turnTo(page); #expect(opened.pages == [page] && opened.matters == [.told(page)], "it's written down before the page opens")
        #expect(m.arranged.isEmpty, "and nobody says it's ordered")
        let again = model(runner, nil, vault); #expect(again.matter == .told(page)); again.turnTo(page); #expect(opened.pages == [page, page] && again.matter == .told(page))
        again.tells(page, true); #expect(again.matter == nil && again.arranged.map(\.text) == ["Ordered from Lucky Fold. They have your receipt and pickup time."])
        #expect(model(runner, nil, vault).arranged == again.arranged); #expect(await kinds(runner).filter { $0 == "order" }.isEmpty, "and their helper has nothing to do with it")
    }
    @Test func otherPlansAreOneTapAway() async throws {
        let m = plan("site"), page = try await page(m); m.turnTo(page); await m.otherPlans(insteadOf: page); guard case .offer = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }; #expect(m.matter == nil)
        // One that hasn't been answered is asked about again once they're back at the plan.
        let other = plan("site"), its = try await self.page(other); other.turnTo(its); await other.otherPlans(); guard case .offer = other.stall.phase else { Issue.record("\(other.stall.phase)"); return }
    }
    /// Looking for a walk right now leaves a plan for later what it is, with everything they arranged for it. When both would be at the same time that's asked about, and `PlansModelTests` has that.
    @Test func goingNowLeavesThatAlone() async throws {
        let m = plan("site"), page = try await page(m), was = try #require(m.stall.plan); m.change { $0.afterDark = true }; m.turnTo(page); m.tells(page, true); let done = m.arranged.map(\.text); #expect(!done.isEmpty)
        await m.look(for: .minutes(25, .now)); #expect(m.matter == nil && m.stall.current?.goesNow == true && m.stall.plans.map(\.id) == [was.id]); m.show(was.id); #expect(m.stall.plan?.id == was.id && m.arranged.map(\.text) == done && m.matter == nil)
        // Calling it off is what asks about that first.
        let other = plan("site"), its = try await self.page(other); other.turnTo(its); other.tells(its, true); other.changeOfPlan(); other.agree(to: .drop(its)); #expect(other.stall.current == nil && other.closing != nil)
        // With nothing arranged there's nothing to ask.
        let free = plan("site"); free.change { $0.afterDark = true }; await free.look(for: .minutes(25, .now)); #expect(free.matter == nil && free.stall.current?.goesNow == true)
    }
    /// What the shop has from the helper and what they booked themselves are two questions, one after the other. No to either keeps the plan.
    @Test func eachThingThatStaysOnIsAskedAbout() async throws {
        let runner = FakeRunner(), m = plan(runner); await m.wake(); try await until { m.stall.deal != nil }; m.haveItReady(); try await until { m.stall.run?.news?.order.state == .waiting }
        let table = try #require(Page(.init(to: .table, url: "https://resy.com/lucky-fold", by: "Resy"), for: m.stall.current!.spot)); m.turnTo(table); m.tells(table, true); m.setOff(); try await until { m.stall.run?.news?.order.state == .placed }
        m.changeOfPlan(); #expect(m.matter == .cancel); m.agree(to: .cancel); #expect(m.matter == .drop(table)); guard case .walking = m.stall.phase else { Issue.record("\(m.stall.phase)"); return }
        m.look(at: table); #expect(opened.pages == [table, table] && m.matter == .drop(table), "having another look at it asks nothing new")
        m.keepThePlan(); #expect(m.matter == nil && m.stall.toSay == nil); m.changeOfPlan(); #expect(m.matter == .cancel, "from the start"); m.agree(to: .cancel); m.agree(to: .drop(table))
        #expect(m.stall.current == nil); try await until { m.stall.run?.news?.order.state == .cancelled }; #expect(m.closing?.contains("What you arranged on their site stays on until you cancel it there.") == true)
    }
    /// A table is held the moment they say so, and goes back without a word when the plan does.
    @Test func aTableIsHeldAtOnceAndGivenBack() async throws {
        let runner = FakeRunner(), m = plan(runner, with: "Maya"); await m.wake(); try await until { m.stall.openings(now: m.now) != nil }; let open = try #require(m.stall.openings(now: m.now)), deal = open.deal(at: open.times[1], for: 2)
        m.hold(open.deal(at: open.times[0] + 60, for: 2)); #expect(m.stall.run?.isAsked == false, "only a time they have")
        m.hold(deal); m.hold(deal); try await until { m.stall.run?.news?.booking?.state == .booked }; try await until { m.stall.toSay == nil }; #expect(await kinds(runner) == ["look", "news", "hold", "look"], "two taps are one yes, nobody has to leave for it, and then it hears when they do")
        #expect(await runner.asks.compactMap { if case .go(let t) = $0 { t.yes?.deal } else { nil } } == [deal]); #expect(m.arranged.last?.text.hasSuffix("Your number is T7.") == true)
        m.changeOfPlan(); #expect(m.stall.current == nil && m.matter == nil, "without a question"); try await until { m.stall.run?.news?.booking?.state == .cancelled }; #expect(await kinds(runner).suffix(1) == ["stop"]); #expect(m.closing == "Lucky Fold knows you're not coming.")
    }
    /// Once it's held they leave in time for it, and so everything goes by that: the reminder, their calendar and the helper. A tap alone moves none of it.
    @Test func aTableMovesAllThatGoesByThePlan() async throws {
        let runner = FakeRunner(), m = plan(runner, with: "Maya"), ears = Ears(), diary = Jotter(); m.bell = ears; m.diary = diary; await m.wake(); try await until { m.stall.openings(now: m.now) != nil && m.stall.isNoted }
        let was = m.stall.plan!, open = m.stall.openings(now: m.now)!, starts = open.times[1], leave = starts - 14 * 60; #expect(diary.all.values.map(\.from) == [was.leave] && was.leave < leave)
        await runner.go(away: true); m.hold(open.deal(at: starts, for: 2)); try await Task.sleep(for: .milliseconds(100)); #expect(m.stall.plan?.leave == was.leave && ears[.nudge] != leave - 600)
        await runner.go(away: false); try await until { ears[.nudge] == leave - 600 }; #expect(m.stall.plan?.leave == leave && m.stall.plan?.home == starts + 34 * 60)
        try await until { diary.all.values.map(\.from) == [starts] }; #expect(diary.all.values.first?.note.contains(m.words.time(leave)) == true)
        func told() async -> Date? { await runner.asks.compactMap { if case .go(let t) = $0 { t.leave } else { nil } }.last }
        var last = await told(); for _ in 0..<100 where last != leave { try await Task.sleep(for: .milliseconds(20)); last = await told() }; #expect(last == leave)
    }
    /// And it's the weather of that hour that counts from then on. What the board said about it when they picked it isn't news.
    @Test func theWeatherOfTheTableIsTheOneThatCounts() async throws {
        let fine = Weather.fine(), starts = Staged.morning + 13.25 * 3600, wet = Sky(hours: fine.hours.map { var h = $0; if (starts - 900..<starts).contains(h.start) { h.rainPct = 90 }; return h }, alerts: [])
        func booked(reads: Bool) async throws -> StallModel {
            let m = plan(FakeRunner(), with: "Maya", under: Weather(wet)); await m.wake(); try await until { m.stall.openings(now: m.now) != nil }; let open = m.stall.openings(now: m.now)!
            #expect(m.with(starts)?.weather == []); await m.lookAtThatDay(); let then = try #require(m.with(starts)); #expect(then.weather == [.limit(.rain, isTheirs: false)] && m.with(open.times[0])?.weather == [.limit(.rain, isTheirs: false)] && m.with(open.times[2])?.weather == [])
            m.hold(open.deal(at: starts, for: 2), reads ? then : nil); try await until { [m.stall.plan, m.stall.storm?.plan].contains { $0?.leave == starts - 14 * 60 } }; return m
        }
        let blind = try await booked(reads: false); try await until { blind.stall.reasonToStay != nil }
        let read = try await booked(reads: true); try await until { read.stall.plan?.hour != nil }; #expect(read.stall.reasonToStay == nil && read.stall.plan?.outlook?.despite == [.limit(.rain, isTheirs: false)])
    }
    /// It's worth more than three tries, and so is giving it back. Until the helper has answered nobody says it's held, or that it isn't any more.
    @Test func aHelperThatsAwayIsAskedForTheTableAgain() async throws {
        let runner = FakeRunner(), m = plan(runner, with: "Maya"); await m.wake(); try await until { m.stall.openings(now: m.now) != nil }; let open = try #require(m.stall.openings(now: m.now)); await runner.go(away: true)
        m.hold(open.deal(at: open.times[0], for: 2)); try await until { m.isRunnerGone }; #expect(m.matter == .snag(.seatSilent)); try await Task.sleep(for: .milliseconds(500)); #expect(await kinds(runner).filter { $0 == "hold" }.count > 4)
        #expect(m.arranged.allSatisfy { !$0.text.contains("Your number") && $0.heading != "They have your table" }); await runner.go(away: false); try await until { m.stall.run?.news?.booking?.state == .booked }; #expect(m.matter == nil)
        await runner.go(away: true); m.changeOfPlan(); try await until { m.isRunnerGone }; #expect(m.closing?.contains("knows you're not coming") == false); await runner.go(away: false); try await until { m.stall.run?.news?.booking?.state == .cancelled }
    }
}

// MARK: - What places say about themselves

/// Shops that say when they're open, by their names: from one hour to another on every day, or never. Nobody says anything about the ones that aren't here. They answer the way the helper does, and count how often they were asked.
final class Shops: Sendable {
    typealias Hours = [String: ClosedRange<Int>]
    static let never = 0...0
    private let now: Mutex<(hours: Hours, takes: Duration, asks: [CardAsk])>
    init(_ hours: Hours, takes: Duration = .zero) { now = Mutex((hours, takes, [])) }
    func say(_ hours: Hours, takes: Duration = .zero) { now.withLock { $0.hours = hours; $0.takes = takes } }
    var asks: [CardAsk] { now.withLock { $0.asks } }
    func answer(_ ask: CardAsk) async -> CardNews? {
        let (hours, takes) = now.withLock { $0.asks.append(ask); return ($0.hours, $0.takes) }; if takes > .zero { try? await Task.sleep(for: takes) }
        return try? RunnerJSON.decoder.decode(CardNews.self, from: JSONEncoder().encode(Self.says(ask, hours)))
    }
    /// All of them are open for as long as anybody can ask about.
    static func neverShut(_ ask: CardAsk) -> CardNews? {
        let always = Said(cards: ask.places.map { _ in .init(read: ask.day.text, hours: .init(by: "site", open: [["\(ask.day.text)T00:00", "\(ask.day.ahead(PlaceCard.Most.days).text)T00:00"]])) })
        return try? RunnerJSON.decoder.decode(CardNews.self, from: JSONEncoder().encode(always))
    }
    struct Said: Encodable { struct Card: Encodable { struct Hours: Encodable { var by: String, open: [[String]] }; var read: String, hours: Hours }; var cards: [Card?] }
    static func says(_ ask: CardAsk, _ hours: Hours) -> Said {
        func at(_ hour: Int, _ day: Int) -> String { "\(ask.day.ahead(day + hour / 24).text)T\(hour % 24 < 10 ? "0" : "")\(hour % 24):00" }
        return Said(cards: ask.places.map { place in hours[place.name].map { span in .init(read: ask.day.text, hours: .init(by: "site", open: span == never ? [] : (0..<8).map { [at(span.lowerBound, $0), at(span.upperBound, $0)] })) } })
    }
}

extension OutsideTests {
    /// The places go by their names, their websites and about where they are. Neither what somebody is after nor where they are is in it, and that's what the receipt says.
    @Test func placesAreAskedAboutThemselves() async throws {
        Tap.clean(); var lines: [(ReceiptLine, Int)] = []; let shops = [("Lucky Fold", 45.5231, -122.6765, "https://luckyfold.example/menu?from=maps#top"), ("The Kettle", 45.5189, -122.6733, "thekettle.example"), ("Slow Pour", 45.5217, -122.6801, nil)] as [(String, Double, Double, String?)]
        let ask = try #require(CardAsk(shops.map { Spot(name: $0.0, latitude: $0.1, longitude: $0.2, minutes: 14, site: $0.3) }, day: PlaceCard.Day(of: .now, Calendar.current.timeZone)))
        Tap.runner = { sent in if case .cards(let ask) = sent.say { Door.seal(Shops.says(ask, ["Lucky Fold": 11...21, "The Kettle": Shops.never]), to: sent.id) } else { nil } }
        let news: CardNews? = await outside { lines.append(($0, Tap.requests.count)) }.ask(.cards(ask)), cards = try #require(news?.cards(for: ask))
        #expect(cards.map { $0?.hours?.open.count } == [8, 0, nil] && cards[2] != nil && news?.isMore == false)
        let line = try #require(lines.first); #expect(lines.count == 1 && line.1 == 0 && line.0.to == "Your helper", "the receipt is written before anything is sent")
        #expect(line.0.sent == "Asked when these are open, what's on their menu and what's on there: Lucky Fold, The Kettle, Slow Pour. It got their names, their websites and about where they are. What you're after isn't in it, and neither is where you are.")
        // That's true to the letter.
        #expect(Tap.asks == [.cards(ask)] && Tap.requests.count == 1); let letter = try #require(Tap.letters.first)
        for part in ["Lucky Fold", "https:\\/\\/luckyfold.example\\/menu", "45.52,-122.68", "The Kettle", "https:\\/\\/thekettle.example\\/", "Slow Pour"] { #expect(letter.contains(part) || letter.contains(part.replacing("\\/", with: "/")), "\(part): \(letter)") }
        for part in ["from=maps", "#top", "45.523", "122.676", "45.518", "dumplings", "minutes"] { #expect(!letter.contains(part), "\(part) got out") }
    }
}

extension OutsideTests {
    /// Who takes orders is asked about a rough area, and that's what the receipt says, before it goes. Not what somebody is after, and not where they stand.
    @Test func whoTakesOrdersIsAskedAboutAnArea() async throws {
        Tap.clean(); var lines: [(ReceiptLine, Int)] = []; let ask = SellerAsk(day: PlaceCard.Day(of: .now, Calendar.current.timeZone), area: Dot(45.5231, -122.6765).area)
        struct Said: Encodable { struct Row: Encodable { var square = "mAdeUp_-test0001", names = ["Lucky Fold"], address = "12 Elm St", sells = ["dumplings"] }; var sellers = [Row()] }
        Tap.runner = { sent in if case .sellers = sent.say { Door.seal(Said(), to: sent.id) } else { nil } }
        let news: SellerNews? = await outside { lines.append(($0, Tap.requests.count)) }.ask(.sellers(ask)); #expect(news != nil)
        let line = try #require(lines.first); #expect(lines.count == 1 && line.1 == 0 && line.0.to == "Square, through your helper")
        #expect(line.0.sent == "Asked which restaurants around 45.52,-122.68 take orders through Square. That's about where you are, to a kilometer. What you're after isn't in it.")
        #expect(Tap.asks == [.sellers(ask)] && Tap.requests.count == 1); let letter = try #require(Tap.letters.first); #expect(letter.contains("45.52,-122.68")); for part in ["45.523", "122.676", "dumplings"] { #expect(!letter.contains(part), "\(part) got out") }
    }
}

/// Whether the app asks them, when, and for how long anybody waits for it. What it makes of the answer is worked out in the kit.
@MainActor struct DoorsTests {
    /// A clock that only moves when it's told to.
    private final class Hands: Sendable { private let time = Mutex(Date.distantPast); var now: Date { get { time.withLock { $0 } } set { time.withLock { $0 = newValue } } } }
    private let hands = Hands(), ears = Ears()
    private func at(_ hour: Double) -> Date { Calendar.current.startOfDay(for: .now) + hour * 3600 }
    private func model(_ world: any World, _ stall: Stall? = nil, at hour: Double = 12) -> StallModel {
        let hands = hands, m = StallModel(stall: stall, clock: { hands.now }) { _ in world }; hands.now = at(hour); m.bell = ears; guard stall == nil else { return m }
        _ = m.add("dumplings", .food); m.change { $0.afterDark = true; $0.latestHour = 23 }; return m   // where the made-up places are, the sun may be down while it's noon here
    }
    private func dumplings(_ m: StallModel) -> Ask.What { .want(m.stall.wants[0]) }
    /// Dumplings at half past three, said yes to a while ago, with a forecast from a moment ago or from `asked`.
    private func plan(_ shops: Shops?, _ weather: Weather = Weather(Weather.fine()), at hour: Double = 9, asked: Double? = nil) -> (StallModel, Outing) {
        var s = Stall(now: at(9), secret: 1); let want = Want("dumplings", .food)!; s.add(want); s.rules.afterDark = true; s.welcome(); s.answerJoys(now: at(9)); s.look(now: at(9), calendar: .current)
        var o = Outing(want: want, spot: Spot(name: "Lucky Fold", latitude: 40.72, longitude: -74, minutes: 14), leave: at(15.5), hour: Weather.fine().hours[15]); o.outlook = .init(asked: at(asked ?? hour), mayOrder: true)
        s.putUp(o, now: at(9)); s.yes(now: at(9), calendar: .current); return (model(FakeWorld(weather: weather, shops: shops), s, at: hour), o)
    }
    private func isWalking(_ m: StallModel) -> Bool { if case .walking = m.stall.phase { true } else { false } }

    /// They're asked while "When?" is up, and once somebody has said when it's known.
    @Test func theyreAskedWhileSomebodySaysWhen() async throws {
        var world = Village(); let shops = Shops(["Lucky Fold": 9...22], takes: .seconds(1)); world.shops = shops; let m = model(world); m.lookEarly(for: dumplings(m)); try await until { shops.asks.count == 1 }; try await Task.sleep(for: .seconds(1.2)); #expect(m.stall.phase == .empty)
        let start = ContinuousClock.now; await m.look(for: dumplings(m).at(.now)); #expect(m.stall.current?.card?.hours?.open.count == 8 && shops.asks.count == 1 && ContinuousClock.now - start < .seconds(2.5))
        #expect(shops.asks[0].places.map(\.name) == ["Lucky Fold"] && shops.asks[0].day == PlaceCard.Day(of: .now, Calendar.current.timeZone))
        // One that's shut every day isn't suggested, and neither is it after another look.
        shops.say(["Lucky Fold": Shops.never]); let n = model(world); await n.look(for: dumplings(n).at(.now)); #expect(n.stall.current == nil, "\(n.stall.phase)")
    }
    /// While no door is known to be open the look takes the twelve seconds it has. After that, and without an answer, there's only what has no door: nobody is sent to one that may be shut.
    @Test func nobodyWaitsLongForThem() async throws {
        var world = Village(); world.shops = Shops(["Lucky Fold": Shops.never], takes: .seconds(30)); let m = model(world), start = ContinuousClock.now; await m.look(for: dumplings(m).at(.now)); let took = ContinuousClock.now - start
        #expect(m.stall.current == nil && m.stall.phase != .looking && took > .seconds(11) && took < .seconds(16), "\(took), \(m.stall.phase)")
        let without = model(Village()), then = ContinuousClock.now; await without.look(for: dumplings(without).at(.now)); #expect(without.stall.current?.spot.name == "Lucky Fold" && ContinuousClock.now - then < .seconds(2.5))
    }
    /// Whoever opens the app again and still has a suggestion up has the hours it came with, and nobody has asked since. The tap on "Let's go" asks once more, and looks again instead of sending anybody to a door that's shut by now.
    @Test func aSuggestionFromBeforeIsHeldAgainstTheDoor() async throws {
        let shops = Shops(["Lucky Fold": 9...22]), file = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).json"); defer { try? FileManager.default.removeItem(at: file) }; var world = Village(); world.shops = shops
        let m = model(world); await m.look(for: dumplings(m).at(.now)); #expect(m.stall.current?.goesNow == true); Vault(url: file).save(m.stall); shops.say(["Lucky Fold": Shops.never])
        let again = model(world, try #require(Vault(url: file).load())); #expect(again.stall.current?.goesNow == true)
        again.letsGo(); try await until { again.stall.phase != .looking && again.stall.current?.goesNow != true }; #expect(!isWalking(again) && shops.asks.count == 2, "\(again.stall.phase), asked \(shops.asks.count) times")
    }
    /// A plan nobody has heard about yet is asked about once it's up, and then after an hour. While they're shut nothing rings, and when they aren't after all it's the plan again.
    @Test func aPlanIsHeldAgainstTheDoor() async throws {
        let shops = Shops(["Lucky Fold": 11...15]), (m, o) = plan(shops); await m.wake(); #expect(m.stall.phase == .closed(.shut) && m.stall.plan?.id == o.id && !m.stall.mayGoAnyway && m.stall.later.map { $0.arrive <= at(14.7) } == true && ears[.nudge] == nil && shops.asks.count == 1)
        shops.say(["Lucky Fold": 11...22]); await m.wake(); #expect(m.stall.phase == .closed(.shut) && shops.asks.count == 1, "nobody changes their hours in a minute")
        hands.now = at(10.1); await m.wake(); #expect(m.stall.plan?.id == o.id && !m.stall.hasTurned && ears[.nudge] == o.leave - 600 && shops.asks.count == 2 && m.stall.plan?.card != nil)
        // The forecast is silent, and they hear it all the same.
        let (blind, _) = plan(Shops(["Lucky Fold": 11...15]), Weather(nil), asked: 7); await blind.wake(); #expect(blind.stall.phase == .closed(.shut) && blind.stall.later == nil)
        // Hearing from the place for the first time is no reason to ask about the weather. That's only wanted for what they could do instead.
        let sky = FakeWorld(weather: Weather(Weather.fine(rain: 90)), shops: Shops(["Lucky Fold": 11...22])), dry = model(sky, plan(nil).0.stall, at: 9); await dry.wake(); #expect(dry.stall.plan?.card != nil && !dry.stall.hasTurned); #expect(await sky.asked.forecasts == 0)
        // Bad news about the weather doesn't wait for a slow page.
        let (wet, _) = plan(Shops(["Lucky Fold": 11...15], takes: .seconds(3)), Weather(Weather.fine(rain: 90)), asked: 7), start = ContinuousClock.now; async let woken: () = wet.wake(); try await until { wet.stall.hasTurned }
        #expect(wet.stall.reasonToStay != nil && ContinuousClock.now - start < .seconds(2.8)); await woken; #expect(wet.stall.phase == .closed(.shut))
        // Without a helper it's as it always was.
        let (alone, _) = plan(nil); await alone.wake(); #expect(alone.stall.plan != nil && !alone.stall.hasTurned)
    }
    /// The walk for tomorrow goes by what they said a moment ago, and nobody's asked for it again.
    @Test func theNextWalkKnowsTheirHours() async throws {
        let shops = Shops(["Lucky Fold": 9...13]), m = model(FakeWorld(shops: shops), at: 11); await m.look(for: dumplings(m).at(.now)); #expect(m.stall.current?.goesNow == true); m.no(nil); try await until { m.next != nil }
        let next = try #require(m.next?.outing), day = Calendar.current.startOfDay(for: next.arrive); #expect(next.card != nil && next.arrive >= day + 9 * 3600 && next.arrive <= day + 13 * 3600 - Outing.stay && shops.asks.count == 1, "\(next.arrive)")
    }
    /// The last moment to hear it is the tap on "Leave now". Nobody stands there for more than two seconds.
    @Test func leavingAsksWhetherAnybodysThere() async throws {
        let (m, _) = plan(Shops(["Lucky Fold": 11...15], takes: .seconds(0.6)), at: 15.4); m.setOff(); #expect(!isWalking(m)); try await until { m.isAtTheDoor }; #expect(m.says == "Checking if they're open."); try await until { m.stall.hasTurned }
        #expect(m.stall.phase == .closed(.shut) && m.stall.wasLeaving && !m.isAtTheDoor)
        let (late, _) = plan(Shops(["Lucky Fold": 11...15], takes: .seconds(30)), at: 15.4), start = ContinuousClock.now; late.setOff(); try await until { isWalking(late) }; #expect((1.9...3).contains((ContinuousClock.now - start) / .seconds(1)))
        // What's known by then keeps nobody waiting, and neither does having nobody to ask.
        let shops = Shops(["Lucky Fold": 11...22]), (known, _) = plan(shops, at: 15.4); await known.wake(); known.setOff(); #expect(isWalking(known) && shops.asks.count == 1)
        let (alone, _) = plan(nil, at: 15.4); alone.setOff(); #expect(isWalking(alone))
    }

    /// Instagram gets the picture and this app's number, and nothing else. iOS only says whether Instagram is there to an app that names it beforehand.
    @MainActor @Test func aStoryIsOnlyThePicture() throws {
        let picture = Data([1, 2, 3]), whole = Stories.parts(picture, isWhole: true, on: Purpose.food.paint), other = Stories.parts(picture, isWhole: false, on: Purpose.food.paint)
        #expect(Array(whole.keys) == ["com.instagram.sharedSticker.backgroundImage"] && whole.values.first as? Data == picture)
        #expect(Set(other.keys.map { $0.replacing("com.instagram.sharedSticker.", with: "") }) == ["stickerImage", "backgroundTopColor", "backgroundBottomColor"] && other["com.instagram.sharedSticker.backgroundTopColor"] as? String == "#F5BE2A")
        #expect(try #require(Bundle.main.object(forInfoDictionaryKey: "LSApplicationQueriesSchemes") as? [String]).contains("instagram-stories"))
    }
}
