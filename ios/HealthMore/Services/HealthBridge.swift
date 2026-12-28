import Foundation
import HealthKit
import SwiftUI

/// HealthKit samples never enter the editable SwiftData store or its export/backup pipeline.
enum HealthMealContext: String, CaseIterable, Sendable {
  case unspecified
  case fasting
  case beforeMeal = "before_meal"
  case afterMeal = "after_meal"
  var label: String {
    switch self {
    case .unspecified: return tr("未标记", "未標記", "Not specified")
    case .fasting: return tr("空腹", "空腹", "Fasting")
    case .beforeMeal: return tr("餐前", "餐前", "Before meal")
    case .afterMeal: return tr("餐后", "餐後", "After meal")
    }
  }
}
func canonicalMetricID(_ key: String) -> String {
  ["FPG", "PPG"].contains(key) ? "GLU" : key
}
func effectiveMealContext(for key: String, explicit: String?) -> HealthMealContext? {
  if let explicit, let context = HealthMealContext(rawValue: explicit) { return context }
  switch key {
  case "FPG": return .fasting
  case "PPG": return .afterMeal
  default: return nil
  }
}
struct HealthDatum: Identifiable, Sendable {
  let id, key, unit: String
  let value: Double
  let date: Date
  var daily = false
  var mealContext: HealthMealContext? = nil
}

struct DisplayReading: Identifiable {
  let id, key, unit: String
  let raw, value: Double
  let date: Date
  let note: String
  let mealContext: HealthMealContext?
  let manual: Reading?
  let daily: Bool

  init(_ row: Reading) {
    id = "local-" + row.id.uuidString
    key = canonicalMetricID(row.key); unit = row.unit; raw = row.raw; value = row.value; date = row.date
    note = row.note; mealContext = effectiveMealContext(for: row.key, explicit: row.mealContext)
    manual = row; daily = false
  }

