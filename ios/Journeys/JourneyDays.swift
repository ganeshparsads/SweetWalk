import Foundation

/// When, the way there and back, the weather and their calendar.
extension Journey {
    // MARK: How far and what for

    /// The three about how far and what for. They share one line in `go`, which can only wait in so many places.
    @MainActor func bothHalves(_ i: some Hands) async throws { if self == .oneQuestion { try await oneQuestion(i) } else if self == .theNextBest { try await theNextBest(i) } else { try await fillsIn(i) } }

    /// "What if I want to go on a 120 minute bike ride to see a view?" How far, how they go and what for are one question with one button. Before they tap it says what it'll look for, and all of it goes on from there to the suggestions and back.
    @MainActor func oneQuestion(_ i: some Hands) async throws {
        let mood = "What you're in the mood for", far = "Minutes to get there"
        try await i.open("start"); try await i.never("Fill in one or both"); try await i.see("25 minutes each way, Your usual"); try await i.see("Somewhere good, up to 25 minutes"); try await onlyOne(goes: "Find a walk", i); try await i.picture("330-one-question")
        try await i.tap("Bike"); try await i.see("Somewhere good, up to 25 minutes by bike")
        // The slider ends where My kind of walk does, so whoever rides that far says it there.
        try await i.tap("Settings"); try await i.tap(beginning: "My kind of biking"); try await i.set("Most minutes to get there", to: "120"); try await i.tap("Back"); try await i.tap("Home"); try await i.see("120 minutes each way, Your usual"); try await i.see("Bike", filled: true)
        try await i.set(far, to: "90"); try await i.see("Somewhere good, up to 90 minutes by bike"); try await i.never("Your usual"); try await i.write("a park", in: mood); try await i.tap("Close"); try await i.see("A park, up to 90 minutes by bike"); try await onlyOne(goes: "Find a park", i); try await i.picture("331-both-halves")
        try await i.goLooking(); try await i.see("When?"); try await i.see("I'm in the mood for"); try await i.see("A park"); try await i.see("Up to 90 minutes by bike"); try await i.miss(far); try await atMost(3, i); try await i.picture("332-when-for-both")
        try await forTomorrow(i); try await i.see("A park, up to 90 minutes by bike, \(Self.fromEight)"); try await i.see("I'll go"); try await i.see("minutes by bike"); try await i.picture("333-both-found")
        // Something else instead is as far as they've said already.
        try await notThese(i); try await i.write(" with a pond", in: mood); try await i.see("A park with a pond, up to 90 minutes by bike"); try await onlyOne(goes: "Find a park with a pond", i); try await i.picture("334-something-else"); try await i.goLooking(); try await i.see("A park with a pond, up to 90 minutes by bike, \(Self.fromEight)"); try await i.see("I'll go")
        // The words at the top lead to when, and there both can be changed.
        try await i.tap("A park with a pond, up to 90 minutes by bike, \(Self.fromEight)"); try await i.see("When?"); try await i.see("90 minutes each way"); try await i.set(far, to: "60"); try await i.see("Up to 60 minutes by bike"); try await i.picture("335-change-both"); try await forTomorrow(i); try await i.see("A park with a pond, up to 60 minutes by bike, \(Self.fromEight)"); try await i.see("I'll go")
        // And two steps back both are still filled in.
        try await i.open("start"); try await i.set(far, to: "20"); try await i.write("a park", in: mood); try await i.goLooking(); try await forTomorrow(i); try await i.see("A park, up to 20 minutes, \(Self.fromEight)"); try await i.see("I'll go"); try await i.tap("Back"); try await i.see("When?"); try await i.see("Up to 20 minutes"); try await i.tap("Back"); try await i.miss("Right now"); try await i.see("A park, up to 20 minutes"); try await i.see("20 minutes each way")
    }
    /// One button goes looking, and it isn't on either of the cards.
    @MainActor private func onlyOne(goes name: String, _ i: some Hands) async throws {
        let all = try await i.buttons().filter { $0.hasPrefix("Find ") || $0 == "Get me moving" || $0 == "arrow.right" }; if all != [name] { throw Missed("One button should go, and there's \(all)") }
    }
    /// Kite Hill is within twenty minutes and Heron Park isn't quite. Both are up, and so is something else. Whatever isn't all they asked for says which half it gives up.
    @MainActor func theNextBest(_ i: some Hands) async throws {
        try await i.open("start", "-way", "foot"); try await i.set("Minutes to get there", to: "20"); try await i.write("a park", in: "What you're in the mood for"); try await i.goLooking(); try await forTomorrow(i); try await i.see("A park, up to 20 minutes, \(Self.fromEight)"); try await i.see("Kite Hill"); try await i.see("I'll go"); try await i.never("the next best thing")
        func turn(to place: String, _ says: String) async throws { guard let dot = try await i.buttons().first(where: { Self.isDot($0) && $0.hasSuffix(place) }) else { throw Missed("No dot for \(place)") }; try await i.tap(dot); try await i.see(dot, filled: true); try await i.see(says) }
        try await turn(to: "Heron Park", "4 minutes farther."); try await i.picture("336-a-little-farther"); try await turn(to: "Corner Market", "Not a park, but within 20 minutes."); try await i.picture("337-something-else-as-close")
    }
    /// Something from their list goes into the field, and nothing goes looking yet. Another tap takes it out again.
    @MainActor func fillsIn(_ i: some Hands) async throws {
        try await i.open("start"); try await i.pick("Dumplings"); try await i.see("Find dumplings"); try await i.see("Dumplings, up to 15 minutes"); try await i.never("When?"); try await i.never("Something to do"); try await i.picture("338-from-their-list")
        try await i.tap("Clear what you want"); try await i.see("Find a walk"); try await i.see("Somewhere good, up to 25 minutes"); try await i.never("When?")
        // What they type is the one on their list too, if it's there.
        try await i.write("dumplings", in: "What you're in the mood for"); try await i.goLooking(); try await i.see("When?")
        // The three for somebody without a list do the same. Once the field is cleared they're all there again, and one takes the place of the other.
        try await i.open("bare"); for (name, says) in [("Good coffee", "Find good coffee"), ("Live music", "Find live music"), ("Somewhere new", "Find somewhere new")] {
            if name != "Good coffee" { try await i.tap("What you're in the mood for"); try await i.miss(name); try await i.tap("Clear what you want"); try await i.tap(beginning: name + ", ") } else { try await i.pick(name) }; try await i.see(says)
        }
        try await i.never("When?"); try await i.never("Something to do"); try await i.picture("339-from-the-three"); try await i.tap("Clear what you want"); try await i.see("Find a walk"); try await i.see("Somewhere good, up to 25 minutes")
        // What they type is said in their words from there on, whatever a map is asked for.
        try await i.write("live music", in: "What you're in the mood for"); try await i.goLooking(); try await i.see("When?"); try await i.see("Live music"); try await i.never("A small stage"); try await i.picture("340-in-their-words"); try await i.tap("Back"); try await i.see("Live music, up to 25 minutes")
    }

