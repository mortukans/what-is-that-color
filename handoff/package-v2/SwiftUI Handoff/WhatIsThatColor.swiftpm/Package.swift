// swift-tools-version: 5.9
// What is that color? — SwiftUI design handoff.
// Open in Xcode 16+ (File › Open… › WhatIsThatColor.swiftpm) or Swift Playgrounds 4.5+. No third-party dependencies.
import PackageDescription
import AppleProductTypes

let package = Package(
    name: "WhatIsThatColor",
    platforms: [.iOS("17.0")],
    products: [
        .iOSApplication(
            name: "What Color?",
            targets: ["AppModule"],
            bundleIdentifier: "com.example.whatisthatcolor",
            teamIdentifier: "",
            displayVersion: "1.0",
            bundleVersion: "1",
            appIcon: .asset("AppIcon"),
            accentColor: .asset("ink"),
            supportedDeviceFamilies: [.phone],
            supportedInterfaceOrientations: [.portrait, .landscapeLeft, .landscapeRight],
            capabilities: [
                .camera(purposeString: "The camera shows live colors. Frames are analyzed on your iPhone and never saved."),
                .photoLibrary(purposeString: "Only the photo you pick is shared with the app.")
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: ".",
            exclude: ["README.md"],
            resources: [.process("Resources")]
        )
    ]
)
