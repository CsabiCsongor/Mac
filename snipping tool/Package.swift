// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SnippingToolApp",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "SnippingToolApp", targets: ["SnippingToolApp"])
    ],
    targets: [
        .executableTarget(
            name: "SnippingToolApp",
            path: "Sources/SnippingToolApp",
            linkerSettings: [
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("UniformTypeIdentifiers")
            ]
        )
    ]
)
