// Draws the icon into the repo: swift run sweetwalk-art <repo folder>
import AppKit
import SweetWalkCore
import SweetWalkDesign
import SwiftUI

guard CommandLine.arguments.count == 2 else { print("Usage: sweetwalk-art <repo folder>"); exit(2) }
let repo = URL(filePath: CommandLine.arguments[1])
func write(_ data: Data, _ path: String) throws {
    let url = repo.appending(path: path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
    print(path, data.count)
}
for icon in Artwork.icons {
    let image = ImageRenderer(content: Artwork.Icon(icon.look)).cgImage!
    // App icons can't have transparency, so draw onto an opaque page.
    let page = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    page.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    try write(NSBitmapImageRep(cgImage: page.makeImage()!).representation(using: .png, properties: [:])!, icon.path)
}
