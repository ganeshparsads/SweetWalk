import SweetWalkCore
import SweetWalkDesign
import SwiftUI

extension SavedPlace {
    /// The color of its own page and of its ring on the map, by what its name says it is.
    var paint: Paint { Purpose.of(name).paint }
}

/// Particular places somebody wants to get to one day: a map of them, those that are close enough today, and those for a longer day. One that's open and in reach comes up before anything else, and having been there ticks it off.
/// The list stays on the phone. Only what's typed into the field goes to Apple's map, which says where that is.
struct WishesPage: View {
    let model: StallModel
    @State private var typed = ""
    @State private var stage = Stage.list
    @State private var isLooking = false
    /// What has just happened to the list, and the place that can still go back on it.
    @State private var said: String?
    @State private var showsFar = false
    @Environment(\.pages) private var pages
    @Environment(\.goBack) private var goBack
    /// The map found several, or none, and that's a board of its own.
    private enum Stage: Equatable { case list, which([SavedPlace]), unknown }
    private var isBlank: Bool { SavedPlace.lookup(typed) == nil }

    var body: some View {
        switch stage {
        case .list: list.environment(\.paint, .page)
        case .which(let some): which(some).environment(\.paint, .page).environment(\.goBack) { stage = .list }.preference(key: GroundKey.self, value: Paint.page.ground)
        case .unknown: unknown.environment(\.paint, .page).environment(\.goBack) { stage = .list }.preference(key: GroundKey.self, value: Paint.page.ground)
        }
    }

    private var list: some View {
        LongBoard(spacing: 18) {
            PageTitle(say("WANT TO GO"))
            field
            if let off = model.takenOff {
                Beside {
                    Text(say("\(off.wish.name) is off your list.")).aside().frame(maxWidth: .infinity, alignment: .leading)
                    Button(say("Undo")) { withAnimation(.quick) { model.putBack() } }.buttonStyle(OutlinedButton(wide: false))
                }
            } else if let said { Text(said).aside().bold() }
            WishesMap(model: model, open: open)
            if let here = model.whereIAm {
                let (near, far) = model.stall.closeEnough(from: here)
                if !near.isEmpty { VStack(alignment: .leading, spacing: 6) { Text(say("Close enough today")).heading(); RowBox { ForEach(near) { row($0, here) } } } }
                if !far.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Button { withAnimation(.quick) { showsFar.toggle() } } label: {
                            HStack(spacing: 10) {
                                Text(say("For a longer day")).heading(); Spacer(minLength: 0); Text("\(far.count)").font(.system(.title3, design: .rounded, weight: .black))
                                Image(systemName: showsFar ? "chevron.up" : "chevron.down").font(.system(.body, weight: .black)).accessibilityHidden(true)
                            }
                            .atLeast(48).contentShape(.rect)
                        }
                        .buttonStyle(.plain).accessibilityLabel(say("For a longer day")).accessibilityValue("\(far.count)").accessibilityHint(showsFar ? say("Closes the list") : say("Opens the list"))
                        if showsFar { Text(say("Farther than your longest walk, \(model.stall.rules.longestWalk) minutes.")).aside(); RowBox { ForEach(far) { row($0, here) } } }
                    }
                }
            } else { RowBox { ForEach(model.stall.wishesToGo) { row($0, nil) } } }
        }
        .task { await model.findMe() }
        .onDisappear { model.takenOff = nil }
    }
    private func row(_ place: SavedPlace, _ here: Dot?) -> some View {
        let minutes = here.map { Stall.minutes(to: place, from: $0) }
        return PlaceRow(place: place, minutes: minutes, detail: model.words.whereabouts(place, minutes)) { open(place) }
    }
    private func open(_ place: SavedPlace) { pages.wrappedValue.append(.wish(place.id)) }

    private var field: some View {
        ZStack(alignment: .trailing) {
            PillField(label: say("A place you've heard about"), example: say("A place you've heard about"), text: $typed, isName: true, tail: 62, goes: true, done: look)
            Button(action: look) { Image(systemName: "plus").accessibilityLabel(say("Add it")) }.buttonStyle(ArrowButton()).padding(.trailing, 6).disabled(isLooking || isBlank)
        }
        .staysAboveTheKeyboard("wish", while: typed)
    }

    private func which(_ some: [SavedPlace]) -> some View {
        Hoarding(least: 150) { SignText(lines: say("WHICH ONE?").split(separator: " ").map(String.init), spoken: say("Which one?")) } panel: {
            VStack(alignment: .leading, spacing: 12) {
                Text(some.count == 1 ? say("The map found one for \u{201C}\(typed)\u{201D}.") : say("The map found \(some.count) for \u{201C}\(typed)\u{201D}.")).aside()
                RowBox { ForEach(some) { place in
                    let minutes = model.whereIAm.map { Stall.minutes(to: place, from: $0) }
                    PlaceRow(place: place, minutes: minutes, detail: model.words.whereabouts(place, minutes)) { add(place) }
                } }
                Button(say("None of these")) { stage = .unknown }.buttonStyle(PlainButton())
            }
        }
    }
    private var unknown: some View {
        Hoarding(least: 150) { SignText(say("NOT ON"), say("THE MAP")) } panel: {
            VStack(alignment: .leading, spacing: 14) {
                Text(say("We couldn't find \u{201C}\(typed)\u{201D}. Try its full name, or add the street.")).sentence()
                field
                Button(say("Back to my list")) { stage = .list }.buttonStyle(PlainButton())
            }
        }
    }

    private func look() {
        guard !isBlank, !isLooking else { return }
        let words = typed; isLooking = true; said = say("Asking the map where that is."); model.takenOff = nil
        Task {
            await model.findMe()
            let found = await model.places(called: words); isLooking = false; said = nil
            // They've typed something else meanwhile.
            guard words == typed else { return }
            guard let found else { said = say("The map isn't answering."); stage = .list; return }
            stage = found.isEmpty ? .unknown : .which(Array(found.prefix(3)))
        }
    }
    private func add(_ place: SavedPlace) {
        said = model.wishFor(place) ? say("\(place.name) is on your list.") : model.stall.wishes.count < Stall.longestWishlist ? say("\(place.name) is on your list already.") : say("Forty is as long as it gets. Take one off first.")
        typed = ""; stage = .list
        if let here = model.whereIAm, Stall.minutes(to: place, from: here) > model.stall.rules.longestWalk { showsFar = true }
    }
}

