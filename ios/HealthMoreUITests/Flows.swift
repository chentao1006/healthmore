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
    for (tag, region, summary, browse, uricAcid, settings, recent) in [
      ("ja", "ja_JP", "概要", "ブラウズ", "尿酸", "設定", "システムのヘルスケアデータを表示"),
      ("ko", "ko_KR", "요약", "둘러보기", "요산", "설정", "시스템 건강 데이터 표시"),
      ("de", "de_DE", "Zusammenfassung", "Übersicht", "Harnsäure", "Einstellungen", "System-Gesundheitsdaten anzeigen")
    ] {
      app.launchArguments = ["-uiTest", "-AppleLanguages", "(\(tag))", "-AppleLocale", region]
      app.launch()
      XCTAssertTrue(app.tabBars.buttons[summary].waitForExistence(timeout: 10), tag)
      XCTAssertTrue(app.tabBars.buttons[browse].exists, tag)
      app.tabBars.buttons[browse].tap()
      let search = app.searchFields.firstMatch
      search.tap(); search.typeText("UA")
      XCTAssertTrue(app.staticTexts[uricAcid].waitForExistence(timeout: 5), tag)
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
    let search = app.searchFields.firstMatch
    search.tap(); search.typeText("UA")
    tap("metric-UA")
    shot("02-emptyDetail")
    tap("add")
    shot("03-add")
    let input = app.textFields["input"]
    XCTAssertFalse(button("save").isEnabled)
    input.tap()
    input.typeText("62.5")
    shot("04-filled")
    tap("save")
    shot("05-single")
    tap("show-history")
    XCTAssertTrue(button("reading").waitForExistence(timeout: 5))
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
    tap("open-weight")
    tap("add")
    tap("unit")
    shot("10-units")
    tap("磅")
    tap("cancel")
    XCTAssertFalse(button("全部").exists)
    shot("11-detail")
    tap("周")
    shot("12-week")
    tap("pin")
    XCTAssertEqual(button("pin").label, "置顶")
    tap("pin")
    tap("月")
    tap("show-history")
    shot("23-history")
  }
  func testPickers() {
    launch(false)
    app.tabBars.buttons["浏览"].tap()
    let search = app.searchFields.firstMatch
    search.tap(); search.typeText("UA")
    tap("metric-UA")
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
    let search = app.searchFields.firstMatch
    search.tap(); search.typeText("UA")
    tap("metric-UA")
    tap("add")
    let field = app.textFields["input"]
    field.tap()
    field.typeText("..")
    XCTAssertFalse(button("save").isEnabled)
    shot("21-invalid")
    tap("cancel")
    app.terminate()
    launch(true)
    for key in ["weight", "HR", "GLU"] {
      tap("open-" + key)
      tap("pin")
      app.navigationBars.buttons.element(boundBy: 0).tap()
    }
    shot("24-noPins")
    XCTAssertFalse(button("open-GLU").exists)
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
    tap("browse-filter")
    tap("自定义指标")
    tap("create")
    shot("14-create")
    app.textFields["input"].tap()
    app.textFields["input"].typeText("Mood")
    tap("save")
    XCTAssertTrue(button("category-manual-Custom").waitForExistence(timeout: 5))
    tap("category-manual-Custom")
    XCTAssertTrue(app.staticTexts["Mood"].waitForExistence(timeout: 5))
    shot("15-custom")
    app.navigationBars.buttons.element(boundBy: 0).tap()
    tap("browse-filter")
    tap("全部")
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
    let toggle = app.switches["show-system-health"]
    XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    tap("done")
    XCTAssertFalse(button("open-weight").exists)
    shot("28-hidden")
    tap("settings")
    app.switches["show-system-health"].coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    tap("done")
    tap("open-weight")
    Thread.sleep(forTimeInterval: 1)
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.46)).tap()
    shot("29-point")
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '63.7'")).count > 0)
    tap("add")
    tap("unit")
    tap("磅")
    let field = app.textFields["input"]
    field.tap()
    field.typeText("138")
    tap("save")
    Thread.sleep(forTimeInterval: 2)
    shot("30-mixed")
    tap("show-history")
    XCTAssertTrue(button("reading").label.contains("138"))
    app.navigationBars.buttons.element(boundBy: 0).tap()
    XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '62.5957'")).firstMatch.exists)
    tap("add")
    XCTAssertTrue(button("unit").waitForExistence(timeout: 4))
    XCTAssertTrue(button("unit").label.contains("磅") || (button("unit").value as? String) == "磅")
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
    tap("6个月")
    shot("32-half")
    tap("年")
    shot("33-year")
    XCTAssertTrue(button("show-history").exists)
    XCTAssertFalse(button("reading").exists)
    tap("show-history")
    XCTAssertTrue(button("reading").waitForExistence(timeout: 5))
    app.navigationBars.buttons.element(boundBy: 0).tap()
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
        NSPredicate(format: "label BEGINSWITH 'HealthMore-'")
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
    if app.alerts.buttons["开启"].waitForExistence(timeout: 5) { app.alerts.buttons["开启"].tap() }
  }

  func testHealthReadOnlyConnectRefresh() {
    launchHealth("-uiHealthMock")
    tap("connect-health")
    XCTAssertTrue(button("browse-metrics").waitForExistence(timeout: 10))
    XCTAssertFalse(button("open-weight").exists)
    XCTAssertFalse(button("open-steps").exists)
    tap("browse-metrics")
    tap("category-system-metabolic")
    tap("metric-weight")
    tap("pin")
    tap("show-history")
    XCTAssertTrue(app.descendants(matching: .any)["health-reading"].firstMatch.waitForExistence(timeout: 5))
    XCTAssertFalse(button("reading").exists)
    app.navigationBars.buttons.element(boundBy: 0).tap()
    app.navigationBars.buttons.element(boundBy: 0).tap()
    app.tabBars.buttons["摘要"].tap()
    XCTAssertTrue(button("open-weight").waitForExistence(timeout: 5))
    XCTAssertFalse(button("open-steps").exists)
    tap("settings")
    tap("refresh-health")
    tap("done")
    XCTAssertTrue(button("open-weight").exists)
    tap("open-weight")
    tap("show-history")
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
    XCTAssertTrue(button("browse-metrics").waitForExistence(timeout: 10))
    XCTAssertFalse(button("open-weight").exists)
    tap("browse-metrics")
    tap("category-system-metabolic")
    XCTAssertTrue(button("metric-weight").waitForExistence(timeout: 5))
  }

  func testHealthEmptyAccess() {
    launchHealth("-uiHealthEmpty")
    tap("connect-health")
    XCTAssertTrue(button("connect-health-empty").waitForExistence(timeout: 10))
    XCTAssertFalse(button("open-weight").exists)
    XCTAssertFalse(button("open-HR").exists)
  }

  func testHealthRequestFailure() {
    launchHealth("-uiHealthFailure")
    tap("connect-health")
    XCTAssertTrue(button("connect-health-empty").waitForExistence(timeout: 10))
    XCTAssertFalse(app.staticTexts["无法刷新健康数据。"].exists)
    XCTAssertFalse(button("open-weight").exists)
    XCTAssertTrue(button("connect-health-empty").exists)
  }
}

