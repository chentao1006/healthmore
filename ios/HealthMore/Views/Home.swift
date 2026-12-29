import Charts
import SwiftData
import SwiftUI

/// Compact cards show month/day for this calendar year, and include the year for older records.
func compactMetricDate(_ date: Date, now: Date = Date(), calendar: Calendar = .autoupdatingCurrent, locale: Locale = .autoupdatingCurrent) -> String {
  var style = Date.FormatStyle().locale(locale).month(.abbreviated).day()
  style.calendar = calendar
  style.timeZone = calendar.timeZone
  return date.formatted(calendar.isDate(date, equalTo: now, toGranularity: .year) ? style : style.year())
}

// Explicit semantic label color avoids List's secondary section-header styling.
func primarySectionTitle(_ title: String) -> some View {
  Text(title).font(.headline).foregroundStyle(Color(uiColor: .label)).textCase(nil)
}

extension Metric {
  var symbol: String {
    switch categoryKey {
    case "Body": return "figure.stand"
    case "Vitals": return "heart.fill"
    case "Glucose": return "drop.circle.fill"
    case "Activity", "Mobility": return "figure.walk"
    case "Sleep": return "bed.double.fill"
    case "Cardiovascular": return "waveform.path.ecg"
    case "Respiratory": return "lungs.fill"
    case "Nutrition", "Dietary intake": return "leaf.fill"
    case "Environment": return "sun.max.fill"
    case "Wellbeing": return "heart.text.square.fill"
    case "CBC": return "drop.fill"
    case "Lipids": return "circle.hexagongrid.fill"
    case "Liver": return "cross.vial.fill"
    case "Kidney": return "cross.case.fill"
    case "Urinalysis": return "drop.halffull"
    case "Electrolytes": return "atom"
    case "Thyroid": return "waveform.path"
    case "Hormones": return "circle.grid.cross.fill"
    case "Inflammation": return "flame.fill"
    case "Custom": return "star.fill"
    default: return "testtube.2"
    }
  }
  private func adaptive(_ light: (Double, Double, Double), _ dark: (Double, Double, Double)) -> Color {
    Color(uiColor: UIColor { trait in
      let rgb = trait.userInterfaceStyle == .dark ? dark : light
      return UIColor(red: rgb.0, green: rgb.1, blue: rgb.2, alpha: 1)
    })
  }
  private func contrastColor(_ light: UInt32, _ dark: UInt32) -> Color {
    func rgb(_ code: UInt32) -> (Double, Double, Double) {
      (Double((code >> 16) & 255) / 255, Double((code >> 8) & 255) / 255, Double(code & 255) / 255)
    }
    return adaptive(rgb(light), rgb(dark))
  }
  var color: Color {
    if isSupplemental {
      // Distinct, semantic palettes with >=4.9:1 light / >=6.9:1 dark against grouped surfaces.
      switch categoryKey {
      case "CBC": return contrastColor(0xB3263C, 0xFF9BAA)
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
    case "Environment", "Glucose": return .orange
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
/// Apple Health's public identifiers have no category-title metadata. Keep this
/// presentation-only taxonomy separate from stable persisted metric IDs and manual lab groups.
private struct BrowseCategory: Identifiable {
  let id: String
  let title: String
  let symbol: String
  let color: Color
  let rank: Int

  static func system(_ metric: Metric) -> Self {
    let key = metric.id
    func make(_ id: String, _ title: String, _ symbol: String, _ color: Color, _ rank: Int) -> Self {
      .init(id: "system-" + id, title: title, symbol: symbol, color: color, rank: rank)
    }
    if ["temp", "SpO2", "RR", "wristTemp", "basalTemp", "skinTempDelta"].contains(key) {
      return make("vitals", tr("生命体征", "生命徵象", "Vitals"), "waveform.path.ecg.rectangle.fill", .pink, 1)
    }
    if metric.categoryKey == "Body" && key != "EDA" || ["GLU", "insulinDelivery", "basalMetabolicRate"].contains(key) {
      return make("metabolic", tr("代谢健康", "代謝健康", "Metabolic Health"), "figure.mind.and.body", .purple, 0)
    }
    if metric.categoryKey == "Sleep" {
      return make("sleep", tr("睡眠", "睡眠", "Sleep"), "bed.double.fill", .indigo, 2)
    }
    if ["environmentAudio", "headphoneAudio", "soundReduction"].contains(key) {
      return make("hearing", tr("听觉", "聽力", "Hearing"), "ear.fill", .blue, 3)
    }
    if metric.categoryKey == "Vitals" || ["FVC", "FEV1", "PEF"].contains(key) {
      return make("heartlungs", tr("心肺", "心肺", "Heart and Lungs"), "lungs.fill", .cyan, 4)
    }
    if key == "mindfulness" {
      return make("mental", tr("心理健康", "心理健康", "Mental Wellbeing"), "brain.head.profile", .teal, 5)
    }
    if key.hasPrefix("dietary") || key == "alcoholBeverages" {
      return make("nutrition", tr("营养摄入", "營養攝取", "Nutrition"), "carrot.fill", .green, 6)
    }
    if metric.categoryKey == "Activity" || ["runningStrideLength", "groundContactTime", "verticalOscillation"].contains(key) {
      return make("movement", tr("运动", "運動", "Movement"), "figure.run", .orange, 7)
    }
    if metric.categoryKey == "Mobility" {
      return make("mobility", tr("行动能力", "行動能力", "Mobility"), "figure.walk", .indigo, 8)
    }
    return make("other", tr("其他数据", "其他資料", "Other Data"), "cross.case.fill", .blue, 9)
  }
  static func manual(_ metric: Metric) -> Self {
    .init(id: "manual-" + metric.categoryKey, title: metric.groupTitle, symbol: metric.symbol,
          color: metric.color, rank: metric.categoryKey == "Custom" ? 99 : 50)
  }
}
/// Match each card's actual width and the largest intrinsic height. Unlike
/// LazyVGrid's top alignment, the background fills the complete shared height.
private struct EqualHeightCardGrid:Layout {
  let columns:Int
  let horizontalSpacing:CGFloat
  let verticalSpacing:CGFloat
  private func measurements(_ width:CGFloat,subviews:Subviews)->(CGFloat,[CGFloat]) {
    let count=max(columns,1)
    let cellWidth=max(0,(width-CGFloat(count-1)*horizontalSpacing)/CGFloat(count))
    let natural=subviews.map{$0.sizeThatFits(ProposedViewSize(width:cellWidth,height:nil)).height}
    if count == 1 {return(cellWidth,natural)}
    let maxHeight=natural.max() ?? 0
    return(cellWidth,Array(repeating:maxHeight,count:(subviews.count+count-1)/count))
  }
  func sizeThatFits(proposal:ProposedViewSize,subviews:Subviews,cache:inout ())->CGSize {
    let count=max(columns,1)
    let fallback=(subviews.map{$0.sizeThatFits(.unspecified).width}.max() ?? 0)*CGFloat(count)+CGFloat(count-1)*horizontalSpacing
    let width=proposal.width.flatMap{$0.isFinite ? $0:nil} ?? fallback
    let (_,heights)=measurements(width,subviews:subviews)
    return CGSize(width:width,height:heights.reduce(0,+)+CGFloat(max(0,heights.count-1))*verticalSpacing)
  }
  func placeSubviews(in bounds:CGRect,proposal:ProposedViewSize,subviews:Subviews,cache:inout ()) {
    let count=max(columns,1)
    let (width,heights)=measurements(bounds.width,subviews:subviews)
    var y=bounds.minY
    for (row,height) in heights.enumerated() {
      for col in 0..<count {
        let i=row*count+col
        guard i<subviews.count else{break}
        let x=bounds.minX+CGFloat(col)*(width+horizontalSpacing)
        subviews[i].place(at:CGPoint(x:x,y:y),anchor:.topLeading,proposal:ProposedViewSize(width:width,height:height))
      }
      y+=height+verticalSpacing
    }
  }
}

struct Home: View {
  @Query(sort: \Reading.date, order: .reverse) var rows: [Reading]
  @Query var custom: [Custom]
  @AppStorage("pins") var pins = ""
  @AppStorage("quickRecordIDs") private var quickRecordIDs = ""
  @Environment(\.healthPreferences) private var preferences
  @ObservedObject private var desktopRouter = DesktopRouter.shared
  @AppStorage("desktopEnabled") private var desktopEnabled=false
  @AppStorage("identityVerificationEnabled") private var desktopLocked=false
  @State private var preferenceRevision = 0
  private enum SummaryList: String, Identifiable { case quick, pinned; var id: String { rawValue } }
  @State private var editingList: SummaryList?
  @State private var editQuery = ""
  @FocusState private var editSearchFocused: Bool
  @AppStorage("pinsCustomized") var pinsCustomized = false
  @AppStorage("healthConnectionChoice") var healthConnectionChoice = ""
  @AppStorage("healthRequestedTypeIDs") private var healthRequestedTypeIDs = ""
  @AppStorage("healthPresentedTypeIDs") private var healthPresentedTypeIDs = ""
  @State private var offeredHealthTypeIDs: Set<String> = []
  @State private var isScopeUpgrade = false
  @State private var selectedTab = 0
  @StateObject private var health = HealthBridge()
  @Environment(\.scenePhase) private var scenePhase
  // A transient inactive phase (system alert, keyboard/access UI) is not a
  // trip to the background. Do not re-query HealthKit when an alert closes.
  @State private var didEnterBackground = false
  @State private var showHealthIntro = false
  @State private var pendingHealthRequest = false
  private let healthPreferenceStore:UserDefaults
  @State private var showSystemHealth:Bool
  @State private var systemHealthModeAsked:Bool
  init(healthPreferenceStore:UserDefaults) {
    self.healthPreferenceStore=healthPreferenceStore
    _showSystemHealth=State(initialValue:healthPreferenceStore.bool(forKey:"showSystemHealth"))
    _systemHealthModeAsked=State(initialValue:healthPreferenceStore.bool(forKey:"systemHealthModeAsked"))
  }
  /// Only the user's initial choice or the Settings switch can write this preference.
  /// Health refresh, permission prompts, detail views and scene changes never write it.
  private func chooseSystemHealth(_ enabled:Bool) {
    healthPreferenceStore.set(enabled,forKey:"showSystemHealth")
    healthPreferenceStore.set(true,forKey:"systemHealthModeAsked")
    systemHealthModeAsked=true
    showSystemHealth=enabled
  }
  private var systemHealthBinding:Binding<Bool> {Binding(get:{showSystemHealth},set:chooseSystemHealth)}
  @State private var showSystemHealthQuestion = false
  @State var query = ""
  @State private var searchDetailMetric: Metric?
  @State private var summaryDetailMetric: Metric?
  @State private var browseRevision = UUID()
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  // Use the actual content container, not device names or a fixed screen size.
  // Duo's system navigation rail consumes space and folding can resize the scene.
  @State private var summaryColumns = 2
  @State private var browseColumns = 2
  @State private var pinnedColumns = 1
  private func compactGridColumns(_ width: CGFloat) -> Int {
    width >= 760 ? 4 : width >= 530 ? 3 : 2
  }
  private func grid(_ count: Int) -> [GridItem] {
    Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top),
          count: dynamicTypeSize.isAccessibilitySize ? 1 : count)
  }
  private var widePins: Bool { !dynamicTypeSize.isAccessibilitySize && pinnedColumns > 1 }
  private enum MetricScope: String { case all, system, supplement, custom }
  @State private var metricScope = MetricScope.all
  @State var add: Metric?
  @State var create = false
  @State var settings = false
  var metrics: [Metric] { custom.map(\.metric) + Metric.all.filter { canonicalMetricID($0.id) == $0.id } }
  var displayRows: [DisplayReading] {
    let keys = Set(visibleMetrics.map(\.id))
    let visibleManual = rows.filter { keys.contains(canonicalMetricID($0.key)) }
    return DisplayReading.merged(visibleManual, showSystemHealth ? health.values.filter { keys.contains($0.key) } : [])
  }
  var explicitPins: [String] {
    // Older builds had three implicit defaults. Preserve actual customized pin lists.
    if !pinsCustomized && pins == "weight,HR,FPG" { return [] }
    var seen = Set<String>()
    return pins.split(separator: ",").map { canonicalMetricID(String($0)) }.filter { seen.insert($0).inserted }
  }
  var pinned: [Metric] {
    explicitPins.compactMap { k in
      visibleMetrics.first { $0.id == k }
    }
  }
  private var quickRecord: [Metric] {
    var seen = Set<String>()
    return quickRecordIDs.split(separator: ",").map { canonicalMetricID(String($0)) }
      .filter { seen.insert($0).inserted }.compactMap { id in visibleMetrics.first { $0.id == id } }
  }
  private var visibleMetrics: [Metric] {
    let historicalFields = Set(Metric.all.flatMap { $0.fields ?? [] }).intersection(rows.map(\.key))
    guard showSystemHealth else { return metrics.filter { $0.availableLocally || historicalFields.contains($0.id) } }
    let system = health.supportedMetricIDs
    let manual = Set(rows.map { canonicalMetricID($0.key) })
    return metrics.filter { m in
      if m.availableLocally || historicalFields.contains(m.id) { return true }
      if Metric.componentIDs.contains(m.id) { return false }
      return showSystemHealth && system.contains(m.id) && (systemConnected || manual.contains(m.id))
    }
  }
  private func valueAndUnit(_ reading: DisplayReading, metric: Metric) -> (Double, String) {
    _ = preferenceRevision
    if let unit = preferences.string(forKey: "unit." + metric.id), let factor = metric.factors[unit], factor > 0 {
      return (reading.value / factor, unit)
    }
    return (reading.raw, reading.unit)
  }
  private func sourceLabelText(_ reading: DisplayReading, metric: Metric) -> String {
    let display = valueAndUnit(reading, metric: metric)
    return metric.readingText(display.0,reading.secondary,unit:display.1) + " " + metricDisplayUnit(display.1, metric: metric)
  }
  private var sourceLabel: String { tr("Apple 健康", "Apple 健康", "Apple Health") }
  private func decodeTypeIDs(_ stored: String) -> Set<String> {
    Set(stored.split(separator: "|").map(String.init))
  }
  private func encodeTypeIDs(_ set: Set<String>) -> String { set.sorted().joined(separator: "|") }
  private var requestedTypeIDs: Set<String> {
    // Previous connected builds had exactly 22 underlying readable types (21 topics).
    if healthConnectionChoice == "requested" && healthRequestedTypeIDs.isEmpty {
      return HealthBridge.priorTypeIDs
    }
    return decodeTypeIDs(healthRequestedTypeIDs)
  }
  private var newTypeIDs: Set<String> {
    health.supportedTypeIDs.subtracting(requestedTypeIDs).subtracting(decodeTypeIDs(healthPresentedTypeIDs))
  }
  private func presentConnection(upgrade: Bool = false) {
    guard showSystemHealth else { return }
    isScopeUpgrade = upgrade
    offeredHealthTypeIDs = upgrade ? newTypeIDs : health.supportedTypeIDs
    if !offeredHealthTypeIDs.isEmpty { showHealthIntro = true }
  }
  private func connectHealth(_ selection: Set<String>? = nil) async {
    guard showSystemHealth else { return }
    let offered = selection ?? health.supportedTypeIDs
    let prior = requestedTypeIDs
    healthPresentedTypeIDs = encodeTypeIDs(decodeTypeIDs(healthPresentedTypeIDs).union(offered))
    if await health.request(identifiers: selection) {
      guard showSystemHealth else { return }
      healthRequestedTypeIDs = encodeTypeIDs(prior.union(offered))
      healthConnectionChoice = "requested"
      await health.refresh()
    } else if healthConnectionChoice.isEmpty {
      healthConnectionChoice = "skipped"
    }
  }
  private var connectionTitle: String { tr("连接 Apple 健康", "連接 Apple 健康", "Connect Apple Health") }
  private var connectionDescription: String {
    tr("在健康+中查看健康应用已有的身体测量、生命体征、运动和睡眠等数据。只读取你允许的项目，不会修改健康数据。",
       "在健康+中查看健康 App 已有的身體測量、生命徵象、運動和睡眠等資料。只讀取你允許的項目，不會修改健康資料。",
       "See existing body measurements, vitals, activity, and sleep from Apple Health. Only data you allow is read; your Health data is not changed.")
  }
  private var healthIntro: some View {
    VStack(spacing: 16) {
      Image(systemName: "heart.text.square.fill").font(.system(size: 46))
        .foregroundStyle(.tint).accessibilityHidden(true)
      Text(isScopeUpgrade ? tr("连接新的健康指标", "連接新的健康指標", "Connect new health metrics") : connectionTitle)
        .font(.title2.bold()).multilineTextAlignment(.center)
      Text(isScopeUpgrade
           ? tr("健康+现在支持更多健康指标。选择要连接的新项目，之前的权限不受影响。",
                "健康+現在支援更多健康指標。選擇要連接的新項目，先前的權限不受影響。",
                "HealthMore now supports more health metrics. Choose which new types to connect; existing access is unchanged.")
           : connectionDescription).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
      Button {
        pendingHealthRequest = true
        showHealthIntro = false
      } label: {
        Text(isScopeUpgrade ? tr("连接新指标", "連接新指標", "Connect new metrics") : connectionTitle)
          .font(.headline).frame(maxWidth: .infinity)
      }.buttonStyle(.borderedProminent).controlSize(.large).accessibilityIdentifier("connect-health")
      Button(tr("以后再说", "稍後再說", "Later")) {
        if healthConnectionChoice.isEmpty { healthConnectionChoice = "skipped" }
        showHealthIntro = false
      }.accessibilityIdentifier("skip-health")
    }.padding(24).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
  }
  private var systemConnected: Bool {
    // Read authorization cannot be inspected on iOS. Only show system definitions after
    // the user requested a connection and HealthKit actually returned readable data.
    showSystemHealth && healthConnectionChoice == "requested" && health.hasReadableHistory
  }
  private func browseCategory(_ metric: Metric) -> BrowseCategory {
    showSystemHealth && health.supportedMetricIDs.contains(metric.id)
      ? BrowseCategory.system(metric) : BrowseCategory.manual(metric)
  }
  var results: [Metric] {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    let systemIDs = showSystemHealth ? health.supportedMetricIDs : []
    let scope = !systemConnected && metricScope == .system ? MetricScope.all : metricScope
    return visibleMetrics.filter { m in
      let included = scope == .all
        || (scope == .system && systemIDs.contains(m.id))
        || (scope == .supplement && m.isSupplemental)
        || (scope == .custom && m.isCustom)
      return included && (term.isEmpty
        || (m.name + m.group + [m.id, m.title, m.groupTitle, browseCategory(m).title] + metricSearchAliases(m)).contains { $0.localizedCaseInsensitiveContains(term) })
    }
  }
  func destination(_ m: Metric) -> some View {
    Detail(metric: m, pins: $pins, add: $add, pinsCustomized: $pinsCustomized, quickRecordIDs: $quickRecordIDs, showSystemHealth: $showSystemHealth, onReviewHealth: { Task { await connectHealth() } }, onUnitChanged: { preferenceRevision += 1 }).environmentObject(health)
  }
  func card(_ m: Metric, records: [DisplayReading]) -> some View {
    metricCard(m, records: records, identifier: "open-" + m.id) { summaryDetailMetric = m }
  }
  private func listTitle(_ kind: SummaryList) -> String {
    kind == .quick ? tr("快速记录", "快速記錄", "Quick Record") : tr("置顶", "置頂", "Pinned")
  }
  private func listIDs(_ kind: SummaryList) -> [String] {
    var seen = Set<String>()
    return kind == .quick
      ? quickRecordIDs.split(separator: ",").map { canonicalMetricID(String($0)) }.filter { seen.insert($0).inserted }
      : explicitPins
  }
  private func editHeader(_ kind: SummaryList) -> some View {
    HStack {
      Text(listTitle(kind)).font(.title2.bold()).foregroundStyle(Color(uiColor: .label))
      Spacer()
      Button(tr("编辑", "編輯", "Edit")) { editQuery = ""; editingList = kind }
        .font(.subheadline).textCase(nil).accessibilityIdentifier("edit-" + kind.rawValue)
    }.textCase(nil)
  }
  private func quickTile(_ m: Metric, latest: DisplayReading?) -> some View {
    Button { add = m } label: {
      HStack(alignment: .center, spacing: 10) {
        Image(systemName: m.symbol)
          .font(.system(size: 26, weight: .semibold))
          .foregroundStyle(m.color)
          .frame(width: 34)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 4) {
          Text(m.title).font(.headline).foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
          if let latest {
            Text(compactMetricDate(latest.date))
              .font(.caption).foregroundStyle(.secondary)
              .lineLimit(1).allowsTightening(true).minimumScaleFactor(0.8).layoutPriority(1)
          } else {
            Text(tr("暂无记录", "暫無記錄", "No records")).font(.caption).foregroundStyle(.secondary)
          }
        }
        Spacer(minLength: 0)
      }.frame(maxWidth: .infinity, minHeight: 60, maxHeight: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityIdentifier("quick-" + m.id)
  }
  private func setVisibleList(_ kind: SummaryList, _ ordered: [String]) {
    // Preserve hidden system choices in their stored positions while editing only visible rows.
    let visible = Set(visibleMetrics.map(\.id))
    var iterator = ordered.makeIterator()
    var output: [String] = []
    for id in listIDs(kind) {
      if visible.contains(id) {
        if let next = iterator.next() { output.append(next) }
      } else { output.append(id) }
    }
    while let next = iterator.next() { output.append(next) }
    var seen = Set<String>()
    let stored = output.filter { seen.insert($0).inserted }.joined(separator: ",")
    if kind == .quick { quickRecordIDs = stored }
    else { pinsCustomized = true; pins = stored }
  }
  private func editSummaryList(_ kind: SummaryList) -> some View {
    let visible = visibleMetrics
    let ids = listIDs(kind)
    let selected = ids.compactMap { key in visible.first { $0.id == key } }
    let term = editQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    let available = visible.filter { m in !ids.contains(m.id) &&
      (term.isEmpty || (m.name + m.group + [m.id, m.title, browseCategory(m).title] + metricSearchAliases(m)).contains { $0.localizedCaseInsensitiveContains(term) })
    }
    let groups = Dictionary(grouping: available, by: { browseCategory($0).title })
    return NavigationStack {
      List {
        Section {
          HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(tr("搜索", "搜尋", "Search"), text: $editQuery)
              .focused($editSearchFocused).submitLabel(.search)
              .accessibilityIdentifier("edit-list-search")
            if !editQuery.isEmpty {
              Button { editQuery = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                .buttonStyle(.borderless).accessibilityLabel(tr("清除", "清除", "Clear"))
            }
          }
        }
        Section {
          if selected.isEmpty { Text(tr("尚未选择指标", "尚未選取指標", "No metrics selected")).foregroundStyle(.secondary) }
          ForEach(selected) { m in
            HStack {
              Button {
                setVisibleList(kind, selected.filter { $0.id != m.id }.map(\.id))
              } label: {
                Image(systemName: "minus.circle.fill").foregroundStyle(.red)
              }.buttonStyle(.borderless).accessibilityLabel(tr("移除", "移除", "Remove") + " " + m.title)
                .accessibilityIdentifier("remove-list-" + m.id)
              Image(systemName: m.symbol).foregroundStyle(m.color).frame(width: 25)
              Text(m.title).foregroundStyle(.primary)
            }
          }.onMove { from, to in
            var order = selected.map(\.id)
            order.move(fromOffsets: from, toOffset: to)
            setVisibleList(kind, order)
          }
        } header: { primarySectionTitle(tr("已选择", "已選取", "Selected")) }
        ForEach(groups.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }, id: \.self) { name in
          Section {
            ForEach(groups[name] ?? []) { m in
              Button {
                setVisibleList(kind, selected.map(\.id) + [m.id])
              } label: {
                HStack(spacing: 12) {
                  Image(systemName: m.symbol).foregroundStyle(m.color).frame(width: 25)
                  Text(m.title).foregroundStyle(.primary)
                  Spacer()
                  Image(systemName: "plus.circle.fill").foregroundStyle(.green)
                }.contentShape(Rectangle())
              }.buttonStyle(.plain)
                .accessibilityIdentifier("add-list-" + m.id)
            }
          } header: {
            primarySectionTitle(name)
          }
        }
      }
      .scrollDismissesKeyboard(.interactively)
      .navigationTitle(kind == .quick ? tr("编辑快速记录", "編輯快速記錄", "Edit Quick Record") : tr("编辑置顶", "編輯置頂", "Edit Pinned"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarLeading) { EditButton() }
        ToolbarItem(placement: .topBarTrailing) {
          Button(tr("完成", "完成", "Done")) { editSearchFocused = false; editingList = nil }.accessibilityIdentifier("done-edit-list")
        }
      }
    }
  }
  var summary: some View {
    let merged = displayRows
    let groups = Dictionary(grouping: merged, by: \.key)
    return NavigationStack {
      List {
        Section {
          if quickRecord.isEmpty {
            Button(tr("选择快速记录指标", "選擇快速記錄指標", "Choose quick record metrics")) {
              editQuery = ""; editingList = .quick
            }.accessibilityIdentifier("choose-quick")
          } else {
            EqualHeightCardGrid(columns:dynamicTypeSize.isAccessibilitySize ? 1:summaryColumns,horizontalSpacing:10,verticalSpacing:10) {
              ForEach(quickRecord) { m in quickTile(m, latest: groups[m.id]?.first) }
            }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
          }
        } header: { editHeader(.quick) }
        if pinned.isEmpty {
          Section {
            ContentUnavailableView {
              Label(tr("还没有置顶指标", "尚無置頂指標", "No pinned metrics"), systemImage: "pin")
            } description: {
              Text(tr("前往浏览，选择指标并置顶。", "前往瀏覽，選擇指標並置頂。", "Choose metrics in Browse and pin them here."))
            } actions: {
              Button(tr("浏览指标", "瀏覽指標", "Browse metrics")) { selectedTab = 1 }
                .buttonStyle(.bordered).accessibilityIdentifier("browse-metrics")
            }
          } header: { editHeader(.pinned) }
        } else if widePins {
          Section {
            EqualHeightCardGrid(columns:pinnedColumns,horizontalSpacing:10,verticalSpacing:12) {
              ForEach(pinned) { m in
                Button { summaryDetailMetric = m } label: {
                  metricCardContent(m, records: groups[m.id] ?? [], compactLayout: true)
                    .frame(maxWidth: .infinity, minHeight: 96, maxHeight: .infinity, alignment: .topLeading)
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 24))
                }.buttonStyle(.plain).accessibilityIdentifier("open-" + m.id)
              }
            }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
          } header: { editHeader(.pinned) }
        } else {
          ForEach(Array(pinned.enumerated()), id: \.element.id) { index, m in
            Section { card(m, records: groups[m.id] ?? []) } header: {
              if index == 0 { editHeader(.pinned) }
            }
          }
        }
        if showSystemHealth && health.available {
          if health.loading {
            HStack { ProgressView(); Text(tr("正在读取健康数据", "正在讀取健康資料", "Reading health data")) }.font(.subheadline)
          } else if health.failed && !health.staleMetricIDs.isEmpty {
            Section { Text(tr("部分健康数据暂时无法读取，显示上次读取的数据。", "部分健康資料暫時無法讀取，顯示上次讀取的資料。", "Some health data is temporarily unavailable. Showing the last retrieved data.")).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("health-stale-notice") }
          } else if !systemConnected {
            Section {
              Button { presentConnection() } label: {
                Label(connectionTitle, systemImage: "heart.text.square")
              }.accessibilityIdentifier("connect-health-empty")
              Text(tr("选择你想在健康+中查看的健康数据。", "選擇你想在健康+中查看的健康資料。", "Choose the health data you want to view in HealthMore."))
                .font(.footnote).foregroundStyle(.secondary)
            }
          }
        }
        if !merged.isEmpty {
          Section {
            ForEach(merged.prefix(10)) { r in
              if let m = metrics.first(where: { $0.id == r.key }) {
                NavigationLink {
                  destination(m)
                } label: {
                  HStack {
                    VStack(alignment: .leading) {
                      Text(m.title)
                      Text(r.daily ? r.date.formatted(date: .abbreviated, time: .omitted) : r.date.formatted()).font(.caption).foregroundStyle(.secondary)
                      if r.manual == nil { Text(sourceLabel).font(.caption2).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    Text(sourceLabelText(r, metric: m)).font(.subheadline.bold())
                  }
                }
              }
            }
          } header: { primarySectionTitle(tr("最近记录", "最近記錄", "Recent")) }
        }
      }
        .onGeometryChange(for: Int.self) { proxy in
          Int(proxy.size.width)
        } action: { width in
          let count = compactGridColumns(CGFloat(width))
          if summaryColumns != count { summaryColumns = count }
          let pins = width >= 825 ? 3 : width >= 535 ? 2 : 1
          if pinnedColumns != pins { pinnedColumns = pins }
        }
        .listSectionSpacing(14).navigationTitle(tr("摘要", "摘要", "Summary"))
        .navigationDestination(isPresented: Binding(get: { summaryDetailMetric != nil }, set: { if !$0 { summaryDetailMetric = nil } })) {
          if let summaryDetailMetric { destination(summaryDetailMetric) }
        }
        .refreshable {
          if showSystemHealth && healthConnectionChoice == "requested" { await health.refresh() }
        }
        .toolbar {
          Button {
            settings = true
          } label: {
            Image(systemName: "gearshape.fill")
          }.accessibilityLabel(tr("设置", "設定", "Settings")).accessibilityIdentifier("settings")
        }
    }
  }
  private func plainMetricRow(_ m: Metric, recent: DisplayReading?) -> some View {
    NavigationLink {
      destination(m)
    } label: {
      HStack {
        Image(systemName: m.symbol).foregroundStyle(m.color).frame(width: 24)
        Text(m.title)
        Spacer()
        if let recent {
          VStack(alignment: .trailing, spacing: 2) {
            Text(sourceLabelText(recent, metric: m))
              .font(.subheadline.weight(.medium))
            if recent.manual == nil { Text(sourceLabel).font(.caption2).foregroundStyle(.secondary) }
          }
        } else {
          Text(metricDisplayUnit(m.unit, metric: m)).foregroundStyle(.secondary).font(.subheadline)
        }
      }
    }.accessibilityIdentifier("metric-" + m.id)
  }
  private func metricCardContent(_ m: Metric, records: [DisplayReading], showsChevron: Bool = true, compactLayout: Bool = false) -> some View {
      VStack(alignment: .leading, spacing: compactLayout ? 7 : (m.fields == nil ? 9 : 30)) {
        HStack(spacing: 4) {
          if compactLayout {
            Label(m.title, systemImage:m.symbol).foregroundStyle(m.color).font(.headline)
              .lineLimit(2,reservesSpace:true)
              .frame(maxWidth:.infinity,alignment:.topLeading)
          } else {
            Label(m.title, systemImage:m.symbol).foregroundStyle(m.color).font(.headline)
            Spacer()
          }
          if !compactLayout, let latest = records.first {
            Text(compactMetricDate(latest.date))
              .font(.caption).foregroundStyle(.secondary)
              .lineLimit(1).allowsTightening(true).minimumScaleFactor(0.8).layoutPriority(1)
          }
          if showsChevron { Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary) }
        }
        if compactLayout {
          Text(records.first.map{compactMetricDate($0.date)} ?? " ")
            .font(.caption).foregroundStyle(.secondary)
            .lineLimit(1).minimumScaleFactor(0.8).accessibilityHidden(records.isEmpty)
        }
        if let latest = records.first {
          HStack(alignment: .bottom, spacing: 8) {
            let display = valueAndUnit(latest, metric: m)
            Text(m.readingText(display.0,latest.secondary,unit:display.1))
              .font(.system(.title, design: .rounded).bold()).foregroundStyle(.primary)
              + Text(" " + metricDisplayUnit(display.1, metric: m)).font(.subheadline).foregroundColor(.secondary)
            Spacer(minLength: 2)
            let recent = Array(records.prefix(14).reversed())
            if m.fields != nil { EmptyView() } else if Set(recent.map(\.date)).count > 1 {
              Chart(recent) { item in
                LineMark(x: .value("Date", item.date), y: .value(m.unit, item.value))
                  .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
              }.chartXAxis(.hidden).chartYAxis(.hidden).chartYScale(domain: .automatic(includesZero: false))
                .foregroundStyle(m.color).frame(width: 76, height: 30).accessibilityHidden(true)
            } else {
              Circle().fill(m.color).frame(width: 7, height: 7).frame(width: 76, height: 30).accessibilityHidden(true)
            }
          }
        } else {
          Text(tr("暂无记录", "暫無記錄", "No records")).font(.subheadline).foregroundStyle(.secondary)
        }
      }.padding(.vertical, 5).contentShape(Rectangle())
  }
  private func metricCard(_ m: Metric, records: [DisplayReading], identifier: String, action: @escaping () -> Void) -> some View {
    Button(action: action) { metricCardContent(m, records: records) }
      .buttonStyle(.plain).accessibilityIdentifier(identifier)
  }
  private func searchMetricCard(_ m: Metric, records: [DisplayReading]) -> some View {
    metricCard(m, records: records, identifier: "metric-" + m.id) { searchDetailMetric = m }
  }
  private var createMetricLink: some View {
    Button(tr("创建指标", "建立指標", "New metric")) { create = true }
      .font(.subheadline).frame(maxWidth: .infinity).padding(.vertical, 12)
      .buttonStyle(.plain).foregroundStyle(.tint).accessibilityIdentifier("create")
  }
  private func categoryPage(_ category: BrowseCategory) -> some View {
    let byKey = Dictionary(grouping: displayRows, by: \.key)
    let entries = results.filter { browseCategory($0).id == category.id }
    return List {
      let populated = entries.filter { !(byKey[$0.id] ?? []).isEmpty }
      let empty = entries.filter { (byKey[$0.id] ?? []).isEmpty }
      if !populated.isEmpty {
        Section {
          ForEach(populated) { m in
            NavigationLink { destination(m) } label: {
              metricCardContent(m, records: byKey[m.id] ?? [], showsChevron: false)
            }.accessibilityIdentifier("metric-" + m.id)
          }
        } header: { primarySectionTitle(tr("数据", "資料", "Data")) }
      }
      if !empty.isEmpty {
        Section {
          ForEach(empty) { m in plainMetricRow(m, recent: nil) }
        } header: { primarySectionTitle(tr("无数据", "無資料", "No data")) }
      }
      if category.id == "manual-Custom" { createMetricLink }
    }
    .navigationTitle(category.title).navigationBarTitleDisplayMode(.large)
  }
  private func categoryTile(_ category: BrowseCategory) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      Image(systemName: category.symbol)
        .symbolRenderingMode(.hierarchical)
        .font(.system(size: 34, weight: .medium)).foregroundStyle(category.color)
        .accessibilityHidden(true)
      Text(category.title).font(.headline).foregroundStyle(.primary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, minHeight: dynamicTypeSize.isAccessibilitySize ? 74 : 94, alignment: .leading)
    .padding(18)
    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
  }
  var browse: some View {
    let byKey = Dictionary(grouping: displayRows, by: \.key)
    let filtered = results
    let searching = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let withData = filtered.filter { !(byKey[$0.id] ?? []).isEmpty }
    let withoutData = filtered.filter { (byKey[$0.id] ?? []).isEmpty }
    return NavigationStack {
      Group {
        if searching {
          List {
            if filtered.isEmpty {
              ContentUnavailableView(
                tr("没有匹配的指标", "沒有符合的指標", "No matching metrics"), systemImage: "magnifyingglass",
                description: Text(tr("试试其他名称或缩写。", "試試其他名稱或縮寫。", "Try a different name or abbreviation.")))
            }
            if !withData.isEmpty {
              Section {
                ForEach(withData) { m in searchMetricCard(m, records: byKey[m.id] ?? []) }
              } header: { primarySectionTitle(tr("数据", "資料", "Data")) }
            }
            if !withoutData.isEmpty {
              Section {
                ForEach(withoutData) { m in plainMetricRow(m, recent: nil) }
              } header: { primarySectionTitle(tr("无数据", "無資料", "No data")) }
            }
          }
        } else {
          ScrollView {
            VStack(alignment: .leading, spacing: 16) {
              if showSystemHealth && !systemConnected && health.available {
                Button { presentConnection() } label: {
                  Label(connectionTitle, systemImage: "heart.text.square")
                    .frame(maxWidth: .infinity, alignment: .leading).padding(16)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
                }.buttonStyle(.plain).foregroundStyle(.tint).accessibilityIdentifier("browse-connect-health")
              }
              if filtered.isEmpty {
                ContentUnavailableView(
                  tr("还没有自定义指标", "尚無自訂指標", "No custom metrics"), systemImage: "star",
                  description: Text(tr("创建自己需要的健康指标。", "建立自己需要的健康指標。", "Create a metric you need.")))
              } else {
                Text(tr("健康类别", "健康類別", "Health categories"))
                  .font(.title2.bold()).foregroundStyle(Color(uiColor: .label)).padding(.horizontal, 4)
                let unique = filtered.reduce(into: [BrowseCategory]()) { values, metric in
                  let category = browseCategory(metric)
                  if !values.contains(where: { $0.id == category.id }) { values.append(category) }
                }
                let ordered = unique.sorted { a, b in
                  a.rank == b.rank ? a.title.localizedStandardCompare(b.title) == .orderedAscending : a.rank < b.rank
                }
                LazyVGrid(columns: grid(browseColumns), spacing: 10) {
                  ForEach(ordered) { category in
                    NavigationLink {
                      categoryPage(category)
                    } label: { categoryTile(category) }
                    .buttonStyle(.plain).accessibilityIdentifier("category-" + category.id)
                  }
                }
              }
              if metricScope == .all || metricScope == .custom { createMetricLink }
            }.padding(.horizontal, 16).padding(.bottom, 12)
          }
          .onGeometryChange(for: Int.self) { proxy in
            Int(proxy.size.width)
          } action: { width in
            let count = compactGridColumns(CGFloat(width))
            if browseColumns != count { browseColumns = count }
          }
          .background(Color(uiColor: .systemGroupedBackground))
        }
      }.searchable(
        text: $query, placement: .navigationBarDrawer(displayMode: .always),
        prompt: tr("搜索", "搜尋", "Search")
      )
      .navigationTitle(tr("浏览", "瀏覽", "Browse"))
      .navigationBarTitleDisplayMode(.large)
      .navigationDestination(isPresented: Binding(get: { searchDetailMetric != nil }, set: { if !$0 { searchDetailMetric = nil } })) {
        if let searchDetailMetric { destination(searchDetailMetric) }
      }
      .onChange(of: systemConnected) { _, connected in
        if !connected && metricScope == .system { metricScope = .all }
      }
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Menu {
            Picker(tr("指标来源", "指標來源", "Metric source"), selection: $metricScope) {
              Text(tr("全部", "全部", "All")).tag(MetricScope.all)
              if systemConnected { Text(tr("系统健康", "系統健康", "System health")).tag(MetricScope.system) }
              Text(tr("补充指标", "補充指標", "Additional")).tag(MetricScope.supplement)
              Text(tr("自定义指标", "自訂指標", "Custom metrics")).tag(MetricScope.custom)
            }
          } label: {
            Image(systemName: "line.3.horizontal.decrease")
          }.accessibilityLabel(tr("筛选指标", "篩選指標", "Filter metrics")).accessibilityIdentifier("browse-filter")
        }
      }
    }
  }
  private var desktopItems:[DesktopItem] {
    _ = preferenceRevision
    guard desktopEnabled && !desktopLocked else { return [] }
    return DesktopStore.items(visibleMetrics,rows:rows,prefs:preferences)
  }
  private func routeFromDesktop() {
    guard let request=desktopRouter.request else {return}
    desktopRouter.request=nil
    selectedTab=0
    guard let metric=visibleMetrics.first(where:{$0.id==request.metric}) else {return}
    if request.add {add=metric} else {summaryDetailMetric=metric}
  }
  var body: some View {
    TabView(selection: $selectedTab) {
      summary.tabItem {
        Label(tr("摘要", "摘要", "Summary"), systemImage: "heart.fill").accessibilityIdentifier("tab-summary")
      }.tag(0)
      browse.id(browseRevision).tabItem {
        Label(tr("浏览", "瀏覽", "Browse"), systemImage: "square.grid.2x2.fill").accessibilityIdentifier("tab-browse")
      }.tag(1)
      ReportView(health:health,systemConnected:systemConnected,pins:explicitPins,
        hiddenSystemMetricIDs:Set(Metric.all.map(\.id)).subtracting(visibleMetrics.map(\.id)))
        .tabItem {Label(languageTag == "ja" ? "書き出す" : languageTag == "ko" ? "내보내기" : languageTag == "de" ? "Exportieren" : tr("导出","匯出","Export"),
          systemImage:"square.and.arrow.up").accessibilityIdentifier("tab-export")}.tag(2)
    }
    #if DEBUG && targetEnvironment(simulator)
    .task {
      // Native store-art screenshots render the same real views. An explicit
      // isolated in-memory fixture is mandatory; never compiled on real devices.
      let args=ProcessInfo.processInfo.arguments
      guard args.contains("-uiTest"),args.contains("-labFixtures"),args.contains("-storeScreenshotFixtures"),
            let flag=args.firstIndex(of:"-storeScreenshotRoute"),args.indices.contains(flag+1) else{return}
      try? await Task.sleep(for:.milliseconds(450))
      guard !Task.isCancelled else{return}
      switch args[flag+1] {
      case "summary":selectedTab=0
      case "supplemental":selectedTab=1
      case "trend":selectedTab=0;summaryDetailMetric=Metric.all.first{$0.id=="UA"}
      case "quick-record":selectedTab=0;add=Metric.all.first{$0.id=="UA"}
      case "search":selectedTab=1;query=Metric.all.first{$0.id=="UA"}?.groupTitle ?? "Kidney"
      case "export":selectedTab=2
      case "privacy":selectedTab=0;settings=true
      default:break
      }
    }
    #endif
    .onChange(of:desktopRouter.request?.id,initial:true) {routeFromDesktop()}
    .onChange(of:desktopItems,initial:true) { _,items in
      if preferences === UserDefaults.standard {DesktopStore.publish(items)}
    }
    .task {
      health.setEnabled(showSystemHealth)
      guard showSystemHealth || !systemHealthModeAsked else { return }
      guard health.available else { return }
      try? await Task.sleep(for: .milliseconds(600))
      guard !Task.isCancelled else { return }
      if !systemHealthModeAsked {
        showSystemHealthQuestion = true
        return
      }
      guard showSystemHealth else { return }
      if healthConnectionChoice.isEmpty { presentConnection() }
      else if healthConnectionChoice == "requested" && !newTypeIDs.isEmpty { presentConnection(upgrade: true) }
      if healthConnectionChoice == "requested" { await health.refresh() }
    }
    .alert(tr("显示系统健康数据？", "顯示系統健康資料？", "Show system health data?"), isPresented: $showSystemHealthQuestion) {
      Button(tr("开启", "開啟", "Enable")) {
        chooseSystemHealth(true)
      }
      Button(tr("以后再说", "稍後再說", "Later"), role: .cancel) {
        chooseSystemHealth(false)
      }
    } message: {
      Text(tr("可选择连接 Apple 健康，在健康+中查看系统指标。不启用时，只显示补充和自定义指标。以后可在设置更改。", "可選擇連接 Apple 健康，在健康+中查看系統指標。未啟用時，只顯示補充和自訂指標。之後可在設定更改。", "Optionally connect to Apple Health to see system metrics. Otherwise, only additional and custom metrics are shown. You can change this later in Settings."))
    }
    .onChange(of: scenePhase) { _, state in
      if state == .background {
        didEnterBackground = true
      } else if state == .active && didEnterBackground {
        didEnterBackground = false
        guard showSystemHealth && healthConnectionChoice == "requested" else { return }
        Task {
          if !showHealthIntro && !newTypeIDs.isEmpty { presentConnection(upgrade: true) }
          await health.refresh()
        }
      }
    }
    .onChange(of: showSystemHealth) { _, enabled in
      health.setEnabled(enabled)
      if !enabled {
        pendingHealthRequest = false
        showHealthIntro = false
        if metricScope == .system { metricScope = .all }
        // A previous system category/detail must not remain on the hidden tab's stack.
        query = ""
        searchDetailMetric = nil
        browseRevision = UUID()
        if let current = summaryDetailMetric, health.supportedMetricIDs.contains(canonicalMetricID(current.id)) { summaryDetailMetric = nil }
      } else {
        Task {
          if healthConnectionChoice == "requested" { await health.refresh() }
          try? await Task.sleep(for: .milliseconds(400))
          guard !Task.isCancelled, showSystemHealth, !settings, !showHealthIntro else { return }
          if healthConnectionChoice.isEmpty { presentConnection() }
          else if healthConnectionChoice == "requested" && !newTypeIDs.isEmpty { presentConnection(upgrade: true) }
        }
      }
    }
    .sheet(isPresented: $showHealthIntro, onDismiss: {
      guard showSystemHealth else { return }
      let offered = offeredHealthTypeIDs
      healthPresentedTypeIDs = encodeTypeIDs(decodeTypeIDs(healthPresentedTypeIDs).union(offered))
      if pendingHealthRequest {
        pendingHealthRequest = false
        Task { await connectHealth(offered) }
      } else if healthConnectionChoice.isEmpty { healthConnectionChoice = "skipped" }
    }) { healthIntro }
    .sheet(item: $editingList) { editSummaryList($0) }
    .sheet(item: $add, onDismiss: { preferenceRevision += 1 }) { Editor(metric: $0) }.sheet(isPresented: $create) { Editor(metric: nil, reservedNames: reservedMetricNames()) }
      .sheet(isPresented: $settings, onDismiss: {
        guard showSystemHealth, health.available else { return }
        if healthConnectionChoice.isEmpty { presentConnection() }
        else if healthConnectionChoice == "requested" && !newTypeIDs.isEmpty { presentConnection(upgrade: true) }
      }) {
        NavigationStack {
          Form {
            Section {
              Toggle(tr("显示系统健康数据", "顯示系統健康資料", "Show system health data"), isOn: systemHealthBinding)
                .accessibilityIdentifier("show-system-health")
            } header: {
              primarySectionTitle(tr("摘要", "摘要", "Summary"))
            } footer: {
              Text(tr("关闭后只显示补充和自定义指标，不会删除已有记录或撤销健康权限。", "關閉後只顯示補充和自訂指標，不會刪除已有記錄或撤銷健康權限。", "When off, only additional and custom metrics are shown. Existing records and Health permissions are preserved."))
            }
            if showSystemHealth && health.available {
              Section {
                Button(healthConnectionChoice == "requested"
                       ? tr("检查健康访问权限", "檢查健康存取權限", "Review health access")
                       : connectionTitle) { Task { await connectHealth() } }
                  .accessibilityIdentifier("review-health")
                if healthConnectionChoice == "requested" {
                  Button(tr("刷新健康数据", "重新整理健康資料", "Refresh health data")) { Task { await health.refresh() } }
                    .disabled(health.loading).accessibilityIdentifier("refresh-health")
                }
                Text(tr("健康数据只读，保留在此设备上。", "健康資料唯讀，保留在此裝置上。", "Health data is read-only and stays on this device."))
                Text(tr("可在健康 App 的个人头像 → App 与服务中更改权限。", "可在健康 App 的個人頭像 → App 與服務中更改權限。", "Change permissions in the Health app under your profile, Apps and Services."))
                Text(tr("摘要显示近期预览；打开指标查看所选时段的完整测量。每日汇总显示近一年，若更早才有数据也显示最近的汇总。", "摘要顯示近期預覽；開啟指標查看所選時段的完整測量。每日彙總顯示近一年，若更早才有資料亦顯示最近的彙總。", "Summary shows recent previews. Open a metric to view complete measurements for the selected period. Daily totals cover the past year, or the latest older total if available."))
              } header: { primarySectionTitle(sourceLabel) }.font(.subheadline)
            }
            Section {
              Toggle("Show on Home Screen",isOn:$desktopEnabled)
                .disabled(desktopLocked).accessibilityIdentifier("widget-enabled")
            } header:{primarySectionTitle(String(localized: "Widgets and shortcuts"))}
              footer:{Text("Choose one metric per widget. Others may see local readings. App lock hides them.")}
            SecuritySettingsSection()
            Section {
              NavigationLink {TransferView(hiddenSystemMetricIDs:Set(Metric.all.map(\.id)).subtracting(visibleMetrics.map(\.id)))} label:{Label(languageTag=="ja" ? "バックアップと復元":languageTag=="ko" ? "백업 및 복원":languageTag=="de" ? "Sicherung & Wiederherstellung":tr("备份与恢复","備份與還原","Backup & restore"),systemImage:"externaldrive.badge.timemachine")}.accessibilityIdentifier("transfer")
              Label(tr("本地存储", "本機儲存", "Local storage"), systemImage: "lock.shield")
              Text(
                tr(
                  "记录保存在此设备上。删除应用会同时删除本地记录。", "記錄儲存在此裝置上。刪除 App 會一併刪除本機記錄。",
                  "Records are stored on this device. Deleting the app removes local records.")
              ).foregroundStyle(.secondary)
            } header: { primarySectionTitle(tr("数据与隐私", "資料與隱私", "Data and privacy")) }
            LabeledContent(
              "HealthMore",
              value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
          }.navigationTitle(tr("设置", "設定", "Settings")).toolbar {
            Button(tr("完成", "完成", "Done")) { settings = false }.accessibilityIdentifier("done")
          }
        }
      }
  }
}
