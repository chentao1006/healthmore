import XCTest

#if !targetEnvironment(macCatalyst)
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
  // Duo presents the same native TabView and navigation controls in its side rail,
  // not under a TabBar/NavigationBar accessibility container.
  func tab(_ label: String) -> XCUIElement {
    let standard = app.tabBars.buttons[label].firstMatch
    if standard.exists { return standard }
    let direct = app.buttons[label].firstMatch
    if direct.exists { return direct }
    let match = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label))
    if let control = match.allElementsBoundByIndex.first(where: {
      $0.isHittable && $0.elementType != .staticText && $0.elementType != .navigationBar
    }) { return control }
    return match.firstMatch
  }
  func goBack() {
    let rail = app.descendants(matching: .any).matching(identifier: "BackButton").firstMatch
    if rail.waitForExistence(timeout: 3) {
      if rail.isHittable { rail.tap(); return }
      // On Duo the native side-rail control can report non-hittable immediately
      // after dismissing a sheet, despite being visible in the hierarchy.
      let frame = rail.frame
      if !frame.isEmpty && app.frame.contains(CGPoint(x: frame.midX,y: frame.midY)) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0,dy: 0)).withOffset(CGVector(dx:frame.midX-app.frame.minX,dy:frame.midY-app.frame.minY)).tap(); return
      }
    }
    let ordinary = app.navigationBars.buttons.element(boundBy: 0)
    XCTAssertTrue(ordinary.waitForExistence(timeout: 5))
    ordinary.tap()
  }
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
  func testCloudSyncOptInAndOff() throws {
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-cloudSyncSkipInitialForeground","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();tap("settings")
    let toggle=app.switches["icloud-sync-toggle"]
    for _ in 0..<4 where !toggle.isHittable {app.swipeUp()}
    guard toggle.waitForExistence(timeout:5) else{throw XCTSkip("Cloud sync development flag not enabled")}
    XCTAssertEqual(toggle.value as? String,"0")
    toggle.coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap()
    XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout:4))
    app.alerts.buttons["Cancel"].tap()
    XCTAssertEqual(toggle.value as? String,"0")
    toggle.coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap();app.alerts.buttons["Enable Sync"].tap()
    XCTAssertTrue(app.staticTexts["Simulated test: no iCloud connection"].waitForExistence(timeout:12))
    XCTAssertEqual(toggle.value as? String,"1")
    let last=app.staticTexts["icloud-sync-last-time"]
    XCTAssertTrue(last.waitForExistence(timeout:5))
    let timeText=last.label
    XCTAssertTrue(timeText.contains(":") && timeText.contains("/"),"Expected fixed date and time, got \(timeText)")
    XCTAssertFalse(timeText.lowercased().contains("ago"))
    XCTAssertTrue(app.staticTexts["Data and privacy"].exists)
    XCTAssertFalse(app.buttons["icloud-sync-now"].exists)
    shot("icloud-sync-opt-in")
    toggle.coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap();XCTAssertEqual(toggle.value as? String,"0")
    XCTAssertFalse(app.buttons["icloud-sync-now"].exists)
    shot("icloud-sync-off")
  }
  func testReportExportNavigationAndPreview() {
    app.launchArguments = ["-uiTest","-labFixtures","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    let export=tab("Export")
    XCTAssertTrue(export.waitForExistence(timeout:10));export.tap()
    let json=button("export-format-json")
    if !json.isHittable {app.swipeUp()}
    XCTAssertTrue(json.waitForExistence(timeout:5));json.tap()
    let generate=button("generate-report")
    for _ in 0..<4 where !generate.isHittable {app.swipeUp()}
    XCTAssertTrue(generate.waitForExistence(timeout:5))
    XCTAssertTrue(generate.isEnabled);generate.tap()
    XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout:15))
    shot("report-json-preview")
    app.buttons["Close"].tap()
    XCTAssertTrue(generate.waitForExistence(timeout:5),"Preview closes to retained configuration")
    tap("close-report-configuration")
    let recent=app.staticTexts["Recent exports"]
    // A short landscape viewport virtualizes the section below the format rows.
    for _ in 0..<4 where !recent.exists { app.swipeUp() }
    XCTAssertTrue(recent.waitForExistence(timeout:8) || app.staticTexts["Recent Exports"].exists)
    shot("report-history")
  }
  func testSummaryEqualCardHeightsEnglish() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();let ua=button("open-UA"),alt=button("open-ALT"),cr=button("open-Cr")
    XCTAssertTrue(ua.waitForExistence(timeout:10));XCTAssertTrue(alt.exists);XCTAssertTrue(cr.exists)
    if app.frame.width>=900 {
      XCTAssertEqual(ua.frame.minY,alt.frame.minY,accuracy:1)
      XCTAssertEqual(alt.frame.minY,cr.frame.minY,accuracy:1)
      XCTAssertEqual(ua.frame.height,alt.frame.height,accuracy:1)
      XCTAssertEqual(alt.frame.height,cr.frame.height,accuracy:1)
      XCTAssertEqual(ua.frame.maxY,cr.frame.maxY,accuracy:1)
      XCTAssertLessThan(ua.frame.minX,alt.frame.minX)
    }
    shot("summary-equal-card-heights-en")
  }
  func testReportAllFormatsEndToEnd() {
    continueAfterFailure=false
    let run=UUID().uuidString
    print("REPORT_UI_RUN=\(run)")
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-reportUITestRun",run,"-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    let export=tab("Export")
    XCTAssertTrue(export.waitForExistence(timeout:10));export.tap()
    for (ext,title) in [("pdf","PDF"),("md","Markdown"),("csv","CSV"),("xlsx","XLSX"),("json","JSON"),("png","PNG")] {
      let format=button("export-format-"+ext)
      for _ in 0..<4 where !format.isHittable { app.swipeDown() }
      for _ in 0..<4 where !format.isHittable { app.swipeUp() }
      XCTAssertTrue(format.exists && format.isHittable,"format \(ext)")
      format.tap()
      let generate=button("generate-report")
      for _ in 0..<7 where !generate.isHittable { app.swipeUp() }
      XCTAssertTrue(generate.waitForExistence(timeout:5),"generate \(ext)")
      XCTAssertTrue(generate.isEnabled,"fixture data \(ext)")
      generate.tap()
      let close=button("close-report-preview")
      XCTAssertTrue(close.waitForExistence(timeout:20),"preview \(ext)")
      XCTAssertTrue(app.navigationBars[title].exists || app.staticTexts[title].exists,"preview title \(ext)")
      XCTAssertTrue(app.buttons["Save file"].exists,"save button \(ext)")
      if ext == "xlsx" {
        // A toolbar is not proof of a successful workbook preview: assert real visible sheet cells.
        let actual=app.staticTexts["workbook-cell-0-0"]
        XCTAssertTrue(actual.waitForExistence(timeout:12))
        XCTAssertEqual(actual.label,"metric_id")
        XCTAssertEqual(app.staticTexts["workbook-cell-1-0"].label,"ALT")
        let picker=button("workbook-sheet-picker");XCTAssertTrue(picker.exists);picker.tap();tap("Measurements")
        XCTAssertEqual(app.staticTexts["workbook-cell-0-0"].label,"record_id")
      }
      shot("report-actual-"+ext)
      close.tap()
      XCTAssertTrue(generate.waitForExistence(timeout:5),"configuration retained \(ext)")
      tap("close-report-configuration")
      XCTAssertTrue(format.waitForExistence(timeout:8),"returned \(ext)")
    }
    let recent=app.staticTexts["Recent exports"]
    for _ in 0..<5 where !recent.isHittable { app.swipeUp() }
    XCTAssertTrue(recent.waitForExistence(timeout:5))
    for ext in ["pdf","md","csv","xlsx","json","png"] {
      let row=app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "."+ext)).firstMatch
      for _ in 0..<4 where !row.exists {app.swipeUp()}
      XCTAssertTrue(row.exists,"history \(ext)")
    }
    shot("report-all-history")
  }
  func testReportEmptyDisablesGeneration() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthOff","-reportUITestRun",UUID().uuidString,"-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();let export=tab("Export");XCTAssertTrue(export.waitForExistence(timeout:10));export.tap()
    let pdf=button("export-format-pdf")
    for _ in 0..<4 where !pdf.isHittable { app.swipeUp() }
    XCTAssertTrue(pdf.exists);pdf.tap()
    let generate=button("generate-report")
    for _ in 0..<6 where !generate.isHittable {app.swipeUp()}
    XCTAssertTrue(generate.waitForExistence(timeout:5));XCTAssertFalse(generate.isEnabled)
    shot("report-empty")
  }
  func testReportScopedPreset() {
    continueAfterFailure=false
    let run=UUID().uuidString
    print("REPORT_SCOPE_RUN=\(run)")
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-reportNotesFixture","-reportUITestRun",run,"-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();let export=tab("Export");XCTAssertTrue(export.waitForExistence(timeout:10));export.tap()
    let json=button("export-format-json")
    for _ in 0..<4 where !json.isHittable {app.swipeUp()}
    XCTAssertTrue(json.exists);json.tap()
    let range=button("report-range");XCTAssertTrue(range.waitForExistence(timeout:5));range.tap()
    tap("Today")
    tap("report-scope");tap("Select manually")
    tap("Choose metrics")
    let uric=app.switches["report-metric-UA"]
    for _ in 0..<4 where !uric.isHittable {app.swipeUp()}
    XCTAssertTrue(uric.exists)
    uric.coordinate(withNormalizedOffset:CGVector(dx:0.94,dy:0.5)).tap()
    let on=NSPredicate(format:"value == %@", "1")
    XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:on,object:uric)],timeout:5),.completed)
    let modalBack=app.navigationBars["Choose metrics"].buttons.firstMatch
    if modalBack.exists {modalBack.tap()} else {goBack()}
    let notes=app.switches["report-notes"]
    for _ in 0..<4 where !notes.isHittable {app.swipeUp()}
    XCTAssertTrue(notes.exists);notes.coordinate(withNormalizedOffset:CGVector(dx:0.94,dy:0.5)).tap()
    XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:on,object:notes)],timeout:5),.completed)
    let name=app.textFields["report-preset-name"]
    for _ in 0..<7 where !name.isHittable {app.swipeUp()}
    XCTAssertTrue(name.exists);name.tap();name.typeText("Today UA with note")
    let savePreset=button("report-preset-save")
    for _ in 0..<4 where !savePreset.isHittable {app.swipeUp()}
    XCTAssertTrue(savePreset.isEnabled);savePreset.tap()
    let generate=button("generate-report")
    for _ in 0..<4 where !generate.isHittable {app.swipeDown()}
    XCTAssertTrue(generate.isEnabled);generate.tap()
    let close=button("close-report-preview")
    XCTAssertTrue(close.waitForExistence(timeout:20));shot("scoped-report-json");close.tap()
    XCTAssertTrue(generate.waitForExistence(timeout:5))
    for _ in 0..<4 where !notes.isHittable {app.swipeDown()}
    XCTAssertEqual(notes.value as? String,"1","Closing preview preserves configuration notes")
    tap("close-report-configuration")
    let preset=button("Today UA with note")
    for _ in 0..<5 where !preset.isHittable {app.swipeUp()}
    XCTAssertTrue(preset.exists);preset.tap()
    // The restored preset must preserve the chosen date, data scope and notes flag.
    XCTAssertTrue(range.waitForExistence(timeout:5))
    // Menu picker accessibility values vary by device. Verify actual records by
    // generating a second file from the reopened preset, not by interpreting a label.
    for _ in 0..<4 where !notes.isHittable {app.swipeUp()}
    XCTAssertEqual(notes.value as? String,"1")
    shot("scoped-preset-restored")
    for _ in 0..<7 where !generate.isHittable {app.swipeUp()}
    XCTAssertTrue(generate.isEnabled);generate.tap()
    XCTAssertTrue(close.waitForExistence(timeout:20));shot("scoped-preset-output");close.tap()
  }
  func testReportPNG55MetricsMultiImagePreviewShare() throws {
    try verifyPNGPagination(count:55,square:false)
  }
  func testReportPNG133MetricsSquarePreviewShare() throws {
    try verifyPNGPagination(count:133,square:true)
  }
  private func verifyPNGPagination(count:Int,square:Bool) throws {
    continueAfterFailure=false
    let run=UUID().uuidString
    print("REPORT_PNG_RUN_\(count)=\(run)")
    app.launchArguments=["-uiTest","-uiHealthOff","-reportManyMetricsFixture","-reportUITestRun",run,"-AppleLanguages","(en)","-AppleLocale","en_US"]+(count==133 ? ["-report133"]:[])
    app.launch();tab("Export").tap()
    let png=button("export-format-png");for _ in 0..<4 where !png.isHittable{app.swipeUp()}
    XCTAssertTrue(png.waitForExistence(timeout:5));png.tap()
    let toggle=app.switches["report-square"],info=app.staticTexts["report-pagination-info"]
    // Form accessibility can mark a partially offscreen switch hittable;
    // scroll to the explanatory footer first so the actual row is on-screen.
    for _ in 0..<5 where !info.isHittable{app.swipeUp()}
    XCTAssertTrue(info.waitForExistence(timeout:5));XCTAssertTrue(toggle.exists);XCTAssertTrue(toggle.isEnabled)
    if square{
      shot("png-\(count)-square-before")
      print("SQUARE_SWITCH_FRAME=\(toggle.frame) APP=\(app.frame)")
      toggle.coordinate(withNormalizedOffset:CGVector(dx:0.94,dy:0.5)).tap()
      XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == %@","1"),object:toggle)],timeout:5),.completed)
      shot("png-\(count)-square-selected")
    }
    let export=button("generate-report");XCTAssertTrue(export.isEnabled);export.tap()
    let close=button("close-report-preview");XCTAssertTrue(close.waitForExistence(timeout:75))
    let page=app.staticTexts["report-png-page"],next=button("report-png-next"),prev=button("report-png-previous")
    XCTAssertTrue(page.waitForExistence(timeout:5));let first=page.label
    XCTAssertTrue(first.hasPrefix("Image 1 of "));XCTAssertTrue(next.isEnabled);XCTAssertFalse(prev.isEnabled)
    XCTAssertTrue(app.images["report-png-image"].waitForExistence(timeout:8));shot("png-\(count)-first")
    next.tap();XCTAssertTrue(page.label.hasPrefix("Image 2 of "));XCTAssertTrue(app.images["report-png-image"].waitForExistence(timeout:8));shot("png-\(count)-second")
    prev.tap();XCTAssertEqual(page.label,first)
    XCTAssertTrue(button("report-save-all").isEnabled);XCTAssertTrue(button("report-share-all").isEnabled)
    if count==55 {
      button("report-save-all").tap()
      let save=app.buttons.matching(NSPredicate(format:"label IN %@",["拷贝","Copy","保存","存储","储存","Save"])).firstMatch
      XCTAssertTrue(save.waitForExistence(timeout:15));shot("png-55-save-all-picker");save.tap()
      XCTAssertTrue(close.waitForExistence(timeout:15))
    }
    // Closing preview must reopen the same configuration, not the Export tab.
    close.tap();XCTAssertTrue(export.waitForExistence(timeout:5))
    XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == false"),object:close)],timeout:8),.completed)
    if square{for _ in 0..<4 where !toggle.isHittable{app.swipeDown()};XCTAssertEqual(toggle.value as? String,"1")}
    shot("png-\(count)-configuration-retained")
    export.tap();XCTAssertTrue(close.waitForExistence(timeout:75));XCTAssertTrue(page.waitForExistence(timeout:5))
    // Share the complete set through the native system sheet and leave it visible
    // for evidence rather than accidentally interacting with a third-party target.
    button("report-share-all").tap()
    let pages=first.split(separator:" ").last.map(String.init) ?? ""
    let shareCount=app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@ AND (label CONTAINS %@ OR label CONTAINS %@ OR label CONTAINS[c] %@ OR label CONTAINS[c] %@ OR label CONTAINS[c] %@)",pages,"张图像","个文稿","images","photos","documents")).firstMatch
    XCTAssertTrue(shareCount.waitForExistence(timeout:45),"Native share provider should show every image")
    shot("png-\(count)-share-all")

  }
  func testReportSelectedLanguageAndRetainedConfiguration() {
    continueAfterFailure=false
    let run=UUID().uuidString
    print("REPORT_LOCALE_RUN=\(run)")
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-reportNotesFixture","-reportUITestRun",run,"-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();tab("Export").tap()
    let md=button("export-format-md")
    for _ in 0..<4 where !md.isHittable{app.swipeUp()}
    XCTAssertTrue(md.waitForExistence(timeout:5));md.tap()
    let picker=button("report-language"),export=button("generate-report"),close=button("close-report-preview")
    func renderExpect(_ text:String,shotName:String){
      XCTAssertTrue(export.waitForExistence(timeout:5));XCTAssertEqual(export.label,"Export");export.tap()
      XCTAssertTrue(close.waitForExistence(timeout:20))
      XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@",text)).firstMatch.waitForExistence(timeout:8))
      shot(shotName);close.tap();XCTAssertTrue(export.waitForExistence(timeout:5))
    }
    let notes=app.switches["report-notes"]
    for _ in 0..<4 where !notes.isHittable{app.swipeUp()}
    XCTAssertTrue(notes.isEnabled);notes.coordinate(withNormalizedOffset:CGVector(dx:0.94,dy:0.5)).tap()
    XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == %@","1"),object:notes)],timeout:5),.completed)
    renderExpect("Health records report",shotName:"report-default-en")
    for _ in 0..<4 where !picker.isHittable{app.swipeUp()}
    XCTAssertTrue(picker.waitForExistence(timeout:5));picker.tap()
    let chinese=app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "简体")).firstMatch
    XCTAssertTrue(chinese.waitForExistence(timeout:5));chinese.tap()
    renderExpect("衡记",shotName:"report-selected-zh")
    for _ in 0..<4 where !picker.isHittable{app.swipeUp()}
    picker.tap();let follow=app.buttons["Follow system"].firstMatch
    XCTAssertTrue(follow.waitForExistence(timeout:5));follow.tap()
    renderExpect("Health records report",shotName:"report-restored-default-en")
    shot("report-returned-configuration");tap("close-report-configuration")
  }
  func testReportSystemConsentIsPerExport() {
    continueAfterFailure=false
    let run=UUID().uuidString
    print("REPORT_CONSENT_RUN=\(run)")
    app.launchArguments=["-uiTest","-uiHealthMock","-labFixtures","-reportUITestRun",run,"-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    if app.alerts.buttons["Enable"].waitForExistence(timeout:5) {app.alerts.buttons["Enable"].tap()}
    tap("connect-health")
    let export=tab("Export")
    XCTAssertTrue(export.waitForExistence(timeout:10));export.tap()
    let json=button("export-format-json"),system=app.switches["report-system-source"],close=button("close-report-preview"),generate=button("generate-report")
    for allow in [false,true] {
      for _ in 0..<5 where !json.isHittable {app.swipeUp()}
      XCTAssertTrue(json.exists);json.tap()
      for _ in 0..<5 where !system.isHittable {app.swipeUp()}
      XCTAssertTrue(system.waitForExistence(timeout:5));XCTAssertEqual(system.value as? String,"0")
      system.coordinate(withNormalizedOffset:CGVector(dx:0.94,dy:0.5)).tap()
      let alert=app.alerts.firstMatch
      XCTAssertTrue(alert.waitForExistence(timeout:5));XCTAssertTrue(alert.staticTexts["Export Apple Health data?"].exists)
      alert.buttons[allow ? "Confirm":"Cancel"].tap()
      let expected=NSPredicate(format:"value == %@",allow ? "1":"0")
      XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:expected,object:system)],timeout:5),.completed)
      for _ in 0..<7 where !generate.isHittable {app.swipeUp()}
      XCTAssertTrue(generate.isEnabled);generate.tap()
      XCTAssertTrue(close.waitForExistence(timeout:20));shot(allow ? "report-consented-system":"report-declined-system");close.tap()
      XCTAssertTrue(generate.waitForExistence(timeout:5))
      if allow {
        XCTAssertEqual(system.value as? String,"1","Closing preview keeps the source selection")
        generate.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout:5),"A second export requires renewed consent")
        app.alerts.buttons["Cancel"].tap()
      }
      tap("close-report-configuration")
    }
    // A new export again starts with system source off, even after confirmation.
    for _ in 0..<5 where !json.isHittable {app.swipeDown()}
    for _ in 0..<5 where !json.isHittable {app.swipeUp()}
    XCTAssertTrue(json.exists);json.tap()
    for _ in 0..<5 where !system.isHittable {app.swipeUp()}
    XCTAssertTrue(system.exists);XCTAssertEqual(system.value as? String,"0");tap("Cancel")
  }
  func testHealthTransientRefreshKeepsReadingsAndSearch() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthMock","-uiHealthTransientRefresh","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    if app.alerts.buttons["Enable"].waitForExistence(timeout:5){app.alerts.buttons["Enable"].tap()}
    tap("connect-health")
    let glucose=button("open-GLU"),pressure=button("open-BP")
    XCTAssertTrue(glucose.waitForExistence(timeout:10));XCTAssertTrue(pressure.exists)
    tap("settings");XCTAssertEqual(app.switches["show-system-health"].value as? String,"1");tap("refresh-health");tap("done")
    XCTAssertTrue(glucose.waitForExistence(timeout:8));XCTAssertTrue(pressure.exists)
    let notice=app.staticTexts["health-stale-notice"]
    for _ in 0..<3 where !notice.exists {app.swipeUp()}
    XCTAssertTrue(notice.exists,"Must distinguish previous readings from an authoritative fresh query")
    for _ in 0..<3 where !glucose.isHittable {app.swipeDown()}
    glucose.tap();XCTAssertTrue(app.descendants(matching:.any)["metric-summary"].firstMatch.waitForExistence(timeout:8))
    shot("health-transient-glucose-detail");XCTAssertTrue(app.descendants(matching:.any)["detail-partial-records"].firstMatch.waitForExistence(timeout:5));goBack()
    pressure.tap();XCTAssertTrue(app.descendants(matching:.any)["metric-summary"].firstMatch.waitForExistence(timeout:8));shot("health-transient-pressure-detail");goBack()
    let browse=tab("Browse");browse.tap();let search=app.searchFields.firstMatch;search.tap();search.typeText("GLU")
    XCTAssertTrue(button("metric-GLU").waitForExistence(timeout:8));shot("health-transient-glucose-search")
  }
  func testSystemHealthChoicePersistsAcrossLaunch() {
    continueAfterFailure=false
    let run=UUID().uuidString
    app.launchArguments=["-uiTest","-uiHealthMock","-uiPersistentPrefs",run,"-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    XCTAssertTrue(app.alerts.buttons["Enable"].waitForExistence(timeout:8));app.alerts.buttons["Enable"].tap();tap("connect-health")
    tap("settings");let choice=app.switches["show-system-health"];XCTAssertTrue(choice.waitForExistence(timeout:5));XCTAssertEqual(choice.value as? String,"1");tap("done")
    app.terminate();app.launch();tap("settings");XCTAssertEqual(choice.value as? String,"1")
    choice.coordinate(withNormalizedOffset:CGVector(dx:0.94,dy:0.5)).tap()
    XCTAssertTrue(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == %@","0"),object:choice)],timeout:5) == .completed)
    tap("done");app.terminate();app.launch();tap("settings");XCTAssertEqual(choice.value as? String,"0");tap("done")
    XCTAssertFalse(app.alerts.buttons["Enable"].exists)
  }
  func testLocalRecordAndPinPersistAcrossRestart() {
    continueAfterFailure=false
    let run=UUID().uuidString
    app.launchArguments=["-uiTest","-uiPersistentPrefs",run,"-uiPersistentStore","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch();tab("浏览").tap();let search=app.searchFields.firstMatch;search.tap();search.typeText("UA");tap("metric-UA");tap("add")
    let input=app.textFields["input"];input.tap();input.typeText("382")
    let note=app.descendants(matching:.any)["note"].firstMatch;note.tap();note.typeText("Persistence example")
    tap("save");tap("pin");app.terminate();app.launch()
    let pin=button("open-UA");XCTAssertTrue(pin.waitForExistence(timeout:8));XCTAssertTrue(pin.label.contains("382"));shot("persistent-pin-after-restart")
    // The foldable layout settles its columns after initial launch. Tap the
    // visible title area after the geometry update, rather than the old center.
    pin.coordinate(withNormalizedOffset:CGVector(dx:0.16,dy:0.28)).tap();XCTAssertTrue(button("add").waitForExistence(timeout:8));tap("show-history")
    let row=button("reading");XCTAssertTrue(row.waitForExistence(timeout:8));XCTAssertTrue(row.label.contains("Persistence example"));XCTAssertTrue(row.label.contains("382"))
    shot("local-record-history-compact");tap("edit-history");shot("local-record-history-edit");tap("history-delete");app.alerts.buttons["删除"].tap();XCTAssertTrue(row.waitForNonExistence(timeout:5));app.terminate();app.launch()
    XCTAssertTrue(pin.waitForExistence(timeout:8));shot("persistent-pin-after-delete-restart");pin.coordinate(withNormalizedOffset:CGVector(dx:0.16,dy:0.28)).tap();XCTAssertTrue(button("add").waitForExistence(timeout:8));XCTAssertFalse(button("show-history").exists);shot("local-record-and-pin-persisted")
  }
  func testChartHorizontalHistoryContinuous() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-labFixtures","-annualLabFixtures","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();tap("open-UA")
    let label=app.descendants(matching:.any)["metric-period-label"].firstMatch
    let chart=app.descendants(matching:.any)["metric-chart"].firstMatch
    XCTAssertTrue(chart.waitForExistence(timeout:8));XCTAssertTrue(label.waitForExistence(timeout:5))
    let iso=ISO8601DateFormatter()
    func start()->Date {
      guard let value=label.value as? String,let date=iso.date(from:value) else{
        XCTFail("Missing exact viewport start: \(String(describing:label.value))");return .distantPast
      }
      return date
    }
    func drag(_ from:Double,_ to:Double,velocity:XCUIGestureVelocity = .slow,hold:TimeInterval=0.4) {
      let first=chart.coordinate(withNormalizedOffset:CGVector(dx:from,dy:0.53))
      let last=chart.coordinate(withNormalizedOffset:CGVector(dx:to,dy:0.53))
      first.press(forDuration:0.08,thenDragTo:last,withVelocity:velocity,thenHoldForDuration:hold)
    }
    let current=start();shot("chart-continuous-current")
    drag(0.42,0.60)
    let older=start()
    let delta=current.timeIntervalSince(older)/86400
    XCTAssertGreaterThan(delta,0.2,"Small pan must move the timeline")
    XCTAssertLessThan(delta,25,"A short gesture must not advance an entire monthly page")
    shot("chart-continuous-small-pan")
    drag(0.35,0.70)
    let farther=start()
    XCTAssertLessThan(farther,older)
    XCTAssertGreaterThan(older.timeIntervalSince(farther),current.timeIntervalSince(older),"Longer drag should move more than a shorter drag")
    shot("chart-continuous-long-pan")
    // A fast release applies bounded time-based inertia, not a page snap.
    drag(0.30,0.80,velocity:.fast,hold:0)
    let flung=start()
    XCTAssertLessThan(flung,farther)
    shot("chart-continuous-fling")
    // Return to the bounded latest date with multiple native swipes.
    for _ in 0..<15 where start()<current.addingTimeInterval(-60) {drag(0.88,0.12,velocity:.fast,hold:0)}
    let latest=start()
    XCTAssertEqual(latest.timeIntervalSince(current),0,accuracy:86400)
    drag(0.80,0.20,velocity:.fast,hold:0)
    XCTAssertEqual(start().timeIntervalSince(latest),0,accuracy:60)
    // Year width remains one year, and an empty historical interval retains a
    // real scroll view. Repeated drags reach the padded historical boundary.
    tap("Y");let year=start()
    for _ in 0..<4 {drag(0.20,0.85,velocity:.fast,hold:0)}
    XCTAssertLessThan(start(),year)
    let empty=app.staticTexts.matching(NSPredicate(format:"identifier == %@ AND label CONTAINS %@","metric-summary","No data")).firstMatch
    XCTAssertTrue(empty.waitForExistence(timeout:5),"The earlier empty interval must remain scrollable")
    XCTAssertTrue(chart.exists);shot("chart-continuous-empty")
    for _ in 0..<5 where empty.exists {drag(0.85,0.15,velocity:.fast,hold:0)}
    XCTAssertTrue(chart.exists);XCTAssertFalse(empty.exists)
    shot("chart-continuous-return")
  }
  func testChartDistantHistoryProportional() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthMock","-uiHealthDistantHistory","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    if app.alerts.buttons["Enable"].waitForExistence(timeout:5){app.alerts.buttons["Enable"].tap()}
    tap("connect-health");tap("open-GLU")
    let label=app.descendants(matching:.any)["metric-period-label"].firstMatch
    let chart=app.descendants(matching:.any)["metric-chart"].firstMatch
    XCTAssertTrue(chart.waitForExistence(timeout:8));XCTAssertTrue(label.waitForExistence(timeout:5))
    let iso=ISO8601DateFormatter()
    func date()->Date {
      guard let value=label.value as? String,let d=iso.date(from:value) else {XCTFail("Missing viewport date");return .distantPast}
      return d
    }
    func gesture(_ a:Double,_ b:Double,velocity:XCUIGestureVelocity = .slow,hold:TimeInterval=0.5) {
      chart.coordinate(withNormalizedOffset:CGVector(dx:a,dy:0.50))
        .press(forDuration:0.08,thenDragTo:chart.coordinate(withNormalizedOffset:CGVector(dx:b,dy:0.50)),withVelocity:velocity,thenHoldForDuration:hold)
    }
    let initial=date(),frame=chart.frame
    shot("distant-current-year")
    // A 10% slow pan through a 12-year provider domain must move only
    // approximately one tenth of the displayed year, never 12 years.
    gesture(0.42,0.52)
    let older=date(),shortDays=initial.timeIntervalSince(older)/86400
    print("DISTANT_SHORT_DAYS=\(shortDays)")
    XCTAssertGreaterThan(shortDays,3);XCTAssertLessThan(shortDays,90)
    sleep(2) // provider oldest-date and buffered range query both complete asynchronously
    XCTAssertEqual(date().timeIntervalSince(older),0,accuracy:1)
    XCTAssertEqual(chart.frame.height,frame.height,accuracy:1);XCTAssertEqual(chart.frame.width,frame.width,accuracy:1);XCTAssertLessThanOrEqual(abs(chart.frame.midY-frame.midY),28)
    XCTAssertFalse(app.staticTexts.matching(NSPredicate(format:"identifier == %@ AND label CONTAINS %@","metric-summary","Could not load complete records")).firstMatch.exists)
    shot("distant-short-year")
    gesture(0.42,0.62)
    let longer=date(),longDays=older.timeIntervalSince(longer)/86400
    print("DISTANT_LONG_DAYS=\(longDays)")
    XCTAssertGreaterThan(longDays,shortDays);XCTAssertLessThan(longDays,150)
    gesture(0.42,0.52,velocity:.fast,hold:0)
    sleep(1) // allow the deliberately bounded deceleration to finish
    let flung=date(),flingDays=longer.timeIntervalSince(flung)/86400
    print("DISTANT_FLING_DAYS=\(flingDays)")
    XCTAssertGreaterThan(flingDays,0);XCTAssertLessThan(flingDays,600)
    sleep(2);XCTAssertEqual(date().timeIntervalSince(flung),0,accuracy:1)
    shot("distant-fling-year")
    for (period,span) in [("D",1.0),("W",7.0),("M",30.0),("6M",180.0)] {
      tap(period);let start=date(),oldFrame=chart.frame
      gesture(0.42,0.57)
      let current=date(),moved=start.timeIntervalSince(current)/86400
      print("DISTANT_\(period)_DAYS=\(moved)")
      XCTAssertGreaterThan(moved,span*0.01)
      XCTAssertLessThan(moved,span*0.45)
      sleep(1);XCTAssertEqual(date().timeIntervalSince(current),0,accuracy:1)
      XCTAssertEqual(chart.frame.height,oldFrame.height,accuracy:1);XCTAssertEqual(chart.frame.width,oldFrame.width,accuracy:1);XCTAssertLessThanOrEqual(abs(chart.frame.midY-oldFrame.midY),28)
      XCTAssertFalse(app.staticTexts.matching(NSPredicate(format:"identifier == %@ AND label CONTAINS %@","metric-summary","Could not load complete records")).firstMatch.exists)
      shot("distant-\(period)-pan")
    }
  }
  func testChartScaleExpandsDuringPan() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-labFixtures","-annualLabFixtures","-uiChartScaleAudit","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();tap("open-UA")
    let chart=app.descendants(matching:.any)["metric-chart"].firstMatch
    let label=app.descendants(matching:.any)["metric-period-label"].firstMatch
    XCTAssertTrue(chart.waitForExistence(timeout:8));XCTAssertTrue(label.waitForExistence(timeout:5))
    let iso=ISO8601DateFormatter()
    func date()->Date {iso.date(from:label.value as? String ?? "") ?? .distantPast}
    func audit()->[String:Int] {
      let value=chart.value as? String ?? ""
      let pairs=value.split(separator:",").compactMap{chunk->(String,Int)? in
        let parts=chunk.split(separator:"=");guard parts.count==2,let n=Int(parts[1]) else{return nil};return(String(parts[0]),n)
      }
      return Dictionary(uniqueKeysWithValues:pairs)
    }
    func drag(_ from:Double,_ to:Double,velocity:XCUIGestureVelocity = .slow,hold:TimeInterval=0.5) {
      chart.coordinate(withNormalizedOffset:CGVector(dx:from,dy:0.52))
        .press(forDuration:0.08,thenDragTo:chart.coordinate(withNormalizedOffset:CGVector(dx:to,dy:0.52)),withVelocity:velocity,thenHoldForDuration:hold)
    }
    let initial=date(),initialFrame=chart.frame
    shot("scale-initial")
    drag(0.42,0.54)
    let highDate=date(),first=audit()
    print("SCALE_HIGH_AUDIT=\(first)")
    XCTAssertGreaterThan(initial.timeIntervalSince(highDate)/86400,4)
    XCTAssertLessThan(initial.timeIntervalSince(highDate)/86400,100)
    XCTAssertGreaterThan(first["frames"] ?? 0,0)
    XCTAssertGreaterThan(first["high"] ?? 0,0,"High point entered while the drag was active")
    XCTAssertEqual(first["out"],0,"Every rendered primary, secondary and bar baseline position must stay in the plot")
    shot("scale-high-visible")
    drag(0.42,0.58)
    let lowDate=date(),second=audit()
    print("SCALE_LOW_AUDIT=\(second)")
    XCTAssertLessThan(lowDate,highDate)
    XCTAssertGreaterThan(second["low"] ?? 0,0,"Low point entered while the drag was active")
    XCTAssertEqual(second["out"],0)
    XCTAssertEqual(chart.frame.midY,initialFrame.midY,accuracy:5)
    shot("scale-both-extremes")
    // Fast release and immediately reverse. The y-axis must contain both
    // extremes throughout actual deceleration and not rebase the x date.
    drag(0.30,0.80,velocity:.fast,hold:0);sleep(1)
    drag(0.78,0.30,velocity:.fast,hold:0);sleep(1)
    let final=audit();print("SCALE_FINAL_AUDIT=\(final)")
    XCTAssertGreaterThan(final["frames"] ?? 0,second["frames"] ?? 0)
    XCTAssertEqual(final["out"],0)
    shot("scale-after-fling")
    // Keep axes and the stable graph while traversing an entirely empty year.
    for _ in 0..<4 {drag(0.20,0.82,velocity:.fast,hold:0);sleep(1)}
    XCTAssertTrue(chart.exists)
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"identifier == %@ AND label CONTAINS %@","metric-summary","No data")).firstMatch.exists)
    XCTAssertEqual(audit()["out"],0)
    shot("scale-empty-grid")
  }
  func testSystemHealthStyleWeight() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-fixtures","-weightStyleFixture","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch();tap("open-weight")
    let summary=app.descendants(matching:.any)["metric-summary"].firstMatch
    let chart=app.descendants(matching:.any)["metric-chart"].firstMatch
    XCTAssertTrue(summary.waitForExistence(timeout:8));XCTAssertTrue(chart.waitForExistence(timeout:8))
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@", "67.43")).firstMatch.waitForExistence(timeout:5))
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@", "公斤")).firstMatch.exists)
    XCTAssertGreaterThanOrEqual(chart.frame.height,270)
    XCTAssertFalse(app.staticTexts["最新"].exists,"Redundant latest row must not appear")
    shot("weight-health-style-year")
    let periodLabel=app.descendants(matching:.any)["metric-period-label"].firstMatch
    let previous=periodLabel.label
    chart.coordinate(withNormalizedOffset:CGVector(dx:0.42,dy:0.50)).tap()
    XCTAssertNotEqual(periodLabel.label,previous,"Point selection still shows the actual sampled bin")
    XCTAssertFalse(app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@", "67.43")).firstMatch.exists)
    shot("weight-health-style-selected")
  }
  func testSystemStyleSparseGlucoseAndGap() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthMock","-uiHealthDistantHistory","-uiHealthGlucoseStyle","-uiChartStyleProbe","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    if app.alerts.buttons["开启"].waitForExistence(timeout:5){app.alerts.buttons["开启"].tap()}
    else if app.alerts.buttons["启用"].waitForExistence(timeout:1){app.alerts.buttons["启用"].tap()}
    tap("connect-health");tap("open-GLU")
    let chart=app.descendants(matching:.any)["metric-chart"].firstMatch
    let label=app.descendants(matching:.any)["metric-period-label"].firstMatch
    XCTAssertTrue(chart.waitForExistence(timeout:8));XCTAssertTrue(label.waitForExistence(timeout:5))
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@", "4.7")).firstMatch.waitForExistence(timeout:8))
    sleep(2)
    let initial=chart.value as? String ?? ""
    print("GLU_STYLE_INITIAL=\(initial)")
    XCTAssertTrue(initial.contains("ticks=0.0,5.0,10.0,15.0"))
    XCTAssertTrue(initial.contains("points=1"))
    let center=Double(initial.components(separatedBy:"center=").last ?? "") ?? -1
    XCTAssertGreaterThan(center,0.9);XCTAssertLessThan(center,1)
    XCTAssertFalse(app.staticTexts["平均"].exists)
    XCTAssertTrue(app.staticTexts["月平均"].exists)
    XCTAssertTrue(button("show-history").exists)
    shot("glucose-reference-sparse-annual")
    chart.coordinate(withNormalizedOffset:CGVector(dx:0.25,dy:0.5))
      .press(forDuration:0.08,thenDragTo:chart.coordinate(withNormalizedOffset:CGVector(dx:0.77,dy:0.5)),withVelocity:.slow,thenHoldForDuration:0.5)
    sleep(2)
    let gap=chart.value as? String ?? ""
    print("GLU_STYLE_GAP=\(gap), range=\(label.label)")
    XCTAssertTrue(gap.contains("points=0"),"No fabricated samples in the empty visible window")
    XCTAssertTrue(gap.contains("line=2"),"Only the genuine bracketing points are used to clip the connecting line")
    XCTAssertTrue(gap.contains("ticks=0.0,5.0,10.0,15.0"))
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@", "无数据")).firstMatch.exists)
    XCTAssertTrue(app.staticTexts["--"].exists)
    XCTAssertFalse(label.label.contains("日"),"Year interval label should use year and month only")
    shot("glucose-reference-bracketed-empty")
    tap("show-history");XCTAssertTrue(app.descendants(matching:.any)["health-reading"].firstMatch.waitForExistence(timeout:5))
  }
  func testAdditionalLanguages() {
    for (tag, region, summary, browse, uricAcid, settings, recent) in [
      ("ja", "ja_JP", "概要", "ブラウズ", "血中尿酸", "設定", "システムのヘルスケアデータを表示"),
      ("ko", "ko_KR", "요약", "둘러보기", "혈중 요산", "설정", "시스템 건강 데이터 표시"),
      ("de", "de_DE", "Zusammenfassung", "Übersicht", "Harnsäure im Blut", "Einstellungen", "System-Gesundheitsdaten anzeigen"),
      ("fr", "fr_FR", "Résumé", "Parcourir", "Acide urique sanguin", "Réglages", "Afficher les données de santé système"),
      ("es", "es_ES", "Resumen", "Explorar", "Ácido úrico en sangre", "Ajustes", "Mostrar datos de salud del sistema"),
      ("it", "it_IT", "Riepilogo", "Sfoglia", "Acido urico nel sangue", "Impostazioni", "Mostra dati sanitari di sistema")
    ] {
      app.launchArguments = ["-uiTest", "-AppleLanguages", "(\(tag))", "-AppleLocale", region]
      app.launch()
      XCTAssertTrue(tab(summary).waitForExistence(timeout: 10), tag)
      XCTAssertTrue(tab(browse).exists, tag)
      tab(browse).tap()
      let search = app.searchFields.firstMatch
      search.tap(); search.typeText("UA")
      XCTAssertTrue(app.staticTexts[uricAcid].waitForExistence(timeout: 5), tag)
      // This localization test validates search and settings independently.
      // SwiftUI's native search keyboard hides compact tabs; relaunch the same
      // language instead of tapping a hidden accessibility element.
      app.terminate()
      app.launch()
      XCTAssertTrue(tab(summary).waitForExistence(timeout:10),tag)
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
    tab("浏览").tap()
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
    tab("浏览").tap()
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
    tab("浏览").tap()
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
      goBack()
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
    goBack()
    tab("浏览").tap()
    shot("27-darkBrowse")
  }
  func testBrowse() {
    launch(true)
    tab("浏览").tap()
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
    goBack()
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
    let summary=app.descendants(matching:.any)["metric-summary"].firstMatch
    let chart=app.descendants(matching:.any)["metric-chart"].firstMatch
    let periodLabel=app.descendants(matching:.any)["metric-period-label"].firstMatch
    let before=periodLabel.label
    chart.coordinate(withNormalizedOffset:CGVector(dx:0.50,dy:0.46)).tap()
    shot("29-point")
    XCTAssertNotEqual(periodLabel.label,before,"Actual chart point selection, not a redundant Latest row")
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@", "公斤")).firstMatch.exists)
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
    XCTAssertFalse(app.buttons.matching(identifier:"reading").allElementsBoundByIndex.contains{$0.label.contains("138")})
    goBack()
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
    goBack()
    tap("月")
    let summary=app.descendants(matching:.any)["metric-summary"].firstMatch
    let chart=app.descendants(matching:.any)["metric-chart"].firstMatch
    let periodLabel=app.descendants(matching:.any)["metric-period-label"].firstMatch
    let before=periodLabel.label
    chart.coordinate(withNormalizedOffset:CGVector(dx:0.50,dy:0.46)).tap()
    shot("29-point")
    XCTAssertNotEqual(periodLabel.label,before,"Actual chart point selection, not a redundant Latest row")
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@", "公斤")).firstMatch.exists)
  }
}

