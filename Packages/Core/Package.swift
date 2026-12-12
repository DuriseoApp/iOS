// swift-tools-version: 6.0
// 둘이서 iOS: Core 패키지. 구조와 의존 규칙은 docs/ARCHITECTURE.md, 모듈 표는 docs/MODULES.md
import PackageDescription

let package = Package(
    name: "Core",
    defaultLocalization: "ko",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "CoreCommon", targets: ["CoreCommon"]),
        .library(name: "CoreDesignSystem", targets: ["CoreDesignSystem"]),
        .library(name: "CoreAds", targets: ["CoreAds"]),
    ],
    dependencies: [
        .package(path: "../Domain"),
    ],
    targets: [
        .target(name: "CoreCommon", dependencies: [.product(name: "Domain", package: "Domain")]),
        .testTarget(name: "CoreCommonTests", dependencies: ["CoreCommon"]),
        .target(name: "CoreDesignSystem", dependencies: [.product(name: "Domain", package: "Domain")], resources: [.process("Resources")]),
        .testTarget(name: "CoreDesignSystemTests", dependencies: ["CoreDesignSystem", .product(name: "Domain", package: "Domain")]),
        .target(name: "CoreAds", dependencies: [.product(name: "Domain", package: "Domain")]),
        .testTarget(name: "CoreAdsTests", dependencies: ["CoreAds"]),
    ]
)
