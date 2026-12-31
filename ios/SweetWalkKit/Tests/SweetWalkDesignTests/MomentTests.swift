import SweetWalkCore
import SwiftUI
import Testing
@testable import SweetWalkDesign

/// The words on a walk have room of their own, so nothing is printed over them.
struct MomentDrawingTests {
    /// The sentence during a walk has room of its own, on the smallest phone too.
    @Test(arguments: [CGSize(width: 327, height: 380), CGSize(width: 342, height: 560), CGSize(width: 700, height: 900)]) func theWalkLeavesRoomForItsSentence(_ size: CGSize) {
        let places = RaysShape.Places(size, margin: 24, sign: size.height * 0.4, under: 90)
        #expect(places.walk.maxY <= size.height - 90 + 0.5 && places.walk.height >= 40 && places.walk.minY > size.height * 0.4 && places.walk.minX >= 0 && places.walk.maxX <= size.width)
        #expect(RaysShape.Places(size, margin: 24, sign: size.height * 0.7, under: 90).walk.maxY <= size.height - 90 + 0.5, "under a tall sign too")
    }
    /// However tall the facts under the ring are, they're at the foot, the big words end above the ring, and nothing is printed over anything else. The ring stands in the middle, as far from the words as from the facts.
    @Test(arguments: [CGSize(width: 327, height: 300), CGSize(width: 354, height: 410), CGSize(width: 700, height: 900)]) func theFactsUnderTheRingHaveRoomOfTheirOwn(_ size: CGSize) {
        for told in stride(from: 0.0, through: 160, by: 20) {
            let most = RaysShape.Places(size, margin: 24, told: told).words, places = RaysShape.Places(size, margin: 24, sign: most, told: told)
            #expect(places.facts.height == told && abs(places.facts.maxY - size.height) < 0.5, "\(told) under it")
            #expect(most >= 40 && places.ring.width >= 44 && places.ring.minY >= most + 12.5 && places.ring.maxY <= places.facts.minY - (told > 0 ? 16 : 0) + 0.5, "\(told) under it")
            #expect(abs(places.ring.midX - size.width / 2) < 0.5)
        }
        let short = RaysShape.Places(size, margin: 24, sign: 60, told: 60); #expect(abs((short.ring.minY - 60) - (short.facts.minY - 16 - short.ring.maxY)) < 0.5, "halfway between them")
        func rays(_ told: CGFloat) -> CGFloat { RaysShape(minutes: 18, margin: 24, sign: 60, word: 100, flat: 0, out: 0, told: told).path(in: CGRect(origin: .zero, size: size)).boundingRect.midY }
        func ring(_ told: CGFloat) -> CGFloat { RaysShape.Places(size, margin: 24, sign: 60, told: told).ring.midY }
        #expect(abs((rays(40) - rays(0)) - (ring(40) - ring(0))) < 1, "the rays go wherever the ring does")
    }
}
