// swift-tools-version: 5.9
// The iOS half of the touchque_flutter plugin (Swift Package Manager, Flutter's default).
// The SDK itself is the touchque-ios package (TouchqueBridge product): 1.0.x, released
// together with this plugin.
// TOUCHQUE_IOS_PATH=/absolute/path/to/touchque-ios builds against a local clone of
// https://github.com/Touchque/touchque-ios instead (the folder must be named touchque-ios).

import PackageDescription

let touchque: Package.Dependency = Context.environment["TOUCHQUE_IOS_PATH"].map { .package(path: $0) }
    ?? .package(url: "https://github.com/Touchque/touchque-ios.git", .upToNextMinor(from: "1.0.0"))

let package = Package(
    name: "touchque_flutter",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .library(name: "touchque-flutter", targets: ["touchque_flutter"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        touchque,
    ],
    targets: [
        .target(
            name: "touchque_flutter",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "TouchqueBridge", package: "touchque-ios"),
            ]
        )
    ]
)