extension Flows {
  func testFileTransfer() {transferRoundtrip(format:"JSON",encrypted:false)}
  func testCSVImportExportRoundtrip() {transferRoundtrip(format:"CSV",encrypted:false)}
  func testEncryptedBackupRestoreRoundtrip() {transferRoundtrip(format:"Encrypted backup",encrypted:true)}
  private func transferRoundtrip(format:String,encrypted:Bool) {
    continueAfterFailure=false
    let run=UUID().uuidString
    print("TRANSFER_RUN_\(format)=\(run)")
    let args=["-uiTest","-uiHealthOff","-AppleLanguages","(en)","-AppleLocale","en_US","-transferUITestRun",run]
    let pass="synthetic-passphrase"
    func openTransfer(){
      tap("settings");let backup=button("transfer")
      for _ in 0..<5 where !backup.isHittable{app.swipeUp()}
      tap("transfer");XCTAssertTrue(app.navigationBars["Import & Export"].exists)
    }
    func pickSaved(){
      tap("importFile")
      let file=app.cells.matching(NSPredicate(format:"label CONTAINS %@",run)).firstMatch
      XCTAssertTrue(file.waitForExistence(timeout:15),"Saved file must be present in native picker")
      file.tap()
    }
    func unlock(_ password:String){
      let field=app.secureTextFields["transfer-unlock-password"]
      XCTAssertTrue(field.waitForExistence(timeout:8));field.tap()
      if let value=field.value as? String,!value.isEmpty,value != "Backup password" {field.typeText(String(repeating:XCUIKeyboardKey.delete.rawValue,count:value.count))}
      field.typeText(password);tap("transfer-preview-import")
    }
    app.launchArguments=args+["-labFixtures"];app.launch();openTransfer();shot("transfer-\(format)-settings-entry")
    if encrypted{
      let p=app.secureTextFields["transfer-backup-password"],c=app.secureTextFields["transfer-backup-confirm"]
      XCTAssertTrue(p.waitForExistence(timeout:5));p.tap();p.typeText(pass);c.tap();c.typeText(pass)
    } else {tap("format");tap(format)}
    let ex=button("transfer-export")
    for _ in 0..<4 where !ex.isHittable{app.swipeUp()}
    XCTAssertTrue(ex.isEnabled);ex.tap()
    let save=app.buttons.matching(NSPredicate(format:"label IN %@",["拷贝","Copy","保存","存储","储存","Save"])).firstMatch
    XCTAssertTrue(save.waitForExistence(timeout:20));shot("transfer-\(format)-native-save");save.tap()
    XCTAssertTrue(app.staticTexts["Export complete"].waitForExistence(timeout:12));app.alerts.buttons.firstMatch.tap()
    // Reopen with a genuinely empty isolated SwiftData store, then import the exact saved file.
    app.terminate();app.launchArguments=args;app.launch();openTransfer();pickSaved()
    if encrypted {
      unlock("wrong-password")
      XCTAssertTrue(app.staticTexts["Wrong password or damaged backup"].waitForExistence(timeout:12));shot("backup-wrong-password");app.alerts.buttons.firstMatch.tap()
      unlock(pass)
    }
    let merge=button("transfer-confirm-merge")
    XCTAssertTrue(merge.waitForExistence(timeout:12));XCTAssertTrue(merge.isEnabled);shot("transfer-\(format)-restore-preview");merge.tap()
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@","Imported 27 records")).firstMatch.waitForExistence(timeout:12));shot("transfer-\(format)-restored");app.alerts.buttons.firstMatch.tap()
    pickSaved();if encrypted{unlock(pass)}
    XCTAssertTrue(merge.waitForExistence(timeout:12));XCTAssertFalse(merge.isEnabled);shot("transfer-\(format)-duplicates-skipped")
    // Check actual restored data via app page.
    tap("Cancel");goBack();tap("done");tab("Browse").tap()
    let search=app.searchFields.firstMatch;XCTAssertTrue(search.waitForExistence(timeout:5));search.tap();search.typeText("UA");tap("metric-UA")
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label CONTAINS %@","382")).firstMatch.waitForExistence(timeout:5));shot("transfer-\(format)-real-restored-value")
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
    tap("show-history");XCTAssertTrue(app.descendants(matching:.any)["health-reading"].firstMatch.waitForExistence(timeout:5))
    XCTAssertFalse(button("reading").exists)
    goBack()
    goBack()
    tab("摘要").tap()
    XCTAssertTrue(button("open-weight").waitForExistence(timeout: 5))
    XCTAssertFalse(button("open-steps").exists)
    tap("settings")
    tap("refresh-health")
    tap("done")
    XCTAssertTrue(button("open-weight").exists)
    tap("open-weight")
    tap("show-history");XCTAssertTrue(app.descendants(matching:.any)["health-reading"].firstMatch.waitForExistence(timeout:5))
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
    tab("浏览").tap()
    let search = app.searchFields.firstMatch
    search.tap()
    search.typeText("HRV_SDNN")
    tap("metric-HRV_SDNN")
    tap("show-history");XCTAssertTrue(app.descendants(matching:.any)["health-reading"].firstMatch.waitForExistence(timeout:5))
  }
}


