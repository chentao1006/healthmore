import XCTest

@MainActor final class Flows: XCTestCase {
  let app = XCUIApplication()
  func shot(_ name: String) {
    Thread.sleep(forTimeInterval: 0.85)
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
  func button(_ id: String) -> XCUIElement { app.buttons[id].firstMatch }
  func tap(_ id: String) {
    let el = button(id)
    XCTAssertTrue(el.waitForExistence(timeout: 5), id)
    el.tap()
  }
  func launch(_ fixtures: Bool, night: Bool = false) {
    continueAfterFailure = false
    app.launchArguments =
      ["-uiTest", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
      + (fixtures ? ["-fixtures"] : [])
    if night { app.launchArguments.append("-uiDark") }
    app.launch()
  }
  func testAdditionalLanguages() {
    for (tag, region, summary, browse, weight, settings, recent) in [
      ("ja", "ja_JP", "概要", "ブラウズ", "体重", "設定", "最近の記録を表示"),
      ("ko", "ko_KR", "요약", "둘러보기", "체중", "설정", "최근 기록 표시"),
      ("de", "de_DE", "Zusammenfassung", "Übersicht", "Gewicht", "Einstellungen", "Letzte Einträge anzeigen")
    ] {
      app.launchArguments = ["-uiTest", "-AppleLanguages", "(\(tag))", "-AppleLocale", region]
      app.launch()
      XCTAssertTrue(app.tabBars.buttons[summary].waitForExistence(timeout: 10), tag)
      XCTAssertTrue(app.tabBars.buttons[browse].exists, tag)
      app.tabBars.buttons[browse].tap()
      XCTAssertTrue(app.staticTexts[weight].exists, tag)
      app.tabBars.buttons[summary].tap()
      tap("settings")
      XCTAssertTrue(app.navigationBars[settings].exists, tag)
      XCTAssertTrue(app.switches[recent].exists || app.staticTexts[recent].exists, tag)
      app.terminate()
    }
  }
  func testHome() {
    launch(false)
    shot("01-empty")
    XCTAssertFalse(button("open-weight").exists)
    app.tabBars.buttons["浏览"].tap()
    tap("metric-weight")
    shot("02-emptyDetail")
    tap("add")
    shot("03-add")
    let input = app.textFields["input"]
    XCTAssertFalse(button("save").isEnabled)
    input.tap()
    input.typeText("62.5")
    shot("04-filled")
    tap("save")
    XCTAssertTrue(button("reading").waitForExistence(timeout: 5))
    shot("05-single")
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.83)).press(
      forDuration: 0.05,
      thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.25)))
    Thread.sleep(forTimeInterval: 1)
    button("reading").coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5)).tap()
    XCTAssertTrue(button("save").waitForExistence(timeout: 4))
    shot("06-edit")
    app.descendants(matching: .any)["note"].firstMatch.tap()
    app.descendants(matching: .any)["note"].firstMatch.typeText("AM")
    tap("save")
    XCTAssertTrue(button("reading").waitForExistence(timeout: 5))
    Thread.sleep(forTimeInterval: 1)
    XCTAssertTrue(button("reading").label.contains("AM"))
    button("reading").swipeLeft()
    tap("删除")
    shot("07-delete")
    app.alerts.buttons["删除"].tap()
    XCTAssertTrue(button("reading").waitForNonExistence(timeout: 5))
  }
  func testWebsiteLabExamples() {
    app.launchArguments = ["-uiTest", "-labFixtures", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    XCTAssertTrue(button("open-UA").waitForExistence(timeout: 8))
    shot("website-lab-summary")
    tap("open-UA")
    shot("website-lab-detail")
    app.terminate()
  }

  func testSummary() {
    launch(true)
    shot("08-summary")
    tap("settings")
    shot("09-settings")
    tap("done")
    tap("quick-weight")
    tap("unit")
    shot("10-units")
    tap("lb")
    tap("cancel")
    tap("open-weight")
    XCTAssertFalse(button("全部").exists)
    shot("11-detail")
    tap("周")
    shot("12-week")
    tap("pin")
    XCTAssertEqual(button("pin").label, "置顶")
    tap("pin")
    tap("月")
    app.swipeUp()
    shot("23-history")
  }
  func testPickers() {
    launch(false)
    app.tabBars.buttons["浏览"].tap()
    tap("metric-weight")
    tap("add")
    let picker = app.datePickers.firstMatch
    XCTAssertTrue(picker.waitForExistence(timeout: 4))
    Thread.sleep(forTimeInterval: 1)
    picker.coordinate(withNormalizedOffset: CGVector(dx: 0.58, dy: 0.5)).tap()
    shot("19-date")
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.07, dy: 0.18)).tap()
    Thread.sleep(forTimeInterval: 0.8)
    picker.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.5)).tap()
    shot("20-time")
  }
  func testMore() {
    launch(false)
    app.tabBars.buttons["浏览"].tap()
    tap("metric-weight")
    tap("add")
    let field = app.textFields["input"]
    field.tap()
    field.typeText("..")
    XCTAssertFalse(button("save").isEnabled)
    shot("21-invalid")
    tap("cancel")
    app.terminate()
    launch(true)
    for key in ["weight", "HR", "FPG"] {
      tap("open-" + key)
      tap("pin")
      app.navigationBars.buttons.element(boundBy: 0).tap()
    }
    shot("24-noPins")
    XCTAssertFalse(button("open-FPG").exists)
  }
  func testNight() {
    XCUIDevice.shared.appearance = .dark
    defer { XCUIDevice.shared.appearance = .light }
    Thread.sleep(forTimeInterval: 2)
    launch(true, night: true)
    shot("25-darkHome")
    tap("open-weight")
    shot("18-darkDetail")
    tap("add")
    shot("26-darkAdd")
    tap("cancel")
    app.navigationBars.buttons.element(boundBy: 0).tap()
    app.tabBars.buttons["浏览"].tap()
    shot("27-darkBrowse")
  }
  func testBrowse() {
    launch(true)
    app.tabBars.buttons["浏览"].tap()
    shot("13-browse")
    tap("create")
    shot("14-create")
    app.textFields["input"].tap()
    app.textFields["input"].typeText("Mood")
    tap("save")
    XCTAssertTrue(
      app.staticTexts["Mood"].waitForExistence(timeout: 5)
        || app.buttons.matching(NSPredicate(format: "label CONTAINS 'Mood'")).count > 0)
    shot("15-custom")
    let search = app.searchFields.firstMatch
    search.tap()
    search.typeText("LDL")
    shot("16-search")
    XCTAssertTrue(button("metric-LDL-C").exists)
    search.typeText("zzz")
    shot("17-noResults")
    XCTAssertFalse(button("metric-LDL-C").exists)
  }
}

