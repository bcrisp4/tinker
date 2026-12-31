import XCTest

extension XCTestCase {
  @MainActor
  func start(_ app: XCUIApplication, name: String) {
    let field = app.textFields["sessionName"]
    XCTAssertTrue(field.waitForExistence(timeout: 8), "A Git project should offer a named session")
    field.click()
    field.typeText(name)
    XCTAssertTrue(app.popUpButtons["workspace"].exists)
    app.buttons["start"].click()
    XCTAssertTrue(
      app.staticTexts["tinker/" + name.lowercased()].waitForExistence(timeout: 8),
      app.debugDescription)
    XCTAssertTrue(app.textViews["prompt"].waitForExistence(timeout: 8))
  }

  @MainActor
  func send(_ app: XCUIApplication, _ text: String) {
    let prompt = app.textViews["prompt"]
    XCTAssertTrue(prompt.waitForExistence(timeout: 8), app.debugDescription)
    prompt.click()
    prompt.typeText(text)
    XCTAssertEqual(prompt.value as? String, text)
    app.buttons["send"].click()
    XCTAssertTrue(
      app.staticTexts.matching(NSPredicate(format: "value == %@", text)).firstMatch
        .waitForExistence(timeout: 6), app.debugDescription)
  }

  @MainActor
  func review(_ app: XCUIApplication, addition: String) {
    let diff = app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", "+" + addition))
      .firstMatch
    XCTAssertTrue(diff.waitForExistence(timeout: 8), app.debugDescription)
    XCTAssertTrue(app.staticTexts["README.md"].exists)
    XCTAssertTrue(app.buttons["send"].waitForExistence(timeout: 5))
  }

  @MainActor
  func window(_ app: XCUIApplication, _ state: String) {
    let image = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
    image.name = "ReviewedWindow-\(state)"
    image.lifetime = .keepAlways
    add(image)
  }

  @MainActor func archiveAndRestore(_ app: XCUIApplication, name: String) {
    manage(app)
    app.checkBoxes["Remove this clean worktree"].click()
    app.buttons["Archive"].click()
    XCTAssertTrue(
      app.staticTexts["Keep the worktree. It contains changes, untracked or ignored files."]
        .waitForExistence(timeout: 6), app.debugDescription)
    app.checkBoxes["Remove this clean worktree"].click()
    app.buttons["Archive"].click()
    XCTAssertTrue(app.buttons["Archived sessions"].waitForExistence(timeout: 5))
    app.buttons["Archived sessions"].click()
    app.buttons["session-" + name].click()
    app.buttons["Restore session"].click()
  }

  @MainActor func manage(_ app: XCUIApplication) {
    app.buttons["sessionMenu"].click()
    XCTAssertTrue(
      app.buttons["Open in Editor..."].waitForExistence(timeout: 4), app.debugDescription)
    app.buttons["manage"].click()
    XCTAssertTrue(app.buttons["Archive"].waitForExistence(timeout: 4), app.debugDescription)
  }

}