// Genuine localized website screenshots; all records are generated in the Debug simulator's in-memory database.
extension Flows {
  func testWebsiteLocalizedExamples() {
    continueAfterFailure = false
    for (tag, region, summary, annual, uricAcid) in [
      ("zh-Hans", "zh_CN", "摘要", "年", "血尿酸"),
      ("zh-Hant", "zh_TW", "摘要", "年", "血尿酸"),
      ("en", "en_US", "Summary", "Y", "Blood uric acid"),
      ("ja", "ja_JP", "概要", "年", "血中尿酸"),
      ("ko", "ko_KR", "요약", "년", "혈중 요산"),
      ("de", "de_DE", "Zusammenfassung", "J", "Harnsäure im Blut"),
      ("fr", "fr_FR", "Résumé", "A", "Acide urique sanguin"),
      ("es", "es_ES", "Resumen", "A", "Ácido úrico en sangre"),
      ("it", "it_IT", "Riepilogo", "A", "Acido urico nel sangue")
    ] {
      app.launchArguments = ["-uiTest", "-labFixtures", "-annualLabFixtures", "-AppleLanguages", "(\(tag))", "-AppleLocale", region]
      app.launch()
      if button("skip-health").waitForExistence(timeout: 3) { button("skip-health").tap() }
      XCTAssertTrue(tab(summary).waitForExistence(timeout: 10), tag)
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
    XCTAssertTrue(button("show-history").exists)
    shot("native-detail")
    goBack()
    goBack()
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
    tab("摘要").tap()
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
    if !button("browse-filter").exists { goBack() }
    tap("browse-filter")
    XCTAssertFalse(button("系统健康").exists)
    tap("全部")
    XCTAssertFalse(button("category-system-metabolic").exists)
    XCTAssertFalse(button("browse-connect-health").exists)
    tab("摘要").tap()
    tap("settings")
    app.switches["show-system-health"].coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    tap("done")
    XCTAssertTrue(button("open-weight").waitForExistence(timeout: 5))
  }
  func testBloodPressureSearch() {
    continueAfterFailure = false
    app.launchArguments = ["-uiTest","-uiHealthMock","-uiDark","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    if app.alerts.buttons["开启"].waitForExistence(timeout:5){app.alerts.buttons["开启"].tap()}
    tap("connect-health")
    tab("浏览").tap()
    let field = app.searchFields.firstMatch
    field.tap()
    field.typeText("血压")
    XCTAssertTrue(button("metric-BP").waitForExistence(timeout: 6))
    XCTAssertFalse(button("metric-SBP").exists || button("metric-DBP").exists)
    tap("metric-BP")
    tap("add")
    let input = app.textFields["input"]
    XCTAssertTrue(input.waitForExistence(timeout: 5))
    input.tap()
    input.typeText("128")
    XCTAssertFalse(button("save").isEnabled)
    let lower = app.textFields["input-secondary"]
    lower.tap()
    lower.typeText("85")
    shot("paired-entry")
    tap("save")
    XCTAssertTrue(input.waitForNonExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS '128/85'")).firstMatch.waitForExistence(timeout: 6))
    shot("paired-detail")
    app.navigationBars.buttons.element(boundBy:0).tap()
    XCTAssertTrue(button("metric-BP").waitForExistence(timeout: 5))
    shot("paired-search")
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
    goBack()
    tap("open-ALT")
    XCTAssertTrue(button("年").isSelected)
    tap("日")
    goBack()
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
    goBack()
    app.swipeUp()
    tap("data-sources")
    XCTAssertTrue(app.staticTexts["本地记录"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.staticTexts["Apple 健康"].exists)
    goBack()
    goBack()
    XCTAssertTrue(button("quick-UA").waitForExistence(timeout: 5))
    tap("quick-UA")
    XCTAssertTrue(button("unit").label.contains("毫克/分升") || (button("unit").value as? String) == "mg/dL")
    tap("cancel")
  }
}


extension Flows {
  func testDesktopActions() {
    app.launchArguments=["-uiTest","-uiHealthMock","-uiHealthOff","-desktopCheck"]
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
    let quick=button("quick-UA");XCTAssertTrue(quick.waitForExistence(timeout:5));XCTAssertGreaterThanOrEqual(quick.frame.height,44);XCTAssertLessThan(quick.frame.height,72);shot("quick-record-compact-card")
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
    XCTAssertTrue(app.buttons.matching(identifier:"reading").allElementsBoundByIndex.contains{$0.label.contains("空腹")})
    goBack()
    tap("add")
    let input = app.textFields["input"]
    input.tap(); input.typeText("4.7")
    tap("meal-context")
    tap("餐前")
    tap("save")
    tap("show-history")
    XCTAssertTrue(app.descendants(matching:.any)["health-reading"].firstMatch.waitForExistence(timeout:5))
    XCTAssertTrue(app.descendants(matching:.any).matching(NSPredicate(format:"identifier == %@ AND label CONTAINS %@","health-reading","餐前")).firstMatch.exists)
    XCTAssertTrue(app.buttons.matching(identifier:"reading").allElementsBoundByIndex.contains{$0.label.contains("空腹")})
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
    XCTAssertTrue(app.staticTexts["关于血尿酸"].waitForExistence(timeout: 5))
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
    XCTAssertTrue(app.staticTexts["关于血尿酸"].waitForExistence(timeout: 5))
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
  func testHealthStyleGlucoseEditorDark() {
    XCUIDevice.shared.appearance = .dark
    defer { XCUIDevice.shared.appearance = .light }
    app.launchArguments = ["-uiTest", "-uiDark", "-uiRecordPreview", "-fixtures", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    tap("open-GLU")
    tap("add")
    let value = app.textFields["input"]
    XCTAssertTrue(value.waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["record-metric-title"].exists)
    XCTAssertFalse(button("save").isEnabled)
    XCTAssertTrue(app.descendants(matching: .any)["record-date"].firstMatch.exists)
    XCTAssertFalse(app.descendants(matching: .any)["record-time"].firstMatch.exists) // one combined date/time row
    XCTAssertTrue(button("meal-context").exists)
    XCTAssertTrue(button("unit").exists)
    let label = app.staticTexts["record-value-label"]
    XCTAssertTrue(label.exists)
    XCTAssertGreaterThan(label.frame.width, 20)
    XCTAssertLessThanOrEqual(label.frame.maxX, value.frame.minX + 1)
    shot("health-style-glucose-editor-dark")
    value.tap(); value.typeText("5.6")
    XCTAssertEqual(value.value as? String, "5.6")
    XCTAssertTrue(label.exists)
    XCTAssertGreaterThan(label.frame.width, 20)
    XCTAssertLessThanOrEqual(label.frame.maxX, value.frame.minX + 1)
    XCTAssertTrue(button("save").isEnabled)
    value.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
    XCTAssertFalse(button("save").isEnabled)
    value.typeText("5.6")
    XCTAssertTrue(button("save").isEnabled)
    tap("meal-context"); tap("餐后")
    XCTAssertTrue(button("add-native-note").exists)
    tap("add-native-note")
    XCTAssertTrue(app.descendants(matching:.any)["note"].firstMatch.exists)
    tap("cancel")
  }
  func testEditorFirstKeyAndDraftFocus() {
    app.launchArguments = ["-uiTest", "-labFixtures", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    tap("open-UA")
    tap("add")
    let input = app.textFields["input"]
    XCTAssertTrue(input.waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["record-metric-title"].exists)
    XCTAssertFalse(button("save").isEnabled)
    // No tap: the recording sheet must focus the primary value automatically.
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

extension Flows {
  func testAdaptiveNavigationAndOfflineDraftOnResume() {
    app.launchArguments = ["-uiTest", "-uiHealthOff", "-labFixtures", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    XCTAssertTrue(button("open-UA").waitForExistence(timeout: 10))
    // Verify cards reflow into columns on a large display and remain stacked
    // when the actual app window is compact, rather than merely existing.
    let urine = button("open-UA").frame
    let liver = button("open-ALT").frame
    let kidney = button("open-Cr").frame
    if app.frame.width >= 900 {
      XCTAssertEqual(urine.minY, liver.minY, accuracy: 4)
      XCTAssertEqual(liver.minY, kidney.minY, accuracy: 4)
      XCTAssertEqual(urine.height,liver.height,accuracy:1)
      XCTAssertEqual(liver.height,kidney.height,accuracy:1)
      XCTAssertEqual(urine.maxY,kidney.maxY,accuracy:1)
      XCTAssertLessThan(urine.minX, liver.minX)
      XCTAssertLessThan(liver.minX, kidney.minX)
    } else if app.frame.width < 500 {
      XCTAssertGreaterThan(liver.minY, urine.minY)
      XCTAssertGreaterThan(kidney.minY, liver.minY)
    }
    shot("duo-summary")
    tap("open-UA")
    XCTAssertTrue(button("add").waitForExistence(timeout: 5))
    shot("duo-detail")
    tap("add")
    let input = app.textFields["input"]
    XCTAssertTrue(input.waitForExistence(timeout: 5))
    input.tap()
    input.typeText("42")
    XCTAssertEqual(input.value as? String, "42")
    XCUIDevice.shared.press(.home)
    app.activate()
    XCTAssertTrue(input.waitForExistence(timeout: 5))
    XCTAssertEqual(input.value as? String, "42")
    let wireless = NSPredicate(format: "label CONTAINS %@", "无线数据")
    XCTAssertFalse(app.alerts.containing(wireless).firstMatch.exists)
    XCTAssertFalse(XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.containing(wireless).firstMatch.exists)
    shot("duo-editor")
    tap("cancel")
    goBack()
    tab("浏览").tap()
    XCTAssertTrue(button("browse-filter").waitForExistence(timeout: 5))
    shot("duo-browse")
    tab("摘要").tap()
    XCTAssertTrue(button("open-UA").waitForExistence(timeout: 5))
  }
}


// Store screenshots: genuine UI rendering, debug-only synthetic measurements.
extension Flows {
  func testStoreScreenshotsChineseEnglish() {storeScreenshots(tags:["zh-Hans","en"])}
  func testStoreScreenshotsOtherLocales() {storeScreenshots(tags:["zh-Hant","ja","ko","de","fr","es","it"])}
  private func storeScreenshots(tags:[String]) {
    continueAfterFailure=false
    let labels:[String:(String,String,String,String,String,String)] = [
      "zh-Hans":("zh_CN","摘要","浏览","导出","年","血尿酸"),
      "zh-Hant":("zh_TW","摘要","瀏覽","匯出","年","血尿酸"),
      "en":("en_US","Summary","Browse","Export","Y","Blood uric acid"),
      "ja":("ja_JP","概要","ブラウズ","書き出す","年","血中尿酸"),
      "ko":("ko_KR","요약","둘러보기","내보내기","년","혈중 요산"),
      "de":("de_DE","Zusammenfassung","Übersicht","Exportieren","J","Harnsäure im Blut"),
      "fr":("fr_FR","Résumé","Parcourir","Exporter","A","Acide urique sanguin"),
      "es":("es_ES","Resumen","Explorar","Exportar","A","Ácido úrico en sangre"),
      "it":("it_IT","Riepilogo","Sfoglia","Esporta","A","Acido urico nel sangue")]
    func take(_ tag:String,_ name:String){
      Thread.sleep(forTimeInterval:1.0)
      let screen=XCUIScreen.main.screenshot()
      let attachment=XCTAttachment(screenshot:screen);attachment.name="store-\(tag)-\(name)";attachment.lifetime = .keepAlways;add(attachment)
      let folder=FileManager.default.temporaryDirectory.appendingPathComponent("HealthMoreStoreScreens",isDirectory:true).appendingPathComponent(tag,isDirectory:true)
      do{try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true);let path=folder.appendingPathComponent(name+".png");try screen.pngRepresentation.write(to:path,options:.atomic);print("STORE_SHOT_PATH=\(path.path)")}catch{XCTFail("Could not preserve screenshot: \(error)")}
    }
    for tag in tags {
      let label=labels[tag]!
      app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-annualLabFixtures","-storeScreenshotFixtures","-AppleLanguages","(\(tag))","-AppleLocale",label.0]
      app.launch();XCTAssertTrue(tab(label.1).waitForExistence(timeout:10));XCTAssertTrue(button("quick-UA").waitForExistence(timeout:8));take(tag,"01-summary")
      let ua=button("open-UA");for _ in 0..<4 where !ua.isHittable{app.swipeUp()};tap("open-UA")
      XCTAssertTrue(app.navigationBars[label.5].waitForExistence(timeout:8));tap(label.4);take(tag,"02-trend")
      // A real category grid conveys the breadth of supplementary lab metrics.
      goBack();tab(label.2).tap();XCTAssertTrue(button("browse-filter").waitForExistence(timeout:6));take(tag,"03-categories")
      let search=app.searchFields.firstMatch;XCTAssertTrue(search.waitForExistence(timeout:5));search.tap();search.typeText("UA")
      XCTAssertTrue(button("metric-UA").waitForExistence(timeout:6))
      let keyboard=app.keyboards.firstMatch
      if keyboard.exists {
        let submit=keyboard.buttons.matching(NSPredicate(format:"label IN %@",["Search","搜索","搜尋","検索","검색","Suchen","Return"])).firstMatch
        if submit.exists {submit.tap()} else {search.typeText("\n")}
      }
      if keyboard.exists {app.swipeUp()}
      take(tag,"04-search-results")
      // Relaunch independently to exit native search focus without resetting production data.
      app.terminate();app.launch();XCTAssertTrue(button("quick-UA").waitForExistence(timeout:8));tap("quick-UA")
      let input=app.textFields["input"];XCTAssertTrue(input.waitForExistence(timeout:5));input.tap();input.typeText("382");take(tag,"05-quick-record");tap("cancel")
      let export=tab(label.3);XCTAssertTrue(export.waitForExistence(timeout:5));export.tap();take(tag,"06-export")
      tab(label.1).tap();tap("settings")
      let transfer=button("transfer");for _ in 0..<4 where !transfer.isHittable {app.swipeUp()}
      take(tag,"07-privacy")
      tap("done");app.terminate()
    }
  }
}

extension Flows {
  func testStoreExportIconColorsLightDark() {
    for (tag,region,export,dark) in [("zh-Hans","zh_CN","导出",false),("en","en_US","Export",false),("zh-Hans","zh_CN","导出",true)] {
      app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-AppleLanguages","(\(tag))","-AppleLocale",region]+(dark ? ["-uiDark"]:[])
      app.launch();let destination=tab(export);XCTAssertTrue(destination.waitForExistence(timeout:10));destination.tap();XCTAssertTrue(button("export-format-pdf").waitForExistence(timeout:5));Thread.sleep(forTimeInterval:1)
      let screen=XCUIScreen.main.screenshot();let attachment=XCTAttachment(screenshot:screen);attachment.name="store-export-colors-\(tag)-\(dark ? "dark":"light")";attachment.lifetime = .keepAlways;add(attachment)
      if !dark {
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("HealthMoreStoreScreens",isDirectory:true).appendingPathComponent(tag,isDirectory:true)
        do{try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true);try screen.pngRepresentation.write(to:folder.appendingPathComponent("06-export.png"),options:.atomic)}catch{XCTFail("Store export screenshot write failed")}
      }
      app.terminate()
    }
  }
}

extension Flows {
  func testMetricRemindersCreateEditToggleDeleteAndPersist() {
    continueAfterFailure=false
    let run=UUID().uuidString
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-uiReminderQA","-uiPersistentPrefs",run,"-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    func openReminders() {
      tap("open-UA")
      for _ in 0..<6 where !button("metric-reminders").isHittable {app.swipeUp()}
      tap("metric-reminders")
      XCTAssertTrue(app.navigationBars["Reminders"].waitForExistence(timeout:5))
    }
    func qa(_ expected:String) {
      let el=app.staticTexts["reminder-qa"]
      XCTAssertTrue(el.waitForExistence(timeout:5))
      let pred=NSPredicate(format:"label CONTAINS %@",expected)
      expectation(for:pred,evaluatedWith:el)
      waitForExpectations(timeout:30)
    }
    func edits()->[XCUIElement] {
      app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@", "reminder-edit-")).allElementsBoundByIndex
    }
    openReminders();tap("reminder-add")
    XCTAssertTrue(app.navigationBars["Add Reminder"].waitForExistence(timeout:5))
    tap("reminder-save")
    let springboard=XCUIApplication(bundleIdentifier:"com.apple.springboard")
    let allow=springboard.buttons["Allow"]
    if allow.waitForExistence(timeout:3) {allow.tap()}
    else if springboard.buttons["允许"].waitForExistence(timeout:5) {springboard.buttons["允许"].tap()}
    qa("pending=1,native=0,private=true");XCTAssertEqual(edits().count,1)
    tap("reminder-add")
    tap("reminder-repeat")
    app.buttons["Daily"].tap()
    tap("reminder-save")
    qa("pending=2,native=1,private=true");XCTAssertEqual(edits().count,2)
    shot("reminders-created")
    // Relaunch isolated preferences; real pending notification requests rebuilt.
    app.terminate();app.launch();openReminders()
    qa("pending=2,native=1,private=true");XCTAssertEqual(edits().count,2)
    let daily=edits().first{ $0.label.contains("Daily") } ?? edits().last!
    daily.tap()
    tap("reminder-repeat");app.buttons["Weekly"].tap()
    let interval=app.steppers["reminder-interval"]
    XCTAssertTrue(interval.waitForExistence(timeout:5));interval.buttons["reminder-interval-Increment"].tap()
    let days=app.switches.matching(NSPredicate(format:"identifier BEGINSWITH %@", "reminder-weekday-"))
    XCTAssertTrue(days.firstMatch.waitForExistence(timeout:5))
    if let off=days.allElementsBoundByIndex.first(where:{$0.value as? String=="0" && $0.isHittable}) {
      off.coordinate(withNormalizedOffset:CGVector(dx:0.94,dy:0.5)).tap()
      XCTAssertEqual(off.value as? String,"1","Selected an additional actual weekday")
    } else { XCTFail("Cannot select a second visible weekday") }
    shot("reminders-weekly-custom")
    tap("reminder-save")
    qa("pending=60,native=0,private=true")
    let recurring=edits().first{$0.label.contains("Weekly")} ?? edits().last!
    let key=recurring.identifier.replacingOccurrences(of:"reminder-edit-",with:"")
    let toggle=app.switches["reminder-enabled-"+key]
    XCTAssertTrue(toggle.waitForExistence(timeout:5));toggle.tap();qa("pending=1,native=0,private=true")
    toggle.tap();qa("pending=60,native=0,private=true")
    recurring.tap();for _ in 0..<5 where !button("reminder-delete").isHittable {app.swipeUp()}
    tap("reminder-delete")
    let confirm=app.buttons.matching(identifier:"Delete Reminder").allElementsBoundByIndex.last ?? app.buttons["Delete Reminder"]
    XCTAssertTrue(confirm.waitForExistence(timeout:5));confirm.tap()
    qa("pending=1,native=0,private=true");XCTAssertEqual(edits().count,1)
    edits()[0].tap();tap("reminder-delete");(app.buttons.matching(identifier:"Delete Reminder").allElementsBoundByIndex.last ?? app.buttons["Delete Reminder"]).tap()
    qa("pending=0,native=0,private=true")
    XCTAssertTrue(app.staticTexts["No reminders"].exists)
  }
}

extension Flows {
  func testReminderNotificationTapAndOneOffExpiry() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-uiReminderQA","-uiReminderTapQA","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    tap("open-UA")
    for _ in 0..<6 where !button("metric-reminders").isHittable {app.swipeUp()}
    tap("metric-reminders");tap("reminder-add");tap("reminder-save")
    let springboard=XCUIApplication(bundleIdentifier:"com.apple.springboard")
    if springboard.buttons["Allow"].waitForExistence(timeout:2) {springboard.buttons["Allow"].tap()}
    else if springboard.buttons["允许"].waitForExistence(timeout:2){springboard.buttons["允许"].tap()}
    let qa=app.staticTexts["reminder-qa"]
    expectation(for:NSPredicate(format:"label CONTAINS %@","pending=1,native=0,private=true"),evaluatedWith:qa)
    waitForExpectations(timeout:20)
    goBack();goBack()
    XCTAssertTrue(button("open-UA").waitForExistence(timeout:5))
    XCUIDevice.shared.press(.home)
    let banner=springboard.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS[c] %@", "Record reminder")).firstMatch
    XCTAssertTrue(banner.waitForExistence(timeout:135),"Real scheduled local notification must be delivered")
    shot("actual-local-notification")
    banner.tap()
    XCTAssertTrue(button("add").waitForExistence(timeout:12),"Tapping actual notification navigates to metric detail")
    for _ in 0..<6 where !button("metric-reminders").isHittable {app.swipeUp()}
    tap("metric-reminders")
    XCTAssertTrue(app.staticTexts["Ended"].waitForExistence(timeout:10))
    expectation(for:NSPredicate(format:"label CONTAINS %@","pending=0,native=0,private=true"),evaluatedWith:qa)
    waitForExpectations(timeout:15)
    shot("reminder-one-off-ended")
  }
}

extension Flows {
  func testReminderWeekdaysEndAndDeniedPermission() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-uiReminderQA","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();tap("open-UA")
    for _ in 0..<6 where !button("metric-reminders").isHittable {app.swipeUp()}
    tap("metric-reminders");tap("reminder-add")
    tap("reminder-repeat");app.buttons["Weekly"].tap()
    let days=app.switches.matching(NSPredicate(format:"identifier BEGINSWITH %@", "reminder-weekday-"))
    XCTAssertTrue(days.firstMatch.waitForExistence(timeout:5))
    let existing=days.allElementsBoundByIndex.filter{$0.value as? String=="1"}
    XCTAssertEqual(existing.count,1)
    guard let second=days.allElementsBoundByIndex.first(where:{$0.isHittable && $0.value as? String=="0"}) else {XCTFail("A second weekday is not visible");return}
    let secondID=second.identifier
    second.coordinate(withNormalizedOffset:CGVector(dx:0.94,dy:0.5)).tap()
    XCTAssertEqual(second.value as? String,"1","Selecting second weekday must visibly change draft")
    XCTAssertEqual(days.allElementsBoundByIndex.filter{$0.value as? String=="1"}.count,2)
    shot("reminders-two-weekdays-selected")
    let end=app.switches["reminder-end-toggle"]
    for _ in 0..<4 where !end.isHittable{app.swipeUp()}
    XCTAssertTrue(end.waitForExistence(timeout:5))
    end.coordinate(withNormalizedOffset:CGVector(dx:0.94,dy:0.5)).tap()
    XCTAssertEqual(end.value as? String,"1")
    XCTAssertTrue(app.datePickers.allElementsBoundByIndex.count>=1)
    shot("reminders-end-date-enabled")
    tap("reminder-save")
    let spring=XCUIApplication(bundleIdentifier:"com.apple.springboard")
    if spring.buttons["Don't Allow"].waitForExistence(timeout:3) {spring.buttons["Don't Allow"].tap()}
    else { XCTAssertTrue(spring.buttons["不允许"].waitForExistence(timeout:8));spring.buttons["不允许"].tap() }
    XCTAssertTrue(app.staticTexts["Notifications are disabled. Reminders won't be delivered."].waitForExistence(timeout:10))
    XCTAssertTrue(app.buttons["Open notification settings"].exists)
    XCTAssertTrue(app.staticTexts["Not scheduled. Check permission or reduce reminders."].exists)
    shot("reminders-notification-denied")
    let row=app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH %@","reminder-edit-")).firstMatch
    row.tap()
    XCTAssertTrue(app.navigationBars["Edit Reminder"].waitForExistence(timeout:5))
    for _ in 0..<4 where !app.switches[secondID].isHittable {app.swipeDown()}
    XCTAssertEqual(app.switches[secondID].value as? String,"1")
    XCTAssertEqual(days.allElementsBoundByIndex.filter{$0.value as? String=="1"}.count,2)
    for _ in 0..<4 where !end.isHittable{app.swipeUp()}
    XCTAssertEqual(end.value as? String,"1","End date remains enabled after persistence")
    shot("reminders-editor-persisted")
  }
}

extension Flows {
  func testMetricDefinitionSourcesAndLegacyLabNames() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthMock","-labFixtures","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    if app.alerts.buttons["开启"].waitForExistence(timeout:5){app.alerts.buttons["开启"].tap()}
    if button("connect-health").waitForExistence(timeout:5){tap("connect-health")}
    func source(_ el:XCUIElement,_ kind:String,_ label:String) {
      XCTAssertTrue(el.waitForExistence(timeout:8))
      XCTAssertTrue(el.label.contains(label) || el.descendants(matching:.any).matching(identifier:"metric-source-"+kind).firstMatch.exists,
                    "Expected "+label+" in "+el.debugDescription)
    }
    let ua=button("open-UA")
    source(ua,"supplement","补充指标")
    XCTAssertTrue(ua.label.contains("血尿酸") || ua.staticTexts["血尿酸"].exists)
    shot("source-pin-supplement")
    tap("open-UA")
    XCTAssertTrue(app.navigationBars["血尿酸"].waitForExistence(timeout:8))
    shot("source-detail-supplement")
    tap("add");XCTAssertTrue(app.textFields["input"].waitForExistence(timeout:5));shot("source-record-editor")
    tap("cancel");goBack()
    tap("edit-quick")
    let editSearch=app.textFields["edit-list-search"]
    editSearch.tap();editSearch.typeText("UA");tap("add-list-UA");tap("done-edit-list")
    source(button("quick-UA"),"supplement","补充指标")
    shot("source-quick-record")
    tab("浏览").tap()
    XCTAssertTrue(app.staticTexts["browse-section-system"].waitForExistence(timeout:5))
    shot("source-browse-system-section")
    for _ in 0..<5 where !app.staticTexts["browse-section-supplement"].isHittable {app.swipeUp()}
    XCTAssertTrue(app.staticTexts["browse-section-supplement"].exists)
    shot("source-browse-supplement-section")
    for _ in 0..<5 where !app.staticTexts["browse-section-custom"].isHittable {app.swipeUp()}
    XCTAssertTrue(app.staticTexts["browse-section-custom"].exists)
    shot("source-browse-custom-section")
    tap("browse-filter");tap("系统健康")
    XCTAssertTrue(app.staticTexts["browse-section-system"].exists)
    XCTAssertFalse(app.staticTexts["browse-section-supplement"].exists)
    XCTAssertFalse(app.staticTexts["browse-section-custom"].exists)
    for _ in 0..<5 where !button("category-system-metabolic").isHittable {app.swipeDown()}
    tap("category-system-metabolic")
    let systemRow=button("metric-weight")
    XCTAssertTrue(systemRow.waitForExistence(timeout:8))
    XCTAssertFalse(systemRow.descendants(matching:.any).matching(identifier:"metric-source-system").firstMatch.exists)
    XCTAssertFalse(systemRow.label.contains("系统健康"))
    shot("source-system-category")
    goBack()
    tap("browse-filter");tap("全部")
    let search=app.searchFields.firstMatch;search.tap();search.typeText("尿酸")
    source(button("metric-UA"),"supplement","补充指标")
    XCTAssertTrue(button("metric-UA").label.contains("血尿酸") || button("metric-UA").staticTexts["血尿酸"].exists)
    shot("source-original-lab-search")
    app.terminate()
    // Fresh local fixture and actual custom metric creation.
    app.launchArguments=["-uiTest","-uiHealthOff","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch();tab("浏览").tap()
    XCTAssertFalse(app.staticTexts["browse-section-system"].exists)
    XCTAssertTrue(app.staticTexts["browse-section-supplement"].exists)
    let disconnectedSearch=app.searchFields.firstMatch
    disconnectedSearch.tap();disconnectedSearch.typeText("BP")
    XCTAssertFalse(button("metric-BP").exists)
    XCTAssertTrue(app.staticTexts["没有匹配的指标"].waitForExistence(timeout:5))
    app.terminate();app.launch();tab("浏览").tap()
    tap("browse-filter");tap("自定义指标")
    XCTAssertTrue(app.staticTexts["browse-section-custom"].exists)
    XCTAssertFalse(app.staticTexts["browse-section-system"].exists)
    XCTAssertFalse(app.staticTexts["browse-section-supplement"].exists)
    tap("create");app.textFields["input"].tap();app.textFields["input"].typeText("QA custom")
    tap("save")
    tap("category-manual-Custom")
    let custom=app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "QA custom")).firstMatch
    source(custom,"custom","自定义指标")
    shot("source-custom-category")
  }
}

extension Flows {
  func testMetricSourceBadgeSuperscript() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    let row=button("open-UA")
    XCTAssertTrue(row.waitForExistence(timeout:8))
    let title=row.staticTexts["血尿酸"].firstMatch
    let mark=row.descendants(matching:.any).matching(identifier:"metric-source-supplement").firstMatch
    XCTAssertTrue(title.waitForExistence(timeout:5))
    XCTAssertTrue(mark.waitForExistence(timeout:5))
    XCTAssertLessThanOrEqual(mark.frame.width,12,"Source symbol is intentionally tiny")
    XCTAssertLessThanOrEqual(mark.frame.height,12)
    XCTAssertGreaterThanOrEqual(mark.frame.minX,title.frame.maxX-1,"Superscript sits to the right of the name")
    XCTAssertLessThanOrEqual(mark.frame.minY,title.frame.minY+3,"Superscript aligns to the top instead of the text baseline")
    print("METRIC_SOURCE_SUPERSCRIPT title=\(title.frame) badge=\(mark.frame)")
    shot("metric-source-superscript-pin")
    tap("open-UA")
    XCTAssertTrue(app.navigationBars["血尿酸"].waitForExistence(timeout:5))
    shot("metric-source-superscript-detail")
    goBack();tab("浏览").tap();tap("browse-filter");tap("自定义指标")
    let create=button("create")
    XCTAssertTrue(create.waitForExistence(timeout:5))
    XCTAssertGreaterThanOrEqual(create.frame.height,44)
    XCTAssertGreaterThan(create.frame.width,200)
    shot("metric-create-real-button")
    tap("create");XCTAssertTrue(app.textFields["input"].waitForExistence(timeout:5))
  }
}

extension Flows {
  func testBrowseSourceHeadingSymbols() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthMock","-labFixtures","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    if app.alerts.buttons["开启"].waitForExistence(timeout:5){app.alerts.buttons["开启"].tap()}
    if button("connect-health").waitForExistence(timeout:5){tap("connect-health")}
    tab("浏览").tap()
    let tile=button("category-system-metabolic")
    XCTAssertTrue(tile.waitForExistence(timeout:5))
    XCTAssertGreaterThanOrEqual(tile.frame.height,44)
    XCTAssertLessThan(tile.frame.height,100,"Category tile must not have unnecessary vertical blank space")
    print("COMPACT_BROWSE_CARD=\(tile.frame)")
    for source in ["system","supplement","custom"] {
      let title=app.staticTexts["browse-section-"+source]
      for _ in 0..<7 where !title.isHittable {app.swipeUp()}
      XCTAssertTrue(title.exists && title.isHittable,source)
      shot("browse-source-heading-"+source)
    }
    let create=button("create")
    for _ in 0..<4 where !create.isHittable {app.swipeUp()}
    XCTAssertTrue(create.exists && create.isHittable)
    shot("browse-source-heading-create")
  }
}

extension Flows {
  func testSystemDefinitionVisibilityConsistentWithAndWithoutLocalData() {
    continueAfterFailure=false
    for local in [false,true] {
      let run=UUID().uuidString
      app.launchArguments=["-uiTest","-uiHealthMock","-uiSystemVisibilityFixture","-uiPersistentPrefs",run,"-uiPersistentStore","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]+(local ? ["-uiSystemVisibilityLocal"]:[])
      app.launch()
      if button("connect-health").waitForExistence(timeout:5){tap("connect-health")}
      let bp=button("open-BP"),glu=button("open-GLU"),ua=button("open-UA")
      XCTAssertTrue(bp.waitForExistence(timeout:10));XCTAssertTrue(glu.exists && ua.exists)
      XCTAssertTrue(button("quick-BP").exists && button("quick-GLU").exists && button("quick-UA").exists)
      let bpExpected=local ? "132/82":"128/85"
      XCTAssertTrue(bp.label.contains(bpExpected) || bp.staticTexts.containing(NSPredicate(format:"label CONTAINS %@",bpExpected)).firstMatch.exists)
      let glucoseExpected=local ? "5.2":"4.7"
      XCTAssertTrue(glu.label.contains(glucoseExpected) || glu.staticTexts.containing(NSPredicate(format:"label CONTAINS %@",glucoseExpected)).firstMatch.exists)
      shot("system-visible-"+(local ? "local":"provider-only"))
      tap("settings")
      let toggle=app.switches["show-system-health"]
      XCTAssertEqual(toggle.value as? String,"1")
      toggle.coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap()
      XCTAssertEqual(toggle.value as? String,"0")
      tap("done")
      XCTAssertFalse(bp.exists || glu.exists || button("quick-BP").exists || button("quick-GLU").exists)
      XCTAssertTrue(ua.exists && button("quick-UA").exists)
      shot("system-hidden-"+(local ? "local":"provider-only"))
      tap("edit-pinned")
      XCTAssertFalse(button("remove-list-BP").exists || button("remove-list-GLU").exists)
      XCTAssertTrue(button("remove-list-UA").exists)
      tap("done-edit-list")
      if !local {
        tab("浏览").tap()
        let search=app.searchFields.firstMatch
        search.tap();search.typeText("血压")
        XCTAssertFalse(button("metric-BP").exists)
        XCTAssertTrue(app.staticTexts["没有匹配的指标"].waitForExistence(timeout:5))
        search.typeText(String(repeating:XCUIKeyboardKey.delete.rawValue,count:2)+"血糖")
        XCTAssertFalse(button("metric-GLU").exists)
        // Supplements in the Glucose category may still match the search term.
      }
      // Native search hides compact tabs. Relaunch the same isolated persistent
      // store and preferences, proving the disabled state and all records survive.
      app.terminate();app.launch()
      XCTAssertTrue(ua.waitForExistence(timeout:8))
      XCTAssertFalse(bp.exists || glu.exists || button("quick-BP").exists || button("quick-GLU").exists)
      tap("settings")
      app.switches["show-system-health"].coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap()
      tap("done")
      XCTAssertTrue(bp.waitForExistence(timeout:10));XCTAssertTrue(glu.exists && ua.exists)
      XCTAssertTrue(button("quick-BP").exists && button("quick-GLU").exists)
      XCTAssertTrue(bp.label.contains(bpExpected) || bp.staticTexts.containing(NSPredicate(format:"label CONTAINS %@",bpExpected)).firstMatch.exists)
      XCTAssertTrue(glu.label.contains(glucoseExpected) || glu.staticTexts.containing(NSPredicate(format:"label CONTAINS %@",glucoseExpected)).firstMatch.exists)
      shot("system-restored-"+(local ? "local":"provider-only"))
      app.terminate()
    }
  }
}


extension Flows {
  func testNativeWriteThroughBPAndGlucoseRealHealthKit() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthMock","-uiNativeWriteReal","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    if app.alerts.buttons["Enable"].waitForExistence(timeout:5){app.alerts.buttons["Enable"].tap()}
    tap("connect-health")
    func authorize(allowAccess:Bool=true) {
      // Native Health permission UI is Chinese on this simulator even with an
      // English app override. Its bottom continuation cell is virtualized
      // until we scroll the actual authorization sheet.
      let springboard=XCUIApplication(bundleIdentifier:"com.apple.springboard")
      let health=XCUIApplication(bundleIdentifier:"com.apple.Health")
      for _ in 0..<10 {
        for target in [app,health,springboard] where target.state == .runningForeground || target.state == .runningBackground {
          let allHistory=target.staticTexts["所有已记录的数据及后续数据"].firstMatch
          if allHistory.exists && allHistory.isHittable {
            if allowAccess {
              allHistory.tap();let final=target.buttons["允许"]
              XCTAssertTrue(final.waitForExistence(timeout:5));XCTAssertTrue(final.isEnabled);shot("native-write-full-history-consent");final.tap();return
            } else {target.buttons["不允许"].tap();return}
          }
          let switches=target.switches.matching(NSPredicate(format:"identifier BEGINSWITH %@","UIA.Health."))
          if allowAccess {
            for toggle in switches.allElementsBoundByIndex where toggle.isHittable && (toggle.value as? String)=="0" {toggle.tap()}
          }
          let id=allowAccess ? "UIA.Health.Allow.Button":"UIA.Health.DoNotAllow.Button"
          let button=target.buttons[id]
          if button.exists && button.isHittable {shot(allowAccess ? "native-write-authorize":"native-write-deny-system");button.tap();if !allowAccess{return};Thread.sleep(forTimeInterval:0.5);continue}
          let label=allowAccess ? "继续":"不允许"
          let text=target.staticTexts[label].firstMatch
          if text.exists && text.isHittable {shot("native-write-authorize");text.tap();if !allowAccess{return};Thread.sleep(forTimeInterval:0.5);continue}
          if switches.count>0 || text.exists {
            target.coordinate(withNormalizedOffset:CGVector(dx:0.52,dy:0.82))
              .press(forDuration:0.05,thenDragTo:target.coordinate(withNormalizedOffset:CGVector(dx:0.52,dy:0.35)),withVelocity:.slow,thenHoldForDuration:0.2)
          }
        }
        if !app.textFields["input"].exists{return}
        Thread.sleep(forTimeInterval:0.5)
      }
      shot("native-auth-unexpected");print("NATIVE_AUTH_SCREEN",app.debugDescription)
    }
    tab("Browse").tap();let search=app.searchFields.firstMatch
    search.tap();search.typeText("BP");tap("metric-BP");XCTAssertTrue(button("show-history").exists);tap("add")
    let one=app.textFields["input"],two=app.textFields["input-secondary"]
    one.tap();one.typeText("128");two.tap();two.typeText("85");tap("save")
    authorize()
    XCTAssertTrue(one.waitForNonExistence(timeout:15))
    XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@", "128/85")).firstMatch.waitForExistence(timeout:10))
    tap("show-history");XCTAssertTrue(app.descendants(matching:.any)["health-reading"].firstMatch.waitForExistence(timeout:8));XCTAssertFalse(button("reading").exists);XCTAssertFalse(button("edit-history").exists);shot("native-bp-no-local-history");goBack()
    goBack();search.tap();search.typeText(String(repeating:XCUIKeyboardKey.delete.rawValue,count:2)+"GLU");tap("metric-GLU");tap("add")
    one.tap();one.typeText("5.6");tap("meal-context");tap("After meal")
    tap("save");authorize()
    XCTAssertTrue(one.waitForNonExistence(timeout:15))
    tap("show-history");XCTAssertTrue(app.descendants(matching:.any)["health-reading"].firstMatch.waitForExistence(timeout:8));XCTAssertFalse(button("reading").exists);XCTAssertFalse(button("edit-history").exists);shot("native-glucose-no-local-history")
    goBack();goBack()
    search.tap();search.typeText(String(repeating:XCUIKeyboardKey.delete.rawValue,count:3)+"weight");tap("metric-weight");tap("add")
    one.tap();one.typeText("68");tap("save");authorize(allowAccess:false)
    let denialAcknowledgement=app.alerts["访问健康数据"].buttons["好"]
    if denialAcknowledgement.waitForExistence(timeout:5){denialAcknowledgement.tap()}
    XCTAssertTrue(app.staticTexts["native-write-error"].waitForExistence(timeout:10))
    XCTAssertTrue(one.exists);tap("cancel")
    tap("show-history");XCTAssertFalse(button("reading").exists);XCTAssertFalse(button("edit-history").exists)
  }

  func testNativeWriteDeniedNoLocalHistory() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthMock","-uiNativeWriteDenied","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();if app.alerts.buttons["Enable"].waitForExistence(timeout:5){app.alerts.buttons["Enable"].tap()}
    tap("connect-health");tab("Browse").tap();let search=app.searchFields.firstMatch
    search.tap();search.typeText("BP");tap("metric-BP");tap("add")
    let one=app.textFields["input"],two=app.textFields["input-secondary"]
    one.tap();one.typeText("128");two.tap();two.typeText("85");tap("save")
    XCTAssertTrue(app.staticTexts["native-write-error"].waitForExistence(timeout:5));XCTAssertTrue(one.exists);XCTAssertTrue(button("save").isEnabled)
    shot("native-write-denied-keeps-draft");tap("cancel");tap("show-history");XCTAssertFalse(button("reading").exists);XCTAssertFalse(button("edit-history").exists)
  }
}

extension Flows {
  func testStructuredSystemRecords() {
    structuredSystemFlow([
      ("food","Food records","Synthetic meal"),
      ("workouts","Workouts","Running"),
      ("category-SleepAnalysis","Sleep stages","REM sleep"),
      ("category-Headache","Headache","Mild"),
      ("stateOfMind","State of mind",""),
      ("gad7","GAD-7 anxiety screening",""),
      ("phq9","PHQ-9 depression screening",""),
      ("audiogram","Audiograms",""),
      ("ecg","Electrocardiograms",""),
      ("heartbeat","Heartbeat series","")])
  }
  func testStructuredSystemRemaining() {
    structuredSystemFlow([
      ("phq9","PHQ-9 depression screening",""),
      ("audiogram","Audiograms",""),
      ("ecg","Electrocardiograms",""),
      ("heartbeat","Heartbeat series","")])
  }
  private func structuredSystemFlow(_ entries:[(String,String,String)]) {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthMock","-uiStructuredFixture","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    if app.alerts.buttons["Enable"].waitForExistence(timeout:5){app.alerts.buttons["Enable"].tap()}
    tap("connect-health");tab("Browse").tap()
    let hub=button("structured-records")
    for _ in 0..<5 where !hub.isHittable{app.swipeUp()}
    XCTAssertTrue(hub.waitForExistence(timeout:8));hub.tap()
    XCTAssertTrue(app.navigationBars["System records"].waitForExistence(timeout:8))
    shot("structured-system-hub")
    for (id,title,expected) in entries {
      let search=app.searchFields.firstMatch
      if !search.isHittable {app.swipeDown()}
      search.tap();let clear=search.buttons["Clear text"];if clear.exists {clear.tap()};search.typeText(title)
      let kind=button("structured-kind-"+id)
      XCTAssertTrue(kind.waitForExistence(timeout:8),id);kind.tap()
      XCTAssertFalse(app.descendants(matching:.any)["structured-record"].exists)
      tap("structured-request")
      let row=button("structured-record")
      XCTAssertTrue(row.waitForExistence(timeout:8),id)
      if !expected.isEmpty {XCTAssertTrue(row.label.contains(expected),row.label)}
      shot("structured-list-"+id)
      row.tap()
      if id=="ecg" {XCTAssertTrue(app.descendants(matching:.any)["structured-waveform"].firstMatch.waitForExistence(timeout:6))}
      else if id=="heartbeat" {XCTAssertTrue(app.descendants(matching:.any)["structured-heartbeat"].firstMatch.waitForExistence(timeout:6))}
      else {XCTAssertTrue(app.descendants(matching:.any)["structured-field"].firstMatch.waitForExistence(timeout:6))}
      XCTAssertFalse(button("save").exists || button("edit-history").exists)
      shot("structured-detail-"+id);goBack();goBack()

    }
  }
}

extension Flows {
  func testNewSupplementalAssaysRemainIndependent() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();let originalUA=button("open-UA")
    XCTAssertTrue(originalUA.waitForExistence(timeout:6));let preservedLabel=originalUA.label
    tab("Browse").tap()
    let coagulation=button("category-manual-Coagulation")
    for _ in 0..<6 where !coagulation.isHittable {app.swipeUp()}
    XCTAssertTrue(coagulation.waitForExistence(timeout:6) && coagulation.isHittable)
    shot("expanded-supplemental-categories")
    coagulation.tap()
    XCTAssertTrue(button("metric-PT").waitForExistence(timeout:5))
    for (id,value,basis,other) in [("D-Dimer-FEU","0.42","FEU","DDU"),("D-Dimer-DDU","0.21","DDU","FEU")] {
      let metric=button("metric-"+id)
      for _ in 0..<3 where !metric.isHittable {app.swipeUp()}
      XCTAssertTrue(metric.waitForExistence(timeout:6) && metric.isHittable)
      metric.tap()
      XCTAssertFalse(button("show-history").exists, "Each assay begins without the other assay's records")
      tap("add")
      let input=app.textFields["input"]
      XCTAssertTrue(input.waitForExistence(timeout:5))
      tap("unit")
      let choice=app.buttons["mg/L ("+basis+")"]
      XCTAssertTrue(choice.waitForExistence(timeout:5),app.debugDescription)
      XCTAssertFalse(app.buttons["mg/L ("+other+")"].exists)
      shot("supplement-"+id+"-unit-menu")
      choice.tap();input.tap();input.typeText(value);tap("save")
      tap("show-history")
      let record=button("reading")
      XCTAssertTrue(record.waitForExistence(timeout:6))
      XCTAssertTrue(record.label.contains(value),record.debugDescription)
      XCTAssertTrue(app.staticTexts["mg/L ("+basis+")"].exists)
      shot("supplement-"+id+"-local-history")
      goBack();goBack()
    }
    goBack()
    let pancreas=button("category-manual-Pancreas")
    for _ in 0..<4 where !pancreas.isHittable {app.swipeDown()}
    for _ in 0..<6 where !pancreas.isHittable {app.swipeUp()}
    XCTAssertTrue(pancreas.waitForExistence(timeout:6) && pancreas.isHittable)
    pancreas.tap()
    XCTAssertTrue(button("metric-AMY").waitForExistence(timeout:5))
    XCTAssertTrue(button("metric-LIP").exists)
    shot("supplement-pancreatic-enzyme-category")
    goBack();tab("Summary").tap()
    XCTAssertTrue(originalUA.waitForExistence(timeout:6))
    XCTAssertEqual(originalUA.label,preservedLabel,"Original laboratory fixture remains unchanged")
  }
}

