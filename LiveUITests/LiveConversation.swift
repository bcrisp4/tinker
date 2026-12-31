import Foundation
import XCTest

final class LiveConversation: XCTestCase {
  @MainActor
  func testDirectChecklist() throws {
    continueAfterFailure = false
    let environment = ProcessInfo.processInfo.environment
    let path = try XCTUnwrap(environment["TINKER_LIVE_PROJECT"])
    XCTAssertTrue(path.hasPrefix("/private/tmp/tinker-live."), "Run with just verify-live")
    let project = URL(fileURLWithPath: path, isDirectory: true)
    let file = project.appending(path: "README.md")
    let original = try String(contentsOf: file, encoding: .utf8)
    let reference = String(try XCTUnwrap(original.split(whereSeparator: \.isWhitespace).last))
    XCTAssertEqual(reference.count, 8)
    let pi = try XCTUnwrap(environment["PI_EXECUTABLE"])
    XCTAssertTrue(FileManager.default.isExecutableFile(atPath: pi))
    let app = XCUIApplication()
    app.launchEnvironment["TINKER_PI_EXECUTABLE"] = pi
    app.launchEnvironment["TINKER_HOME"] =
      project.deletingLastPathComponent().appending(path: "state").path
    app.launch()
    defer { app.terminate() }
    let folder = app.textFields["project"]
    XCTAssertTrue(folder.waitForExistence(timeout: 10))
    folder.click()
    folder.typeText(path)
    XCTAssertEqual(folder.value as? String, path)
    folder.typeKey(.return, modifierFlags: [])
    let examples = [
      ("Alpha", "Confirm integration", String(UUID().uuidString.prefix(8))),
      ("Beta", "Publish release", String(UUID().uuidString.prefix(8))),
    ]
    for (name, item, marker) in examples {
      if name == "Beta" { app.buttons["newSession"].click() }
      XCTAssertTrue(app.buttons["workspaceSettings"].waitForExistence(timeout: 8))
      XCTAssertEqual(app.buttons["send"].label, "Send Direct")
      XCTAssertTrue(app.staticTexts["Direct"].exists)
      let request = """
        \(name). Remember the private word \(marker) only in this conversation. In README.md, tick only the \(item) checkbox with a lowercase x. \
        Preserve every other byte. Use read and edit only. No shell or Git. Reply with just the reference code from the file.
        """
      XCTAssertFalse(request.contains(reference))
      send(app, request)
      settle(app)
      XCTAssertTrue(app.staticTexts["tinker/" + name.lowercased()].exists)
      XCTAssertTrue(
        (app.staticTexts["reply-0"].value as? String)?.contains(reference) == true)
      review(app, addition: "- [x] \(item)")
      window(app, "Live" + name)
      XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), original)
    }
    app.terminate()
    app.launch()
    for (name, item, marker) in examples.reversed() {
      if name == "Alpha" { app.buttons["session-Alpha"].click() }
      review(app, addition: "- [x] \(item)")
      XCTAssertTrue(
        (app.staticTexts["reply-0"].value as? String)?.contains(reference) == true)
      XCTAssertFalse(app.staticTexts["reply-1"].exists)
      send(
        app,
        "Without using any tools, reply only with the private word I asked you to remember in my first message."
      )
      settle(app)
      XCTAssertTrue(
        (app.staticTexts["reply-1"].value as? String)?.contains(marker) == true,
        "Pi did not recall this session's conversation-only code")
      window(app, "Recall" + name)
    }
    archiveAndRestore(app, name: "Alpha")
    review(app, addition: "- [x] Confirm integration")
    XCTAssertTrue((app.staticTexts["reply-1"].value as? String)?.contains(examples[0].2) == true)
    XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), original)
  }

  @MainActor private func settle(_ app: XCUIApplication) {
    let settled = app.buttons["send"].waitForExistence(timeout: 180)
    if !settled, app.buttons["stop"].exists { app.buttons["stop"].click() }
    XCTAssertTrue(settled, "Pi did not settle within 180 seconds")
  }
}
