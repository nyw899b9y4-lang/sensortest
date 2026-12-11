// swift-tools-version: 5.9

// Sensortest – iPhone-App (App-Playground-Paket).
// Öffnen mit Xcode 15+ oder Swift Playgrounds 4.4+ auf dem Mac.

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Sensortest",
    platforms: [
        .iOS("17.0")
    ],
    products: [
        .iOSApplication(
            name: "Sensortest",
            targets: ["AppModule"],
            bundleIdentifier: "com.lazarustechnologies.sensortest",
            teamIdentifier: "",
            displayVersion: "0.1",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .heart),
            accentColor: .presetColor(.pink),
            supportedDeviceFamilies: [
                .phone
            ],
            supportedInterfaceOrientations: [
                .portrait
            ],
            capabilities: [
                .camera(purposeString: "Die Kameras messen Ihren Puls am Gesicht und am Finger. Die Bilder bleiben auf dem iPhone und werden nicht gespeichert.")
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: "."
        )
    ]
)
