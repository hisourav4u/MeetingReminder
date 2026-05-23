// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MeetingReminder",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MeetingReminder", targets: ["MeetingReminder"])
    ],
    targets: [
        .executableTarget(
            name: "MeetingReminder",
            path: "MeetingReminder",
            exclude: [
                "Resources/Info.plist",
                "Resources/MeetingReminder.entitlements"
            ],
            swiftSettings: [
                .unsafeFlags(["-strict-concurrency=minimal"])
            ]
        )
    ]
)
