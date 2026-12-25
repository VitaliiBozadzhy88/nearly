// swift-tools-version:6.1
import PackageDescription

let package = Package(
  name: "NearlyKit",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [
    .library(name: "NearlyCore", targets: ["NearlyCore"]),
    .library(name: "NearlyBackend", targets: ["NearlyBackend"]),
  ],
  dependencies: [
    .package(url: "https://github.com/supabase/supabase-swift.git", exact: "2.56.0")
  ],
  targets: [
    .target(name: "NearlyCore"),
    .target(
      name: "NearlyBackend",
      dependencies: ["NearlyCore", .product(name: "Supabase", package: "supabase-swift")]
    ),
    .testTarget(name: "NearlyCoreTests", dependencies: ["NearlyCore"]),
    .testTarget(name: "NearlyBackendTests", dependencies: ["NearlyBackend"]),
  ]
)
