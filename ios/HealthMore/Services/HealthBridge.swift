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
  var secondary: Double? = nil
  var daily = false
  var mealContext: HealthMealContext? = nil
}

/// A failed read is not authoritative evidence of deletion. Never preserve
/// old values after a successful empty result, explicit denial or disconnect.
struct HealthRefreshPiece:Sendable {
  enum Status:Sendable {case updated,unavailable,temporaryFailure}
  let keys:Set<String>
  let rows:[HealthDatum]
  let status:Status
}
struct HealthRefreshMerge:Sendable {
  let rows:[HealthDatum]
  let knownReadable:Set<String>
  let stale:Set<String>
  let failed:Bool
  static func apply(previous:[HealthDatum],known:Set<String>,pieces:[HealthRefreshPiece])->Self {
    var result:[HealthDatum]=[]
    var readable=known.intersection(pieces.reduce(into:Set<String>()){$0.formUnion($1.keys)})
    var stale=Set<String>(),failed=false
    for piece in pieces {
      switch piece.status {
      case .updated:
        let rows=piece.rows.filter{piece.keys.contains($0.key)}
        result += rows;readable.formUnion(rows.map(\.key))
      case .unavailable:
        readable.subtract(piece.keys)
      case .temporaryFailure:
        let kept=previous.filter{piece.keys.contains($0.key)}
        result += kept;stale.formUnion(kept.map(\.key));failed=true
      }
    }
    var ids=Set<String>()
    return .init(rows:result.filter{ids.insert($0.id).inserted}.sorted{$0.date == $1.date ? $0.id<$1.id:$0.date>$1.date},knownReadable:readable,stale:stale,failed:failed)
  }
}

struct DisplayReading: Identifiable {
  let id, key, unit: String
  let raw, value: Double
  let secondary: Double?
  let date: Date
  let note: String
  let mealContext: HealthMealContext?
  let manual: Reading?
  let daily: Bool

  init(_ row: Reading) {
    id = "local-" + row.id.uuidString
    key = canonicalMetricID(row.key); unit = row.unit; raw = row.raw; value = row.value; date = row.date
    note = row.note; mealContext = effectiveMealContext(for: row.key, explicit: row.mealContext)
    secondary = row.secondary
    manual = row; daily = false
  }

