import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// One board at a time. Each new board is hung over the last, and so is each page.
struct RootView: View {
    enum Page: Hashable {
        /// How far and what for, over a plan that's already made.
        case start
        /// The same for a gap they've tapped in their day, so when is said already.
        case startIn(OneDay.Open)
        /// When, for what they've picked. After a suggestion the minutes can be changed there too.
        case when(Ask.What, changes: Bool = false)
        /// What they'd typed before, so Back finds it filled in, and how far they've said.
        case mood(Draft?, within: Int? = nil)
        case friends, you, walks
        /// What's coming up, day by day, from the line about it on the start board.
        case planned
        /// How often their walks are planned for them, one yes for all there is to get ready for those, and the paid plan that's for.
        case rhythm, yesToAll, plus
        /// The month, with a day open in it for whoever comes back to that.
        case calendar(on: Date? = nil)
        /// Whatever can be set, from the last tab.
        case settings
        case goals, limits, privacy, receipt, errands
        /// What the large model gets that picks, from the sentence that asks or from the switch.
        case gets
        /// Where they've been, and one of those places.
        case places, place(String), wishes
        /// What gets them out, and which kinds of it.
        case joys
        /// What a walk could take the place of, to change at any time.
        case insteadOf
        /// What never comes up, whatever else goes with it.
        case never
        /// Every other time for a plan the weather's in the way of.
        case pickATime
        /// One kind of label by itself, and one of the places they want to get to.
        case label(LabelKind), wish(SavedPlace.ID)
        /// Who orders ahead and reads up on places, and what that has done so far.
        case helper
        /// What it may spend in seven days.
        case budget
        /// The one board before the helper may order without asking each time.
        case advance
        /// Which table the helper is to hold.
        case hold
        /// The order as it would be, right before the yes to it.
        case lastLook
        /// The place phoned for them: the board before the yes to it, and how it goes.
        case call
        /// The produce labels so far, and the ones from the walk that's just over.
        case labels, newLabels
        /// Where a finished walk can go, or how friends would see it.
        case share(Outing.ID, toFriends: Bool = false)
        /// Who your friends are, one of them, and the way in for another.
        case people, friend(Friend.ID), addFriend
        /// The question before one of them is let go.
        case letGo(Friend)
        /// What they call you, on the way to something that needs to say.
        case me(FriendStep)
        /// Something a friend has asked them along to, and whom to ask along to what's up.
        case along(Along.ID), bring
        /// Somebody's account, and the last question before it's gone.
        case account, deleteAccount
        /// The ways to sign in, for a guest, from wherever that would help them. And what's stored about whoever does.
        case signIn(SignInWhy), stored
        /// "Want a reminder?", after a yes to a walk. It comes by itself, once.
        case remindMe
        /// "Put your walks in Apple Health?", after a finished walk. It comes by itself, too.
        case toHealth
        /// Whether an AI may help to choose, from its tile in the settings.
        case picks
        /// Steps, calories and finished walks, from Settings, and where iOS keeps what may be read.
        case walked, healthHelp
        /// Who the coach is, before they turn it on.
        case coach
        /// What it keeps, from My data.
        case coachKeeps
        /// Their name and picture, as they stand over the page about them.
        case editMe
        /// The whole way to an order at a shop that isn't real, and tricks to play on the helper.
        case practice
    }
    let model: StallModel
    /// Tests decide for themselves. Otherwise it's up to the phone's Reduce Motion setting.
    var still: Bool?
    /// Where a moment stands still for a picture. Only staged copies have one.
    var at: Double?
    /// The pages over the day's own board, the one in front last.
    @State private var pages: [Page]
    /// How far they are through the first screens. It's kept here because another language makes those anew.
    @State private var step: Setup
    @State private var areLabelsUp = false
    /// The two footsteps and the logo, each time the app starts and when somebody comes back to it. See `Footsteps`.
    @State private var isOpening: Bool
    /// When they closed the app, for as long as it's closed.
    @State private var left: Date?
    /// The tile a staged board opens with.
    private let tile: Lure?
    /// The practice a staged board is in the middle of.
    private let practice: PracticeModel?
    /// The pages something was asked on, with the answers filled in, for Back.
    @State private var askedFrom: [Page] = []
    /// The walk they've opened in the calendar, and the pages it was opened from. For as long as it's on the board it's still a part of the calendar.
    @State private var opened: (walk: Outing.ID, from: [Page])?
    /// What they're typing on the start screen. A suggestion hangs over that, and Back finds the words again.
    @State private var craving: Draft
    /// How long they'd like it to be this time, for the same reason. Nil is as long as it usually is.
    @State private var minutes: Int?
    /// The earliest they'd leave later today and tomorrow, once they've said that, and which of the two is open. It goes with the question they asked, so it's there on the way back to it, and the next one begins without.
    @State private var earliest = Earliest()
    /// The walks they've said yes to so far.
    @State private var agreed: PlansSoFar
    /// The suggestion that "What would be better?" is open for, or the plan they've called off.
    @State private var better: Outing.ID?
    /// Whether the board starts with its other side out. Only a staged one can.
    private let isTurned: Bool
    /// For a picture of a card on its way round. See `TwoSided`.
    private let stopsAt: Double?
    /// How many suggestions have been hung up, and how many have landed.
    @State private var hung = 0
    @State private var landed = 0
    /// The color of the board's other side, while that's the one facing out.
    @State private var back: UInt32?
    /// What the screen keeps for itself at the bottom, under the bar at the foot.
    @State private var line: CGFloat = 0
    /// The keyboard needs the room more than the bar at the foot does.
    @State private var isTyping = false
    /// A board that takes the whole screen has said so. See `AloneKey`.
    @State private var isAlone = false
    @State private var hangings = Hangings()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    private var calm: Bool { still ?? reducesMotion }
    /// See `isShort` in the environment. The keyboard takes from the height and gives to the safe area, so nothing changes its size while somebody types.
    @State private var isShort = false

