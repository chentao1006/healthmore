import Foundation
import HealthKit
import SwiftUI

/// HealthKit samples never enter the editable SwiftData store or its export/backup pipeline.
struct HealthDatum: Identifiable, Sendable {
  let id, key, unit: String
  let value: Double
  let date: Date
  var daily = false
}

struct DisplayReading: Identifiable {
  let id, key, unit: String
  let raw, value: Double
  let date: Date
  let note: String
  let manual: Reading?
  let daily: Bool

  init(_ row: Reading) {
    id = "local-" + row.id.uuidString
    key = row.key; unit = row.unit; raw = row.raw; value = row.value; date = row.date
    note = row.note; manual = row; daily = false
  }

  init(_ row: HealthDatum) {
    id = row.id; key = row.key; unit = row.unit; raw = row.value; value = row.value
    date = row.date; note = ""; manual = nil; daily = row.daily
  }

  static func merged(_ local: [Reading], _ health: [HealthDatum]) -> [DisplayReading] {
    (local.map(DisplayReading.init) + health.map(DisplayReading.init)).sorted {
      $0.date == $1.date ? $0.id < $1.id : $0.date > $1.date
    }
  }
}

private struct HealthQuantitySpec {
  let key: String
  let identifier: HKQuantityTypeIdentifier
  let sourceUnit: HKUnit
  let factor: Double
  let cumulative: Bool
  init(_ key: String, _ id: HKQuantityTypeIdentifier, _ unit: HKUnit, factor: Double = 1, cumulative: Bool = false) {
    self.key = key; identifier = id; sourceUnit = unit; self.factor = factor; self.cumulative = cumulative
  }
}

@MainActor final class HealthBridge: ObservableObject {
  @Published private(set) var values: [HealthDatum] = []
  @Published private(set) var loading = false
  @Published private(set) var failed = false
  private let store = HKHealthStore()
  private let test = ProcessInfo.processInfo.arguments.contains("-uiTest")
  private let mock = ProcessInfo.processInfo.arguments.contains("-uiHealthMock")
  private let mockEmpty = ProcessInfo.processInfo.arguments.contains("-uiHealthEmpty")
  private let mockFail = ProcessInfo.processInfo.arguments.contains("-uiHealthFailure")
  var available: Bool { mock || mockEmpty || mockFail || (!test && HKHealthStore.isHealthDataAvailable()) }

