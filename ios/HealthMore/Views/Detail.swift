import Charts
import SwiftData
import SwiftUI

/// Calendar bins keep an annual chart at at most twelve data points; missing bins remain empty.
struct MetricTrend {
  enum Policy: String { case mean, sum, latest }
  static let periodPreferenceKey = "detailPeriod"
  static func normalizedPeriod(_ value: Int) -> Int {
    [1, 7, 30, 180, 365].contains(value) ? value : 30
  }
  struct Sample { let date: Date; let value: Double; let daily: Bool }
  struct Bucket: Identifiable {
    let date: Date; let value: Double; let count: Int; let series: Int
    var id: Date { date }
  }
  static let policies: [String: Policy] = {
    guard let url = Bundle.main.url(forResource: "v1", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
    else { return [:] }
    return Dictionary(uniqueKeysWithValues: rows.compactMap { row in
      guard let id = row["id"] as? String, let name = row["aggregation"] as? String,
            let policy = Policy(rawValue: name) else { return nil }
      return (id, policy)
    })
  }()
  /// Keep the current calendar period if it contains a finite record; otherwise
  /// choose the period at the newest actual accessible measurement.
  static func preferredAnchor(samples: [Sample], period: Int, now: Date = Date(), calendar: Calendar = .current) -> Date {
    let current = currentBounds(period:period,anchor:now,calendar:calendar)
    let valid = samples.filter { $0.value.isFinite }
    if valid.contains(where: { current.contains($0.date) }) { return now }
    return valid.map(\.date).max() ?? now
  }
  // The default visible window remains aligned to local calendar boundaries.
  // Once the user pans, its duration is fixed and its start may be any instant.
  static func currentBounds(period: Int, anchor: Date, calendar cal: Calendar = .current) -> Range<Date> {
    let today = cal.startOfDay(for: anchor)
    let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!
    let month = cal.dateInterval(of: .month, for: today)!
    let year = cal.dateInterval(of: .year, for: today)!
    switch normalizedPeriod(period) {
    case 1: return today..<tomorrow
    case 7: return cal.date(byAdding: .day, value: -6, to: today)!..<tomorrow
    case 30: return month.start..<month.end
    case 180: return cal.date(byAdding: .month, value: -5, to: month.start)!..<month.end
    default: return year.start..<year.end
    }
  }
  static func visibleRange(start: Date, duration: TimeInterval) -> Range<Date> {
    start..<start.addingTimeInterval(duration)
  }
  static func clampedStart(_ start: Date, duration: TimeInterval, domain: Range<Date>) -> Date {
    min(max(start, domain.lowerBound), max(domain.lowerBound, domain.upperBound.addingTimeInterval(-duration)))
  }
  // Request a calendar-aligned coverage window with a bounded margin. The
  // query changes only when scrolling stops and leaves the existing coverage.
  static func queryRange(visible: Range<Date>, period: Int, calendar cal: Calendar = .current) -> Range<Date> {
    let span = visible.upperBound.timeIntervalSince(visible.lowerBound)
    let buffer = min(span * 0.5, max(0, (368 * 86400 - span) / 2))
    let start = cal.startOfDay(for: visible.lowerBound.addingTimeInterval(-buffer))
    let endDay = cal.startOfDay(for: visible.upperBound.addingTimeInterval(buffer))
    let end = cal.date(byAdding:.day,value:1,to:endDay)!
    return start..<end
  }
  /// Fixed sorted measures and prefix sums: scrolling can update the visible
  /// statistic without repeatedly grouping/sorting thousands of raw points.
  struct Prepared {
    let samples:[Sample]
    let prefix:[Double]
    let policy:Policy
    init(_ input:[Sample],policy:Policy,calendar:Calendar = .current) {
      var valid=input.filter{$0.value.isFinite}
      if policy == .sum {
        let covered=Set(valid.filter(\.daily).map{calendar.startOfDay(for:$0.date)})
        valid=valid.filter{$0.daily || !covered.contains(calendar.startOfDay(for:$0.date))}
      }
      samples=valid.sorted{$0.date<$1.date}
      var sums=[0.0];sums.reserveCapacity(samples.count+1)
      for sample in samples {sums.append(sums.last!+sample.value)}
      prefix=sums
      self.policy=policy
    }
    func index(_ date:Date)->Int {
      var low=0,high=samples.count
      while low<high {
        let middle=low+(high-low)/2
        if samples[middle].date<date{low=middle+1}else{high=middle}
      }
      return low
    }
    func count(_ range:Range<Date>)->Int {index(range.upperBound)-index(range.lowerBound)}
    func summary(_ range:Range<Date>)->Double? {
      let lo=index(range.lowerBound),hi=index(range.upperBound)
      guard hi>lo else{return nil}
      if policy == .latest{return samples[hi-1].value}
      let sum=prefix[hi]-prefix[lo]
      if sum.isFinite {return policy == .mean ? sum/Double(hi-lo):sum}
      // Very large valid custom numbers may overflow a prefix sum. Keep mean
      // calculation finite where possible and never display an invented zero.
      let fallback = policy == .mean
        ? samples[lo..<hi].reduce(0.0){$0+$1.value/Double(hi-lo)}
        : samples[lo..<hi].reduce(0.0){$0+$1.value}
      return fallback.isFinite ? fallback:nil
    }
  }
  /// Five human-readable ticks that cover every finite plotted value. A
  /// cumulative measure includes the zero bar baseline even if all values
  /// are negative. Extreme custom inputs fall back to finite interpolation.
  static func yTicks(values:[Double],includeZero:Bool,minimumStep:Double=0,preferred:[Double]?=nil)->[Double] {
    var finite=values.filter(\.isFinite)
    if includeZero{finite.append(0)}
    if let preferred,let lo=preferred.first,let hi=preferred.last {
      // A display reference grid is not a clinical reference range.
      if finite.allSatisfy({$0>=lo && $0<=hi}){return preferred}
      finite += [lo,hi]
    }
    guard var low=finite.min(),var high=finite.max() else{return [0,0.5,1,1.5]}
    if low==high {
      let margin=max(abs(low)*0.01,0.1)
      if (high+margin).isFinite {high+=margin}
      if (low-margin).isFinite {low-=margin}
    }
    guard low<high else{return [low.nextDown,low]}
    let raw=max((high-low)/2,minimumStep)
    if raw.isFinite && raw>0 {
      let base=pow(10.0,floor(log10(raw)))
      if base.isFinite,base>0 {
        let step=([1.0,2,2.5,5,10].first{$0*base>=raw} ?? 10)*base
        if step.isFinite,step>0 {
          var bottom=floor(low/step)*step
          // For the Health-style body-weight axis, keep the cluster safely
          // centered (e.g. 66.7–68.9 kg => 60, 65, 70, 75).
          if minimumStep>0,high<=bottom+step,!includeZero {bottom-=step}
          let ticks=(0...3).map{bottom+Double($0)*step}
          if ticks.allSatisfy(\.isFinite),let first=ticks.first,let last=ticks.last,
             first<=low,last>=high,zip(ticks,ticks.dropFirst()).allSatisfy({pair in pair.0<pair.1}) {return ticks}
        }
      }
    }
    let ticks=[low,low*(2.0/3)+high/3,low/3+high*(2.0/3),high]
    var result:[Double]=[]
    for tick in ticks where result.last.map({tick>$0}) ?? true{result.append(tick)}
    return result
  }
  /// During a gesture we defer shrink only. Out-of-scale points expand the
  /// actual rendered domain now, before any state callback can run.
  static func expandedYTicks(prior:[Double]?,values:[Double],includeZero:Bool,fallback:[Double],minimumStep:Double=0,preferred:[Double]?=nil)->[Double] {
    var required=values.filter(\.isFinite)
    if includeZero{required.append(0)}
    guard !required.isEmpty else{return prior ?? preferred ?? fallback}
    guard let prior,let bottom=prior.first,let top=prior.last else{return yTicks(values:required,includeZero:false,minimumStep:minimumStep,preferred:preferred)}
    if required.allSatisfy({$0>=bottom && $0<=top}) {return prior}
    return yTicks(values:required+[bottom,top],includeZero:false,minimumStep:minimumStep,preferred:preferred)
  }
  let calendar: Calendar
  let period: Int
  let bounds: Range<Date>
  let component: Calendar.Component
  let ticks: [Date]
  let buckets: [Bucket]
  let summary: Double?
  let policy: Policy
  init(samples: [Sample], period: Int, policy: Policy, now: Date = Date(), calendar: Calendar = .current, explicitBounds: Range<Date>? = nil, fixedBin: Calendar.Component? = nil, buildTicks: Bool = true) {
    let cal = calendar
    self.calendar = cal; self.period = period; self.policy = policy
    let range = explicitBounds ?? Self.currentBounds(period:period, anchor:now, calendar:cal)
    bounds = range
    var valid = samples.filter { range.contains($0.date) && $0.value.isFinite }
    // Provider daily totals already combine source samples; don't add manual copies of that day a second time.
    if policy == .sum {
      let covered = Set(valid.filter(\.daily).map { cal.startOfDay(for: $0.date) })
      valid = valid.filter { $0.daily || !covered.contains(cal.startOfDay(for: $0.date)) }
    }
    let bin: Calendar.Component = fixedBin ?? (period == 1 && !valid.contains(where: \.daily) ? .hour : period <= 30 ? .day : .month)
    component = bin
    func start(_ d: Date) -> Date { cal.dateInterval(of: bin, for: d)?.start ?? d }
    func aggregate(_ rows: [Sample]) -> Double? {
      guard !rows.isEmpty else { return nil }
      switch policy {
      case .sum: return rows.reduce(0) { $0 + $1.value }
      case .mean: return rows.reduce(0) { $0 + $1.value / Double(rows.count) }
      case .latest: return rows.max { $0.date < $1.date }?.value
      }
    }
    summary = aggregate(valid)
    let grouped = Dictionary(grouping: valid, by: { start($0.date) })
    var series = 0; var previous: Date?; var points: [Bucket] = []
    for date in grouped.keys.sorted() {
      if let prior = previous, cal.date(byAdding: bin, value: 1, to: prior) != date { series += 1 }
      if let value = aggregate(grouped[date]!), value.isFinite {
        points.append(.init(date: date, value: value, count: grouped[date]!.count, series: series))
      }
      previous = date
    }
    buckets = points
    guard buildTicks else{ticks=[];return}
    var labels: [Date] = []
    let tickComponent: Calendar.Component = period == 1 ? .hour : period <= 30 ? .day : .month
    let stride = period == 1 ? 6 : period == 30 ? 7 : 1
    var date = cal.dateInterval(of:tickComponent,for:range.lowerBound)?.start ?? range.lowerBound
    // Anchor the axis grid to stable calendar coordinates, not the current
    // viewport edge; a drag must not make tick marks jump to new dates.
    if tickComponent == .hour {
      date=cal.date(byAdding:.hour,value:-(cal.component(.hour,from:date)%stride),to:date) ?? date
    } else if tickComponent == .day && stride>1,
              let epoch=cal.date(from:DateComponents(year:2000,month:1,day:1)),
              let days=cal.dateComponents([.day],from:epoch,to:date).day {
      date=cal.date(byAdding:.day,value:-((days%stride+stride)%stride),to:date) ?? date
    }
    while date < range.upperBound {
      labels.append(date)
      guard let next = cal.date(byAdding: tickComponent, value: stride, to: date), next > date else { break }
      date = next
    }
    ticks = labels
  }
}

/// Display-only precision: storage and conversion factors remain unchanged.
func metricDisplayPrecision(_ metric: Metric, unit: String? = nil) -> Int {
  let u = unit ?? metric.unit
  if metric.id == "BMI" { return 1 }
  if ["FPG","PPG","GLU","bloodGlucose","preMealGlucose"].contains(metric.id) { return u == "mg/dL" ? 0 : 1 }
  switch u {
  case "bpm","/min","steps/min","rpm","mmHg","steps","floors","strokes","pushes","drinks","count": return 0
  case "kg","cm","m","km","%","°C","μmol/L","kcal","min","h": return 1
  default: return 3
  }
}
func metricDisplayValue(_ value: Double, metric: Metric, unit: String? = nil) -> String {
  let digits = metricDisplayPrecision(metric, unit: unit)
  let fixed = metric.id == "BMI" || (["FPG", "PPG", "GLU"].contains(metric.id) && (unit ?? metric.unit) == "mmol/L")
  return value.formatted(.number.precision(.fractionLength((fixed ? digits : 0)...digits)))
}
/// All display conversions use the original canonical value and catalog factor.
func metricPreferredUnit(_ metric: Metric, candidate: String?) -> String {
  guard let candidate, let factor = metric.factors[candidate], factor.isFinite, factor > 0 else { return metric.unit }
  return candidate
}
func metricConvertedValue(_ canonical: Double, metric: Metric, unit: String) -> Double {
  let valid = metricPreferredUnit(metric, candidate: unit)
  guard let factor = metric.factors[valid], factor.isFinite, factor > 0 else { return canonical }
  return canonical / factor
}
struct Detail: View {
  let metric: Metric
  @Binding var pins: String
  @Binding var add: Metric?
  @Binding var pinsCustomized: Bool
  @Binding var quickRecordIDs: String
  var onReviewHealth: () -> Void
  var onUnitChanged: () -> Void
  @AppStorage private var storedUnit: String
  @Binding var showSystemHealth: Bool
  @EnvironmentObject private var health: HealthBridge
  @EnvironmentObject private var reminders: ReminderStore
  @Environment(\.colorScheme) private var appearance
  @Query(sort: \Reading.date, order: .reverse) var all: [Reading]
  @Query private var customDefinitions:[Custom]
  @Environment(\.modelContext) var db
  @State var failed = false
  private var hasLocalHistory:Bool {all.contains{canonicalMetricID($0.key)==metric.id}}
  @State var selected: Date?
  @State private var wideChart = false
  @State private var expandedDetail = false
  @State private var detailViewportHeight:CGFloat=0
  @Environment(\.dynamicTypeSize) private var detailTypeSize
  private var chartHeight:CGFloat {
    // Use the actual resizable iPad content area: a portrait tablet should not
    // have an iPhone-sized plot above a mostly empty page.
    if usesTwoPanes && detailViewportHeight>=700 && (UIDevice.current.userInterfaceIdiom == .pad || UIDevice.current.userInterfaceIdiom == .mac) {
      return min(660,max(310,detailViewportHeight*0.55))
    }
    return wideChart ? 310 : 276
  }
  private var usesTwoPanes: Bool { expandedDetail && !detailTypeSize.isAccessibilitySize }
  @AppStorage(MetricTrend.periodPreferenceKey) private var storedPeriod = 30
  private var period: Int { MetricTrend.normalizedPeriod(storedPeriod) }
  private var periodSelection: Binding<Int> {
    Binding(get: { period }, set: { storedPeriod = MetricTrend.normalizedPeriod($0) })
  }
  @State private var scrollStart: Date?
  @State private var visibleDuration: TimeInterval?
  @State private var providerEarliest: Date?
  @State private var browsedHistory=false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var pan:ChartPan?
  @State private var lastMotion:(time:Date,x:CGFloat)?
  @State private var verticalPan=false
  @State private var inertiaTask:Task<Void,Never>?
  @State private var lastYTicks:[Double]=[0,0.5,1,1.5]
  @State private var retainedYTicks:[Double]?
  @State private var retainedAxisWidth:CGFloat?
  @State private var retainedHeading:Bool?
  #if DEBUG && targetEnvironment(simulator)
  private struct ChartScaleProbe:Equatable {
    let date:Date;let active:Bool;let inertia:Bool;let points:Int;let out:Int
    let low:Bool;let high:Bool;let expanded:Bool
  }
  @State private var scaleAuditFrames=0
  @State private var scaleAuditViolations=0
  @State private var scaleAuditLow=0
  @State private var scaleAuditHigh=0
  @State private var scaleAuditExpanded=0
  @State private var scaleAuditInertia=0
  private var scaleAuditEnabled:Bool {ProcessInfo.processInfo.arguments.contains("-uiChartScaleAudit")}
  private var styleProbeEnabled:Bool {ProcessInfo.processInfo.arguments.contains("-uiChartStyleProbe")}
  private var scaleAuditValue:String {
    "frames=\(scaleAuditFrames),out=\(scaleAuditViolations),low=\(scaleAuditLow),high=\(scaleAuditHigh),expanded=\(scaleAuditExpanded),inertia=\(scaleAuditInertia)"
  }
  #endif
  private struct ChartPan {
    let origin:Date
    let width:CGFloat
    let duration:TimeInterval
    let bounds:Range<Date>
  }
  @State private var prepared: PreparedChart?
  private struct PreparedChart {
    let primary: MetricTrend.Prepared
    let secondary: MetricTrend.Prepared?
    let chart: MetricTrend
    let other: MetricTrend?
  }
  private var dataKey:String {
    // The local records' exact values and dates detect edits even when UUIDs
    // and counts stay the same; the provider snapshot revision detects refresh.
    var hasher=Hasher()
    for row in all where canonicalMetricID(row.key)==metric.id {
      hasher.combine(row.id);hasher.combine(row.date);hasher.combine(row.value);hasher.combine(row.secondary)
    }
    return "\(metric.id)-\(period)-\(displayUnit)-\(systemVisible)-\(health.refreshVersion)-\(health.detailRevision)-\(hasher.finalize())"
  }
  private func prepareChart() {
    let readings=rows
    let primary=MetricTrend.Prepared(readings.map{.init(date:$0.date,value:displayValue($0.value),daily:$0.daily)},policy:policy)
    let secondary=metric.fields == nil ? nil:MetricTrend.Prepared(readings.compactMap{row in row.secondary.map{.init(date:row.date,value:$0,daily:false)}},policy:policy)
    let bin:Calendar.Component=period==1 && !primary.samples.contains(where:\.daily) ? .hour:period<=30 ? .day:.month
    let cal=Calendar.current
    let start=cal.dateInterval(of:bin,for:primary.samples.first?.date ?? visibleRange.lowerBound)?.start ?? visibleRange.lowerBound
    let latest=primary.samples.last?.date ?? visibleRange.upperBound
    let end=cal.dateInterval(of:bin,for:latest)?.end ?? latest.addingTimeInterval(1)
    let domain=min(start,end.addingTimeInterval(-1))..<end
    let chart=MetricTrend(samples:primary.samples,period:period,policy:policy,explicitBounds:domain,fixedBin:bin,buildTicks:false)
    let other=secondary.map{MetricTrend(samples:$0.samples,period:period,policy:policy,explicitBounds:domain,fixedBin:bin,buildTicks:false)}
    prepared=PreparedChart(primary:primary,secondary:secondary,chart:chart,other:other)
  }
  init(metric: Metric, pins: Binding<String>, add: Binding<Metric?>, pinsCustomized: Binding<Bool>,
       quickRecordIDs: Binding<String>, showSystemHealth: Binding<Bool>, onReviewHealth: @escaping () -> Void = {}, onUnitChanged: @escaping () -> Void = {}) {
    self.metric = metric
    _pins = pins; _add = add; _pinsCustomized = pinsCustomized; _quickRecordIDs = quickRecordIDs; _showSystemHealth = showSystemHealth
    self.onReviewHealth = onReviewHealth
    self.onUnitChanged = onUnitChanged
    _storedUnit = AppStorage(wrappedValue: metric.unit, "unit." + metric.id)
  }
  private var displayUnit: String { metricPreferredUnit(metric, candidate: storedUnit) }
  private var systemVisible: Bool { showSystemHealth && health.supportedMetricIDs.contains(metric.id) }
  private var overview: [DisplayReading] {
    DisplayReading.merged(all.filter { canonicalMetricID($0.key) == metric.id }, systemVisible ? health.values.filter { $0.key == metric.id } : [])
  }
  private var overviewSamples: [MetricTrend.Sample] {
    overview.map { .init(date: $0.date, value: $0.value, daily: $0.daily) }
  }
  private var initialRange: Range<Date> {
    MetricTrend.currentBounds(period:period,anchor:MetricTrend.preferredAnchor(samples:overviewSamples,period:period))
  }
  private var duration: TimeInterval { visibleDuration ?? initialRange.upperBound.timeIntervalSince(initialRange.lowerBound) }
  private var timelineDomain: Range<Date> {
    let latest=max(Date(),prepared?.primary.samples.last?.date ?? Date.distantPast)
    let nowRange=MetricTrend.currentBounds(period:period,anchor:latest)
    let earliest=([prepared?.primary.samples.first?.date ?? overviewSamples.map(\.date).min(),providerEarliest].compactMap{$0}.min() ?? initialRange.lowerBound)
    // One genuine empty period before the first known record allows users to
    // examine gaps without implying a sample exists. Latest stays bounded.
    let first=MetricTrend.currentBounds(period:period,anchor:earliest).lowerBound.addingTimeInterval(-duration)
    return min(first,nowRange.lowerBound)..<nowRange.upperBound
  }
  private var resolvedStart: Date {
    // Only a gesture, range control or one-time initial positioning may write
    // this date. Async HealthKit loads and chart layout never rebase it.
    scrollStart ?? initialRange.lowerBound
  }
  private var visibleRange: Range<Date> { MetricTrend.visibleRange(start:resolvedStart,duration:duration) }
  private func stopInertia() {
    inertiaTask?.cancel()
    inertiaTask=nil
    retainedYTicks=nil;retainedAxisWidth=nil;retainedHeading=nil
  }
  private func panChanged(_ value:DragGesture.Value,width:CGFloat,yTicks:[Double],axisWidth:CGFloat,heading:Bool) {
    guard width>1,!verticalPan else{return}
    if pan==nil {
      let x=value.translation.width,y=value.translation.height
      guard abs(x)>abs(y)*1.15 else{verticalPan=true;return}
      stopInertia()
      let start=resolvedStart
      // Freeze the domain and plot width for this gesture. New provider data,
      // axis label widths, or layout changes cannot affect its conversion.
      let live=timelineDomain
      let bounds=min(live.lowerBound,start)..<max(live.upperBound,start.addingTimeInterval(duration))
      pan=ChartPan(origin:start,width:width,duration:duration,bounds:bounds)
      lastMotion=nil
      retainedYTicks=yTicks;retainedAxisWidth=axisWidth;retainedHeading=heading
      selected=nil
      browsedHistory=true
    }
    guard let pan else{return}
    if lastMotion.map({abs(value.translation.width-$0.x)>0.5}) ?? true {lastMotion=(value.time,value.translation.width)}
    let delta=Double(value.translation.width/pan.width)*pan.duration
    scrollStart=MetricTrend.clampedStart(pan.origin.addingTimeInterval(-delta),duration:pan.duration,domain:pan.bounds)
  }
  private func panEnded(_ value:DragGesture.Value) {
    verticalPan=false
    guard let active=pan else{return}
    pan=nil
    // Touch held still before release must stop at the exact last position.
    // A stale predictedEndTranslation is not evidence of current velocity.
    let stationary=(lastMotion.map{value.time.timeIntervalSince($0.time)>0.13} ?? true)
    lastMotion=nil
    let finalOffset=Double(value.translation.width/active.width)*active.duration
    let final=MetricTrend.clampedStart(active.origin.addingTimeInterval(-finalOffset),duration:active.duration,domain:active.bounds)
    scrollStart=final
    // The prediction is based on release velocity. Limit the inertial travel
    // to 1.5 visible widths, independent of the length of stored history.
    let extra=stationary ? 0:value.predictedEndTranslation.width-value.translation.width
    let pixels=min(max(extra,-active.width*1.5),active.width*1.5)
    let delta=Double(-pixels/active.width)*active.duration
    let start=final
    let target=MetricTrend.clampedStart(start.addingTimeInterval(delta),duration:active.duration,domain:active.bounds)
    let distance=target.timeIntervalSince(start)
    guard !reduceMotion,abs(pixels)>5,abs(distance)>0.1 else{retainedYTicks=nil;retainedAxisWidth=nil;retainedHeading=nil;return}
    // Exponential ease-out, time based rather than a spring or period snap.
    // All position updates remain explicit dates in the same coordinate space.
    inertiaTask=Task { @MainActor in
      let clock=ContinuousClock()
      let began=clock.now
      let length=min(0.72,max(0.18,0.22+abs(Double(pixels/active.width))*0.3))
      while !Task.isCancelled {
        let elapsed=began.duration(to:clock.now).components
        let seconds=Double(elapsed.seconds)+Double(elapsed.attoseconds)/1e18
        let t=min(1,seconds/length)
        let eased=(1-exp(-5*t))/(1-exp(-5.0))
        scrollStart=start.addingTimeInterval(distance*eased)
        if t>=1 {break}
        try? await Task.sleep(for:.milliseconds(16))
      }
      if !Task.isCancelled {scrollStart=target;retainedYTicks=nil;retainedAxisWidth=nil;retainedHeading=nil;inertiaTask=nil}
    }
  }
  private func settleInitialRange() {
    guard scrollStart == nil else{return}
    let range=initialRange
    visibleDuration=range.upperBound.timeIntervalSince(range.lowerBound)
    scrollStart=range.lowerBound
  }
  var rows: [DisplayReading] {
    DisplayReading.merged(all.filter { canonicalMetricID($0.key) == metric.id }, systemVisible ? health.detailValues(for: metric.id) : [])
  }
  private func accessibilityScroll(_ direction:Int) {
    // VoiceOver retains a meaningful whole-window action; touch gestures move proportionally.
    stopInertia()
    selected=nil
    browsedHistory=true
    withAnimation(.easeOut(duration:0.2)) {
      scrollStart=MetricTrend.clampedStart(resolvedStart.addingTimeInterval(Double(direction)*duration),duration:duration,domain:timelineDomain)
    }
  }
  private var ink: Color { metric.color }
  private var policy: MetricTrend.Policy { MetricTrend.policies[metric.id] ?? .mean }
  private var plotUnit: String { metricDisplayUnit(displayUnit, metric: metric) }
  private func formatted(_ value: Double) -> String { metricDisplayValue(value, metric: metric, unit: displayUnit) }
  private func displayValue(_ canonical: Double) -> Double { metricConvertedValue(canonical, metric: metric, unit: displayUnit) }
  private func axisNumber(_ n:Double)->String {
    if abs(n)>=1e6 || (n != 0 && abs(n)<0.0001) {
      return n.formatted(.number.notation(.scientific).precision(.fractionLength(0...2)))
    }
    return n.formatted(.number.precision(.fractionLength(0...4)))
  }
  private var preferredAxis:[Double]? {
    // Common blood glucose units use a broad, readable display grid, not an
    // asserted normal range. Outlying genuine readings still expand it.
    guard metric.id=="GLU" else{return nil}
    if displayUnit=="mmol/L"{return [0,5,10,15]}
    if displayUnit=="mg/dL"{return [0,100,200,300]}
    return nil
  }
  private func axisWidth(_ ticks:[Double])->CGFloat {
    let font=UIFont.preferredFont(forTextStyle:.caption2)
    let width=ticks.map{(axisNumber($0) as NSString).size(withAttributes:[.font:font]).width}.max() ?? 0
    return min(64,max(24,ceil(width+4)))
  }
  private func pointDate(_ bucket:MetricTrend.Bucket,component:Calendar.Component)->Date {
    guard let interval=Calendar.current.dateInterval(of:component,for:bucket.date) else{return bucket.date}
    return interval.start.addingTimeInterval(interval.duration/2)
  }
  private func glucoseLegend(_ component:Calendar.Component)->String {
    switch component {
    case .month:return tr("月平均","每月平均","Monthly average")
    case .hour:return tr("小时平均","每小時平均","Hourly average")
    default:return tr("日平均","每日平均","Daily average")
    }
  }
  private func axisLabel(_ date: Date) -> String {
    let f = DateFormatter()
    if period == 365 || period == 180 {
      return Calendar.current.component(.month,from:date).formatted()
    } else if period == 7 { f.setLocalizedDateFormatFromTemplate("EEEEE") }
    else if period == 30 { f.setLocalizedDateFormatFromTemplate("d") }
    else { f.setLocalizedDateFormatFromTemplate("HH") }
    return f.string(from: date)
  }
  private func periodLabel(_ trend: MetricTrend) -> String {
    let range=trend.bounds
    let cal=Calendar.current
    let exact=MetricTrend.currentBounds(period:period,anchor:range.lowerBound,calendar:cal)
    let aligned=abs(exact.lowerBound.timeIntervalSince(range.lowerBound))<1 && abs(exact.upperBound.timeIntervalSince(range.upperBound))<1
    let f=DateFormatter()
    if aligned && period == 365 { f.setLocalizedDateFormatFromTemplate("y"); return f.string(from:range.lowerBound) }
    if aligned && period == 30 { f.setLocalizedDateFormatFromTemplate("yMMMM"); return f.string(from:range.lowerBound) }
    if aligned && period == 1 { return range.lowerBound.formatted(date:.abbreviated,time:.omitted) }
    let last=range.upperBound.addingTimeInterval(-1)
    if period==365 || period==180 {
      f.setLocalizedDateFormatFromTemplate("yMMM")
      return f.string(from:range.lowerBound)+" – "+f.string(from:last)
    }
    return (range.lowerBound..<last).formatted(date:.abbreviated,time:period==1 ? .shortened:.omitted)
  }
  private func plot(_ trend: MetricTrend, _ current: MetricTrend.Bucket?, _ other: MetricTrend?, visible: MetricTrend, axisTicks: [Date], heading:Bool) -> some View {
    let points=trend.buckets.filter{visible.bounds.contains(pointDate($0,component:trend.component))}
    let secondaryPoints=other?.buckets.filter{visible.bounds.contains(pointDate($0,component:trend.component))} ?? []
    let baseline=policy == .sum
    // For scalar mean/latest series, draw the line between consecutive
    // *actual* calendar bins, even across a blank month. The two adjacent
    // offscreen points extend the genuine line naturally to the plot edges.
    // Do not create a point or an invented reading for the missing bin.
    let connected=other==nil && !baseline
    let before=connected ? trend.buckets.last{pointDate($0,component:trend.component)<visible.bounds.lowerBound}:nil
    let after=connected ? trend.buckets.first{pointDate($0,component:trend.component)>=visible.bounds.upperBound}:nil
    let linePoints=connected && (!points.isEmpty || (before != nil && after != nil)) ? (before.map{[$0]} ?? [])+points+(after.map{[$0]} ?? []):[]
    func edgeValue(_ a:MetricTrend.Bucket,_ b:MetricTrend.Bucket,_ at:Date)->Double? {
      let start=pointDate(a,component:trend.component),end=pointDate(b,component:trend.component)
      let width=end.timeIntervalSince(start)
      guard width>0,at>=start,at<=end else{return nil}
      let ratio=at.timeIntervalSince(start)/width
      let value=a.value*(1-ratio)+b.value*ratio
      return value.isFinite ? value:nil
    }
    var edgeValues:[Double]=[]
    if let before,let first=points.first ?? after,let value=edgeValue(before,first,visible.bounds.lowerBound){edgeValues.append(value)}
    if let last=points.last ?? before,let after,let value=edgeValue(last,after,visible.bounds.upperBound){edgeValues.append(value)}
    let renderedValues=(points+secondaryPoints).map(\.value)+edgeValues
    let active=pan != nil || inertiaTask != nil
    let minStep=metric.id=="weight" ? (displayUnit=="kg" ? 5.0:displayUnit=="lb" ? 10.0:0):0
    let preferred=preferredAxis
    let newY=renderedValues.isEmpty ? preferred ?? lastYTicks:MetricTrend.yTicks(values:renderedValues,includeZero:baseline,minimumStep:minStep,preferred:preferred)
    let y=MetricTrend.expandedYTicks(prior:active ? retainedYTicks:nil,values:renderedValues,includeZero:baseline && !points.isEmpty,fallback:newY,minimumStep:minStep,preferred:preferred)
    let labelWidth=active ? retainedAxisWidth ?? axisWidth(y):axisWidth(y)
    let floor=y.first ?? 0,ceiling=y.last ?? 1
    let x=visible.bounds.lowerBound...visible.bounds.upperBound
    return Chart {
      // A transparent date guide keeps the coordinate axes available even
      // when no samples exist. It is not a measurement and is never announced.
      RuleMark(x:.value("Date",visible.bounds.lowerBound)).foregroundStyle(.clear).accessibilityHidden(true)
      ForEach(linePoints) { r in
        LineMark(x:.value("Date",pointDate(r,component:trend.component)),y:.value(metric.unit,r.value),series:.value("Series","Measured"))
          .lineStyle(StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round)).foregroundStyle(ink)
          .accessibilityHidden(true)
      }
      ForEach(points) { r in
        if let second = other?.buckets.first(where: { $0.date == r.date }) {
          RuleMark(x: .value("Date", pointDate(r,component:trend.component)), yStart: .value(metric.unit,second.value), yEnd: .value(metric.unit,r.value))
            .foregroundStyle(ink.opacity(0.45)).lineStyle(StrokeStyle(lineWidth: 5,lineCap: .round))
          PointMark(x: .value("Date",r.date,unit:trend.component), y: .value(metric.unit,r.value)).foregroundStyle(ink)
          PointMark(x: .value("Date",r.date,unit:trend.component), y: .value(metric.unit,second.value)).foregroundStyle(ink)
        } else if policy == .sum {
          BarMark(x: .value("Date", r.date, unit: trend.component), y: .value(metric.unit, r.value))
            .foregroundStyle(ink.opacity(0.85)).cornerRadius(2)
        } else {
          PointMark(x:.value("Date",pointDate(r,component:trend.component)),y:.value(metric.unit,r.value))
            .symbol { Circle().fill(Color(uiColor: .systemBackground)).stroke(ink, lineWidth: 2).frame(width: 6, height: 6) }
        }
      }
      if let current, selected != nil {
        RuleMark(x:.value("Date",pointDate(current,component:trend.component))).foregroundStyle(Color.secondary.opacity(0.6))
        PointMark(x:.value("Date",pointDate(current,component:trend.component)),y: .value(metric.unit, current.value)).foregroundStyle(ink).symbolSize(90)
      }
    }
    .chartXScale(domain: x, range: .plotDimension(padding: 2))
     .chartYScale(domain:floor...ceiling,range:.plotDimension(padding:6))
    .chartPlotStyle{plot in plot.clipped()}
    .chartYAxis {
      AxisMarks(position: .trailing, values: y) { tick in
        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.65)).foregroundStyle(Color.secondary.opacity(0.25))
        AxisValueLabel { if let n = tick.as(Double.self) { Text(axisNumber(n)).font(.caption2).lineLimit(1).minimumScaleFactor(0.6).frame(width:labelWidth,alignment:.trailing) } }
      }
    }
    .chartXAxis {
      AxisMarks(values: axisTicks) { tick in
        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3])).foregroundStyle(Color.secondary.opacity(0.36))
        AxisValueLabel(anchor: .topLeading) { if let d = tick.as(Date.self) { Text(axisLabel(d)).font(.caption2).padding(.top, 3) } }
      }
    }
    .chartXSelection(value: $selected)
    .chartGesture { proxy in
      SpatialTapGesture().onEnded { tap in
        stopInertia()
        proxy.selectXValue(at:tap.location.x)
      }.simultaneously(with:DragGesture(minimumDistance:6)
        .onChanged{value in panChanged(value,width:proxy.plotSize.width,yTicks:y,axisWidth:labelWidth,heading:heading)}
        .onEnded(panEnded))
    }
    .onChange(of:y,initial:true){_,next in
      if active {
        // Expansion was already applied synchronously to the chart domain.
        // Retain it only to avoid scale contraction before the gesture ends.
        if retainedYTicks != next {retainedYTicks=next}
      } else if !renderedValues.isEmpty {lastYTicks=next}
    }
    #if DEBUG && targetEnvironment(simulator)
    .chartOverlay { proxy in
      if scaleAuditEnabled {
        GeometryReader { _ in
          let values=renderedValues + (baseline && !points.isEmpty ? [0]:[])
          let positions=values.map{value in proxy.position(forY:value)}
          let height=proxy.plotSize.height
          let out=positions.filter{position in
            guard let position else{return true}
            return !position.isFinite || position < -0.01 || position > height+0.01
          }.count
          let probe=ChartScaleProbe(date:visible.bounds.lowerBound,active:active,inertia:inertiaTask != nil,
            points:values.count,out:height>0 ? out:0,low:values.contains{$0<100},high:values.contains{$0>1000},
            expanded:retainedYTicks.map{$0 != y} ?? false)
          Color.clear.allowsHitTesting(false).onChange(of:probe,initial:true){_,sample in
            if sample.active && sample.points>0 && height>0 {
              scaleAuditFrames+=1;scaleAuditViolations+=sample.out
              if sample.low{scaleAuditLow+=1};if sample.high{scaleAuditHigh+=1}
              if sample.expanded{scaleAuditExpanded+=1};if sample.inertia{scaleAuditInertia+=1}
            }
          }
        }.allowsHitTesting(false)
      }
    }
    #endif
    .frame(height:chartHeight).accessibilityIdentifier("metric-chart")
    #if DEBUG && targetEnvironment(simulator)
    .accessibilityValue(scaleAuditEnabled ? scaleAuditValue:styleProbeEnabled
      ? "ticks=\(y.map{String($0)}.joined(separator:","));points=\(points.count);line=\(linePoints.count);center=\(points.first.map{pointDate($0,component:trend.component).timeIntervalSince(visible.bounds.lowerBound)/visible.bounds.upperBound.timeIntervalSince(visible.bounds.lowerBound)} ?? -1)":"")
    #endif
    .accessibilityAction(named:Text(tr("上一时间段","上一時段","Previous period"))){accessibilityScroll(-1)}
    .accessibilityAction(named:Text(tr("下一时间段","下一時段","Next period"))){accessibilityScroll(1)}
  }
  private func viewportAccessibilityValue(_ range:Range<Date>)->String {
    #if DEBUG && targetEnvironment(simulator)
    if ProcessInfo.processInfo.arguments.contains("-uiTest"){return range.lowerBound.formatted(.iso8601)}
    #endif
    return ""
  }
  func trend() -> some View {
    let span=duration
    let range=visibleRange
    // The chart has only a single-window domain, regardless of how many years
    // of data exist. Stable calendar ticks stay visible even in empty gaps.
    let trend=MetricTrend(samples:[],period:period,policy:policy,explicitBounds:range)
    let axisTicks=trend.ticks.filter{range.contains($0)}
    let data=prepared
    let chart=data?.chart ?? trend
    let chartOther=data?.other
    let summary=data?.primary.summary(range)
    let secondarySummary=data?.secondary?.summary(range)
    let visiblePoints=chart.buckets.filter{range.contains(pointDate($0,component:chart.component))}
    let current=selected.flatMap{date in visiblePoints.min{abs(pointDate($0,component:chart.component).timeIntervalSince(date))<abs(pointDate($1,component:chart.component).timeIntervalSince(date))}}
    let count=data?.primary.count(range) ?? 0
    let naturalHeading=summary != nil && (policy != .mean || (current.map{$0.count>1} ?? (count>1 && visiblePoints.count>1)))
    let active=pan != nil || inertiaTask != nil
    let heading=active ? retainedHeading ?? naturalHeading:naturalHeading
    let incomplete=systemVisible && !health.detailCoverageComplete(for:metric.id,from:range.lowerBound,to:range.upperBound)
    let loadFailed=systemVisible && health.detailCoverageFailed(for:metric.id,from:range.lowerBound,to:range.upperBound)
    let loading=incomplete && !loadFailed
    return VStack(alignment:.leading,spacing:10) {
      Picker(tr("时间范围", "時間範圍", "Period"), selection:periodSelection) {
        Text(tr("日", "日", "D")).tag(1)
        Text(tr("周", "週", "W")).tag(7)
        Text(tr("月", "月", "M")).tag(30)
        Text(tr("6个月", "6個月", "6M")).tag(180)
        Text(tr("年", "年", "Y")).tag(365)
      }.pickerStyle(.segmented).onChange(of:period) { _,newPeriod in
        stopInertia();pan=nil;verticalPan=false;selected=nil
        let anchor=browsedHistory ? (scrollStart ?? range.lowerBound).addingTimeInterval(span/2):MetricTrend.preferredAnchor(samples:overviewSamples,period:newPeriod)
        let next=MetricTrend.currentBounds(period:newPeriod,anchor:anchor)
        visibleDuration=next.upperBound.timeIntervalSince(next.lowerBound)
        scrollStart=next.lowerBound
      }
      VStack(alignment:.leading,spacing:3) {
        VStack(alignment:.leading,spacing:3) {
          if heading {
            Text(policy == .sum ? tr("总计", "總計", "Total") : policy == .latest ? tr("最新", "最新", "Latest") : tr("平均", "平均", "Average"))
              .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
              .opacity(summary==nil ? 0:1)
          }
          if let value=current?.value ?? summary {
            let second=current.flatMap{point in chartOther?.buckets.first{$0.date==point.date}?.value} ?? secondarySummary
            let display=metric.id=="weight" && policy == .mean && current==nil
              ? value.formatted(.number.precision(.fractionLength(0...2))):metric.readingText(value,second,unit:displayUnit)
            Text(display).font(.system(size:38,weight:.bold,design:.default)) + Text(" "+plotUnit).font(.headline).foregroundColor(.secondary)
          } else {
            Text(loading ? tr("正在读取健康数据","正在讀取健康資料","Reading health data") : loadFailed ? tr("读取完整记录失败","讀取完整記錄失敗","Could not load complete records") : tr("无数据","無資料","No data"))
              .font(.system(size:loading || loadFailed ? 21:38,weight:.bold,design:.default))
              .foregroundStyle(loading || loadFailed ? Color.secondary:Color.primary).lineLimit(1).minimumScaleFactor(0.75)
              .frame(height:46,alignment:.leading)
              .accessibilityIdentifier(loading ? "metric-chart-loading":loadFailed ? "metric-chart-failure":"metric-chart-empty")
          }
        }.accessibilityIdentifier("metric-summary")
        Text(current.map{$0.date.formatted(date:.abbreviated,time:period==1 ? .shortened:.omitted)} ?? periodLabel(trend))
          .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).accessibilityIdentifier("metric-period-label")
          .accessibilityValue(viewportAccessibilityValue(range))
      }
      .frame(maxWidth:.infinity,alignment:.leading)
      .overlay(alignment:.topTrailing) {
        if summary != nil && incomplete {
          Text(tr("统计仅基于目前已读取的记录。","統計僅基於目前已讀取的記錄。","Statistics reflect only currently retrieved records."))
            .font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.65)
            .frame(maxWidth:220,alignment:.trailing).accessibilityIdentifier("detail-partial-records")
        }
      }
      // The partial-read status lives in the existing header's upper
      // trailing area, preserving plot height without a phantom spacer.
      plot(chart,current,chartOther,visible:trend,axisTicks:axisTicks,heading:heading)
      if metric.id=="GLU" {
        HStack {
          HStack(spacing:5) {
            Circle().fill(ink).frame(width:9,height:9)
            Text(glucoseLegend(chart.component)).font(.caption.weight(.semibold))
            Text((current?.value ?? (visiblePoints.count==1 ? visiblePoints.first?.value:nil)).map{formatted($0)} ?? "--").font(.caption.weight(.semibold))
          }.padding(.horizontal,10).padding(.vertical,6).background(ink.opacity(0.12),in:Capsule())
          Spacer(minLength:6)
          if hasLocalHistory || systemVisible {NavigationLink {history} label:{
            Text(tr("显示更多血糖数据","顯示更多血糖資料","Show More Blood Glucose Data"))
              .font(.footnote.weight(.semibold)).foregroundStyle(ink)
              .lineLimit(1).minimumScaleFactor(0.75)
          }.buttonStyle(.plain).accessibilityIdentifier("show-history")}
        }.padding(.bottom,3)
      }
    }
  }
  private var history:some View {
    RecordedHistory(metric:metric,systemVisible:systemVisible,onUnitChanged:onUnitChanged)
      .environmentObject(health)
  }
  private var sourceAccess: some View {
    let localCount = rows.filter { $0.manual != nil }.count
    let providerCount = rows.filter { $0.manual == nil }.count
    return List {
      Section {
        HStack {
          Label(tr("本地记录", "本機記錄", "Local records"), systemImage: "internaldrive")
          Spacer()
          Text(String(localCount)).foregroundStyle(.secondary)
        }
        if systemVisible {
          HStack {
            Label(tr("Apple 健康", "Apple 健康", "Apple Health"), systemImage: "heart.text.square")
            Spacer()
            Text(String(providerCount)).foregroundStyle(.secondary)
          }
          Text(NativeWriteText.readOnly.text)
            .font(.footnote).foregroundStyle(.secondary)
        }
      } header: { primarySectionTitle(tr("数据源", "資料來源", "Data sources")) }
      if systemVisible && health.available {
        Section {
          Button(tr("检查健康访问权限", "檢查健康存取權限", "Review health access"), action: onReviewHealth)
          Text(tr("可在健康 App 的个人头像 → App 与服务中更改权限。", "可在健康 App 的個人頭像 → App 與服務中更改權限。", "Change permissions in the Health app under your profile, Apps and Services."))
            .font(.footnote).foregroundStyle(.secondary)
        } header: { primarySectionTitle(tr("访问", "存取", "Access")) }
      }
    }.navigationTitle(tr("数据源与访问", "資料來源與存取", "Data Sources & Access")).navigationBarTitleDisplayMode(.inline)
  }
  private var optionsPanelColor: Color {
    Color(uiColor: appearance == .dark ? .secondarySystemGroupedBackground : .systemGroupedBackground)
  }
  private var optionsCardColor: Color {
    Color(uiColor: appearance == .dark ? .tertiarySystemGroupedBackground : .secondarySystemGroupedBackground)
  }
  private var aboutText: String? {
    return metric.about?[languageTag] ?? metric.about?["en"]
  }
  private var aboutTitle: String {
    tr("关于{metric}", "關於{metric}", "About {metric}").replacingOccurrences(of: "{metric}", with: metric.title)
  }
  private func panelTitle(_ title: String) -> some View {
    Text(title).font(.title2.bold()).foregroundStyle(.primary).padding(.leading, 16)
      .frame(maxWidth: .infinity, alignment: .leading)
  }
  private func optionRow(_ title: String, accessory: String? = nil, disclosure: Bool = false, selected: Bool? = nil) -> some View {
    HStack(spacing: 10) {
      Text(title).font(.body).foregroundStyle(.primary)
      Spacer(minLength: 4)
      if let accessory { Text(accessory).font(.body).foregroundStyle(.secondary) }
      if let selected {
        Image(systemName: selected ? "minus.circle.fill" : "pin.circle.fill")
          .font(.system(size: 22)).foregroundStyle(selected ? Color(uiColor: .systemGray) : Color(uiColor: .systemYellow))
          .accessibilityHidden(true)
      }
      if disclosure { Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(.tertiary).accessibilityHidden(true) }
    }.padding(.horizontal, 16).frame(minHeight: 52).contentShape(Rectangle())
  }
  private var rowDivider: some View { Divider().padding(.leading,16) }
  private var options: some View {
    func normalizedKeys(_ raw: String) -> [String] {
      var seen = Set<String>()
      return raw.split(separator: ",").map(String.init).map(canonicalMetricID).filter { seen.insert($0).inserted }
    }
    let keys = !pinsCustomized && pins == "weight,HR,FPG" ? [] : normalizedKeys(pins)
    let pinned = keys.contains(metric.id)
    let quickKeys = normalizedKeys(quickRecordIDs)
    let quick = quickKeys.contains(metric.id)
    let units = metric.factors.keys.filter { key in
      guard let factor = metric.factors[key] else { return false }
      return factor.isFinite && factor > 0
    }.sorted { lhs, rhs in
      if lhs == metric.unit { return rhs != metric.unit }
      if rhs == metric.unit { return false }
      return lhs < rhs
    }
    return VStack(alignment: .leading, spacing: 18) {
      if let about = aboutText, !about.isEmpty {
        VStack(alignment: .leading, spacing: 9) {
          panelTitle(aboutTitle)
          Text(about).font(.body).foregroundStyle(.primary)
            .fixedSize(horizontal:false, vertical:true)
            .padding(16).frame(maxWidth:.infinity, alignment:.leading)
            .background(optionsCardColor, in: RoundedRectangle(cornerRadius:24))
        }
      }
      VStack(alignment: .leading, spacing: 9) {
        panelTitle(tr("选项", "選項", "Options"))
        VStack(alignment: .leading, spacing: 0) {
          if metric.isCustom,let definition=customDefinitions.first(where:{$0.key==metric.id}) {
            NavigationLink { EditCustomMetricIcon(definition) } label: {
              HStack {
                Text(CustomMetricIcon.title).foregroundStyle(.primary)
                Spacer()
                Image(systemName:CustomMetricIcon.symbol(definition.icon)).foregroundStyle(.indigo)
                Image(systemName:"chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
              }.padding(16).frame(maxWidth:.infinity,minHeight:44)
                .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("edit-custom-icon")
            rowDivider
          }
          if HealthBridge.canRecord(metric) {Button {
            quickRecordIDs = (quick ? quickKeys.filter { $0 != metric.id } : quickKeys + [metric.id]).joined(separator: ",")
          } label: {
            optionRow(quick ? tr("从快速记录移除", "從快速記錄移除", "Remove from Quick Record") : tr("添加到快速记录", "加入快速記錄", "Add to Quick Record"), selected: quick)
          }.buttonStyle(.plain).accessibilityIdentifier("toggle-quick-record")
          rowDivider}
          Button {
            pinsCustomized = true
            pins = (pinned ? keys.filter { $0 != metric.id } : keys + [metric.id]).joined(separator: ",")
          } label: {
            optionRow(pinned ? tr("取消置顶", "取消置頂", "Unpin") : tr("置顶", "置頂", "Pin"), selected: pinned)
          }.buttonStyle(.plain).accessibilityIdentifier("pin")
          rowDivider
          NavigationLink { MetricRemindersView(metric:metric) } label: {
            optionRow(ReminderText.reminders.text,accessory:reminders.items(metric.id).isEmpty ? nil : reminders.items(metric.id).count.formatted(),disclosure:true)
          }.buttonStyle(.plain).accessibilityIdentifier("metric-reminders")
        }.background(optionsCardColor,in: RoundedRectangle(cornerRadius:24))
        Text(tr("主题将在“摘要”顶部显示。", "主題將在「摘要」頂部顯示。", "Pinned topics appear at the top of Summary."))
          .font(.footnote).foregroundStyle(.secondary).padding(.horizontal,16)
      }
      VStack(alignment: .leading, spacing: 0) {
        if hasLocalHistory || systemVisible {NavigationLink { history } label: {
            optionRow(tr("显示所有数据", "顯示所有資料", "Show All Data"), disclosure: true)
          }.buttonStyle(.plain).accessibilityIdentifier("show-history")
        rowDivider}
        NavigationLink { sourceAccess } label: {
          optionRow(tr("数据源与访问", "資料來源與存取", "Data Sources & Access"), disclosure: true)
        }.buttonStyle(.plain).accessibilityIdentifier("data-sources")
        if !plotUnit.isEmpty {
          rowDivider
          if units.count > 1 {
            Menu {
              ForEach(units, id: \.self) { unit in
                Button {
                  storedUnit = unit
                  onUnitChanged()
                } label: {
                  if unit == displayUnit { Label(metricDisplayUnit(unit, metric: metric), systemImage: "checkmark") }
                  else { Text(metricDisplayUnit(unit, metric: metric)) }
                }.accessibilityIdentifier("display-unit-" + unit)
              }
            } label: {
              optionRow(tr("单位", "單位", "Unit"), accessory: plotUnit, disclosure: true)
            }.foregroundStyle(.primary).accessibilityIdentifier("detail-unit")
          } else {
            optionRow(tr("单位", "單位", "Unit"), accessory: plotUnit)
              .accessibilityIdentifier("detail-unit-fixed")
          }
        }
      }.background(optionsCardColor,in: RoundedRectangle(cornerRadius:24))
    }.padding(.horizontal,20).padding(.top,22).padding(.bottom,24)
      .frame(maxWidth:.infinity,alignment:.leading).background(optionsPanelColor)
  }
  var body: some View {
    ScrollView {
      let layout = usesTwoPanes
        ? AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
      layout {
        VStack(alignment:.leading,spacing:0) {
          trend()
        }.padding(.horizontal,16).padding(.top,8).padding(.bottom,10)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(Color(uiColor:.systemBackground))
        options
          .frame(maxWidth:usesTwoPanes ? 335:.infinity,alignment:.leading)
          .frame(minHeight:usesTwoPanes && (UIDevice.current.userInterfaceIdiom == .pad || UIDevice.current.userInterfaceIdiom == .mac) ? detailViewportHeight:0,alignment:.topLeading)
          .background(usesTwoPanes ? optionsPanelColor : Color.clear)
      }.frame(maxWidth:.infinity,alignment:.leading)
    }
    .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
      wideChart = size.width >= 535
      expandedDetail = size.width >= 790
      detailViewportHeight=size.height
    }
    .background(Color(uiColor:.systemBackground))
    .task(id:dataKey) { prepareChart() }
    .task(id:health.refreshVersion) {
      settleInitialRange()
      if systemVisible {
        providerEarliest=await health.earliestDetailDate(key:metric.id)
      } else {providerEarliest=nil}
    }
    .task(id:"\(period)-\(resolvedStart.timeIntervalSince1970)-\(health.refreshVersion)-\(systemVisible)-\(pan != nil)-\(inertiaTask != nil)") {
      // Swift Charts updates the binding during the drag and deceleration.
      // Cancel superseded tasks rather than issue one HealthKit query per frame.
      guard systemVisible,pan==nil,inertiaTask==nil else{return}
      try? await Task.sleep(for:.milliseconds(250))
      guard !Task.isCancelled,pan==nil,inertiaTask==nil else{return}
      let visible=visibleRange
      if !health.detailCoverageComplete(for:metric.id,from:visible.lowerBound,to:visible.upperBound) {
        let query=MetricTrend.queryRange(visible:visible,period:period)
        let neighborBin:Calendar.Component? = policy != .sum && metric.fields == nil ? (period==1 ? .hour:period<=30 ? .day:.month):nil
        await health.loadDetailHistory(key:metric.id,from:query.lowerBound,to:query.upperBound,neighborBin:neighborBin)
      }
    }
    .onChange(of:overview.first?.id) {
      if !browsedHistory && overviewSamples.contains(where:{$0.value.isFinite}) {
        let next=initialRange
        visibleDuration=next.upperBound.timeIntervalSince(next.lowerBound)
        scrollStart=next.lowerBound
      }
    }
    .onDisappear {stopInertia();pan=nil;verticalPan=false}
    .navigationTitle(metric.title).navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement:.principal) { MetricTitle(metric:metric).font(.headline).foregroundStyle(.primary) }
      ToolbarItem(placement:.topBarTrailing) {
        if HealthBridge.canRecord(metric) {Button { add = metric } label: { Image(systemName: "plus").foregroundStyle(.primary) }
          .tint(Color(uiColor: .label))
          .accessibilityLabel(tr("添加数据", "加入資料", "Add data")).accessibilityIdentifier("add")}
      }
    }
  }
}

