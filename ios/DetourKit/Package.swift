// swift-tools-version: 6.2
import PackageDescription

// The rules, the learning and the arithmetic build anywhere, so GitHub can check them on Linux.
// The drawing needs Apple's frameworks.
#if os(Linux)
let made = ["DetourCore"], drawing: [Target] = []
#else
let made = ["DetourCore", "DetourDesign"], drawing: [Target] = [
    .target(name: "DetourDesign", dependencies: ["DetourCore"], resources: [.copy("Fonts"), .copy("Sounds")]),
    .executableTarget(name: "detour-art", dependencies: ["DetourDesign"]),
    .testTarget(name: "DetourDesignTests", dependencies: ["DetourDesign"]),
]
#endif

let package = Package(
    name: "DetourKit",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    // The app and its card on the lock screen draw. What opens a friend's knock only needs the rules.
    products: [.library(name: "DetourKit", targets: made), .library(name: "DetourCore", targets: ["DetourCore"])],
    targets: [
        .target(name: "DetourCore"),
        .testTarget(name: "DetourCoreTests", dependencies: ["DetourCore"]),
        .executableTarget(name: "detour-picks", dependencies: ["DetourCore"]),
    ] + drawing
)