extension Flows {
  func testAllHealthDataRecencyCards() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthMock","-uiMiniTrendPaired","-uiAllHealthDataFixture","-labFixtures","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    if UIDevice.current.userInterfaceIdiom == .pad {XCUIDevice.shared.orientation = .landscapeLeft}
    defer {XCUIDevice.shared.orientation = .portrait}
    let entry=button("show-all-health-data")
    for _ in 0..<5 where !entry.isHittable {app.swipeUp()}
    XCTAssertTrue(entry.waitForExistence(timeout:8))
    shot("all-health-entry-below-pinned")
    entry.tap()
    XCTAssertTrue(app.navigationBars["所有健康数据"].waitForExistence(timeout:7))
    XCTAssertTrue(app.staticTexts["all-health-group-0"].exists)
    let steps=button("all-health-steps")
    for _ in 0..<4 where !steps.isHittable {app.swipeUp()}
    XCTAssertTrue(steps.waitForExistence(timeout:8))
    XCTAssertTrue(steps.label.contains("7,342") || steps.label.contains("7342"),steps.debugDescription)
    shot("all-health-data-today")
    let week=app.staticTexts["all-health-group-1"]
    for _ in 0..<6 where !week.isHittable {app.swipeUp()}
    XCTAssertTrue(week.waitForExistence(timeout:8))
    XCTAssertTrue(button("all-health-SpO2").exists)
    shot("all-health-data-week")
    let month=app.staticTexts["all-health-group-2"]
    for _ in 0..<4 where !month.isHittable {app.swipeUp()}
    XCTAssertTrue(month.waitForExistence(timeout:8))
    XCTAssertTrue(button("all-health-RR").exists)
    let old=app.staticTexts["all-health-group-3"]
    for _ in 0..<4 where !old.isHittable {app.swipeUp()}
    XCTAssertTrue(old.waitForExistence(timeout:8))
    let vo2=button("all-health-VO2max")
    XCTAssertTrue(vo2.waitForExistence(timeout:8));vo2.tap()
    XCTAssertTrue(app.navigationBars["有氧适能"].waitForExistence(timeout:8))
  }
  func testPairedAndSparseMiniTrends() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthMock","-uiMiniTrendPaired","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    if UIDevice.current.userInterfaceIdiom == .pad {XCUIDevice.shared.orientation = .landscapeLeft}
    defer {XCUIDevice.shared.orientation = .portrait}
    let bp=button("open-BP"),glu=button("open-GLU")
    XCTAssertTrue(bp.waitForExistence(timeout:10));XCTAssertTrue(glu.waitForExistence(timeout:10))
    let ready=expectation(for:NSPredicate(format:"label CONTAINS %@", "128/85"),evaluatedWith:bp);wait(for:[ready],timeout:10)
    XCTAssertTrue(glu.label.contains("4.7"),glu.debugDescription)
    XCTAssertFalse(bp.descendants(matching:.any)["metric-source-system"].exists)
    XCTAssertFalse(glu.descendants(matching:.any)["metric-source-system"].exists)
    XCTAssertTrue(button("quick-BP").waitForExistence(timeout:6))
    XCTAssertTrue(button("quick-GLU").exists)
    XCTAssertEqual(bp.frame.height,glu.frame.height,accuracy:1)
    shot("paired-BP-sparse-GLU-summary")
    bp.tap()
    let about=app.staticTexts["关于血压"]
    for _ in 0..<5 where !about.isHittable {app.swipeUp()}
    XCTAssertTrue(about.waitForExistence(timeout:8))
    XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@","收缩压和舒张压")).firstMatch.exists)
    shot("system-BP-about")
  }
  func testMetricCardMiniChartsRetainDetailTrend() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-uiDark","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    let summary=button("open-UA")
    XCTAssertTrue(summary.waitForExistence(timeout:6))
    XCTAssertTrue(summary.label.contains("血尿酸"),summary.debugDescription)
    XCTAssertTrue(summary.label.contains("微摩尔/升"),summary.debugDescription)
    shot("summary-cards-subdued-mini-charts")
    tab("浏览").tap()
    let search=app.searchFields.firstMatch;search.tap();search.typeText("UA")
    let result=button("metric-UA")
    XCTAssertTrue(result.waitForExistence(timeout:6))
    XCTAssertTrue(result.label.contains("血尿酸") && result.label.contains("微摩尔/升"),result.debugDescription)
    shot("search-cards-subdued-mini-charts")
    result.tap()
    XCTAssertTrue(app.descendants(matching:.any)["metric-chart"].firstMatch.waitForExistence(timeout:8))
    XCTAssertFalse(app.descendants(matching:.any)["metric-chart-empty"].exists)
    shot("metric-full-detail-chart-preserved")
  }
}

