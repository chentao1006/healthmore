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
  let container: ModelContainer
  var testScheme: ColorScheme?
  var preferences = UserDefaults.standard
  init() {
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
        }
        Self.migrateSystemHealthChoice(preferences)
        let config:ModelConfiguration
        if let persistentRun,args.contains("-uiPersistentStore") {
          let folder=URL.applicationSupportDirectory.appending(path:"UITestStores",directoryHint:.isDirectory).appending(path:persistentRun,directoryHint:.isDirectory)
          try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
          config=ModelConfiguration(url:folder.appending(path:"HealthMore.store"),cloudKitDatabase:.none)
        } else {config=ModelConfiguration(isStoredInMemoryOnly:true,cloudKitDatabase:.none)}
        container=try! ModelContainer(for: Reading.self,Custom.self,configurations:config)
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
          for (key, values) in [
            ("weight", [63.8, 63.5, 63.7, 63.2, 63.4, 63.1, 62.8, 63.0, 62.6]),
            ("HR", [72, 68, 71, 67, 70, 69, 72, 66, 68]),
            ("FPG", [5.1, 5.3, 5.0, 5.2, 5.1, 4.9, 5.0, 5.2, 5.1]),
          ] {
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
      SecurityRoot(preferences: preferences) { Home(healthPreferenceStore:preferences) }
        .environment(\.healthPreferences, preferences).defaultAppStorage(preferences)
        .preferredColorScheme(testScheme).tint(Color(uiColor: .systemOrange))
    }
    .modelContainer(container)
  }
}
