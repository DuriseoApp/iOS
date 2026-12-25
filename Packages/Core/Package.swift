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
        // 소셜 로그인 SDK (단위 2 결정 5). 버전은 CI로 확인한 최신 안정판
        .package(url: "https://github.com/google/GoogleSignIn-iOS.git", .upToNextMinor(from: "10.1.0")),
        .package(url: "https://github.com/kakao/kakao-ios-sdk.git", .upToNextMinor(from: "2.30.0")),
        // 광고 SDK (단위 10, FR-AD). CoreAds만 쓴다. 버전은 CI로 확인한 최신 안정판
        .package(url: "https://github.com/googleads/swift-package-manager-google-mobile-ads.git", .upToNextMinor(from: "13.13.0")),
    ],
    targets: [
        .target(name: "CoreCommon", dependencies: [
            .product(name: "Domain", package: "Domain"),
            .product(name: "GoogleSignIn", package: "GoogleSignIn-iOS"),
            .product(name: "KakaoSDKCommon", package: "kakao-ios-sdk"),
            .product(name: "KakaoSDKAuth", package: "kakao-ios-sdk"),
            .product(name: "KakaoSDKUser", package: "kakao-ios-sdk"),
        ]),
        .testTarget(name: "CoreCommonTests", dependencies: ["CoreCommon"]),
        .target(name: "CoreDesignSystem", dependencies: [.product(name: "Domain", package: "Domain")], resources: [.process("Resources")]),
        .testTarget(name: "CoreDesignSystemTests", dependencies: ["CoreDesignSystem", .product(name: "Domain", package: "Domain")]),
        .target(name: "CoreAds", dependencies: [
            "CoreCommon",
            "CoreDesignSystem",
            .product(name: "GoogleMobileAds", package: "swift-package-manager-google-mobile-ads"),
        ], resources: [.process("Resources")]),
        .testTarget(name: "CoreAdsTests", dependencies: ["CoreAds", "CoreCommon"]),
    ]
)
