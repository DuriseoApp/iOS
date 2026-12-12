// swift-tools-version: 6.0
// 둘이서 iOS: Data 패키지. 구조와 의존 규칙은 docs/ARCHITECTURE.md, 모듈 표는 docs/MODULES.md
import PackageDescription

let package = Package(
    name: "Data",
    defaultLocalization: "ko",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "DataRemote", targets: ["DataRemote"]),
        .library(name: "DataLocal", targets: ["DataLocal"]),
        .library(name: "DataRepository", targets: ["DataRepository"]),
    ],
    dependencies: [
        .package(path: "../Domain"),
        .package(path: "../Core"),
    ],
    targets: [
        .target(name: "DataRemote", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core")]),
        .testTarget(name: "DataRemoteTests", dependencies: ["DataRemote"]),
        .target(name: "DataLocal", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core")]),
        .testTarget(name: "DataLocalTests", dependencies: ["DataLocal"]),
        .target(name: "DataRepository", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), "DataRemote", "DataLocal"]),
        .testTarget(name: "DataRepositoryTests", dependencies: ["DataRepository"]),
    ]
)
