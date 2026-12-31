import XCTest

final class ConversationTests: XCTestCase {
  @MainActor
  func testDirectConsentAndConnectionLoss() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchEnvironment["TINKER_PI_EXECUTABLE"] = "/usr/bin/false"
    let state = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: state) }
    app.launchEnvironment["TINKER_HOME"] = state.path
    app.launchArguments = ["-AppleInterfaceStyle", "Light"]
    app.launch()
    defer { app.terminate() }
    let folder = app.textFields["project"]
    XCTAssertTrue(folder.waitForExistence(timeout: 5))
    capture(app, "Chooser")
    folder.click()
    folder.typeText("/private/tmp/\(UUID().uuidString)")
    folder.typeKey(.return, modifierFlags: [])
    XCTAssertTrue(app.staticTexts["Choose an existing folder."].waitForExistence(timeout: 3))
    folder.click()
    folder.typeKey("a", modifierFlags: .command)
    folder.typeText("/private/tmp")
    folder.typeKey(.return, modifierFlags: [])
    XCTAssertTrue(app.staticTexts["directNotice"].waitForExistence(timeout: 5))
    let send = app.buttons["send"]
    XCTAssertEqual(send.label, "Send Direct")
    XCTAssertFalse(send.isEnabled)
    XCTAssertFalse(FileManager.default.fileExists(atPath: state.appending(path: "history").path))
    app.textViews["prompt"].typeText("Connection check")
    capture(app, "Direct")
    send.click()
    XCTAssertTrue(app.staticTexts["Direct"].waitForExistence(timeout: 5))
    XCTAssertTrue(
      app.staticTexts[
        "Pi closed the connection. Check your Pi installation and start a new session."
      ].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["send"].exists)
    app.buttons["closeSession"].click()
    XCTAssertTrue(app.textViews["prompt"].waitForExistence(timeout: 5))
  }

  @MainActor
  func testStopAndContinue() throws {
    continueAfterFailure = false
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let project = root.appending(path: "Demo Project")
    try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let pi = try XCTUnwrap(ProcessInfo.processInfo.environment["PI_EXECUTABLE"])
    XCTAssertTrue(FileManager.default.isExecutableFile(atPath: pi), "Missing Pi at \(pi)")
    let app = XCUIApplication()
    app.launchEnvironment["TINKER_PI_EXECUTABLE"] = pi
    app.launchEnvironment["TINKER_DEMO_HOME"] = root.appending(path: "home").path
    app.launch()
    defer { app.terminate() }
    let folder = app.textFields["project"]
    XCTAssertTrue(folder.waitForExistence(timeout: 5), app.debugDescription)
    folder.click()
    folder.typeText(project.path)
    folder.typeKey(.return, modifierFlags: [])

    let prompt = app.textViews["prompt"]
    XCTAssertTrue(prompt.waitForExistence(timeout: 5), app.debugDescription)
    app.typeText("Wait for me\r")
    let reply = app.staticTexts["Waiting for your signal."]
    XCTAssertTrue(reply.waitForExistence(timeout: 12), app.debugDescription)
    try receipt("started", in: project)
    capture(app, "Streaming")
    app.buttons["stop"].click()
    try receipt("cancelled", in: project)
    XCTAssertTrue(app.staticTexts["Stopped"].waitForExistence(timeout: 5))
    XCTAssertTrue(reply.exists)
    let nonce = String(UUID().uuidString.prefix(6))
    prompt.click()
    prompt.typeText("Continue \(nonce)")
    app.buttons["send"].click()
    XCTAssertTrue(
      app.staticTexts["Received Continue \(nonce)"].waitForExistence(timeout: 10),
      app.debugDescription)
    XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
    capture(app, "Complete")
    try app.performAccessibilityAudit()
  }

  private func receipt(_ name: String, in project: URL) throws {
    let file = project.appending(path: name)
    let exists = NSPredicate { _, _ in FileManager.default.fileExists(atPath: file.path) }
    let result = XCTWaiter.wait(
      for: [XCTNSPredicateExpectation(predicate: exists, object: nil)], timeout: 5)
    XCTAssertEqual(
      result, .completed, "Pi did not write the \(name) receipt in the selected project.")
    XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "Wait for me")
  }

  @MainActor
  private func capture(_ app: XCUIApplication, _ state: String) {
    let image = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
    image.name = "ReviewedWindow-\(state)"
    image.lifetime = .keepAlways
    add(image)
  }
}