    init(model: StallModel, still: Bool? = nil, pages: [Page] = [], at: Double? = nil, asksBetter: Bool = false, isTurned: Bool = false, stopsAt: Double? = nil, craving: Draft = Draft(), tile: Lure? = nil, practice: PracticeModel? = nil) {
        _isOpening = State(initialValue: pages.isEmpty && at == nil && Opening.isDue(model))
        self.model = model; self.still = still; self.at = at; self.isTurned = isTurned; self.stopsAt = stopsAt; _pages = State(initialValue: pages); _craving = State(initialValue: craving); _agreed = State(initialValue: PlansSoFar(model.stall)); _better = State(initialValue: asksBetter ? model.stall.current?.id : nil)
        _step = State(initialValue: Setup.goesOn(model.stall, way: model.comesIn, picks: model.hasPicks, extras: model.hasExtras)); self.tile = tile; self.practice = practice
    }

    /// The board that's up, with the bar at its foot.
    private var stage: some View {
        ZStack {
            if let at, case .offer = model.stall.phase { LookingScreen(model: model, stepBack: {}).environment(\.hasBar, true).id("under \(at)") }
            showing
                .environment(\.hasBar, hasBar).environment(\.hasTabs, hasTabs)
                .environment(\.goHome, toHome)
                // Each board gets as much less room as the bar at its foot takes, so it covers nothing. A board that's on its way out keeps the room it had.
                .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: showsTabs ? Tabs.room(above: line) : 0) }
                .id(hangings.id(for: name))
                .transition(.hung(calm: calm))
                .modifier(Hung(at: isOffer ? at : nil))
        }
        // News about an order or a table takes the board by itself, right where a finger may be on its way to "I'm there". A price would be under it then.
        // So does weather that's turned on a plan.
        // And so does a friend who asks.
        .steady(model.matter).steady(model.stall.hasTurned).steady(between)
        // The plan is right under the last look, and once the yes is there "Leave now" is where it was. A second tap on it does nothing.
        .steady(model.stall.run?.isWanted == true)
        // Whoever had something waiting is asked how it was after the counter, so that's where SWEET! is felt then.
        .feels(.sweet, on: model.stall.run?.hasIt) { _, has in has == true }
        .overlay(alignment: .bottom) { if showsTabs { tabs.transition(.fade) } }
        .animation(.quick, value: showsTabs)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { if !isTyping { line = $0 } }
        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { _ in isTyping = true }
        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidEndEditingNotification)) { _ in isTyping = false }
        .onPreferenceChange(AloneKey.self) { [$isAlone] in $isAlone.wrappedValue = $0 }
    }

    var body: some View {
        stage
        // The new board's color, for the last few points before it settles. It can't go in the stack, where it would cover the board that's leaving.
        .background { Color(hex: ground).ignoresSafeArea() }
        .overlay { if isOpening { Opening(model: model) { isOpening = false } } }
        // Whoever comes for something, from a notification or a friend's link, gets that at once.
        .onChange(of: pages) { if !$1.isEmpty { isOpening = false } }
        .onChange(of: scenePhase) {
            if $1 == .background { left = model.now } else if let since = left { left = nil; if comesBack(after: model.now.timeIntervalSince(since)) { isOpening = true } }
        }
        .animation(calm ? .easeInOut(duration: 0.25) : .turn, value: name)
        .onChange(of: inFront, initial: true) {
            areLabelsUp = $1 == .newLabels; if $0 == .friends, $1 != .friends { model.friends?.closeLink() }
            // The seconds they take to say when are good for looking. Going back stops it.
            switch $1 { case .when(let what, _)?: model.lookEarly(for: what); default: model.stopEarly() }
        }
        .onPreferenceChange(GroundKey.self) { [$back] in $back.wrappedValue = $0 }
        .preferredColorScheme(Paint.isLight(back ?? ground) ? .light : .dark)
        // Once a suggestion is gone, so is the question about it. If it comes back, they want it after all. Whoever signs in for better ones, or doesn't, is back at the question.
        .onChange(of: name) { if $1 != "sign", !isForBetterPlans { better = nil } }
        .task(id: scenePhase) { if scenePhase == .active { await model.wake(); await model.keepAnEyeOnIt() } else if scenePhase == .background { model.rest() } }
        .task(id: model.stall.isWithFriend) { if model.stall.isWithFriend { await model.friends?.looksForAny() } }
        .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)) { _ in model.degrees = .phone }
        // Whoever opens the app at the counter gets what to say there, whichever page they'd left open.
        .onChange(of: model.wantsTheCounter, initial: true) { if $1 { model.wantsTheCounter = false; pages = [] } }
        // A suggestion that was found just now lands with a tap in the hand. One that was up already doesn't.
        .onChange(of: name) { old, new in if old == "looking", new == "sign" { hung += 1 } }
        // A yes to something new answers what they were in the mood for. A plan that was there before and only comes back answers nothing.
        .onChange(of: model.stall.agreed) { if agreed.hasNew(in: model.stall) { craving = Draft(); minutes = nil } }
        // Whichever board they've said it on.
        .onChange(of: model.stall.ask?.when) { if let when = $1 { earliest.takes(when) } }
        // What they've just set for every walk goes for this one too.
        .onChange(of: model.stall.rules.longestWalk) { minutes = nil }
        // What a friend has asked, tapped on a notification.
        .onChange(of: model.opens, initial: true) { if let id = $1 { model.opens = nil; model.stopReplacing(); pages = [.along(id)] } }
        // A guest has tapped what a friend asked, and that takes an account. Once they've signed in it's opened, see `StallModel.opened(by:)`.
        .onChange(of: model.asksToSignIn, initial: true) { if $1 { model.asksToSignIn = false; model.stopReplacing(); pages = [.signIn(.friends)] } }
        // They've signed in, and a friend's link was what they came with.
        .onChange(of: model.friends != nil, initial: true) { if $1, let link = model.invitation { model.invitation = nil; befriend(link) } }
        // "Another time", tapped under a notification.
        .onChange(of: model.wants, initial: true) { if let what = $1 { model.wants = nil; model.stopReplacing(); earliest = Earliest(); pages = [.when(what)] } }
        // The first opening of a day starts with a suggestion. Whoever left another page open finds that, and the suggestion behind it.
        .onChange(of: model.greets) { if pages == [.start] { pages = [] } }
        // A plan is up and still, and iOS hasn't been asked. What there would be has a board of its own.
        .onChange(of: model.offersReminders) { if $1, pages.isEmpty { pages = [.remindMe] } }
        // The app was closed on that question the last time. Right after a walk it's Done that leads there.
        .onChange(of: model.asksAboutHealth, initial: true) { if $1, pages.isEmpty { pages = [.toHealth] } }
        // A word about walks that were planned for them.
        .onChange(of: model.wantsPlans, initial: true) { if $1 { model.wantsPlans = false; model.stopReplacing(); pages = [.planned] } }
        .task(id: hung) {
            guard hung > 0, (try? await Task.sleep(for: .seconds(calm ? 0.25 : Moment.hung.lasts))) != nil, isOffer else { return }
            landed = hung
        }
        .feels(.hung, on: landed)
        // The two things that can be opened from outside. Neither changes anything by itself: what's there is only a page about it.
        .onOpenURL { if Stall.isPractice($0) { pages = [.practice] } else { befriend($0) }; model.comesForThis() }
        .onGeometryChange(for: Bool.self) { $0.size.height + $0.safeAreaInsets.top + $0.safeAreaInsets.bottom < 700 } action: { isShort = $0 }
        .environment(\.isOpening, isOpening)
        .environment(\.isShort, isShort).environment(\.pages, going).environment(\.openPlan, open).environment(\.startIn, startIn).environment(\.calm, calm).environment(\.at, at).environment(\.stopsAt, stopsAt).environment(\.hasFriends, model.circle != nil)
    }

    /// The board itself or one of the four parts, with nothing opened from it.
    private var isAtTheFront: Bool {
        switch pages.last { case nil: true; case .start?, .friends?, .you?, .settings?: pages.count == 1; default: false }
    }
    /// Whoever was in the middle of something finds it the way they left it.
    private func comesBack(after seconds: Double) -> Bool {
        isAtTheFront && at == nil && !isNew && !isTyping && better == nil && Footsteps.play(afterBeingAway: seconds) && Opening.isDue(model)
    }

    // MARK: Pages

    /// A friend's link has opened the app, from a message or from the page it leads to. Their friends' board says who it's from, and nobody hears anything before they've said yes. In a copy without friends it's nothing.
    private func befriend(_ link: URL) {
        guard model.circle != nil, Friends.isLink(link) else { return }
        pages = [.friends]
        // A guest signs in first, on that same page, and nothing has to be looked for again after that.
        guard let book = model.friends else { model.invitation = link; return }
        Task { await book.open(link); if let who = book.friends?.from, book.friends?.friend(who) != nil, pages == [.friends] { pages.append(.friend(who)) } }
    }
    /// New labels come up over wherever they'd have gone next, and that's where they go from there.
    private var inFront: Page? { model.newLabels.isEmpty ? pages.last : .newLabels }
    /// Once they're up, going anywhere else means they've been seen.
    private var going: Binding<[Page]> { Binding { areLabelsUp ? [.newLabels] + pages : pages } set: { pages = $0.filter { $0 != .newLabels }; if areLabelsUp { model.sawLabels() } } }
    @ViewBuilder private var showing: some View {
        if let page = inFront { front(page).environment(\.goBack, goBack(from: page)) } else { board.environment(\.goBack, fromAPlan) }
    }
    @ViewBuilder private func front(_ page: Page) -> some View {
        switch page {
        case .start: StartScreen(model: model, draft: $craving, minutes: $minutes, ask: when)
        case .startIn(let gap): StartScreen(model: model, draft: $craving, minutes: $minutes, gap: gap, ask: when)
        case .when(let what, let changes): WhenScreen(model: model, what: what, changes: changes, earliest: $earliest, ask: ask)
        case .mood(let first, let most): MoodScreen(model: model, first: first, minutes: most, ask: when)
        case .friends, .people, .friend, .letGo, .addFriend, .me: if let book = model.friends { FriendPages(page: page, book: book, model: model) } else if model.circle != nil, let account = model.account { SignInBoard(why: .friends, book: account, model: model, stay: noFriends) }
        case .along(let id): AlongScreen(id: id, model: model)
        case .bring: BringPage(model: model)
        case .you: YouPage(model: model)
        case .editMe: EditMePage(model: model)
        case .settings: SettingsPage(model: model)
        case .calendar(let day): CalendarPage(model: model, on: day)
        case .walks: WalksPage(model: model)
        case .planned: PlannedPage(model: model)
        case .rhythm: RhythmPage(model: model)
        case .yesToAll: YesToAll(model: model)
        case .plus: PlusBoard(model: model)
        case .goals: GoalsPage(model: model)
        case .limits: LimitsPage(model: model)
        case .privacy: KnowsPage(model: model)
        case .receipt: ReceiptPage(model: model)
        case .errands: ErrandsPage(model: model)
        case .places: PlacesPage(model: model)
        case .wishes: WishesPage(model: model)
        case .place(let id): PlacePage(id: id, model: model)
        case .joys: GetsYouOut(model: model, tile: tile)
        case .insteadOf: InsteadPage(model: model)
        case .never: NeverPage(model: model)
        case .helper: HelperPage(model: model)
        case .budget: BudgetPage(model: model)
        case .advance: LetItOrder(model: model)
        case .hold: HoldPage(model: model)
        case .lastLook: LastLookBoard(model: model).environment(\.paint, .page)
        case .call: if let call = model.call { CallThem(model: model, call: call).environment(\.paint, .page) }
        case .labels: LabelsPage(model: model)
        case .newLabels: NewLabelsPage(model: model)
        case .remindMe: RemindMeBoard(model: model) { _ = pages.popLast() }
        case .toHealth: ToHealthBoard(model: model) { pages.removeAll { $0 == .toHealth } }
        case .picks: BetterPicksPage(model: model)
        case .gets: WhatItGets(model: model)
        case .walked: WalkedPage(model: model)
        case .healthHelp: HealthHelpPage(model: model)
        case .coach: MeetCoach(model: model)
        case .coachKeeps: CoachKeeps(model: model)
        case .share(let id, let toFriends): ShareScreen(model: model, id: id, toFriends: toFriends)
        case .wish(let id): WishPage(id: id, model: model, go: when)
        case .label(let kind): LabelPage(kind: kind, model: model)
        case .pickATime: PickATime(model: model).environment(\.paint, .page)
        case .practice: PracticeScreen(model: model, practice: practice)
        case .account: if let book = model.account { AccountPage(book: book, model: model) }
        case .deleteAccount: if let book = model.account { DeletePage(book: book, model: model) }
        // Whoever has signed in is back where they were, with everything on it as it was.
        case .signIn(let why): if let book = model.account { SignInBoard(why: why, book: book, model: model, done: { _ = pages.popLast() }, stay: { _ = pages.popLast() }) }
        case .stored: StoredPage(model: model)
        }
    }
    /// Somebody new whom a friend's link has brought here still has the first screens to go back to. For everybody else the bar at the foot is the way on.
    private var noFriends: (@MainActor () -> Void)? {
        guard model.stall.isNew else { return nil }
        return { model.invitation = nil; pages = [] }
    }
    /// The parts of the app have nothing before them, unless somebody came to one from another. And a new label says where to go by itself.
    private func goBack(from page: Page) -> (@MainActor () -> Void)? {
        switch page {
        case .newLabels, .remindMe, .toHealth: return nil
        case .friends, .you, .settings: if pages.count <= 1 { return nil }
        // The card with the walk that's next leads to the same board. A suggestion that's still up has no card, and neither has a plan for later on, so there it's the way back.
        case .start: if model.stall.isNextUp { return nil }
        default: break
        }
        return { _ = pages.popLast() }
    }

    /// A yes is no dead end either. The way back from a plan is to the start board, and the plan stays as it is, on its card there. One that was opened in the calendar leads back to the day it's on.
    private var fromAPlan: (@MainActor () -> Void)? {
        guard case .going = model.stall.phase, model.matter == nil, between == nil else { return nil }
        return { let from = openedFrom ?? [.start]; opened = nil; pages = from }
    }
    private var openedFrom: [Page]? { if case .going(let o) = model.stall.phase, let opened, opened.walk == o.id { opened.from } else { nil } }
    /// One of the planned walks goes up, from its card in the calendar or on the list of what's planned. Back finds the day that was open there.
    private func open(_ walk: Outing.ID, on day: Date?) {
        guard model.show(walk) else { return }
        var from = pages; if let day, case .calendar? = from.last { from[from.count - 1] = .calendar(on: day) }
        opened = (walk, from); going.wrappedValue = []
    }
    /// A gap in their day opens the two ways in, for that gap. Back finds the day it's on.
    private func startIn(_ gap: OneDay.Open) {
        var from = going.wrappedValue; if case .calendar? = from.last { from[from.count - 1] = .calendar(on: gap.leave.lowerBound) }
        going.wrappedValue = from + [.startIn(gap)]
    }

    // MARK: The bar at the foot

    private var tabs: some View {
        Tabs(here: part) { tab in
            // The four parts are always there, so going to one is no news. Nothing slides or fades: it's just there.
            var atOnce = Transaction(); atOnce.disablesAnimations = true
            withTransaction(atOnce) {
                model.stopReplacing()
                switch tab {
                case .home: goHome()
                case .friends: going.wrappedValue = [.friends]
                case .profile: going.wrappedValue = [.you]
                case .settings: going.wrappedValue = [.settings]
                }
            }
        }
        .environment(\.paint, Paint.of(board: back ?? ground)).environment(\.hasFriends, model.circle != nil)
        // A yes turns the two colors round on the same board. With Reduce Motion that's a fade, and a bar that changed at once was dark on dark until the board had caught up.
        .transaction(value: back ?? ground) { if calm { $0.animation = .easeInOut(duration: 0.25) } }
    }
    /// The first page says which part of the app this is, and what's opened from the start is a part of its own. Under a walk that was opened from a list it's the part that list is in.
    private var part: Tabs.Tab {
        let here = Tabs.Tab(under: pages.first { $0 != .start })
        return here == .home ? Tabs.Tab(under: openedFrom?.first { $0 != .start }) : here
    }
    /// The mark leads home, but on the first screens there's no home yet.
    private var toHome: (@MainActor () -> Void)? { isNew && pages.isEmpty ? nil : goHome }
    private var showsTabs: Bool { hasTabs && !isTyping }
    /// Everywhere but on the first screens, during a walk, and where somebody is asked something: that has its own ways out.
    private var hasTabs: Bool {
        guard !isAlone, !(isNew && pages.isEmpty) else { return false }
        switch inFront {
        case .gets? where model.asksFirst || isNew: return false
        case .stored? where isNew, .coach? where isNew: return false
        case .deleteAccount?, .along?, .remindMe?, .toHealth?, .letGo?, .lastLook?, .call?, .advance?, .yesToAll?, .plus?: return false
        case .some: return true
        case nil: break
        }
        guard model.matter == nil, between == nil else { return false }
        return switch model.stall.phase { case .walking, .paid, .asking: false; default: true }
    }
    /// Home and the logo both lead to the start board. A plan never takes its place: that's a line over the question. A suggestion that's still up is one step back from there.
    private func goHome() {
        let wasOnLabels = areLabelsUp; model.sawLabels(); opened = nil
        // What comes after the labels comes before home.
        if wasOnLabels, pages == [.toHealth] { return }
        model.stopReplacing()
        guard pages.isEmpty else { pages = switch model.stall.phase { case .offer, .going: [.start]; case .closed where model.stall.plan != nil: [.start]; default: [] }; return }
        // What's under it is today's board, and there's a line there for what can wait.
        if let between { return model.decideLater(between) }
        switch model.stall.phase {
        // The weather's in the way of a plan, and the plan is still there.
        case .closed where model.stall.plan != nil: pages = [.start]
        case .closed(.finished): model.passNext()
        case .looking, .closed: model.leave()
        case .offer, .going: pages = [.start]
        case .empty, .walking, .paid, .asking: break
        }
    }
    /// What they'd like is the first half of it. All of it goes on to When, and nothing but that board can start a look.
    private func when(_ what: Ask.What) {
        // Whoever began with a gap in their day has said when.
        if case .startIn(let gap)? = pages.last { return start(what, in: gap) }
        // Whoever goes back finds what they'd filled in.
        if case .mood? = pages.last, let draft = Draft(what) { pages[pages.count - 1] = .mood(draft, within: what.minutes) }
        earliest = Earliest(); pages.append(.when(what))
    }
    /// What they've typed after "Something else", or after a change of plan. It's for the time they've said already, and only whoever never said one is asked.
    private func rather(_ what: Ask.What) { if let instead = model.stall.instead(what, now: model.now, calendar: model.calendar) { ask(instead) } else { self.when(what) } }
    private func asksBetter(than o: Outing?) -> Binding<Bool> { Binding { o != nil && better == o?.id } set: { better = $0 ? o?.id : nil } }
    /// And then it looks, with nothing asked in between.
    private func ask(_ what: Ask) { ask(what, in: nil) }
    /// The same for a gap they've tapped, which is an answer to when.
    private func start(_ what: Ask.What, in gap: OneDay.Open) { if let whole = gap.ask(for: what) { ask(whole, in: gap) } }
    private func ask(_ what: Ask, in gap: OneDay.Open?) {
        var asked = pages
        if case .when(_, let changes)? = asked.last { asked[asked.count - 1] = .when(what.what, changes: changes) }
        look(for: what, in: gap, askedOn: asked)
    }
    private func look(for what: Ask, in gap: OneDay.Open?, askedOn: [Page]) {
        // A gap in their day is neither right now nor tomorrow, so Back leads to that gap, and from there to the day it's on.
        askedFrom = askedOn.filter { switch $0 { case .when, .mood, .startIn, .calendar: true; default: false } }
        Task { pages = []; await model.look(for: what, in: gap) }
    }
    /// Back to when, with what this was for still filled in, and what they'd typed one step behind that. The one that went up by itself was asked nowhere.
    private func reask() {
        let asked: [Page] = model.stall.ask.map { askedFrom.isEmpty ? [.when($0.what)] : askedFrom } ?? []; askedFrom = []
        model.leave(); pages = overTheStart(asked)
    }
    /// Whatever they were asked lies over the start board. While there's a plan that's a page of its own, and without that Back would lead to the plan, with their words nowhere in sight.
    private func overTheStart(_ asked: [Page]) -> [Page] { asked.isEmpty || model.stall.plan == nil ? asked : [.start] + asked }
    /// One step back from a suggestion or from looking for one: out of the question that's open, to the ones that were up before, or to where it was asked.
    private func stepBack() {
        if case .offer(let o) = model.stall.phase, better == o.id { better = nil; return }
        better = nil
        if model.stall.canGoBack { Task { await model.back() } } else if !model.backToThePlan() { reask() }
    }

    // MARK: Today's board

    @ViewBuilder private var board: some View {
        // All four stages have to share one line here. Given a line each, SwiftUI would build a new board every time and nothing could move.
        if let matter = model.matter, let outing = model.inQuestion { MatterScreen(matter: matter, outing: outing, model: model) } else if let between { BetweenFriends(between: between, model: model) } else if let (outing, stage) = sign { Turning(outing: outing, stage: stage, model: model, asksBetter: asksBetter(than: outing), rather: rather, isTurned: isTurned, stepBack: stepBack) } else {
            switch model.stall.phase {
            case .closed(let why) where !isAtStart: ClosedScreen(why: why, model: model, reask: reask, notThis: model.stall.notThis, asksBetter: asksBetter(than: model.stall.notThis), rather: rather) { page in if page == .you { pages = [page] } else { model.leave(); pages = overTheStart([page]) } }
            case .looking: LookingScreen(model: model, stepBack: stepBack)
            case .asking: Asking(model: model, tile: tile)
            default: if isNew { Welcome(model: model, step: $step, tile: tile) } else { StartScreen(model: model, draft: $craving, minutes: $minutes, ask: when) }
            }
        }
    }
    private var sign: (Outing, SignScreen.Stage)? {
        switch model.stall.phase {
        case .offer(let o): (model.named(o), .offer)
        case .going(let o): (o, .going)
        case .walking(let o, let since): (o, .walking(since: since))
        case .paid(let o): (o, .paid)
        case .empty, .looking, .asking, .closed: nil
        }
    }
    /// Something between friends that takes the board by itself. It never comes in over a page, over words they're typing, or in the middle of the first screens.
    private var between: StallModel.Between? { pages.isEmpty && craving.isBlank && !(isAtStart && isNew && step != .hello) ? model.between : nil }
    private var isOffer: Bool { if case .offer = model.stall.phase { pages.isEmpty } else { false } }
    /// After a walk the next one has a board to itself, for as long as they haven't said anything about it.
    private var isAtStart: Bool { switch model.stall.phase { case .closed(.finished): model.next == nil; case .empty, .closed(.quiet): true; default: false } }
    private var isNew: Bool { model.stall.isNew }
    private var isForBetterPlans: Bool { if case .signIn(.plans)? = pages.first { true } else { false } }
    /// A suggestion keeps its board from offer to finish, so the rays can move from one to the next, and while another takes its place.
    private var name: String {
        if let page = inFront { return "page \(page)" }
        if model.matter == nil, let between { return "between \(between)" }
        // A question about two walks can come up while nothing else is.
        if let matter = model.matter { return "matter \(matter)" }
        if isAtStart { return isNew ? "welcome" : "start" }
        return switch model.stall.phase {
        case .looking: "looking"
        case .offer, .going, .walking, .paid: "sign"
        case .asking: "asking"
        case .closed(let why): "closed \(why)"
        case .empty: "start"
        }
    }
    /// Nothing to press at the top on the first screens, during a walk, when the phone should be away, or while you're asked something.
    private var hasBar: Bool {
        if !pages.isEmpty { return true }
        // On the walk that's only the way back to it, and a new price or something to pay is a question.
        if let matter = model.matter { return ![.snag(.changed), .pay(.asking), .pay(.unpaid), .counter].contains(matter) }
        if between != nil { return !isNew }
        return switch model.stall.phase { case .walking, .paid, .asking: false; default: !(isAtStart && isNew) }
    }
    private var ground: UInt32 {
        // Every page is plum but the one that deletes everything.
        switch inFront {
        case .deleteAccount?: return DeletePage.paint.ground
        case .some: return Paint.page.ground
        case nil: break
        }
        if model.matter != nil, model.inQuestion != nil { return MatterScreen.paint.ground }
        if between != nil { return BetweenFriends.paint.ground }
        return switch model.stall.phase {
        case .offer: ResultsScreen.paint.ground
        case .going(let o): SignScreen.paint(at: .going, of: o).ground
        case .paid(let o): SignScreen.paint(at: .paid, of: o).ground
        default: isAtStart && isNew ? Welcome.paint(for: step).ground : Paint.page.ground
        }
    }
}

