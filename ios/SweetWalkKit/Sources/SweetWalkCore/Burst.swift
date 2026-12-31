import Foundation

/// The minutes of a walk, drawn as rays: one for every minute, the whole way through.
/// They stand round the number as a ring, lie side by side as the walk, and burst out from behind the word at the end.
public enum Burst {
    public struct Point: Equatable, Sendable { public var x, y: Double }
    /// The app has one shape of ray: round at both ends, and narrower toward the middle of whatever it stands around. Its round ends are around `x`, `y` and the point `length` further along `angle`, where zero is straight up and more is clockwise.
    public struct Ray: Equatable, Sendable {
        public var x, y, angle, length: Double
        /// Half its width where it starts, and half where it ends.
        public var narrow, wide: Double
        /// What both ends have on top of that.
        public var soft: Double
        /// Only what's built with the app makes rays of its own: the oval round a label does.
        package init(x: Double, y: Double, angle: Double, length: Double, narrow: Double, wide: Double, soft: Double) { (self.x, self.y, self.angle, self.length, self.narrow, self.wide, self.soft) = (x, y, angle, length, narrow, wide, soft) }

        /// What it takes up: two corners at the narrow end, then two at the wide end. The round ends touch both of those sides.
        public var corners: [Point] {
            let s = sin(angle), c = -cos(angle)
            func at(_ r: Double, _ side: Double) -> Point { .init(x: x + s * r - c * side, y: y + c * r + s * side) }
            let near = narrow + soft, far = wide + soft
            return [at(-near, near), at(length + far, far), at(length + far, -far), at(-near, -near)]
        }
        /// Part of the way from this ray to another. It turns, moves and grows on the way.
        public func toward(_ o: Ray, _ t: Double) -> Ray {
            Ray(x: lerp(x, o.x, t), y: lerp(y, o.y, t), angle: lerp(angle, o.angle, t), length: lerp(length, o.length, t), narrow: lerp(narrow, o.narrow, t), wide: lerp(wide, o.wide, t), soft: lerp(soft, o.soft, t))
        }
    }

    /// From `near` to `far` with its round ends.
    static func ray(_ x: Double, _ y: Double, _ angle: Double, from near: Double, to far: Double, narrow: Double, wide: Double) -> Ray {
        Ray(x: x + sin(angle) * (near + narrow), y: y - cos(angle) * (near + narrow), angle: angle, length: max(0, far - near - narrow - wide), narrow: narrow, wide: wide, soft: 0)
    }

    /// Round a number, long and short in turn. `inner` is the share of the circle left clear for the number, and `outer` how far out they go. A short one goes `short` of the way, and none is thicker than `thick` of its length.
    /// The first ray is the one just after the bottom, so the ring can open there and lie flat.
    public static func round(_ count: Int, size: Double, inner: Double = 0.66, outer: Double = 0.94, short: Double = 0.6, thick: Double = 0.19) -> [Ray] {
        let n = max(1, count), half = size / 2, near = half * inner, far = half * outer, long = far - near
        let wide = min(0.42 * .pi * far / Double(n), thick * long), narrow = wide * min(0.55, inner / outer)
        return (0..<n).map { i in
            let place = i - n / 2, angle: Double = 2 * .pi * Double(place) / Double(n), share = place % 2 == 0 ? 1 : short
            return ray(half, half, angle, from: near, to: near + long * share, narrow: narrow, wide: lerp(narrow, wide, share))
        }
    }

    /// Side by side, long and short in turn, from edge to edge: the walk. They stand on their narrow ends.
    public static func line(_ count: Int, width: Double, height: Double) -> [Ray] {
        let n = max(1, count), step = width / (Double(n) - 0.42), wide = min(step * 0.29, height * 0.12), narrow = wide * 0.55
        let apart = n > 1 ? (width - wide * 2) / Double(n - 1) : 0
        return (0..<n).map { i in ray(n > 1 ? wide + apart * Double(i) : width / 2, height, 0, from: 0, to: height * (i % 2 == 0 ? 1 : 0.66), narrow: narrow, wide: wide) }
    }

    /// Out from behind a word that reaches both edges, one above it and one below in turn. `grown` runs from 0 to 1.
    public static func shout(_ count: Int, width: Double, height: Double, word: Double, grown: Double = 1) -> [Ray] {
        let n = max(2, count), unit = width / 390, clear = word / 2 + 20 * unit
        guard width > 0, height / 2 > clear + 34 * unit else { return [] }
        let spread = atan((width / 2 - 26 * unit) / clear) * 0.97, above = (n + 1) / 2, below = n / 2
        return (0..<n).map { i in
            let down = i % 2 == 1, many = down ? below : above, place = i / 2
            // Zero is straight up above the word and straight down below it.
            let lean = many == 1 ? 0 : -spread + 2 * spread * Double(place) / Double(many - 1), near = clear / cos(lean)
            let edge = min((height / 2 - 22 * unit) / cos(lean), (width / 2 - 10 * unit) / max(1e-6, abs(sin(lean))))
            let far = max(near + 12 * unit, near + (edge - near) * (place % 2 == 0 ? 1 : 0.66)), reach = near + (far - near) * max(0.02, grown)
            let angle = !down ? lean : lean <= 0 ? -.pi - lean : .pi - lean
            return ray(width / 2, height / 2, angle, from: near, to: reach, narrow: 3.4 * unit, wide: min(3.4 * unit + (reach - near) * 0.045, 6.8 * unit))
        }
    }

    /// YOU'RE READY, this many seconds after its board came up. The word grows out of nothing, a little too far and back again, and the rays fly out from behind it one after another. Then one ripple runs down through them, and that's all.
    public static func setOff(_ rays: [Ray], after seconds: Double) -> [Ray] {
        guard seconds < settled else { return rays }
        return rays.enumerated().map { i, ray in
            let since = seconds - 0.42, left = 1 - min(1, max(0, (since - Double(i) * 0.012) / 0.6)), ripple = since - 1 - abs(ray.angle) * 0.16
            var behind = ray; behind.x -= sin(ray.angle) * 70; behind.y += cos(ray.angle) * 70; behind.length = 0
            var now = behind.toward(ray, 1 - left * left * left)
            if ripple > 0, ripple < .pi / 5 { now.length += sin(ripple * 5) * 9 }
            return now
        }
    }
    /// How large the word is by then, and how much of it can be seen.
    public static func risen(after seconds: Double) -> (size: Double, shown: Double) {
        func out(_ t: Double) -> Double { 1 - (1 - t) * (1 - t) }
        let t = min(1, max(0, (seconds - 0.16) / 0.52)), up = min(1, t / 0.7)
        return t < 0.7 ? (lerp(0.55, 1.06, out(up)), out(up)) : (lerp(1.06, 1, out((t - 0.7) / 0.3)), 1)
    }
    /// How long until all of it is still.
    public static let settled = 2.6
}

public func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
