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
    let current = MetricTrend(samples: [], period: period, policy: .mean, now: now, calendar: calendar).bounds
    let valid = samples.filter { $0.value.isFinite }
    if valid.contains(where: { current.contains($0.date) }) { return now }
    return valid.map(\.date).max() ?? now
  }
  /// Calendar-relative paging (not fixed seconds, so DST and varying months
  /// keep the visible date interval correct). The latest page has no future page.
  static func pageAnchor(from anchor:Date,period:Int,direction:Int,now:Date=Date(),calendar:Calendar = .current)->Date {
    guard direction != 0 else{return anchor}
    let step=direction>0 ? 1:-1
    let unit:Calendar.Component,amount:Int
    switch normalizedPeriod(period) {
    case 1:unit = .day;amount=step
    case 7:unit = .day;amount=step*7
    case 30:unit = .month;amount=step
    case 180:unit = .month;amount=step*6
    default:unit = .year;amount=step
    }
    let current=MetricTrend(samples:[],period:period,policy:.mean,now:anchor,calendar:calendar).bounds
    let latest=MetricTrend(samples:[],period:period,policy:.mean,now:now,calendar:calendar).bounds
    if step>0 && current.lowerBound>=latest.lowerBound{return anchor}
    guard let shifted=calendar.date(byAdding:unit,value:amount,to:anchor) else{return anchor}
    return min(shifted,now)
  }
  let calendar: Calendar
  let period: Int
  let bounds: Range<Date>
  let component: Calendar.Component
  let ticks: [Date]
  let buckets: [Bucket]
  let summary: Double?
  let policy: Policy
  init(samples: [Sample], period: Int, policy: Policy, now: Date = Date(), calendar: Calendar = .current) {
    let cal = calendar
    self.calendar = cal; self.period = period; self.policy = policy
    let today = cal.startOfDay(for: now)
    let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!
    let month = cal.dateInterval(of: .month, for: today)!
    let year = cal.dateInterval(of: .year, for: today)!
    let range: Range<Date>
    switch period {
    case 1: range = today..<tomorrow
    case 7: range = cal.date(byAdding: .day, value: -6, to: today)!..<tomorrow
    case 30: range = month.start..<month.end
    case 180: range = cal.date(byAdding: .month, value: -5, to: month.start)!..<month.end
    default: range = year.start..<year.end
    }
    bounds = range
    var valid = samples.filter { range.contains($0.date) && $0.value.isFinite }
    // Provider daily totals already combine source samples; don't add manual copies of that day a second time.
    if policy == .sum {
      let covered = Set(valid.filter(\.daily).map { cal.startOfDay(for: $0.date) })
      valid = valid.filter { $0.daily || !covered.contains(cal.startOfDay(for: $0.date)) }
    }
    let bin: Calendar.Component = period == 1 && !valid.contains(where: \.daily) ? .hour : period <= 30 ? .day : .month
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
    var labels: [Date] = []
    let tickComponent: Calendar.Component = period == 1 ? .hour : period <= 30 ? .day : .month
    let stride = period == 1 ? 6 : period == 30 ? 7 : 1
    var date = range.lowerBound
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
  @Environment(\.colorScheme) private var appearance
  @Query(sort: \Reading.date, order: .reverse) var all: [Reading]
  @Environment(\.modelContext) var db
  @State var failed = false
  @State var pending: Reading?
  @State var edit: Reading?
  @State var selected: Date?
  @State private var wideChart = false
  @State private var expandedDetail = false
  @Environment(\.dynamicTypeSize) private var detailTypeSize
  private var chartHeight: CGFloat { wideChart ? 310 : 240 }
  private var usesTwoPanes: Bool { expandedDetail && !detailTypeSize.isAccessibilitySize }
  @AppStorage(MetricTrend.periodPreferenceKey) private var storedPeriod = 30
  private var period: Int { MetricTrend.normalizedPeriod(storedPeriod) }
  private var periodSelection: Binding<Int> {
    Binding(get: { period }, set: { storedPeriod = MetricTrend.normalizedPeriod($0) })
  }
  @State private var viewportAnchor: Date?
  @State private var browsedHistory=false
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
  private var resolvedAnchor: Date {
    viewportAnchor ?? MetricTrend.preferredAnchor(samples: overviewSamples, period: period)
  }
  private func settleAnchorIfNeeded() {
    guard viewportAnchor == nil, overviewSamples.contains(where: { $0.value.isFinite }) else { return }
    viewportAnchor = MetricTrend.preferredAnchor(samples: overviewSamples, period: period)
  }
  var rows: [DisplayReading] {
    DisplayReading.merged(all.filter { canonicalMetricID($0.key) == metric.id }, systemVisible ? health.detailValues(for: metric.id) : [])
  }
  private func pageHistory(_ direction:Int) {
    let next=MetricTrend.pageAnchor(from:resolvedAnchor,period:period,direction:direction)
    guard next != resolvedAnchor else{return}
    selected=nil
    let currentBounds=MetricTrend(samples:[],period:period,policy:policy).bounds
    browsedHistory = !currentBounds.contains(next)
    // Hold the intentionally chosen interval, even if it has no records.
    withAnimation(.easeInOut(duration:0.18)){viewportAnchor=next}
  }
  private func finishHistoryDrag(_ value:DragGesture.Value) {
    let x=value.translation.width,y=value.translation.height
    guard abs(x)>max(28,abs(y)*1.25) else{return}
    pageHistory(x>0 ? -1:1)
  }
  private var historySwipe:some Gesture {
    DragGesture(minimumDistance:18).onEnded(finishHistoryDrag)
  }
  private var ink: Color { metric.color }
  private var policy: MetricTrend.Policy { MetricTrend.policies[metric.id] ?? .mean }
  private var plotUnit: String { metricDisplayUnit(displayUnit, metric: metric) }
  private func formatted(_ value: Double) -> String { metricDisplayValue(value, metric: metric, unit: displayUnit) }
  private func displayValue(_ canonical: Double) -> Double { metricConvertedValue(canonical, metric: metric, unit: displayUnit) }
  private func scale(_ points: [MetricTrend.Bucket]) -> [Double] {
    let values = points.map(\.value)
    let low = policy == .sum ? min(0, values.min() ?? 0) : values.min() ?? 0
    let high = values.max() ?? 1
    let raw = high > low ? (high - low) / 3 : max(abs(low) * 0.01, 0.1)
    let base = pow(10.0, floor(log10(raw)))
    let step = ([1.0, 2, 2.5, 5, 10].first { $0 * base >= raw } ?? 10) * base
    let bottom = floor(low / step) * step
    return (0...4).map { bottom + Double($0) * step }
  }
  private func axisLabel(_ date: Date) -> String {
    let f = DateFormatter()
    if period == 365 || period == 180 {
      f.setLocalizedDateFormatFromTemplate("M")
    } else if period == 7 { f.setLocalizedDateFormatFromTemplate("EEEEE") }
    else if period == 30 { f.setLocalizedDateFormatFromTemplate("d") }
    else { f.setLocalizedDateFormatFromTemplate("HH") }
    return f.string(from: date)
  }
  private func periodLabel(_ trend: MetricTrend) -> String {
    let f = DateFormatter()
    if period == 365 { f.setLocalizedDateFormatFromTemplate("y"); return f.string(from: trend.bounds.lowerBound) }
    if period == 30 { f.setLocalizedDateFormatFromTemplate("yMMMM"); return f.string(from: trend.bounds.lowerBound) }
    if period == 1 { return trend.bounds.lowerBound.formatted(date: .abbreviated, time: .omitted) }
    return (trend.bounds.lowerBound..<trend.bounds.upperBound.addingTimeInterval(-1)).formatted(date: .abbreviated, time: .omitted)
  }
  private func plot(_ trend: MetricTrend, _ current: MetricTrend.Bucket?, _ other: MetricTrend?) -> some View {
    let y = scale(trend.buckets + (other?.buckets ?? []))
    let x = trend.bounds.lowerBound...trend.bounds.upperBound
    return Chart {
      ForEach(trend.buckets) { r in
        if let second = other?.buckets.first(where: { $0.date == r.date }) {
          RuleMark(x: .value("Date", r.date, unit: trend.component), yStart: .value(metric.unit,second.value), yEnd: .value(metric.unit,r.value))
            .foregroundStyle(ink.opacity(0.45)).lineStyle(StrokeStyle(lineWidth: 5,lineCap: .round))
          PointMark(x: .value("Date",r.date,unit:trend.component), y: .value(metric.unit,r.value)).foregroundStyle(ink)
          PointMark(x: .value("Date",r.date,unit:trend.component), y: .value(metric.unit,second.value)).foregroundStyle(ink)
        } else if policy == .sum {
          BarMark(x: .value("Date", r.date, unit: trend.component), y: .value(metric.unit, r.value))
            .foregroundStyle(ink.opacity(0.85)).cornerRadius(2)
        } else {
          LineMark(x: .value("Date", r.date, unit: trend.component), y: .value(metric.unit, r.value), series: .value("Series", r.series))
            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)).foregroundStyle(ink)
          PointMark(x: .value("Date", r.date, unit: trend.component), y: .value(metric.unit, r.value))
            .symbol { Circle().fill(Color(uiColor: .systemBackground)).stroke(ink, lineWidth: 2).frame(width: 6, height: 6) }
        }
      }
      if let current, selected != nil {
        RuleMark(x: .value("Date", current.date, unit: trend.component)).foregroundStyle(Color.secondary.opacity(0.6))
        PointMark(x: .value("Date", current.date, unit: trend.component), y: .value(metric.unit, current.value)).foregroundStyle(ink).symbolSize(90)
      }
    }
    .chartXScale(domain: x, range: .plotDimension(padding: 2))
    .chartYScale(domain: y[0]...y[4], range: .plotDimension(padding: 3))
    .chartYAxis {
      AxisMarks(position: .trailing, values: y) { tick in
        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.65)).foregroundStyle(Color.secondary.opacity(0.25))
        AxisValueLabel { if let n = tick.as(Double.self) { Text(n.formatted(.number.precision(.fractionLength(0...4)))).font(.caption2) } }
      }
    }
    .chartXAxis {
      AxisMarks(values: trend.ticks) { tick in
        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3])).foregroundStyle(Color.secondary.opacity(0.36))
        AxisValueLabel(anchor: .topLeading) { if let d = tick.as(Date.self) { Text(axisLabel(d)).font(.caption2).padding(.top, 3) } }
      }
    }
    .chartXSelection(value: $selected)
    .chartGesture { proxy in
      SpatialTapGesture().onEnded { tap in proxy.selectXValue(at: tap.location.x) }
        .simultaneously(with: historySwipe)
    }.frame(height:chartHeight).accessibilityIdentifier("metric-chart")
      .accessibilityAction(named:Text(tr("上一时间段","上一時段","Previous period"))){pageHistory(-1)}
      .accessibilityAction(named:Text(tr("下一时间段","下一時段","Next period"))){pageHistory(1)}
  }
  func trend(_ readings: [DisplayReading]) -> some View {
    let trend = MetricTrend(samples: readings.map { .init(date: $0.date, value: displayValue($0.value), daily: $0.daily) }, period: period, policy: policy, now: resolvedAnchor)
    let other = metric.fields == nil ? nil : MetricTrend(samples: readings.compactMap { row in
      row.secondary.map { MetricTrend.Sample(date:row.date,value:$0,daily:false) }
    },period:period,policy:policy,now:resolvedAnchor)
    let current = selected.flatMap { date in trend.buckets.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) } }
    return VStack(alignment: .leading, spacing: 14) {
      Picker(tr("时间范围", "時間範圍", "Period"), selection: periodSelection) {
        Text(tr("日", "日", "D")).tag(1)
        Text(tr("周", "週", "W")).tag(7)
        Text(tr("月", "月", "M")).tag(30)
        Text(tr("6个月", "6個月", "6M")).tag(180)
        Text(tr("年", "年", "Y")).tag(365)
      }.pickerStyle(.segmented).onChange(of: period) {
        selected = nil
        if !browsedHistory {
          viewportAnchor = overviewSamples.contains(where: { $0.value.isFinite })
            ? MetricTrend.preferredAnchor(samples: overviewSamples, period: period) : nil
        }
      }
      let loading=systemVisible && health.detailLoading(for:metric.id)
      let incomplete=systemVisible && !health.detailCoverageComplete(for:metric.id,from:trend.bounds.lowerBound,to:trend.bounds.upperBound)
      if loading && trend.summary==nil {
        ProgressView().frame(maxWidth:.infinity,minHeight:chartHeight).contentShape(Rectangle()).simultaneousGesture(historySwipe)
      } else if let value = current?.value ?? trend.summary {
        VStack(alignment:.leading,spacing:3) {
          VStack(alignment:.leading,spacing:3) {
            Text(policy == .sum ? tr("总计", "總計", "Total") : policy == .latest ? tr("最新", "最新", "Latest") : tr("平均", "平均", "Average")).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            let second=current.flatMap{point in other?.buckets.first{$0.date==point.date}?.value} ?? other?.summary
            Text(metric.readingText(value,second,unit:displayUnit)).font(.system(size:38,weight:.bold,design:.default)) + Text(" "+plotUnit).font(.headline).foregroundColor(.secondary)
          }.accessibilityIdentifier("metric-summary")
          Text(current.map{$0.date.formatted(date:.abbreviated,time:.omitted)} ?? periodLabel(trend)).font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("metric-period-label")
        }
        if incomplete || loading {
          Text(tr("统计仅基于目前已读取的记录。", "統計僅基於目前已讀取的記錄。", "Statistics reflect only currently retrieved records.")).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("detail-partial-records")
        }
        plot(trend, current, other)
      } else if incomplete {
        ContentUnavailableView(tr("读取完整记录失败", "讀取完整記錄失敗", "Could not load complete records"),systemImage:"exclamationmark.circle").frame(maxWidth:.infinity,minHeight:220).contentShape(Rectangle()).simultaneousGesture(historySwipe)
      } else {
        VStack(alignment: .leading, spacing: 10) {
          Text(periodLabel(trend)).font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("metric-period-label")
          ContentUnavailableView(tr("这段时间没有记录", "這段時間沒有記錄", "No records in this period"), systemImage: metric.symbol)
            .frame(maxWidth:.infinity,minHeight:220).contentShape(Rectangle()).simultaneousGesture(historySwipe).accessibilityIdentifier("metric-chart-empty")
        }
      }
    }
  }
  private func historyContent(_ r: DisplayReading) -> some View {
    HStack {
      VStack(alignment: .leading, spacing: 4) {
        Text("\(metric.readingText(displayValue(r.value),r.secondary,unit:displayUnit)) \(plotUnit)").bold()
        if r.unit != displayUnit {
          Text(tr("原始数值", "原始數值", "Original measurement") + ": " + metricDisplayValue(r.raw, metric: metric, unit: r.unit) + " " + metricDisplayUnit(r.unit, metric: metric))
            .font(.caption).foregroundStyle(.secondary)
        }
        Text(r.daily ? r.date.formatted(date: .abbreviated, time: .omitted) : r.date.formatted()).font(.caption).foregroundStyle(.secondary)
        if let context = r.mealContext { Text(context.label).font(.caption.weight(.medium)).foregroundStyle(.secondary) }
        if !r.note.isEmpty { Text(r.note).font(.subheadline) }
        if r.manual == nil {
          Text(tr("Apple 健康", "Apple 健康", "Apple Health") + (r.daily ? " · " + tr("日合计", "日合計", "Daily total") : ""))
            .font(.caption).foregroundStyle(.secondary)
        }
      }
      Spacer()
      if r.manual != nil { Image(systemName: "pencil").foregroundStyle(.secondary) }
      else { Image(systemName: "heart.text.square").foregroundStyle(.secondary).accessibilityHidden(true) }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .contentShape(Rectangle())
  }
  private var history: some View {
    List {
      if rows.isEmpty {
        ContentUnavailableView(tr("暂无记录", "暫無記錄", "No records"), systemImage: metric.symbol)
      }
      ForEach(rows) { r in
        if let manual = r.manual {
          Button { edit = manual } label: { historyContent(r) }
            .buttonStyle(.plain).accessibilityIdentifier("reading")
            .swipeActions(allowsFullSwipe: false) {
              Button(role: .destructive) { pending = manual } label: { Label(tr("删除", "刪除", "Delete"), systemImage: "trash") }
            }
        } else {
          historyContent(r).accessibilityElement(children: .combine).accessibilityIdentifier("health-reading")
        }
      }
      if failed { Text(tr("删除失败", "刪除失敗", "Delete failed")) }
    }.navigationTitle(tr("历史记录", "歷史記錄", "History")).navigationBarTitleDisplayMode(.inline)
    .sheet(item: $edit, onDismiss: onUnitChanged) { row in Editor(metric: metric, existing: row) }
    .alert(tr("删除这条记录？", "刪除此記錄？", "Delete this record?"),
      isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending
    ) { row in
      Button(tr("删除", "刪除", "Delete"), role: .destructive) {
        db.delete(row)
        do { try db.save(); selected = nil } catch { db.rollback(); failed = true }
      }
      Button(tr("取消", "取消", "Cancel"), role: .cancel) {}
    } message: { row in Text("\(metric.readingText(row.raw,row.secondary,unit:row.unit)) \(metricDisplayUnit(row.unit, metric: metric)) · \(row.date.formatted())") }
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
          Text(tr("以上为当前已读取的记录，系统健康数据只读。", "以上為目前已讀取的記錄，系統健康資料唯讀。", "Counts reflect records currently loaded. System health records are read-only."))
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
    guard metric.isSupplemental else { return nil }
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
          Button {
            quickRecordIDs = (quick ? quickKeys.filter { $0 != metric.id } : quickKeys + [metric.id]).joined(separator: ",")
          } label: {
            optionRow(quick ? tr("从快速记录移除", "從快速記錄移除", "Remove from Quick Record") : tr("添加到快速记录", "加入快速記錄", "Add to Quick Record"), selected: quick)
          }.buttonStyle(.plain).accessibilityIdentifier("toggle-quick-record")
          rowDivider
          Button {
            pinsCustomized = true
            pins = (pinned ? keys.filter { $0 != metric.id } : keys + [metric.id]).joined(separator: ",")
          } label: {
            optionRow(pinned ? tr("取消置顶", "取消置頂", "Unpin") : tr("置顶", "置頂", "Pin"), selected: pinned)
          }.buttonStyle(.plain).accessibilityIdentifier("pin")
        }.background(optionsCardColor,in: RoundedRectangle(cornerRadius:24))
        Text(tr("主题将在“摘要”顶部显示。", "主題將在「摘要」頂部顯示。", "Pinned topics appear at the top of Summary."))
          .font(.footnote).foregroundStyle(.secondary).padding(.horizontal,16)
      }
      VStack(alignment: .leading, spacing: 0) {
        NavigationLink { history } label: {
          optionRow(tr("显示所有数据", "顯示所有資料", "Show All Data"), disclosure: true)
        }.buttonStyle(.plain).accessibilityIdentifier("show-history")
        rowDivider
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
        VStack(alignment: .leading, spacing: 16) {
          trend(rows)
          if let latest = rows.first {
            HStack {
              Text(tr("最新", "最新", "Latest")).font(.subheadline.weight(.semibold))
              Spacer()
              Text(metric.readingText(displayValue(latest.value),latest.secondary,unit:displayUnit) + " " + plotUnit).font(.subheadline).foregroundStyle(.secondary)
            }
          }
        }.padding(.horizontal,16).padding(.vertical,12)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(Color(uiColor:.systemBackground))
        options.frame(maxWidth: usesTwoPanes ? 335 : .infinity, alignment: .leading)
      }.frame(maxWidth:.infinity,alignment:.leading)
    }
    .onGeometryChange(for: Int.self) { Int($0.size.width) } action: { width in
      wideChart = width >= 535
      expandedDetail = width >= 790
    }
    .background(Color(uiColor:.systemBackground))
    .task(id: "\(period)-\(MetricTrend(samples: [], period: period, policy: policy, now: resolvedAnchor).bounds.lowerBound.timeIntervalSince1970)-\(health.refreshVersion)") {
      settleAnchorIfNeeded()
      let range = MetricTrend(samples: [], period: period, policy: policy, now: resolvedAnchor).bounds
      if systemVisible { await health.loadDetailHistory(key: metric.id, from: range.lowerBound, to: range.upperBound) }
    }
    .onChange(of: overview.first?.id) { settleAnchorIfNeeded() }
    .navigationTitle(metric.title).navigationBarTitleDisplayMode(.inline)
    .toolbar {
      Button { add = metric } label: { Image(systemName: "plus").foregroundStyle(.primary) }
        .tint(Color(uiColor: .label))
        .accessibilityLabel(tr("添加数据", "加入資料", "Add data")).accessibilityIdentifier("add")
    }
  }
}
