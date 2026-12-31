@testable import SweetWalkCore
import ImageIO
import Testing
import UIKit
import UniformTypeIdentifiers
@testable import SweetWalk

@MainActor struct PortraitTests {
    /// A camera photo: large, and with the place it was taken written into it.
    private func photo() -> Data {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 1200)).image { UIColor.orange.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 1600, height: 1200)) }.cgImage!
        let out = NSMutableData(), file = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(file, image, [kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 45.5, kCGImagePropertyGPSLatitudeRef: "N"]] as CFDictionary)
        #expect(CGImageDestinationFinalize(file))
        return out as Data
    }
    private func details(_ data: Data) -> [CFString: Any] { CGImageSourceCopyPropertiesAtIndex(CGImageSourceCreateWithData(data as CFData, nil)!, 0, nil) as! [CFString: Any] }

    @Test func aPhotoIsMadeSmallAndForgetsWhereItWasTaken() async throws {
        let before = photo(), after = try #require(await Portrait.shrink(before))
        #expect(details(before)[kCGImagePropertyGPSDictionary] != nil)
        #expect(details(after)[kCGImagePropertyGPSDictionary] == nil)
        #expect(details(after)[kCGImagePropertyPixelWidth] as? Int == 640)
    }
    /// It goes to whoever they choose, in whichever shape, so its file has nothing in it but the picture.
    @Test func thePictureOfAWalkDoesntSayWhereOrWhenItWasMade() throws {
        let model = try #require(Staged.model(["-staged", "paid"])), walk = try #require(model.stall.crate.last), poster = model.words.poster(of: walk, in: model.stall, with: Poster.Part.usual.union([.place]))
        func names(_ all: [CFString: Any]) -> [String] { all.flatMap { [$0 as String] + (($1 as? [CFString: Any]).map(names) ?? []) } }
        for cut in Poster.Cut.allCases {
            let file = try [UInt8](Picture(poster: poster, cut: cut).png()), all = details(Data(file)); #expect(all[kCGImagePropertyPixelWidth] as? Int == Int(cut.size.width))
            #expect(all[kCGImagePropertyGPSDictionary] == nil && !names(all).contains { $0.contains("Date") || $0.contains("Time") }, "\(names(all))")
            // A PNG is a row of parts, each with its length and its name. Some of those are for the time and for any words at all.
            var parts: [String] = [], at = 8
            while at + 8 <= file.count { parts.append(String(decoding: file[at + 4..<at + 8], as: UTF8.self)); at += 12 + file[at..<at + 4].reduce(0) { $0 << 8 | Int($1) } }
            #expect(parts.last == "IEND" && Set(parts).isDisjoint(with: ["tIME", "tEXt", "zTXt", "iTXt"]), "\(Set(parts))")
        }
    }
    /// Whatever they put on it or take off, every shape makes room for it: nothing lies over anything else or over the edge, and nothing is squeezed until nobody can read it.
    @Test(arguments: Tongue.allCases) func thereIsRoomForWhatTheyAdd(_ tongue: Tongue) throws {
        try Tongue.$pretend.withValue(tongue) {
            let model = try #require(Staged.model(["-staged", "paid"])), walk = try #require(model.stall.crate.last), most = Walked([.steps: 24680, .calories: 1204]), whole = Poster.Part.usual.union([.place])
            for numbers in [nil, most] { for own in ["", "Yum", "Pasta tonight, come over!", "I never knew this street had such a wonderful little bakery"] { for off in [[], [.place], [.minutes], [.line], [.word], [.place, .minutes, .line, .word]] as [Set<Poster.Part>] {
                var it = walk; it.shout = .neededThat; it.own = ["a mural behind the bakery"]
                let poster = model.words.poster(of: it, in: model.stall, with: whole.union(own.isEmpty ? [] : [.own]).subtracting(off), adding: numbers, own: own)
                for cut in Poster.Cut.allCases {
                    let on = PosterView.Plan(poster, cut), all = CGRect(origin: .zero, size: cut.size), about = Comment("\(tongue) \(cut) \(own) \(off) \(numbers == nil)")
                    func tall(_ s: PosterView.Plan.Strip) -> CGRect { CGRect(x: s.box.minX, y: s.box.minY, width: s.box.width, height: PosterView.Plan.Strip.tall(s.lines, s.box.height, s.box.width)) }
                    let sign = tall(on.sign), at = on.at.map(tall), fact = on.fact.map(tall), foot = [on.card?.box.minY, poster.shout == nil || on.room.beside ? nil : on.label.minY, on.mark.y].compactMap(\.self).min()!
                    #expect(all.contains(sign) && on.card.map { all.contains($0.box) } ?? true, about); #expect((fact == nil) == (poster.fact == nil), about)
                    if let fact { #expect(all.contains(fact) && fact.maxY <= foot && fact.height >= cut.size.width / 70, about); if on.room.side == nil { #expect(max(sign.maxY, at?.maxY ?? 0) < fact.minY, about) } else { #expect(sign.maxX < fact.minX, about) } }
                    if let card = on.card { let words = tall(card.words), under = card.under.map(tall); #expect(card.box.contains(words) && under.map { card.box.contains($0) && words.maxY < $0.minY && (poster.shout == nil || !on.label.intersects($0)) } ?? true, about); #expect(words.height / CGFloat(card.words.lines.count) >= cut.size.width / 45, about) }
                }
            } } }
        }
    }
    @Test func itIsKeptUntilItIsTakenOff() async {
        let portrait = Portrait(url: URL.temporaryDirectory.appending(path: "\(UUID().uuidString).jpg"))
        func open() -> StallModel { StallModel(portrait: portrait) { PretendWorld(print: $0) } }
        let model = open()
        #expect(model.photo == nil)
        #expect(await model.wear(photo())); #expect(open().photo != nil)
        #expect(await !model.wear(Data("not a picture".utf8))); #expect(model.photo != nil, "the old one stays")
        model.takeOffPhoto(); #expect(model.photo == nil); #expect(open().photo == nil)
    }
}
