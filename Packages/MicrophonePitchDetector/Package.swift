// swift-tools-version:5.9

import PackageDescription

let package = Package(
    name: "MicrophonePitchDetector",
    platforms: [.macOS(.v13), .iOS(.v16), .watchOS(.v9)],
    products: [
        .library(name: "MicrophonePitchDetector", targets: ["MicrophonePitchDetector"])
    ],
    targets: [
        .executableTarget(
            name: "pitchbench",
            dependencies: ["PitchRecording"]
        ),
        .target(
            name: "PitchRecording",
            dependencies: ["MicrophonePitchDetector"]
        ),
        .target(name: "MicrophonePitchDetector"),
        .testTarget(
            name: "MicrophonePitchDetectorTests",
            dependencies: [
                "PitchRecording"
            ],
            exclude: [
                "Resources",
                "__Snapshots__"
            ]
        )
    ]
)