private enum HistoryText {
  case more,retry
  var text:String {
    let map:[String:String]
    switch self {
    case .more:map=["zh-Hans":"加载更多","zh-Hant":"載入更多","ja":"さらに読み込む","ko":"더 불러오기","de":"Mehr laden"]
    case .retry:map=["zh-Hans":"读取失败，重试","zh-Hant":"讀取失敗，重試","ja":"読み取りに失敗しました。再試行","ko":"읽기 실패, 다시 시도","de":"Lesefehler. Erneut versuchen"]
    }
    return map[languageTag] ?? localizedEnglish(self == .more ? "Load more":"Could not read. Try again.")
  }
}


/// Owns the live SwiftData query rather than capturing the parent detail's
/// chart snapshot in a NavigationLink destination.
private struct RecordedHistory:View {
  let metric:Metric
  let systemVisible:Bool
  let onUnitChanged:()->Void
  @EnvironmentObject var health:HealthBridge
  @Environment(\.modelContext) var db
  @Environment(\.healthPreferences) var preferences
  @Query(sort:\Reading.date,order:.reverse) var all:[Reading]
  @State var failed=false
  @State var pending: Reading?
  @State var edit: Reading?
  @State private var editingHistory=false
  @State private var nativeHistory:[HealthDatum]=[]
  @State private var nextHistoryPage:Date?
  @State private var historyLoading=false
  @State private var historyFailed=false
  @State private var historyToken=UUID()