  init(_ row: HealthDatum) {
    id = row.id; key = row.key; unit = row.unit; raw = row.value; value = row.value
    date = row.date
    note = ""; mealContext = row.mealContext
    manual = nil; daily = row.daily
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
  @Published private(set) var refreshVersion = 0
  @Published private var detailSnapshot: DetailSnapshot?
  private var detailRequest = UUID()
  private var requestedRead = false
  private var enabled = false
  private var refreshRequest = UUID()
  private struct DetailSnapshot {
    var key: String
    var start, end: Date
    var rows: [HealthDatum] = []
    var loading = false
    var complete = false
  }
  // The local-only mode must not instantiate a HealthKit store. Only a guarded
  // authorization request or an enabled query accesses this lazy property.
  private lazy var store = HKHealthStore()
  private let test = ProcessInfo.processInfo.arguments.contains("-uiTest")
  private let mock = ProcessInfo.processInfo.arguments.contains("-uiHealthMock")
  private let mockEmpty = ProcessInfo.processInfo.arguments.contains("-uiHealthEmpty")
  private let mockFail = ProcessInfo.processInfo.arguments.contains("-uiHealthFailure")
  var available: Bool { mock || mockEmpty || mockFail || (!test && HKHealthStore.isHealthDataAvailable()) }

  private lazy var specs: [HealthQuantitySpec] = {
    var items: [HealthQuantitySpec] = [
      .init("height", .height, .meterUnit(with: .centi)),
      .init("weight", .bodyMass, .gramUnit(with: .kilo)),
      .init("BMI", .bodyMassIndex, .count()),
      .init("fat", .bodyFatPercentage, .percent(), factor: 100),
      .init("waist", .waistCircumference, .meterUnit(with: .centi)),
      .init("lean", .leanBodyMass, .gramUnit(with: .kilo)),
      .init("wristTemp", .appleSleepingWristTemperature, .degreeCelsius()),
      .init("basalTemp", .basalBodyTemperature, .degreeCelsius()),
      .init("EDA", .electrodermalActivity, .siemenUnit(with: .micro)),
      .init("HR", .heartRate, .count().unitDivided(by: .minute())),
      .init("RHR", .restingHeartRate, .count().unitDivided(by: .minute())),
      .init("SBP", .bloodPressureSystolic, .millimeterOfMercury()),
      .init("DBP", .bloodPressureDiastolic, .millimeterOfMercury()),
      .init("temp", .bodyTemperature, .degreeCelsius()),
      .init("SpO2", .oxygenSaturation, .percent(), factor: 100),
      .init("RR", .respiratoryRate, .count().unitDivided(by: .minute())),
      .init("HRV_SDNN", .heartRateVariabilitySDNN, .secondUnit(with: .milli)),
      .init("HRRecovery", .heartRateRecoveryOneMinute, .count().unitDivided(by: .minute())),
      .init("walkingHR", .walkingHeartRateAverage, .count().unitDivided(by: .minute())),
      .init("VO2max", .vo2Max, .literUnit(with: .milli).unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))),
      .init("AFibBurden", .atrialFibrillationBurden, .percent(), factor: 100),
      .init("peripheralPerfusion", .peripheralPerfusionIndex, .percent(), factor: 100),
      .init("GLU", .bloodGlucose, .moleUnit(with: .milli, molarMass: HKUnitMolarMassBloodGlucose).unitDivided(by: .liter())),
      .init("FVC", .forcedVitalCapacity, .liter()),
      .init("FEV1", .forcedExpiratoryVolume1, .liter()),
      .init("PEF", .peakExpiratoryFlowRate, .liter().unitDivided(by: .minute())),
      .init("bloodAlcohol", .bloodAlcoholContent, .percent(), factor: 100),
      .init("environmentAudio", .environmentalAudioExposure, .decibelAWeightedSoundPressureLevel()),
      .init("headphoneAudio", .headphoneAudioExposure, .decibelAWeightedSoundPressureLevel()),
      .init("soundReduction", .environmentalSoundReduction, .decibelAWeightedSoundPressureLevel()),
      .init("uvIndex", .uvExposure, .count()),
      .init("waterTemp", .waterTemperature, .degreeCelsius()),
      .init("underwaterDepth", .underwaterDepth, .meter()),
      .init("physicalEffort", .physicalEffort, .kilocalorie().unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .hour()))),
      .init("walkingSpeed", .walkingSpeed, .meter().unitDivided(by: .second())),
      .init("walkingStepLength", .walkingStepLength, .meterUnit(with: .centi)),
      .init("walkingAsymmetry", .walkingAsymmetryPercentage, .percent(), factor: 100),
      .init("walkingDoubleSupport", .walkingDoubleSupportPercentage, .percent(), factor: 100),
      .init("walkingSteadiness", .appleWalkingSteadiness, .percent(), factor: 100),
      .init("stairAscentSpeed", .stairAscentSpeed, .meter().unitDivided(by: .second())),
      .init("stairDescentSpeed", .stairDescentSpeed, .meter().unitDivided(by: .second())),
      .init("runningStrideLength", .runningStrideLength, .meterUnit(with: .centi)),
      .init("groundContactTime", .runningGroundContactTime, .secondUnit(with: .milli)),
      .init("verticalOscillation", .runningVerticalOscillation, .meterUnit(with: .centi)),
      .init("sixMinuteWalkDistance", .sixMinuteWalkTestDistance, .meter()),
      .init("cyclingSpeed", .cyclingSpeed, .meter().unitDivided(by: .second())),
      .init("cyclingCadence", .cyclingCadence, .count().unitDivided(by: .minute())),
      .init("cyclingPower", .cyclingPower, .watt()),
      .init("cyclingFTP", .cyclingFunctionalThresholdPower, .watt()),
      .init("runningSpeed", .runningSpeed, .meter().unitDivided(by: .second())),
      .init("runningPower", .runningPower, .watt()),
      .init("steps", .stepCount, .count(), cumulative: true),
      .init("distance", .distanceWalkingRunning, .meterUnit(with: .kilo), cumulative: true),
      .init("energy", .activeEnergyBurned, .kilocalorie(), cumulative: true),
      .init("exercise", .appleExerciseTime, .minute(), cumulative: true),
      .init("basalEnergy", .basalEnergyBurned, .kilocalorie(), cumulative: true),
      .init("standTime", .appleStandTime, .minute(), cumulative: true),
      .init("moveTime", .appleMoveTime, .minute(), cumulative: true),
      .init("floors", .flightsClimbed, .count(), cumulative: true),
      .init("cyclingDistance", .distanceCycling, .meterUnit(with: .kilo), cumulative: true),
      .init("swimmingDistance", .distanceSwimming, .meterUnit(with: .kilo), cumulative: true),
      .init("wheelchairDistance", .distanceWheelchair, .meterUnit(with: .kilo), cumulative: true),
      .init("downhillDistance", .distanceDownhillSnowSports, .meterUnit(with: .kilo), cumulative: true),
      .init("swimmingStrokes", .swimmingStrokeCount, .count(), cumulative: true),
      .init("wheelchairPushes", .pushCount, .count(), cumulative: true),
      .init("daylight", .timeInDaylight, .minute(), cumulative: true),
      .init("fallenCount", .numberOfTimesFallen, .count(), cumulative: true),
      .init("inhalerUsage", .inhalerUsage, .count(), cumulative: true),
      .init("insulinDelivery", .insulinDelivery, .internationalUnit(), cumulative: true),
      .init("alcoholBeverages", .numberOfAlcoholicBeverages, .count(), cumulative: true),
      .init("nikeFuel", .nikeFuel, .count(), cumulative: true),
      .init("dietaryCarbs", .dietaryCarbohydrates, .gram(), cumulative: true),
      .init("dietaryProtein", .dietaryProtein, .gram(), cumulative: true),
      .init("dietaryFat", .dietaryFatTotal, .gram(), cumulative: true),
      .init("dietaryFiber", .dietaryFiber, .gram(), cumulative: true),
      .init("dietarySugar", .dietarySugar, .gram(), cumulative: true),
      .init("dietarySaturatedFat", .dietaryFatSaturated, .gram(), cumulative: true),
      .init("dietaryMonoFat", .dietaryFatMonounsaturated, .gram(), cumulative: true),
      .init("dietaryPolyFat", .dietaryFatPolyunsaturated, .gram(), cumulative: true),
      .init("dietaryCholesterol", .dietaryCholesterol, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryCaffeine", .dietaryCaffeine, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryCalcium", .dietaryCalcium, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryChloride", .dietaryChloride, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryCopper", .dietaryCopper, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryIron", .dietaryIron, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryMagnesium", .dietaryMagnesium, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryManganese", .dietaryManganese, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryPhosphorus", .dietaryPhosphorus, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryPotassium", .dietaryPotassium, .gramUnit(with: .milli), cumulative: true),
      .init("dietarySodium", .dietarySodium, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryZinc", .dietaryZinc, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryNiacin", .dietaryNiacin, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryPantothenicAcid", .dietaryPantothenicAcid, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryRiboflavin", .dietaryRiboflavin, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryThiamin", .dietaryThiamin, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryVitaminB6", .dietaryVitaminB6, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryVitaminC", .dietaryVitaminC, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryVitaminE", .dietaryVitaminE, .gramUnit(with: .milli), cumulative: true),
      .init("dietaryBiotin", .dietaryBiotin, .gramUnit(with: .micro), cumulative: true),
      .init("dietaryChromium", .dietaryChromium, .gramUnit(with: .micro), cumulative: true),
      .init("dietaryFolate", .dietaryFolate, .gramUnit(with: .micro), cumulative: true),
      .init("dietaryIodine", .dietaryIodine, .gramUnit(with: .micro), cumulative: true),
      .init("dietaryMolybdenum", .dietaryMolybdenum, .gramUnit(with: .micro), cumulative: true),
      .init("dietarySelenium", .dietarySelenium, .gramUnit(with: .micro), cumulative: true),
      .init("dietaryVitaminA", .dietaryVitaminA, .gramUnit(with: .micro), cumulative: true),
      .init("dietaryVitaminB12", .dietaryVitaminB12, .gramUnit(with: .micro), cumulative: true),
      .init("dietaryVitaminD", .dietaryVitaminD, .gramUnit(with: .micro), cumulative: true),
      .init("dietaryVitaminK", .dietaryVitaminK, .gramUnit(with: .micro), cumulative: true),
      .init("dietaryWater", .dietaryWater, .literUnit(with: .milli), cumulative: true),
      .init("dietaryEnergy", .dietaryEnergyConsumed, .kilocalorie(), cumulative: true),
    ]
    if #available(iOS 18.0, *) {
      items += [
        .init("rowingDistance", .distanceRowing, .meterUnit(with: .kilo), cumulative: true),
        .init("skiingDistance", .distanceCrossCountrySkiing, .meterUnit(with: .kilo), cumulative: true),
        .init("skatingDistance", .distanceSkatingSports, .meterUnit(with: .kilo), cumulative: true),
        .init("paddleDistance", .distancePaddleSports, .meterUnit(with: .kilo), cumulative: true),
        .init("rowingSpeed", .rowingSpeed, .meter().unitDivided(by: .second())),
        .init("crossCountrySkiingSpeed", .crossCountrySkiingSpeed, .meter().unitDivided(by: .second())),
        .init("paddleSpeed", .paddleSportsSpeed, .meter().unitDivided(by: .second())),
        .init("workoutEffort", .workoutEffortScore, HKUnit(from: "appleEffortScore")),
        .init("estimatedWorkoutEffort", .estimatedWorkoutEffortScore, HKUnit(from: "appleEffortScore")),
        .init("sleepBreathingDisturbances", .appleSleepingBreathingDisturbances, .count()),
      ]
    }
    if #available(iOS 27.0, *) {
      items += [
        .init("HRV_RMSSD", .heartRateVariabilityRMSSD, .secondUnit(with: .milli)),
      ]
    }
    if #available(iOS 27.3, *) {
      items += [
        .init("hip", .hipCircumference, .meterUnit(with: .centi)),
      ]
    }
    return items
  }()

  private var readTypes: Set<HKObjectType> {
    var types = Set<HKObjectType>(specs.compactMap { HKObjectType.quantityType(forIdentifier: $0.identifier) })
    for id: HKCategoryTypeIdentifier in [.sleepAnalysis, .mindfulSession, .appleStandHour, .handwashingEvent, .toothbrushingEvent] {
      if let type = HKObjectType.categoryType(forIdentifier: id) { types.insert(type) }
    }
    types.insert(HKObjectType.workoutType())
    return types
  }

  var supportedTypeIDs: Set<String> { Set(readTypes.map(\.identifier)) }
  private(set) lazy var supportedMetricIDs: Set<String> = {
    var keys = Set(specs.filter { HKObjectType.quantityType(forIdentifier: $0.identifier) != nil }.map(\.key))
    if HKObjectType.categoryType(forIdentifier: .sleepAnalysis) != nil {
      keys.formUnion(["sleep", "inBed", "coreSleep", "awakeSleep", "deep", "REM"])
    }
    for (id, key) in [(HKCategoryTypeIdentifier.mindfulSession, "mindfulness"),
                      (.appleStandHour, "standHours"), (.handwashingEvent, "handwashingDuration"),
                      (.toothbrushingEvent, "toothbrushingDuration")] {
      if HKObjectType.categoryType(forIdentifier: id) != nil { keys.insert(key) }
    }
    keys.insert("workoutDuration")
    return keys
  }()
  static let priorTypeIDs: Set<String> = Set([
    "Height", "BodyMass", "BodyMassIndex", "BodyFatPercentage", "WaistCircumference", "LeanBodyMass",
    "HeartRate", "RestingHeartRate", "BloodPressureSystolic", "BloodPressureDiastolic", "BodyTemperature",
    "OxygenSaturation", "RespiratoryRate", "StepCount", "DistanceWalkingRunning", "ActiveEnergyBurned",
    "AppleExerciseTime", "BloodGlucose", "ForcedVitalCapacity", "ForcedExpiratoryVolume1", "PeakExpiratoryFlowRate"
  ].map { "HKQuantityTypeIdentifier" + $0 }).union(["HKCategoryTypeIdentifierSleepAnalysis"])

  /// True means the system authorization request was presented/completed, never that reading was granted.
  func request(identifiers: Set<String>? = nil) async -> Bool {
    guard available, enabled else { return false }
    if mock || mockEmpty { return true }
    if mockFail { failed = true; return false }
    do {
      let types = identifiers.map { selection in readTypes.filter { selection.contains($0.identifier) } } ?? readTypes
      guard !types.isEmpty else { return true }
      try await store.requestAuthorization(toShare: [], read: types)
      return enabled
    } catch {
      failed = true
      return false
    }
  }

  func setEnabled(_ value: Bool) {
    enabled = value
    if !value { clear() }
  }
  func clear() {
    refreshRequest = UUID()
    detailRequest = UUID()
    values = []; failed = false; detailSnapshot = nil; requestedRead = false; loading = false
    refreshVersion += 1
  }

  func refresh() async {
    guard available, enabled, !loading else { return }
    let token = UUID()
    refreshRequest = token
    requestedRead = true
    loading = true
    failed = false
    // Invalidate detail cache after any permission/data refresh; a selected view can reload its period.
    defer {
      if token == refreshRequest {
        loading = false
        detailRequest = UUID()
        detailSnapshot = nil
        refreshVersion += 1
      }
    }
    if mockFail { values = []; failed = true; return }
    if mockEmpty { values = []; return }
    if mock {
      values = [
        .init(id: "test-health-weight", key: "weight", unit: "kg", value: 68.2, date: Date().addingTimeInterval(-3600)),
        .init(id: "test-health-steps", key: "steps", unit: "steps", value: 7342, date: Calendar.current.startOfDay(for: Date()), daily: true),
        .init(id: "test-health-hrv", key: "HRV_SDNN", unit: "ms", value: 42.5, date: Date().addingTimeInterval(-1800)),
        .init(id: "test-health-water", key: "dietaryWater", unit: "mL", value: 1250, date: Calendar.current.startOfDay(for: Date()), daily: true),
        .init(id: "test-health-glucose-old", key: "GLU", unit: "mmol/L", value: 6.8, date: Date().addingTimeInterval(-86400 * 30)),
        .init(id: "test-health-glucose-latest", key: "GLU", unit: "mmol/L", value: 4.7, date: Date().addingTimeInterval(-1200), mealContext: .beforeMeal)
      ]
      return
    }
    // Keep the roughly 120 supported types bounded instead of flooding the store all at once.
    var allRows: [HealthDatum] = []
    var hadError = false
    for offset in stride(from: 0, to: specs.count, by: 8) {
      guard enabled, token == refreshRequest, !Task.isCancelled else { return }
      let batch = Array(specs[offset..<min(offset + 8, specs.count)])
      let chunk = await withTaskGroup(of: (rows: [HealthDatum], failed: Bool).self) { group in
        for spec in batch {
          group.addTask { @MainActor in
            do { return (try await self.quantity(spec), false) }
            catch { return ([], !Self.isUnavailableAccess(error)) }
          }
        }
        var rows: [HealthDatum] = []
        var errors = false
        for await outcome in group {
          rows.append(contentsOf: outcome.rows)
          errors = errors || outcome.failed
        }
        return (rows, errors)
      }
      allRows.append(contentsOf: chunk.0)
      hadError = hadError || chunk.1
    }
    guard enabled, token == refreshRequest, !Task.isCancelled else { return }
    let categoryResults = await withTaskGroup(of: (rows: [HealthDatum], failed: Bool).self) { group in
      group.addTask { @MainActor in
        do { return (try await self.sleepRows(), false) }
        catch { return ([], !Self.isUnavailableAccess(error)) }
      }
      for (id, key) in [(HKCategoryTypeIdentifier.mindfulSession, "mindfulness"), (.handwashingEvent, "handwashingDuration"), (.toothbrushingEvent, "toothbrushingDuration")] {
        group.addTask { @MainActor in
          do { return (try await self.durationRows(id, key: key), false) }
          catch { return ([], !Self.isUnavailableAccess(error)) }
        }
      }
      group.addTask { @MainActor in
        do { return (try await self.standHourRows(), false) }
        catch { return ([], !Self.isUnavailableAccess(error)) }
      }
      group.addTask { @MainActor in
        do { return (try await self.workoutRows(), false) }
        catch { return ([], !Self.isUnavailableAccess(error)) }
      }
      var rows: [HealthDatum] = []
      var failed = false
      for await outcome in group { rows.append(contentsOf: outcome.rows); failed = failed || outcome.failed }
      return (rows, failed)
    }
    guard enabled, token == refreshRequest, !Task.isCancelled else { return }
    allRows.append(contentsOf: categoryResults.0)
    hadError = hadError || categoryResults.1
    var ids = Set<String>()
    values = allRows.filter { ids.insert($0.id).inserted }.sorted { $0.date > $1.date }
    failed = hadError
  }

  nonisolated private static func isUnavailableAccess(_ error: Error) -> Bool {
    let e = error as NSError
    guard e.domain == HKErrorDomain, let code = HKError.Code(rawValue: e.code) else { return false }
    return code == .errorAuthorizationDenied || code == .errorAuthorizationNotDetermined || code == .errorNoData
  }

  private func samples(_ type: HKSampleType, predicate: NSPredicate? = nil, limit: Int) async throws -> [HKSample] {
    guard enabled else { throw CancellationError() }
    return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKSample], Error>) in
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
    // Overview needs only recent data and sparklines; full selected detail periods load on demand.
    return try await discreteRows(spec, type: type, predicate: nil, limit: 60)
  }

  private func discreteRows(_ spec: HealthQuantitySpec, type: HKQuantityType, predicate: NSPredicate?, limit: Int) async throws -> [HealthDatum] {
    // Capture only value metadata before entering the HealthKit callback. Conversion runs on its queue.
    guard enabled else { throw CancellationError() }
    let units = Dictionary(uniqueKeysWithValues: Metric.all.map { ($0.id, $0.unit) })
    return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HealthDatum], Error>) in
      let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: limit,
        sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { _, samples, error in
        if let error { continuation.resume(throwing: error); return }
        let rows: [HealthDatum] = (samples ?? []).compactMap { sample in
          guard let q = sample as? HKQuantitySample else { return nil }
          if spec.identifier == .bloodGlucose { return Self.glucoseDatum(q) }
          let key = spec.key
          guard let unit = units[key], q.quantity.is(compatibleWith: spec.sourceUnit) else { return nil }
          let value = q.quantity.doubleValue(for: spec.sourceUnit) * spec.factor
          guard value.isFinite else { return nil }
          return HealthDatum(id: "health-" + q.uuid.uuidString, key: key, unit: unit, value: value, date: q.endDate)
        }
        continuation.resume(returning: rows)
      }
      store.execute(query)
    }
  }

  /// One system blood glucose series. Meal metadata is contextual only, never a second record or another metric.
  nonisolated static func glucoseDatum(_ sample: HKQuantitySample) -> HealthDatum? {
    let unit = HKUnit.moleUnit(with: .milli, molarMass: HKUnitMolarMassBloodGlucose).unitDivided(by: .liter())
    guard sample.quantity.is(compatibleWith: unit) else { return nil }
    let value = sample.quantity.doubleValue(for: unit)
    guard value.isFinite else { return nil }
    let meal = (sample.metadata?[HKMetadataKeyBloodGlucoseMealTime] as? NSNumber)?.intValue
    let context: HealthMealContext?
    switch meal {
    case HKBloodGlucoseMealTime.preprandial.rawValue: context = .beforeMeal
    case HKBloodGlucoseMealTime.postprandial.rawValue: context = .afterMeal
    default: context = nil
    }
    return .init(id: "health-" + sample.uuid.uuidString, key: "GLU", unit: "mmol/L", value: value,
                 date: sample.endDate, mealContext: context)
  }

  private func detailSpec(_ key: String) -> HealthQuantitySpec? {
    return specs.first { $0.key == key }
  }

  func detailValues(for key: String) -> [HealthDatum] {
    var ids = Set<String>()
    let snapshot = detailSnapshot?.key == key ? detailSnapshot : nil
    let detailed = snapshot?.rows ?? []
    let overview = values.filter { datum in
      guard datum.key == key else { return false }
      // A completed interval is authoritative, including after a record is removed in Health.
      if let snapshot, snapshot.complete, datum.date >= snapshot.start, datum.date < snapshot.end { return false }
      return true
    }
    return (detailed + overview).filter { ids.insert($0.id).inserted }.sorted { $0.date > $1.date }
  }
  func detailLoading(for key: String) -> Bool {
    detailSnapshot?.key == key && detailSnapshot?.loading == true
  }
  func detailCoverageComplete(for key: String, from start: Date? = nil, to end: Date? = nil) -> Bool {
    guard enabled, requestedRead, available, !mock, !mockEmpty else { return true }
    guard supportedMetricIDs.contains(key) else { return true }
    guard let snapshot = detailSnapshot, snapshot.key == key, snapshot.complete else { return false }
    if let start, let end { return snapshot.start == start && snapshot.end == end }
    return true
  }

  /// Complete raw data for the requested chart interval, loaded lazily for one metric only.
  /// The overview cap is never used to calculate a complete period summary.
  func loadDetailHistory(key: String, from start: Date, to end: Date) async {
    guard enabled, requestedRead, available, !mock, !mockEmpty, !mockFail, start < end else { return }
    guard end.timeIntervalSince(start) <= 370 * 86400 else { return }
    if let snapshot = detailSnapshot, snapshot.key == key, snapshot.start == start, snapshot.end == end, snapshot.complete { return }
    let spec = detailSpec(key)
    guard supportedMetricIDs.contains(key) else { return }
    let token = UUID()
    detailRequest = token
    detailSnapshot = DetailSnapshot(key: key, start: start, end: end, loading: true)
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
    do {
      var rows: [HealthDatum] = []
      if key == "workoutDuration" {
        rows = try await workoutRows(predicate: predicate, limit: HKObjectQueryNoLimit)
      } else if let spec, let type = HKObjectType.quantityType(forIdentifier: spec.identifier) {
        rows = spec.cumulative
          ? try await dailyTotals(spec, type, interval: start..<end)
          : try await discreteRows(spec, type: type, predicate: predicate, limit: HKObjectQueryNoLimit)
      } else if ["sleep", "inBed", "coreSleep", "awakeSleep", "deep", "REM"].contains(key) {
        rows = try await sleepRows(interval: start..<end)
      } else if key == "standHours" {
        rows = try await standHourRows(interval: start..<end)
      } else if let identifier = ["mindfulness": HKCategoryTypeIdentifier.mindfulSession,
                                  "handwashingDuration": .handwashingEvent,
                                  "toothbrushingDuration": .toothbrushingEvent][key] {
        rows = try await durationRows(identifier, key: key, interval: start..<end)
      }
      guard !Task.isCancelled, token == detailRequest else { return }
      detailSnapshot = DetailSnapshot(key: key, start: start, end: end,
        rows: rows.filter { $0.key == key && $0.date >= start && $0.date < end }, loading: false, complete: true)
    } catch {
      guard !Task.isCancelled, token == detailRequest else { return }
      // Access not provided and no data are indistinguishable; no synthetic data is inserted.
      detailSnapshot = DetailSnapshot(key: key, start: start, end: end, loading: false,
        complete: Self.isUnavailableAccess(error))
    }
  }

  private func dailyTotals(_ spec: HealthQuantitySpec, _ type: HKQuantityType, interval: Range<Date>? = nil) async throws -> [HealthDatum] {
    guard let metric = Metric.all.first(where: { $0.id == spec.key }) else { return [] }
    let cal = Calendar.current
    let today = cal.startOfDay(for: Date())
    let begin: Date, actualEnd: Date
    if let interval {
      begin = interval.lowerBound
      actualEnd = interval.upperBound
    } else {
      guard let newest = try await samples(type, limit: 1).first else { return [] }
      let end = cal.date(byAdding: .day, value: 1, to: today)!
      let yearAgo = cal.date(byAdding: .year, value: -1, to: end)!
      // When the latest record is older, still show its most recent complete daily total.
      begin = min(yearAgo, cal.startOfDay(for: newest.endDate))
      actualEnd = newest.endDate < yearAgo ? cal.date(byAdding: .day, value: 1, to: begin)! : end
    }
    guard enabled else { throw CancellationError() }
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

  private func sleepRows(interval: Range<Date>? = nil) async throws -> [HealthDatum] {
    guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return [] }
    let cal = Calendar.current
    let raw = try await categoryHistory(type, interval: interval)
    let asleep = Set([HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue, HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                      HKCategoryValueSleepAnalysis.asleepDeep.rawValue, HKCategoryValueSleepAnalysis.asleepREM.rawValue])
    // Calendar-day totals: split cross-midnight segments, then union overlapping sources.
    // Grouping solely by the sample's end date can misattribute nighttime measurements.
    struct Segment { let interval: DateInterval; let category: Int }
    var grouped: [Date: [Segment]] = [:]
    for sample in raw where sample.endDate > sample.startDate {
      var cursor = max(sample.startDate, interval?.lowerBound ?? sample.startDate)
      let clippedEnd = min(sample.endDate, interval?.upperBound ?? sample.endDate)
      while cursor < clippedEnd {
        let day = cal.startOfDay(for: cursor)
        guard let next = cal.date(byAdding: .day, value: 1, to: day), next > cursor else { break }
        let stop = min(clippedEnd, next)
        grouped[day, default: []].append(.init(interval: DateInterval(start: cursor, end: stop), category: sample.value))
        cursor = stop
      }
    }
    var output: [HealthDatum] = []
    for (day, segments) in grouped {
      for (key, subset, divisor) in [
        ("sleep", segments.filter { asleep.contains($0.category) }, 3600.0),
        ("inBed", segments.filter { $0.category == HKCategoryValueSleepAnalysis.inBed.rawValue }, 60.0),
        ("coreSleep", segments.filter { $0.category == HKCategoryValueSleepAnalysis.asleepCore.rawValue }, 60.0),
        ("awakeSleep", segments.filter { $0.category == HKCategoryValueSleepAnalysis.awake.rawValue }, 60.0),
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

  private func categoryHistory(_ type: HKCategoryType, interval: Range<Date>? = nil) async throws -> [HKCategorySample] {
    let bounds: Range<Date>
    if let interval {
      bounds = interval
    } else {
      guard let newest = try await samples(type, limit: 1).first else { return [] }
      let cal = Calendar.current
      let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))!
      let yearAgo = cal.date(byAdding: .year, value: -1, to: end)!
      let start = newest.endDate < yearAgo ? cal.startOfDay(for: cal.date(byAdding: .day, value: -2, to: newest.endDate)!) : yearAgo
      bounds = start..<end
    }
    return try await samples(type, predicate: HKQuery.predicateForSamples(withStart: bounds.lowerBound, end: bounds.upperBound, options: []), limit: HKObjectQueryNoLimit).compactMap { $0 as? HKCategorySample }
  }

  private func durationRows(_ id: HKCategoryTypeIdentifier, key: String, interval: Range<Date>? = nil) async throws -> [HealthDatum] {
    guard let type = HKObjectType.categoryType(forIdentifier: id),
      let metric = Metric.all.first(where: { $0.id == key }) else { return [] }
    let raw = try await categoryHistory(type, interval: interval)
    let grouped = Self.splitByDay(raw.compactMap { sample in
      let start = max(sample.startDate, interval?.lowerBound ?? sample.startDate)
      let end = min(sample.endDate, interval?.upperBound ?? sample.endDate)
      return end > start ? DateInterval(start: start, end: end) : nil
    })
    return grouped.compactMap { day, intervals in
      let minutes = Self.unionDuration(intervals) / 60
      guard minutes > 0 else { return nil }
      return .init(id: "health-time-\(key)-\(day.timeIntervalSince1970)", key: key, unit: metric.unit, value: minutes, date: day, daily: true)
    }
  }

  private func standHourRows(interval: Range<Date>? = nil) async throws -> [HealthDatum] {
    guard let type = HKObjectType.categoryType(forIdentifier: .appleStandHour) else { return [] }
    let cal = Calendar.current
    let raw = try await categoryHistory(type, interval: interval)
    var days: [Date: Set<Date>] = [:]
    for row in raw where row.value == HKCategoryValueAppleStandHour.stood.rawValue {
      guard let hour = cal.dateInterval(of: .hour, for: row.startDate)?.start else { continue }
      days[cal.startOfDay(for: hour), default: []].insert(hour)
    }
    return days.map { day, hours in
      .init(id: "health-stand-hours-\(day.timeIntervalSince1970)", key: "standHours", unit: "h", value: Double(hours.count), date: day, daily: true)
    }
  }

  private func workoutRows(predicate: NSPredicate? = nil, limit: Int = 60) async throws -> [HealthDatum] {
    // Use Apple's recorded workout duration (which can exclude paused time), not guessed time intervals.
    let raw = try await samples(HKObjectType.workoutType(), predicate: predicate, limit: limit)
    return raw.compactMap { sample in
      guard let workout = sample as? HKWorkout, workout.duration.isFinite, workout.duration > 0 else { return nil }
      return .init(id: "health-workout-\(workout.uuid.uuidString)", key: "workoutDuration", unit: "min",
                   value: workout.duration / 60, date: workout.endDate)
    }
  }

  nonisolated static func splitByDay(_ intervals: [DateInterval], calendar cal: Calendar = .current) -> [Date: [DateInterval]] {
    var grouped: [Date: [DateInterval]] = [:]
    for interval in intervals where interval.duration > 0 {
      var cursor = interval.start
      while cursor < interval.end {
        let day = cal.startOfDay(for: cursor)
        guard let next = cal.date(byAdding: .day, value: 1, to: day), next > cursor else { break }
        let stop = min(next, interval.end)
        grouped[day, default: []].append(.init(start: cursor, end: stop))
        cursor = stop
      }
    }
    return grouped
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
