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
        // Obj-C target for hotd0g/Wallpaper bridges
        .target(
            name: "l0wra1nCoreObjC",
            path: "Sources/l0wra1nCoreObjC",
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath(".")
            ]
        ),
        // Swift target depending on Obj-C
        .target(
            name: "l0wra1nCore",
            dependencies: ["l0wra1nCoreObjC"],
            path: "Sources/l0wra1nCore",
            resources: [
                .copy("Resources/IconPack"),
                .copy("Resources/Wallpapers")
            ],
            swiftSettings: [
                .unsafeFlags(["-import-objc-header", "Sources/l0wra1nCore/l0wra1nCore-Bridging-Header.h"])
            ]
        ),
        .executableTarget(
            name: "l0wra1nApp",
            dependencies: ["l0wra1nCore"],
            path: "Sources/l0wra1nUI"
        )
    ]
)