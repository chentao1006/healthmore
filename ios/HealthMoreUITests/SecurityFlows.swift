import XCTest

@MainActor final class SecurityFlows: XCTestCase {
  private let app = XCUIApplication()
  private func launch(_ result: String, locked: Bool = false) {
    continueAfterFailure = false
    app.launchArguments = ["-uiTest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", result]
    if locked { app.launchArguments.append("-securityTestLocked") }
    app.launch()
  }
  private func openSecurityToggle() -> XCUIElement {
    let settings = app.buttons["settings"]
    XCTAssertTrue(settings.waitForExistence(timeout: 8))
    settings.tap()
    let toggle = app.switches["security-toggle"].firstMatch
    for _ in 0..<5 where !toggle.exists || !toggle.isHittable { app.swipeUp() }
    XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    return toggle
  }

  private func tapToggle(_ toggle: XCUIElement) {
    // SwiftUI Form's accessibility switch spans the entire label and control;
    // tap the physical switch at its trailing edge rather than the text label.
    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
  }
  private func assertValue(_ toggle: XCUIElement, _ value: String) {
    let predicate = NSPredicate(format: "value == %@", value)
    XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: toggle)], timeout: 5), .completed)
  }

  func testEnableAndDisableWithSuccess() {
    launch("-securityTestAccept")
    let toggle = openSecurityToggle()
    assertValue(toggle, "0")
    tapToggle(toggle)
    assertValue(toggle, "1")
    tapToggle(toggle)
    assertValue(toggle, "0")
  }

  func testRejectEnableAndLockedAccess() {
    launch("-securityTestReject")
    let toggle = openSecurityToggle()
    tapToggle(toggle)
    assertValue(toggle, "0")
    XCTAssertTrue(app.staticTexts["security-error"].waitForExistence(timeout: 5))
    app.terminate()
    launch("-securityTestReject", locked: true)
    XCTAssertTrue(app.staticTexts["security-locked"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["settings"].exists)
    app.buttons["security-unlock"].tap()
    XCTAssertTrue(app.staticTexts["security-error"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["security-locked"].exists)
  }

  func testUnavailableAuthenticationStaysOff() {
    launch("-securityTestUnavailable")
    let toggle = openSecurityToggle()
    tapToggle(toggle)
    assertValue(toggle, "0")
    XCTAssertTrue(app.staticTexts["security-error"].waitForExistence(timeout: 5))
  }
}
