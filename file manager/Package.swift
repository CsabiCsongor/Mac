// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FileManagerApp",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "FileManagerApp", targets: ["FileManagerApp"])
    ],
    targets: [
        .executableTarget(
            name: "FileManagerApp",
            path: "Sources/FileManagerApp"
        )
    ]
)
