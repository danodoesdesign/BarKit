// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "BarKit",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        // Tokens, the menu panel template, components, and the generic services
        // every menu bar app re-implements. No permissions beyond launch at login.
        .library(name: "BarKit", targets: ["BarKit"]),
        // Global hotkeys through a CGEvent tap. Needs the Accessibility grant, so
        // it is a separate product that apps opt into.
        .library(name: "BarKitHotkeys", targets: ["BarKitHotkeys"]),
        // Devices in 3D on the grid section, drawn with Metal: a ghost until they
        // are connected. A separate product because most menus have no use for it.
        .library(name: "BarKitDevices", targets: ["BarKitDevices"]),
        // Renders a menu offscreen to PNG with the popover chrome, for screenshots.
        .library(name: "BarKitPreviewRender", targets: ["BarKitPreviewRender"]),
        // Fakes and helpers for consumers' tests and previews.
        .library(name: "BarKitTestSupport", targets: ["BarKitTestSupport"]),
        .executable(name: "BarKitExample", targets: ["BarKitExample"]),
    ],
    targets: [
        .target(
            name: "BarKit",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI"),
            ]
        ),
        .target(
            name: "BarKitHotkeys",
            dependencies: ["BarKit"],
            linkerSettings: [
                .linkedFramework("ApplicationServices"),
                .linkedFramework("CoreGraphics"),
            ]
        ),
        .target(
            name: "BarKitDevices",
            dependencies: ["BarKit"],
            linkerSettings: [
                .linkedFramework("CoreText"),
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("SwiftUI"),
            ]
        ),
        .target(
            name: "BarKitPreviewRender",
            dependencies: ["BarKit"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
            ]
        ),
        .target(
            name: "BarKitTestSupport",
            dependencies: ["BarKit", "BarKitHotkeys"]
        ),
        // The catalogue of every component and state, shared by the example app,
        // the gallery renderer, and the completeness test. Not a product.
        .target(
            name: "BarKitGallery",
            dependencies: ["BarKit", "BarKitDevices", "BarKitHotkeys", "BarKitTestSupport"],
            path: "Examples/Gallery"
        ),
        // The reference app: the template layout with every component live.
        .executableTarget(
            name: "BarKitExample",
            dependencies: ["BarKitGallery"],
            path: "Examples/BarKitExample",
            exclude: ["Info.plist"]
        ),
        // swift run RenderGallery <dir>: PNGs of every gallery state, light and dark.
        .executableTarget(
            name: "RenderGallery",
            dependencies: ["BarKitGallery", "BarKitPreviewRender"],
            path: "Tools/RenderGallery"
        ),
        .testTarget(name: "BarKitTests", dependencies: ["BarKit", "BarKitTestSupport"]),
        .testTarget(name: "BarKitDevicesTests", dependencies: ["BarKitDevices"]),
        .testTarget(name: "BarKitHotkeysTests", dependencies: ["BarKitHotkeys", "BarKitTestSupport"]),
        .testTarget(name: "BarKitGalleryTests", dependencies: ["BarKitGallery"]),
    ],
    swiftLanguageModes: [.v6]
)
