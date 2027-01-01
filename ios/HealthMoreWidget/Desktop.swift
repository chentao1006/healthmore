import SwiftUI
import AppIntents
import WidgetKit

struct DesktopItem: Codable, Equatable {
  struct Point: Codable, Equatable {
    let time: Date
    let value: Double
    var secondary: Double? = nil
  }
  let id: String
  let name: String
  let reading: String
  let unit: String?
  var aliases: [String]? = nil
  var iconSymbol: String? = nil
  var source: String? = nil
  var category: String? = nil
  var categoryRank: Int? = nil
  var colorKey: String? = nil
  var canQuickRecord: Bool? = nil
  var cardTrend: CardMiniTrend? = nil
  var pinRank: Int? = nil
  let points: [Point]
  static let group = "group.com.ct106.healthmore"
  static var file: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:group)?
      .appendingPathComponent("desktop-v1.json")
  }
  static func selected(_ id: String?, in items: [DesktopItem]) -> DesktopItem? {
    guard let id else { return nil }
    return items.first { $0.id == id }
  }
  static func load() -> [DesktopItem] {
    guard let file, let bytes = try? Data(contentsOf:file) else {return []}
    return (try? JSONDecoder().decode([DesktopItem].self,from:bytes)) ?? []
  }
}

@MainActor final class DesktopRouter: ObservableObject {
  static let shared = DesktopRouter()
  struct Request: Identifiable {
    let id=UUID()
    let metric:String
    let add:Bool
  }
  @Published var request:Request?
  func open(_ metric:String, add:Bool) { request=Request(metric:metric,add:add) }
}

struct DesktopOpen:AppIntent {
  static let title:LocalizedStringResource="Open HealthMore"
  static let isDiscoverable=false
  static let openAppWhenRun=true
  @Parameter(title:"Metric") var key:String
  @Parameter(title:"Quick record") var add:Bool
  init() {}
  init(_ key:String,add:Bool) { self.key=key;self.add=add }
  @MainActor func perform() async throws -> some IntentResult {
    DesktopRouter.shared.open(key,add:add)
    return .result()
  }
}

