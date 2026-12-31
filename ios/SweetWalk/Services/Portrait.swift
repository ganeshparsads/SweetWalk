import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// The photo someone picks for themselves. One small file on this phone, left out of backups. Nothing sends it anywhere.
struct Portrait: Sendable {
    var url = URL.applicationSupportDirectory.appending(path: "me.jpg")
    func load() -> UIImage? { (try? Data(contentsOf: url)).flatMap(UIImage.init(data:)) }
    func save(_ small: Data) { try? small.keep(at: url) }
    func remove() { try? FileManager.default.removeItem(at: url) }

    /// Small enough for a circle, the right way up, and without the place and time that cameras write into a photo.
    /// Nil if it isn't a picture.
    nonisolated static func shrink(_ data: Data) async -> Data? {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 640]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let file = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(file, small, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        return CGImageDestinationFinalize(file) ? out as Data : nil
    }
}