/// Something about the plan that can't wait, on a board of its own.
struct MatterScreen: View {
    let matter: StallModel.Matter, outing: Outing, model: StallModel
    var body: some View {
        switch matter {
        case .told(let page): DidYou(page: page, outing: outing, model: model)
        case .drop(let page): OnlyThey(page: page, outing: outing, model: model)
        case .change: ChangePlan(outing: outing, model: model)
        case .seat: if let run = model.run(for: outing) { GiveUpSeat(run: run, model: model) }
        case .tells(let ids): CountsOnIt(ids: ids, model: model)
        case .either: if let torn = model.torn { TwoAtOnce(torn: torn, model: model) }
        case .cancel: if let run = model.run(for: outing) { SnagScreen(snag: nil, run: run, model: model) }
        case .snag(let snag): if let run = model.stall.run { SnagScreen(snag: snag, run: run, model: model) }
        case .pay(let state): if let run = model.stall.run { PayScreen(state: state, run: run, outing: outing, model: model) }
        case .counter: if let run = model.stall.run { CounterBoard(run: run, outing: outing, model: model).environment(\.paint, .page) }
        }
    }
    static let paint = Paint.page
}

/// Something between friends, on a board of its own.
struct BetweenFriends: View {
    let between: StallModel.Between, model: StallModel
    var body: some View { switch between { case .untold(let loose): UntoldScreen(loose: loose, model: model); case .asked(let id): AlongScreen(id: id, model: model) } }
    static let paint = Paint.page
}

/// A board that's still on its way up, for a picture of it.
private struct Hung: ViewModifier {
    let at: Double?
    func body(content: Content) -> some View {
        let left = 1 - (at.map(Moment.eased) ?? 1)
        content.visualEffect { board, space in board.offset(y: (space.size.height + space.safeAreaInsets.top + space.safeAreaInsets.bottom) * left) }
    }
}
