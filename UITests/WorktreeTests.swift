import XCTest

final class WorktreeTests: XCTestCase {
  @MainActor
  func testParallelSessions() throws {
    continueAfterFailure = false
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let app = try launch(root)
    defer { app.terminate() }
    let file = root.appending(path: "Demo Project/README.md")
    start(app, name: "Alpha")
    send(app, "Edit Alpha")
    XCTAssertTrue(
      app.staticTexts["Edited Alpha"].waitForExistence(timeout: 12), app.debugDescription)
    review(app, addition: "Alpha")
    send(app, "Wait for me")
    XCTAssertTrue(app.staticTexts["Waiting for your signal."].waitForExistence(timeout: 10))
    app.buttons["newSession"].click()
    start(app, name: "Beta")
    send(app, "Edit Beta")
    XCTAssertTrue(app.staticTexts["Edited Beta"].waitForExistence(timeout: 12))
    review(app, addition: "Beta")
    window(app, "Review")
    app.buttons["session-Alpha"].click()
    XCTAssertTrue(app.buttons["stop"].waitForExistence(timeout: 5))
    app.buttons["stop"].click()
    XCTAssertTrue(app.staticTexts["Stopped"].waitForExistence(timeout: 8))
    app.buttons["session-Beta"].click()

    let trees = try FileManager.default.contentsOfDirectory(
      at: root.appending(path: "state/worktrees"), includingPropertiesForKeys: nil)
    let parent = try XCTUnwrap(trees.first)
    let checkouts = try FileManager.default.contentsOfDirectory(
      at: parent, includingPropertiesForKeys: nil)
    XCTAssertEqual(checkouts.count, 2)
    func checkFiles() throws {
      XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "Local draft\n")
      for name in ["Alpha", "Beta"] {
        let checkout = try XCTUnwrap(
          checkouts.first { $0.lastPathComponent.hasPrefix(name.lowercased() + "-") })
        XCTAssertEqual(
          try String(contentsOf: checkout.appending(path: "README.md"), encoding: .utf8),
          "Original\n\(name)\n")
      }
    }
    try checkFiles()
    app.terminate()
    app.launch()
    for name in ["Beta", "Alpha"] {
      if name == "Alpha" { app.buttons["session-Alpha"].click() }
      XCTAssertTrue(
        app.staticTexts["Edited \(name)"].waitForExistence(timeout: 8), app.debugDescription)
      review(app, addition: name)
      send(app, "Recall")
      XCTAssertTrue(
        app.staticTexts["First request: Edit \(name)"].waitForExistence(timeout: 12),
        app.debugDescription)
      XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
    }
    window(app, "Resumed")
    try checkFiles()
    archiveAndRestore(app, name: "Alpha")
    review(app, addition: "Alpha")
    try checkFiles()
  }

  @MainActor func testSetupAndCleanup() throws {
    continueAfterFailure = false
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let app = try launch(root)
    defer { app.terminate() }
    XCTAssertTrue(app.textFields["sessionName"].waitForExistence(timeout: 6))
    app.buttons["Project settings"].click()
    let setup = app.textFields["setup"]
    XCTAssertTrue(setup.waitForExistence(timeout: 4), app.debugDescription)
    setup.click()
    setup.typeText("echo Preparing && test -f ready")
    window(app, "Configure")
    app.buttons["start"].click()
    XCTAssertTrue(app.buttons["Retry setup"].waitForExistence(timeout: 8), app.debugDescription)
    XCTAssertFalse(app.textViews["prompt"].exists)
    let projects = try FileManager.default.contentsOfDirectory(
      at: root.appending(path: "state/worktrees"), includingPropertiesForKeys: nil)
    let worktrees = try FileManager.default.contentsOfDirectory(
      at: XCTUnwrap(projects.first), includingPropertiesForKeys: nil)
    let tree = try XCTUnwrap(worktrees.first)
    let receipt = tree.appending(path: "ready")
    try Data().write(to: receipt)
    app.buttons["Retry setup"].click()
    XCTAssertTrue(app.textViews["prompt"].waitForExistence(timeout: 8), app.debugDescription)
    try FileManager.default.removeItem(at: receipt)
    manage(app)
    app.checkBoxes["Remove this clean worktree"].click()
    app.checkBoxes["Also delete the merged branch"].click()
    app.buttons["Archive"].click()
    XCTAssertTrue(app.textFields["project"].waitForExistence(timeout: 8), app.debugDescription)
    XCTAssertFalse(FileManager.default.fileExists(atPath: tree.path))
    XCTAssertTrue(
      app.staticTexts["Run setup: echo Preparing && test -f ready"].waitForExistence(timeout: 5))
    XCTAssertTrue(
      FileManager.default.fileExists(atPath: root.appending(path: "Demo Project/README.md").path))
  }

  @MainActor private func launch(_ root: URL) throws -> XCUIApplication {
    let project = root.appending(path: "Demo Project")
    try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    let file = project.appending(path: "README.md")
    try "Original\n".write(to: file, atomically: true, encoding: .utf8)
    try git(project, "init", "-q", "-b", "main")
    try git(project, "add", "README.md")
    try git(project, "commit", "-qm", "Base")
    try "Local draft\n".write(to: file, atomically: true, encoding: .utf8)

    let app = XCUIApplication()
    app.launchEnvironment["TINKER_PI_EXECUTABLE"] = try XCTUnwrap(
      ProcessInfo.processInfo.environment["PI_EXECUTABLE"])
    app.launchEnvironment["TINKER_DEMO_HOME"] = root.appending(path: "home").path
    app.launchEnvironment["TINKER_HOME"] = root.appending(path: "state").path
    app.launch()
    let path = app.textFields["project"]
    XCTAssertTrue(path.waitForExistence(timeout: 6))
    path.click()
    path.typeText(project.path)
    return app
  }

  private func git(_ project: URL, _ args: String...) throws {
    let git = Process()
    git.executableURL = URL(
      fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["GIT_EXECUTABLE"]))
    git.environment = ["GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"]
    git.arguments =
      ["-C", project.path, "-c", "user.name=Fixture", "-c", "user.email=test@example.invalid"]
      + args
    let pipe = Pipe()
    git.standardError = pipe
    git.standardOutput = pipe
    try git.run()
    git.waitUntilExit()
    XCTAssertEqual(
      git.terminationStatus, 0,
      "\(args) " + String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self))
  }
}
