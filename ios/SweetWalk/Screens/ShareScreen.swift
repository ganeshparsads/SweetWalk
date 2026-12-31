import SweetWalkCore
import SweetWalkDesign
import SwiftUI

/// A finished walk as a picture. They swipe to the shape they'd like, have it light or dark, say what's on it, and send it wherever they want. What friends in the app would see is a page of its own.
struct ShareScreen: View {
    let model: StallModel
    let id: Outing.ID
    var toFriends = false
    /// Which of the pictures is in front.
    @State private var front = 0
    /// Light or dark, for all the shapes at once. Nil until they've said, and then it goes by whether the walk was after dark.
    @State private var isDark: Bool?
    /// What they've put on it or taken off. Nil until they have, and then the walk itself says whether it starts with the place.
    @State private var picked: Set<Poster.Part>?
    /// What they've added from Apple Health. Nothing is picked for them, and next time it's empty again.
    @State private var added: Set<Figure> = []
    /// The word they've picked here. Nil while it's the one from the board before.
    @State private var word: Shout?
    /// Words of their own, only for this picture. They're kept nowhere, and the picture gets them once they pause.
    @State private var typed = ""
    @State private var painted = ""
    /// Whether the list of what's on it is up.
    @State private var isPicking = false
    @Environment(\.pages) private var pages
    @Environment(\.goBack) private var goBack
    @Environment(\.calm) private var calm

    var body: some View {
        Group { if toFriends { friends } else { picture } }
            .environment(\.paint, .page)
            .environment(\.barTitle, say("Share it"))
            // Sharing a picture has nothing to do with friends, so nobody is asked about them here.
            .task { await model.friends?.knows() }
            .task { await model.waitForCount(of: id) }
    }

    // MARK: The picture

    private var picture: some View {
        Hoarding(least: 300) {
            if let walk { Pictures(poster: poster(of: walk), front: $front) { isDark = $0 } }
        } panel: {
            if let walk {
                let poster = poster(of: walk)
                VStack(alignment: .leading, spacing: 14) {
                    dropdown(walk)
                    if parts(walk).contains(.own) { ownWords }
                    SharePicture(poster: poster, cut: Poster.Cut.allCases[front], model: model, toFriends: hasFriends ? { @MainActor @Sendable in pages.wrappedValue.append(.share(id, toFriends: true)) } : nil).disabled(Poster.isTooLong(typed))
                }
            }
        }
        // The arrow closes the list first, and goes back after that.
        .environment(\.goBack, isPicking ? { @MainActor @Sendable in close() } : goBack)
        .accessibilityHidden(isPicking)
        .overlay { if isPicking, let walk { list(walk).transition(.fade) } }
        .animation(.quick, value: had)
    }
    /// Friends are only somewhere it can go once there are any.
    private var hasFriends: Bool { model.friends?.friends?.people.isEmpty == false }
    private func parts(_ walk: Stall.Slice) -> Set<Poster.Part> { picked ?? (model.stall.saysWhere(walk) ? Poster.Part.usual.union([.place]) : Poster.Part.usual) }
    /// What there is to add: the numbers of this walk.
    private var had: Walked? { model.walked(on: id) }
    private func poster(of walk: Stall.Slice) -> Poster {
        var walk = walk; walk.shout = word ?? walk.shout
        return model.words.poster(of: walk, in: model.stall, with: parts(walk), adding: had?.only(added), own: painted, isDark: isDark)
    }
    private func line(_ walk: Stall.Slice) -> Poster.Line? { model.words.line(for: walk, in: model.stall, sayingWhere: parts(walk).contains(.place)) }
    private func close() { withAnimation(calm ? nil : .quick) { isPicking = false } }

