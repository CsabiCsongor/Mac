// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KeyboardApp",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "KeyboardApp", targets: ["KeyboardApp"])
    ],
    targets: [
        .executableTarget(
            name: "KeyboardApp",
            path: "Sources/KeyboardApp",
            linkerSettings: [
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon")
            ]
        )
    ]
)