extension Flows {
  func testExpandedHealthUpgradePromptAndPins() {
    app.launchArguments = ["-uiTest", "-uiHealthMock", "-uiHealthUpgrade", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    XCTAssertTrue(app.staticTexts["连接新的健康指标"].waitForExistence(timeout: 10))
    tap("skip-health")
    XCTAssertTrue(button("open-UA").waitForExistence(timeout: 5))
    XCTAssertFalse(button("open-weight").exists)
    XCUIDevice.shared.press(.home)
    app.activate()
    Thread.sleep(forTimeInterval: 2)
    XCTAssertFalse(button("connect-health").exists)
    XCTAssertTrue(button("open-UA").exists)
    app.tabBars.buttons["浏览"].tap()
    let search = app.searchFields.firstMatch
    search.tap()
    search.typeText("HRV_SDNN")
    tap("metric-HRV_SDNN")
    tap("show-history")
    XCTAssertTrue(app.descendants(matching: .any)["health-reading"].firstMatch.waitForExistence(timeout: 5))
  }
}


// Genuine localized website screenshots; all records are generated in the Debug simulator's in-memory database.
extension Flows {
  func testWebsiteLocalizedExamples() {
    continueAfterFailure = false
    for (tag, region, summary, annual, uricAcid) in [
      ("zh-Hans", "zh_CN", "摘要", "年", "尿酸"),
      ("zh-Hant", "zh_TW", "摘要", "年", "尿酸"),
      ("en", "en_US", "Summary", "Y", "Uric acid"),
      ("ja", "ja_JP", "概要", "年", "尿酸"),
      ("ko", "ko_KR", "요약", "년", "요산"),
      ("de", "de_DE", "Zusammenfassung", "J", "Harnsäure")
    ] {
      app.launchArguments = ["-uiTest", "-labFixtures", "-annualLabFixtures", "-AppleLanguages", "(\(tag))", "-AppleLocale", region]
      app.launch()
      if button("skip-health").waitForExistence(timeout: 3) { button("skip-health").tap() }
      XCTAssertTrue(app.tabBars.buttons[summary].waitForExistence(timeout: 10), tag)
      XCTAssertTrue(button("open-UA").waitForExistence(timeout: 10), tag)
      XCTAssertTrue(app.staticTexts[uricAcid].waitForExistence(timeout: 5), tag)
      shot("website-\(tag)-ios-08-summary")
      tap("open-UA")
      XCTAssertTrue(app.navigationBars[uricAcid].waitForExistence(timeout: 10), tag)
      tap(annual)
      shot("website-\(tag)-ios-11-detail")
      app.terminate()
    }
  }
}

extension Flows {
  func testDisconnectedBrowseAndDuplicateMetric() {
    launchHealth("-uiHealthMock")
    tap("skip-health")
    tap("browse-metrics")
    XCTAssertTrue(button("browse-connect-health").waitForExistence(timeout: 5))
    XCTAssertFalse(app.segmentedControls["browse-scope"].exists)
    XCTAssertFalse(button("metric-weight").exists)
    XCTAssertTrue(button("browse-filter").exists)
    tap("browse-filter")
    XCTAssertFalse(button("系统健康").exists)
    tap("自定义指标")
    XCTAssertTrue(app.staticTexts["还没有自定义指标"].waitForExistence(timeout: 5))
    shot("browse-custom-empty")
    tap("create")
    app.textFields["input"].tap()
    app.textFields["input"].typeText("Blood glucose")
    XCTAssertTrue(app.staticTexts["duplicate-metric-name"].waitForExistence(timeout: 5))
    XCTAssertFalse(button("save").isEnabled)
    tap("cancel")
  }
}


extension Flows {
  func testBrowseCategoryAndFilters() {
    launchHealth("-uiHealthMock")
    tap("connect-health")
    tap("browse-metrics")
    XCTAssertTrue(button("category-system-metabolic").waitForExistence(timeout: 5))
    XCTAssertFalse(app.segmentedControls["browse-scope"].exists)
    shot("native-browse-grid")
    tap("browse-filter")
    tap("系统健康")
    XCTAssertTrue(button("category-system-metabolic").exists)
    tap("category-system-metabolic")
    XCTAssertTrue(button("metric-weight").waitForExistence(timeout: 5))
    shot("native-browse-category")
    tap("metric-weight")
    XCTAssertTrue(button("show-history").waitForExistence(timeout: 5))
    shot("native-detail")
    app.navigationBars.buttons.element(boundBy: 0).tap()
    app.navigationBars.buttons.element(boundBy: 0).tap()
    tap("browse-filter")
    tap("补充指标")
    let search = app.searchFields.firstMatch
    search.tap(); search.typeText("weight")
    XCTAssertFalse(button("metric-weight").exists)
    shot("native-browse-filtered-search")
  }
}


extension Flows {
  func testDisableSystemHealthPreservesPins() {
    launchHealth("-uiHealthMock")
    tap("connect-health")
    tap("browse-metrics")
    tap("category-system-metabolic")
    tap("metric-weight")
    tap("pin")
    app.tabBars.buttons["摘要"].tap()
    XCTAssertTrue(button("open-weight").waitForExistence(timeout: 5))
    tap("settings")
    let toggle = app.switches["show-system-health"]
    XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    XCTAssertTrue(button("review-health").waitForNonExistence(timeout: 5))
    XCTAssertEqual(toggle.value as? String, "0")
    tap("done")
    XCTAssertFalse(button("open-weight").exists)
    XCTAssertFalse(button("connect-health-empty").exists)
    tap("browse-metrics")
    // Browse may remember its previous category, which disappears on disable.
    if !button("browse-filter").exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
    tap("browse-filter")
    XCTAssertFalse(button("系统健康").exists)
    tap("全部")
    XCTAssertFalse(button("category-system-metabolic").exists)
    XCTAssertFalse(button("browse-connect-health").exists)
    app.tabBars.buttons["摘要"].tap()
    tap("settings")
    app.switches["show-system-health"].coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    tap("done")
    XCTAssertTrue(button("open-weight").waitForExistence(timeout: 5))
  }
  func testSystemHealthOffAtLaunch() {
    app.launchArguments = ["-uiTest", "-uiHealthMock", "-uiHealthOff", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    XCTAssertTrue(button("open-UA").waitForExistence(timeout: 5))
    XCTAssertFalse(button("open-weight").exists)
    XCTAssertFalse(button("connect-health").exists)
    XCTAssertFalse(button("connect-health-empty").exists)
    tap("settings")
    XCTAssertTrue(app.switches["show-system-health"].exists)
    XCTAssertEqual(app.switches["show-system-health"].value as? String, "0")
    XCTAssertFalse(button("review-health").exists)
  }
}


extension Flows {
  func testFirstLaunchDeclinesSystemHealth() {
    app.launchArguments = ["-uiTest", "-uiHealthMock", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    XCTAssertTrue(app.alerts.buttons["以后再说"].waitForExistence(timeout: 8))
    app.alerts.buttons["以后再说"].tap()
    XCTAssertTrue(button("browse-metrics").waitForExistence(timeout: 5))
    XCTAssertFalse(button("connect-health").exists)
    XCTAssertFalse(button("connect-health-empty").exists)
    XCUIDevice.shared.press(.home)
    app.activate()
    XCTAssertFalse(app.alerts.buttons["开启"].exists)
    tap("settings")
    XCTAssertEqual(app.switches["show-system-health"].value as? String, "0")
    XCTAssertFalse(button("review-health").exists)
  }
}

extension Flows {
  func testDetailPeriodRememberedAcrossMetrics() {
    app.launchArguments = ["-uiTest", "-labFixtures", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    if app.alerts.buttons["以后再说"].waitForExistence(timeout: 2) {
      app.alerts.buttons["以后再说"].tap()
    }
    XCTAssertTrue(button("open-UA").waitForExistence(timeout: 8))
    tap("open-UA")
    XCTAssertTrue(button("月").isSelected)
    tap("年")
    XCTAssertTrue(button("年").isSelected)
    app.navigationBars.buttons.element(boundBy: 0).tap()
    tap("open-ALT")
    XCTAssertTrue(button("年").isSelected)
    tap("日")
    app.navigationBars.buttons.element(boundBy: 0).tap()
    tap("open-UA")
    XCTAssertTrue(button("日").isSelected)
    app.terminate()
    app.launchArguments.append("-preserveDetailPeriod")
    app.launch()
    if app.alerts.buttons["以后再说"].waitForExistence(timeout: 2) { app.alerts.buttons["以后再说"].tap() }
    XCTAssertTrue(button("open-ALT").waitForExistence(timeout: 8))
    tap("open-ALT")
    XCTAssertTrue(button("日").isSelected)
  }
}

extension Flows {
  func testDetailOptionsAndUnitConversion() {
    app.launchArguments = ["-uiTest", "-labFixtures", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    if app.alerts.buttons["以后再说"].waitForExistence(timeout: 2) { app.alerts.buttons["以后再说"].tap() }
    XCTAssertTrue(button("open-UA").waitForExistence(timeout: 8))
    tap("open-UA")
    app.swipeUp()
    tap("toggle-quick-record")
    XCTAssertTrue(button("toggle-quick-record").label.contains("移除"))
    tap("detail-unit")
    let alternate = button("display-unit-mg/dL")
    if alternate.waitForExistence(timeout: 3) { alternate.tap() } else { tap("毫克/分升") }
    XCTAssertTrue(button("detail-unit").label.contains("毫克/分升"))
    tap("show-history")
    XCTAssertTrue(button("reading").waitForExistence(timeout: 5))
    XCTAssertTrue(button("reading").label.contains("原始数值"))
    app.navigationBars.buttons.element(boundBy: 0).tap()
    app.swipeUp()
    tap("data-sources")
    XCTAssertTrue(app.staticTexts["本地记录"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.staticTexts["Apple 健康"].exists)
    app.navigationBars.buttons.element(boundBy: 0).tap()
    app.navigationBars.buttons.element(boundBy: 0).tap()
    XCTAssertTrue(button("quick-UA").waitForExistence(timeout: 5))
    tap("quick-UA")
    XCTAssertTrue(button("unit").label.contains("毫克/分升") || (button("unit").value as? String) == "mg/dL")
    tap("cancel")
  }
}


extension Flows {
  func testDesktopActions() {
    app.launchArguments=["-uiTest","-uiHealthOff","-desktopCheck"]
    app.launch()
    XCTAssertTrue(button("quick-UA").waitForExistence(timeout: 15))
    XCTAssertFalse(app.textFields["input"].exists)
  }
  func testQuickAndPinnedEditors() {
    app.launchArguments = ["-uiTest", "-labFixtures", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    tap("edit-quick")
    let search = app.textFields["edit-list-search"]
    XCTAssertTrue(search.waitForExistence(timeout: 5))
    search.tap(); search.typeText("UA")
    tap("add-list-UA")
    XCTAssertTrue(button("remove-list-UA").waitForExistence(timeout: 5))
    search.tap(); search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2) + "ALT")
    tap("add-list-ALT")
    XCTAssertTrue(button("remove-list-ALT").waitForExistence(timeout: 5))
    // Native sheet remains stable while editing selected rows and available matches.
    tap("done-edit-list")
    XCTAssertTrue(button("quick-UA").waitForExistence(timeout: 5))
    XCTAssertTrue(button("quick-ALT").exists)
    XCTAssertLessThan(button("quick-UA").frame.minX, button("quick-ALT").frame.minX)
    tap("quick-UA")
    XCTAssertTrue(app.textFields["input"].waitForExistence(timeout: 5))
    tap("cancel")
    tap("edit-quick")
    tap("remove-list-UA")
    tap("done-edit-list")
    XCTAssertFalse(button("quick-UA").exists)
    XCTAssertTrue(button("quick-ALT").exists)
    tap("edit-pinned")
    tap("remove-list-Cr")
    tap("done-edit-list")
    XCTAssertFalse(button("open-Cr").exists)
  }
  func testUnifiedLegacyAndNewGlucose() {
    launch(true)
    tap("open-GLU")
    tap("show-history")
    XCTAssertTrue(app.staticTexts["空腹"].waitForExistence(timeout: 5))
    app.navigationBars.buttons.element(boundBy: 0).tap()
    tap("add")
    let input = app.textFields["input"]
    input.tap(); input.typeText("4.7")
    tap("meal-context")
    tap("餐前")
    tap("save")
    tap("show-history")
    XCTAssertTrue(app.staticTexts["餐前"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["空腹"].exists)
  }
}

extension Flows {
  func testPixelDetailOptionsDark() {
    XCUIDevice.shared.appearance = .dark
    defer { XCUIDevice.shared.appearance = .light }
    app.launchArguments = ["-uiTest", "-uiDark", "-labFixtures", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    if app.alerts.buttons["以后再说"].waitForExistence(timeout: 2) { app.alerts.buttons["以后再说"].tap() }
    tap("open-UA")
    app.swipeUp()
    XCTAssertTrue(app.staticTexts["关于尿酸"].waitForExistence(timeout: 5))
    XCTAssertTrue(button("toggle-quick-record").exists)
    XCTAssertTrue(button("pin").exists)
    XCTAssertTrue(button("show-history").exists)
    XCTAssertTrue(button("data-sources").exists)
    XCTAssertTrue(button("detail-unit").exists)
    shot("detail-options-after-dark")
    tap("toggle-quick-record")
    XCTAssertTrue(button("toggle-quick-record").label.contains("移除"))
    tap("toggle-quick-record")
    tap("detail-unit")
    let alternate = button("display-unit-mg/dL")
    if alternate.waitForExistence(timeout: 2) { alternate.tap() }
    else { tap("毫克/分升") }
    XCTAssertTrue(button("detail-unit").label.contains("毫克/分升"))
    tap("data-sources")
    XCTAssertTrue(app.staticTexts["本地记录"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.staticTexts["Apple 健康"].exists)
    shot("detail-sources-after-dark")
  }
}

extension Flows {
  func testPixelDetailSnapshotDark() {
    XCUIDevice.shared.appearance = .dark
    defer { XCUIDevice.shared.appearance = .light }
    app.launchArguments = ["-uiTest", "-uiDark", "-labFixtures", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    if app.alerts.buttons["以后再说"].waitForExistence(timeout: 2) { app.alerts.buttons["以后再说"].tap() }
    tap("open-UA")
    app.swipeUp()
    XCTAssertTrue(app.staticTexts["关于尿酸"].waitForExistence(timeout: 5))
    shot("detail-final-dark")
  }
}

extension Flows {
  func testOfflineNoUsageStatistics() {
    app.launchArguments = ["-uiTest", "-uiHealthMock", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    XCTAssertTrue(app.alerts.buttons["以后再说"].waitForExistence(timeout: 8))
    app.alerts.buttons["以后再说"].tap()
    XCTAssertTrue(button("browse-metrics").waitForExistence(timeout: 5))
    tap("settings")
    XCTAssertFalse(app.switches["usage-analytics-toggle"].exists)
    XCTAssertFalse(app.staticTexts["匿名使用统计"].exists)
    XCTAssertTrue(app.switches["show-system-health"].exists)
    tap("done")
    XCTAssertTrue(button("browse-metrics").waitForExistence(timeout: 5))
    app.terminate()
    app.launch()
    XCTAssertTrue(app.alerts.buttons["以后再说"].waitForExistence(timeout: 8))
    app.alerts.buttons["以后再说"].tap()
    XCTAssertTrue(button("browse-metrics").waitForExistence(timeout: 5))
  }
}

extension Flows {
  func testEditorFirstKeyAndDraftFocus() {
    app.launchArguments = ["-uiTest", "-labFixtures", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    tap("open-UA")
    tap("add")
    let input = app.textFields["input"]
    XCTAssertTrue(input.waitForExistence(timeout: 5))
    XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
    app.typeText("4")
    XCTAssertEqual(input.value as? String, "4")
    input.typeText("2")
    XCTAssertEqual(input.value as? String, "42")
    let note = app.descendants(matching: .any)["note"].firstMatch
    XCTAssertTrue(note.waitForExistence(timeout: 5))
    note.tap()
    note.typeText("a")
    XCTAssertEqual(note.value as? String, "a")
    note.typeText("bc")
    XCTAssertEqual(note.value as? String, "abc")
    XCTAssertEqual(input.value as? String, "42")
    tap("cancel")
  }
}
