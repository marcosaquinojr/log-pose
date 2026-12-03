// swift-tools-version:5.9
// Build do Log Pose pelo SwiftPM (o ./install.sh chama `swift build` e monta o .app).
import PackageDescription

let package = Package(
  name: "LogPose",
  platforms: [.macOS(.v14)],
  dependencies: [
    // Atualizações automáticas. Versão exata para o build ser reproduzível.
    .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1"),
  ],
  targets: [
    .executableTarget(
      name: "LogPose",
      dependencies: [.product(name: "Sparkle", package: "Sparkle")],
      path: "Sources",
      linkerSettings: [
        // O Sparkle.framework vai em LogPose.app/Contents/Frameworks.
        .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
        .linkedFramework("IOKit"), .linkedFramework("ServiceManagement"),
      ]
    ),
  ]
)
