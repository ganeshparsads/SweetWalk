import AppKit
import SweetWalkCore
import SwiftUI
import Testing
@testable import SweetWalkDesign

private let repo = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

/// What iOS and the App Store take, and what somebody counts on the lock screen.
struct ArtworkTests {
    /// Apple turns down an icon of another size, and one that can be seen through.
    @Test func everyIconIsOneThatAppleTakes() throws {
        #expect(!Artwork.icons.isEmpty)
        for icon in Artwork.icons {
            let saved = try #require(NSBitmapImageRep(data: Data(contentsOf: repo.appending(path: icon.path)))?.cgImage, "\(icon.path)")
            #expect(saved.width == 1024 && saved.height == 1024, "\(icon.path): \(saved.width) by \(saved.height)"); #expect([.none, .noneSkipLast, .noneSkipFirst].contains(saved.alphaInfo), "\(icon.path) can be seen through")
        }
    }
    /// Without its color the app opens on white. There's no picture on it, because the footsteps come first.
    @Test func everythingOnTheLaunchScreenIsThere() throws {
        let folder = repo.appending(path: "ios/SweetWalk/Assets.xcassets"), plist = try #require(PropertyListSerialization.propertyList(from: Data(contentsOf: repo.appending(path: "ios/SweetWalk/Info.plist")), format: nil) as? [String: Any])
        #expect(plist["UILaunchScreen"] as? [String: String] == ["UIColorName": "LaunchGround"])
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "LaunchGround.colorset/Contents.json").path(percentEncoded: false)))
    }
    /// The lock screen has the same rays as the walk's own board, and a glance can count them.
    @Test(arguments: [3, 14, 25, 40]) func theLockScreenHasARayForEveryMinute(_ minutes: Int) {
        let card = CGRect(x: 10, y: 5, width: 325, height: 30), path = LineShape(minutes: minutes).path(in: card), rays = path.cgPath.componentsSeparated()
        #expect(rays.count == minutes); #expect(card.insetBy(dx: -0.01, dy: -0.01).contains(path.boundingRect), "\(path.boundingRect)")
        let sides = rays.map(\.boundingBoxOfPath).sorted { $0.minX < $1.minX }; for (a, b) in zip(sides, sides.dropFirst()) { #expect(b.minX - a.maxX > 2, "\(minutes): there's room between them") }
    }
}