extension Flows {
  func testCustomIconCreateEditPersists() {
    continueAfterFailure=false
    let run=UUID().uuidString
    app.launchArguments=["-uiTest","-uiHealthOff","-uiPersistentPrefs",run,"-uiPersistentStore","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();tab("Browse").tap();tap("browse-filter");tap("Custom metrics");tap("create")
    let name=app.textFields["input"];name.tap();name.typeText("QA custom icon")
    let unit=app.textFields["customUnit"];unit.tap();unit.typeText("points")
    tap("custom-icon-picker");tap("custom-icon-heart")
    XCTAssertTrue(button("custom-icon-heart").isSelected)
    shot("custom-icon-created-picker")
    goBack();tap("save")
    tap("category-manual-Custom")
    let metric=app.buttons.matching(NSPredicate(format:"label CONTAINS %@","QA custom icon")).firstMatch
    XCTAssertTrue(metric.waitForExistence(timeout:6));metric.tap()
    tap("add");let input=app.textFields["input"];input.tap();input.typeText("7");tap("save")
    for _ in 0..<4 where !button("edit-custom-icon").isHittable{app.swipeUp()}
    tap("edit-custom-icon");XCTAssertTrue(button("custom-icon-heart").waitForExistence(timeout:6));XCTAssertTrue(button("custom-icon-heart").isSelected)
    tap("custom-icon-leaf");XCTAssertTrue(button("custom-icon-leaf").isSelected);shot("custom-icon-edited-picker");tap("save-custom-icon")
    tap("pin");tap("toggle-quick-record")
    app.terminate();app.launch()
    let pin=app.buttons.matching(NSPredicate(format:"label CONTAINS %@","QA custom icon")).firstMatch
    XCTAssertTrue(pin.waitForExistence(timeout:8))
    shot("custom-icon-quick-and-pin-after-restart")
    tab("Browse").tap();tap("browse-filter");tap("Custom metrics");tap("category-manual-Custom")
    XCTAssertTrue(metric.waitForExistence(timeout:6));metric.tap()
    for _ in 0..<4 where !button("edit-custom-icon").isHittable{app.swipeUp()}
    tap("edit-custom-icon");XCTAssertTrue(button("custom-icon-leaf").waitForExistence(timeout:6));XCTAssertTrue(button("custom-icon-leaf").isSelected)
    goBack();tap("show-history")
    XCTAssertTrue(button("reading").waitForExistence(timeout:6));XCTAssertTrue(button("reading").label.contains("7"))
    shot("custom-icon-original-reading-retained")
  }

  func testNativeVO2AndOtherQuantityRead() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiNativeReadProbe","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    if app.alerts.buttons["开启"].waitForExistence(timeout:6){app.alerts.buttons["开启"].tap()}
    tap("connect-health")
    let system=XCUIApplication(bundleIdentifier:"com.apple.springboard")
    let health=XCUIApplication(bundleIdentifier:"com.apple.Health")
    // Wait for the remote system sheet; tapping browser before the delayed
    // sheet arrives would leave the search field without keyboard focus.
    let all=app.descendants(matching:.any)["UIA.Health.AuthSheet.AllCategoryButton"].firstMatch
    let firstConsent=all.waitForExistence(timeout:15)
    if firstConsent {all.tap();shot("vo2-native-selected-all-synthetic")}
    var confirmed = !firstConsent
    for _ in 0..<15 where !confirmed {
      for target in [app,health,system] where target.state == .runningForeground || target.state == .runningBackground {
        let allHistory=target.staticTexts["所有已记录的数据及后续数据"].firstMatch
        if allHistory.exists && allHistory.isHittable {
          allHistory.tap();let final=target.buttons["允许"]
          XCTAssertTrue(final.waitForExistence(timeout:6));shot("vo2-real-native-full-history");final.tap()
          confirmed=true;break
        }
        let allow=target.buttons["UIA.Health.Allow.Button"]
        if allow.exists && allow.isHittable {shot("vo2-native-allow");allow.tap();Thread.sleep(forTimeInterval:1);break}
        let next=target.staticTexts["继续"].firstMatch
        if next.exists && next.isHittable{next.tap();Thread.sleep(forTimeInterval:1);break}
        let switches=target.switches.matching(NSPredicate(format:"identifier BEGINSWITH %@","UIA.Health."))
        for toggle in switches.allElementsBoundByIndex where toggle.isHittable && (toggle.value as? String)=="0" {toggle.tap()}
        if switches.count>0 || next.exists {
          target.coordinate(withNormalizedOffset:CGVector(dx:0.52,dy:0.82)).press(forDuration:0.05,thenDragTo:target.coordinate(withNormalizedOffset:CGVector(dx:0.52,dy:0.35)),withVelocity:.slow,thenHoldForDuration:0.2)
        }
      }
      if confirmed{break}
      Thread.sleep(forTimeInterval:0.7)
    }
    XCTAssertTrue(confirmed,"Synthetic simulator full-history consent did not finish")
    Thread.sleep(forTimeInterval:1)
    tab("浏览").tap()
    let search=app.searchFields.firstMatch;search.tap();search.typeText("有氧适能")
    let vo2=button("metric-VO2max");XCTAssertTrue(vo2.waitForExistence(timeout:20),app.debugDescription)
    XCTAssertTrue(vo2.label.contains("34.1"),vo2.debugDescription);shot("vo2-actual-native-summary")
    vo2.tap();XCTAssertTrue(app.navigationBars["有氧适能"].waitForExistence(timeout:8))
    for _ in 0..<4 where !button("show-history").isHittable{app.swipeUp()}
    tap("show-history")
    let nativeRows=app.descendants(matching:.any).matching(identifier:"health-reading")
    XCTAssertTrue(nativeRows.firstMatch.waitForExistence(timeout:10));XCTAssertEqual(nativeRows.count,2)
    XCTAssertTrue(nativeRows.allElementsBoundByIndex.contains(where:{$0.label.contains("32.5")}))
    XCTAssertFalse(button("reading").exists);shot("vo2-actual-native-old-history")
    goBack();goBack()
    search.tap();let clear=search.buttons["清除文本"];if clear.exists{clear.tap()}
    search.typeText("RHR");let resting=button("metric-RHR");XCTAssertTrue(resting.waitForExistence(timeout:8));XCTAssertTrue(resting.label.contains("71"))
    shot("resting-heart-rate-actual-native-search")
    search.tap();if clear.exists{clear.tap()};search.typeText("dietaryWater")
    let water=button("metric-dietaryWater");XCTAssertTrue(water.waitForExistence(timeout:8));XCTAssertTrue(water.label.contains("500"));shot("water-actual-native-search")
  }
}

