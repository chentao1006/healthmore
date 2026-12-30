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
  var note = ""
  var sourceName:String?=nil
  var ownSource=false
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
  let sourceName:String?
  let ownSource:Bool

  init(_ row: Reading) {
    id = "local-" + row.id.uuidString
    key = canonicalMetricID(row.key); unit = row.unit; raw = row.raw; value = row.value; date = row.date
    note = row.note; mealContext = effectiveMealContext(for: row.key, explicit: row.mealContext)
    secondary = row.secondary
    manual = row; daily = false; sourceName=nil; ownSource=true
  }

  init(_ row: HealthDatum) {
    id = row.id; key = row.key; unit = row.unit; raw = row.value; value = row.value
    date = row.date
    note = row.note; mealContext = row.mealContext
    secondary = row.secondary
    manual = nil; daily = row.daily;sourceName=row.sourceName;ownSource=row.ownSource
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
  @Published private(set) var knownReadableStructuredKindIDs=Set<String>()
  @Published private(set) var staleMetricIDs=Set<String>()
  var hasReadableHistory:Bool {!values.isEmpty || !knownReadableMetricIDs.isEmpty}
  @Published private(set) var loading = false
  @Published private(set) var failed = false
  @Published private(set) var refreshVersion = 0
  @Published private var detailSnapshot: DetailSnapshot? { didSet { detailRevision &+= 1 } }
  private(set) var detailRevision = 0
  private var detailRequest = UUID()
  private var requestedRead = false
  private var enabled = false
  private var refreshRequest = UUID()
  private struct DetailSnapshot {
    var key: String
    var start, end: Date
    var rows: [HealthDatum] = []
    var neighbors: [HealthDatum] = []
    var loading = false
    var complete = false
  }
  // The local-only mode must not instantiate a HealthKit store. Only a guarded
  // authorization request or an enabled query accesses this lazy property.
  private lazy var store = HKHealthStore()
  private let test = ProcessInfo.processInfo.arguments.contains("-uiTest")
  private var mock:Bool {
    #if DEBUG && targetEnvironment(simulator)
    if test && ProcessInfo.processInfo.arguments.contains("-fixtures"){return true}
    #endif
    return ProcessInfo.processInfo.arguments.contains("-uiHealthMock")
  }
  private let mockEmpty = ProcessInfo.processInfo.arguments.contains("-uiHealthEmpty")
  private let mockFail = ProcessInfo.processInfo.arguments.contains("-uiHealthFailure")
  #if DEBUG && targetEnvironment(simulator)
  private var realReadFixture:Bool {test && ProcessInfo.processInfo.arguments.contains("-uiNativeReadProbe")}
  private var didSeedNativeReadProbe=false
  private let mockTransient=ProcessInfo.processInfo.arguments.contains("-uiHealthTransientRefresh")
  private let mockDistant=ProcessInfo.processInfo.arguments.contains("-uiHealthDistantHistory")
  private let mockGlucoseStyle=ProcessInfo.processInfo.arguments.contains("-uiHealthGlucoseStyle")
  private var mockDistantDate:Date {Calendar.current.date(byAdding:.year,value:-12,to:Date())!}
  private var mockDistantRows:[HealthDatum] {
    var result=values.filter{$0.key=="GLU"}+[.init(id:"test-health-glucose-distant",key:"GLU",unit:"mmol/L",value:5.6,date:mockDistantDate)]
    if mockGlucoseStyle {
      let cal=Calendar.current,yearStart=cal.dateInterval(of:.year,for:Date())!.start
      let date=cal.date(byAdding:.month,value:-14,to:yearStart)!.addingTimeInterval(10*86400)
      result.append(.init(id:"test-glucose-style-prior",key:"GLU",unit:"mmol/L",value:5.3,date:date))
    }
    return result
  }
  private var mockRefreshCount=0
  private var mockNativeWrites:[HealthDatum]=[]
  #endif
  static var platformSupportsSystemHealth:Bool {
    #if targetEnvironment(macCatalyst)
    false
    #else
    !ProcessInfo.processInfo.isiOSAppOnMac
    #endif
  }
  var available: Bool {
    guard Self.platformSupportsSystemHealth else{return false}
    #if DEBUG && targetEnvironment(simulator)
    if realReadFixture {return HKHealthStore.isHealthDataAvailable()}
    #endif
    return mock || mockEmpty || mockFail || (!test && HKHealthStore.isHealthDataAvailable())
  }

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
    #if DEBUG && targetEnvironment(simulator)
    if realReadFixture {
      return Set([.vo2Max,.restingHeartRate,.dietaryWater].map{HKQuantityType($0)})
    }
    #endif
    var types = Set<HKObjectType>(specs.compactMap { HKObjectType.quantityType(forIdentifier: $0.identifier) })
    for id: HKCategoryTypeIdentifier in [.sleepAnalysis, .mindfulSession, .appleStandHour, .handwashingEvent, .toothbrushingEvent] {
      if let type = HKObjectType.categoryType(forIdentifier: id) { types.insert(type) }
    }
    types.insert(HKObjectType.workoutType())
    return types
  }

  var supportedTypeIDs: Set<String> { Set(readTypes.map(\.identifier)) }
  func readTypeIDs(for key:String)->Set<String> {
    if let spec=detailSpec(key),let type=HKObjectType.quantityType(forIdentifier:spec.identifier){return [type.identifier]}
    if let metric=Metric.all.first(where:{$0.id==key}),let fields=metric.fields {
      return Set(fields.flatMap{readTypeIDs(for:$0)})
    }
    let category:HKCategoryTypeIdentifier?
    switch key {
    case "sleep","inBed","coreSleep","awakeSleep","deep","REM":category = .sleepAnalysis
    case "mindfulness":category = .mindfulSession
    case "standHours":category = .appleStandHour
    case "handwashingDuration":category = .handwashingEvent
    case "toothbrushingDuration":category = .toothbrushingEvent
    case "workoutDuration":return [HKObjectType.workoutType().identifier]
    default:category=nil
    }
    return category.flatMap{HKObjectType.categoryType(forIdentifier:$0)}.map{[$0.identifier]} ?? []
  }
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
      #if DEBUG && targetEnvironment(simulator)
      if realReadFixture && !didSeedNativeReadProbe {
        let sampleTypes=Set(types.compactMap{$0 as? HKSampleType})
        try await store.requestAuthorization(toShare:sampleTypes,read:types)
        guard enabled else{return false}
        if sampleTypes.allSatisfy({store.authorizationStatus(for:$0) == .sharingAuthorized}) {
          try await seedNativeReadProbe()
          didSeedNativeReadProbe=true
        }
        return enabled
      }
      #endif
      try await store.requestAuthorization(toShare: [], read: types)
      return enabled
    } catch {
      failed = true
      return false
    }
  }

  #if DEBUG && targetEnvironment(simulator)
  private func seedNativeReadProbe() async throws {
    // Synthetic samples only; this code cannot be compiled into a physical
    // or Release build. Exercise the real native overview and history reads.
    // The test may be repeated on the same disposable simulator after a
    // successful native grant. Preserve the existing synthetic fixture IDs.
    let existing=try await samples(HKQuantityType(.vo2Max),predicate:nil,limit:1)
    if !existing.isEmpty {return}
    let now=Date()
    let requests:[(String,Double,TimeInterval)]=[("VO2max",34.1,-86400*2),("VO2max",32.5,-86400*100),("RHR",71,-86400),("dietaryWater",500,-3600)]
    let samples:[HKQuantitySample]=requests.compactMap { key,value,offset in
      guard let spec=detailSpec(key) else{return nil}
      let end=now.addingTimeInterval(offset)
      let start=key=="dietaryWater" ? end.addingTimeInterval(-60):end
      return HKQuantitySample(type:HKQuantityType(spec.identifier),quantity:HKQuantity(unit:spec.sourceUnit,doubleValue:value/spec.factor),start:start,end:end,metadata:[HKMetadataKeyWasUserEntered:true])
    }
    guard samples.count==requests.count else{throw NativeWriteError.invalid}
    try await store.save(samples)
  }
  #endif

  func setEnabled(_ value: Bool) {
    enabled = value
    if !value { clear() }
  }
  func clear() {
    refreshRequest = UUID()
    detailRequest = UUID()
    values = []; knownReadableMetricIDs=[]; knownReadableStructuredKindIDs=[]; staleMetricIDs=[]; failed = false; detailSnapshot = nil; requestedRead = false; loading = false
    #if DEBUG && targetEnvironment(simulator)
    mockRefreshCount=0
    #endif
    refreshVersion += 1
  }

  func refresh(force:Bool=false) async {
    // An explicit authorization completion must start a fresh read even when
    // a foreground refresh is in flight. The prior request token is invalidated;
    // the older task exits after its current bounded batch instead of winning.
    guard available, enabled, (!loading || force) else { return }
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
          detailSnapshot=DetailSnapshot(key:snapshot.key,start:snapshot.start,end:snapshot.end,rows:snapshot.rows,neighbors:snapshot.neighbors,loading:false,complete:false)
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
      let args=ProcessInfo.processInfo.arguments
      // Local-only chart fixtures represent a connected account without
      // overlapping provider samples for the metric under test.
      if test && args.contains("-fixtures") && !args.contains("-uiHealthMock") {
        sampleRows=[.init(id:"test-health-eligible",key:"steps",unit:"steps",value:7342,date:Calendar.current.startOfDay(for:Date()),daily:true)]
      }
      if test && args.contains("-uiSystemVisibilityFixture") {
        sampleRows.append(.init(id:"test-health-visibility-bp",key:"BP",unit:"mmHg",value:128,date:Date().addingTimeInterval(-3000),secondary:85))
      }
      if test && args.contains("-uiAllHealthDataFixture") {
        let cal=Calendar.current, today=cal.startOfDay(for:Date())
        func daysAgo(_ days:Int)->Date {cal.date(byAdding:.day,value:-days,to:today)!}
        for (offset,count) in [(1,4600.0),(2,8150),(3,5800),(5,7400),(6,3800)] {
          sampleRows.append(.init(id:"all-health-steps-"+String(offset),key:"steps",unit:"steps",value:count,date:daysAgo(offset),daily:true))
        }
        sampleRows.append(.init(id:"all-health-spo2",key:"SpO2",unit:"%",value:97,date:daysAgo(7)))
        sampleRows.append(.init(id:"all-health-rr",key:"RR",unit:"/min",value:16,date:daysAgo(15)))
        sampleRows.append(.init(id:"all-health-vo2",key:"VO2max",unit:"mL/kg/min",value:34.1,date:daysAgo(60)))
      }
      if test && args.contains("-uiMiniTrendPaired") {
        sampleRows.removeAll{$0.key=="BP" || $0.key=="GLU"}
        for (i,age) in [240,160,80,0].enumerated() {
          let date=Date().addingTimeInterval(-Double(age)*86400-1200)
          sampleRows.append(.init(id:"mini-glu-"+String(i),key:"GLU",unit:"mmol/L",value:[5.2,6.1,5.1,4.7][i],date:date))
        }
        sampleRows.append(.init(id:"mini-bp-one",key:"BP",unit:"mmHg",value:128,date:Date().addingTimeInterval(-3000),secondary:85))
      }
      if mockGlucoseStyle {
        let cal=Calendar.current,start=cal.dateInterval(of:.year,for:Date())!.start
        let endOfYear=cal.date(byAdding:.month,value:11,to:start)!.addingTimeInterval(14*86400)
        sampleRows.removeAll{$0.key=="GLU"}
        sampleRows.append(.init(id:"test-glucose-style-current",key:"GLU",unit:"mmol/L",value:4.7,date:min(Date(),endOfYear)))
      }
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
      #if DEBUG && targetEnvironment(simulator)
      sampleRows += mockNativeWrites
      #endif
      publishRefresh([.init(keys:supportedMetricIDs,rows:sampleRows,status:.updated)])
      return
    }
    // Keep the roughly 120 supported types bounded instead of flooding the store all at once.
    var pieces:[HealthRefreshPiece]=[]
    let componentIDs = Set(Metric.all.flatMap { $0.fields ?? [] })
    let allStandalone = specs.filter { !componentIDs.contains($0.key) }
    #if DEBUG && targetEnvironment(simulator)
    let standalone=realReadFixture ? allStandalone.filter{["VO2max","RHR","dietaryWater"].contains($0.key)}:allStandalone
    #else
    let standalone=allStandalone
    #endif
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
    #if DEBUG && targetEnvironment(simulator)
    if realReadFixture {publishRefresh(pieces);return}
    #endif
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
                         value: values[0], date: record.endDate, secondary: values[1],note: Self.ownedNote(record))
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

  private func discreteRows(_ spec: HealthQuantitySpec, type: HKQuantityType, predicate: NSPredicate?, limit: Int, ascending:Bool=false) async throws -> [HealthDatum] {
    // Capture only value metadata before entering the HealthKit callback. Conversion runs on its queue.
    guard enabled else { throw CancellationError() }
    let units = Dictionary(uniqueKeysWithValues: Metric.all.map { ($0.id, $0.unit) })
    return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HealthDatum], Error>) in
      let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: limit,
        sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: ascending)]) { _, samples, error in
        if let error { continuation.resume(throwing: error); return }
        let rows: [HealthDatum] = (samples ?? []).compactMap { sample in
          guard let q = sample as? HKQuantitySample else { return nil }
          if spec.identifier == .bloodGlucose { return Self.glucoseDatum(q) }
          let key = spec.key
          guard let unit = units[key], q.quantity.is(compatibleWith: spec.sourceUnit) else { return nil }
          let value = q.quantity.doubleValue(for: spec.sourceUnit) * spec.factor
          guard value.isFinite else { return nil }
          return HealthDatum(id: "health-" + q.uuid.uuidString, key: key, unit: unit, value: value, date: q.endDate,note:Self.ownedNote(q))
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
    case HKBloodGlucoseMealTime.preprandial.rawValue where appOwned(sample) && sample.metadata?[mealKey] as? String == "fasting": context = .fasting
    case HKBloodGlucoseMealTime.preprandial.rawValue: context = .beforeMeal
    case HKBloodGlucoseMealTime.postprandial.rawValue: context = .afterMeal
    default: context = nil
    }
    return .init(id: "health-" + sample.uuid.uuidString, key: "GLU", unit: "mmol/L", value: value,
                 date: sample.endDate, mealContext: context,note:ownedNote(sample))
  }

  private func detailSpec(_ key: String) -> HealthQuantitySpec? {
    return specs.first { $0.key == key }
  }

  func detailValues(for key: String) -> [HealthDatum] {
    var ids = Set<String>()
    let snapshot = detailSnapshot?.key == key ? detailSnapshot : nil
    let detailed = (snapshot?.rows ?? []) + (snapshot?.neighbors ?? [])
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
  /// The real earliest accessible sample bounds horizontal scrolling. This
  /// uses a single ascending query; never load all raw history just to get a date.
  func earliestDetailDate(key:String) async -> Date? {
    guard enabled,requestedRead,available,supportedMetricIDs.contains(key) else{return nil}
    #if DEBUG && targetEnvironment(simulator)
    if mock && mockDistant && key=="GLU" {
      // Emulate the delayed discovery of older provider records after the
      // chart already has its recent overview and the user can pan.
      try? await Task.sleep(for:.milliseconds(900))
      return Task.isCancelled ? nil:mockDistantDate
    }
    #endif
    if mock || mockEmpty || mockFail {
      return values.filter{$0.key==key}.map(\.date).min()
    }
    let spec=detailSpec(key)
    let type:HKSampleType?=(correlationTypes[key].flatMap{HKObjectType.correlationType(forIdentifier:$0)} as HKSampleType?)
      ?? (spec.flatMap{HKObjectType.quantityType(forIdentifier:$0.identifier)} as HKSampleType?)
    let category:HKSampleType? = ["sleep","inBed","coreSleep","awakeSleep","deep","REM"].contains(key)
      ? HKObjectType.categoryType(forIdentifier:.sleepAnalysis)
      : key=="standHours" ? HKObjectType.categoryType(forIdentifier:.appleStandHour)
      : key=="workoutDuration" ? HKObjectType.workoutType()
      : ["mindfulness":HKCategoryTypeIdentifier.mindfulSession,"handwashingDuration":.handwashingEvent,
         "toothbrushingDuration":.toothbrushingEvent][key].flatMap{HKObjectType.categoryType(forIdentifier:$0)}
    guard let sampleType=type ?? category else{return nil}
    do {
      let date:Date?=try await withCheckedThrowingContinuation { (continuation:CheckedContinuation<Date?,Error>) in
        let query=HKSampleQuery(sampleType:sampleType,predicate:nil,limit:1,
          sortDescriptors:[NSSortDescriptor(key:HKSampleSortIdentifierStartDate,ascending:true)]) { _,samples,error in
            if let error {continuation.resume(throwing:error)}
            else{continuation.resume(returning:samples?.first?.startDate)}
          }
        store.execute(query)
      }
      return enabled && !Task.isCancelled ? date:nil
    } catch {return nil}
  }

  func detailCoverageComplete(for key: String, from start: Date? = nil, to end: Date? = nil) -> Bool {
    guard enabled, requestedRead, available else { return true }
    #if DEBUG && targetEnvironment(simulator)
    if mock && mockDistant && key=="GLU" {
      guard let snapshot=detailSnapshot,snapshot.key==key,snapshot.complete else{return false}
      if let start,let end{return snapshot.start<=start && snapshot.end>=end}
      return true
    }
    #endif
    if mock || mockEmpty {return !staleMetricIDs.contains(key)}
    guard supportedMetricIDs.contains(key) else { return true }
    guard let snapshot = detailSnapshot, snapshot.key == key, snapshot.complete else { return false }
    if let start, let end { return snapshot.start <= start && snapshot.end >= end }
    return true
  }

  func detailCoverageFailed(for key:String,from start:Date,to end:Date)->Bool {
    guard enabled,requestedRead,available else{return false}
    if mockFail{return true}
    // An absent or narrower snapshot simply means the current viewport has
    // not been queried. Report failure only for an actual failed covering query.
    guard let snapshot=detailSnapshot,snapshot.key==key,
          snapshot.start<=start,snapshot.end>=end else{return false}
    return !snapshot.loading && !snapshot.complete
  }

  /// Retrieve only the two nearest genuine discrete sample buckets bordering
  /// the buffered viewport. Query the full calendar bucket to preserve the
  /// actual monthly/daily/hourly mean, not a lone sample masquerading as one.
  /// Failure here does not make the successfully loaded visible interval fail.
  private func adjacentDiscreteBuckets(_ spec:HealthQuantitySpec,type:HKQuantityType,
    start:Date,end:Date,bin:Calendar.Component) async -> [HealthDatum] {
    let priorPredicate=HKQuery.predicateForSamples(withStart:nil,end:start.addingTimeInterval(-0.001),options:.strictEndDate)
    let nextPredicate=HKQuery.predicateForSamples(withStart:end,end:nil,options:.strictStartDate)
    let before=(try? await discreteRows(spec,type:type,predicate:priorPredicate,limit:1))?.first
    guard enabled,!Task.isCancelled else{return []}
    let after=(try? await discreteRows(spec,type:type,predicate:nextPredicate,limit:1,ascending:true))?.first
    guard enabled,!Task.isCancelled else{return []}
    let cal=Calendar.current
    var rows:[HealthDatum]=[]
    var seen=Set<Date>()
    for neighbor in [before,after].compactMap({$0}) {
      guard neighbor.date<start || neighbor.date>=end,
            let interval=cal.dateInterval(of:bin,for:neighbor.date),
            seen.insert(interval.start).inserted else{continue}
      let predicate=HKQuery.predicateForSamples(withStart:interval.start,end:interval.end,options:[])
      if let bucket=try? await discreteRows(spec,type:type,predicate:predicate,limit:HKObjectQueryNoLimit) {
        rows += bucket.filter{$0.date>=interval.start && $0.date<interval.end && ($0.date<start || $0.date>=end)}
      }
      guard enabled,!Task.isCancelled else{return []}
    }
    return rows
  }
  /// Complete raw data for the requested chart interval, loaded lazily for one metric only.
  /// The overview cap is never used to calculate a complete period summary.
  func loadDetailHistory(key:String,from start:Date,to end:Date,neighborBin:Calendar.Component?=nil) async {
    #if DEBUG && targetEnvironment(simulator)
    if mock && mockDistant && key=="GLU" && enabled && requestedRead {
      if detailCoverageComplete(for:key,from:start,to:end){return}
      let token=UUID();detailRequest=token
      let prior=detailSnapshot?.rows.filter{$0.date>=start && $0.date<end} ?? []
      detailSnapshot=DetailSnapshot(key:key,start:start,end:end,rows:prior,loading:true)
      try? await Task.sleep(for:.milliseconds(650))
      guard !Task.isCancelled,token==detailRequest else{return}
      let rows=mockDistantRows.filter{$0.date>=start && $0.date<end}
      let before=mockDistantRows.filter{$0.date<start}.max{$0.date<$1.date}
      let after=mockDistantRows.filter{$0.date>=end}.min{$0.date<$1.date}
      let neighborDates=[before,after].compactMap{$0}.map{$0.date}
      let neighbors=neighborBin.map{bin in
        mockDistantRows.filter{row in
          (row.date<start || row.date>=end) && neighborDates.contains{Calendar.current.isDate($0,equalTo:row.date,toGranularity:bin)}
        }
      } ?? []
      detailSnapshot=DetailSnapshot(key:key,start:start,end:end,rows:rows,neighbors:neighbors,loading:false,complete:true)
      return
    }
    #endif
    guard enabled, requestedRead, available, !mock, !mockEmpty, !mockFail, start < end else { return }
    guard end.timeIntervalSince(start) <= 370 * 86400 else { return }
    if let snapshot = detailSnapshot, snapshot.key == key, snapshot.start <= start, snapshot.end >= end, snapshot.complete { return }
    let spec = detailSpec(key)
    guard supportedMetricIDs.contains(key) else { return }
    let token = UUID()
    let prior=detailSnapshot.flatMap { snapshot in
      snapshot.key==key ? snapshot.rows.filter{$0.date>=start && $0.date<end}:nil
    } ?? []
    let previousNeighbors=detailSnapshot?.key==key ? detailSnapshot?.neighbors ?? []:[]
    detailRequest = token
    detailSnapshot = DetailSnapshot(key:key,start:start,end:end,rows:prior,neighbors:previousNeighbors,loading:true)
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
      var neighbors:[HealthDatum]=[]
      if let bin=neighborBin,let spec,!spec.cumulative,correlationTypes[key]==nil,
         let type=HKObjectType.quantityType(forIdentifier:spec.identifier) {
        neighbors=await adjacentDiscreteBuckets(spec,type:type,start:start,end:end,bin:bin)
      }
      guard !Task.isCancelled,token==detailRequest else{return}
      detailSnapshot=DetailSnapshot(key:key,start:start,end:end,rows:authoritativeRows,neighbors:neighbors,loading:false,complete:true)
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
        detailSnapshot=DetailSnapshot(key:key,start:start,end:end,rows:prior,neighbors:previousNeighbors,loading:false,complete:false)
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

// Native write-through only. Do not use a SwiftData shadow, import historical
// records, or turn an unsupported derived value into a different sample type.
enum NativeWriteText:String {
  case target, denied, unsupported, failed, interval, readOnly, saved
  var text:String {
    let all:[String:[String]]=[
      "target":["新记录仅保存到 Apple 健康，不另存本地。","新記錄僅儲存至 Apple 健康，不另存本機。","New records are saved only to Apple Health, not copied locally.","新しい記録はAppleヘルスケアだけに保存されます。","새 기록은 Apple 건강에만 저장됩니다.","Neue Einträge werden nur in Apple Health gespeichert."],
      "denied":["未获得 Apple 健康写入权限。请在健康 App 中允许此指标的写入后重试。","未取得 Apple 健康寫入權限。請在健康 App 中允許此指標的寫入後重試。","Apple Health write access is not allowed. Enable writing this metric in Health and try again.","Appleヘルスケアへの書き込みが許可されていません。ヘルスケアでこの項目の書き込みを許可してから再試行してください。","Apple 건강 쓰기 권한이 없습니다. 건강 앱에서 이 지표의 쓰기를 허용하고 다시 시도하세요.","Apple Health erlaubt keinen Schreibzugriff. Erlaube das Schreiben dieses Messwerts in Health und versuche es erneut."],
      "unsupported":["此系统指标不能通过当前录入方式写入。请在 Apple 健康或数据来源应用中记录。","此系統指標無法透過目前輸入方式寫入。請在 Apple 健康或資料來源 App 中記錄。","This system metric cannot be recorded using this entry form. Record it in Apple Health or its source app.","このシステム項目はこの入力画面から記録できません。ヘルスケアまたはデータ元のアプリで記録してください。","이 시스템 지표는 현재 입력 방식으로 기록할 수 없습니다. Apple 건강 또는 데이터 원본 앱에서 기록하세요.","Dieser Systemmesswert lässt sich mit diesem Formular nicht erfassen. Verwende Apple Health oder die Quell-App."],
      "failed":["未能写入 Apple 健康。没有保存本地副本，请检查权限后重试。","未能寫入 Apple 健康。未儲存本機副本，請檢查權限後重試。","Could not save to Apple Health. No local copy was saved. Check access and try again.","Appleヘルスケアに保存できませんでした。ローカルのコピーはありません。権限を確認して再試行してください。","Apple 건강에 저장하지 못했습니다. 로컬 사본은 저장되지 않았습니다. 권한을 확인하고 다시 시도하세요.","Speichern in Apple Health fehlgeschlagen. Keine lokale Kopie gespeichert. Prüfe den Zugriff und versuche es erneut."],
      "interval":["开始时间必须早于结束时间。","開始時間必須早於結束時間。","Start time must precede end time.","開始時刻は終了時刻より前にしてください。","시작 시간은 종료 시간보다 앞서야 합니다.","Die Startzeit muss vor der Endzeit liegen."],
      "readOnly":["系统记录在 Apple 健康中管理；健康益 不修改或删除系统记录。","系統記錄在 Apple 健康中管理；健康益 不修改或刪除系統記錄。","Manage system records in Apple Health. HealthMore does not modify or delete system records.","システム記録はヘルスケアで管理します。HealthMore はシステム記録を変更・削除しません。","시스템 기록은 Apple 건강에서 관리합니다. HealthMore는 시스템 기록을 수정하거나 삭제하지 않습니다.","Verwalte Systemeinträge in Apple Health. HealthMore ändert oder löscht keine Systemeinträge."],
      "saved":["已写入 Apple 健康。若未允许读取，该记录可能不会出现在健康益 中。","已寫入 Apple 健康。若未允許讀取，此記錄可能不會顯示於健康益 中。","Saved to Apple Health. If read access is not allowed, the record may not appear here.","Appleヘルスケアに保存しました。読み取り権限がない場合はここに表示されないことがあります。","Apple 건강에 저장했습니다. 읽기 권한이 없으면 여기 표시되지 않을 수 있습니다.","In Apple Health gespeichert. Ohne Lesezugriff erscheint der Eintrag möglicherweise nicht hier."]
    ]
    let index=["zh-Hans","zh-Hant","en","ja","ko","de"].firstIndex(of:languageTag) ?? 2
    return all[rawValue]![index]
  }
}
enum NativeWriteError:Error {case denied,unsupported,invalid}
extension HealthBridge {
  private nonisolated static let noteKey="com.ct106.healthmore.note"
  private nonisolated static let mealKey="com.ct106.healthmore.mealContext"
  private nonisolated static let createdKey="com.ct106.healthmore.manualRecord"
  nonisolated static func appOwned(_ sample:HKSample)->Bool {
    sample.sourceRevision.source.bundleIdentifier == Bundle.main.bundleIdentifier &&
      (sample.metadata?[createdKey] as? NSNumber)?.boolValue == true
  }
  nonisolated static func ownedNote(_ sample:HKSample)->String {
    appOwned(sample) ? sample.metadata?[noteKey] as? String ?? "" : ""
  }

  // These are conventional directly reported quantities. Derived or sensor-only
  // metrics, workout duration, stage breakdown, medication dose context etc.
  // need a distinct structured form and are not synthesized here.
  nonisolated static func canRecord(_ m:Metric)->Bool {
    if m.sourceKind != .system {return true}
    let keys:Set<String>=["BP","GLU","height","weight","BMI","fat","waist","lean","hip","basalTemp","HR","RHR","temp","SpO2","RR","HRV_SDNN","HRV_RMSSD","VO2max","FVC","FEV1","PEF","bloodAlcohol","steps","distance","energy","basalEnergy","floors","cyclingDistance","swimmingDistance","wheelchairDistance","downhillDistance","swimmingStrokes","wheelchairPushes","fallenCount","alcoholBeverages","sleep","inBed","mindfulness","handwashingDuration","toothbrushingDuration"]
    return keys.contains(m.id) || m.id.hasPrefix("dietary")
  }
  nonisolated static func requiresInterval(_ m:Metric)->Bool {
    ["steps","distance","energy","basalEnergy","floors","cyclingDistance","swimmingDistance","wheelchairDistance","downhillDistance","swimmingStrokes","wheelchairPushes"].contains(m.id)
  }
  nonisolated static func durationCategory(_ m:Metric)->Bool {
    ["sleep","inBed","mindfulness","handwashingDuration","toothbrushingDuration"].contains(m.id)
  }
  func writeSample(metric m:Metric,number:Double,secondary:Double?,unit:String,start:Date?,end:Date,note:String,meal:HealthMealContext,requestAccess:Bool) async throws {
    guard enabled,available,m.sourceKind == .system,Self.canRecord(m),m.accepts(number,unit),let factor=m.factors[unit],
          number>=0 || ["temp","basalTemp"].contains(m.id),
          (m.fields != nil)==(secondary != nil),secondary.map({m.accepts($0,unit)&&$0>=0}) ?? true else{throw NativeWriteError.unsupported}
    let canonical=number*factor
    var metadata:[String:Any]=[HKMetadataKeyWasUserEntered:true,Self.createdKey:true]
    if !note.isEmpty {metadata[Self.noteKey]=note}
    let sample:HKSample
    let writeTypes:Set<HKSampleType>
    if m.id=="BP",let secondary {
      let systolic=HKQuantityType(.bloodPressureSystolic),diastolic=HKQuantityType(.bloodPressureDiastolic)
      let parts:Set<HKSample>=[
        HKQuantitySample(type:systolic,quantity:HKQuantity(unit:.millimeterOfMercury(),doubleValue:canonical),start:end,end:end,metadata:metadata),
        HKQuantitySample(type:diastolic,quantity:HKQuantity(unit:.millimeterOfMercury(),doubleValue:secondary*factor),start:end,end:end,metadata:metadata)]
      sample=HKCorrelation(type:HKCorrelationType(.bloodPressure),start:end,end:end,objects:parts,metadata:metadata)
      // HealthKit authorizes constituent quantities, not the correlation type.
      writeTypes=[systolic,diastolic]
    } else if Self.durationCategory(m) {
      let defs:[String:(HKCategoryTypeIdentifier,Int)]=[
        "sleep":(.sleepAnalysis,HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue),
        "inBed":(.sleepAnalysis,HKCategoryValueSleepAnalysis.inBed.rawValue),
        "mindfulness":(.mindfulSession,HKCategoryValue.notApplicable.rawValue),
        "handwashingDuration":(.handwashingEvent,HKCategoryValue.notApplicable.rawValue),
        "toothbrushingDuration":(.toothbrushingEvent,HKCategoryValue.notApplicable.rawValue)]
      guard let (identifier,value)=defs[m.id],let type=HKObjectType.categoryType(forIdentifier:identifier) else{throw NativeWriteError.unsupported}
      let duration=canonical*(m.unit=="h" ? 3600:60)
      guard duration.isFinite,duration>0,duration<31_536_000 else{throw NativeWriteError.invalid}
      sample=HKCategorySample(type:type,value:value,start:end.addingTimeInterval(-duration),end:end,metadata:metadata)
      writeTypes=[type]
    } else {
      guard let spec=detailSpec(m.id),let type=HKObjectType.quantityType(forIdentifier:spec.identifier) else{throw NativeWriteError.unsupported}
      if m.id=="GLU",meal != .unspecified {
        metadata[HKMetadataKeyBloodGlucoseMealTime]=meal == .afterMeal ? HKBloodGlucoseMealTime.postprandial.rawValue:HKBloodGlucoseMealTime.preprandial.rawValue
        metadata[Self.mealKey]=meal.rawValue
      }
      let begin=Self.requiresInterval(m) ? start:end
      guard let begin,begin<=end,!Self.requiresInterval(m) || begin<end else{throw NativeWriteError.invalid}
      let amount=canonical/spec.factor
      guard amount.isFinite else{throw NativeWriteError.invalid}
      sample=HKQuantitySample(type:type,quantity:HKQuantity(unit:spec.sourceUnit,doubleValue:amount),start:begin,end:end,metadata:metadata)
      writeTypes=[type]
    }
    #if DEBUG && targetEnvironment(simulator)
    if (mock || mockEmpty) && !ProcessInfo.processInfo.arguments.contains("-uiNativeWriteReal") {
      if ProcessInfo.processInfo.arguments.contains("-uiNativeWriteDenied"){throw NativeWriteError.denied}
      mockNativeWrites.append(.init(id:"health-"+sample.uuid.uuidString,key:m.id,unit:m.unit,value:canonical,date:end,secondary:secondary.map{$0*factor},mealContext:meal == .unspecified ? nil:meal,note:note))
      await refresh()
      return
    }
    #endif
    if writeTypes.contains(where:{store.authorizationStatus(for:$0) != .sharingAuthorized}) {
      guard requestAccess else{throw NativeWriteError.denied}
      try await store.requestAuthorization(toShare:writeTypes,read:Set<HKObjectType>(writeTypes))
    }
    guard enabled,writeTypes.allSatisfy({store.authorizationStatus(for:$0) == .sharingAuthorized}) else{throw NativeWriteError.denied}
    try await store.save(sample)
    #if DEBUG && targetEnvironment(simulator)
    if test && ProcessInfo.processInfo.arguments.contains("-uiNativeWriteReal") {
      let fetched=try await samples(sample.sampleType,predicate:HKQuery.predicateForObject(with:sample.uuid),limit:1)
      precondition(fetched.count==1 && fetched[0].uuid==sample.uuid)
      var readback:HealthDatum?
      if let record=fetched[0] as? HKCorrelation {
        readback=Self.correlatedDatum(record,metric:m,definitions:(m.fields ?? []).compactMap{detailSpec($0)})
      } else if let quantity=fetched[0] as? HKQuantitySample,m.id=="GLU" {readback=Self.glucoseDatum(quantity)}
      precondition(readback.map{abs($0.value-canonical)<0.00001} == true && (secondary==nil || readback?.secondary==secondary.map{$0*factor}))
      if m.id=="GLU",meal != .unspecified {precondition(readback?.mealContext==meal)}
      if var readback {readback.sourceName=fetched[0].sourceRevision.source.name;readback.ownSource=true;mockNativeWrites.append(readback)}
      print("HM_NATIVE_WRITE_VERIFIED",m.id)
      if m.id=="GLU" {
        let type=HKQuantityType(.bloodGlucose)
        let unit=HKUnit.moleUnit(with:.milli,molarMass:HKUnitMolarMassBloodGlucose).unitDivided(by:.liter())
        let base=end.addingTimeInterval(-86400*5)
        let fixtures=(0..<168).map{i in
          let date=base.addingTimeInterval(-Double(i<158 ? i:158)*120)
          return HKQuantitySample(type:type,quantity:HKQuantity(unit:unit,doubleValue:4.8),start:date,end:date,metadata:[HKMetadataKeyWasUserEntered:true])
        }
        try await store.save(fixtures)
        let original=Set(fixtures.map{"health-"+$0.uuid.uuidString})
        var cursor:Date?=nil,ids=Set<String>(),pages=0
        repeat {
          let page=try await historyPage(metric:m,before:cursor)
          precondition(page.rows.allSatisfy{!$0.daily})
          for row in page.rows {precondition(ids.insert(row.id).inserted)}
          cursor=page.before;pages += 1
          precondition(pages<20)
        } while cursor != nil
        precondition(original.isSubset(of:ids) && pages>=2)
        print("HM_NATIVE_HISTORY_CURSOR_VERIFIED",original.count,pages)
      }
    }
    #endif
    // Only authoritative query results appear; denied reads don't create a
    // synthetic local row. Saving and refreshing are separate outcomes.
    await refresh()
  }

}

extension HealthBridge {
  struct HistoryPage {
    let rows:[HealthDatum]
    let before:Date?
  }
  // Strict end-date cursor; all same-timestamp records at a page boundary are
  // fetched together so no UUID can fall between pages. Chart aggregations
  // never enter this list. The caller cancels/ignores pages when disconnected.
  func historyPage(metric m:Metric,before:Date?) async throws -> HistoryPage {
    guard enabled,available,requestedRead else {return .init(rows:[],before:nil)}
    if (mock || mockEmpty || mockFail) && !ProcessInfo.processInfo.arguments.contains("-uiNativeWriteReal") {
      if mockFail {throw NativeWriteError.denied}
      #if DEBUG && targetEnvironment(simulator)
      if mockDistant && m.id=="GLU" {
        return .init(rows:mockDistantRows.filter{!$0.daily},before:nil)
      }
      #endif
      return .init(rows:values.filter{$0.key==m.id && !$0.daily},before:nil)
    }
    let sleep:[String:Set<Int>]=[
      "sleep":Set([HKCategoryValueSleepAnalysis.asleepUnspecified,.asleepCore,.asleepDeep,.asleepREM].map(\.rawValue)),
      "inBed":[HKCategoryValueSleepAnalysis.inBed.rawValue],"coreSleep":[HKCategoryValueSleepAnalysis.asleepCore.rawValue],
      "deep":[HKCategoryValueSleepAnalysis.asleepDeep.rawValue],"REM":[HKCategoryValueSleepAnalysis.asleepREM.rawValue],
      "awakeSleep":[HKCategoryValueSleepAnalysis.awake.rawValue]]
    let category:[String:HKCategoryTypeIdentifier]=["mindfulness":.mindfulSession,"handwashingDuration":.handwashingEvent,"toothbrushingDuration":.toothbrushingEvent,"standHours":.appleStandHour]
    let spec=detailSpec(m.id)
    let sampleType:HKSampleType?
    if let id=correlationTypes[m.id] {sampleType=HKObjectType.correlationType(forIdentifier:id)}
    else if let spec {sampleType=HKObjectType.quantityType(forIdentifier:spec.identifier)}
    else if m.id=="workoutDuration" {sampleType=HKObjectType.workoutType()}
    else if let id=sleep[m.id] != nil ? HKCategoryTypeIdentifier.sleepAnalysis:category[m.id] {sampleType=HKObjectType.categoryType(forIdentifier:id)}
    else {sampleType=nil}
    guard let type=sampleType else{return .init(rows:[],before:nil)}
    let predicate=before.map{HKQuery.predicateForSamples(withStart:nil,end:$0,options:.strictEndDate)}
    let limit=160
    var fetched=try await samples(type,predicate:predicate,limit:limit)
    try Task.checkCancellation();guard enabled else{throw CancellationError()}
    let boundary=fetched.count==limit ? fetched.last?.endDate:nil
    if let boundary {
      // A date boundary may contain multiple independent records. Query all
      // matching end times; no per-day/time/value deduplication.
      let matching=HKQuery.predicateForSamples(withStart:boundary,end:boundary.addingTimeInterval(0.00001),options:.strictEndDate)
      let tied=try await samples(type,predicate:matching,limit:HKObjectQueryNoLimit)
      fetched.removeAll{$0.endDate==boundary}
      fetched += tied.filter{$0.endDate==boundary}
    }
    try Task.checkCancellation();guard enabled else{throw CancellationError()}
    let defs=(m.fields ?? []).compactMap{detailSpec($0)}
    var seen=Set<UUID>()
    let rows=fetched.compactMap{sample->HealthDatum? in
      guard seen.insert(sample.uuid).inserted else{return nil}
      var row:HealthDatum?
      if let correlation=sample as? HKCorrelation {row=Self.correlatedDatum(correlation,metric:m,definitions:defs)}
      else if let quantity=sample as? HKQuantitySample,let spec {
        if m.id=="GLU" {row=Self.glucoseDatum(quantity)}
        else if quantity.quantity.is(compatibleWith:spec.sourceUnit) {
          let value=quantity.quantity.doubleValue(for:spec.sourceUnit)*spec.factor
          if value.isFinite {row = .init(id:"health-"+sample.uuid.uuidString,key:m.id,unit:m.unit,value:value,date:sample.endDate,note:Self.ownedNote(sample))}
        }
      } else if let workout=sample as? HKWorkout,workout.duration.isFinite {
        row = .init(id:"health-"+sample.uuid.uuidString,key:m.id,unit:m.unit,value:workout.duration/60,date:sample.endDate)
      } else if let category=sample as? HKCategorySample {
        if let allowed=sleep[m.id],!allowed.contains(category.value){return nil}
        if m.id=="standHours",category.value != HKCategoryValueAppleStandHour.stood.rawValue{return nil}
        let value=m.id=="standHours" ? 1:sample.endDate.timeIntervalSince(sample.startDate)/(m.unit=="h" ? 3600:60)
        guard value.isFinite else{return nil}
        row = .init(id:"health-"+sample.uuid.uuidString,key:m.id,unit:m.unit,value:value,date:sample.endDate,note:Self.ownedNote(sample))
      }
      row?.sourceName=sample.sourceRevision.source.name
      row?.ownSource=sample.sourceRevision.source.bundleIdentifier==Bundle.main.bundleIdentifier
      return row
    }
    return .init(rows:rows.sorted{$0.date==$1.date ? $0.id<$1.id:$0.date>$1.date},before:boundary)
  }
}

// MARK: Structured system records (read-only)
extension HealthBridge {
  // The user's explicit connection permits choosing additional read scopes.
  // A person whose store contains only category/structured records must not
  // need a numeric sample to reach this chooser. This does not imply a grant.
  var structuredAccessEnabled:Bool {enabled && available && requestedRead}
  /// A separate explicit permission scope, never included in the regular
  /// numeric overview or background refresh. Food uses constituent read types.
  func requestStructured(_ kind:StructuredKind) async->Bool {
    guard structuredAccessEnabled,kind.available,let type=kind.sampleType else{return false}
    #if DEBUG && targetEnvironment(simulator)
    if (mock || mockEmpty) && ProcessInfo.processInfo.arguments.contains("-uiStructuredFixture"){return true}
    #endif
    let read:Set<HKObjectType>
    if kind.id=="food" {
      read=Set(specs.filter{$0.key.hasPrefix("dietary")}.compactMap{HKObjectType.quantityType(forIdentifier:$0.identifier)})
    } else {read=[type]}
    guard !read.isEmpty else{return false}
    do {
      try await store.requestAuthorization(toShare:[],read:read)
      return enabled && !Task.isCancelled
    } catch {return false}
  }

  private func structuredQuantity(_ quantity:HKQuantity,identifier:String)->(String,String)? {
    guard let spec=specs.first(where:{$0.identifier.rawValue==identifier}),
          let metric=Metric.all.first(where:{$0.id==spec.key}),quantity.is(compatibleWith:spec.sourceUnit) else{return nil}
    let value=quantity.doubleValue(for:spec.sourceUnit)*spec.factor
    guard value.isFinite else{return nil}
    return (metric.title,StructuredWords.number(value)+" "+metricDisplayUnit(metric.unit,metric:metric))
  }

  /// Decode the real SDK sample rather than inferring it from daily totals.
  /// Each record retains the native UUID, start/end, source and type. No
  /// unexplained zero, proxy value or duplicate local record is generated.
  func projectStructured(_ sample:HKSample,kind:StructuredKind,fixtureSource:Bool=false)->StructuredRecord? {
    let w=StructuredWords.self
    var title=kind.title
    var fields:[StructuredField]=[]
    func add(_ label:String,_ value:String) {
      if !value.isEmpty {fields.append(.init(label:label,value:value))}
    }
    func number(_ label:String,_ value:Double,_ unit:String) {
      guard value.isFinite else{return};add(label,w.number(value)+(unit.isEmpty ? "":" "+unit))
    }
    if let category=sample as? HKCategorySample {
      guard category.categoryType.identifier==kind.sampleType?.identifier else{return nil}
      title=kind.categoryValue(category.value)
      add(w.kind,kind.title)
      add(w.quantity,title)
      if category.endDate>category.startDate {add(w.duration,w.durationText(category.endDate.timeIntervalSince(category.startDate)))}
      if kind.categoryName=="MenstrualFlow",let flag=category.metadata?[HKMetadataKeyMenstrualCycleStart] as? NSNumber {
        add(structuredText(["周期开始","週期開始","Cycle start","周期開始","주기 시작","Zyklusbeginn"]),flag.boolValue ? w.present:w.none)
      }
      if kind.categoryName=="SexualActivity",let flag=category.metadata?[HKMetadataKeySexualActivityProtectionUsed] as? NSNumber {
        add(structuredText(["使用保护措施","使用保護措施","Protection used","避妊・保護","보호 수단 사용","Schutz verwendet"]),flag.boolValue ? w.present:w.none)
      }
      if let threshold=category.metadata?[HKMetadataKeyHeartRateEventThreshold] as? HKQuantity {
        let unit=HKUnit.count().unitDivided(by:.minute());if threshold.is(compatibleWith:unit){number(structuredText(["心率阈值","心率閾值","Heart rate threshold","心拍数の閾値","심박수 임계값","Herzfrequenzgrenze"]),threshold.doubleValue(for:unit),"bpm")}
      }
      if let exposure=category.metadata?[HKMetadataKeyAudioExposureLevel] as? HKQuantity {
        let unit=HKUnit.decibelAWeightedSoundPressureLevel();if exposure.is(compatibleWith:unit){number(structuredText(["声音级别","聲音級別","Sound level","音量","소리 수준","Schallpegel"]),exposure.doubleValue(for:unit),"dBA")}
      }
    } else if let food=sample as? HKCorrelation,kind.id=="food" {
      title=(food.metadata?[HKMetadataKeyFoodType] as? String).flatMap{$0.isEmpty ? nil:$0} ?? kind.title
      // Child quantities are whatever HealthKit returned with the user's
      // granted read scope. Do not duplicate them into nutrition metrics.
      for child in food.objects.compactMap({$0 as? HKQuantitySample}).sorted(by:{$0.quantityType.identifier==$1.quantityType.identifier ? $0.uuid.uuidString<$1.uuid.uuidString:$0.quantityType.identifier<$1.quantityType.identifier}) {
        if let (label,value)=structuredQuantity(child.quantity,identifier:child.quantityType.identifier){add(label,value)}
      }
    } else if let workout=sample as? HKWorkout,kind.id=="workouts" {
      title=StructuredNativeNames.workout(workout.workoutActivityType)
      add(w.kind,title)
      add(w.duration,w.durationText(workout.duration))
      let avg=structuredText(["平均","平均","Average","平均","평균","Durchschnitt"])
      let total=structuredText(["合计","合計","Total","合計","합계","Gesamt"])
      var collected=Set<String>()
      for (type,statistics) in workout.allStatistics.sorted(by:{$0.key.identifier<$1.key.identifier}) {
        guard let spec=specs.first(where:{$0.identifier.rawValue==type.identifier}) else{continue}
        let q=spec.cumulative ? statistics.sumQuantity():statistics.averageQuantity()
        if let q,let (label,value)=structuredQuantity(q,identifier:type.identifier) {
          add(label+" · "+(spec.cumulative ? total:avg),value);collected.insert(spec.key)
        }
      }
      if !collected.contains("energy"),let q=workout.totalEnergyBurned,q.is(compatibleWith:.kilocalorie()){
        number(structuredText(["消耗能量","消耗能量","Energy burned","消費エネルギー","소모 에너지","Verbrannte Energie"]),q.doubleValue(for:.kilocalorie()),"kcal")
      }
      if collected.isDisjoint(with:["distance","cyclingDistance","swimmingDistance","wheelchairDistance","downhillDistance","rowingDistance","paddleDistance","skiingDistance","skatingDistance"]),
         let q=workout.totalDistance,q.is(compatibleWith:.meterUnit(with:.kilo)) {
        number(structuredText(["距离","距離","Distance","距離","거리","Distanz"]),q.doubleValue(for:.meterUnit(with:.kilo)),metricDisplayUnit("km"))
      }
      for activity in workout.workoutActivities {
        let label=StructuredNativeNames.workout(activity.workoutConfiguration.activityType)
        add(label,activity.startDate.formatted(date:.abbreviated,time:.shortened)+" · "+w.durationText(activity.duration))
      }
    } else if let audiogram=sample as? HKAudiogramSample,kind.id=="audiogram" {
      let hz=HKUnit.hertz(),db=HKUnit.decibelHearingLevel()
      for point in audiogram.sensitivityPoints.sorted(by:{$0.frequency.doubleValue(for:hz)<$1.frequency.doubleValue(for:hz)}) {
        guard point.frequency.is(compatibleWith:hz) else{continue}
        let frequency=w.number(point.frequency.doubleValue(for:hz))+" Hz"
        if #available(iOS 18.1,*) {
          for test in point.tests {
            guard test.sensitivity.is(compatibleWith:db) else{continue}
            let side=test.side.rawValue==0 ? w.left:test.side.rawValue==1 ? w.right:w.unknown(test.side.rawValue)
            let masked=test.masked ? structuredText(["掩蔽","遮蔽","Masked","マスキングあり","차폐","Maskiert"]):structuredText(["未掩蔽","未遮蔽","Unmasked","マスキングなし","비차폐","Unmaskiert"])
            number(frequency+" · "+side+" · "+masked,test.sensitivity.doubleValue(for:db),"dB HL")
          }
        } else {
          if let q=point.leftEarSensitivity,q.is(compatibleWith:db){number(frequency+" · "+w.left,q.doubleValue(for:db),"dB HL")}
          if let q=point.rightEarSensitivity,q.is(compatibleWith:db){number(frequency+" · "+w.right,q.doubleValue(for:db),"dB HL")}
        }
      }
    } else if #available(iOS 18.0,*),let mood=sample as? HKStateOfMind,kind.id=="stateOfMind" {
      title=StructuredNativeNames.mood(mood.valenceClassification.rawValue)
      let type=mood.kind.rawValue==1 ? structuredText(["当下感受","當下感受","Momentary emotion","その時の感情","순간 감정","Momentanes Gefühl"]):mood.kind.rawValue==2 ? structuredText(["当天心情","當天心情","Daily mood","その日の気分","하루 기분","Tagesstimmung"]):w.unknown(mood.kind.rawValue)
      add(w.kind,type)
      number(structuredText(["愉悦度","愉悅度","Valence","感情価","감정가","Valenz"]),mood.valence,"")
      add(w.quantity,title)
      add(w.labels,mood.labels.map{StructuredNativeNames.lookup(StructuredNativeNames.moodLabels,$0.rawValue)}.joined(separator:", "))
      add(w.associations,mood.associations.map{StructuredNativeNames.lookup(StructuredNativeNames.moodAssociations,$0.rawValue)}.joined(separator:", "))
    } else if #available(iOS 18.0,*),let assessment=sample as? HKGAD7Assessment,kind.id=="gad7" {
      add(structuredText(["记录得分","記錄得分","Recorded score","記録スコア","기록 점수","Erfasster Wert"]),String(assessment.score))
      add(structuredText(["系统筛查分类","系統篩查分類","Recorded screening classification","記録された評価分類","기록된 선별 분류","Erfasste Screening-Klassifikation"]),StructuredNativeNames.assessmentRisk(assessment.risk.rawValue,phq:false))
      for (index,answer) in assessment.answers.enumerated() {
        add(structuredText(["问题","問題","Question","質問","문항","Frage"])+" "+String(index+1),StructuredNativeNames.assessmentAnswer(answer.rawValue))
      }
    } else if #available(iOS 18.0,*),let assessment=sample as? HKPHQ9Assessment,kind.id=="phq9" {
      add(structuredText(["记录得分","記錄得分","Recorded score","記録スコア","기록 점수","Erfasster Wert"]),String(assessment.score))
      add(structuredText(["系统筛查分类","系統篩查分類","Recorded screening classification","記録された評価分類","기록된 선별 분류","Erfasste Screening-Klassifikation"]),StructuredNativeNames.assessmentRisk(assessment.risk.rawValue,phq:true))
      for (index,answer) in assessment.answers.enumerated() {
        add(structuredText(["问题","問題","Question","質問","문항","Frage"])+" "+String(index+1),StructuredNativeNames.assessmentAnswer(answer.rawValue))
      }
    } else if let ecg=sample as? HKElectrocardiogram,kind.id=="ecg" {
      title=StructuredNativeNames.ecg(ecg.classification.rawValue)
      add(structuredText(["系统分类","系統分類","Recorded classification","記録された分類","기록된 분류","Erfasste Klassifikation"]),title)
      let hr=HKUnit.count().unitDivided(by:.minute())
      if let q=ecg.averageHeartRate,q.is(compatibleWith:hr){number(structuredText(["平均心率","平均心率","Average heart rate","平均心拍数","평균 심박수","Mittlere Herzfrequenz"]),q.doubleValue(for:hr),"bpm")}
      if let q=ecg.samplingFrequency,q.is(compatibleWith:.hertz()){number(structuredText(["采样频率","取樣頻率","Sampling frequency","サンプリング周波数","샘플링 주파수","Abtastfrequenz"]),q.doubleValue(for:.hertz()),"Hz")}
      add(w.sampleCount,String(ecg.numberOfVoltageMeasurements))
      add(structuredText(["伴随症状","伴隨症狀","Symptoms","症状","증상","Symptome"]),ecg.symptomsStatus.rawValue==1 ? w.none:ecg.symptomsStatus.rawValue==2 ? w.present:w.unspecified)
    } else if let heartbeat=sample as? HKHeartbeatSeriesSample,kind.id=="heartbeat" {
      add(w.sampleCount,String(heartbeat.count))
      add(w.duration,w.durationText(heartbeat.endDate.timeIntervalSince(heartbeat.startDate)))
    } else {return nil}
    let sourceName:String
    let own:Bool
    if fixtureSource {
      sourceName=structuredText(["模拟测试来源","模擬測試來源","Synthetic fixture","テスト用データ","테스트 데이터","Testdatensatz"]);own=false
    } else {
      sourceName=sample.sourceRevision.source.name
      own=sample.sourceRevision.source.bundleIdentifier==Bundle.main.bundleIdentifier
    }
    return .init(id:sample.uuid,kind:kind,start:sample.startDate,end:sample.endDate,sourceName:sourceName,ownSource:own,title:title,fields:fields,sample:sample)
  }

  /// Paged, read-only native samples, never chart aggregates. A tie at the
  /// strict end-date boundary is read completely to retain all native UUIDs.
  func structuredPage(_ kind:StructuredKind,before:Date?) async throws->StructuredPage {
    guard structuredAccessEnabled,kind.available,let type=kind.sampleType else{throw CancellationError()}
    #if DEBUG && targetEnvironment(simulator)
    if (mock || mockEmpty) && ProcessInfo.processInfo.arguments.contains("-uiStructuredFixture") {
      if before != nil{return .init(rows:[],before:nil)}
      let fixture=try structuredFixtures(kind)
      if fixture.isEmpty {knownReadableStructuredKindIDs.remove(kind.id)}else{knownReadableStructuredKindIDs.insert(kind.id)}
      return .init(rows:fixture,before:nil)
    }
    #endif
    let predicate=before.map{HKQuery.predicateForSamples(withStart:nil,end:$0,options:.strictEndDate)}
    let limit=80
    var loaded:[HKSample]
    do {loaded=try await samples(type,predicate:predicate,limit:limit)}
    catch {
      if before==nil,Self.refreshStatus(error) == .unavailable{knownReadableStructuredKindIDs.remove(kind.id)}
      throw error
    }
    try Task.checkCancellation();guard structuredAccessEnabled else{throw CancellationError()}
    let cursor=loaded.count==limit ? loaded.last?.endDate:nil
    if let cursor {
      let ties=try await samples(type,predicate:HKQuery.predicateForSamples(withStart:cursor,end:cursor.addingTimeInterval(0.00001),options:.strictEndDate),limit:HKObjectQueryNoLimit)
      loaded.removeAll{$0.endDate==cursor};loaded += ties.filter{$0.endDate==cursor}
    }
    try Task.checkCancellation();guard enabled else{throw CancellationError()}
    var seen=Set<UUID>()
    let rows=loaded.filter{seen.insert($0.uuid).inserted}.compactMap{projectStructured($0,kind:kind)}
    if !rows.isEmpty {knownReadableStructuredKindIDs.insert(kind.id)}
    else if before==nil{knownReadableStructuredKindIDs.remove(kind.id)}
    return .init(rows:rows.sorted{$0.end==$1.end ? $0.id.uuidString<$1.id.uuidString:$0.end>$1.end},before:cursor)
  }

  /// Query waveform or heartbeat timing only when a user opens that record.
  /// No background waveform reads, no numeric diagnosis and no local copy.
  func structuredSeries(_ record:StructuredRecord) async throws->[StructuredPoint] {
    guard structuredAccessEnabled else{throw CancellationError()}
    #if DEBUG && targetEnvironment(simulator)
    if (mock || mockEmpty) && ProcessInfo.processInfo.arguments.contains("-uiStructuredFixture"),record.sample == nil {
      if record.kind.id=="ecg" {
        return (0..<300).map{i in .init(x:Double(i)*0.01,y:sin(Double(i)*0.22)*80)}
      }
      if record.kind.id=="heartbeat" {
        return (0..<8).map{i in .init(x:Double(i)*0.8,y:0,gap:i==4)}
      }
    }
    #endif
    var result:[StructuredPoint]=[]
    if let ecg=record.sample as? HKElectrocardiogram {
      let query=HKElectrocardiogramQueryDescriptor(ecg)
      for try await m in query.results(for:store) {
        try Task.checkCancellation();guard enabled else{throw CancellationError()}
        if let q=m.quantity(for:.appleWatchSimilarToLeadI) {
          let value=q.doubleValue(for:.voltUnit(with:.micro))
          if m.timeSinceSampleStart.isFinite && value.isFinite {result.append(.init(x:m.timeSinceSampleStart,y:value))}
        }
      }
    } else if let heartbeat=record.sample as? HKHeartbeatSeriesSample {
      let query=HKHeartbeatSeriesQueryDescriptor(heartbeat)
      for try await m in query.results(for:store) {
        try Task.checkCancellation();guard enabled else{throw CancellationError()}
        if m.timeIntervalSinceStart.isFinite {result.append(.init(x:m.timeIntervalSinceStart,y:0,gap:m.precededByGap))}
      }
    }
    return result
  }
}