  private let specs: [HealthQuantitySpec] = [
    .init("height", .height, .meterUnit(with: .centi)),
    .init("weight", .bodyMass, .gramUnit(with: .kilo)),
    .init("BMI", .bodyMassIndex, .count()),
    .init("fat", .bodyFatPercentage, .percent(), factor: 100),
    .init("waist", .waistCircumference, .meterUnit(with: .centi)),
    .init("lean", .leanBodyMass, .gramUnit(with: .kilo)),
    .init("HR", .heartRate, .count().unitDivided(by: .minute())),
    .init("RHR", .restingHeartRate, .count().unitDivided(by: .minute())),
    .init("SBP", .bloodPressureSystolic, .millimeterOfMercury()),
    .init("DBP", .bloodPressureDiastolic, .millimeterOfMercury()),
    .init("temp", .bodyTemperature, .degreeCelsius()),
    .init("SpO2", .oxygenSaturation, .percent(), factor: 100),
    .init("RR", .respiratoryRate, .count().unitDivided(by: .minute())),
    .init("steps", .stepCount, .count(), cumulative: true),
    .init("distance", .distanceWalkingRunning, .meterUnit(with: .kilo), cumulative: true),
    .init("energy", .activeEnergyBurned, .kilocalorie(), cumulative: true),
    .init("exercise", .appleExerciseTime, .minute(), cumulative: true),
    .init("GLU", .bloodGlucose, .gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci)), factor: 1 / 18.0182),
    .init("FVC", .forcedVitalCapacity, .liter()),
    .init("FEV1", .forcedExpiratoryVolume1, .liter()),
    .init("PEF", .peakExpiratoryFlowRate, .liter().unitDivided(by: .minute())),
  ]

  private var readTypes: Set<HKObjectType> {
    var types = Set<HKObjectType>(specs.compactMap { HKObjectType.quantityType(forIdentifier: $0.identifier) })
    if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(sleep) }
    return types
  }

  /// True means the system authorization request was presented/completed, never that reading was granted.
  func request() async -> Bool {
    guard available else { return false }
    if mock || mockEmpty { return true }
    if mockFail { failed = true; return false }
    do {
      try await store.requestAuthorization(toShare: [], read: readTypes)
      return true
    } catch {
      failed = true
      return false
    }
  }

  func clear() { values = []; failed = false }

  func refresh() async {
    guard available, !loading else { return }
    loading = true
    failed = false
    defer { loading = false }
    if mockFail { values = []; failed = true; return }
    if mockEmpty { values = []; return }
    if mock {
      values = [
        .init(id: "test-health-weight", key: "weight", unit: "kg", value: 68.2, date: Date().addingTimeInterval(-3600)),
        .init(id: "test-health-steps", key: "steps", unit: "steps", value: 7342, date: Calendar.current.startOfDay(for: Date()), daily: true)
      ]
      return
    }
    let results = await withTaskGroup(of: (rows: [HealthDatum], failed: Bool).self) { group in
      for spec in specs {
        group.addTask { @MainActor in
          do { return (try await self.quantity(spec), false) }
          catch { return ([], !Self.isUnavailableAccess(error)) }
        }
      }
      group.addTask { @MainActor in
        do { return (try await self.sleepRows(), false) }
        catch { return ([], !Self.isUnavailableAccess(error)) }
      }
      var rows: [HealthDatum] = []
      var errors = false
      for await outcome in group {
        rows.append(contentsOf: outcome.rows)
        errors = errors || outcome.failed
      }
      return (rows, errors)
    }
    var ids = Set<String>()
    values = results.0.filter { ids.insert($0.id).inserted }.sorted { $0.date > $1.date }
    failed = results.1
  }

  nonisolated private static func isUnavailableAccess(_ error: Error) -> Bool {
    let e = error as NSError
    guard e.domain == HKErrorDomain, let code = HKError.Code(rawValue: e.code) else { return false }
    return code == .errorAuthorizationDenied || code == .errorAuthorizationNotDetermined || code == .errorNoData
  }

  private func samples(_ type: HKSampleType, predicate: NSPredicate? = nil, limit: Int) async throws -> [HKSample] {
    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKSample], Error>) in
      let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: limit,
        sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { _, results, error in
          if let error { continuation.resume(throwing: error) }
          else { continuation.resume(returning: results ?? []) }
      }
      store.execute(query)
    }
  }

  private func quantity(_ spec: HealthQuantitySpec) async throws -> [HealthDatum] {
    guard let type = HKObjectType.quantityType(forIdentifier: spec.identifier),
      Metric.all.contains(where: { $0.id == spec.key }) else { return [] }
    if spec.cumulative { return try await dailyTotals(spec, type) }
    let rows = try await samples(type, limit: 1500)
    return rows.compactMap { sample in
      guard let q = sample as? HKQuantitySample else { return nil }
      var key = spec.key
      if spec.identifier == .bloodGlucose {
        let meal = (q.metadata?[HKMetadataKeyBloodGlucoseMealTime] as? NSNumber)?.intValue
        if meal == HKBloodGlucoseMealTime.postprandial.rawValue { key = "PPG" }
        // Pre-meal is not necessarily fasting. Do not misclassify it as fasting or random glucose.
        else if meal != nil { return nil }
      }
      guard let metric = Metric.all.first(where: { $0.id == key }),
        q.quantity.is(compatibleWith: spec.sourceUnit) else { return nil }
      let value = q.quantity.doubleValue(for: spec.sourceUnit) * spec.factor
      guard value.isFinite else { return nil }
      return HealthDatum(id: "health-" + q.uuid.uuidString, key: key, unit: metric.unit, value: value, date: q.endDate)
    }
  }

  private func dailyTotals(_ spec: HealthQuantitySpec, _ type: HKQuantityType) async throws -> [HealthDatum] {
    guard let metric = Metric.all.first(where: { $0.id == spec.key }),
      let newest = try await samples(type, limit: 1).first else { return [] }
    let cal = Calendar.current
    let today = cal.startOfDay(for: Date())
    let end = cal.date(byAdding: .day, value: 1, to: today)!
    let yearAgo = cal.date(byAdding: .year, value: -1, to: end)!
    // When the latest record is older, still show its most recent daily total.
    let begin = min(yearAgo, cal.startOfDay(for: newest.endDate))
    let actualEnd = newest.endDate < yearAgo ? cal.date(byAdding: .day, value: 1, to: begin)! : end
    return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HealthDatum], Error>) in
      let query = HKStatisticsCollectionQuery(quantityType: type,
        quantitySamplePredicate: HKQuery.predicateForSamples(withStart: begin, end: actualEnd, options: []),
        options: .cumulativeSum, anchorDate: today, intervalComponents: DateComponents(day: 1))
      query.initialResultsHandler = { _, collection, error in
        if let error { continuation.resume(throwing: error); return }
        var rows: [HealthDatum] = []
        collection?.enumerateStatistics(from: begin, to: actualEnd) { stat, _ in
          guard stat.startDate < actualEnd, let quantity = stat.sumQuantity(),
            quantity.is(compatibleWith: spec.sourceUnit) else { return }
          let value = quantity.doubleValue(for: spec.sourceUnit) * spec.factor
          guard value.isFinite else { return }
          rows.append(.init(id: "health-day-\(spec.key)-\(stat.startDate.timeIntervalSince1970)",
                            key: spec.key, unit: metric.unit, value: value, date: stat.startDate, daily: true))
        }
        continuation.resume(returning: rows)
      }
      store.execute(query)
    }
  }

  private func sleepRows() async throws -> [HealthDatum] {
    guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
      let newest = try await samples(type, limit: 1).first else { return [] }
    let cal = Calendar.current
    let yearAgo = cal.date(byAdding: .year, value: -1, to: Date())!
    let begin = newest.endDate < yearAgo ? cal.date(byAdding: .day, value: -2, to: newest.endDate)! : yearAgo
    let raw = try await samples(type, predicate: HKQuery.predicateForSamples(withStart: begin, end: nil, options: []), limit: HKObjectQueryNoLimit)
    let asleep = Set([HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue, HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                      HKCategoryValueSleepAnalysis.asleepDeep.rawValue, HKCategoryValueSleepAnalysis.asleepREM.rawValue])
    // Calendar-day totals: split cross-midnight segments, then union overlapping sources.
    // Grouping solely by the sample's end date can misattribute nighttime measurements.
    struct Segment { let interval: DateInterval; let category: Int }
    var grouped: [Date: [Segment]] = [:]
    for case let sample as HKCategorySample in raw where asleep.contains(sample.value) && sample.endDate > sample.startDate {
      var cursor = sample.startDate
      while cursor < sample.endDate {
        let day = cal.startOfDay(for: cursor)
        guard let next = cal.date(byAdding: .day, value: 1, to: day), next > cursor else { break }
        let stop = min(sample.endDate, next)
        grouped[day, default: []].append(.init(interval: DateInterval(start: cursor, end: stop), category: sample.value))
        cursor = stop
      }
    }
    var output: [HealthDatum] = []
    for (day, segments) in grouped {
      for (key, subset, divisor) in [
        ("sleep", segments, 3600.0),
        ("deep", segments.filter { $0.category == HKCategoryValueSleepAnalysis.asleepDeep.rawValue }, 60.0),
        ("REM", segments.filter { $0.category == HKCategoryValueSleepAnalysis.asleepREM.rawValue }, 60.0)
      ] {
        guard !subset.isEmpty, let metric = Metric.all.first(where: { $0.id == key }) else { continue }
        let value = Self.unionDuration(subset.map(\.interval)) / divisor
        guard value > 0 else { continue }
        output.append(.init(id: "health-sleep-\(key)-\(day.timeIntervalSince1970)", key: key, unit: metric.unit, value: value, date: day, daily: true))
      }
    }
    return output
  }

  /// The same minute from overlapping sources is counted once.
  nonisolated static func unionDuration(_ intervals: [DateInterval]) -> TimeInterval {
    var total: TimeInterval = 0
    var active: DateInterval?
    for next in intervals.sorted(by: { $0.start < $1.start }) {
      if let current = active {
        if next.start <= current.end {
          active = DateInterval(start: current.start, end: max(current.end, next.end))
        } else { total += current.duration; active = next }
      } else { active = next }
    }
    return total + (active?.duration ?? 0)
  }
}