extension Flows {
  func testStructuredOnlyConnectionDoesNotRequireNumericSamples() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthEmpty","-uiStructuredFixture","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    if app.alerts.buttons["Enable"].waitForExistence(timeout:6){app.alerts.buttons["Enable"].tap()}
    tap("connect-health");tab("Browse").tap()
    XCTAssertFalse(app.staticTexts["browse-section-system"].exists)
    XCTAssertTrue(button("structured-records").waitForExistence(timeout:8))
    shot("structured-only-entry-without-numeric")
    tap("structured-records")
    XCTAssertTrue(app.navigationBars["System records"].waitForExistence(timeout:8))
    let search=app.searchFields.firstMatch
    if !search.isHittable {app.swipeDown()}
    XCTAssertTrue(search.waitForExistence(timeout:6))
    search.tap();search.typeText("Headache")
    tap("structured-kind-category-Headache")
    XCTAssertFalse(button("structured-record").exists)
    tap("structured-request")
    XCTAssertTrue(button("structured-record").waitForExistence(timeout:8))
    XCTAssertTrue(button("structured-record").label.contains("Mild"))
    shot("structured-only-explicit-read")
    goBack()
    let closeSearch=app.navigationBars["System records"].buttons["Close"]
    if closeSearch.waitForExistence(timeout:3) {closeSearch.tap()}
    goBack()
    XCTAssertFalse(app.staticTexts["browse-section-system"].exists)
    XCTAssertTrue(button("structured-records").waitForExistence(timeout:5))
    tab("Summary").tap();tap("settings")
    let mode=app.switches["show-system-health"];XCTAssertEqual(mode.value as? String,"1")
    mode.coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap();XCTAssertEqual(mode.value as? String,"0");tap("done");tab("Browse").tap()
    XCTAssertFalse(button("structured-records").exists)
    XCTAssertFalse(button("browse-connect-health").exists)
    XCTAssertFalse(app.staticTexts["browse-section-system"].exists)
    shot("structured-only-disabled-no-entry")
  }
}

