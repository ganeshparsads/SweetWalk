import Foundation

/// Somebody using the app.
@MainActor protocol Hands {
    /// Starts the app on a scene from Staged.swift.
    func open(_ scene: String, _ extra: String...) async throws
    /// What the app calls the thing it's running on.
    var device: String { get }
    /// How many taps it took since the app was opened. Typing isn't one.
    var taps: Int { get }
    /// What there is to press on the board in front, but for what's at the top of every board.
    func buttons() async throws -> [String]
    /// Presses the button with this name, further down the page if need be.
    func tap(_ name: String) async throws
    /// Presses the first button whose name begins like this, and says what it's called.
    @discardableResult func tap(beginning: String) async throws -> String
    /// Slides the board on to the next, or back to the one before, with a finger where there is one.
    /// It takes hold on the board, or as far out at the side as it can. On an iPad that's the next card itself, or the one before.
    func swipe(on: Bool, atTheSide: Bool) async throws
    /// Presses the button with this name twice, as fast as a nervous thumb does.
    func tapTwice(_ name: String) async throws
    /// Types into the first field.
    func write(_ words: String) async throws
    /// Types into the field with this name.
    func write(_ words: String, in field: String) async throws
    /// Types into the field with this name, letter by letter, while the keyboard is up. The field stays in sight above it, and so does this button.
    func write(_ words: String, in field: String, above button: String) async throws
    /// Waits for something on the screen that says this.
    func see(_ words: String) async throws
    /// Moves the page until this is on the screen.
    func show(_ words: String) async throws
    /// Waits for a button that comes up by itself in place of another. A finger that was on its way to that one mustn't press it. Ask right after the tap that leads to it: a picture takes longer than the pause, and then nobody can tell any more.
    func seeNew(_ name: String) async throws
    /// Waits until there's no button that begins like this.
    func miss(_ beginning: String) async throws
    /// A finger comes in from the left edge of the board and lets go in the middle.
    func pullFromTheEdge() async throws
    /// Turns the switch with this name the other way.
    func flip(_ name: String) async throws
    /// Nothing on the screen says this.
    func never(_ words: String) async throws
    /// Whether the switch with this name is on.
    func isOn(_ name: String) async throws -> Bool
    /// Waits until the chip with this name is filled, or empty, the way VoiceOver hears it.
    func see(_ chip: String, filled: Bool) async throws
    /// Where everything on the board in front is, once nothing moves any more.
    func places() async throws -> [Placed]
    /// Keeps a picture, if somebody asked for pictures.
    func picture(_ name: String) async throws
}
extension Hands {
    /// Taps the number of a slider and types another one.
    func set(_ slider: String, to number: String) async throws { try await tap(slider); try await write(number, in: slider) }
    func swipe(on: Bool) async throws { try await swipe(on: on, atTheSide: false) }
    /// The button that goes looking. It says what for: "Find a walk", or "Find dumplings". With the keyboard up over the start board their own words are the first row there, and that goes looking as well.
    func goLooking() async throws { let typing = try await buttons().contains { $0.hasPrefix("Look for ") }; try await tap(beginning: typing ? "Look for " : "Find ") }
    /// Past a question after a walk without an answer. They come one at a time.
    func goOn() async throws { try await tap("Next question") }
    /// Opens the field on the start board and picks this from what's under it.
    func pick(_ name: String) async throws { try await tap("What you're in the mood for"); try await tap(beginning: name + ", ") }
}
/// Something on the board, and which thing it is to VoiceOver, where that can be known. What's further down on a card is behind the foot of it, and no finger gets to it there.
struct Placed: Sendable { var name: String, at: CGRect, isButton: Bool, which: Int?, isInReach = true }

/// What people do with the app, step by step, at made-up places. The same steps are taken in two ways: by touch on a simulator
/// or a phone (LoopTests), and inside the app's own window (JourneyTests), which takes seconds.
/// The pictures in docs/screens are taken along the way.
enum Journey: String, CaseIterable, Sendable {
    case firstOffer, howItWorks, skippingItAll, everyAnswer, halfway, comingIn, foundIt, onlyOne, whoOrders, betterPicks, noThanks, askedOnce, firstWalk, justOut, severalPicks, byBike, eitherWay, oneTap, inTheMood, cards, somethingBetter, theirWordsStay, wholeLoop, whatGetsYouOut, theirList, thereAtOnce, whosGoing, insteadOfWhat, aboveTheKeyboard, ownWords, otherSide, whoSaidIt, knownAndForgotten, runnerWaits, backAgain, yourAmount, theirLimits, daysAndGoals, nastyWebsite, notToday, calledOff, rain, nothingNear, quitting, erasing, answers, whoHelps, takingItBack, nobodyYet

    /// The yes to an order, and everything that can come in between.
    case anotherPrice, twoTaps, noAnswer, nobodyKnows, nothingOrdered, yesSurvives
    /// What can be changed on the last look, what their week makes of it, and the board at the counter.
    case changeTheOrder, soldOut, whatsLeft, atTheCounter, closedInTheMiddle

    /// What they do by themselves on somebody else's page, and the table a helper holds.
    case onTheirSite, stillAsked, theirTable, askThem, textThem, gotASpot, anySite, onlyTheyCan, aTable, whenTheyGo, theTimeIsGone, askAboutIt, giveItBack, anEvening

    /// Paying for an order themselves, on Square's own page.
    case payAtSquare, closingIt, outOfTime, withoutPaying, moneyBack, cantTell
    /// And at a real restaurant, on a page that never says what became of it.
    case payOnTheirPage, onlyYouKnow

    /// Practice: an order at a shop that isn't real, from beginning to end, and tricks to play on the helper.
    case practising, findingPractice, practiceMoneyBack, practiceTrouble, tricking, trickInTheirWords, trickNeedsAYes, trickTrouble

    /// Going now, and everything that can be in the way of it.
    case goNow, notNow, tonightNow, nowAnyway, nowInstead

    /// When, on a board of its own between what and looking.
    case oneQuestion, theNextBest, fillsIn, threeSteps, everyWayIn, thisEvening, pastTheirHours, thereAndBack, changeWhen, lateForecast
    /// Tomorrow, from the time they say on, and not before.
    case theirTime, nothingAfter, tomorrowsGap, warned
    /// What iOS asks during setup, by itself and one thing at a time.
    case iOSAsks
    /// And what the app has for them that's off until they turn it on.
    case wantExtras
    /// The streets and what's worth it there, when they come after the suggestion.
    case comesLate

