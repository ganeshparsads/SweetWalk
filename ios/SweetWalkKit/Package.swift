// swift-tools-version: 6.2
import PackageDescription

// The rules, the learning and the arithmetic build anywhere, so GitHub can check them on Linux.
// The drawing needs Apple's frameworks.
#if os(Linux)
let made = ["SweetWalkCore"], drawing: [Target] = []
#else
let made = ["SweetWalkCore", "SweetWalkDesign"], drawing: [Target] = [
    .target(name: "SweetWalkDesign", dependencies: ["SweetWalkCore"], resources: [.copy("Fonts"), .copy("Sounds")]),
    .executableTarget(name: "sweetwalk-art", dependencies: ["SweetWalkDesign"]),
    .testTarget(name: "SweetWalkDesignTests", dependencies: ["SweetWalkDesign"]),
]
#endif

let package = Package(
    name: "SweetWalkKit",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    // The app and its card on the lock screen draw. What opens a friend's knock only needs the rules.
    products: [.library(name: "SweetWalkKit", targets: made), .library(name: "SweetWalkCore", targets: ["SweetWalkCore"])],
    targets: [
        .target(name: "SweetWalkCore"),
        .testTarget(name: "SweetWalkCoreTests", dependencies: ["SweetWalkCore"]),
        .executableTarget(name: "sweetwalk-picks", dependencies: ["SweetWalkCore"]),
    ] + drawing
)
