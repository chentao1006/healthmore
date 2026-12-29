import Foundation
import HealthKit
// Minimal synthetic definitions for compiling the actual HealthBridge and Language source.
struct Metric {
  var id:String; var unit:String; var group:[String]=["","","Body"]; var name:[String]=["","","Body"]
  var fields:[String]? = nil; var aliases:[String]? = nil
  var categoryKey:String { group[2] }
  static let all:[Metric] = [.init(id:"BP",unit:"mmHg",fields:["SBP","DBP"]),.init(id:"SBP",unit:"mmHg"),.init(id:"DBP",unit:"mmHg")]
}
final class Reading { var id:UUID=UUID(); var key=""; var unit=""; var raw=0.0; var value=0.0; var date=Date(); var note=""; var mealContext: String? = nil; var secondary: Double? = nil }
import Foundation
@MainActor @main struct AggregationCheck {
  static func main() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    let start = cal.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 23, minute: 30))!
    let second = start.addingTimeInterval(1800)
    let firstInterval = DateInterval(start:start,end:start.addingTimeInterval(7200))
    let overlap = DateInterval(start:second,end:second.addingTimeInterval(1800))
    precondition(HealthBridge.unionDuration([firstInterval,overlap]) == 7200)
    let split = HealthBridge.splitByDay([firstInterval,overlap],calendar:cal)
    precondition(split.count == 2)
    let durations = split.sorted { $0.key < $1.key }.map { HealthBridge.unionDuration($0.value) }
    precondition(durations == [1800,5400])
    var dst = Calendar(identifier:.gregorian)
    dst.timeZone = TimeZone(identifier:"America/Los_Angeles")!
    let spring = dst.date(from:DateComponents(year:2026,month:3,day:8,hour:0))!
    let next = dst.date(byAdding:.day,value:1,to:spring)!
    precondition(next.timeIntervalSince(spring) == 23*3600)
    precondition(HealthBridge.splitByDay([DateInterval(start:spring,end:next)],calendar:dst).values.first!.first!.duration == 23*3600)
    let type = HKObjectType.quantityType(forIdentifier: .bloodGlucose)!
    let mmolL = HKUnit.moleUnit(with: .milli, molarMass: HKUnitMolarMassBloodGlucose).unitDivided(by: .liter())
    let mgDL = HKUnit.gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci))
    let older = HKQuantitySample(type:type, quantity:HKQuantity(unit:mmolL,doubleValue:6.8),start:start,end:start)
    let newer = HKQuantitySample(type:type, quantity:HKQuantity(unit:mmolL,doubleValue:4.7),start:second,end:second,metadata:[HKMetadataKeyBloodGlucoseMealTime:HKBloodGlucoseMealTime.preprandial.rawValue])
    let middle = HKQuantitySample(type:type, quantity:HKQuantity(unit:mgDL,doubleValue:90.07794),start:start.addingTimeInterval(600),end:start.addingTimeInterval(600),metadata:[HKMetadataKeyBloodGlucoseMealTime:HKBloodGlucoseMealTime.postprandial.rawValue])
    let health = [older, newer, middle].compactMap(HealthBridge.glucoseDatum)
    let merged = DisplayReading.merged([],health)
    precondition(health.count == 3 && Set(health.map(\.key)) == ["GLU"])
    precondition(health[1].mealContext == .beforeMeal && health[2].mealContext == .afterMeal)
    precondition(abs(health[2].value-5.0) < 0.001)
    precondition(merged.first?.id == health[1].id && abs(merged.first!.value-4.7) < 0.0001)
    precondition(canonicalMetricID("FPG") == "GLU" && canonicalMetricID("PPG") == "GLU")
    precondition(effectiveMealContext(for:"FPG",explicit:nil) == .fasting)
    precondition(effectiveMealContext(for:"PPG",explicit:nil) == .afterMeal)
    precondition(effectiveMealContext(for:"FPG",explicit:"unspecified") == .unspecified)
    precondition(effectiveMealContext(for:"GLU",explicit:nil) == nil)
    precondition(metricDisplayUnit("bpm",localeTag:"zh-Hans")=="次/分")
    precondition(metricDisplayUnit("mmol/L",localeTag:"zh-Hans")=="毫摩尔/升")
    precondition(metricDisplayUnit("mmol/L",localeTag:"en")=="mmol/L")
    precondition(metricDisplayUnit("steps",localeTag:"ja")=="歩")
    precondition(metricDisplayUnit("steps",localeTag:"ko")=="걸음")
    precondition(metricDisplayUnit("steps",localeTag:"de")=="Schritte")
    precondition(normalizedMetricName("Blood-Glucose") == normalizedMetricName("blood glucose"))
    // Actual production refresh reducer: one query failure must not erase unrelated
    // verified readings; successful empty/explicit denied remain authoritative.
    let priorGLU=HealthDatum(id:"old-glu",key:"GLU",unit:"mmol/L",value:4.7,date:start)
    let priorBP=HealthDatum(id:"old-bp",key:"BP",unit:"mmHg",value:128,date:start,secondary:85)
    let weight=HealthDatum(id:"new-weight",key:"weight",unit:"kg",value:70,date:second)
    let partial=HealthRefreshMerge.apply(previous:[priorGLU,priorBP],known:["GLU","BP"],pieces:[.init(keys:["GLU"],rows:[],status:.temporaryFailure),.init(keys:["BP"],rows:[],status:.temporaryFailure),.init(keys:["weight"],rows:[weight],status:.updated)])
    precondition(partial.rows.count==3 && partial.stale==["GLU","BP"] && partial.knownReadable==["GLU","BP","weight"] && partial.failed)
    let empty=HealthRefreshMerge.apply(previous:partial.rows,known:partial.knownReadable,pieces:[.init(keys:["GLU"],rows:[],status:.updated),.init(keys:["BP"],rows:[],status:.unavailable),.init(keys:["weight"],rows:[weight],status:.updated)])
    precondition(empty.rows.count==1 && empty.rows.first?.key=="weight" && empty.knownReadable.contains("GLU") && !empty.knownReadable.contains("BP") && empty.stale.isEmpty && !empty.failed)
    let locked=NSError(domain:HKErrorDomain,code:HKError.Code.errorDatabaseInaccessible.rawValue)
    let denied=NSError(domain:HKErrorDomain,code:HKError.Code.errorAuthorizationDenied.rawValue)
    let noData=NSError(domain:HKErrorDomain,code:HKError.Code.errorNoData.rawValue)
    guard case .temporaryFailure=HealthBridge.refreshStatus(locked),case .unavailable=HealthBridge.refreshStatus(denied),case .updated=HealthBridge.refreshStatus(noData) else{fatalError("incorrect refresh classification")}
    #if DEBUG && targetEnvironment(simulator)
    HealthBridge().verifyCorrelation()
    let manual=Reading();manual.key="BP";manual.raw=128;manual.value=128;manual.secondary=85;manual.unit="mmHg"
    let paired=DisplayReading(manual);precondition(paired.value==128 && paired.secondary==85 && paired.key=="BP")
    #endif
    print("HealthKit checks passed: overlap union, midnight split, DST, unified glucose latest+meal context/molar mass, six-locale unit labels; paired blood pressure correlation; per-metric temporary failure, empty and denied refresh policies")
  }
}
