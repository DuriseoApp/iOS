// swift-tools-version: 6.0
// 둘이서 iOS: Feature 패키지. 구조와 의존 규칙은 docs/ARCHITECTURE.md, 모듈 표는 docs/MODULES.md
import PackageDescription

let package = Package(
    name: "Feature",
    defaultLocalization: "ko",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "FeatureAuth", targets: ["FeatureAuth"]),
        .library(name: "FeatureCalendar", targets: ["FeatureCalendar"]),
        .library(name: "FeatureAnniversary", targets: ["FeatureAnniversary"]),
        .library(name: "FeatureMemo", targets: ["FeatureMemo"]),
        .library(name: "FeatureCouple", targets: ["FeatureCouple"]),
        .library(name: "FeatureNotification", targets: ["FeatureNotification"]),
        .library(name: "FeatureSettings", targets: ["FeatureSettings"]),
        .library(name: "FeatureAppOps", targets: ["FeatureAppOps"]),
        .library(name: "FeatureMain", targets: ["FeatureMain"]),
    ],
    dependencies: [
        .package(path: "../Domain"),
        .package(path: "../Core"),
    ],
    targets: [
        .target(name: "FeatureAuth", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), .product(name: "CoreDesignSystem", package: "Core")], resources: [.process("Resources")]),
        .testTarget(name: "FeatureAuthTests", dependencies: ["FeatureAuth", .product(name: "Domain", package: "Domain"), .product(name: "CoreDesignSystem", package: "Core")]),
        .target(name: "FeatureCalendar", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), .product(name: "CoreDesignSystem", package: "Core")], resources: [.process("Resources")]),
        .testTarget(name: "FeatureCalendarTests", dependencies: ["FeatureCalendar", .product(name: "Domain", package: "Domain"), .product(name: "CoreDesignSystem", package: "Core")]),
        .target(name: "FeatureAnniversary", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), .product(name: "CoreDesignSystem", package: "Core"), .product(name: "CoreAds", package: "Core")], resources: [.process("Resources")]),
        .testTarget(name: "FeatureAnniversaryTests", dependencies: ["FeatureAnniversary", .product(name: "Domain", package: "Domain"), .product(name: "CoreDesignSystem", package: "Core")]),
        .target(name: "FeatureMemo", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), .product(name: "CoreDesignSystem", package: "Core"), .product(name: "CoreAds", package: "Core")], resources: [.process("Resources")]),
        .testTarget(name: "FeatureMemoTests", dependencies: ["FeatureMemo", .product(name: "Domain", package: "Domain"), .product(name: "CoreDesignSystem", package: "Core")]),
        .target(name: "FeatureCouple", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), .product(name: "CoreDesignSystem", package: "Core")], resources: [.process("Resources")]),
        .testTarget(name: "FeatureCoupleTests", dependencies: ["FeatureCouple", .product(name: "Domain", package: "Domain"), .product(name: "CoreDesignSystem", package: "Core")]),
        .target(name: "FeatureNotification", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), .product(name: "CoreDesignSystem", package: "Core")], resources: [.process("Resources")]),
        .testTarget(name: "FeatureNotificationTests", dependencies: ["FeatureNotification", .product(name: "Domain", package: "Domain"), .product(name: "CoreDesignSystem", package: "Core")]),
        .target(name: "FeatureSettings", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), .product(name: "CoreDesignSystem", package: "Core"), .product(name: "CoreAds", package: "Core")], resources: [.process("Resources")]),
        .testTarget(name: "FeatureSettingsTests", dependencies: ["FeatureSettings", .product(name: "Domain", package: "Domain"), .product(name: "CoreDesignSystem", package: "Core")]),
        .target(name: "FeatureAppOps", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), .product(name: "CoreDesignSystem", package: "Core")], resources: [.process("Resources")]),
        .testTarget(name: "FeatureAppOpsTests", dependencies: ["FeatureAppOps", .product(name: "Domain", package: "Domain")]),
        .target(name: "FeatureMain", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), .product(name: "CoreDesignSystem", package: "Core"), "FeatureAuth", "FeatureCalendar", "FeatureAnniversary", "FeatureMemo", "FeatureCouple", "FeatureNotification", "FeatureSettings", "FeatureAppOps"], resources: [.process("Resources")]),
        .testTarget(name: "FeatureMainTests", dependencies: ["FeatureMain", .product(name: "Domain", package: "Domain"), .product(name: "CoreDesignSystem", package: "Core")]),
    ]
)
