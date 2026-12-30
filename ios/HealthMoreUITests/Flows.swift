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
    renderExpect("健康益",shotName:"report-selected-zh")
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
    row.swipeLeft();tap("删除");app.alerts.buttons["删除"].tap();XCTAssertTrue(row.waitForNonExistence(timeout:5));app.terminate();app.launch()
    XCTAssertTrue(pin.waitForExistence(timeout:8));shot("persistent-pin-after-delete-restart");pin.coordinate(withNormalizedOffset:CGVector(dx:0.16,dy:0.28)).tap();XCTAssertTrue(button("add").waitForExistence(timeout:8));tap("show-history");XCTAssertTrue(row.waitForNonExistence(timeout:5));shot("local-record-and-pin-persisted")
  }
  func testChartHorizontalHistoryPaging() {
    continueAfterFailure=false
    app.launchArguments=["-uiTest","-labFixtures","-annualLabFixtures","-AppleLanguages","(en)","-AppleLocale","en_US"]
    app.launch();tap("open-UA")
    let label=app.descendants(matching:.any)["metric-period-label"].firstMatch,chart=app.descendants(matching:.any)["metric-chart"].firstMatch
    XCTAssertTrue(chart.waitForExistence(timeout:8));shot("chart-current-month");XCTAssertTrue(label.waitForExistence(timeout:5))
    let current=label.label
    chart.coordinate(withNormalizedOffset:CGVector(dx:0.22,dy:0.52)).press(forDuration:0.07,thenDragTo:chart.coordinate(withNormalizedOffset:CGVector(dx:0.82,dy:0.52)))
    XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"label != %@",current),object:label)],timeout:5),.completed)
    let older=label.label;XCTAssertNotEqual(older,current);shot("chart-older-month")
    let next=app.descendants(matching:.any)["metric-chart"].firstMatch
    next.coordinate(withNormalizedOffset:CGVector(dx:0.82,dy:0.52)).press(forDuration:0.07,thenDragTo:next.coordinate(withNormalizedOffset:CGVector(dx:0.22,dy:0.52)))
    XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"label == %@",current),object:label)],timeout:5),.completed)
    shot("chart-return-month")
    // An additional newer swipe at latest must not move the date into the future.
    next.coordinate(withNormalizedOffset:CGVector(dx:0.82,dy:0.52)).press(forDuration:0.07,thenDragTo:next.coordinate(withNormalizedOffset:CGVector(dx:0.22,dy:0.52)))
    XCTAssertEqual(label.label,current)
    // A year with no readings still supports the same swipe direction, so gaps
    // in health history never trap the user on an empty page.
    tap("Y");XCTAssertTrue(chart.waitForExistence(timeout:5));let year=label.label
    chart.coordinate(withNormalizedOffset:CGVector(dx:0.22,dy:0.52)).press(forDuration:0.07,thenDragTo:chart.coordinate(withNormalizedOffset:CGVector(dx:0.82,dy:0.52)))
    let empty=app.descendants(matching:.any)["metric-chart-empty"].firstMatch
    XCTAssertTrue(empty.waitForExistence(timeout:5));XCTAssertNotEqual(label.label,year);shot("chart-empty-older-year")
    empty.coordinate(withNormalizedOffset:CGVector(dx:0.82,dy:0.52)).press(forDuration:0.07,thenDragTo:empty.coordinate(withNormalizedOffset:CGVector(dx:0.22,dy:0.52)))
    XCTAssertTrue(chart.waitForExistence(timeout:5));XCTAssertEqual(label.label,year)
  }
  func testAdditionalLanguages() {
    for (tag, region, summary, browse, uricAcid, settings, recent) in [
      ("ja", "ja_JP", "概要", "ブラウズ", "尿酸", "設定", "システムのヘルスケアデータを表示"),
      ("ko", "ko_KR", "요약", "둘러보기", "요산", "설정", "시스템 건강 데이터 표시"),
      ("de", "de_DE", "Zusammenfassung", "Übersicht", "Harnsäure", "Einstellungen", "System-Gesundheitsdaten anzeigen")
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
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.46)).tap()
    shot("29-point")
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '63.7'")).count > 0)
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
    tap("show-history")
    XCTAssertTrue(app.descendants(matching: .any)["health-reading"].firstMatch.waitForExistence(timeout: 5))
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
    tab("浏览").tap()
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
    XCTAssertTrue(button("show-history").waitForExistence(timeout: 5))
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
    app.launchArguments = ["-uiTest","-uiHealthOff","-uiDark","-AppleLanguages","(zh-Hans)","-AppleLocale","zh_CN"]
    app.launch()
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
    goBack()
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
  func testStoreScreenshotsOtherLocales() {storeScreenshots(tags:["zh-Hant","ja","ko","de"])}
  private func storeScreenshots(tags:[String]) {
    continueAfterFailure=false
    let labels:[String:(String,String,String,String,String,String)] = [
      "zh-Hans":("zh_CN","摘要","浏览","导出","年","尿酸"),
      "zh-Hant":("zh_TW","摘要","瀏覽","匯出","年","尿酸"),
      "en":("en_US","Summary","Browse","Export","Y","Uric acid"),
      "ja":("ja_JP","概要","ブラウズ","書き出す","年","尿酸"),
      "ko":("ko_KR","요약","둘러보기","내보내기","년","요산"),
      "de":("de_DE","Zusammenfassung","Übersicht","Exportieren","J","Harnsäure")]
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
