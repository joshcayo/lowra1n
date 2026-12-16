// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "l0wra1n",
    platforms: [
        .iOS(.v16)
    ],
    products: [
        .library(name: "l0wra1nCore", targets: ["l0wra1nCore"]),
        .executable(name: "l0wra1n", targets: ["l0wra1nApp"])
    ],
    dependencies: [],
    targets: [
        .target(
            name: "l0wra1nCore",
            path: "Sources/l0wra1nCore",
            resources: [
                .copy("Resources/IconPack"),
                .copy("Resources/Wallpapers")
            ]
        ),
        .executableTarget(
            name: "l0wra1nApp",
            dependencies: ["l0wra1nCore"],
            path: "Sources/l0wra1nUI",
            plist: [
                "CFBundleIdentifier": "com.joshcayo.l0wra1n",
            ],
        ),
        .testTarget(
            name: "l0wra1nTests",
            dependencies: ["l0wra1nCore"],
            path: "Tests"
        )
    ]
)
