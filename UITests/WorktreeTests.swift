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
    let prompt = app.textViews["prompt"]
    XCTAssertTrue(
      prompt.waitForExistence(timeout: 6),
      "Selecting a project should open a chat without configuring a session")
    XCTAssertFalse(app.buttons["send"].isEnabled)
    prompt.typeText("Edit Alpha")
    window(app, "Draft")
    XCTAssertFalse(
      FileManager.default.fileExists(atPath: root.appending(path: "state/worktrees").path))
    XCTAssertFalse(
      FileManager.default.fileExists(atPath: root.appending(path: "state/history").path))
    app.typeKey(.return, modifierFlags: [])
    XCTAssertTrue(
      app.staticTexts["tinker/edit-alpha"].waitForExistence(timeout: 8), app.debugDescription)
    XCTAssertTrue(
      app.staticTexts["Edited Alpha"].waitForExistence(timeout: 12), app.debugDescription)
    review(app, addition: "Alpha")
    XCTAssertTrue(app.staticTexts["Modified"].exists, "Describe the edit beside README.md")
    send(app, "Wait for me")
    XCTAssertTrue(app.staticTexts["Waiting for your signal."].waitForExistence(timeout: 10))
    let add = app.buttons["newInProject-Demo Project"]
    XCTAssertGreaterThanOrEqual(add.frame.height, 30)
    app.buttons["newSession"].hover()
    let resting = try background(of: add)
    add.hover()
    window(app, "Hover")
    XCTAssertNotEqual(
      try background(of: add), resting, "The project row must visibly highlight under the pointer")
    add.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.45)).click()
    XCTAssertTrue(app.buttons["workspaceSettings"].waitForExistence(timeout: 6))
    send(app, "Edit Beta")
    XCTAssertTrue(app.staticTexts["Edited Beta"].waitForExistence(timeout: 12))
    review(app, addition: "Beta")
    XCTAssertTrue(app.staticTexts["tinker/edit-beta"].exists)
    window(app, "Review")
    let beta = app.buttons["session-Edit Beta"]
    let row = beta.frame
    app.buttons["editTitle"].click()
    let title = app.textFields["renameField"]
    XCTAssertTrue(title.waitForExistence(timeout: 5))
    XCTAssertTrue(
      row.contains(CGPoint(x: title.frame.midX, y: title.frame.midY)), "Edit in the sidebar row")
    XCTAssertEqual(title.value as? String, "Edit Beta")
    title.typeText("Discard this")
    title.typeKey(.escape, modifierFlags: [])
    XCTAssertTrue(beta.waitForExistence(timeout: 5))
    beta.rightClick()
    app.menuItems["Rename"].click()
    XCTAssertTrue(title.waitForExistence(timeout: 5))
    title.typeText("Manual title")
    XCTAssertEqual(title.value as? String, "Manual title")
    window(app, "Rename")
    title.typeKey(.return, modifierFlags: [])
    XCTAssertTrue(app.buttons["session-Manual title"].waitForExistence(timeout: 5))
    app.buttons["session-Edit Alpha"].click()
    XCTAssertTrue(app.buttons["stop"].waitForExistence(timeout: 5))
    app.buttons["stop"].click()
    XCTAssertTrue(app.staticTexts["Stopped"].waitForExistence(timeout: 8))
    app.buttons["session-Manual title"].click()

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
          checkouts.first { $0.lastPathComponent.hasPrefix("edit-" + name.lowercased() + "-") })
        XCTAssertEqual(
          try String(contentsOf: checkout.appending(path: "README.md"), encoding: .utf8),
          "Original\n\(name)\n")
      }
    }
    try checkFiles()
    app.terminate()
    app.launch()
    XCTAssertTrue(app.buttons["session-Manual title"].waitForExistence(timeout: 6))
    XCTAssertTrue(app.staticTexts["tinker/edit-beta"].exists)
    for name in ["Beta", "Alpha"] {
      if name == "Alpha" { app.buttons["session-Edit Alpha"].click() }
      XCTAssertTrue(
        app.staticTexts["Edited \(name)"].waitForExistence(timeout: 8), app.debugDescription)
      review(app, addition: name)
      send(app, "Recall")
      XCTAssertTrue(
        app.staticTexts["First request: Edit \(name)"].waitForExistence(timeout: 12),
        app.debugDescription)
      XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
    }
    XCTAssertTrue(
      app.staticTexts["Untracked"].firstMatch.exists, "Distinguish new files from edits")
    window(app, "Resumed")
    try checkFiles()
    send(app, "Fix keyboard focus")
    XCTAssertTrue(app.staticTexts["Received Fix keyboard focus"].waitForExistence(timeout: 8))
    app.buttons["session-Manual title"].click()
    app.buttons["session-Edit Alpha"].rightClick()
    app.menuItems["Regenerate Name"].click()
    let regenerated = app.buttons["session-Fix keyboard focus"]
    XCTAssertTrue(regenerated.waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["tinker/edit-beta"].exists)
    regenerated.click()
    XCTAssertTrue(app.staticTexts["tinker/edit-alpha"].exists)
    archiveAndRestore(app, name: "Fix keyboard focus")
    review(app, addition: "Alpha")
    try checkFiles()
  }

  @MainActor private func background(of button: XCUIElement) throws -> NSColor {
    let pixels = try XCTUnwrap(NSBitmapImageRep(data: button.screenshot().pngRepresentation))
    return try XCTUnwrap(pixels.colorAt(x: pixels.pixelsWide / 2, y: 4))
  }

  @MainActor func testSetupAndCleanup() throws {
    continueAfterFailure = false
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let app = try launch(root)
    defer { app.terminate() }
    let options = app.buttons["workspaceSettings"]
    XCTAssertTrue(options.waitForExistence(timeout: 6))
    XCTAssertGreaterThanOrEqual(options.frame.height, 30)
    options.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).click()
    let setup = app.textFields["setup"]
    XCTAssertTrue(setup.waitForExistence(timeout: 4), app.debugDescription)
    setup.click()
    setup.typeText("echo Preparing && test -f ready")
    window(app, "Configure")
    app.buttons["Done"].click()
    app.textViews["prompt"].click()
    app.textViews["prompt"].typeText("Review changes")
    app.buttons["send"].click()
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
    XCTAssertEqual(app.textViews["prompt"].value as? String, "Review changes")
    try FileManager.default.removeItem(at: receipt)
    app.buttons["Refresh"].click()
    XCTAssertTrue(app.staticTexts["No changes"].waitForExistence(timeout: 8))
    window(app, "EmptyChat")
    let frame = app.windows.firstMatch.frame
    XCTAssertLessThan(app.buttons["sessionMenu"].frame.minY - frame.minY, 100)
    XCTAssertLessThan(app.staticTexts["Changes"].frame.minY - frame.minY, 100)
    XCTAssertLessThan(frame.maxY - app.textViews["prompt"].frame.maxY, 80)
    manage(app)
    app.checkBoxes["Remove this clean worktree"].click()
    app.checkBoxes["Also delete the merged branch"].click()
    app.buttons["Archive"].click()
    XCTAssertTrue(
      app.buttons["workspaceSettings"].waitForExistence(timeout: 8), app.debugDescription)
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
    path.typeKey(.return, modifierFlags: [])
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