extension Flows {
  func testOptionsAndConversion() {
    launch(true)
    tap("settings")
    let toggle = app.switches.firstMatch
    XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    tap("done")
    Thread.sleep(forTimeInterval: 1)
    XCTAssertFalse(app.staticTexts["最近记录"].exists)
    shot("28-hidden")
    tap("open-weight")
    Thread.sleep(forTimeInterval: 1)
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.46)).tap()
    shot("29-point")
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '63.7'")).count > 0)
    tap("add")
    tap("unit")
    tap("lb")
    let field = app.textFields["input"]
    field.tap()
    field.typeText("138")
    tap("save")
    Thread.sleep(forTimeInterval: 2)
    shot("30-mixed")
    XCTAssertTrue(button("reading").label.contains("138 lb"))
    XCTAssertTrue(
      app.staticTexts.matching(NSPredicate(format: "label CONTAINS '62.5957'")).count > 0)
    tap("add")
    XCTAssertTrue(button("unit").waitForExistence(timeout: 4))
    XCTAssertTrue(button("unit").label.contains("lb") || (button("unit").value as? String) == "lb")
  }
}
extension Flows {
  func testCharts() {
    launch(true)
    tap("open-weight")
    XCTAssertFalse(button("全部").exists)
    shot("11-detail")
    tap("周")
    shot("12-week")
    tap("月")
    tap("日")
    shot("22-day")
    tap("半年")
    shot("32-half")
    tap("年")
    shot("33-year")
    tap("月")
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.46)).tap()
    shot("29-point")
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '63.7'")).count > 0)
  }
}