    /// What's on it in a few words, and a tap for all there is.
    private func dropdown(_ walk: Stall.Slice) -> some View {
        Button { withAnimation(calm ? nil : .quick) { isPicking = true } } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(say("On the poster")).font(.system(.footnote, design: .rounded, weight: .black))
                    Text(summary(walk)).font(.system(.callout, design: .rounded, weight: .semibold))
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.system(.body, weight: .black)).accessibilityHidden(true)
            }
            .padding(.horizontal, 20).padding(.vertical, 9).atLeast(58)
            .onCard(.box, corner: Corner.tile).contentShape(.rect(cornerRadius: Corner.tile, style: .continuous))
        }
        .buttonStyle(.plain).accessibilityLabel(say("On the poster")).accessibilityValue(summary(walk))
    }
    private func summary(_ walk: Stall.Slice) -> String {
        let on = parts(walk), line = line(walk)
        var all: [String] = []
        if on.contains(.place), !walk.place.isEmpty { all.append(say("Place").lowercased()) }
        if on.contains(.minutes) { all.append(say("Minutes").lowercased()) }
        all += Figure.allCases.filter { added.contains($0) && had?.figures[$0] != nil }.map { $0.name.lowercased() }
        if on.contains(.line), let line { all.append(line.tag == nil ? line.words.lowercasedFirst : say("What I found").lowercasedFirst) }
        if on.contains(.word), let shout = word ?? walk.shout { all.append("\u{201C}\(shout.name)\u{201D}") }
        if on.contains(.own) { all.append(say("My own words").lowercasedFirst) }
        return all.isEmpty ? say("Only what you went for") : all.joined(separator: ", ").capitalizedFirst
    }

    /// Everything that can be on it, as many as they like. It lies over the page, so the picture is still in sight above it.
    private func list(_ walk: Stall.Slice) -> some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.62).ignoresSafeArea().onTapGesture { close() }.accessibilityHidden(true)
            ViewThatFits(in: .vertical) { choices(walk); ScrollView { choices(walk) }.scrollBounceBehavior(.basedOnSize) }
                .frame(maxWidth: 640).padding(.horizontal, 16).padding(.vertical, 12)
        }
        .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal).accessibilityAction(.escape) { close() }
    }
    private func choices(_ walk: Stall.Slice) -> some View {
        let on = parts(walk), line = line(walk), shout = word ?? walk.shout
        func has(_ part: Poster.Part) -> Binding<Bool> { Binding { on.contains(part) } set: { picked = $0 ? on.union([part]) : on.subtracting([part]) } }
        return Placard(paint: .panel, foot: 18, spacing: 2) {
            HStack {
                Text(say("On the poster")).heading()
                Spacer(minLength: 8)
                Button(say("Done")) { close() }.buttonStyle(PlainButton(wide: false))
            }
            Text(say("Pick as many as you want.")).aside()
            if !walk.place.isEmpty { row(say("Place"), walk.place, has(.place)) }
            row(say("Minutes"), model.words.number(walk.minutes), has(.minutes))
            if let line { if line.tag == nil { row(line.words, nil, has(.line)) } else { row(say("What I found"), line.words, has(.line)) } }
            // Only what they've turned on in Settings, and only once there's something to show.
            if let had { ForEach(Figure.allCases.filter { had.figures[$0] != nil }, id: \.self) { one in row(one.name, had.figures[one].map(model.words.number), Binding { added.contains(one) } set: { added = $0 ? added.union([one]) : added.subtracting([one]) }) } }
            row(say("My own words"), nil, has(.own))
            row(say("Sticker"), nil, has(.word))
            if on.contains(.word) { Choices(label: say("Sticker"), values: Shout.allCases, fits: true, name: \.name, isChosen: { $0 == shout }, choose: { word = $0; model.pick($0) }).padding(.top, 4) }
        }
    }
    private func row(_ name: String, _ detail: String?, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 12) {
                Text(name).font(.system(.body, design: .rounded, weight: .bold)).frame(maxWidth: .infinity, alignment: .leading)
                if let detail { Text(detail).font(.system(.callout, design: .rounded, weight: .medium)).multilineTextAlignment(.trailing).accessibilityHidden(true) }
            }
        }
        .toggleStyle(BoxedRow()).accessibilityLabel(name)
    }

    /// It's only there while they want words of their own on it. Too many are said and never cut, and nothing goes out until they fit.
    private var ownWords: some View {
        VStack(alignment: .leading, spacing: 8) {
            let isLong = Poster.isTooLong(typed)
            // The field is peach once there's something in it, and only then is there something to count.
            PillField(label: say("My own words"), example: say("Type anything"), text: $typed, tail: 92, opens: typed.isEmpty, painted: $painted, done: {})
                .overlay(alignment: .trailing) { if !typed.isEmpty { Text(say("\(Poster.own(typed)?.count ?? 0) of \(Poster.mostOwn)")).font(.system(.footnote, design: .rounded, weight: .bold)).dynamicTypeSize(...DynamicTypeSize.xLarge).foregroundStyle(Paint.block.paintColor).padding(.trailing, 20).allowsHitTesting(false) } }
            if isLong { TooLong() }
        }
        .staysAboveTheKeyboard("ownWords", while: typed, painted: painted)
    }

    // MARK: What friends see

    private var friends: some View { Hoarding(least: 260) { asSeen } panel: { if let book = model.friends { ToFriends(id: id, book: book, model: model) } } }

    /// The card friends would find, with as much on it as they get.
    @ViewBuilder private var asSeen: some View {
        if let slice = walk {
            let kind = model.stall.kind(of: slice), me = model.friends?.friends?.me, name = me?.name ?? say("You"), day = model.words.day(Stall.key(slice.when, model.calendar), now: model.now), what = model.words.outFor(kind)
            Placard(paint: kind.purpose.paint) {
                Beside {
                    HStack(spacing: 12) {
                        FriendFace(picture: me?.picture ?? 0).frame(width: 48, height: 48)
                        Text(name).font(.system(.title, design: .rounded, weight: .black)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(day).aside()
                }
                WideSign(lines: kind.sign, tallest: 0.38).accessibilityHidden(true)
                Text(what).sentence()
            }
            .readsAsOne([name, day, what])
            .frame(maxHeight: .infinity)
        }
    }

    private var walk: Stall.Slice? { model.stall.crate.first { $0.id == id } }
}

private extension Poster.Cut {
    var name: String { switch self { case .tall: say("Tall"); case .post: say("Portrait"); case .square: say("Square"); case .wide: say("Wide") } }
}

/// The same walk in every shape, side by side. The one in the middle is the one that goes out, and the next ones look in at the edges.
private struct Pictures: View {
    let poster: Poster
    @Binding var front: Int
    let paints: (_ isDark: Bool) -> Void
    @State private var position = ScrollPosition()
    @Environment(\.paint) private var paint
    @Environment(\.margin) private var margin
    @Environment(\.calm) private var calm
    private static let gap: CGFloat = 14
    private var cuts: [Poster.Cut] { Poster.Cut.allCases }

    var body: some View {
        VStack(spacing: 2) {
            // On a phone they go on to both edges of the screen.
            GeometryReader { row(in: $0.size) }.padding(.horizontal, margin > 24 ? 0 : -margin)
            // Both are about the picture and share a row, so the picture has the rest of the page.
            Sharing(gap: 8) {
                // The first dot stands at the margin, and not the room for a finger round it.
                dots.padding(.leading, -16)
                Choices(label: say("Light or dark"), values: [false, true], fits: true, name: { $0 ? say("Dark") : say("Light") }, isChosen: { $0 == poster.isDark }, choose: paints)
            }
        }
    }
    private func row(in space: CGSize) -> some View {
        let sizes = cuts.map { cut -> CGSize in let full = cut.size, fit = min(space.height / full.height, space.width * 0.78 / full.width); return CGSize(width: max(1, full.width * fit), height: max(1, full.height * fit)) }
        let middles = sizes.indices.map { i in space.width / 2 + sizes[..<i].reduce(0) { $0 + $1.width + Self.gap } + (sizes[i].width - sizes[0].width) / 2 }
        return ScrollView(.horizontal) {
            HStack(spacing: Self.gap) { ForEach(cuts.indices, id: \.self) { picture($0, sizes[$0]) } }
                .frame(height: space.height)
                // So the first and the last can get to the middle.
                .padding(.leading, max(0, (space.width - sizes[0].width) / 2)).padding(.trailing, max(0, (space.width - (sizes.last?.width ?? 0)) / 2))
        }
        .scrollTargetBehavior(ToTheMiddle(middles: middles)).scrollPosition($position).scrollIndicators(.hidden)
        // Only one that has come to rest is in front.
        .onScrollPhaseChange { _, now, about in if now == .idle { front = ToTheMiddle.nearest(about.geometry.contentOffset.x + space.width / 2, in: middles) } }
        // They get smaller when the field comes in, and the one in front stays there.
        .onChange(of: middles) { position.scrollTo(x: middles[front] - space.width / 2) }
        .onChange(of: front) { withAnimation(calm ? nil : .quick) { position.scrollTo(x: middles[front] - space.width / 2) } }
    }
    private func picture(_ i: Int, _ size: CGSize) -> some View {
        let cut = cuts[i], full = cut.size, shape = RoundedRectangle(cornerRadius: min(size.width, size.height) * 0.06, style: .continuous)
        return PosterView(poster: poster, cut: cut)
            .frame(width: full.width, height: full.height)
            .scaleEffect(size.width / full.width, anchor: .topLeading)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .clipShape(shape)
            // A dark one is as plum as the page, so in here it gets an edge. That doesn't go out with it.
            .overlay { if poster.isDark { shape.strokeBorder(paint.paintColor, lineWidth: 2) } }
            .opacity(i == front ? 1 : 0.55).animation(.quick, value: front)
            .onTapGesture { front = i }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(say("The picture: \(poster.spoken)")).accessibilityAddTraits(.isImage)
            // It goes out as it is, so what's written on it stays small in here.
            .modifier(ShowsLarge(name: poster.spoken))
            .accessibilityHidden(i != front)
    }
    /// One for each, so nobody has to swipe, and VoiceOver hears which is which.
    private var dots: some View {
        HStack(spacing: 0) {
            ForEach(cuts.indices, id: \.self) { i in
                Button { front = i } label: { Circle().strokeBorder(lineWidth: 2).background(Circle().opacity(i == front ? 1 : 0)).frame(width: 11, height: 11).frame(width: 44, height: 44).contentShape(.rect) }
                    .buttonStyle(.plain).accessibilityLabel(cuts[i].name).accessibilityValue(say("\(i + 1) of \(cuts.count)")).accessibilityAddTraits(i == front ? .isSelected : [])
            }
        }
    }
}
/// They're not all as wide, so each comes to rest with its middle in the middle.
private struct ToTheMiddle: ScrollTargetBehavior {
    let middles: [CGFloat]
    static func nearest(_ x: CGFloat, in middles: [CGFloat]) -> Int { middles.indices.min { abs(middles[$0] - x) < abs(middles[$1] - x) } ?? 0 }
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        guard !middles.isEmpty else { return }
        let wide = context.containerSize.width
        target.rect.origin.x = middles[Self.nearest(target.rect.minX + wide / 2, in: middles)] - wide / 2
    }
}