// HealthKit exposes measurement identifiers, not the Health app’s private icon catalog.
// Use one semantic map of public SF Symbols in both the app and widget, with
// availability checks and a guaranteed fallback on older supported OS versions.
enum DesktopMetricIcon {
  private static let groups: [(String, [String])] = [
    ("ruler.fill", ["height", "waist", "hip", "walkingStepLength", "runningStrideLength"]),
    ("scalemass.fill", ["weight", "lean", "boneMass", "bodyWaterMass"]),
    ("figure.stand", ["BMI", "fat", "standTime", "standHours"]),
    ("thermometer.variable", ["wristTemp", "basalTemp", "skinTempDelta", "temp", "waterTemp"]),
    ("hand.raised.fill", ["EDA"]),
    ("heart.fill", ["HR", "RHR", "walkingHR", "BP", "SBP", "DBP"]),
    ("drop.fill", ["SpO2", "peripheralPerfusion", "bloodAlcohol", "dietaryWater", "dietaryFat", "dietarySaturatedFat", "dietaryMonoFat", "dietaryPolyFat", "dietaryUnsaturatedFat", "dietaryTransFat"]),
    ("lungs.fill", ["RR", "FVC", "FEV1", "sleepBreathingDisturbances"]),
    ("waveform.path.ecg", ["HRV_SDNN", "HRV_RMSSD", "HRRecovery", "AFibBurden"]),
    ("heart.circle.fill", ["VO2max"]),
    ("shoeprints.fill", ["steps", "stepsCadence"]),
    ("figure.walk", ["distance", "walkingSpeed", "sixMinuteWalkDistance", "moveTime"]),
    ("flame.fill", ["energy", "basalEnergy", "basalMetabolicRate", "totalEnergy", "dietaryEnergy", "dietaryEnergyFromFat"]),
    ("figure.run", ["exercise", "runningSpeed", "workoutDuration"]),
    ("stairs", ["floors", "stairAscentSpeed", "stairDescentSpeed"]),
    ("bicycle", ["cyclingDistance", "cyclingSpeed", "cyclingCadence", "cyclingPower", "cyclingFTP"]),
    ("figure.pool.swim", ["swimmingDistance", "swimmingStrokes"]),
    ("figure.roll", ["wheelchairDistance", "wheelchairPushes"]),
    ("figure.rower", ["rowingDistance", "rowingSpeed"]),
    ("figure.skiing.crosscountry", ["skiingDistance", "crossCountrySkiingSpeed"]),
    ("figure.skiing.downhill", ["downhillDistance"]),
    ("figure.skating", ["skatingDistance"]),
    ("figure.open.water.swim", ["paddleDistance", "paddleSpeed"]),
    ("bolt.fill", ["runningPower", "activityPower", "workoutEffort", "estimatedWorkoutEffort", "physicalEffort", "nikeFuel"]),
    ("speedometer", ["activitySpeed"]),
    ("mountain.2.fill", ["elevationGain"]),
    ("figure.walk.motion", ["walkingAsymmetry", "walkingDoubleSupport", "walkingSteadiness", "groundContactTime"]),
    ("arrow.up.and.down", ["verticalOscillation"]),
    ("figure.fall", ["fallenCount"]),
    ("bed.double.fill", ["sleep", "inBed"]),
    ("moon.zzz.fill", ["deep", "coreSleep"]),
    ("moon.stars.fill", ["REM"]),
    ("eyes", ["awakeSleep"]),
    ("waveform.path.ecg.rectangle.fill", ["FPG", "PPG", "GLU"]),
    ("syringe.fill", ["insulinDelivery"]),
    ("wind", ["PEF"]),
    ("inhaler.fill", ["inhalerUsage"]),
    ("sun.max.fill", ["daylight", "uvIndex"]),
    ("ear.fill", ["environmentAudio"]),
    ("headphones", ["headphoneAudio"]),
    ("speaker.slash.fill", ["soundReduction"]),
    ("water.waves", ["underwaterDepth"]),
    ("brain.head.profile", ["mindfulness"]),
    ("hands.sparkles.fill", ["handwashingDuration"]),
    ("mouth.fill", ["toothbrushingDuration"]),
    ("wineglass.fill", ["alcoholBeverages"]),
    ("fork.knife", ["dietaryCarbs", "dietaryProtein", "dietaryCholesterol", "dietarySugar"]),
    ("leaf.fill", ["dietaryFiber"]),
    ("cup.and.saucer.fill", ["dietaryCaffeine"]),
    ("carrot.fill", ["dietaryCalcium", "dietaryChloride", "dietaryCopper", "dietaryIron", "dietaryMagnesium", "dietaryManganese", "dietaryPhosphorus", "dietaryPotassium", "dietarySodium", "dietaryZinc", "dietaryBiotin", "dietaryChromium", "dietaryFolate", "dietaryFolicAcid", "dietaryIodine", "dietaryMolybdenum", "dietarySelenium", "dietaryVitaminA", "dietaryVitaminB12", "dietaryVitaminD", "dietaryVitaminK", "dietaryNiacin", "dietaryPantothenicAcid", "dietaryRiboflavin", "dietaryThiamin", "dietaryVitaminB6", "dietaryVitaminC", "dietaryVitaminE"]),
  ]
  private static let byID = Dictionary(uniqueKeysWithValues: groups.flatMap { symbol, ids in ids.map { ($0, symbol) } })
  private static let categoryFallback: [String: String] = [
    "Body":"figure.stand", "Vitals":"heart.fill", "Glucose":"waveform.path.ecg.rectangle.fill",
    "Activity":"figure.walk", "Mobility":"figure.walk", "Sleep":"bed.double.fill",
    "Respiratory":"lungs.fill", "Environment":"sun.max.fill", "Wellbeing":"heart.text.square.fill",
    "Nutrition":"leaf.fill", "Dietary intake":"carrot.fill", "Cardiovascular":"waveform.path.ecg"
  ]
  private static let available = Set((groups.map(\.0) + Array(categoryFallback.values) + ["cross.case.fill", "heart.fill"]).filter {
    UIImage(systemName: $0) != nil
  })
  static func hasMapping(_ id: String) -> Bool { byID[id] != nil }
  static func preferredSymbol(for id: String) -> String? { byID[id] }
  static func systemSymbol(id: String, categoryKey: String) -> String {
    let preferred = byID[id]
    if let preferred, available.contains(preferred) { return preferred }
    if let fallback = categoryFallback[categoryKey], available.contains(fallback) { return fallback }
    return available.contains("cross.case.fill") ? "cross.case.fill" : "heart.fill"
  }
  // Legacy widget snapshots may contain a stale or nonexistent symbol.
  static func availableSymbol(_ name: String?) -> String {
    if let name, UIImage(systemName: name) != nil { return name }
    return "cross.case.fill"
  }
}