  private var hasLocalHistory:Bool {all.contains{canonicalMetricID($0.key)==metric.id}}
  private var displayUnit:String {metricPreferredUnit(metric,candidate:preferences.string(forKey:"unit."+metric.id) ?? metric.unit)}
  private var plotUnit:String {metricDisplayUnit(displayUnit,metric:metric)}
  private func displayValue(_ value:Double)->Double {metricConvertedValue(value,metric:metric,unit:displayUnit)}
  private var allRecordedTitle:String {
    ["zh-Hans":"所有已记录的数据","zh-Hant":"所有已記錄的資料","ja":"すべての記録データ","ko":"기록된 모든 데이터","de":"Alle aufgezeichneten Daten"][languageTag] ?? localizedEnglish("All Recorded Data")
  }
  private func historyContent(_ r: DisplayReading) -> some View {
    HStack(spacing:8) {
      if r.ownSource {
        Image("HistorySourceIcon").resizable().scaledToFit().frame(width:27,height:27).clipShape(RoundedRectangle(cornerRadius:6))
          .accessibilityHidden(true)
      } else {
        Image(systemName:"heart.text.square").font(.system(size:22)).foregroundStyle(.secondary).frame(width:27)
          .accessibilityHidden(true)
      }
      VStack(alignment:.leading,spacing:2) {
        Text(metric.readingText(displayValue(r.value),r.secondary,unit:displayUnit))
          .foregroundStyle(.primary).font(.body.weight(.medium)).lineLimit(1).minimumScaleFactor(0.75)
        if let context=r.mealContext,context != .unspecified {Text(context.label).font(.caption2).foregroundStyle(.secondary).lineLimit(1)}
        if let name=r.sourceName,!r.ownSource {Text(name).font(.caption2).foregroundStyle(.secondary).lineLimit(1)}
      }
      Spacer(minLength:4)
      Text(compactMetricDate(r.date)+" "+r.date.formatted(.dateTime.hour().minute()))
        .font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.78)
      if !editingHistory && r.manual != nil {Image(systemName:"chevron.right").foregroundStyle(.tertiary).font(.footnote.weight(.semibold))}
    }.frame(minHeight:30).contentShape(Rectangle())
      .accessibilityElement(children:.ignore)
      .accessibilityLabel([metric.readingText(displayValue(r.value),r.secondary,unit:displayUnit),r.date.formatted(),
        r.unit == displayUnit ? "" : tr("原始数值","原始數值","Original measurement")+": "+metric.readingText(r.raw,r.secondary,unit:r.unit),
        r.mealContext?.label ?? "",r.note,r.sourceName ?? (r.ownSource ? (language == 1 ? "衡記" : (language == 0 ? "衡记" : "HealthMore")) : "Apple Health")].filter{!$0.isEmpty}.joined(separator:", "))
  }
  private func loadHistoryPage(reset:Bool=false) async {
    guard systemVisible else{nativeHistory=[];nextHistoryPage=nil;return}
    if reset {historyToken=UUID();nativeHistory=[];nextHistoryPage=nil;historyLoading=false}
    guard !historyLoading else{return}
    let token=historyToken
    historyLoading=true;historyFailed=false
    defer{if token==historyToken{historyLoading=false}}
    do {
      let page=try await health.historyPage(metric:metric,before:nextHistoryPage)
      guard !Task.isCancelled,historyToken==token,systemVisible else{return}
      let known=Set(nativeHistory.map(\.id));nativeHistory += page.rows.filter{!known.contains($0.id)}
      nextHistoryPage=page.before
    } catch {if !Task.isCancelled && historyToken==token{historyFailed=true}}
  }
  var body: some View {
    let historyRows=DisplayReading.merged(all.filter{canonicalMetricID($0.key)==metric.id},systemVisible ? nativeHistory:[])
    return List {
      if historyRows.isEmpty && !historyLoading {
        ContentUnavailableView(tr("暂无记录", "暫無記錄", "No records"), systemImage: metric.symbol)
      }
      Section {
        ForEach(historyRows) { r in
          if let manual=r.manual {
            HStack(spacing:8) {
              if editingHistory {
                Button {pending=manual} label:{
                  Image(systemName:"minus.circle.fill").font(.title2).foregroundStyle(.red)
                }.buttonStyle(.borderless).accessibilityLabel(tr("删除","刪除","Delete")).accessibilityIdentifier("history-delete")
              }
              Button {edit=manual} label:{historyContent(r)}
                .buttonStyle(.plain).accessibilityIdentifier("reading")
            }.swipeActions(allowsFullSwipe:false) {
              Button(role:.destructive){pending=manual} label:{Label(tr("删除","刪除","Delete"),systemImage:"trash")}
            }
          } else {
            historyContent(r).accessibilityIdentifier("health-reading")
          }
        }
        if historyLoading {ProgressView().frame(maxWidth:.infinity)}
        if nextHistoryPage != nil && !historyLoading {
          Button(HistoryText.more.text) {Task{await loadHistoryPage()}}
            .accessibilityIdentifier("load-more-history")
        }
        if historyFailed {Button(HistoryText.retry.text){Task{await loadHistoryPage(reset:nativeHistory.isEmpty)}}}
      } header:{Text(plotUnit).textCase(nil)}
      if systemVisible {Text(NativeWriteText.readOnly.text).font(.footnote).foregroundStyle(.secondary)}
      if failed { Text(tr("删除失败", "刪除失敗", "Delete failed")) }
    }.listStyle(.insetGrouped)
    .navigationTitle(allRecordedTitle).navigationBarTitleDisplayMode(.inline)
    .toolbar {ToolbarItem(placement:.topBarTrailing){
      if hasLocalHistory {Button(editingHistory ? tr("完成","完成","Done"):tr("编辑","編輯","Edit")){withAnimation(.default){editingHistory.toggle()}}
        .accessibilityIdentifier("edit-history")}
    }}
    .task(id:health.refreshVersion){await loadHistoryPage(reset:true)}
    .onDisappear {editingHistory=false;historyToken=UUID();nativeHistory=[];nextHistoryPage=nil;historyLoading=false}
    .sheet(item: $edit, onDismiss: onUnitChanged) { row in Editor(metric: metric, existing: row) }
    .alert(tr("删除这条记录？", "刪除此記錄？", "Delete this record?"),
      isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending
    ) { row in
      Button(tr("删除", "刪除", "Delete"), role: .destructive) {
        db.delete(row)
        do { try db.save() } catch { db.rollback(); failed = true }
      }
      Button(tr("取消", "取消", "Cancel"), role: .cancel) {}
    } message: { row in Text("\(metric.readingText(row.raw,row.secondary,unit:row.unit)) \(metricDisplayUnit(row.unit, metric: metric)) · \(row.date.formatted())") }
  }
}
