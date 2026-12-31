import Foundation
import Testing
@testable import SweetWalkCore

/// Promises about the source itself, so breaking one fails the build and not just a review.
struct PromiseTests {
    static let files: [(path: String, text: String)] = {
        let ios = repo.appending(path: "ios")
        return ["SweetWalk", "SweetWalkWidgets", "SweetWalkKnock", "Shared", "SweetWalkKit/Sources"].flatMap { folder in
            FileManager.default.enumerator(at: ios.appending(path: folder), includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
                .map { (folder + "/" + $0.lastPathComponent, try! String(contentsOf: $0, encoding: .utf8)) }
        }
    }()
    /// The words people see: string literals, with code inside `\( )` left out.
    static func strings(_ text: String) -> [String] {
        text.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.flatMap { line in
            line.replacing(/\\\([^()]*(\([^()]*\)[^()]*)*\)/, with: "").matches(of: /"((?:[^"\\]|\\.)*)"/).map { String($0.1) }
        }
    }

    static let pagesToSignIn = ["\"https://accounts.google.com/o/oauth2/v2/auth\"", "\"https://www.facebook.com/v27.0/dialog/oauth\"", "\"https://oauth2.googleapis.com/token\"", "\"https://graph.facebook.com/v27.0/oauth/access_token\"", "\"\\(back)://authorize\""]
    @Test func onlyOneFileTalksToTheWorld() {
        #expect(Self.files.count > 20)
        let doors = ["URLSession", "MKLocalSearch", "MKDirections", "MKMapItem", "CLGeocoder", "MKReverseGeocoding", "MKGeocoding", "ShareLink", "UIActivityViewController", "NWConnection", "import Network", "WebKit", "SafariServices", "MessageUI", "MFMessage", "CallKit", "UIApplication.shared.open", "universalLinksOnly", "AsyncImage", "CKContainer", "NSUbiquitous", "://"]
        for (path, text) in Self.files where !path.hasSuffix("Outside.swift") {
            // The SVG format is named by a web address. Nothing is ever fetched from it.
            var text = text.replacing("http://www.w3.org/2000/svg", with: "")
            // The one file that writes the addresses of Google's and Facebook's pages about signing in has these and no others. It opens none of them: that's WebSignIn.swift, and what goes out for it goes through Outside.swift.
            if path.hasSuffix("/SignInPage.swift") { for its in Self.pagesToSignIn { #expect(text.contains(its), "the scan is looking in the right place"); text = text.replacing(its, with: "") } }
            for door in doors { #expect(!text.contains(door), "\(path) uses \(door)") }
        }
        #expect(Self.files.contains { $0.path.hasSuffix("Outside.swift") && $0.text.contains("URLSession") }, "the scan is looking in the right place")
    }
    /// Apple wants its places and its ways shown on its own map and on nothing else. So one view shows maps, it's Apple's, and nobody else works out where one would look.
    @Test func everyMapIsApples() throws {
        func paths(_ fits: (String) -> Bool) -> [String] { Self.files.filter { fits($0.text) }.map(\.path).sorted() }
        #expect(paths { $0.contains("import MapKit") } == ["SweetWalk/Outside.swift", "SweetWalk/Patch.swift"]); #expect(paths { $0.contains("MKMapView") || $0.contains("MapKit.Map(") } == ["SweetWalk/Patch.swift"])
        // The squares from OpenFreeMap say what's worth a look round the corner. Whoever reads one gets that and nothing to draw.
        #expect(paths { $0.contains("Ground(data") } == ["SweetWalk/Outside.swift"]); #expect(Set(Mirror(reflecting: Ground()).children.compactMap(\.label)) == ["things", "named"])
    }
    /// The map would rather answer with something than with nothing, so every answer is checked before it can be on a sign.
    @Test func everyAnswerFromTheMapIsChecked() throws {
        let outside = try #require(Self.files.first { $0.path.hasSuffix("Outside.swift") }).text, answers = outside.split(separator: "\n").filter { $0.contains(".mapItems") }
        #expect(answers.count == 2 && answers.filter { $0.contains("return Self.fitting(lookup, ") }.count == 1)
        // The other one is about where somebody says they are. Nothing there was looked for, so there's nothing it could fail to fit, and all that comes of it is a spot on the map with a name.
        let typed = try #require(outside.components(separatedBy: "func place(called").last?.components(separatedBy: "\n    }\n").first); #expect(outside.components(separatedBy: "func place(called").count == 2 && typed.contains(".mapItems") && typed.contains("return found.lazy.compactMap") && typed.contains("return Whereabouts("))
    }
    /// Streaks and goals are fine. Making someone feel bad about them isn't.
    @Test func exerciseNeverComesUp() {
        let banned = /\b(ejercicio|culpa|perez|workout|exercis|fitness|burn|guilt|lazy|sweat|cardio|weight loss|active minutes|daily target|you missed|miss you|haven't been out|te echamos de menos|you lost|don't break|don't lose|you're behind|great job|keep it up)/.ignoresCase()
        for (path, text) in Self.files { for s in Self.strings(text) { #expect(s.firstMatch(of: banned) == nil, "\(path): \(s)") } }
        // Steps and calories may be named where somebody turns them on, sees them and adds them to a picture, and where finished walks go into Apple Health. A suggestion, a goal, a streak and a reminder never bring them up.
        let numbers = /\b(calorie|caloría|step(s)?\b|paso(s)?\b)/.ignoresCase(), may: Set = ["SweetWalkKit/Sources/Walked.swift", "SweetWalkKit/Sources/Health.swift", "SweetWalkKit/Sources/Spanish.swift", "SweetWalk/WalkedPages.swift"]
        let said = Self.files.filter { Self.strings($0.text).contains { $0.firstMatch(of: numbers) != nil } }.map(\.path); #expect(Set(said) == may, "\(said)")
        for file in ["project.yml", "SweetWalk/en.lproj/InfoPlist.strings", "SweetWalk/es.lproj/InfoPlist.strings"] {
            let asks = try! String(contentsOf: repo.appending(path: "ios/\(file)"), encoding: .utf8).split(separator: "\n").filter { $0.contains("UsageDescription") }
            #expect(asks.allSatisfy { $0.firstMatch(of: banned) == nil }); #expect(asks.filter { $0.firstMatch(of: numbers) != nil }.allSatisfy { $0.contains("NSHealthShareUsageDescription") || $0.contains("NSHealthUpdateUsageDescription") }); #expect(asks.filter { $0.contains("NSHealth") }.count == 2)
        }
    }
    /// What a phone has measured belongs to whoever carries it. One file knows Apple Health, and it only puts samples with a walk that are in there already. How much they are is looked at in one place, for whoever has turned that on. Nothing about it is saved, printed, written on the receipt or sent.
    @Test func healthStaysInHealth() throws {
        let one = Self.files.filter { $0.text.contains("import HealthKit") || $0.text.contains(/\bHK(?!DF)[A-Z]\w+/) }; #expect(one.map(\.path) == ["SweetWalk/AppleHealth.swift"]); let code = try #require(one.first).text.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
        #expect(code.contains("builder.addSamples(samples)"), "the scan is looking in the right place")
        for never in ["HKQuantitySample(", "HKCumulativeQuantitySample(", "HKQuantity(", "sumQuantity", "HKStatistics", "HKWorkoutSession", "HKObserverQuery", "enableBackgroundDelivery", ".save(", ".delete(", "HKCategory", "HKCharacteristic", "print(", "NSLog", "Logger", "ReceiptLine", "Outside", "UserDefaults"] { #expect(!code.contains(never), "\(never)") }
        #expect(code.components(separatedBy: ".quantity.").count == 2 && code.components(separatedBy: "doubleValue(for:").count == 2, "one place looks at how much it was")
        // It can't be saved or sent by mistake, because it can't be turned into anything that is.
        #expect(!((Walked() as Any) is any Encodable) && !((Measured(.steps, by: "", from: .now, to: .now) as Any) is any Encodable))
        let sees = Set(Self.files.filter { $0.text.contains(/\bWalked\b|walkedThisWeek|walked\(on:/) && !$0.path.hasSuffix("Spanish.swift") }.map { String($0.path.split(separator: "/").last!) }); #expect(sees == ["Walked.swift", "Health.swift", "StallModel.swift", "SignScreen.swift", "YouPages.swift", "WalkedPages.swift", "ShareScreen.swift", "Poster.swift"], "\(sees)")
        // What somebody has said about it stays on the phone too: nothing that goes out is made in a file that knows of it.
        let knows = Set(Self.files.filter { $0.text.contains(/putsInHealth|intoHealth|isInHealth|toHealth\(|hasWalksInHealth|showing: Set<Figure>|\b(stall|s)\.shows\b/) }.map { String($0.path.split(separator: "/").last!) }); #expect(knows == ["Health.swift", "Stall.swift", "StallModel.swift", "Walked.swift", "WalkedPages.swift", "Welcome.swift"], "\(knows)")
    }
    /// Swift 6.4.2 gives both the first one's closure when one line declares two properties, `static let a = x.first { … }, b = x.first { … }`,
    /// and says nothing. Live music turned into climbing walls that way. Inside a function it's fine.
    @Test func noTwoPropertiesShareALineOfClosures() {
        #expect(Self.sharedLines("enum A {\n    static let a = [1].first { $0 == 1 }, b = [2].first { $0 == 2 }\n}").count == 1, "the scan sees one")
        #expect(Self.sharedLines("enum A {\n    func f() {\n        let a = [1].first { $0 == 1 }, b = [2].first { $0 == 2 }\n    }\n    static let c = [1].first { $0 == 1 }, d = 2\n}").isEmpty, "and only where it matters")
        for (path, text) in Self.files { #expect(Self.sharedLines(text) == [], "\(path) needs a line for each") }
    }
    /// Lines right inside a type, or outside of everything, that give a closure to more than one name.
    private static func sharedLines(_ text: String) -> [String] {
        var inside: [Bool] = [], found: [String] = []
        for line in text.split(separator: "\n").map(String.init) {
            let isProperty = inside.last ?? true, opens = line.firstMatch(of: /^\s*(?:@?\w+(?:\(\w+\))? )*(?:let|var) .*=.*\{[^{}]*\}.*, *\w+(?: *:[^=]*)? = .*\{/)
            if isProperty, opens != nil { found.append(line) }
            let isType = line.firstMatch(of: /\b(struct|class|enum|actor|extension|protocol) \w/) != nil
            for c in line { if c == "{" { inside.append(isType && (inside.last ?? true)) } else if c == "}", !inside.isEmpty { inside.removeLast() } }
        }
        return found
    }
    /// Where the helper runs helps nobody who's going out, so the app doesn't talk about computers. Who hears what is on the privacy page, and what went out about them stands under "My data": there the one that sent them the code is called by its name.
    @Test func nobodyIsToldWhichComputerTheHelperRunsOn() {
        let said = Self.files.filter { $0.path.hasPrefix("SweetWalk/") }.flatMap { Self.strings($0.text) }
        #expect(said.contains { $0.contains("Swytchcode checks everything") }, "the scan is looking in the right place")
        let whoGotTheirAddress = ["Our server and Cloudflare got your email address, for the code. Nobody else was told who you are.", "Cloudflare, through your helper"]
        #expect(said.filter { $0.contains(/computer|Cloudflare|asleep/.ignoresCase()) && !whoGotTheirAddress.contains($0) } == [])
    }
    /// iOS asks for location and calendar in our words, and they're written down three times. For the network at home only a copy for trying things out asks, because no other one can have its helper there.
    @Test func whatIOSAsksForUsIsTheSameEverywhere() throws {
        func table(_ file: String, _ line: Regex<(Substring, Substring, Substring)>) throws -> [String: String] {
            Dictionary(try String(contentsOf: repo.appending(path: file), encoding: .utf8).split(separator: "\n").compactMap { try? line.wholeMatch(in: $0).map { (String($0.1), String($0.2)) } }) { a, _ in a }
        }
        let strings = #/"(NS\w+UsageDescription)" = "(.+)";/#, asked = try table("ios/project.yml", #/ +(NS\w+UsageDescription): (.+)/#)
        #expect(Set(asked.keys) == ["NSLocationWhenInUseUsageDescription", "NSCalendarsFullAccessUsageDescription", "NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription"], "and nothing else is asked for")
        let project = try String(contentsOf: repo.appending(path: "ios/project.yml"), encoding: .utf8)
        #expect(project.contains("        Debug:\n          GENERATE_INFOPLIST_FILE: YES\n          INFOPLIST_KEY_NSLocalNetworkUsageDescription: To reach your helper, ")); #expect(project.components(separatedBy: "NSLocalNetworkUsageDescription").count == 2)
        #expect(try table("ios/SweetWalk/en.lproj/InfoPlist.strings", strings) == asked)
        let spanish = try table("ios/SweetWalk/es.lproj/InfoPlist.strings", strings); #expect(Set(spanish.keys) == Set(asked.keys)); for (key, words) in spanish { #expect(words != asked[key], "\(key)") }
    }
    /// Setup says why it would like to see their calendar, and a moment later iOS asks. Both give the same reason, in both languages.
    @Test(arguments: [(Tongue.english, "en", "the gap for a walk", "only sees when you're busy, never what with"), (.spanish, "es", "el hueco para un paseo", "olo ve cuándo tienes algo, nunca qué")]) func iOSAsksForTheCalendarWithTheReasonSetupGave(_ tongue: Tongue, _ folder: String, _ gap: String, _ sees: String) throws {
        let why = try #require(Tongue.$pretend.withValue(tongue) { Words(calendar: cal, locale: tongue.locale).why(Lets()) })
        let asks = try #require(try String(contentsOf: repo.appending(path: "ios/SweetWalk/\(folder).lproj/InfoPlist.strings"), encoding: .utf8).split(separator: "\n").first { $0.contains("NSCalendarsFullAccessUsageDescription") })
        for part in [gap, sees] { #expect(why.contains(part) && asks.contains(part), "\(part)") }
    }
    /// iOS may wake it for a moment while it's closed, to look at the day ahead, by itself or because our server asks for that on behalf of the coach, and for nothing else: not to know where somebody is, and not to keep running. While a place is being phoned for somebody it goes on until that's over, a few minutes at most, and only a tap on "Call them" starts that. A friend's knock doesn't wake it: another program opens that, and all it can do is say so. What iOS calls that is written down in two places. And there's never a number on the icon.
    @Test func whatItDoesWhileItsClosed() throws {
        func text(_ file: String) throws -> String { try String(contentsOf: repo.appending(path: file), encoding: .utf8) }
        #expect(try text("ios/project.yml").contains("        UIBackgroundModes: [fetch, remote-notification]\n")); #expect(try text("ios/project.yml").contains("        BGTaskSchedulerPermittedIdentifiers: [app.sweetwalk.ios.look, app.sweetwalk.ios.call.*]\n"))
        let made = try text("ios/SweetWalk/Info.plist"); #expect(made.contains("<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>fetch</string>\n\t\t<string>remote-notification</string>\n\t</array>") && made.contains("<key>BGTaskSchedulerPermittedIdentifiers</key>\n\t<array>\n\t\t<string>app.sweetwalk.ios.look</string>\n\t\t<string>app.sweetwalk.ios.call.*</string>\n\t</array>"))
        #expect(try text("ios/SweetWalk/Services/OnPhone.swift").contains(#"static let look = "app.sweetwalk.ios.look""#)); #expect(try text("ios/SweetWalk/SweetWalkApp.swift").contains(".backgroundTask(.appRefresh(OnPhone.look))"))
        #expect(Self.files.filter { $0.text.contains("CallWatch()") }.map(\.path).allSatisfy { $0.hasSuffix("/CallModel.swift") }); #expect(try text("ios/SweetWalk/Services/CallWatch.swift").contains(#"static let name = "app.sweetwalk.ios.call""#))
        let others = ["requestAlwaysAuthorization", "allowsBackgroundLocationUpdates", "startMonitoring", "BGProcessingTask", "BGContinuedProcessingTask", "PushRegistry", "setBadgeCount", ".badge"]
        for (path, text) in Self.files { for way in others where !(way == "BGContinuedProcessingTask" && path.hasSuffix("/CallWatch.swift")) { #expect(!text.contains(way), "\(path) uses \(way)") } }
        #expect(Self.files.filter { $0.text.contains("registerForRemoteNotifications") }.map(\.path) == ["SweetWalk/OnPhone.swift"], "what Apple calls this phone is asked for in one place")
        // What wakes it is heard in that one place too, and whatever comes with words isn't that.
        for way in ["didReceiveRemoteNotification", "content-available"] { #expect(Self.files.filter { $0.text.contains(way) }.map(\.path) == ["SweetWalk/OnPhone.swift"], "\(way)") }
    }
    /// iOS's question and the app's own say the same about where a location goes, in both languages, and the code keeps to it.
    @Test func whereYouAreGoesOnlyWhereItSays() throws {
        let english = "Only Apple Maps gets your exact location. The forecast and the rest get a rough area.", spanish = "Solo Apple Maps recibe tu ubicación exacta. El pronóstico y los demás reciben una zona aproximada."
        func text(_ file: String) throws -> String { try String(contentsOf: repo.appending(path: file), encoding: .utf8) }
        for file in ["ios/project.yml", "ios/SweetWalk/en.lproj/InfoPlist.strings", "ios/SweetWalk/Screens/Notices.swift"] { #expect(try text(file).contains(english), "\(file)") }
        for file in ["ios/SweetWalk/es.lproj/InfoPlist.strings", "ios/SweetWalkKit/Sources/SweetWalkCore/Spanish.swift"] { #expect(try text(file).contains(spanish), "\(file)") }
        // The exact spot is only ever made into a place for Apple's map, or rounded to an area for everybody else.
        let uses = try text("ios/SweetWalk/Services/Outside.swift").split(separator: "\n").filter { $0.contains("here.latitude") || $0.contains("here.longitude") }
        #expect(uses.count >= 3, "the scan is looking in the right place")
        for line in uses { #expect(line.contains("CLLocation(latitude: here.latitude, longitude: here.longitude)") || line.contains("short(here.latitude)"), "\(line)") }
    }
    @Test(arguments: ["Staged.swift", "StagedAccount.swift", "MadeUpSafe.swift", "StandIn.swift", "StandInPage.swift"]) func pretendPlacesAndPeopleStayOutOfReleases(_ name: String) {
        let text = Self.files.first { $0.path.hasSuffix(name) }!.text
        #expect(text.hasPrefix("#if DEBUG\n") && text.hasSuffix("#endif\n") && text.components(separatedBy: "#endif").count == 2)
    }
}
