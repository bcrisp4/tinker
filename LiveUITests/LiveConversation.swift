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
    let readme = try String(contentsOf: project.appending(path: "README.md"), encoding: .utf8)
    let reference = try XCTUnwrap(readme.split(whereSeparator: \.isWhitespace).last)
    XCTAssertEqual(reference.count, 8)

    let pi = try XCTUnwrap(environment["PI_EXECUTABLE"])
    XCTAssertTrue(FileManager.default.isExecutableFile(atPath: pi))
    let app = XCUIApplication()
    app.launchEnvironment["TINKER_PI_EXECUTABLE"] = pi
    app.launch()
    defer { app.terminate() }

    let folder = app.textFields["project"]
    XCTAssertTrue(folder.waitForExistence(timeout: 10))
    folder.click()
    folder.typeText(path)
    XCTAssertEqual(folder.value as? String, path)
    let start = app.buttons["start"]
    XCTAssertEqual(start.label, "Start direct session")
    start.click()
    XCTAssertTrue(app.staticTexts["Direct"].waitForExistence(timeout: 8))
    XCTAssertTrue(app.staticTexts[project.lastPathComponent].exists)

    let editor = app.textViews["prompt"]
    XCTAssertTrue(editor.waitForExistence(timeout: 5))
    editor.click()
    let prompt = """
      In README.md, tick only the Confirm integration checkbox with a lowercase x. \
      Preserve every other byte. Use read and edit only. No shell or Git. \
      Reply with just the reference code from the file.
      """
    XCTAssertFalse(prompt.contains(reference))
    editor.typeText(prompt)
    XCTAssertEqual(editor.value as? String, prompt)
    app.buttons["send"].click()

    let submitted = app.staticTexts.matching(NSPredicate(format: "value == %@", prompt))
    XCTAssertTrue(submitted.firstMatch.waitForExistence(timeout: 5))
    let settled = app.buttons["send"].waitForExistence(timeout: 180)
    let window = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
    window.name = "ReviewedWindow-Live"
    window.lifetime = .keepAlways
    add(window)
    if !settled, app.buttons["stop"].exists { app.buttons["stop"].click() }
    XCTAssertTrue(settled, "Pi did not settle within 180 seconds")
    let answers = app.staticTexts.matching(
      NSPredicate(format: "value CONTAINS %@", String(reference)))
    XCTAssertTrue(answers.firstMatch.exists, "Pi did not return the reference from README.md")
    app.buttons["End session"].click()
    XCTAssertTrue(start.waitForExistence(timeout: 8))
  }
}