#if DEBUG && targetEnvironment(simulator)
extension HealthBridge {
  func structuredFixtures(_ kind:StructuredKind)throws->[StructuredRecord] {
    let end=Date(),start=end.addingTimeInterval(-1800)
    let samplesToProject:[HKSample]
    if let category=kind.sampleType as? HKCategoryType {
      let valid:[String:Int]=["Event":0,"Severity":2,"Presence":0,"VaginalBleeding":2,"AppetiteChanges":2,"AppleStandHour":0,"AppleWalkingSteadinessEvent":1,"CervicalMucusQuality":3,"Contraceptive":6,"EnvironmentalAudioExposureEvent":1,"HeadphoneAudioExposureEvent":1,"LowCardioFitnessEvent":1,"MenopausalState":2,"OvulationTestResult":2,"PregnancyTestResult":1,"ProgesteroneTestResult":2,"SleepAnalysis":3]
      guard let code=valid[kind.valueKind] else{throw NativeWriteError.unsupported}
      precondition(kind.categoryValue(code) != StructuredWords.unknown(code))
      if kind.categoryName=="SleepAnalysis" {
        samplesToProject=(0...5).map{i in
          let a=start.addingTimeInterval(Double(i)*300)
          return HKCategorySample(type:category,value:i,start:a,end:a.addingTimeInterval(300))
        }
      } else {
        // Respect each SDK type's own true duration restrictions rather than
        // passing an arbitrary interval to an instantaneous state sample.
        var duration:TimeInterval=1800
        if category.isMaximumDurationRestricted {duration=min(duration,category.maximumAllowedDuration)}
        if category.isMinimumDurationRestricted {duration=max(duration,category.minimumAllowedDuration)}
        var metadata:[String:Any]=[:]
        if kind.categoryName=="MenstrualFlow"{metadata[HKMetadataKeyMenstrualCycleStart]=true}
        if kind.categoryName=="SexualActivity"{metadata[HKMetadataKeySexualActivityProtectionUsed]=true}
        samplesToProject=[HKCategorySample(type:category,value:code,start:end.addingTimeInterval(-duration),end:end,metadata:metadata)]
      }
    } else if kind.id=="food" {
      let protein=HKQuantitySample(type:HKQuantityType(.dietaryProtein),quantity:HKQuantity(unit:.gram(),doubleValue:10),start:start,end:end)
      let energy=HKQuantitySample(type:HKQuantityType(.dietaryEnergyConsumed),quantity:HKQuantity(unit:.kilocalorie(),doubleValue:120),start:start,end:end)
      let food=HKCorrelation(type:HKCorrelationType(.food),start:start,end:end,objects:[protein,energy],metadata:[HKMetadataKeyFoodType:"Synthetic meal"])
      samplesToProject=[food]
    } else if kind.id=="workouts" {
      samplesToProject=[HKWorkout(activityType:.running,start:start,end:end,duration:1500,totalEnergyBurned:HKQuantity(unit:.kilocalorie(),doubleValue:160),totalDistance:HKQuantity(unit:.meterUnit(with:.kilo),doubleValue:3.2),metadata:nil)]
    } else if kind.id=="audiogram" {
      let point=try HKAudiogramSensitivityPoint(frequency:HKQuantity(unit:.hertz(),doubleValue:1000),leftEarSensitivity:HKQuantity(unit:.decibelHearingLevel(),doubleValue:10),rightEarSensitivity:HKQuantity(unit:.decibelHearingLevel(),doubleValue:15))
      samplesToProject=[HKAudiogramSample(sensitivityPoints:[point],start:start,end:end,metadata:nil)]
    } else if #available(iOS 18.0,*),kind.id=="stateOfMind" {
      samplesToProject=[HKStateOfMind(date:end,kind:.momentaryEmotion,valence:0.5,labels:[.calm],associations:[.family])]
    } else if #available(iOS 18.0,*),kind.id=="gad7" {
      samplesToProject=[HKGAD7Assessment(date:end,answers:Array(repeating:.notAtAll,count:7))]
    } else if #available(iOS 18.0,*),kind.id=="phq9" {
      samplesToProject=[HKPHQ9Assessment(date:end,answers:Array(repeating:.notAtAll,count:9))]
    } else if ["ecg","heartbeat"].contains(kind.id) {
      // The SDK has no public ECG sample initializer, nor a heartbeat series
      // sample initializer. Exercise only the synthetic renderer here; do
      // not imply these fixtures are real provider samples.
      return [.init(id:UUID(),kind:kind,start:start,end:end,sourceName:"Synthetic renderer fixture",ownSource:false,title:kind.title,fields:[],sample:nil)]
    } else {throw NativeWriteError.unsupported}
    let rows=samplesToProject.compactMap{projectStructured($0,kind:kind,fixtureSource:true)}
    precondition(rows.count==samplesToProject.count && zip(rows,samplesToProject).allSatisfy{$0.id==$1.uuid && $0.start==$1.startDate && $0.end==$1.endDate})
    if kind.id=="food" {precondition(rows[0].fields.count==2 && rows[0].title=="Synthetic meal")}
    if kind.id=="workouts" {precondition(rows[0].title==StructuredNativeNames.workout(.running) && rows[0].fields.contains{$0.value.contains("160")} && rows[0].fields.contains{$0.value.contains("3.2")})}
    if kind.id=="audiogram" {precondition(rows[0].fields.count==2 && rows[0].fields.contains{$0.value.contains("10")} && rows[0].fields.contains{$0.value.contains("15")})}
    if kind.id=="gad7" || kind.id=="phq9" {precondition(rows[0].fields.count==(kind.id=="gad7" ? 9:11))}
    if kind.id=="stateOfMind" {precondition(rows[0].fields.contains{$0.value==StructuredNativeNames.lookup(StructuredNativeNames.moodLabels,7)})}
    return rows.sorted{$0.end>$1.end}
  }
  func verifyStructuredFixtures() throws {
    let types=StructuredKind.supported
    precondition(Set(types.map(\.id)).count==types.count)
    precondition(types.allSatisfy{$0.names.count==6})
    for kind in types {precondition(!(try! structuredFixtures(kind)).isEmpty,kind.id)}
  }
}
#endif
