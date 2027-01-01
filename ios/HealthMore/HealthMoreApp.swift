import SwiftData
import SwiftUI
import UIKit

private struct PreferenceKeyForHealthMore: EnvironmentKey {
  static let defaultValue = UserDefaults.standard
}
extension EnvironmentValues {
  var healthPreferences: UserDefaults {
    get { self[PreferenceKeyForHealthMore.self] }
    set { self[PreferenceKeyForHealthMore.self] = newValue }
  }
}

@main struct HealthMore: App {
  @UIApplicationDelegateAdaptor(ReminderAppDelegate.self) private var reminderDelegate
  let container: ModelContainer
  var testScheme: ColorScheme?
  var preferences = UserDefaults.standard
  init() {
    #if DEBUG && targetEnvironment(macCatalyst)
    if ProcessInfo.processInfo.arguments.contains("-macUITest") {
      // Isolated Mac UI fixtures: no personal database, preferences, widget output or cloud transport.
      let suite="HealthMoreMacTests-"+UUID().uuidString
      preferences=UserDefaults(suiteName:suite)!
      preferences.set(false,forKey:"showSystemHealth")
      preferences.set(true,forKey:"systemHealthModeAsked")
      preferences.set("UA,ALT,Cr",forKey:"pins")
      preferences.set(true,forKey:"pinsCustomized")
      preferences.set("UA",forKey:"quickRecordIDs")
      container=try! ModelContainer(for:Reading.self,Custom.self,configurations:ModelConfiguration(isStoredInMemoryOnly:true,cloudKitDatabase:.none))
      let db=container.mainContext
      for (key,values) in [("UA",[368.0,390,382]),("ALT",[25.0,28,24]),("Cr",[81.0,79,86])] {
        let metric=Metric.all.first{$0.id==key}!
        for (i,value) in values.enumerated() {
          db.insert(Reading(metric,value,metric.unit,Date().addingTimeInterval(Double(i-2)*86400),""))
        }
      }
      try! db.save()
      DesktopStore.container=container;DesktopStore.preferences=preferences
      return
    }
    #endif
    #if HEALTHMORE_ICLOUD_SYNC && DEBUG
    if CloudSyncTransportCheck.requested {
      container=try! ModelContainer(for:Reading.self,Custom.self,configurations:ModelConfiguration(isStoredInMemoryOnly:true,cloudKitDatabase:.none))
      return
    }
    #endif
    for key in ["usageAnalyticsEnabled", "usageAnalytics.queue.debug.v1", "usageAnalytics.queue.release.v1"] {
      UserDefaults.standard.removeObject(forKey: key)
    }
    defer {
      DesktopStore.container=container
      DesktopStore.preferences=preferences
      #if DEBUG && targetEnvironment(simulator)
      if ProcessInfo.processInfo.arguments.contains("-uiTest") && ProcessInfo.processInfo.arguments.contains("-desktopCheck") {
        Task { @MainActor in try await DesktopStore.check() }
      }
      #endif
    }
    #if DEBUG && targetEnvironment(simulator)
      if ProcessInfo.processInfo.arguments.contains("-uiTest") {
        if ProcessInfo.processInfo.arguments.contains("-uiDark") { testScheme = .dark }
        let args=ProcessInfo.processInfo.arguments
        let persistentRun=args.firstIndex(of:"-uiPersistentPrefs").flatMap { i in args.indices.contains(i+1) ? UUID(uuidString:args[i+1])?.uuidString:nil }
        let suite=persistentRun.map{"HealthMoreTests-"+$0} ?? "HealthMoreTests"
        preferences=UserDefaults(suiteName:suite)!
        if persistentRun==nil {
          let preservedPeriod=args.contains("-preserveDetailPeriod") ? preferences.object(forKey:"detailPeriod"):nil
          preferences.removePersistentDomain(forName:suite)
          if let preservedPeriod{preferences.set(preservedPeriod,forKey:"detailPeriod")}
        }
        if args.contains("-uiHealthDistantHistory") {
          preferences.set("GLU",forKey:"pins")
          preferences.set(true,forKey:"pinsCustomized")
          preferences.set(365,forKey:"detailPeriod")
        }
        if args.contains("-uiHealthTransientRefresh") {
          preferences.set("GLU,BP",forKey:"pins")
          preferences.set(true,forKey:"pinsCustomized")
        }
        if ProcessInfo.processInfo.arguments.contains("-uiHealthOff") {
          preferences.set(false, forKey: "showSystemHealth")
          preferences.set("requested", forKey: "healthConnectionChoice")
          preferences.set("weight,UA", forKey: "pins")
          preferences.set(true, forKey: "pinsCustomized")
        }
        if ProcessInfo.processInfo.arguments.contains("-securityTestLocked") {
          preferences.set(true, forKey: AppSecurity.preference)
        }
        if ProcessInfo.processInfo.arguments.contains("-uiHealthUpgrade") {
          preferences.set("requested", forKey: "healthConnectionChoice")
          preferences.set("UA", forKey: "pins")
          preferences.set(true, forKey: "pinsCustomized")
        }
        if ProcessInfo.processInfo.arguments.contains("-fixtures") {
          preferences.set(true, forKey: "showSystemHealth")
          preferences.set("requested",forKey:"healthConnectionChoice")
          preferences.set(HealthBridge().supportedTypeIDs.sorted().joined(separator:"|"),forKey:"healthRequestedTypeIDs")
        }
        if args.contains("-uiSystemVisibilityFixture") && !preferences.bool(forKey:"systemVisibilityFixtureSeeded") {
          preferences.set(true,forKey:"showSystemHealth")
          preferences.set("",forKey:"healthConnectionChoice")
          preferences.set("BP,GLU,UA",forKey:"pins")
          preferences.set(true,forKey:"pinsCustomized")
          preferences.set("BP,GLU,UA",forKey:"quickRecordIDs")
        }
        if args.contains("-uiMiniTrendPaired") {
          preferences.set(true,forKey:"showSystemHealth");preferences.set("requested",forKey:"healthConnectionChoice")
          preferences.set(HealthBridge().supportedTypeIDs.sorted().joined(separator:"|"),forKey:"healthRequestedTypeIDs")
          preferences.set("BP,GLU",forKey:"pins");preferences.set(true,forKey:"pinsCustomized");preferences.set("BP,GLU",forKey:"quickRecordIDs")
        }
        Self.migrateSystemHealthChoice(preferences)
        let config:ModelConfiguration
        if let persistentRun,args.contains("-uiPersistentStore") {
          let folder=URL.applicationSupportDirectory.appending(path:"UITestStores",directoryHint:.isDirectory).appending(path:persistentRun,directoryHint:.isDirectory)
          try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
          config=ModelConfiguration(url:folder.appending(path:"HealthMore.store"),cloudKitDatabase:.none)
        } else {config=ModelConfiguration(isStoredInMemoryOnly:true,cloudKitDatabase:.none)}
        container=try! ModelContainer(for: Reading.self,Custom.self,configurations:config)
        #if HEALTHMORE_ICLOUD_SYNC
        if args.contains("-cloudSyncCheck") { CloudSyncLocalCheck.run(container); return }
        #endif
        if args.contains("-metricIconCheck") {
          let native = Metric.all.filter { $0.sourceKind == .system }
          let missing = native.filter { !DesktopMetricIcon.hasMapping($0.id) || UIImage(systemName:$0.symbol) == nil }
          let unavailable = native.filter { DesktopMetricIcon.preferredSymbol(for:$0.id) != $0.symbol }
          let result = "native=\(native.count); missing=\(missing.map(\.id)); fallback=\(unavailable.map(\.id)); BP=\(native.first{$0.id == "BP"}?.symbol ?? "missing"); GLU=\(native.first{$0.id == "GLU"}?.symbol ?? "missing")"
          try! result.write(to:URL.documentsDirectory.appending(path:"metric-icon-check.txt"),atomically:true,encoding:.utf8)
        }
        if ProcessInfo.processInfo.arguments.contains("-reportExportCheck") {
          ReportExportCheck.run()
        } else if ProcessInfo.processInfo.arguments.contains("-exchangeCheck") {
          ExchangeCheck.run(container,prefs:preferences)
        } else if ProcessInfo.processInfo.arguments.contains("-reportManyMetricsFixture") {
          // Isolated synthetic simulator records; never used on physical devices.
          let db=container.mainContext
          let count=ProcessInfo.processInfo.arguments.contains("-report133") ? 133:55
          let metrics=Metric.all.filter{$0.fields==nil && !Metric.componentIDs.contains($0.id) && canonicalMetricID($0.id)==$0.id}.prefix(count)
          for (i,m) in metrics.enumerated(){db.insert(Reading(m,Double(i+1),m.unit,Date(),""));db.insert(Reading(m,Double(i+2),m.unit,Date().addingTimeInterval(-86400),""))}
          try! db.save()
        } else if ProcessInfo.processInfo.arguments.contains("-labFixtures") {
          let db = container.mainContext
          preferences.set("UA,ALT,Cr", forKey: "pins")
          preferences.set(true, forKey: "pinsCustomized")
          let storeFixture=ProcessInfo.processInfo.arguments.contains("-storeScreenshotFixtures")
          func storeTime(_ date:Date)->Date {
            storeFixture ? (Calendar.current.date(bySettingHour:8,minute:20,second:0,of:date) ?? date):date
          }
          if storeFixture {
            // Store art is an isolated simulated local profile, never real user data.
            preferences.set("UA,FER", forKey: "quickRecordIDs")
            preferences.set(365,forKey:"detailPeriod")
            if let metric=Metric.all.first(where:{$0.id=="FER"}) {
              for (i,value) in [84.0,91,88,86].enumerated() {
                let day=Calendar.current.date(byAdding:.day,value:(i-3)*3,to:Date())!
                db.insert(Reading(metric,value,metric.unit,storeTime(day),""))
              }
            }
          }
          if args.contains("-uiChartScaleAudit") {
            // A sparse 12-year simulated record set, with opposite extremes
            // entering the visible year one at a time as a finger pans left.
            preferences.set(365,forKey:"detailPeriod")
            let m=Metric.all.first{$0.id=="UA"}!
            let cal=Calendar.current
            let yearStart=cal.dateInterval(of:.year,for:Date())!.start
            for (offset,value) in [(-144,395.0),(-2,48.0),(-1,1350.0)] {
              let date=cal.date(byAdding:.month,value:offset,to:yearStart)!
              db.insert(Reading(m,value,m.unit,date,""))
            }
          }
          // Website-only annual timeline: fictitious lab values at distinct dates, plus the recent samples below.
          if ProcessInfo.processInfo.arguments.contains("-annualLabFixtures") {
            let m = Metric.all.first { $0.id == "UA" }!
            for (i, value) in [391.0, 419, 401, 428, 387, 396, 371, 406, 385, 412, 377].enumerated() {
              let day = Calendar.current.date(byAdding: .day, value: -350 + i * 30, to: Date())!
              db.insert(Reading(m, value, m.unit, storeTime(day), ""))
            }
          }
          for (key, values) in [
            ("UA", [368.0, 402, 390, 416, 388, 375, 392, 370, 382]),
            ("ALT", [25.0, 28, 23, 27, 24, 30, 26, 23, 25]),
            ("Cr", [81.0, 79, 86, 80, 83, 78, 82, 84, 80]),
          ] {
            let m = Metric.all.first { $0.id == key }!
            for (i, v) in values.enumerated() {
              let day = Calendar.current.date(byAdding: .day, value: (i - 8) * 2, to: Date())!
              let note = ProcessInfo.processInfo.arguments.contains("-reportNotesFixture") && key == "UA" && i == values.count-1 ? "Synthetic export note, not user data" : ""
              db.insert(Reading(m, v, m.unit, storeTime(day), note))
            }
          }
          try! db.save()
        } else if ProcessInfo.processInfo.arguments.contains("-fixtures") {
          // These test/screenshot fixtures simulate three metrics deliberately pinned by a user.
          preferences.set("weight,HR,FPG", forKey: "pins")
          preferences.set(true, forKey: "pinsCustomized")
          let db = container.mainContext
          if args.contains("-weightStyleFixture") {
            preferences.set(365,forKey:"detailPeriod")
            let m=Metric.all.first{$0.id=="weight"}!
            let cal=Calendar.current,start=cal.dateInterval(of:.year,for:Date())!.start
            // Synthetic 67.43 kg mean with missing months and a known prior
            // reading. Reproduce the comparison geometry without real health data.
            for (offset,value) in [(-1,67.1),(0,67.0),(2,67.5),(4,68.9),(6,66.7),(7,67.3),(9,67.2),(11,67.4)] {
              let day=cal.date(byAdding:.month,value:offset,to:start)!
              db.insert(Reading(m,value,m.unit,day.addingTimeInterval(10*86400),""))
            }
          }
          for (key, values) in [
            ("weight", [63.8, 63.5, 63.7, 63.2, 63.4, 63.1, 62.8, 63.0, 62.6]),
            ("HR", [72, 68, 71, 67, 70, 69, 72, 66, 68]),
            ("FPG", [5.1, 5.3, 5.0, 5.2, 5.1, 4.9, 5.0, 5.2, 5.1]),
          ] {
            if key=="weight" && args.contains("-weightStyleFixture"){continue}
            let m = Metric.all.first { $0.id == key }!
            for (i, v) in values.enumerated() {
              let day = Calendar.current.date(byAdding: .day, value: (i - 8) * 2, to: Date())!
              let date = Calendar.current.date(
                bySettingHour: 7, minute: key == "HR" ? 45 : key == "FPG" ? 20 : 30, second: 0,
                of: day)!
              db.insert(Reading(m, v, m.unit, date, ""))
            }
          }
          try! db.save()
        }
        if args.contains("-uiSystemVisibilityFixture") && !preferences.bool(forKey:"systemVisibilityFixtureSeeded") {
          let db=container.mainContext
          let ua=Metric.all.first{$0.id=="UA"}!
          db.insert(Reading(ua,382,ua.unit,Date().addingTimeInterval(-600),""))
          if args.contains("-uiSystemVisibilityLocal") {
            let pair=Metric.all.first{$0.id=="BP"}!
            let glucose=Metric.all.first{$0.id=="GLU"}!
            let r=Reading(pair,132,pair.unit,Date().addingTimeInterval(-600),"");r.secondary=82
            db.insert(r);db.insert(Reading(glucose,5.2,glucose.unit,Date().addingTimeInterval(-600),""))
          }
          try! db.save()
          preferences.set(true,forKey:"systemVisibilityFixtureSeeded")
        }
        return
      }
    #endif
    Self.migrateSystemHealthChoice(preferences)
    container = try! ModelContainer(for: Reading.self, Custom.self, configurations: ModelConfiguration(groupContainer: .none, cloudKitDatabase: .none))
  }
  /// Preserve explicit choices and previously requested access. Fresh installs stay off until opt-in.
  private static func migrateSystemHealthChoice(_ prefs: UserDefaults) {
    if prefs.object(forKey: "showSystemHealth") != nil {
      prefs.set(true, forKey: "systemHealthModeAsked")
      return
    }
    if let choice = prefs.string(forKey: "healthConnectionChoice"), !choice.isEmpty {
      prefs.set(choice == "requested", forKey: "showSystemHealth")
      prefs.set(true, forKey: "systemHealthModeAsked")
    }
  }
  var body: some Scene {
    WindowGroup {
      #if HEALTHMORE_ICLOUD_SYNC && DEBUG
      if CloudSyncTransportCheck.requested {
        Text("CloudKit QA").task {await CloudSyncTransportCheck.run()}
      } else { normalRoot }
      #else
      normalRoot
      #endif
    }.modelContainer(container)
  }
  private var normalRoot:some View {
      ReminderRoot(preferences:preferences) {
        SecurityRoot(preferences: preferences) {
          #if HEALTHMORE_ICLOUD_SYNC
          CloudSyncRoot(preferences:preferences) { Home(healthPreferenceStore:preferences) }
          #else
          Home(healthPreferenceStore:preferences)
          #endif
        }
      }
        .environment(\.healthPreferences, preferences).defaultAppStorage(preferences)
        .preferredColorScheme(testScheme).tint(Color(uiColor: .systemOrange))
        #if targetEnvironment(macCatalyst)
        .onAppear {
          // Use the native resizable window, keeping space for keyboard and sidebar navigation.
          for scene in UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene}) {
            scene.sizeRestrictions?.minimumSize=CGSize(width:700,height:480)
          }
        }
        #endif
  }
}
