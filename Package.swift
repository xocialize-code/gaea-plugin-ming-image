// swift-tools-version: 6.2
import PackageDescription

// gaea-plugin-ming-image: inclusionAI's Ming-Image 0.2 Design and Design-Layer (MIT) as a Gaea plugin. One worker executable built on
// GaeaPluginKit over ming-image-swift, packaged as a signed .gaeaplugin by scripts/build-plugin.sh.
//
// ming-inproc is not part of the plugin: it runs the same package in-process through MLXServeEngine, with the same
// dependency resolution, as the reference a run through Gaea is compared against.
//
// GAEA_PLUGIN_KIT_PATH points the kit at a local checkout while you work on both.
let kitPath = Context.environment["GAEA_PLUGIN_KIT_PATH"]

let package = Package(
    name: "gaea-plugin-ming-image",
    platforms: [.macOS(.v26)], // mlx-engine-swift's MLXToolKit requires macOS 26
    dependencies: [
        kitPath.map { .package(path: $0) }
            ?? .package(url: "https://github.com/xocialize-code/gaea-plugin-kit.git", from: "0.14.1"), // 0.14.1 on: the manifest names the engine actually linked (AB-L-0366)
        .package(url: "https://github.com/xocialize/ming-image-swift.git", exact: "0.5.0"), // Design and Design-Layer are Ming-Image 0.2; opaque requests flattened over white; admits mlx-swift 0.33.x (ml-explore from 0.32.3)
        // mlx-engine-swift 0.82.1, the first on the fleet's mlx-swift 0.33.1.
        .package(url: "https://github.com/xocialize/mlx-engine-swift.git", from: "0.82.1"),
        // The fleet's mlx-swift fork, as mlx-engine-swift 0.82.1 takes it: 0.33.1 is upstream 0.33.0 with the vendored
        // MLX's head-dim-split SDPA routes off, which abort or give wrong attention on M5 (AB-D-0264, AB-R-1009). Named
        // at the root so no dependency's ml-explore URL wins and builds the unpatched one.
        .package(url: "https://github.com/xocialize/mlx-swift", from: "0.33.1"),
    ],
    targets: [
        .target(
            name: "MingPlugin",
            dependencies: [
                .product(name: "GaeaPluginKit", package: "gaea-plugin-kit"),
                .product(name: "MLXMingImage", package: "ming-image-swift"),
                .product(name: "MingImage", package: "ming-image-swift"),
                .product(name: "MLXToolKit", package: "mlx-engine-swift"),
            ]
        ),
        .executableTarget(
            name: "gaea-ming-image-worker",
            dependencies: [
                "MingPlugin",
                .product(name: "GaeaPluginKit", package: "gaea-plugin-kit"),
            ]
        ),
        .executableTarget(
            name: "ming-inproc",
            dependencies: [
                "MingPlugin",
                .product(name: "MLXMingImage", package: "ming-image-swift"),
                .product(name: "MLXToolKit", package: "mlx-engine-swift"),
                .product(name: "MLXServeCore", package: "mlx-engine-swift"),
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        // Model-free checks of the plugin's own logic (synthetic images; no weights, no GPU).
        .testTarget(
            name: "MingPluginTests",
            dependencies: [
                "MingPlugin",
                .product(name: "MLXMingImage", package: "ming-image-swift"),
                .product(name: "MLXToolKit", package: "mlx-engine-swift"),
            ]
        ),
    ]
)
