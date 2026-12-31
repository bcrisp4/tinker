// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "Runtime",
  platforms: [.macOS(.v14)],
  products: [
    .library(name: "Conversation", targets: ["Conversation"]),
    .library(name: "PiRPC", targets: ["PiRPC"]),
    .library(name: "LocalHost", targets: ["LocalHost"]),
  ],
  targets: [
    .target(name: "Conversation"),
    .target(name: "PiRPC", dependencies: ["Conversation"]),
    .target(name: "LocalHost", dependencies: ["Conversation"]),
    .testTarget(name: "RuntimeTests", dependencies: ["Conversation", "PiRPC", "LocalHost"]),
  ]
)