  init(_ row: HealthDatum) {
    id = row.id; key = row.key; unit = row.unit; raw = row.value; value = row.value
    date = row.date
    note = ""; mealContext = row.mealContext
    secondary = row.secondary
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
  @Published private(set) var knownReadableMetricIDs=Set<String>()
  @Published private(set) var staleMetricIDs=Set<String>()
  var hasReadableHistory:Bool {!values.isEmpty || !knownReadableMetricIDs.isEmpty}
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
  #if DEBUG && targetEnvironment(simulator)
  private let mockTransient=ProcessInfo.processInfo.arguments.contains("-uiHealthTransientRefresh")
  private var mockRefreshCount=0
  #endif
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
    for (key, type) in correlationTypes where HKObjectType.correlationType(forIdentifier: type) != nil {
      keys.insert(key)
    }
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
    values = []; knownReadableMetricIDs=[]; staleMetricIDs=[]; failed = false; detailSnapshot = nil; requestedRead = false; loading = false
    #if DEBUG && targetEnvironment(simulator)
    mockRefreshCount=0
    #endif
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
        if let snapshot=detailSnapshot, staleMetricIDs.contains(snapshot.key) {
          detailSnapshot=DetailSnapshot(key:snapshot.key,start:snapshot.start,end:snapshot.end,rows:snapshot.rows,loading:false,complete:false)
        } else { detailSnapshot=nil }
        refreshVersion += 1
      }
    }
    if mockFail { publishRefresh([.init(keys:supportedMetricIDs,rows:[],status:.temporaryFailure)]);return }
    if mockEmpty { publishRefresh([.init(keys:supportedMetricIDs,rows:[],status:.updated)]);return }
    if mock {
      var sampleRows:[HealthDatum] = [
        .init(id: "test-health-weight", key: "weight", unit: "kg", value: 68.2, date: Date().addingTimeInterval(-3600)),
        .init(id: "test-health-steps", key: "steps", unit: "steps", value: 7342, date: Calendar.current.startOfDay(for: Date()), daily: true),
        .init(id: "test-health-hrv", key: "HRV_SDNN", unit: "ms", value: 42.5, date: Date().addingTimeInterval(-1800)),
        .init(id: "test-health-water", key: "dietaryWater", unit: "mL", value: 1250, date: Calendar.current.startOfDay(for: Date()), daily: true),
        .init(id: "test-health-glucose-old", key: "GLU", unit: "mmol/L", value: 6.8, date: Date().addingTimeInterval(-86400 * 30)),
        .init(id: "test-health-glucose-latest", key: "GLU", unit: "mmol/L", value: 4.7, date: Date().addingTimeInterval(-1200), mealContext: .beforeMeal)
      ]
      #if DEBUG && targetEnvironment(simulator)
      if mockTransient {
        mockRefreshCount += 1
        sampleRows.append(.init(id:"test-health-bp",key:"BP",unit:"mmHg",value:128,date:Date().addingTimeInterval(-3000),secondary:85))
        if mockRefreshCount>1 {
          let transient:Set<String>=["GLU","BP"]
          publishRefresh([.init(keys:supportedMetricIDs.subtracting(transient),rows:sampleRows.filter{!transient.contains($0.key)},status:.updated),.init(keys:transient,rows:[],status:.temporaryFailure)])
          return
        }
      }
      #endif
      publishRefresh([.init(keys:supportedMetricIDs,rows:sampleRows,status:.updated)])
      return
    }
    // Keep the roughly 120 supported types bounded instead of flooding the store all at once.
    var pieces:[HealthRefreshPiece]=[]
    let componentIDs = Set(Metric.all.flatMap { $0.fields ?? [] })
    let standalone = specs.filter { !componentIDs.contains($0.key) }
    for offset in stride(from: 0, to: standalone.count, by: 8) {
      guard enabled, token == refreshRequest, !Task.isCancelled else { return }
      let batch = Array(standalone[offset..<min(offset + 8, standalone.count)])
      let chunk = await withTaskGroup(of:HealthRefreshPiece.self) { group in
        for spec in batch {
          group.addTask { @MainActor in
            do { return .init(keys:[spec.key],rows:try await self.quantity(spec),status:.updated) }
            catch { return .init(keys:[spec.key],rows:[],status:Self.refreshStatus(error)) }
          }
        }
        var results:[HealthRefreshPiece]=[]
        for await outcome in group{results.append(outcome)}
        return results
      }
      pieces += chunk
    }
    guard enabled, token == refreshRequest, !Task.isCancelled else { return }
    for key in correlationTypes.keys {
      guard enabled, token == refreshRequest, !Task.isCancelled else { return }
      do { pieces.append(.init(keys:[key],rows:try await correlations(key,predicate:nil,limit:60),status:.updated)) }
      catch { pieces.append(.init(keys:[key],rows:[],status:Self.refreshStatus(error))) }
    }
    let categoryResults = await withTaskGroup(of:HealthRefreshPiece.self) { group in
      let sleepKeys:Set<String>=["sleep","inBed","coreSleep","awakeSleep","deep","REM"]
      group.addTask { @MainActor in
        do { return .init(keys:sleepKeys,rows:try await self.sleepRows(),status:.updated) }
        catch { return .init(keys:sleepKeys,rows:[],status:Self.refreshStatus(error)) }
      }
      for (id, key) in [(HKCategoryTypeIdentifier.mindfulSession, "mindfulness"), (.handwashingEvent, "handwashingDuration"), (HKCategoryTypeIdentifier.toothbrushingEvent, "toothbrushingDuration")] {
        group.addTask { @MainActor in
          do { return .init(keys:[key],rows:try await self.durationRows(id,key:key),status:.updated) }
          catch { return .init(keys:[key],rows:[],status:Self.refreshStatus(error)) }
        }
      }
      group.addTask { @MainActor in
        do { return .init(keys:["standHours"],rows:try await self.standHourRows(),status:.updated) }
        catch { return .init(keys:["standHours"],rows:[],status:Self.refreshStatus(error)) }
      }
      group.addTask { @MainActor in
        do { return .init(keys:["workoutDuration"],rows:try await self.workoutRows(),status:.updated) }
        catch { return .init(keys:["workoutDuration"],rows:[],status:Self.refreshStatus(error)) }
      }
      var outcomes:[HealthRefreshPiece]=[]
      for await outcome in group {outcomes.append(outcome)}
      return outcomes
    }
    guard enabled, token == refreshRequest, !Task.isCancelled else { return }
    pieces += categoryResults
    publishRefresh(pieces)
  }

  private func publishRefresh(_ pieces:[HealthRefreshPiece]) {
    let merged=HealthRefreshMerge.apply(previous:values,known:knownReadableMetricIDs,pieces:pieces)
    knownReadableMetricIDs=merged.knownReadable
    values=merged.rows
    staleMetricIDs=merged.stale
    failed=merged.failed
  }

  nonisolated static func refreshStatus(_ error:Error)->HealthRefreshPiece.Status {
    let e=error as NSError
    guard e.domain==HKErrorDomain,let code=HKError.Code(rawValue:e.code) else{return .temporaryFailure}
    switch code {
    case .errorNoData: return .updated
    case .errorAuthorizationDenied,.errorAuthorizationNotDetermined,.errorHealthDataUnavailable,.errorHealthDataRestricted: return .unavailable
    default:return .temporaryFailure
    }
  }

  nonisolated private static func isUnavailableAccess(_ error: Error) -> Bool {
    let e = error as NSError
    guard e.domain == HKErrorDomain, let code = HKError.Code(rawValue: e.code) else { return false }
    return code == .errorAuthorizationDenied || code == .errorAuthorizationNotDetermined || code == .errorNoData || code == .errorHealthDataUnavailable || code == .errorHealthDataRestricted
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

  private let correlationTypes: [String: HKCorrelationTypeIdentifier] = ["BP": .bloodPressure]

  private func correlations(_ key: String, predicate: NSPredicate?, limit: Int) async throws -> [HealthDatum] {
    guard let id = correlationTypes[key], let type = HKObjectType.correlationType(forIdentifier: id),
          let metric = Metric.all.first(where: { $0.id == key }), let fields = metric.fields else { return [] }
    let definitions = fields.compactMap { detailSpec($0) }
    guard definitions.count == 2 else { return [] }
    let records = try await samples(type, predicate: predicate, limit: limit)
    return records.compactMap { sample in
      guard let record = sample as? HKCorrelation else { return nil }
      return Self.correlatedDatum(record, metric: metric, definitions: definitions)
    }
  }

  private static func correlatedDatum(_ record: HKCorrelation, metric: Metric, definitions: [HealthQuantitySpec]) -> HealthDatum? {
      let values = definitions.compactMap { spec -> Double? in
        guard let quantity = HKObjectType.quantityType(forIdentifier: spec.identifier) else { return nil }
        let objects = record.objects(for: quantity)
        guard objects.count == 1, let field = objects.first as? HKQuantitySample,
              field.quantity.is(compatibleWith: spec.sourceUnit) else { return nil }
        let value = field.quantity.doubleValue(for: spec.sourceUnit) * spec.factor
        return value.isFinite ? value : nil
      }
      guard values.count == definitions.count else { return nil }
      return HealthDatum(id: "health-" + record.uuid.uuidString, key: metric.id, unit: metric.unit,
                         value: values[0], date: record.endDate, secondary: values[1])
  }

  #if DEBUG && targetEnvironment(simulator)
  func verifyCorrelation() {
    let date = Date()
    let metric = Metric.all.first { $0.id == "BP" }!
    let defs = metric.fields!.compactMap { detailSpec($0) }
    let parts = zip(defs, [128.0, 85.0]).map { spec, value in
      HKQuantitySample(type: HKQuantityType(spec.identifier), quantity: HKQuantity(unit:spec.sourceUnit, doubleValue:value), start:date, end:date)
    }
    let record = HKCorrelation(type: HKCorrelationType(.bloodPressure), start:date, end:date, objects:Set<HKSample>(parts))
    let row = Self.correlatedDatum(record,metric:metric,definitions:defs)
    precondition(row?.value == 128 && row?.secondary == 85 && row?.date == date)
  }
  #endif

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
    guard enabled, requestedRead, available else { return true }
    if mock || mockEmpty {return !staleMetricIDs.contains(key)}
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
    let prior=detailSnapshot.flatMap { snapshot in snapshot.key==key && snapshot.start==start && snapshot.end==end ? snapshot.rows:nil } ?? []
    detailRequest = token
    detailSnapshot = DetailSnapshot(key: key,start:start,end:end,rows:prior,loading:true)
    let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
    do {
      var rows: [HealthDatum] = []
      if correlationTypes[key] != nil {
        rows = try await correlations(key, predicate: predicate, limit: HKObjectQueryNoLimit)
      } else if key == "workoutDuration" {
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
      let authoritativeRows=rows.filter { $0.key == key && $0.date >= start && $0.date < end }
      detailSnapshot = DetailSnapshot(key:key,start:start,end:end,rows:authoritativeRows,loading:false,complete:true)
      reconcileOverview(key:key,interval:start..<end,rows:authoritativeRows)
    } catch {
      guard !Task.isCancelled, token == detailRequest else { return }
      // Access not provided and no data are indistinguishable; no synthetic data is inserted.
      let status=Self.refreshStatus(error)
      switch status {
      case .updated:
        detailSnapshot=DetailSnapshot(key:key,start:start,end:end,rows:[],loading:false,complete:true)
        reconcileOverview(key:key,interval:start..<end,rows:[])
      case .unavailable:
        detailSnapshot=DetailSnapshot(key:key,start:start,end:end,rows:[],loading:false,complete:true)
        values.removeAll{$0.key==key};knownReadableMetricIDs.remove(key);staleMetricIDs.remove(key)
      case .temporaryFailure:
        detailSnapshot=DetailSnapshot(key:key,start:start,end:end,rows:prior,loading:false,complete:false)
      }
    }
  }

  /// A successful detailed interval is authoritative for the same interval in
  /// the overview. This prevents summary and detail from disagreeing after deletion.
  private func reconcileOverview(key:String,interval:Range<Date>,rows:[HealthDatum]) {
    var ids=Set<String>()
    let candidates=(values.filter{$0.key==key && !interval.contains($0.date)}+rows)
      .sorted{$0.date == $1.date ? $0.id<$1.id:$0.date>$1.date}.filter{ids.insert($0.id).inserted}
    let limit=candidates.contains(where:{$0.daily}) ? 366:60
    values=(values.filter{$0.key != key}+Array(candidates.prefix(limit))).sorted{$0.date>$1.date}
    if !rows.isEmpty {knownReadableMetricIDs.insert(key)}
    staleMetricIDs.remove(key)
  }

  /// Explicit export action, independent from the overview's bounded cache.
  /// No permissions are requested here; unavailable access is reported to the caller.
  func exportHistory(keys: Set<String>, from start: Date?, to end: Date) async throws -> (rows: [HealthDatum], unavailable: Int) {
    guard enabled, requestedRead, available else { throw CancellationError() }
    if mock || mockEmpty || mockFail {
      if mockFail { return ([], keys.count) }
      return (values.filter { keys.contains($0.key) && $0.date >= (start ?? .distantPast) && $0.date < end }, 0)
    }
    var result: [HealthDatum] = []
    var unavailable = 0
    for key in keys.sorted() where supportedMetricIDs.contains(key) {
      try Task.checkCancellation()
      guard enabled else { throw CancellationError() }
      let spec = detailSpec(key)
      let type: HKSampleType? = (correlationTypes[key].flatMap { HKObjectType.correlationType(forIdentifier: $0) } as HKSampleType?) ?? (spec.flatMap { HKObjectType.quantityType(forIdentifier: $0.identifier) } as HKSampleType?)
      var begin = start
      // For an unrestricted cumulative query, determine the earliest actual sample
      // before enumerating calendar days instead of inventing a historical cutoff.
      if begin == nil {
        let category: HKSampleType? = ["sleep", "inBed", "coreSleep", "awakeSleep", "deep", "REM"].contains(key)
          ? HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
          : key == "standHours" ? HKObjectType.categoryType(forIdentifier: .appleStandHour)
          : key == "workoutDuration" ? HKObjectType.workoutType()
          : ["mindfulness": HKCategoryTypeIdentifier.mindfulSession, "handwashingDuration": .handwashingEvent,
             "toothbrushingDuration": .toothbrushingEvent][key].flatMap { HKObjectType.categoryType(forIdentifier: $0) }
        if let sampleType = type ?? category {
          do {
            let oldest: Date? = try await withCheckedThrowingContinuation { (c: CheckedContinuation<Date?, Error>) in
              let query = HKSampleQuery(sampleType: sampleType, predicate: nil, limit: 1,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]) { _, samples, error in
                if let error { c.resume(throwing: error) }
                else { c.resume(returning: samples?.first?.startDate) }
              }
              store.execute(query)
            }
            guard let oldest else { continue }
            begin = Calendar.current.startOfDay(for: oldest)
          } catch { unavailable += 1; continue }
        }
      }
      guard let begin, begin < end else { continue }
      let predicate = HKQuery.predicateForSamples(withStart: begin, end: end, options: [])
      do {
        var rows: [HealthDatum] = []
        if correlationTypes[key] != nil {
          rows = try await correlations(key, predicate: predicate, limit: HKObjectQueryNoLimit)
        } else if key == "workoutDuration" {
          rows = try await workoutRows(predicate: predicate, limit: HKObjectQueryNoLimit)
        } else if let spec, let type = HKObjectType.quantityType(forIdentifier: spec.identifier) {
          rows = spec.cumulative ? try await dailyTotals(spec, type, interval: begin..<end)
            : try await discreteRows(spec, type: type, predicate: predicate, limit: HKObjectQueryNoLimit)
        } else if ["sleep", "inBed", "coreSleep", "awakeSleep", "deep", "REM"].contains(key) {
          rows = try await sleepRows(interval: begin..<end)
        } else if key == "standHours" {
          rows = try await standHourRows(interval: begin..<end)
        } else if let identifier = ["mindfulness": HKCategoryTypeIdentifier.mindfulSession,
          "handwashingDuration": .handwashingEvent, "toothbrushingDuration": .toothbrushingEvent][key] {
          rows = try await durationRows(identifier, key: key, interval: begin..<end)
        }
        result += rows.filter { $0.key == key && $0.date >= begin && $0.date < end }
      } catch { unavailable += 1 }
    }
    try Task.checkCancellation()
    return (result, unavailable)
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