extension Flows {
  func testBrowseTilesCompactEqualHeights() {
    continueAfterFailure=false
    let ids=["CBC","Glucose","Lipids","Liver","Kidney","Urinalysis","Electrolytes","Thyroid","Hormones","Nutrition","Cardiovascular","Inflammation","Coagulation","Pancreas"]
    for locale in ["zh-Hans","zh-Hant","en","ja","ko","de","fr","es","it"] {
      app.launchArguments=["-uiTest","-uiHealthOff","-AppleLanguages","(\(locale))"]
      app.launch()
      let browseLabels=["浏览","瀏覽","Browse","ブラウズ","둘러보기","Übersicht"]
      let b=browseLabels.map{tab($0)}.first{$0.exists}
      if let b { b.tap() } else { app.tabBars.buttons.element(boundBy:1).tap() }
      var heights:[String:CGFloat]=[:]
      for _ in 0..<5 {
        for id in ids {
          let tile=button("category-manual-"+id)
          if tile.exists && tile.isHittable {
            heights[id]=tile.frame.height
            XCTAssertEqual(tile.frame.height,99,accuracy:1,locale+id)
          }
        }
        if heights.count==ids.count {break}
        app.swipeUp()
      }
      XCTAssertEqual(Set(heights.keys),Set(ids),locale)
      print("CATEGORY_HEIGHTS_\(locale)=\(heights)")
      shot("browse-compact-\(locale)")
      app.terminate()
    }
    app.launchArguments=["-uiTest","-uiHealthOff","-AppleLanguages","(en)","-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityXXXL"]
    app.launch();tab("Browse").tap()
    let tile=button("category-manual-CBC")
    XCTAssertTrue(tile.waitForExistence(timeout:5));XCTAssertGreaterThan(tile.frame.width,app.frame.width*0.8)
    shot("browse-accessibility-single-column")
  }
}