    // MARK: When

    /// What, when, and only then does it look. What they picked fills the board, and under it are right now and two buttons with nothing on them but their words.
    @MainActor func threeSteps(_ i: some Hands) async throws {
        try await i.open("start"); try await i.see("Or tell me what you want"); try await i.never("When?"); try await i.never("Right now"); try await i.goLooking()
        try await i.see("When?"); try await i.see("25 minutes to get there"); try await i.see("Right now. Leave in a minute."); try await i.see("Later today"); try await i.see("Tomorrow"); try await i.never("Later today. "); try await i.never(Self.tomorrow); try await i.never("at the earliest"); try await i.never("Room for a walk"); try await i.miss("I'll go"); try await atMost(3, i); try await i.miss("Minutes to get there"); try await i.picture("180-when-to-move")
        // One tap opens one of them where it is, with the earliest they'd leave on a slider. What that means is under it. Opening the other closes it.
        try await i.tap("Later today"); try await i.see("Later today. "); try await i.see("at the earliest"); try await i.see("Leave between"); try await i.see("Later today, the earliest"); try await i.never(Self.tomorrow); try await i.miss("I'll go"); try await i.picture("372-later-today-open")
        try await i.tap("Tomorrow"); try await i.see("Tomorrow. \(Self.eight) at the earliest. Leave between"); try await i.never("Later today. "); try await i.see("Later today"); try await i.miss("I'll go"); try await i.picture("373-tomorrow-open")
        try await forTomorrow(i); try await i.see("Up to 25 minutes, \(Self.fromEight)"); try await saysTheDayOnce(i); try within(4, i); try await i.picture("189-tomorrow-from-eight")
        // The same for something they've named, by whatever it's called.
        try await i.open("start"); try await i.pick("Dumplings"); try await i.goLooking(); try await i.see("When?"); try await i.see("Dumplings"); try await i.see("I'm in the mood for"); try await atMost(3, i); try await i.picture("181-when-for-dumplings")
        try await i.tap(beginning: "Right now"); try await i.see("Dumplings, right now"); try await i.see("Let's go"); try await i.miss("I'll go"); try within(4, i); try await i.tap("Let's go"); try await i.see("Phone away")
    }
    /// However they get to say what they'd like, the next board asks when, and nothing's been looked for.
    @MainActor func everyWayIn(_ i: some Hands) async throws {
        // The board they come from is on its way out for a moment, and what's read there doesn't count.
        func asked(_ what: String) async throws { try await i.see("When?"); try await i.miss("Minutes to get there"); try await i.miss("Find "); try await i.see(what); try await i.see("Right now"); try await i.miss("I'll go"); try await i.miss("Let's go") }
        for minutes in ["10", "15", "25"] { try await i.open("start"); try await i.set("Minutes to get there", to: minutes); try await i.goLooking(); try await asked("\(minutes) minutes to get there") }
        try await i.open("start"); try await i.goLooking(); try await asked("25 minutes to get there"); try await i.tap("Back"); try await i.miss("Maya"); try await i.flip("With a friend"); try await i.pick("Maya"); try await i.goLooking(); try await asked("Maya")
        try await i.open("start"); try await i.write("lemons", in: "What you're in the mood for"); try await i.goLooking(); try await asked("Lemons")
        for chip in ["Good coffee", "Live music", "Somewhere new"] { try await i.open("bare"); try await i.pick(chip); try await i.goLooking(); try await asked("I'm in the mood for") }
        // On the board for something else, from their list and in their own words, and for whoever asks a friend along.
        try await i.open("nearby"); try await i.tap("I'm in the mood for something else"); try await i.tap("Dumplings"); try await asked("Dumplings"); try await i.tap("Back"); try await i.see("What you're in the mood for"); try await i.goLooking(); try await asked("Dumplings")
        // What a friend asks comes up over the start, and it can wait.
        try await i.open("start", "-friends", "asked"); try await i.tap("Decide later"); try await i.tap("Friends"); try await i.tap("Find a walk with Priya"); try await i.goLooking(); try await asked("Priya")
        // Over a plan it's the same, and the plan stays what it is.
        try await i.open("going"); try await i.tap("Sweet Walk"); try await i.pick("Dumplings"); try await i.goLooking(); try await asked("Dumplings"); try await i.never("takes the place of"); try await i.tap("Back"); try await i.tap(beginning: "Corner Market"); try await i.see("Leave at 12:30")
        // Two steps back from a suggestion it's the same board again, with their words and their minutes still on it. The plan that comes back is an old one, and no answer to them.
        try await i.open("going"); try await i.tap("Sweet Walk"); try await i.set("Minutes to get there", to: "20"); try await i.write("a park", in: "What you're in the mood for"); try await i.goLooking(); try await forTomorrow(i); try await i.see("I'll go")
        try await i.tap("Back"); try await i.see("When?"); try await i.tap("Back"); try await i.miss("Right now"); try await i.see("Get me moving"); try await i.see("A park"); try await i.see("20 minutes each way"); try await i.see("Corner Market"); try await i.picture("307-still-in-the-mood")
    }
    /// In the afternoon it's still later today, and once it's open it says what the evening is like before anybody goes looking.
    @MainActor func thisEvening(_ i: some Hands) async throws {
        try await i.open("wet-evening"); try await i.goLooking(); try await opens("Later today", i); try await i.see("Leave between"); try await i.see("Rain from"); try await i.never("Tonight"); try await i.picture("182-rain-from-six")
        try await later(i); try await i.see("Up to 25 minutes, today from "); try await i.see("I'll go"); try await i.miss("I'll go tomorrow")
        try await i.open("wet-evening"); try await i.write("Dumplings"); try await i.goLooking(); try await later(i); try await i.see("Dumplings, today from "); try await i.see("Dumplings, 18 minutes on foot"); try await i.miss("I'll go tomorrow")
        // After now comes what's left of today, and by then that's called tonight.
        try await i.open("wet-evening"); try await i.write("Dumplings"); try await i.goLooking(); try await forNow(i); try await anotherTime(i); try await i.see("Dumplings, tonight"); try await i.miss("I'll go tomorrow")
    }
    /// Seventeen past nine: dark, and past the hour they like to be home by. Nobody's offered an evening that's over. Right now is still their word, and one sentence and one tap are enough for both limits. They're lifted for this walk and no other.
    @MainActor func pastTheirHours(_ i: some Hands) async throws {
        for (what, title) in [("Find a walk", "Up to 25 minutes, right now"), ("Live music", "Live music, right now")] {
            try await i.open("late"); if what == "Live music" { try await i.write(what); try await i.goLooking() } else { try await i.tap(what) }; try await i.see("Right now"); try await i.see("Tomorrow"); try await i.never("Tonight"); try await i.never("Later today"); if what != "Live music" { try await i.picture("183-two-left") }
            try await i.tap(beginning: "Right now"); if what == "Live music" { try await i.see("Nothing fits") } else { try await i.see(title); try await i.see("I'll go tomorrow") }; try await i.see("It's dark out and you'd be home after"); try await i.miss("Let's go"); if what != "Live music" { try await i.picture("184-dark-and-late") }
            let fine = try await i.tap(beginning: "After dark and after"); guard fine.hasSuffix(" is fine") else { throw Missed("The button says \(fine)") }
            try await i.see("Let's go"); try await i.see(title); try await i.miss("After dark and after"); try await i.miss("I'll go"); if what != "Live music" { try await i.picture("185-off-after-all") }
        }
        // The next one they ask for keeps to their hours again.
        try await i.tap("Back"); try await i.see("When?"); try await i.tap(beginning: "Right now"); try await i.see("It's dark out and you'd be home after")
    }
    /// One step back from a suggestion is when, and one step back from that is what, with the words still typed.
    @MainActor func thereAndBack(_ i: some Hands) async throws {
        try await i.open("start"); try await i.write("a park", in: "What you're in the mood for"); try await i.goLooking(); try await i.see("When?"); try await i.tap("Back"); try await i.see("What you want"); try await i.see("A park"); try await i.goLooking(); try await forNow(i)
        try await i.see("A park, right now"); try await i.see("Let's go"); try await i.tap("Back"); try await i.see("When?"); try await i.see("A park"); try await forTomorrow(i); try await i.see("A park, \(Self.fromEight)"); try await saysTheDayOnce(i); try await i.tap("Back"); try await i.tap("Back"); try await i.see("What you want"); try await i.see("A park")
        // On the board for something else the words are one step behind it as well.
        try await i.open("nearby"); try await i.tap("I'm in the mood for something else"); try await i.write("a park", in: "What you're in the mood for"); try await i.goLooking(); try await forTomorrow(i); try await i.see("Nothing like that"); try await i.tap("Back"); try await i.see("When?"); try await i.tap("Back"); try await i.miss("Right now"); try await i.see("A park"); try await i.goLooking(); try await i.see("When?")
    }
    /// The words over a suggestion lead back to when, where the minutes can be changed too. "Another time" doesn't ask, it's the next time there is.
    @MainActor func changeWhen(_ i: some Hands) async throws {
        try await i.open("start"); try await i.goLooking(); try await forTomorrow(i); try await i.tap("Up to 25 minutes, \(Self.fromEight)"); try await i.see("When?"); try await i.see("25 minutes each way"); try await i.picture("186-change-when")
        try await i.set("Minutes to get there", to: "20"); try await forTomorrow(i); try await i.see("Up to 20 minutes, \(Self.fromEight)"); try await saysTheDayOnce(i)
        // Back is out of it, to what was up.
        try await i.tap("Up to 20 minutes, \(Self.fromEight)"); try await i.see("When?"); try await i.tap("Back"); try await saysTheDayOnce(i)
        // The same for something they've named. How far is on what they usually go, and says so.
        try await i.open("start"); try await i.pick("Dumplings"); try await i.goLooking(); try await i.tap(beginning: "Right now"); try await i.tap("Dumplings, right now"); try await i.see("When?"); try await i.see(" minutes each way, Your usual for this"); try await i.tap("Back"); try await i.see("Dumplings, right now")
        // After now comes what's left of today, and after that tomorrow.
        try await anotherTime(i); try await i.see("Dumplings, later today"); try await i.see("I'll go"); try await i.miss("I'll go tomorrow"); try await anotherTime(i); try await i.see("Dumplings, tomorrow"); try await i.never("When?"); try await saysTheDayOnce(i)
        try await i.open("nothing"); try await i.tap("Change how long, or when"); try await i.see("When?"); try await i.see("25 minutes each way"); try await i.tap("Back"); try await i.see("Or tell me what you want")
    }
    /// The board is up with all its times before anybody knows what the sky does. That comes in on a line of its own, and nothing moves for it.
    @MainActor func lateForecast(_ i: some Hands) async throws {
        try await i.open("start", "-sky", "late"); try await i.goLooking(); try await opens("Tomorrow", i); try await i.picture("187-no-forecast-yet"); try await i.never("Dry")
        try await i.see("Dry, "); try await i.picture("188-and-with-it")
        // Nobody has to wait for it, either.
        try await i.open("start", "-sky", "late"); try await i.goLooking(); try await forTomorrow(i); try await i.miss(Self.tomorrow)
    }
    /// The card for tomorrow, which begins with its name. What the slider on it is called goes on after that.
    static let tomorrow = "Tomorrow. ", slider = "Tomorrow, the earliest"
    /// Where their day begins, as it stands on that card.
    static var eight: String { clock(8, saysHalf: true) }
    /// When the walk that's up leaves, in minutes since midnight. A yes without a half of the day is from after noon until eight in the morning comes round, and nobody's out before that.
    @MainActor private func leaves(_ i: some Hands) async throws -> Int {
        try await i.see("I'll go"); let all = try await i.buttons()
        guard let time = all.lazy.compactMap({ $0.firstMatch(of: #/I'll go(?: tomorrow)? at (\d+)(?::(\d+))?/#) }).first, let hour = Int(time.1) else { throw Missed("No time on the yes: \(all)") }
        return (hour < 8 ? hour + 12 : hour) * 60 + (time.2.flatMap { Int($0) } ?? 0)
    }
    /// The earliest they'd leave tomorrow is on a slider. What the card says follows it, and nothing leaves before that: not the first one, not another one, and not after a look at how far.
    @MainActor func theirTime(_ i: some Hands) async throws {
        let one = Self.clock(13), said = "Up to 25 minutes, tomorrow from \(one)", card = "Tomorrow. \(Self.clock(13, saysHalf: true)) at the earliest. Leave between"
        func isAfter(_ first: Int = 13 * 60, saysDay: Bool = false) async throws { let at = try await leaves(i); if at < first { throw Missed("It leaves at \(at / 60):\(at % 60), and they said \(first / 60)") }; if saysDay { try await i.see("I'll go tomorrow at") } else { try await i.never("I'll go tomorrow") } }
        try await i.open("start"); try await i.goLooking(); try await opens("Tomorrow", i); try await i.see("Tomorrow. \(Self.eight) at the earliest"); try await opens("Tomorrow", i); try await i.set(Self.slider, to: "1 pm"); try await i.see(card); try await i.never("Tomorrow. \(Self.eight)"); try await i.picture("360-from-one")
        try await i.tap(beginning: card); try await i.see(said); try await isAfter(); try await i.picture("361-not-before-one")
        // What's closer than that is after it as well. The title says that it's closer then, and no longer which day it is, so the yes does.
        try await notThese(i); try await i.tap("Closer"); try await i.see("What's there?"); try await isAfter(saysDay: true)
        // Back finds the slider where they left it, and so does whoever wants to change it. Other minutes to get there don't make it earlier.
        try await i.open("start"); try await i.goLooking(); try await opens("Tomorrow", i); try await i.set(Self.slider, to: "1 pm"); try await i.tap(beginning: card); try await i.see(said); try await i.tap("Back"); try await i.see(card); try await i.tap(beginning: card); try await i.tap(said); try await i.see("25 minutes each way"); try await i.see(card)
        try await i.set("Minutes to get there", to: "15"); try await i.see(card); try await i.tap(beginning: card); try await i.see("Up to 15 minutes, tomorrow from \(one)"); try await isAfter()
        // The next question is a new one, and its day begins where theirs does.
        try await i.open("going"); try await i.tap("Sweet Walk"); try await i.goLooking(); try await opens("Tomorrow", i); try await i.set(Self.slider, to: "1 pm"); try await i.see(card); try await i.tap("Back"); try await i.pick("Dumplings"); try await i.goLooking(); try await opens("Tomorrow", i); try await i.see("Tomorrow. \(Self.eight)")
    }
    /// The last time there is on the slider is one for a short walk. Where nothing they'd like fits after it, the board says so and has the next day's, and something earlier tomorrow takes a tap. Where it's only the hour they want to be home by, it says that, and the tap goes past it for this once.
    @MainActor func nothingAfter(_ i: some Hands) async throws {
        try await i.open("start", "-way", "foot"); try await i.pick("Dumplings"); try await i.goLooking(); try await opens("Tomorrow", i); try await i.set(Self.slider, to: "11 pm"); try await forTomorrow(i)
        try await i.see("You'd be home after \(Self.homeBy). This is the next one."); try await i.see("After \(Self.homeBy) is fine"); try await i.see("I'll go"); try await i.miss("Earlier tomorrow")
        try await i.open("start", "-way", "foot", "-calendar", "yes", "-busy", "44.1-48"); try await i.pick("Dumplings"); try await i.goLooking(); try await opens("Tomorrow", i); try await i.set(Self.slider, to: "11 pm"); try await forTomorrow(i)
        try await i.see("Nothing fits tomorrow from"); try await i.see("This is the next one."); try await i.see("I'll go"); try await i.picture("362-nothing-after-it")
        try await i.tap("Earlier tomorrow"); try await i.see("Dumplings, \(Self.fromEight)"); try await saysTheDayOnce(i); try await i.miss("Earlier tomorrow"); try await i.never("Nothing fits"); try await i.picture("363-earlier")
    }
    /// In their calendar tomorrow is only free from one to four. The card says so in words, and the slider begins there and doesn't go before it.
    @MainActor func tomorrowsGap(_ i: some Hands) async throws {
        let one = Self.clock(13), from = "Tomorrow. \(Self.clock(13, saysHalf: true)) at the earliest. Leave between \(one.hasPrefix("13") ? one : "1") and "
        try await i.open("start", "-calendar", "yes", "-busy", "32-37,40-48"); try await i.goLooking(); try await opens("Tomorrow", i); try await i.see(from); try await i.never("Room for a walk"); try await i.never("Busy from"); try await i.picture("364-the-gap-on-the-slider")
        try await opens("Tomorrow", i); try await i.set(Self.slider, to: "2 pm"); try await i.see("Tomorrow. \(Self.clock(14, saysHalf: true)) at the earliest"); try await i.tap("Back"); try await i.goLooking(); try await opens("Tomorrow", i); try await i.set(Self.slider, to: "9 am"); try await i.see(from)
        try await forTomorrow(i); let at = try await leaves(i); if !(13 * 60...16 * 60 ~= at) { throw Missed("\(at) isn't in the gap") }; try await i.see("tomorrow from \(one)")
    }
    /// The coast is under a warning from six until noon. The answer it's about says so before anything else, and what comes up at noon says why it isn't sooner. One tap goes over it.
    @MainActor func warned(_ i: some Hands) async throws {
        let flood = "Coastal flood warning until \(Self.clock(12, saysHalf: true))"
        try await i.open("flood"); try await i.goLooking(); try await i.see("Right now. \(flood). Leave in a minute."); try await opens("Tomorrow", i); try await i.see("Tomorrow. \(Self.eight) at the earliest. Leave between"); try await once(flood, i); try await i.picture("367-a-warning-on-right-now")
        try await i.tap(beginning: "Right now"); try await i.see("Weather warning"); try await i.see("Go anyway"); try await i.miss("Let's go"); try await i.tap("Back")
        // Before the doors open it's for later, and that's where nobody heard of it.
        try await i.open("flood-night"); try await i.goLooking(); try await forNow(i); try await i.see("I'll go at"); try await i.see(flood); try await i.see("This is the next good time."); try await i.never("We know of nothing"); try await i.picture("368-moved-by-a-warning")
        let at = try await leaves(i); if at < 12 * 60 { throw Missed("It leaves at \(at / 60):\(at % 60), in the warning") }
        try await i.tap("What's there?"); try await atAGlance(i); try await i.see("\(flood). This is the next good time."); try await i.tap("Back"); try await i.tap("Go anyway"); try await i.see("Weather warning"); try await i.miss("Go anyway"); let sooner = try await leaves(i); if sooner >= 12 * 60 { throw Missed("They'd go anyway, and it's still \(sooner / 60)") }; try await i.picture("369-going-anyway")
        // Tomorrow's is on tomorrow.
        try await i.open("flood-tomorrow"); try await i.goLooking(); try await opens("Tomorrow", i); try await i.see("Tomorrow. \(Self.eight) at the earliest. \(flood). Leave between"); try await i.see("Right now. Leave in a minute."); try await i.picture("370-a-warning-on-tomorrow"); try await opens("Tomorrow", i); try await i.set(Self.slider, to: "1 pm"); try await i.never(flood); try await i.picture("371-after-the-warning")
    }
    @MainActor func whoOrders(_ i: some Hands) async throws {
        try await i.open("going", "-want", "dumplings", "-runner", "plain"); try await i.tap("Who's my helper?"); try await i.miss("Leave now"); try await i.tap("Back"); try await i.see("Leave now")
        try await i.open("overweek"); try await i.see("Nothing ordered"); try await i.see("That's more than you let your helper spend this week"); try await i.picture("26b-over-the-week"); try await i.tap("Change your weekly budget"); try await i.see("The most your helper may spend"); try await i.miss("Keep going"); try await i.tap("Back"); try await i.tap("Keep going"); try await i.see("Leave now")
        // Nothing to order, nobody to wonder about.
        try await i.open("going"); try await i.never("Who's my helper?")
    }

    /// Back brings back the plan, and only the plan.
    @MainActor func backAgain(_ i: some Hands) async throws {
        try await i.open("waiting", "-want", "dumplings", "-runner", "plain"); try await i.see("Your helper places the order when you set off"); try await i.tap("Change of plan"); try await i.tap("Cancel walk"); try await i.see("Called off"); try await i.see("Nothing was ordered"); try await i.picture("25-dropped")
        try await i.never("Back"); try await i.tap("I'll go after all"); try await i.see("See you out there"); try await i.see("It isn't ordered any more"); try await i.picture("25-not-any-more")
        try await sayYes(i, "$9.50"); try await i.see("Your helper places the order when you set off")
    }

    /// What the helper may spend is theirs to say, and it begins at nothing. Past fifty dollars it says what the week comes to, and back at nothing the offer is gone.
    @MainActor func yourAmount(_ i: some Hands) async throws {
        try await i.open("going", "-want", "dumplings", "-runner", "plain", "-ahead", "new"); try await i.see("It could be waiting for you"); try await i.see("Your helper can order ahead for you once you say how much it may spend in a week. It asks you before every order."); try await i.miss("See the order"); try await i.picture("26-turn-it-on")
        try await i.tap("Set a weekly limit"); try await i.see("The most your helper may spend"); try await i.see("How paying works"); try await i.show("Weekly budget"); try await i.see("$0"); try await i.see("It still looks places up, and orders nothing."); try await i.miss("Order ahead for me"); try await i.picture("26-turned-off")
        try await i.set("Weekly budget", to: "60"); try await i.see("That's more than $50 a week. Before an order takes you past that, it tells you what your week comes to."); try await i.never("It still looks places up, and orders nothing."); try await i.picture("26-spending")
        // Back on the plan the order is a question of its own.
        try await i.tap("Back"); try await i.see("See the order"); try await i.see("Dumplings, $9.50.")
        try await i.tap("Settings"); try await i.tap(beginning: "Weekly budget"); try await i.set("Weekly budget", to: "0"); try await i.see("It still looks places up, and orders nothing."); try await i.tap("Back"); try await i.see("$0, so nothing gets ordered"); try await i.see("Looks places up. Ordering ahead is off."); try await toThePlan(i); try await i.see("See you out there"); try await i.miss("See the order"); try await i.miss("Set a weekly limit")
        try await i.tap("Settings"); try await i.tap(beginning: "Weekly budget"); try await i.set("Weekly budget", to: "60"); try await i.see("That's more than $50 a week."); try await i.tap("Back"); try await toThePlan(i); try await sayYes(i, "$9.50"); try await i.see("Your helper places the order when you set off")
        // Fifty dollars have gone in this week already.
        try await i.open("going", "-want", "dumplings", "-runner", "plain", "-week", "200", "-spent", "50"); try await i.see("Dumplings, $9.50. That makes $59.50 this week."); try await i.picture("26-past-fifty"); try await sayYes(i, "$9.50"); try await i.see("Your helper places the order when you set off")
    }

    /// What suits them is changed in one place, and it's still there the next time. A tap on a number is the way to an exact one, and an hour is read the way people write it.
    @MainActor func theirLimits(_ i: some Hands) async throws {
        try await i.open("start"); try await i.tap("Settings"); try await i.tap(beginning: "My kind of walk"); try await i.see("Walking, running or biking?"); try await i.see("Up to 25 minutes"); try await chips(i, filled: ["Any"]); try await i.picture("38-limits")
        for (slider, typed) in [("Most minutes to get there", "85"), ("From", "7:30"), ("Home by", "9:15 pm"), ("Coldest", "41"), ("Hottest", "88")] { try await i.set(slider, to: typed) }
        for chip in ["Bike", "After dark, Fine", "Rain, Fine"] { try await i.tap(chip) }
        try await i.tap("Back"); try await i.tap(beginning: "My kind of biking"); try await i.see("My kind of biking")
        for number in ["Up to 85 minutes", Self.clock(7, 30, saysHalf: true), Self.clock(21, 15, saysHalf: true), "41°", "88°"] { try await i.see(number) }
        try await chips(i, filled: ["Bike", "After dark, Fine", "Rain, Fine"], empty: ["Walk", "Any", "After dark, No", "Rain, Dry only"])
    }

    /// A day of the month says what it was for. On the first of one, yesterday is in the month before.
    @MainActor func daysAndGoals(_ i: some Hands) async throws {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: .now)!, month = Date.FormatStyle(locale: Locale(identifier: "en_US")).month(.wide)
        try await i.open("start"); try await i.tap("Profile"); try await i.tap(beginning: "See "); try await i.see("See them as a list")
        if !Calendar.current.isDate(yesterday, equalTo: .now, toGranularity: .month) { try await i.tap(yesterday.formatted(month)); try await i.see("One ray for every minute") }
        try await i.tap(beginning: yesterday.formatted(month.day()) + ","); try await i.see("at The Wall"); try await i.picture("39-month")
        // Goals are picked on their page too, three at the most, and how each is going is right there.
        try await i.tap("Back"); try await i.tap("Change goals"); try await i.see("Pick a goal"); try await chips(i, filled: ["Days out", "Order in less", "More friend time"], empty: ["Minutes out", "Less screen time", "See somewhere new"])
        // With three of them the others don't react, until one is let go.
        try? await i.tap("See somewhere new"); try await i.see("See somewhere new", filled: false); try await i.tap("Order in less"); try await i.tap("See somewhere new"); try await chips(i, filled: ["See somewhere new"], empty: ["Order in less"]); try await i.picture("40-goals")
        try await i.tap("Set these goals"); try await i.miss("Order in less"); try await i.show("See somewhere new"); try await i.never("Order in less")
        // The button says how many it's about, and none is an answer too.
        try await i.tap("Change goals"); try await i.tap("See somewhere new"); try await i.tap("More friend time"); try await i.see("Set this goal"); try await i.tap("Days out"); try await i.tap("No goals for me"); try await i.see("Up to three")
        // Every number is theirs to set. Its button picks the goal too, and what they say is what's counted.
        try await i.tap(beginning: "Pick a goal"); try await i.tap("Days out, 5 days a week. Change the number"); try await i.see("How many days a week?"); try await i.see("A day counts once you finish a walk."); try await i.set("How many days a week?", to: "3"); try await i.picture("40b-days"); try await i.tap("Done"); try await i.see("Days out", filled: true)
        try await i.tap("Minutes out, 90 minutes a week. Change the number"); try await i.set("How many minutes a week?", to: "120"); try await i.tap("Done"); try await i.tap("Set these goals"); try await i.show("3 days a week"); try await i.see("of 3 days this week"); try await i.see("120 minutes a week"); try await i.see("of 120 minutes this week")
    }
}
