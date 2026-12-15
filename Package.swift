// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "OrcaPet",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "OrcaPetCore"),
        .executableTarget(name: "OrcaPet", dependencies: ["OrcaPetCore"]),
        .testTarget(
            name: "OrcaPetCoreTests",
            dependencies: ["OrcaPetCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
