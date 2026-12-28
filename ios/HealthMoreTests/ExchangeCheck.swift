#if DEBUG && targetEnvironment(simulator)
  import Foundation
  import SwiftData

  @MainActor enum ExchangeCheck {
    static func run(_ container: ModelContainer, prefs: UserDefaults) {
      let root = URL.documentsDirectory
      let path = root.appending(path: "exchange-result.txt")
      do {
        let key = "F648192A-C02F-49AE-BDD7-CBC199195ADA"
        let note = "=1+1, \"体重\"\r\n第二行 🌿"
        let first = Archive.Sample(
          id: "cfccba02-af2a-4862-b174-048bed65c294", metric: "weight", raw: 138, unit: "lb",
          value: 138 * 0.45359237, base: "kg", time: 1_730_622_600_123, note: note)
        let second = Archive.Sample(
          id: "ea421288-a6c7-494f-b4cb-a8578acc4d04", metric: key, raw: 7.5, unit: "分", value: 7.5,
          base: "分", time: 1_730_622_600_222, note: "'test")
        let fixture = Archive(
          custom: [.init(id: key, title: "心情,评分", unit: "分")], records: [first, second],
          settings: .init(pins: [key, "weight"], recent: false, units: ["weight": "lb"]))
        let password = "HealthSet-测试-2026"
        let db = container.mainContext
        let empty = try Archive.snapshot(db, prefs)
        let _ = try fixture.apply(db, prefs, expected: empty, restore: true)
        let source = try Archive.snapshot(db, prefs)
        guard source == fixture else { throw ExchangeError.invalid }
        for kind in [FileKind.healthmore, .csv, .json] {
          let bytes = try source.encode(kind, password: password)
          try bytes.write(to: root.appending(path: "ios." + kind.rawValue), options: .atomic)
          if kind == .healthmore {
            guard (try? Archive.decode(bytes, password: "wrong")) == nil else {
              throw ExchangeError.invalid
            }
            var altered = bytes
            altered[50] ^= 1
            guard (try? Archive.decode(altered, password: password)) == nil else {
              throw ExchangeError.invalid
            }
          }
          var expected = source
          if kind == .csv { expected.settings = nil }
          guard try Archive.decode(bytes, password: password) == expected else {
            throw ExchangeError.invalid
          }
          if ProcessInfo.processInfo.arguments.contains("-cross") {
            let input = try Data(contentsOf: root.appending(path: "android." + kind.rawValue))
            let incoming = try Archive.decode(input, password: password)
            guard incoming == expected else { throw ExchangeError.invalid }
            let target = try ModelContainer(
              for: Reading.self, Custom.self,
              configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            let context = target.mainContext
            let before = try Archive.snapshot(context, prefs)
            let plan = try incoming.apply(context, prefs, expected: before, restore: true)
            let after = try Archive.snapshot(context, prefs)
            guard plan.records.count == 2, after.records == source.records,
              after.custom == source.custom, try incoming.preview(after).skipped == 2
            else { throw ExchangeError.invalid }
          }
        }
        // Contextual GLU records extend v1 without changing old legacy IDs or notes.
        let legacy = Archive.Sample(id: "5A9E9866-6BF1-4CA0-AC83-392C93723E66", metric: "FPG",
          raw: 5.2, unit: "mmol/L", value: 5.2, base: "mmol/L", time: 1_730_622_600_333, note: "legacy")
        let glucose = Archive.Sample(id: "0B6F9A2F-249B-4E3D-934F-34FD55D6B644", metric: "GLU",
          raw: 90, unit: "mg/dL", value: 90 * 0.0555000555000555, base: "mmol/L",
          time: 1_730_622_600_444, note: "原备注, raw", mealContext: "before_meal")
        let contextFixture = Archive(custom: [], records: [legacy, glucose])
        let contextTarget = try ModelContainer(for: Reading.self, Custom.self,
          configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let contextDB = contextTarget.mainContext
        let beforeContext = try Archive.snapshot(contextDB, prefs)
        _ = try contextFixture.apply(contextDB, prefs, expected: beforeContext, restore: false)
        let roundTrip = try Archive.snapshot(contextDB, prefs)
        guard roundTrip.records.map(\.metric) == ["FPG", "GLU"],
              roundTrip.records.map(\.mealContext) == [nil, "before_meal"],
              roundTrip.records.map(\.note) == [legacy.note, glucose.note],
              try contextFixture.preview(roundTrip).skipped == 2 else { throw ExchangeError.invalid }
        let projected = DisplayReading.merged(try contextDB.fetch(FetchDescriptor<Reading>()), [])
        guard projected.map(\.key) == ["GLU", "GLU"], projected.map(\.mealContext) == [.beforeMeal, .fasting] else {
          throw ExchangeError.invalid
        }
        for kind in [FileKind.healthmore, .csv, .json] {
          let data = try contextFixture.encode(kind, password: password)
          guard try Archive.decode(data, password: password) == contextFixture else { throw ExchangeError.invalid }
        }
        var wrongContext = contextFixture
        wrongContext.records[1].mealContext = "unknown"
        guard (try? wrongContext.preview(roundTrip)) == nil else { throw ExchangeError.invalid }
        var invalid = source
        invalid.version = 9
        guard (try? Archive.decode(JSONEncoder().encode(invalid))) == nil else {
          throw ExchangeError.invalid
        }
        let result =
          ProcessInfo.processInfo.arguments.contains("-cross")
          ? "PASS iOS and Android JSON CSV healthmore" : "PASS iOS"
        try result.write(to: path, atomically: true, encoding: .utf8)
      } catch {
        try? "FAIL \(error)".write(to: path, atomically: true, encoding: .utf8)
      }
    }
  }
#endif