    /// Their calendar, the weather once there's a plan, and the next walk.
    case inTheirCalendar, turned, turnedAhead, nextWalk
    /// When they're free, once they let the app see that, and something of theirs that lands on a plan.
    case theirGaps, aGapInTheirDay, cameUp
    /// More than one walk that's planned, the calendar they're in, and two that are at the same time.
    case severalPlans, whichOne
    // When nothing's near, nothing fits, or the weather's in the way. See `Elsewhere` in Staged.swift.
    case closeBy, nextTime, afterDark, headsUp, stayIn, wentAnyway, lookOutside
    /// The phone may not say where it is, or doesn't know yet.
    case typedWhere, noFixYet
    /// There's no signal and then there is, and a phone that may not remind them.
    case signalBack, noReminder
    // What places say about themselves: when they're open, what's on their menu and who plays there.
    case theySaySo, nobodySays, notOnTheirMenu, allShut, tonightsShow, theNextShow, shutAfterAll, goneForGood
    // Their own page, and what's behind it.
    case yourPage, theirHelper, aSurprise
    // Signing in, in a copy that can. Apple, Google, Facebook, the keychain and our server are made up, and no email goes anywhere, see StagedAccount.swift.
    case onlyWhatWorks, theirPage, byEmail, emailTrouble, signInFirst, setupAsAGuest, setupSignedIn, asAGuest, signsInRightThere, invitedAsAGuest, signingIn, changedTheirMind, oneWeekForAll, signedOutHere, lettingItGo, whyNotNow
    // Friends, in a copy that has somebody to keep them. The people are made up, see StandIn.swift.
    case whatFriendsDid, addingAFriend, somebodyAsks, aFriendsLink, theySaidYes, lettingGo, askedAlong, withAFriend, withTwoFriends, theyAskYou, friendsAway, tellingFriends
    // Whatever somebody could lose to a finger that slipped.
    case nothingAtOnce
    // Getting around: the bar at the foot, and back, by the chevron and from the edge.
    case fourParts, pullingBack, backFromAPlan, wishing
    // Finished walks, in a copy that can put them into Apple Health. That one is made up, see `Logbook`.
    case intoHealth, notIntoHealth, healthOnceMore, healthKeepsThem, stepsAndCalories
    // Walks that are planned for them, and the plan that's for. Apple's shop is one in memory, see `Kiosk`.
    case aWeekAhead, whoHasThemPlanned, whatItCosts, whenItsOver, oneYesForAll

    /// The first screens, with one pick for each question, as far as the start board. In a copy with a runner one says who picks, its button is the yes to that, and then there's one with what's off until they want it.
    @MainActor func begin(_ i: some Hands, runner: Bool = false) async throws {
        if runner { try await i.open("first", "-runner", "plain") } else { try await i.open("first") }
        try await i.tap("Get started"); try await i.tap("Skip intro"); try await i.see("What gets you out?"); try await i.tap("Good food"); try await i.write("dumplings", in: "Type your own"); try await i.tap("That gets me out"); try await i.tap("No goals for me")
        try await i.see("What could a walk take the place of?"); try await i.tap("Ordering in"); try await i.see("Dumplings instead of ordering in"); try await i.tap("Sounds good"); try await i.tap("Looks good")
        if runner { try await i.see("DeepSeek, an AI that Adaption runs, can help choose your walks."); try await i.tap("Yes, help me choose"); try await i.see("Want extras?"); try await i.tap("Looks good") }
        try await i.tap("Start my first walk"); try await i.see("Get me moving")
    }

    /// The step before every look has three answers. This one is for whoever goes right away.
    @MainActor func forNow(_ i: some Hands) async throws { try await i.see("When?"); try await i.tap(beginning: "Right now") }
    /// And this one for whoever wants a plan, from where their day begins.
    @MainActor func forTomorrow(_ i: some Hands) async throws { try await pick("Tomorrow", i) }
    /// This one is for whoever wants one they can still walk to today.
    @MainActor func later(_ i: some Hands) async throws { try await pick("Later today", i) }
    /// Those two are only their words. The first tap opens one, and the next goes looking from where its slider is. Back finds it open.
    @MainActor private func pick(_ day: String, _ i: some Hands) async throws { try await i.see("When?"); try await opens(day, i); try await i.tap(beginning: "\(day). ") }
    @MainActor func opens(_ day: String, _ i: some Hands) async throws { if try await i.buttons().contains(day) { try await i.tap(day) }; try await i.see("\(day). ") }
    /// How that stands over whatever comes of it.
    static var fromEight: String { "tomorrow from \(clock(8))" }
    /// The next time after what's up for now, without the step before it. "Not today" can be under a card as well, where it's the only one, so it's "Keep these" that has to go.
    @MainActor func anotherTime(_ i: some Hands) async throws { try await notThese(i); try await i.tap("Another time"); try await i.miss("Keep these") }

