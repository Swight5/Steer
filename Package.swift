// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Steer",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "SteerCore", targets: ["SteerCore"]),
        .executable(name: "Steer", targets: ["SteerApp"]),
        .executable(name: "SteerSelfTest", targets: ["SteerSelfTest"])
    ],
    targets: [
        .target(
            name: "SteerCore",
            dependencies: [],
            linkerSettings: [
                .linkedFramework("CoreMotion"),
                .linkedFramework("IOBluetooth"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("Vision"),
                .linkedFramework("MediaPlayer"),
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon")
            ]
        ),
        .executableTarget(
            name: "SteerApp",
            dependencies: ["SteerCore"],
            linkerSettings: [
                .linkedFramework("SceneKit")
            ]
        ),
        .executableTarget(
            name: "SteerSelfTest",
            dependencies: ["SteerCore"]
        )
    ]
)
