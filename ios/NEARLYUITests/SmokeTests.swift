import XCTest

/// Runs without a server: covers launch, the 18+ gate and an accessibility audit of the signed-out flow.
final class SmokeTests: XCTestCase {
  @MainActor func testAdultGateBlocksSignInUntilConfirmed() throws {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.staticTexts["Closer than you think."].waitForExistence(timeout: 15))
    try app.performAccessibilityAudit()

    app.buttons["Get started"].tap()
    let email = app.textFields["Email"]
    XCTAssertTrue(email.waitForExistence(timeout: 5))
    email.tap()
    email.typeText("person@example.com")
    XCTAssertFalse(app.buttons["Send code"].isEnabled)
    app.switches["I am 18 or older"].switches.firstMatch.tap()
    XCTAssertTrue(app.buttons["Send code"].isEnabled)
  }
}
