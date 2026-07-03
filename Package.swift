// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SuperWispr",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "SuperWispr",
            path: "Sources/SuperWispr",
            linkerSettings: [
                .linkedFramework("CoreAudio"),
                .linkedFramework("AVFoundation"),
            ]
        )
    ]
)