// Shared native metric colors, used by the app and its widget extension.
enum DesktopMetricPalette {
  private static func adaptive(_ light: (Double, Double, Double), _ dark: (Double, Double, Double)) -> Color {
    Color(uiColor: UIColor { trait in
      let rgb = trait.userInterfaceStyle == .dark ? dark : light
      return UIColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
    })
  }
  private static func contrastColor(_ light: UInt32, _ dark: UInt32) -> Color {
    func rgb(_ code: UInt32) -> (Double, Double, Double) {
      (Double((code >> 16) & 255) / 255, Double((code >> 8) & 255) / 255, Double(code & 255) / 255)
    }
    return adaptive(rgb(light), rgb(dark))
  }
  static func color(categoryKey: String, isSupplemental: Bool) -> Color {
    if isSupplemental {
      // Distinct, semantic palettes with >=4.9:1 light / >=6.9:1 dark against grouped surfaces.
      switch categoryKey {
      case "CBC": return contrastColor(0xB3263C, 0xFF9BAA)
      case "Coagulation": return contrastColor(0x853542, 0xF4B2BD)
      case "Pancreas": return contrastColor(0x865111, 0xF2BC81)
      case "Glucose": return contrastColor(0xAE4700, 0xFFAE65)
      case "Lipids": return contrastColor(0x876300, 0xF6D16B)
      case "Kidney": return contrastColor(0x1D5FB8, 0x91BFFF)
      case "Urinalysis": return contrastColor(0x00718A, 0x81D5E8)
      case "Electrolytes": return contrastColor(0x08746B, 0x6DDCCB)
      case "Thyroid": return contrastColor(0x4B50A7, 0xB4B8FF)
      case "Hormones": return contrastColor(0x7B419C, 0xD8A8F1)
      case "Nutrition": return contrastColor(0x226C3A, 0x95D5A7)
      case "Cardiovascular": return contrastColor(0xA02F72, 0xF5A1CD)
      case "Inflammation": return contrastColor(0xA94732, 0xFFAB95)
      case "Liver": return contrastColor(0x5F681B, 0xD7E28A)
      default: break
      }
    }
    switch categoryKey {
    case "Body", "Respiratory": return .teal
    case "Sleep", "Custom", "Thyroid": return .indigo
    case "Activity", "Nutrition", "Dietary intake", "Mobility": return .green
    case "Environment": return .orange
    case "Glucose": return .pink
    case "Wellbeing": return .mint
    case "CBC": return .red
    case "Lipids": return adaptive((0.72,0.40,0.04),(1.0,0.72,0.18))
    case "Liver": return adaptive((0.36,0.49,0.08),(0.70,0.80,0.28))
    case "Kidney": return .blue
    case "Urinalysis": return adaptive((0.04,0.48,0.68),(0.26,0.78,0.92))
    case "Electrolytes": return adaptive((0.02,0.52,0.46),(0.22,0.84,0.69))
    case "Hormones": return .purple
    case "Cardiovascular": return .pink
    case "Inflammation": return adaptive((0.84,0.27,0.16),(1.0,0.43,0.30))
    default: return .pink
    }
  }
}