extension Flows {
  func testFileTransfer() {
    launch(true)
    tap("settings")
    shot("09-settings")
    tap("transfer")
    shot("34-backup")
    tap("format")
    tap("JSON")
    shot("35-export")
    tap("导出到文件")
    let save = app.buttons.matching(
      NSPredicate(format: "label IN %@", ["拷贝", "Copy", "保存", "存储", "储存", "Save"])
    ).firstMatch
    let found = save.waitForExistence(timeout: 15)
    shot("36-picker")
    XCTAssertTrue(found)
    if found {
      save.tap()
      Thread.sleep(forTimeInterval: 2)
      shot("38-success")
      XCTAssertTrue(app.staticTexts["导出完成"].waitForExistence(timeout: 8))
      app.alerts.buttons.firstMatch.tap()
      tap("importFile")
      Thread.sleep(forTimeInterval: 3)
      shot("39-importPicker")
      let file = app.descendants(matching: .any).matching(
        NSPredicate(format: "label BEGINSWITH 'HealthSet-'")
      ).firstMatch
      if file.waitForExistence(timeout: 6) {
        file.tap()
        Thread.sleep(forTimeInterval: 2)
        shot("37-preview")
      }
    }
  }
}

extension Flows {
  private func launchHealth(_ flag: String) {
    continueAfterFailure = false
    app.launchArguments = ["-uiTest", flag, "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
  }

  func testHealthReadOnlyConnectRefresh() {
    launchHealth("-uiHealthMock")
    tap("connect-health")
    XCTAssertTrue(button("open-weight").waitForExistence(timeout: 10))
    XCTAssertTrue(button("open-steps").exists)
    XCTAssertFalse(button("open-FPG").exists)
    tap("open-weight")
    XCTAssertTrue(app.descendants(matching: .any)["health-reading"].firstMatch.waitForExistence(timeout: 5))
    XCTAssertFalse(button("reading").exists)
    app.navigationBars.buttons.element(boundBy: 0).tap()
    tap("settings")
    tap("refresh-health")
    tap("done")
    XCTAssertEqual(button("open-weight").exists, true)
    tap("open-weight")
    XCTAssertTrue(app.descendants(matching: .any)["health-reading"].firstMatch.waitForExistence(timeout: 5))
    XCTAssertFalse(button("reading").exists)
  }

  func testHealthSkipAndConnectFromSettings() {
    launchHealth("-uiHealthMock")
    tap("skip-health")
    XCTAssertFalse(button("open-weight").exists)
    tap("settings")
    tap("review-health")
    tap("done")
    XCTAssertTrue(button("open-weight").waitForExistence(timeout: 10))
  }

  func testHealthEmptyAccess() {
    launchHealth("-uiHealthEmpty")
    tap("connect-health")
    XCTAssertTrue(app.staticTexts["健康数据可能为空，或尚未授予读取权限。"].waitForExistence(timeout: 10))
    XCTAssertFalse(button("open-weight").exists)
    XCTAssertFalse(button("open-HR").exists)
  }

  func testHealthRequestFailure() {
    launchHealth("-uiHealthFailure")
    tap("connect-health")
    XCTAssertTrue(app.staticTexts["无法刷新健康数据。"].waitForExistence(timeout: 10))
    XCTAssertFalse(button("open-weight").exists)
    XCTAssertTrue(button("connect-health-empty").exists)
  }
}