    /// Which chips are filled, and which are empty.
    @MainActor func chips(_ i: some Hands, filled: [String], empty: [String] = []) async throws {
        for chip in filled { try await i.see(chip, filled: true) }
        for chip in empty { try await i.see(chip, filled: false) }
    }
    /// Waits for one of these, and says which it was.
    @MainActor func first(of all: [String], _ i: some Hands) async throws -> String {
        for _ in 0..<50 { for one in all where (try? await i.never(one)) == nil { return one }; try await Task.sleep(for: .milliseconds(100)) }
        throw Missed("Never saw any of these: \(all.joined(separator: "; "))")
    }
    /// The hour they want to be home by, unless they've said another one. In a sentence a full hour goes without its zeros, on a clock that has twelve.
    static var homeBy: String { let eight = clock(20); return eight.hasPrefix("20") ? eight : "8" }
    /// A time the way this device's clock has it. One Mac has twelve hours on it and the next one twenty-four, and the boards go by that.
    static func clock(_ hour: Int, _ minute: Int = 0, saysHalf: Bool = false) -> String {
        var here = Locale.Components(identifier: "en_US"); here.hourCycle = Locale.current.hourCycle
        let time = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
        let style = Date.FormatStyle(locale: Locale(components: here)).hour(.defaultDigits(amPM: saysHalf ? .abbreviated : .omitted))
        // Where it says which half of the day it is, a full hour goes without its zeros: "10 PM".
        return time.formatted(saysHalf && minute == 0 && [.oneToTwelve, .zeroToEleven].contains(here.hourCycle) ? style : style.minute())
    }
    /// A plan for tomorrow, under a title that says so. Once is enough for a day, so the yes is only about the hour.
    @MainActor func saysTheDayOnce(_ i: some Hands) async throws { try await i.see("I'll go at"); try await i.never("I'll go tomorrow") }
    /// How many taps something takes is part of the design, so a step that creeps in shows up here.
    @MainActor func within(_ most: Int, _ i: some Hands) throws { if i.taps > most { throw Missed("\(i.taps) taps, for something that takes \(most)") } }
    /// And so is how much there is to choose from. The name of a place opens it in their maps app, and that's no choice they have to make.
    @MainActor func atMost(_ most: Int, _ i: some Hands) async throws { let all = try await i.buttons().filter { !Self.places.contains($0) }; if all.count > most { throw Missed("More than \(most) things to press: \(all.joined(separator: ", "))") } }
    static let places = ["Lucky Fold", "Corner Market", "Crumb & Sons", "Second Chapter", "Heron Park", "Heron Pond", "Kite Hill", "Small Hours", "Slow Pour", "The Wall", "Elm Street Noodles", "Two Scoops"]
    /// The banner on the back of a card, which opens to whole sentences and who says so.
    @MainActor func atAGlance(_ i: some Hands) async throws { let all = try await i.buttons(); guard let it = all.first(where: { $0.contains(#/^(First visit|\d+ visits?)\b/#) }) else { throw Missed("There's no banner, among: \(all.joined(separator: ", "))") }; try await i.tap(it) }
    /// "Something else" asks what would be better, on a card over the ones that are up.
    @MainActor func notThese(_ i: some Hands) async throws { try await i.see("What's there?"); try await i.tap("Something else"); try await i.see("What would be better?") }
    /// The dots under the cards say what it is, how far it is, and where. Not each is on foot: some are for a bike or a run.
    static func isDot(_ name: String) -> Bool { name.contains(#/ \d+ minutes [a-z ]+, /#) }
    /// A few of them, as cards. Now and then the draw leaves only one, or the pond twice, from its near side and its far one. Neither is any use here, where a card is told by its place.
    @MainActor func aFew(_ i: some Hands, _ extra: String...) async throws {
        for _ in 0..<5 { if extra.isEmpty { try await i.open("results") } else { try await i.open("results", extra[0], extra[1]) }; try await i.see("What's there?"); let up = try await i.buttons(), places = up.filter(Self.isDot).map { $0.components(separatedBy: ", ").last! }; if places.count > 1, Set(places).count == places.count { return } }
        throw Missed("Five times there was only one, or one place twice")
    }
    /// Said on this board, and not again under the next line.
    @MainActor func once(_ words: String, _ i: some Hands) async throws { let all = try await i.places().filter { $0.name.contains(words) }; if all.count != 1 { throw Missed("\(words) is there \(all.count) times") } }
    /// Nothing on this board is about walking, but for the app's own name.
    @MainActor func rides(_ i: some Hands) async throws { for word in ["walk", "Walking", "on foot"] { try await i.never(word) } }

    @MainActor func go(_ i: some Hands) async throws {
        switch self {
        case .firstOffer: try await firstOffer(i)
        case .howItWorks: try await howItWorks(i)
        case .skippingItAll: try await skippingItAll(i)
        case .everyAnswer: try await everyAnswer(i)
        case .halfway: try await halfway(i)
        case .comingIn: try await comingIn(i)
        case .comesLate: try await comesLate(i)
        case .foundIt: try await foundIt(i)
        case .onlyOne: try await onlyOne(i)
        case .whoOrders: try await whoOrders(i)
        case .betterPicks: try await betterPicks(i)
        case .noThanks: try await noThanks(i)
        case .askedOnce: try await askedOnce(i)
        case .firstWalk: try await firstWalk(i)
        case .justOut: try await justOut(i)
        case .severalPicks: try await severalPicks(i)
        case .byBike: try await byBike(i)
        case .eitherWay: try await eitherWay(i)
        case .oneTap: try await oneTap(i)
        case .inTheMood: try await inTheMood(i)
        case .somethingBetter: try await somethingBetter(i)
        case .cards: try await cards(i)
        case .theirWordsStay: try await theirWordsStay(i)
        case .wholeLoop: try await wholeLoop(i)
        case .whatGetsYouOut: try await whatGetsYouOut(i)
        case .theirList: try await theirList(i)
        case .thereAtOnce: try await thereAtOnce(i)
        case .whosGoing: try await whosGoing(i)
        case .insteadOfWhat: try await insteadOfWhat(i)
        case .aboveTheKeyboard: try await aboveTheKeyboard(i)
        case .ownWords: try await ownWords(i)
        case .otherSide: try await otherSide(i)
        case .whoSaidIt: try await whoSaidIt(i)
        case .knownAndForgotten: try await knownAndForgotten(i)
        case .runnerWaits: try await runnerWaits(i)
        case .backAgain: try await backAgain(i)
        case .yourAmount: try await yourAmount(i)
        case .theirLimits: try await theirLimits(i)
        case .daysAndGoals: try await daysAndGoals(i)
        case .nastyWebsite: try await nastyWebsite(i)
        case .notToday: try await notToday(i)
        case .calledOff: try await calledOff(i)
        case .rain: try await rain(i)
        case .nothingNear: try await nothingNear(i)
        case .oneQuestion, .theNextBest, .fillsIn: try await bothHalves(i)
        case .threeSteps: try await threeSteps(i)
        case .everyWayIn: try await everyWayIn(i)
        case .thisEvening: try await thisEvening(i)
        case .pastTheirHours: try await pastTheirHours(i)
        case .thereAndBack: try await thereAndBack(i)
        case .changeWhen, .lateForecast, .theirTime, .nothingAfter, .tomorrowsGap, .warned, .iOSAsks, .wantExtras: try await theirWord(i)
        case .inTheirCalendar: try await inTheirCalendar(i)
        case .turned: try await turned(i)
        case .turnedAhead: try await turnedAhead(i)
        case .nextWalk: try await nextWalk(i)
        case .theirGaps: try await theirGaps(i)
        case .aGapInTheirDay: try await aGapInTheirDay(i)
        case .cameUp: try await cameUp(i)
        case .closeBy, .nextTime, .afterDark, .headsUp, .stayIn, .wentAnyway, .lookOutside, .typedWhere, .noFixYet, .signalBack, .noReminder, .theySaySo, .nobodySays, .notOnTheirMenu, .allShut, .tonightsShow, .theNextShow, .shutAfterAll, .goneForGood: try await inTheWay(i)
        case .quitting: try await quitting(i)
        case .erasing: try await erasing(i)
        case .answers: try await answers(i)
        case .whoHelps: try await whoHelps(i)
        case .takingItBack: try await takingItBack(i)
        case .nobodyYet: try await nobodyYet(i)
        case .yourPage: try await yourPage(i)
        case .theirHelper: try await theirHelper(i)
        case .aSurprise: try await aSurprise(i)
        case .onlyWhatWorks, .theirPage, .byEmail, .emailTrouble, .signInFirst, .setupAsAGuest, .setupSignedIn, .asAGuest, .signsInRightThere, .invitedAsAGuest, .signingIn, .changedTheirMind, .oneWeekForAll, .signedOutHere, .lettingItGo, .whyNotNow: try await aboutTheirAccount(i)
        case .whatFriendsDid, .addingAFriend, .somebodyAsks, .aFriendsLink, .theySaidYes, .lettingGo, .askedAlong, .withAFriend, .withTwoFriends, .theyAskYou, .friendsAway, .tellingFriends, .nothingAtOnce: try await amongFriends(i)
        case .fourParts, .pullingBack, .backFromAPlan, .wishing, .intoHealth, .notIntoHealth, .healthOnceMore, .healthKeepsThem, .stepsAndCalories: try await around(i)
        case .aWeekAhead, .whoHasThemPlanned, .whatItCosts, .whenItsOver, .oneYesForAll: try await plannedForThem(i)
        case .anotherPrice: try await anotherPrice(i)
        case .twoTaps: try await twoTaps(i)
        case .noAnswer: try await noAnswer(i)
        case .nobodyKnows: try await nobodyKnows(i)
        case .nothingOrdered: try await nothingOrdered(i)
        case .yesSurvives: try await yesSurvives(i)
        case .onTheirSite: try await onTheirSite(i)
        case .changeTheOrder, .soldOut, .whatsLeft, .atTheCounter, .closedInTheMiddle, .payAtSquare, .closingIt, .outOfTime, .withoutPaying, .moneyBack, .cantTell, .payOnTheirPage, .onlyYouKnow, .practising, .findingPractice, .practiceMoneyBack, .practiceTrouble, .tricking, .trickInTheirWords, .trickNeedsAYes, .trickTrouble: try await paying(i)
        case .stillAsked: try await stillAsked(i)
        case .theirTable: try await theirTable(i)
        case .askThem: try await askThem(i)
        case .textThem: try await textThem(i)
        case .gotASpot: try await gotASpot(i)
        case .anySite: try await anySite(i)
        case .onlyTheyCan: try await onlyTheyCan(i)
        case .aTable: try await aTable(i)
        case .whenTheyGo: try await whenTheyGo(i)
        case .theTimeIsGone: try await theTimeIsGone(i)
        case .askAboutIt: try await askAboutIt(i)
        case .giveItBack: try await giveItBack(i)
        case .anEvening: try await anEvening(i)
        case .goNow: try await goNow(i)
        case .notNow: try await notNow(i)
        case .tonightNow: try await tonightNow(i)
        case .nowAnyway: try await nowAnyway(i)
        case .nowInstead: try await nowInstead(i)
        case .severalPlans: try await severalPlans(i)
        case .whichOne: try await whichOne(i)
        }
    }
    /// The time they say, and what iOS may do. They have a list of their own, for the compiler's sake.
    @MainActor func theirWord(_ i: some Hands) async throws {
        switch self {
        case .changeWhen: try await changeWhen(i)
        case .lateForecast: try await lateForecast(i)
        case .theirTime: try await theirTime(i)
        case .nothingAfter: try await nothingAfter(i)
        case .tomorrowsGap: try await tomorrowsGap(i)
        case .warned: try await warned(i)
        case .iOSAsks: try await iOSAsks(i)
        case .wantExtras: try await wantExtras(i)
        default: throw Missed("Nobody says a time in \(self)")
        }
    }
    /// Everything with Square's page in it, and practice. One function with every journey in it would take more memory to compile than there is.
    @MainActor func paying(_ i: some Hands) async throws {
        switch self {
        case .changeTheOrder: try await changeTheOrder(i)
        case .soldOut: try await soldOut(i)
        case .closedInTheMiddle: try await closedInTheMiddle(i)
        case .whatsLeft: try await whatsLeft(i)
        case .atTheCounter: try await atTheCounter(i)
        case .payAtSquare: try await payAtSquare(i)
        case .closingIt: try await closingIt(i)
        case .outOfTime: try await outOfTime(i)
        case .withoutPaying: try await withoutPaying(i)
        case .moneyBack: try await moneyBack(i)
        case .cantTell: try await cantTell(i)
        case .payOnTheirPage: try await payOnTheirPage(i)
        case .onlyYouKnow: try await onlyYouKnow(i)
        case .practising: try await practising(i)
        case .findingPractice: try await findingPractice(i)
        case .practiceMoneyBack: try await practiceMoneyBack(i)
        case .practiceTrouble: try await practiceTrouble(i)
        case .tricking: try await tricking(i)
        case .trickInTheirWords: try await trickInTheirWords(i)
        case .trickNeedsAYes: try await trickNeedsAYes(i)
        case .trickTrouble: try await trickTrouble(i)
        default: throw Missed("Nobody pays in \(self)")
        }
    }
    /// The ones about friends have a list of their own, because the compiler runs out of memory over a single one with more than a hundred waits.
    @MainActor func amongFriends(_ i: some Hands) async throws {
        switch self {
        case .whatFriendsDid: try await whatFriendsDid(i)
        case .addingAFriend: try await addingAFriend(i)
        case .somebodyAsks: try await somebodyAsks(i)
        case .aFriendsLink: try await aFriendsLink(i)
        case .theySaidYes: try await theySaidYes(i)
        case .lettingGo: try await lettingGo(i)
        case .askedAlong: try await askedAlong(i)
        case .withAFriend: try await withAFriend(i)
        case .withTwoFriends: try await withTwoFriends(i)
        case .theyAskYou: try await theyAskYou(i)
        case .friendsAway: try await friendsAway(i)
        case .tellingFriends: try await tellingFriends(i)
        case .nothingAtOnce: try await nothingAtOnce(i)
        default: throw Missed("Nobody goes on the journey \(rawValue)")
        }
    }
    /// An account, which nobody has to have. They have a list of their own as well, for the compiler's sake.
    @MainActor func aboutTheirAccount(_ i: some Hands) async throws {
        switch self {
        case .onlyWhatWorks: try await onlyWhatWorks(i)
        case .theirPage: try await theirPage(i)
        case .byEmail: try await byEmail(i)
        case .emailTrouble: try await emailTrouble(i)
        case .signInFirst: try await signInFirst(i)
        case .setupAsAGuest: try await setupAsAGuest(i)
        case .setupSignedIn: try await setupSignedIn(i)
        case .asAGuest: try await asAGuest(i)
        case .signsInRightThere: try await signsInRightThere(i)
        case .invitedAsAGuest: try await invitedAsAGuest(i)
        case .signingIn: try await signingIn(i)
        case .changedTheirMind: try await changedTheirMind(i)
        case .oneWeekForAll: try await oneWeekForAll(i)
        case .signedOutHere: try await signedOutHere(i)
        case .lettingItGo: try await lettingItGo(i)
        case .whyNotNow: try await whyNotNow(i)
        default: throw Missed("Nobody signs in on the journey \(rawValue)")
        }
    }
    /// What can be in the way of a walk: nothing near, the hour, the weather or a shut door. One function with every journey in it would take more memory to compile than there is.
    @MainActor func inTheWay(_ i: some Hands) async throws {
        switch self {
        case .closeBy: try await closeBy(i)
        case .nextTime: try await nextTime(i)
        case .afterDark: try await afterDark(i)
        case .headsUp: try await headsUp(i)
        case .stayIn: try await stayIn(i)
        case .wentAnyway: try await wentAnyway(i)
        case .lookOutside: try await lookOutside(i)
        case .typedWhere: try await typedWhere(i)
        case .noFixYet: try await noFixYet(i)
        case .signalBack: try await signalBack(i)
        case .noReminder: try await noReminder(i)
        case .theySaySo: try await theySaySo(i)
        case .nobodySays: try await nobodySays(i)
        case .notOnTheirMenu: try await notOnTheirMenu(i)
        case .allShut: try await allShut(i)
        case .tonightsShow: try await tonightsShow(i)
        case .theNextShow: try await theNextShow(i)
        case .shutAfterAll: try await shutAfterAll(i)
        case .goneForGood: try await goneForGood(i)
        default: throw Missed("Nothing's in the way on the journey \(rawValue)")
        }
    }

    /// Everything there is on the way in, with one answer to each question. The last board opens the start, which asks how long and how to get there, and one tap there is a real place. A copy with nobody to ask says nothing about who picks.
    @MainActor func firstOffer(_ i: some Hands) async throws {
        try await i.open("first"); try await i.see("Sweet Walk"); try await i.see("Walk to something you want. Then tell your friends how it was."); try await i.never("Part"); try await i.picture("1-hello")
        try await i.tap("Get started"); try await i.see("Say what you'd like"); try await i.tap("Skip intro")
        try await i.see("What gets you out?"); try await i.see("For our suggestions"); try await i.see("Skip for now"); try await i.see("Part 2 of 4"); try await i.picture("2-out")
        // One tap on a tile is an answer, and it opens for whoever has a better one.
        try await i.tap("Good food"); try await i.see("Any of it", filled: true); try await i.see("That gets me out"); try await i.miss("Skip for now"); try await i.write("dumplings", in: "Type your own"); try await i.picture("2-tile"); try await i.tap("That gets me out")
        // Whether they want a goal comes before any of them is on the board.
        try await i.see("Want a goal?"); try await i.see("For you, and optional"); try await i.see("Part 3 of 4"); try await i.never("Order in less"); try await i.picture("3-want-a-goal"); try await i.tap("No goals for me")
        try await i.see("What could a walk take the place of?"); try await i.see("Dumplings instead of what?"); try await i.see("Part 3 of 4"); try await i.tap("Ordering in"); try await i.see("Dumplings instead of ordering in"); try await i.picture("3-instead"); try await i.tap("Sounds good")
        // How they get there isn't asked here. The start board does that, every time.
        try await i.see("My kind of walk"); try await i.see("Part 4 of 4"); try await i.never("Walking or biking?"); try await i.never("How do you like to get there?"); try await i.never("on this \(i.device)"); try await i.picture("4-kind"); try await i.tap("Looks good")
        try await i.see("You're ready"); try await i.never("Part"); try await i.see("Your first walk is waiting."); try await i.never("DeepSeek"); try await atMost(1, i); try await i.picture("3-ready"); try await i.tap("Start my first walk")
        try await i.see("Get me moving"); try await i.see("Walk", filled: true); try await i.see("Bike", filled: false); try await i.picture("4-first-start")
        try await i.goLooking(); try await forNow(i); try await i.see("Dumplings, 14 minutes on foot"); try await i.see("Lucky Fold"); try within(11, i); try await i.picture("4-suggestion"); try await i.tap("What's there?"); try await atAGlance(i); try await i.see("Instead of ordering in.")
    }

    /// What the app does comes before the first question, on three boards with a way on that's painted and a way past that's small. The first board has no other way on.
    @MainActor func howItWorks(_ i: some Hands) async throws {
        let keep = UUID().uuidString
        try await i.open("first", "-keep", keep); try await i.see("Get started"); try await atMost(1, i); try await i.never("Skip"); try await i.tap("Get started")
        // The buttons on the small phone are a picture, so there's one to press and one to pass it all.
        try await i.see("Say what you'd like"); try await i.see("Part 1 of 4, page 1 of 3"); try await i.never("Get me moving"); try await atMost(2, i); try await i.see("Skip intro"); try await i.picture("1-how"); try await i.tap("Next"); try await i.see("We find the walk"); try await atMost(2, i); try await i.picture("1-how-2")
        try await i.tap("Back"); try await i.see("Say what you'd like"); try await i.tap("Next"); try await i.see("We find the walk"); try await i.tap("Next"); try await i.see("Tell your friends"); try await i.never("Needed that"); try await i.picture("1-how-3")
        try await i.tap("Got it, my turn"); try await i.see("What gets you out?"); try await i.see("Part 2 of 4")
        try await i.open("first", "-keep", keep); try await i.see("Skip for now")
        // A finger slides them as well, on and back, and there's nothing past the first or the last. The blocks at the top and the button come along.
        try await i.open("first"); try await i.tap("Get started"); try await i.see("Say what you'd like"); let wasAt = i.taps; try await i.swipe(on: false); try await i.see("Say what you'd like")
        try await i.swipe(on: true); try await i.see("We find the walk"); try await i.miss("Say what you'd like"); try await i.see("Next"); try await i.swipe(on: true); try await i.see("Tell your friends"); try await i.see("Got it, my turn"); try await i.swipe(on: true); try await i.see("Tell your friends")
        try await i.swipe(on: false); try await i.see("We find the walk"); try await i.see("Part 1 of 4, page 2 of 3"); try await i.swipe(on: false); try await i.see("Say what you'd like"); try await i.see("Part 1 of 4"); guard i.taps == wasAt else { throw Missed("a slide isn't a tap") }
        // Past all three at once, from any of them, and nobody waits for the finger.
        for boards in 0...2 { try await i.open("first"); try await i.tap("Get started"); for _ in 0..<boards { try await i.tap("Next") }; try await i.tap("Skip intro"); try await i.see("What gets you out?") }
    }

    /// The ways to sign in, and past them as a guest. Whatever comes of a tap, there's a way on, and Back finds them all again.
    @MainActor func comingIn(_ i: some Hands) async throws {
        try await i.open("first", "-account", "out", "-friends", "nobody"); for name in ["Continue with Apple", "Continue with Google", "Continue with Facebook", "Continue with email", "Use as a guest"] { try await i.see(name) }; try await i.picture("260-sign-in")
        try await i.tap("What we store"); try await i.see("On our server: which devices are yours, as a scrambled number."); try await i.see("Our privacy policy"); try await i.never("DeepSeek"); try await i.picture("262-what-we-store"); try await i.tap("Back")
        // Nothing came back from any of them, and each is called by its name.
        try await i.open("first", "-account", "noapple", "-friends", "nobody"); for name in ["Google", "Facebook", "Apple"] { try await i.tap("Continue with \(name)"); try await i.see("Sign-in not successful"); try await i.see("Nothing came back from \(name), so you're not signed in yet."); if name == "Google" { try await i.picture("261-not-successful") }; try await i.tap("Try again"); try await i.see("Nothing came back from \(name)"); try await i.tap("Back"); try await i.see("Sign in or make an account") }
        try await i.tap("Continue with Google"); try await i.tap("Use as a guest")
        try await i.see("What you'd miss"); try await i.never("Part"); try await i.picture("263-as-a-guest"); try await i.tap("Sign in instead"); try await i.see("Continue with Apple"); try await i.tap("Use as a guest"); try await i.tap("Continue as a guest"); try await i.see("Say what you'd like"); try await i.see("Part 1 of 4")
        // What a guest gets, and nothing about friends in the app.
        try await i.tap("Next"); try await i.see("Suggestions close to you"); try await i.never("We find the walk"); try await i.tap("Next"); try await i.see("Show someone"); try await i.never("Tell your friends")
        // An account they've made another way is offered first, and nobody gets a second one by mistake.
        try await i.open("first", "-account", "exists"); try await i.tap("Continue with Apple"); try await i.see("Are you sure?"); try await i.see("An account for you exists through Google."); try await i.picture("264-are-you-sure"); try await i.tap("Back"); try await i.tap("Continue with Apple"); try await i.tap("Make new account with Apple"); try await i.tap("Continue"); try await i.see("Get started")
    }

    /// Whoever answers nothing gets a suggestion all the same, made from what's good for most people. Every question is passed with one tap.
    @MainActor func skippingItAll(_ i: some Hands) async throws {
        try await i.open("first"); for name in ["Get started", "Skip intro", "Skip for now", "No goals for me"] { try await i.tap(name) }
        try await i.see("A walk instead of what?"); try await i.tap("Skip this"); try await i.see("My kind of walk"); try await i.tap("Skip this"); try await i.see("You're ready"); try await i.tap("Start my first walk")
        try await i.see("Get me moving"); guard try await !i.isOn("With a friend") else { throw Missed("Nobody said it was with a friend") }; try await i.see("Find a walk"); try await i.goLooking(); try await forTomorrow(i)
        try await i.see("I'll go"); try await i.see("minutes on foot"); try await i.never("Instead of"); try within(10, i); try await i.picture("4-skipped")
        // On a board where they've picked something, passing it takes that back. With somebody to pick for them, the no to that is behind what it gets.
        try await i.open("first", "-runner", "plain"); for name in ["Get started", "Skip intro", "Skip for now", "Yes, set a goal", "Order in less", "Skip goals"] { try await i.tap(name) }
        try await i.see("A walk instead of what?"); try await i.tap("TV"); try await i.see("A walk instead of TV"); try await i.tap("Skip this"); try await i.see("My kind of walk"); try await i.tap("Back"); try await chips(i, filled: [], empty: ["TV"])
        try await i.tap("Back"); try await i.see("Want a goal?"); for name in ["No goals for me", "Nothing, just get me out", "Looks good", "No, my \(i.device) can choose", "Looks good", "Start my first walk", "Find a walk"] { try await i.tap(name) }; try await forTomorrow(i); try await i.see("minutes on foot"); try await i.never("Instead of")
    }

    /// Every board read and every question answered. A goal that's about a habit has said what the walk takes the place of, so all that's left to ask there is when, and that's filled in.
    @MainActor func everyAnswer(_ i: some Hands) async throws {
        try await i.open("first", "-runner", "plain"); for name in ["Get started", "Next", "Next", "Got it, my turn", "Good food"] { try await i.tap(name) }; try await i.see("Part 2 of 4"); try await i.write("dumplings", in: "Type your own"); try await i.tap("That gets me out"); try await i.tap("Yes, set a goal")
        try await i.see("Pick a goal"); try await i.see("Part 3 of 4"); try await i.see("No goals for me"); try await i.tap("Order in less"); try await i.see("Order in less", filled: true); try await i.picture("2-goals"); try await i.tap("Set this goal")
        try await i.see("Dumplings instead of ordering in"); try await i.see("When do you usually order in?"); try await chips(i, filled: ["Dinner time"], empty: ["Morning"]); try await i.never("What could a walk take the place of?"); try await i.picture("3-named")
        try await i.tap("Sounds good"); try await i.see("Part 4 of 4"); try await i.set("Most minutes to get there", to: "15"); try await i.tap("Looks good"); try await i.see("Better picks?"); try await i.see("Part 4 of 4"); try await i.see("We never add your name, address or location."); try await i.tap("Yes, help me choose"); try await i.see("Want extras?"); try await i.see("Part 4 of 4"); try await i.tap("Looks good"); try await i.see("You're ready"); try await i.never("Part"); try await i.tap("Start my first walk")
        try await i.goLooking(); try await forTomorrow(i); try await i.see("Dumplings, 14 minutes on foot"); try within(18, i); try await i.tap("What's there?"); try await atAGlance(i); try await i.see("Instead of ordering in.")
        // One step at a time: to the front of the card, and then to when.
        try await i.tap("Back"); try await i.see("What's there?"); try await i.tap("Back"); try await i.see("When?"); try await i.tap("Back"); try await i.tap("Profile"); try await i.see("Order in less")
        // Whoever would rather pick another one sees them all, with theirs picked, and Back is out of those first.
        try await i.open("named"); try await i.see("When do you usually order in?"); try await i.tap("Pick another habit"); try await i.see("What could a walk take the place of?"); try await i.see("Ordering in", filled: true); try await i.tap("Back"); try await i.see("When do you usually order in?"); try await i.tap("Morning"); try await chips(i, filled: ["Morning", "Dinner time"])
        // The way back leads past the goal, which is still picked.
        try await i.tap("Back"); try await i.see("Order in less", filled: true); try await i.tap("Set this goal"); try await chips(i, filled: ["Morning", "Dinner time"])
    }

    /// Whoever closes the app on one of the first screens goes on with that one, whichever it is and whatever they've picked on it. Going back loses nothing either.
    @MainActor func halfway(_ i: some Hands) async throws {
        let keep = UUID().uuidString
        func close() async throws { try await i.open("first", "-keep", keep) }
        try await close(); try await i.tap("Get started"); try await i.see("Say what you'd like"); try await close(); try await i.tap("Next"); try await i.see("We find the walk"); try await close(); try await i.tap("Next"); try await i.see("Tell your friends"); try await close(); try await i.tap("Got it, my turn")
        try await i.see("Skip for now"); try await close(); try await i.tap("Good food"); try await i.see("Any of it", filled: true); try await close(); try await i.see("Good food", filled: true); try await i.tap("That gets me out")
        try await i.see("Want a goal?"); try await close(); try await i.tap("Yes, set a goal"); try await i.see("Pick a goal"); try await i.tap("Less screen time"); try await i.see("Less screen time", filled: true); try await close(); try await i.see("Less screen time", filled: true); try await i.tap("Set this goal")
        try await i.see("When are you usually on a screen?"); try await close(); try await i.see("When are you usually on a screen?"); try await i.tap("Pick another habit"); try await i.tap("TV"); try await i.see("TV", filled: true); try await i.tap("Sounds good")
        try await i.see("My kind of walk"); try await close(); try await i.set("Most minutes to get there", to: "15"); try await close(); try await i.see("Up to 15 minutes"); try await i.tap("Looks good"); try await i.see("You're ready"); try await close(); try await i.see("Start my first walk")
        // All the way back from the start of the last question, one board at a time, with everything still there.
        try await i.open("kind"); try await i.see("My kind of walk"); try await i.tap("Back"); try await i.see("When do you usually order in?"); try await i.tap("Back"); try await i.see("Order in less", filled: true); try await i.tap("Back"); try await i.see("Want a goal?"); try await i.tap("Back"); try await i.see("Good food", filled: true); try await i.see("Live shows", filled: true)
        try await i.tap("Back"); try await i.see("Tell your friends"); try await i.tap("Back"); try await i.see("We find the walk"); try await i.tap("Back"); try await i.see("Say what you'd like"); try await i.tap("Back"); try await i.see("Get started")
    }

    /// The only suggestion there is has the board to itself: what it is, how far, where, until when they're open, when they're home, and what to do about it. Nothing else is said in front. All of that is one tap away, on the other side.
    @MainActor func onlyOne(_ i: some Hands) async throws {
        try await i.open("offer", "-want", "dumplings", "-with", "Maya"); try await i.see("Dumplings with Maya, 14 minutes on foot"); try await i.see("Lucky Fold"); try await i.see("Open until \(Self.clock(22, saysHalf: true))"); try await i.see("Stay 20 minutes, home by")
        for quiet in ["Instead of", "Goal:", "Chili crisp wontons", "Their website, today", "\u{00B0}"] { try await i.never(quiet) }; try await atMost(4, i); try await i.picture("4b-only-one")
        try await i.tap("What's there?"); try await atAGlance(i); try await i.see("Instead of ordering in."); try await i.see("Chili crisp wontons, on until they run out."); try await i.see("Their website, today"); try await i.tap("Back")
        try await i.tap("Something else"); try await i.see("What would be better?"); try await i.see("Lucky Fold closed for good"); try await atMost(7, i); try await i.tap("Back"); try await i.tap("I'm in, Maya knows"); try await i.see("See you out there")
        // Beside others it's a card on our own color.
        try await i.open("offer"); try await i.see("Lemons, basil, pasta, 18 minutes on foot"); try await i.never("Goal:"); try await i.picture("4b-in-its-own-color"); try await i.open("ways"); try await i.see("Something else"); try await i.see("I'll go")
    }

    /// A few of them are cards beside each other, with a dot for each. A swipe brings the next one, and so does a tap on its dot. Only the one in front can be found, and a yes is always about that one.
    @MainActor func cards(_ i: some Hands) async throws {
        try await aFew(i); let dots = try await i.buttons().filter(Self.isDot), places = dots.map { $0.components(separatedBy: ", ").last! }
        guard dots.count > 1, Set(dots).count == dots.count else { throw Missed("The dots don't say which is which: \(dots)") }; try await i.never("Or"); try await i.picture("253-cards")
        func inFront(_ n: Int) async throws {
            for (at, dot) in dots.enumerated() { try await i.see(dot, filled: at == n) }
            let up = try await i.buttons(), found = places.indices.filter { up.contains(places[$0]) }.map { places[$0] }; guard found == [places[n]], up.count(where: { $0.hasPrefix("I'll go") || $0.hasPrefix("I'm in, ask") }) == 1 else { throw Missed("\(places[n]) is in front, and there's \(up.joined(separator: ", "))") }
        }
        try await inFront(0); try await i.swipe(on: true); try await inFront(1); try await i.swipe(on: false); try await inFront(0)
        // Whoever takes hold of what looks in at the side gets that one.
        try await i.swipe(on: true, atTheSide: true); try await inFront(1); try await i.swipe(on: false, atTheSide: true); try await inFront(0)
        // Nobody has to swipe.
        let last = dots.count - 1; try await i.tap(dots[last]); try await inFront(last); try await i.swipe(on: false); try await inFront(last - 1); try await i.picture("254-another-card")
        // On its back, and turned round again, it's still that card, and so it is for "Something else".
        try await i.tap("What's there?"); try await i.see("Show the way"); try await i.see(places[last - 1]); try await inFront(last - 1); try await i.tap("Back"); try await inFront(last - 1); try await i.tap("Something else"); try await i.see("What would be better?"); try await i.tap("Back"); try await inFront(last - 1)
        try await turnedOver(i, dots, last, inFront)
        // A yes to one with a friend asks them first, unless they know.
        if try await i.buttons().contains("I'm in, Maya knows") { try await i.tap("I'm in, Maya knows") } else { try await i.tap(beginning: "I'll go") }
        try await i.see("See you out there"); let up = try await i.buttons(); guard up.contains(places[last - 1]) else { throw Missed("They said yes to \(places[last - 1]), and the plan has \(up)") }
    }

    /// The word on the board changes the moment something's found, and what was found comes up by itself.
    @MainActor func foundIt(_ i: some Hands) async throws {
        try await i.open("looking"); try await i.see("Looking"); try await i.never("Found it")
        try await i.open("found"); try await i.see("Found it"); try await i.see("Finding out what's worth it there"); try await i.see("I'll go")
    }

    /// What's found out after a suggestion is up changes nothing in front. On the other side it goes where room was kept for it, so nothing that's up moves, and VoiceOver stays where it was.
    @MainActor func comesLate(_ i: some Hands) async throws {
        let first = "The first Meyer lemons are in", late = ["-late", "5"]
        func stays(_ board: String, while wait: () async throws -> Void) async throws {
            let before = try await i.places(); try await wait(); let after = try await i.places()
            for it in before where !it.name.hasPrefix("Finding out") && !it.name.hasPrefix("Looking up") {
                guard let now = after.first(where: { $0.name == it.name && $0.which == it.which }) else { let isNew = { (one: Placed) in !after.contains { $0.name == one.name && $0.which == one.which } }; throw Missed("On \(board) this went away or is something new to VoiceOver: \(before.filter(isNew).map(\.name).joined(separator: " | ")), and now there's \(after.map(\.name).joined(separator: " | "))") }
                // A line of words is as wide as its board while it fades in, and as wide as its words after that.
                if max(abs(now.at.minX - it.at.minX), abs(now.at.minY - it.at.minY), it.isButton ? abs(now.at.width - it.at.width) : 0, abs(now.at.height - it.at.height)) > 1 { throw Missed("\(it.name) moved on \(board), from \(it.at) to \(now.at)") }
            }
            // The bar at the foot lies over the page, so whatever comes up below it is out of a finger's way.
            for new in after where new.isInReach && !before.contains(where: { $0.name == new.name }) { for it in before where it.isButton && it.isInReach && !["Home", "Friends", "Profile", "Settings"].contains(it.name) && it.at.intersects(new.at) { throw Missed("\(new.name) came up under a finger on \(it.name)") } }
        }
        func wait() async throws { try await Task.sleep(for: .seconds(5)) }
        // It has the board to itself.
        try await i.open("lemons", late[0], late[1]); try await i.see("I'll go"); try await i.never(first); try await stays("the suggestion", while: wait); try await i.never(first); try await i.picture("140-came-late")
        // The other side was open before anything came.
        try await i.open("lemons", "-late", "60"); try await i.tap("What's there?"); try await i.never("Nothing known yet"); try await atAGlance(i); try await i.see("Finding out what's worth it there"); try await i.picture("141-finding-out")
        // Closed, the banner has a word more, and nothing else has moved.
        try await i.open("lemons", late[0], late[1]); try await i.tap("What's there?"); try await i.never("Meyer lemons"); try await wait(); try await i.see("Meyer lemons"); try await atAGlance(i); try await i.see(first); try await i.never("Finding out"); try await i.picture("142-found-out")
        // The front says the same few things as before.
        try await i.tap("Back"); try await i.see("I'll go"); try await i.never(first)
        // They were quicker than that, so it's the plan by now. There's nothing to ask about a pond, so what's there would be on it.
        try await i.open("lemons", "-want", "the pond", late[0], late[1]); try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); try await stays("the plan", while: wait)
        // The next time that side is up it has what one that knew it all along has.
        try await i.tap("What's there?"); try await i.tap("Back to the plan"); try await i.see("See you out there"); let came = try await i.buttons()
        try await i.open("lemons", "-want", "the pond"); try await i.tap(beginning: "I'll go"); try await i.see("See you out there"); let knew = try await i.buttons()
        if came != knew { throw Missed("the plan has \(came) once they're back, and not \(knew)") }
        // The first of a few.
        try await aFew(i, late[0], late[1])
        try await stays("the first of a few", while: wait); try await i.never(first); try await i.picture("143-first-of-a-few")
    }

    /// Nothing is sent to choose with until there's a yes. A board of its own says who can help and what they get, all of it is one tap away, and it has a yes and a no.
    @MainActor func betterPicks(_ i: some Hands) async throws {
        let keep = UUID().uuidString
        try await i.open("ready", "-runner", "plain", "-keep", keep); try await i.see("DeepSeek, an AI that Adaption runs, can help choose your walks."); try await atMost(3, i); try await i.picture("8-who-picks")
        try await i.tap("Show me the note"); try await i.see("This is all it would get"); try await i.see("What it's instead of"); try await i.see("and the weather in one word"); try await i.see("Names your \(i.device) knows, numbers and addresses are cut from what you typed."); try await i.picture("8b-what-it-gets"); try await i.tap("Back")
        try await i.see("DeepSeek, an AI that Adaption runs, can help choose your walks."); try await i.tap("Yes, help me choose"); try await i.tap("Looks good"); try await i.see("Your first walk is waiting."); try await i.tap("Start my first walk"); try await i.goLooking(); try await forTomorrow(i); try await i.see("minutes on foot")
        try await i.open("start", "-runner", "plain", "-keep", keep, "-page", "receipt"); try await i.see("Adaption, through your helper"); try await i.see("in a note without a name")
    }

    /// And this is the no. It finds something all the same, and nothing went.
    @MainActor func noThanks(_ i: some Hands) async throws {
        let keep = UUID().uuidString
        try await i.open("ready", "-runner", "plain", "-keep", keep); try await i.tap("No, my \(i.device) can choose"); try await i.tap("Looks good"); try await i.see("This \(i.device) picks your walks by itself.")
        try await i.tap("Start my first walk"); try await i.goLooking(); try await forTomorrow(i); try await i.see("minutes on foot")
        try await i.open("start", "-runner", "plain", "-keep", keep); try await i.tap("Sweet Walk"); try await i.see("Get me moving"); try await i.never("can help choose your walks"); try await i.open("start", "-runner", "plain", "-keep", keep, "-page", "privacy"); try await i.show("Let DeepSeek pick")
        guard try await !i.isOn("Let DeepSeek pick") else { throw Missed("They said no") }
        try await i.open("start", "-runner", "plain", "-keep", keep, "-page", "receipt"); try await i.see("US weather service"); try await i.never("Adaption, through your helper")
    }

    /// From the first tap to the word for it. Two boards come after "I'm there", and the second only this once.
    @MainActor func firstWalk(_ i: some Hands) async throws {
        try await begin(i, runner: true); try await i.goLooking(); try await forNow(i); try await i.see("Dumplings, 14 minutes on foot"); try within(13, i)
        try await i.tap("Let's go"); try await i.tap("I'm there"); try await i.see("Day one"); try await i.see("How was it?")
        try await i.goOn(); try await i.goOn(); try await i.tap("Yes, instead of ordering in"); try await i.tap("Done"); try await i.see("What else gets you out?"); try await i.tap("Later"); try await i.see("Dumplings, instead of ordering in."); try await i.tap("Nice"); try await i.see("See you soon"); try await i.tap("Not now"); try await i.tap("Sweet Walk"); try await i.see("Get me moving"); try await i.tap("What you're in the mood for"); try await i.see("Dumplings")
    }

    /// A walk doesn't have to take the place of anything. Then the question that goes with the word is what they found there.
    @MainActor func justOut(_ i: some Hands) async throws {
        try await i.open("out"); try await i.tap("Live shows"); try await i.tap("Live music"); for name in ["That gets me out", "No goals for me", "Nothing, just get me out", "Looks good", "Start my first walk", "Find a walk"] { try await i.tap(name) }; try await forNow(i); try await i.see("Dumplings, 14 minutes on foot"); try await i.never("Instead of"); try within(9, i)
        try await i.tap("Let's go"); try await i.tap("I'm there"); try await i.goOn(); try await i.see("What did you find?"); try await i.tap("Chess tables"); try await i.see("Chess tables", filled: true); try await i.never("Instead of")
        // What nobody had told them about can be typed, and is a chip like the others from then on. Something too long is said, and never cut.
        let own = "Something else you found"; try await i.tap("Something else"); try await i.write("a dog in a hat", in: own, above: "Add it"); try await i.tap("Add it"); try await i.see("A dog in a hat", filled: true); try await i.see("Something else", filled: false)
        try await i.tap("A dog in a hat"); try await i.see("A dog in a hat", filled: false); try await i.tap("A dog in a hat"); try await i.see("A dog in a hat", filled: true); try await i.see("Chess tables", filled: true); try await i.picture("13-their-own-find")
        try await i.tap("Something else"); try await i.write("a very small duck on a very large pond", in: own); try await i.see("That's a bit long."); try await i.miss("Add it"); try await i.see("a very small duck on a very large pond")
        // Where there's nothing to tap the field is there right away. What's still in it counts, whichever way they go on, and afterwards it's among their labels and with the place.
        try await i.open("paid", "-want", "bread"); try await i.goOn(); try await i.see("What did you find?"); try await i.miss("Something else"); try await i.picture("13-nothing-to-tap"); try await i.write("a cat asleep in the window", in: own); try await i.tap("Done")
        try await i.see("You found it at Crumb & Sons."); try await i.tap("See all my labels"); try await i.see("A cat asleep in the window")
        try await i.open("paid", "-want", "bread"); try await i.goOn(); try await i.write("a cat asleep in the window", in: own); try await i.tap("Done"); try await i.tap("Nice"); if try await i.buttons().contains("Not now") { try await i.tap("Not now") }
        try await i.tap(beginning: "My places"); try await i.tap(beginning: "Crumb & Sons"); try await i.show("What you found"); try await i.see("A cat asleep in the window"); try await i.see("Your own find")
        try await i.open("paid", "-want", "bread"); try await i.goOn(); try await i.write("a cat asleep in the window", in: own); try await i.tap("Share it"); try await i.see("On the poster"); try await i.see("Found: a cat asleep in the window"); try await i.tap("Back"); try await i.goOn(); try await i.see("A cat asleep in the window", filled: true)
    }
}

/// What was waited for, and never came.
struct Missed: Error, CustomStringConvertible { let description: String; init(_ what: String) { description = what } }
