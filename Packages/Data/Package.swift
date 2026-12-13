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
        .package(url: "https://github.com/groue/GRDB.swift.git", .upToNextMinor(from: "7.12.1")),
    ],
    targets: [
        .target(name: "DataRemote", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core")]),
        .testTarget(name: "DataRemoteTests", dependencies: ["DataRemote", .product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core")]),
        .target(name: "DataLocal", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), .product(name: "GRDB", package: "GRDB.swift")]),
        .testTarget(name: "DataLocalTests", dependencies: ["DataLocal", .product(name: "Domain", package: "Domain"), .product(name: "GRDB", package: "GRDB.swift")]),
        .target(name: "DataRepository", dependencies: [.product(name: "Domain", package: "Domain"), .product(name: "CoreCommon", package: "Core"), "DataRemote", "DataLocal"]),
        .testTarget(name: "DataRepositoryTests", dependencies: ["DataRepository", "DataRemote", "DataLocal", .product(name: "Domain", package: "Domain")]),
    ]
)