/// A place in a list: its ring with how far it is, its name, and the street.
private struct PlaceRow: View {
    let place: SavedPlace, minutes: Int?, detail: String, go: @MainActor () -> Void
    var body: some View {
        if let minutes { SmallCard(minutes: minutes, paint: place.paint, name: place.name, detail: detail, go: go) } else { RowButton(place.name, detail, go: go) }
    }
}

/// One of them: how far it is, since when it's on the list, and the ways to go there today or leave it.
struct WishPage: View {
    let id: SavedPlace.ID, model: StallModel
    let go: @MainActor (Ask.What) -> Void
    @Environment(\.pages) private var pages
    var body: some View {
        if let place = model.stall.wishes.first(where: { $0.id == id }) {
            let minutes = model.whereIAm.map { Stall.minutes(to: place, from: $0) }, isFar = (minutes ?? 0) > model.stall.rules.longestWalk
            // A card like a suggestion's, in the color of what it is. What isn't about going there is under it.
            FullBoard(spacing: 4) {
                Placard(paint: place.paint, spacing: 16) {
                    let facts = [model.words.street(place).map { "\($0)." }, minutes.map { say("About \($0) minutes on foot.") }, model.words.listed(place), isFar ? model.words.tooFar(model.stall.rules) : nil].compactMap(\.self)
                    SignText(lines: model.words.sign(place.name), spoken: place.name, typed: true).frame(minHeight: 110, maxHeight: 210)
                    Spacer(minLength: 0)
                    if let minutes { MinutesRing(minutes: minutes, way: .foot).frame(width: 150, height: 150).frame(maxWidth: .infinity); Spacer(minLength: 0) }
                    VStack(spacing: 4) { ForEach(facts, id: \.self) { Whole($0, .aside, isCentered: true) } }
                    VStack(spacing: 10) {
                        OnACard {
                            if isFar { Button(say("Change my longest walk")) { pages.wrappedValue.append(.limits) } }
                            else { Button(say("What's there?")) { model.show(Spot(name: place.name, latitude: place.latitude, longitude: place.longitude, minutes: minutes ?? 0, site: place.site, address: place.address)) } }
                        }
                        Button(isFar ? say("Go anyway") : say("Go today")) { if let want = place.want { go(.want(want)) } }.buttonStyle(PaintedButton())
                    }
                }
                .frame(maxHeight: .infinity)
                Pair { Button(say("Take it off my list")) { model.takeOff(place); _ = pages.wrappedValue.popLast() } }
            }
            .environment(\.paint, .page).environment(\.barTitle, say("Want to go"))
            .modifier(PicksMaps(model: model))
            .task { await model.findMe() }
        }
    }
}

/// On the page about a place that's up: the way onto the list, or that it's there.
struct SaveForLater: View {
    let spot: Spot, model: StallModel
    var body: some View {
        if let wish = model.stall.wish(at: spot) {
            Button { withAnimation(.quick) { model.unwish(wish.id) } } label: { HStack(spacing: 8) { Text(say("On your Want to go list")); Image(systemName: "checkmark").accessibilityHidden(true) } }.buttonStyle(OutlinedButton()).accessibilityAddTraits(.isSelected)
        } else { Button(say("Save it to Want to go")) { withAnimation(.quick) { _ = model.wishFor(SavedPlace(spot, added: model.now)) } }.buttonStyle(OutlinedButton()) }
    }
}