/// A line of a list to pick from, with a box that's ticked while it's on.
private struct BoxedRow: ToggleStyle {
    @Environment(\.paint) private var paint
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn, box = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Button { withAnimation(.quick) { configuration.isOn.toggle() } } label: {
            HStack(spacing: 12) {
                ZStack { box.fill(paint.paintColor.opacity(on ? 1 : 0)); box.strokeBorder(paint.paintColor, lineWidth: 2); if on { Image(systemName: "checkmark").font(.system(size: 14, weight: .black)).foregroundStyle(paint.groundColor) } }
                    .frame(width: 26, height: 26).accessibilityHidden(true)
                configuration.label.fixedSize(horizontal: false, vertical: true)
            }
            .atLeast(44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        // VoiceOver still meets a real switch.
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// Shows a walk to all your friends. They have it once whoever keeps them says so, and only then does this.
private struct ToFriends: View {
    let id: Outing.ID
    let book: FriendBook
    let model: StallModel
    @Environment(\.pages) private var pages
    var body: some View {
        let glimpse = model.glimpse(of: id)
        if let glimpse, book.friends?.shown.contains(glimpse) == true { Text(say("Your friends can see it now.")).sentence() } else {
            Text(say("This is all they see. Not where, what time or how long.")).aside()
            if let glimpse { NotThrough(book: book, deeds: [.show(glimpse)]) }
            Button(say("Show my friends")) { Task { if let glimpse, await book.isReady() { await book.does(.show(glimpse)) } else { await book.begin(.show(id), on: pages) } } }
                .buttonStyle(PaintedButton()).disabled(!book.underWay.isEmpty)
        }
    }
}

/// Drawn at the size it's sent, so what you see is what goes out. From the top: what the minutes do, the thing in the biggest letters, where, one line of numbers, and on a card what they typed or found.
struct PosterView: View {
    let poster: Poster, cut: Poster.Cut
    private var ink: Paint { poster.paint }

    var body: some View {
        let size = cut.size, on = Plan(poster, cut)
        ZStack(alignment: .topLeading) {
            FigureShape(poster.figure, minutes: poster.minutes, out: on.out).fill(style: poster.figure.fill).place(on.figure)
            SignShape(Board.Plan(lines: on.sign.lines)).place(on.sign.box)
            if let at = on.at { SignShape(Board.Plan(lines: at.lines)).place(at.box) }
            if let fact = on.fact { SignShape(Board.Plan(lines: fact.lines)).place(fact.box) }
            if let line = poster.line, let card = on.card {
                RoundedRectangle(cornerRadius: on.room.gap * 1.45, style: .continuous).fill(line.paint.groundColor).place(card.box)
                Group {
                    if let tag = line.tag { PaintedText(tag, cap: on.room.tag, stretch: 0.75).offset(x: card.words.box.minX, y: card.box.minY + on.room.pad) }
                    SignShape(Board.Plan(lines: card.words.lines)).place(card.words.box)
                    if let under = card.under { SignShape(Board.Plan(lines: under.lines)).place(under.box) }
                }
                .foregroundStyle(line.paint.paintColor)
            }
            if let shout = poster.shout {
                // Like a sticker, it has a rim of the picture's own color where it lies on something.
                if !on.room.beside { Circle().fill(ink.groundColor).place(on.label.insetBy(dx: on.label.width * -0.045, dy: on.label.width * -0.045)) }
                WordLabel(shout.lines, minutes: poster.minutes, paint: ink.turned).rotationEffect(.degrees(-9)).place(on.label)
            }
            HStack(spacing: 14 * on.room.logo) {
                LogoMark().frame(width: 84 * on.room.logo, height: 84 * on.room.logo)
                Text("Sweet Walk").font(.system(size: 42 * on.room.logo, weight: .heavy, design: .rounded)).lineLimit(1).fixedSize()
            }
            .offset(x: on.mark.x, y: on.mark.y)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .foregroundStyle(ink.paintColor)
        .background(ink.groundColor)
        // A picture is the same for everyone who gets it, whatever size the sender reads at.
        .dynamicTypeSize(.large)
    }

    /// Where everything goes in one of the four shapes. The letters of the thing have what the others leave, and what they leave is the figure's.
    struct Plan {
        /// Lines that go from edge to edge of their box, no taller than it together.
        struct Strip {
            var lines: [String], box: CGRect
            /// How tall they come out.
            static func tall(_ lines: [String], _ most: CGFloat, _ wide: CGFloat) -> CGFloat { let board = Board(Board.Plan(lines: lines), width: wide, height: most); return board.height + board.tail }
        }
        /// The margins, and the most that each kind of letters may take.
        struct Room {
            var x: CGFloat, wide: CGFloat, top: CGFloat, thing: CGFloat, place: CGFloat, fact: CGFloat, card: CGFloat, tag: CGFloat, gap: CGFloat, label: CGFloat, edge: CGFloat, logo: CGFloat
            /// The label stands next to the card and not under it.
            var beside = false
            /// Everything but the sign, in a column of its own.
            var side: (x: CGFloat, wide: CGFloat)?
            var pad: CGFloat { gap + 2 }
            /// With neither a line nor a word for it nothing needs a column of its own.
            static func of(_ cut: Poster.Cut, isAlone: Bool) -> Room {
                switch cut {
                case .tall: Room(x: 72, wide: 936, top: 96, thing: 392, place: 130, fact: 62, card: 172, tag: 30, gap: 42, label: 290, edge: 84, logo: 1)
                case .post: Room(x: 72, wide: 936, top: 52, thing: 262, place: 98, fact: 52, card: 128, tag: 24, gap: 28, label: 220, edge: 48, logo: 0.86)
                case .square: Room(x: 64, wide: 952, top: 44, thing: 230, place: 92, fact: 52, card: 104, tag: 24, gap: 26, label: 236, edge: 40, logo: 0.72, beside: true)
                case .wide: Room(x: 64, wide: isAlone ? 1472 : 820, top: 50, thing: 300, place: 104, fact: 60, card: 176, tag: 26, gap: 32, label: 216, edge: 52, logo: 0.9, side: isAlone ? nil : (968, 568))
                }
            }
        }
        let room: Room, out: CGFloat
        var figure, label: CGRect, sign: Strip, at: Strip?, fact: Strip?, card: (box: CGRect, words: Strip, under: Strip?)?, mark: CGPoint

        /// Swift's optimizer crashes on this one (SILCombine, Xcode of December 2026), and only a Release build for a device shows it. So it's left as it's written. It's a few sums, once for each picture.
        @_optimize(none) init(_ poster: Poster, _ cut: Poster.Cut) {
            let size = cut.size, says = poster.shout != nil, s = Room.of(cut, isAlone: poster.line == nil && !says), gap = s.gap
            let x = s.side?.x ?? s.x, wide = s.side?.wide ?? s.wide, more: CGFloat = s.side == nil ? 24 : 32, base = size.height - s.edge
            // At the foot: the line on its card, the word they picked, and our name.
            let cardWide = wide + 2 * more - (s.beside && says ? s.label + 22 : 0), inside = cardWide - 2 * s.pad
            let words = poster.line.map { Self.broken($0, from: s.beside ? 16 : 19) } ?? [], tag = poster.line?.tag == nil ? 0 : s.tag * 1.9, wordsMost = words.count > 2 ? s.card * 1.3 : s.card, wordsHigh = words.isEmpty ? 0 : Strip.tall(words, wordsMost, inside)
            // What they found, under words of their own. It stops short of the label that hangs over the corner of the card.
            let small = poster.line?.under.map { [$0.uppercased(with: Tongue.current.locale)] }, smallWide = inside * (small.map { $0[0].count < 16 ? 0.5 : 0.7 } ?? 0), smallHigh = small.map { Strip.tall($0, s.tag * 1.5, smallWide) + s.gap * 0.7 } ?? 0
            let cardHigh = words.isEmpty ? 0 : wordsHigh + tag + smallHigh + 2 * s.pad
            let isUnder = says && !s.beside, cardEnd = isUnder ? base - s.label + s.pad * 0.42 : base - 84 * s.logo - gap * 0.8
            let middle = !isUnder ? base - 42 * s.logo : words.isEmpty ? base - s.label / 2 : (cardEnd + base) / 2 + 6
            let cardTop = !words.isEmpty ? cardEnd - cardHigh : s.side != nil ? cardEnd : base - (says ? s.label : 84 * s.logo) - gap * 0.6
            // The one line of numbers.
            let said = poster.fact.map { [$0.uppercased(with: Tongue.current.locale)] }, factMost = s.fact * 1.2, factHigh = said.map { Strip.tall($0, factMost, wide) } ?? 0
            let factTop = s.side == nil ? cardTop - gap - factHigh : s.top + 20, end = s.side != nil ? base : said == nil ? cardTop - gap : factTop - gap * 1.15
            // The sign, and right under it where that was.
            let place = poster.at.map { $0.count > 26 ? Self.even($0, 2) : [$0] }, placeMost = (place?.count ?? 1) > 1 ? s.place * 1.25 : s.place, placeHigh = place.map { Strip.tall($0, placeMost, s.wide) + gap * 0.95 } ?? 0
            let free = end - s.top - placeHigh, most = max(min(s.thing, free * 0.62), free - size.height * (s.side == nil ? 0.34 : 0.5)), lines = Self.lines(poster.sign, s.wide, most), tall = Strip.tall(lines, most, s.wide)
            // Where little is known the letters have the room, and the figure never more than about a third of the picture.
            let hangs = poster.figure.hangs, left = free - tall - gap * 0.65 - (hangs ? gap : 0), room = min(left, size.height * (s.side == nil ? 0.36 : 0.62)), slack = left - room
            let signTop = hangs ? s.top + slack / 2 + (cut == .tall ? 60 : 6) : end - placeHigh - tall - slack / 3, under = (hangs ? end - placeHigh : signTop + tall) + gap * 0.95
            sign = Strip(lines: lines, box: CGRect(x: s.x, y: signTop, width: s.wide, height: most))
            at = place.map { Strip(lines: $0, box: CGRect(x: s.x, y: under, width: s.wide, height: placeMost)) }
            let foot = signTop + tall + gap * 0.4, below = end - placeHigh - signTop - tall - gap * (place == nil ? 1.2 : 0.8)
            if room <= 40 { figure = .zero } else if hangs { figure = CGRect(x: s.x, y: foot, width: s.wide, height: max(0, min(room, below))) } else { figure = CGRect(x: s.x, y: signTop - gap * 0.65 - room, width: s.wide, height: room) }
            fact = said.map { Strip(lines: $0, box: CGRect(x: x, y: factTop, width: wide, height: factMost)) }
            card = words.isEmpty ? nil : (box: CGRect(x: x - more, y: cardTop, width: cardWide, height: cardHigh), words: Strip(lines: words, box: CGRect(x: x - more + s.pad, y: cardTop + s.pad + tag, width: inside, height: wordsMost)), under: small.map { Strip(lines: $0, box: CGRect(x: x - more + s.pad, y: cardTop + s.pad + tag + wordsHigh + s.gap * 0.7, width: smallWide, height: s.tag * 1.5)) })
            let labelY = s.beside && !words.isEmpty ? min(base - s.label / 2, (cardTop + base) / 2) : base - s.label / 2
            label = CGRect(x: x + wide - s.label + (s.beside ? more : -6), y: labelY - s.label / 2, width: s.label, height: s.label)
            mark = CGPoint(x: x, y: middle - 42 * s.logo); out = s.side == nil ? s.x : 26; self.room = s
        }

        /// Up to three words break the way every sign in the app does. A longer wish gets lines of about the same length, or "town" would be the loudest word of "the best hot chocolate in town".
        private static func lines(_ sign: [String], _ wide: CGFloat, _ high: CGFloat) -> [String] {
            guard sign.count == 1, let words = sign.first else { return sign }
            return words.split(separator: " ").count > 3 ? even(words, words.count > 22 ? 3 : 2) : Board.plan(sign, width: wide, height: high, priced: false).lines
        }
        /// What was found breaks into even lines where it's long, and a line of ours where it has a comma.
        private static func broken(_ line: Poster.Line, from long: Int) -> [String] {
            let words = line.words.uppercased(with: Tongue.current.locale)
            // Their own are as long as they like, up to where three lines can still be read.
            if line.isOwn { return even(words, words.count < 14 ? 1 : words.count < 34 ? 2 : 3) }
            let parts = line.tag == nil ? words.components(separatedBy: ", ") : [words]
            return parts.count > 1 ? parts : words.count < long ? [words] : even(words, 2)
        }
        /// So many lines, with the longest of them as short as it gets.
        private static func even(_ text: String, _ count: Int) -> [String] {
            let words = text.split(separator: " ").map(String.init)
            guard count > 1, words.count > 1 else { return [text] }
            func longest(_ all: [String]) -> Int { all.map(\.count).max() ?? 0 }
            return (1..<words.count).map { [words[..<$0].joined(separator: " ")] + even(words[$0...].joined(separator: " "), count - 1) }.min { longest($0) < longest($1) } ?? [text]
        }
    }
}
private extension View {
    /// Put there on the picture, in its own pixels.
    func place(_ box: CGRect) -> some View { frame(width: box.width, height: box.height).offset(x: box.minX, y: box.minY) }
}
