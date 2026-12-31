import Foundation

/// Where a map looks, so that everything that's going to be on it has room. It's worked out here and not by the map, so it can be checked without one.
public struct Camera: Equatable, Sendable {
    /// The north west corner of what it shows, and how much of the flat map one point on the screen takes up.
    public let corner: Flat, scale: Double
    /// In points.
    public let width, height: Double
    /// How far one point on the screen is on the ground.
    public let meters: Double

    /// Everything in the middle of the room there is, and never so close that a street fills the screen. `margin` stays free all round, and `foot` at the bottom, where the map says whose it is.
    /// Nil without anywhere to look, or without the room for it.
    public init?(fitting dots: [Dot], width: Double, height: Double, margin: Double, foot: Double) {
        let points = dots.map { Flat($0) }, xs = points.map(\.x), ys = points.map(\.y), wide = width - margin * 2, high = height - margin - foot
        guard let west = xs.min(), let east = xs.max(), let north = ys.min(), let south = ys.max(), wide > 0, high > 0 else { return nil }
        self.width = width; self.height = height
        scale = max((east - west) / wide, (south - north) / high, Square.side / 1100)
        corner = Flat(x: (west + east) / 2 - width / 2 * scale, y: (north + south) / 2 - (margin + high / 2) * scale)
        meters = scale * Flat(x: 0, y: (north + south) / 2).around
    }
    /// Everywhere they've been. Somewhere another town over is in the list, not squeezed onto the map.
    public init?(everywhere places: [Place], width: Double, height: Double, margin: Double, foot: Double) {
        let known = places.compactMap(\.at), near = known.first.map { first in known.filter { $0.meters(to: first) < 6000 } } ?? []
        let ways = places.filter { $0.at.map(near.contains) ?? false }.compactMap(\.trail).flatMap(\.dots)
        self.init(fitting: near + ways, width: width, height: height, margin: margin, foot: foot)
    }
}
