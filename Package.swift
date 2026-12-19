// swift-tools-version: 6.2
import Foundation
import PackageDescription

let sourcePath = "Sources/NetworkSpeedApp"
let coreSources = [
    "Formatters", "Models", "Services/NetworkInterfacePolicy.swift",
    "Services/NetworkTrafficMonitor.swift", "State/NetworkSpeedCalculator.swift"
]
let appSources = [
    "App.swift", "Views", "Services/LoginItemManager.swift",
    "Services/NetworkPathObserver.swift", "State/NetworkSpeedModel.swift"
]

// Command Line Tools ships the Swift Testing macros outside the default plugin directory.
func testingSettings() -> [SwiftSetting] {
    let toolchain = "/Library/Developer/CommandLineTools"
    let plugins = "\(toolchain)/usr/lib/swift/host/plugins/testing"
    guard FileManager.default.fileExists(atPath: "\(plugins)/libTestingMacros.dylib") else { return [] }

    let selection = Process()
    let output = Pipe()
    selection.executableURL = URL(fileURLWithPath: "/usr/bin/xcode-select")
    selection.arguments = ["-p"]
    selection.standardOutput = output
    guard (try? selection.run()) != nil else { return [] }
    selection.waitUntilExit()
    let directory = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    guard selection.terminationStatus == 0,
          directory.trimmingCharacters(in: .whitespacesAndNewlines) == toolchain else { return [] }
    return [.unsafeFlags(["-plugin-path", plugins])]
}

let package = Package(
    name: "NetworkSpeedApp",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "NetworkSpeedApp", targets: ["NetworkSpeedApp"])
    ],
    targets: [
        .target(name: "NetworkSpeedCore", path: sourcePath, exclude: appSources),
        .executableTarget(
            name: "NetworkSpeedApp",
            dependencies: ["NetworkSpeedCore"],
            path: sourcePath,
            exclude: coreSources
        ),
        .testTarget(
            name: "NetworkSpeedAppTests",
            dependencies: ["NetworkSpeedCore", "NetworkSpeedApp"],
            swiftSettings: testingSettings()
        )
    ]
)