/// Small, subdued native-style preview. The full chart remains the place for
/// detailed units, time axes and statistics. Every mark comes from known data.
struct CardMiniTrend: Codable, Equatable {
  static func isVisible(id:String,categoryKey:String,paired:Bool)->Bool {
    categoryKey != "Sleep" && id != "VO2max"
  }
  struct Observation: Codable, Equatable {let date:Date;let value:Double;var secondary:Double?=nil}
  struct RangeMark: Codable, Equatable {let date:Date;let low:Double;let high:Double}
  let points:[Observation]
  let ranges:[RangeMark]
  // Optional for backward decoding of existing widget projections.
  let dailyColumns:Bool?
  let maxGap:TimeInterval
  let lower:Double
  let upper:Double
  var latest:Observation? {points.last}
  var paired:Bool {points.contains{$0.secondary != nil}}
  var scalarSegments:[(Observation,Observation)] {Array(zip(points,points.dropFirst()))}
  var firstDate:Date? {ranges.first?.date ?? points.first?.date}
  init(_ records:[Observation],rangePreview:Bool,paired:Bool=false,dailyColumns:Bool=false,calendar:Calendar = .autoupdatingCurrent) {
    // Callers provide the existing newest-first readings. Use bounded history,
    // never a synthetic series or extrapolated dates.
    let input=Array(records.prefix(240)).filter{$0.value.isFinite && $0.date.timeIntervalSinceReferenceDate.isFinite && (!paired || $0.secondary?.isFinite == true)}
    var seen=Set<Date>()
    let distinct=input.filter{seen.insert($0.date).inserted}.reversed()
    let known=Array(distinct)
    self.dailyColumns=dailyColumns && !paired ? true:nil
    let scalar:[Observation]
    if self.dailyColumns==true,let latest=known.last {
      let today=calendar.startOfDay(for:latest.date)
      let start=calendar.date(byAdding:.day,value:-6,to:today) ?? today
      scalar=known.filter{$0.date>=start}
    } else {scalar=Array(known.suffix(7))}
    var bars:[RangeMark]=[]
    if rangePreview,self.dailyColumns != true,!paired,known.count>=12,let first=known.first,let last=known.last {
      let duration=last.date.timeIntervalSince(first.date)
      if duration>0 {
        var bins=[[Observation]](repeating:[],count:8)
        for p in known {
          let slot=min(7,max(0,Int(p.date.timeIntervalSince(first.date)/duration*8)))
          bins[slot].append(p)
        }
        bars=bins.compactMap { bin in
          // A singleton becomes a dot; only a genuine min/max difference
          // creates a range.
          guard let a=bin.first,let b=bin.last,
                let lo=bin.map(\.value).min(),let hi=bin.map(\.value).max() else{return nil}
          return RangeMark(date:a.date.addingTimeInterval(b.date.timeIntervalSince(a.date)/2),low:lo,high:hi)
        }
      }
    }
    ranges=bars
    points=bars.isEmpty ? scalar : (known.last.map{[$0]} ?? [])
    let gaps=zip(scalar,scalar.dropFirst()).map{$1.date.timeIntervalSince($0.date)}.filter{$0>0}.sorted()
    // Preserve the serialized field for old widget snapshots. All real adjacent samples are connected.
    maxGap=gaps.last ?? 0
    let values=points.flatMap{p in [p.value]+(p.secondary.map{[$0]} ?? [])}+bars.flatMap{[$0.low,$0.high]}
    let lo=values.min() ?? 0,hi=values.max() ?? 1
    if self.dailyColumns==true {
      lower=min(0,lo);upper=max(0.005,hi)
      return
    }
    let center=lo/2+hi/2
    // Give ordinary fluctuations breathing room instead of magnifying tiny
    // differences into extreme zigzags; not a clinical reference range.
    let half=max((hi/2-lo/2)*1.5,abs(center)*0.06,0.005)
    lower=(center-half).isFinite ? center-half:lo
    upper=(center+half).isFinite ? center+half:hi
  }
  func normalizedY(_ value:Double)->Double {
    let span=upper/2-lower/2
    guard span>0,span.isFinite else{return 0.5}
    return min(1,max(0,(value/2-lower/2)/span))
  }
}
struct CardMiniChart:View {
  let data:CardMiniTrend
  let color:Color
  var body:some View {
    Canvas { context,size in
      guard let latest=data.latest else{return}
      let inset:CGFloat=5
      let width=max(0,size.width-inset*2),height=max(0,size.height-inset*2)
      let earliest=data.firstDate ?? latest.date
      let span=latest.date.timeIntervalSince(earliest)
      let historic=Color(uiColor:.tertiaryLabel)
      let canvasFill=Color(uiColor:.secondarySystemGroupedBackground)
      func location(_ date:Date,_ value:Double)->CGPoint {
        let fraction=span>0 ? max(0,min(1,date.timeIntervalSince(earliest)/span)):1
        return CGPoint(x:inset+CGFloat(fraction)*width,y:inset+CGFloat(1-data.normalizedY(value))*height)
      }
      func dot(_ p:CGPoint,_ tint:Color,_ radius:CGFloat) {
        let path=Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:radius*2,height:radius*2))
        context.fill(path,with:.color(canvasFill))
        context.stroke(path,with:.color(tint),lineWidth:1.8)
      }
      if data.dailyColumns == true {
        let cal=Calendar.autoupdatingCurrent
        let day=cal.startOfDay(for:latest.date)
        let barWidth=max(2,min(8,width/9))
        let baseline=inset+CGFloat(1-data.normalizedY(0))*height
        for (index,p) in data.points.enumerated() {
          let age=cal.dateComponents([.day],from:cal.startOfDay(for:p.date),to:day).day ?? 0
          guard (0...6).contains(age) else{continue}
          let x=inset+width*CGFloat(6-age)/6
          let y=inset+CGFloat(1-data.normalizedY(p.value))*height
          let rect=CGRect(x:x-barWidth/2,y:min(y,baseline),width:barWidth,height:max(1,abs(y-baseline)))
          context.fill(Path(roundedRect:rect,cornerRadius:min(3,barWidth/2)),with:.color(index==data.points.count-1 ? color:historic))
        }
        return
      }
      if data.paired {
        // Each paired observation is one real measurement: retain its two
        // values, not a scalar average or fabricated missing component.
        for (index,p) in data.points.enumerated() {
          guard let secondary=p.secondary else{continue}
          let newest=index==data.points.count-1
          let tint=newest ? color:historic
          let upper=location(p.date,p.value),lower=location(p.date,secondary)
          var line=Path();line.move(to:upper);line.addLine(to:lower)
          context.stroke(line,with:.color(tint),style:StrokeStyle(lineWidth:1.6,lineCap:.round))
          dot(upper,tint,newest ? 2.8:2.5);dot(lower,tint,newest ? 2.8:2.5)
        }
        return
      }
      if data.ranges.isEmpty {
        var line=Path()
        for (prior,next) in data.scalarSegments {
          line.move(to:location(prior.date,prior.value));line.addLine(to:location(next.date,next.value))
        }
        context.stroke(line,with:.color(historic),style:StrokeStyle(lineWidth:1.6,lineCap:.round,lineJoin:.round))
        for p in data.points.dropLast() {dot(location(p.date,p.value),historic,2.5)}
      } else {
        for mark in data.ranges {
          let a=location(mark.date,mark.low),b=location(mark.date,mark.high)
          var line=Path();line.move(to:a);line.addLine(to:b)
          if a==b {
            // When both actual extremes are identical, use a dot, not a fake range.
            context.fill(Path(ellipseIn:CGRect(x:a.x-1.75,y:a.y-1.75,width:3.5,height:3.5)),with:.color(historic))
          } else {context.stroke(line,with:.color(historic),style:StrokeStyle(lineWidth:3.6,lineCap:.round))}
        }
      }
      dot(location(latest.date,latest.value),color,2.8)
    }
    .accessibilityHidden(true)
  }
}