extension Flows {
  /// This runs the real WidgetKit/SpringBoard configuration, not a simulated picker.
  /// Use only an isolated simulator with no personal health information.
  func testNativeWidgetWithoutEnableSwitch() {
    continueAfterFailure = false
    app.launchArguments = ["-uiTest","-uiHealthOff","-labFixtures","-widgetTrendQA","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    if app.buttons["以后再说"].waitForExistence(timeout:4) { app.buttons["以后再说"].tap() }
    tap("settings")
    XCTAssertFalse(app.switches["widget-enabled"].exists)
    tap("done")
    XCUIDevice.shared.press(.home)
    let spring = XCUIApplication(bundleIdentifier:"com.apple.springboard")
    func buttonNamed(_ names:[String]) -> XCUIElement {
      spring.buttons.matching(NSPredicate(format:"label IN %@",names)).firstMatch
    }
    func contains(_ names:[String], type:XCUIElement.ElementType = .any) -> XCUIElement {
      let p=NSCompoundPredicate(orPredicateWithSubpredicates:names.map{NSPredicate(format:"label CONTAINS[c] %@",$0)})
      return spring.descendants(matching:type).matching(p).firstMatch
    }
    let instruction=contains(["长按编辑小组件","Touch and hold, then Edit Widget"])
    if !instruction.waitForExistence(timeout:3) {
      if UIDevice.current.userInterfaceIdiom == .pad {
        // iPad has a second instance in the dock. Long-press empty home-screen
        // space instead of invoking the remote context menu of an app icon.
        spring.coordinate(withNormalizedOffset:CGVector(dx:0.52,dy:0.72)).press(forDuration:1.5)
      } else {
        let icon=spring.icons.matching(NSPredicate(format:"label IN %@",["衡记","衡記","HealthMore"])).firstMatch
        for _ in 0..<5 where !icon.isHittable { spring.swipeLeft() }
        XCTAssertTrue(icon.waitForExistence(timeout:6),spring.debugDescription)
        icon.press(forDuration:1.2)
        let editHome=buttonNamed(["Edit Home Screen","编辑主屏幕"])
        XCTAssertTrue(editHome.waitForExistence(timeout:6),spring.debugDescription);editHome.tap()
      }
      let edit=buttonNamed(["Edit","编辑"])
      XCTAssertTrue(edit.waitForExistence(timeout:6));edit.tap()
      let add=contains(["Add Widget","添加小组件"],type:.button)
      XCTAssertTrue(add.waitForExistence(timeout:6));add.tap()
      let cell=spring.cells.matching(NSPredicate(format:"label IN %@",["衡记","衡記","HealthMore"])).firstMatch
      if !cell.waitForExistence(timeout:4) {
        let search=spring.searchFields.firstMatch
        if search.waitForExistence(timeout:4){search.tap();search.typeText("HealthMore")}
      }
      XCTAssertTrue(cell.waitForExistence(timeout:8),spring.debugDescription);cell.tap()
      let addSize=contains(["Add Widget","添加小组件"],type:.button)
      XCTAssertTrue(addSize.waitForExistence(timeout:8),spring.debugDescription);addSize.tap()
      let done=buttonNamed(["Done","完成"])
      if done.waitForExistence(timeout:5) && done.isHittable {done.tap()}
      else {XCUIDevice.shared.press(.home)}
    }
    shot("widget-brand-empty-state-observed")
    XCTAssertTrue(instruction.waitForExistence(timeout:18),spring.debugDescription)
    shot("widget-brand-empty-state")
    instruction.press(forDuration:1.2)
    let editWidget=buttonNamed(["Edit Widget","编辑小组件"])
    XCTAssertTrue(editWidget.waitForExistence(timeout:8),spring.debugDescription);editWidget.tap()
    let choose=buttonNamed(["Choose","选取","选择"])
    XCTAssertTrue(choose.waitForExistence(timeout:8),spring.debugDescription);choose.tap()
    let pinned=contains(["置顶","Pinned"])
    XCTAssertTrue(pinned.waitForExistence(timeout:12),spring.debugDescription)
    let header=contains(["补充指标","Additional metrics"],type:.other)
    XCTAssertTrue(header.waitForExistence(timeout:12),spring.debugDescription)
    shot("widget-grouped-metric-picker")
    let search=spring.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout:8),spring.debugDescription);search.tap();search.typeText("UA")
    let ua=contains(["血尿酸","Uric acid"],type:.button)
    let row=ua.waitForExistence(timeout:5) ? ua : contains(["血尿酸","Uric acid"],type:.staticText)
    XCTAssertTrue(row.waitForExistence(timeout:6),spring.debugDescription);row.tap()
    // Dismiss the edit overlay by tapping outside, not by editing the app.
    spring.coordinate(withNormalizedOffset:CGVector(dx:0.50,dy:0.12)).tap()
    let selected=contains(["血尿酸","Uric acid"],type:.staticText)
    XCTAssertTrue(selected.waitForExistence(timeout:20),spring.debugDescription)
    shot("widget-selected-uric-acid-no-switch")
  }
}

extension Flows {
  /// Run after testNativeWidgetWithoutEnableSwitch on the same isolated device.
  func testWidgetNativePlusOption() {
    continueAfterFailure=false
    app.launchArguments=["-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch();XCUIDevice.shared.press(.home)
    let spring=XCUIApplication(bundleIdentifier:"com.apple.springboard")
    let name=spring.staticTexts.matching(NSPredicate(format:"label IN %@",["血尿酸","Uric acid"])).firstMatch
    XCTAssertTrue(name.waitForExistence(timeout:15),spring.debugDescription)
    name.press(forDuration:1.2)
    let edit=spring.buttons.matching(NSPredicate(format:"label IN %@",["编辑小组件","Edit Widget"])).firstMatch
    XCTAssertTrue(edit.waitForExistence(timeout:8));edit.tap()
    let toggle=spring.switches.matching(NSPredicate(format:"label CONTAINS[c] %@ OR label CONTAINS[c] %@","显示记录按钮","Show record button")).firstMatch
    XCTAssertTrue(toggle.waitForExistence(timeout:12),spring.debugDescription)
    shot("widget-quick-entry-config")
    if (toggle.value as? String)=="1" {
      toggle.coordinate(withNormalizedOffset:CGVector(dx:0.90,dy:0.50)).tap()
    }
    let off=expectation(for:NSPredicate(format:"value == %@","0"),evaluatedWith:toggle)
    wait(for:[off],timeout:6)
    spring.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.12)).tap()
    XCTAssertTrue(name.waitForExistence(timeout:15))
    let add=spring.buttons.matching(NSPredicate(format:"label IN %@",["快速记录","Quick record"])).firstMatch
    XCTAssertFalse(add.exists,spring.debugDescription)
    shot("widget-quick-entry-disabled")
  }
}

extension Flows {
  func testWidgetTrendMatchesPins() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-widgetTrendQA","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
    let summary=button("open-UA")
    XCTAssertTrue(summary.waitForExistence(timeout:12))
    shot("widget-trend-pinned-summary")
    XCUIDevice.shared.press(.home)
    let spring=XCUIApplication(bundleIdentifier:"com.apple.springboard")
    let name=spring.staticTexts.matching(NSPredicate(format:"label IN %@",["血尿酸","Uric acid"])).firstMatch
    XCTAssertTrue(name.waitForExistence(timeout:20),spring.debugDescription)
    let latest=spring.staticTexts.matching(NSPredicate(format:"label CONTAINS %@ OR label CONTAINS %@","微摩尔/升","µmol/L")).firstMatch
    XCTAssertTrue(latest.waitForExistence(timeout:20),spring.debugDescription)
    shot("widget-trend-home-record-off")
    name.press(forDuration:1.2)
    let edit=spring.buttons.matching(NSPredicate(format:"label IN %@",["编辑小组件","Edit Widget"])).firstMatch
    XCTAssertTrue(edit.waitForExistence(timeout:8));edit.tap()
    let toggle=spring.switches.matching(NSPredicate(format:"label CONTAINS[c] %@ OR label CONTAINS[c] %@","显示记录按钮","Show record button")).firstMatch
    XCTAssertTrue(toggle.waitForExistence(timeout:10))
    if (toggle.value as? String)=="0" { toggle.coordinate(withNormalizedOffset:CGVector(dx:0.90,dy:0.50)).tap() }
    let on=expectation(for:NSPredicate(format:"value == %@","1"),evaluatedWith:toggle)
    wait(for:[on],timeout:6)
    spring.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.12)).tap()
    let add=spring.buttons.matching(NSPredicate(format:"label IN %@",["快速记录","Quick record"])).firstMatch
    XCTAssertTrue(add.waitForExistence(timeout:15),spring.debugDescription)
    shot("widget-trend-home-record-on")
  }
}

// Native iPad app and actual Apple 13" screenshot-slot acceptance. Every
// screenshot uses a genuine simulator window; no scaled iPhone rendering.
extension Flows {
  func testIPadAdaptiveNavigationAndDraft() {
    continueAfterFailure=false
    XCUIDevice.shared.orientation = .portrait
    app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-annualLabFixtures","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    let ua=button("open-UA"), alt=button("open-ALT")
    XCTAssertTrue(ua.waitForExistence(timeout:15))
    XCTAssertGreaterThan(app.frame.width,700)
    XCTAssertTrue(alt.exists)
    XCTAssertEqual(ua.frame.minY,alt.frame.minY,accuracy:5,"Portrait must use actual columns")
    XCTAssertLessThan(ua.frame.minX,alt.frame.minX)
    shot("ipad-portrait-summary")
    tap("open-UA")
    XCTAssertTrue(app.descendants(matching:.any)["metric-chart"].firstMatch.waitForExistence(timeout:8))
    XCUIDevice.shared.orientation = .landscapeLeft
    XCTAssertTrue(button("add").waitForExistence(timeout:8))
    XCTAssertGreaterThan(app.frame.width,app.frame.height)
    shot("ipad-landscape-detail")
    tap("add")
    let input=app.textFields["input"]
    XCTAssertTrue(input.waitForExistence(timeout:8))
    input.tap();input.typeText("4");XCTAssertEqual(input.value as? String,"4")
    input.typeText("2");XCTAssertEqual(input.value as? String,"42")
    XCUIDevice.shared.orientation = .portrait
    XCTAssertTrue(input.waitForExistence(timeout:8))
    XCTAssertEqual(input.value as? String,"42","Rotation must preserve an unsaved edit")
    let note=app.descendants(matching:.any)["note"].firstMatch
    XCTAssertTrue(note.waitForExistence(timeout:5))
    note.tap();note.typeText("a");XCTAssertEqual(note.value as? String,"a")
    tap("cancel")
    XCTAssertTrue(button("add").waitForExistence(timeout:5))
    goBack()
    XCTAssertTrue(tab("Browse").waitForExistence(timeout:8));tab("Browse").tap()
    XCTAssertTrue(button("browse-filter").waitForExistence(timeout:8))
    let search=app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout:6));search.tap();search.typeText("UA")
    XCTAssertTrue(button("metric-UA").waitForExistence(timeout:8))
    shot("ipad-search")
    XCUIDevice.shared.orientation = .landscapeLeft
    XCTAssertTrue(tab("Export").waitForExistence(timeout:8));tab("Export").tap()
    let pdf=button("export-format-pdf"),md=button("export-format-md")
    XCTAssertTrue(pdf.waitForExistence(timeout:8));XCTAssertTrue(md.exists)
    XCTAssertEqual(pdf.frame.minY,md.frame.minY,accuracy:4,"iPad export must use columns")
    XCTAssertLessThan(pdf.frame.minX,md.frame.minX)
    shot("ipad-landscape-export")
    pdf.tap()
    let generate=button("generate-report")
    XCTAssertTrue(generate.waitForExistence(timeout:10));XCTAssertTrue(generate.isEnabled);generate.tap()
    XCTAssertTrue(button("close-report-preview").waitForExistence(timeout:30))
    XCTAssertTrue(button("report-print").exists,"iPad print popover is anchored to toolbar")
    shot("ipad-pdf-preview")
    tap("close-report-preview")
    XCTAssertTrue(generate.waitForExistence(timeout:8),"Preview closes to preserved configuration")
    tap("close-report-configuration")
    XCUIDevice.shared.orientation = .portrait
  }

  func testIPadStoreScreenshotsFirstLocales(){ipadStoreScreens(tags:["zh-Hans","zh-Hant","en"])}
  func testIPadStoreScreenshotsRemainingLocales(){ipadStoreScreens(tags:["ja","ko","de","fr","es","it"])}
  private func ipadStoreScreens(tags:[String]){
    continueAfterFailure=false
    let regions=["zh-Hans":"zh_CN","zh-Hant":"zh_TW","en":"en_US","ja":"ja_JP","ko":"ko_KR","de":"de_DE","fr":"fr_FR","es":"es_ES","it":"it_IT"]
    // The 13" iPad slot supports a mixture of portrait and landscape native
    // resolutions. Keep the most useful composition for each genuine view.
    let screens:[(String,String,UIDeviceOrientation,String)]=[
      ("01-summary","summary",.portrait,"open-UA"),
      ("02-supplemental","supplemental",.portrait,"browse-filter"),
      ("03-trend","trend",.landscapeLeft,"metric-chart"),
      ("04-quick-record","quick-record",.portrait,"input"),
      ("05-search","search",.portrait,"metric-UA"),
      ("06-export","export",.landscapeLeft,"export-format-pdf"),
      ("07-privacy","privacy",.landscapeLeft,"show-system-health")
    ]
    for tag in tags {
      for (name,route,orientation,identifier) in screens {
        if app.state != .notRunning{app.terminate()}
        XCUIDevice.shared.orientation=orientation
        app.launchArguments=["-uiTest","-uiHealthOff","-labFixtures","-annualLabFixtures","-storeScreenshotFixtures","-storeScreenshotRoute",route,"-AppleLanguages","(\(tag))","-AppleLocale",regions[tag]!]
        app.launch()
        let ready=app.descendants(matching:.any).matching(identifier:identifier).firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout:18),"\(tag) \(name)")
        // Let the OS rotate both the window and its native navigation.
        Thread.sleep(forTimeInterval:1.0)
        XCTAssertEqual(app.frame.width > app.frame.height,orientation.isLandscape,"\(tag) \(name) expected orientation")
        if route=="quick-record" {
          // Existing screenshot fixture prepopulates 386 and a fixed time.
          // Keep the actual data-entry sheet fully visible without a keyboard.
          XCTAssertEqual(app.textFields["input"].value as? String,"386")
        }
        let screen=XCUIScreen.main.screenshot()
        let attachment=XCTAttachment(screenshot:screen)
        attachment.name="ipad-store-\(tag)-\(name)";attachment.lifetime = .keepAlways;add(attachment)
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("HealthMoreIPadStoreScreens",isDirectory:true).appendingPathComponent(tag,isDirectory:true)
        do {
          try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
          let path=folder.appendingPathComponent(name+".png")
          try screen.pngRepresentation.write(to:path,options:.atomic)
          print("IPAD_STORE_SHOT_PATH=\(path.path)")
        } catch {XCTFail("iPad screenshot write failed: \(error)")}
      }
    }
    app.terminate();XCUIDevice.shared.orientation = .portrait
  }
}

#else
@MainActor final class Flows:XCTestCase {
  let app=XCUIApplication()
  func button(_ id:String)->XCUIElement {app.buttons[id].firstMatch}
  func tap(_ id:String) {
    let item=button(id);XCTAssertTrue(item.waitForExistence(timeout:6),id);item.tap()
  }
  func shot(_ title:String) {
    Thread.sleep(forTimeInterval:0.7)
    let attachment=XCTAttachment(screenshot:app.screenshot());attachment.name=title;attachment.lifetime = .keepAlways;add(attachment)
  }
  func testMacCatalystLocalWorkflow() {
    continueAfterFailure=false
    app.launchArguments=["-macUITest","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch()
    let ua=button("open-UA")
    XCTAssertTrue(ua.waitForExistence(timeout:10))
    XCTAssertTrue(ua.label.contains("382"),ua.debugDescription)
    shot("mac-summary")
    tap("settings")
    XCTAssertFalse(app.switches["show-system-health"].exists)
    XCTAssertFalse(button("review-health").exists)
    tap("done")
    tap("quick-UA")
    let value=app.textFields["input"]
    XCTAssertTrue(value.waitForExistence(timeout:5))
    value.tap();value.typeText("398");tap("save")
    XCTAssertTrue(ua.waitForExistence(timeout:8))
    XCTAssertTrue(ua.label.contains("398"),ua.debugDescription)
    tap("show-all-health-data")
    XCTAssertTrue(button("all-health-UA").waitForExistence(timeout:8))
    XCTAssertFalse(button("all-health-GLU").exists)
    shot("mac-all-health-data")
    tap("all-health-UA")
    XCTAssertTrue(app.descendants(matching:.any)["metric-chart"].firstMatch.waitForExistence(timeout:8))
    shot("mac-detail")
  }
}
#endif
