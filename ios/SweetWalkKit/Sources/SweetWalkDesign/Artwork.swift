#if canImport(SwiftUI)
import SweetWalkCore
import SwiftUI

/// Everything drawn outside the app, from the same geometry as the app. `sweetwalk-art` writes these files into the
/// repo, and a test fails if a committed file no longer matches what this code draws.
public enum Artwork {
    /// The app icon: the shoe print, and rays behind it that run off the edges.
    public struct Icon: View {
        public enum Look: CaseIterable, Sendable { case light, dark, tinted }
        let look: Look
        public init(_ look: Look) { self.look = look }
        public var body: some View {
            let ground: Color = switch look { case .light: Paint.brand.groundColor; case .dark: Color(hex: 0x2B0820); case .tinted: Color(hex: 0x1C1C1C) }
            let paint: Color = switch look { case .light, .dark: Paint.brand.paintColor; case .tinted: Color(hex: 0xEBEBEB) }
            let rays: Color = switch look { case .light: Color(hex: 0x6E2752); case .dark: Paint.brand.groundColor; case .tinted: Color(hex: 0x3A3A3A) }
            ZStack { LogoShape(.icon, .rays).foregroundStyle(rays); LogoShape(.icon).foregroundStyle(paint) }.frame(width: 1024, height: 1024).background(ground)
        }
    }

    /// Path inside the repo, and what belongs there.
    public static let icons: [(path: String, look: Icon.Look)] = {
        let folder = "ios/SweetWalk/Assets.xcassets/AppIcon.appiconset/"
        return [(folder + "AppIcon.png", .light), (folder + "AppIcon-Dark.png", .dark), (folder + "AppIcon-Tinted.png", .tinted)]
    }()
}
#endif
