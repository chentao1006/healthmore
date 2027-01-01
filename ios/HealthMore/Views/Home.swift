import SwiftData
import SwiftUI

/// Compact cards show month/day for this calendar year, and include the year for older records.
func compactMetricDate(_ date: Date, now: Date = Date(), calendar: Calendar = .autoupdatingCurrent, locale: Locale = .autoupdatingCurrent, daily:Bool=false,showTodayTime:Bool=false) -> String {
  if showTodayTime && daily && calendar.isDate(date,inSameDayAs:now) {
    return ["ja":"今日","ko":"오늘","de":"Heute"][languageTag] ?? tr("今天","今天","Today")
  }
  if showTodayTime && calendar.isDate(date,inSameDayAs:calendar.date(byAdding:.day,value:-1,to:now) ?? now) {
    return ["ja":"昨日","ko":"어제","de":"Gestern"][languageTag] ?? tr("昨天","昨天","Yesterday")
  }
  if showTodayTime && !daily && calendar.isDate(date,inSameDayAs:now) {
    var time=Date.FormatStyle(date:.omitted,time:.shortened).locale(locale)
    time.calendar=calendar;time.timeZone=calendar.timeZone
    return date.formatted(time)
  }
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
    if sourceKind == .system {
      return DesktopMetricIcon.systemSymbol(id: id, categoryKey: categoryKey)
    }
    // Supplemental and user-defined metrics retain their existing visual identity.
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
    case "Coagulation": return "drop.circle.fill"
    case "Pancreas": return "cross.vial.fill"
    case "Lipids": return "circle.hexagongrid.fill"
    case "Liver": return "cross.vial.fill"
    case "Kidney": return "cross.case.fill"
    case "Urinalysis": return "drop.halffull"
    case "Electrolytes": return "atom"
    case "Thyroid": return "waveform.path"
    case "Hormones": return "circle.grid.cross.fill"
    case "Inflammation": return "flame.fill"
    case "Custom": return CustomMetricIcon.symbol(icon)
    default: return "testtube.2"
    }
  }
  var color: Color { DesktopMetricPalette.color(categoryKey:categoryKey,isSupplemental:isSupplemental) }
}
/// Apple Health's public identifiers have no category-title metadata. Keep this
/// presentation-only taxonomy separate from stable persisted metric IDs and manual lab groups.
struct BrowseCategory: Identifiable {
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
    .init(id: "manual-" + metric.categoryKey, title: metric.groupTitle, symbol: metric.isCustom ? "star.fill":metric.symbol,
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
  @ObservedObject private var reminderRouter = ReminderRouter.shared
  @EnvironmentObject private var reminders: ReminderStore
  @State private var unavailableReminder = false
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
    #if targetEnvironment(macCatalyst)
    _showSystemHealth=State(initialValue:false)
    #else
    _showSystemHealth=State(initialValue:!ProcessInfo.processInfo.isiOSAppOnMac && healthPreferenceStore.bool(forKey:"showSystemHealth"))
    #endif
    _systemHealthModeAsked=State(initialValue:healthPreferenceStore.bool(forKey:"systemHealthModeAsked"))
  }
  /// Only the user's initial choice or the Settings switch can write this preference.
  /// Health refresh, permission prompts, detail views and scene changes never write it.
  private func chooseSystemHealth(_ enabled:Bool) {
    healthPreferenceStore.set(enabled,forKey:"showSystemHealth")
    if !enabled {healthPreferenceStore.set([String](),forKey:DesktopStore.visibleSystemIDsPreference)}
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
      .filter { seen.insert($0).inserted }.compactMap { id in visibleMetrics.first { $0.id == id && HealthBridge.canRecord($0) } }
  }
  private var visibleMetrics: [Metric] {
    // "manual" describes whether a definition can accept local input. It is
    // not a source type. In particular BP is still a system definition even
    // though users can enter a pair manually, and even when there are no local
    // measurements. Use one source policy for every UI projection.
    guard systemConnected else {return metrics.filter{$0.sourceKind != .system}}
    let system=health.supportedMetricIDs
    return metrics.filter { m in
      if m.sourceKind != .system {return true}
      // Native composite BP is the only visible blood-pressure definition.
      // Preserve unpaired legacy component records in the full backup; never
      // fabricate pairs or surface duplicate SBP/DBP rows in normal browsing.
      return !Metric.componentIDs.contains(m.id) && system.contains(m.id)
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
      await health.refresh(force:true)
    } else if healthConnectionChoice.isEmpty {
      healthConnectionChoice = "skipped"
    }
  }
  private var connectionTitle: String { tr("连接 Apple 健康", "連接 Apple 健康", "Connect Apple Health") }
  private var connectionDescription: String {
    let text=[
      "zh-Hans":"在衡记中查看健康应用已有的身体测量、生命体征、运动和睡眠等数据。只读取你允许的项目。主动录入系统指标时，需单独授权写入。",
      "zh-Hant":"在衡記中查看健康 App 已有的身體測量、生命徵象、運動和睡眠等資料。只讀取你允許的項目。主動輸入系統指標時，需另行授權寫入。",
      "ja":"Apple ヘルスケアの身体測定、バイタル、運動、睡眠などを確認できます。許可された項目のみ読み取り、システム項目の記録には別途書き込み許可が必要です。",
      "ko":"Apple 건강의 신체 측정, 활력 징후, 활동 및 수면 데이터를 확인하세요. 허용된 항목만 읽으며 시스템 지표 기록에는 별도의 쓰기 허용이 필요합니다.",
      "de":"Zeige Körpermesswerte, Vitalwerte, Aktivität und Schlaf aus Apple Health an. Es werden nur freigegebene Daten gelesen. Das Erfassen von Systemmesswerten erfordert eine separate Schreibfreigabe."]
    return text[languageTag] ?? "See existing body measurements, vitals, activity, and sleep from Apple Health. Only data you allow is read. Recording system metrics requires separate write access."
  }
  private var healthIntro: some View {
    VStack(spacing: 16) {
      Image(systemName: "heart.text.square.fill").font(.system(size: 46))
        .foregroundStyle(.tint).accessibilityHidden(true)
      Text(isScopeUpgrade ? tr("连接新的健康指标", "連接新的健康指標", "Connect new health metrics") : connectionTitle)
        .font(.title2.bold()).multilineTextAlignment(.center)
      Text(isScopeUpgrade
           ? tr("衡记现在支持更多健康指标。选择要连接的新项目，之前的权限不受影响。",
                "衡記現在支援更多健康指標。選擇要連接的新項目，先前的權限不受影響。",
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
      // Disconnected browsing/search must show only supplementary/custom
      // definitions. Existing local history and pins remain untouched.
      guard systemConnected || m.sourceKind != .system else {return false}
      let included = scope == .all
        || (scope == .system && systemIDs.contains(m.id))
        || (scope == .supplement && m.isSupplemental)
        || (scope == .custom && m.isCustom)
      return included && (term.isEmpty
        || (m.name + m.group + [m.id, m.title, m.groupTitle, browseCategory(m).title] + metricSearchAliases(m)).contains { $0.localizedCaseInsensitiveContains(term) })
    }
  }
  func destination(_ m: Metric) -> some View {
    Detail(metric: m, pins: $pins, add: $add, pinsCustomized: $pinsCustomized, quickRecordIDs: $quickRecordIDs, showSystemHealth: $showSystemHealth, onReviewHealth: { Task { let types=health.readTypeIDs(for:m.id);await connectHealth(types.isEmpty ? nil:types) } }, onUnitChanged: { preferenceRevision += 1 }).environmentObject(health)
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
      HStack(alignment: .center, spacing: 8) {
        Image(systemName: m.symbol)
          .font(.system(size: 22, weight: .semibold))
          .foregroundStyle(m.color)
          .frame(width: 28)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          MetricTitle(metric:m).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil:1)
            .minimumScaleFactor(0.72).allowsTightening(true)
            .fixedSize(horizontal:false,vertical:true)
          if let latest {
            Text(compactMetricDate(latest.date,daily:latest.daily,showTodayTime:true))
              .font(.caption).foregroundStyle(.secondary)
              .lineLimit(1).allowsTightening(true).minimumScaleFactor(0.8).layoutPriority(1)
          } else {
            Text(tr("暂无记录", "暫無記錄", "No records")).font(.caption).foregroundStyle(.secondary)
          }
        }
        Spacer(minLength: 0)
      }.frame(maxWidth: .infinity, minHeight: 36, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal,10).padding(.vertical,8)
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
    let visible = visibleMetrics.filter {kind != .quick || HealthBridge.canRecord($0)}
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
              MetricTitle(metric:m).foregroundStyle(.primary)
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
                  MetricTitle(metric:m).foregroundStyle(.primary)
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
            EqualHeightCardGrid(columns:dynamicTypeSize.isAccessibilitySize ? 1:summaryColumns,horizontalSpacing:summaryColumns>2 ? 16:10,verticalSpacing:summaryColumns>2 ? 16:10) {
              ForEach(quickRecord) { m in quickTile(m, latest: groups[m.id]?.first) }
            // Inset the transparent List row just enough to avoid the
            // enclosing grouped section clipping the four outside cards.
            }.listRowInsets(EdgeInsets(top:4,leading:4,bottom:4,trailing:4))
              .listRowBackground(Color.clear).listRowSeparator(.hidden)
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
            EqualHeightCardGrid(columns:pinnedColumns,horizontalSpacing:16,verticalSpacing:16) {
              ForEach(pinned) { m in
                Button { summaryDetailMetric = m } label: {
                  metricCardContent(m, records: groups[m.id] ?? [], compactLayout: true)
                    .frame(maxWidth: .infinity, minHeight: 86, maxHeight: .infinity, alignment: .topLeading)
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
        Section {
          NavigationLink {
            allHealthData
          } label: {
            Label {
              Text(allDataLabel).foregroundStyle(.primary)
            } icon: {
              Image(systemName:"heart.text.square").foregroundStyle(.secondary)
            }
          }.accessibilityIdentifier("show-all-health-data")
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
              Text(tr("选择你想在衡记中查看的健康数据。", "選擇你想在衡記中查看的健康資料。", "Choose the health data you want to view in HealthMore."))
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
                      MetricTitle(metric:m)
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
          if let summaryDetailMetric { destination(summaryDetailMetric).id(summaryDetailMetric.id) }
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
  private var allDataLabel:String {
    ["ja":"すべてのヘルスケアデータを表示","ko":"모든 건강 데이터 보기","de":"Alle Gesundheitsdaten anzeigen"][languageTag] ?? tr("显示所有健康数据","顯示所有健康資料","Show All Health Data")
  }
  private var allDataTitle:String {
    ["ja":"すべてのヘルスケアデータ","ko":"모든 건강 데이터","de":"Alle Gesundheitsdaten"][languageTag] ?? tr("所有健康数据","所有健康資料","All Health Data")
  }
  private enum HealthRecency: Int, CaseIterable {
    case today, week, month, older
    static func bucket(_ date:Date,now:Date=Date(),calendar:Calendar = .autoupdatingCurrent)->Self {
      let age=calendar.dateComponents([.day],from:calendar.startOfDay(for:date),to:calendar.startOfDay(for:now)).day ?? 0
      return age <= 0 ? .today : age <= 7 ? .week : age <= 30 ? .month : .older
    }
    var title:String {
      switch self {
      case .today:return ["ja":"今日","ko":"오늘","de":"Heute"][languageTag] ?? tr("今天","今天","Today")
      case .week:return ["ja":"過去7日間","ko":"지난 7일","de":"Letzte 7 Tage"][languageTag] ?? tr("过去7天","過去7天","Past 7 Days")
      case .month:return ["ja":"過去30日間","ko":"지난 30일","de":"Letzte 30 Tage"][languageTag] ?? tr("过去30天","過去30天","Past 30 Days")
      case .older:return ["ja":"以前","ko":"이전","de":"Älter"][languageTag] ?? tr("更早","更早","Earlier")
      }
    }
  }
  private var allHealthData: some View {
    // One card per visible metric, ordered by the most recent actual reading.
    // Reuse the same authorized projection, units and trend rendering as Summary.
    let byMetric=Dictionary(grouping:displayRows,by:\.key)
    let entries=visibleMetrics.compactMap { metric -> (Metric,Date)? in
      guard let latest=byMetric[metric.id]?.first else{return nil}
      return (metric,latest.date)
    }.sorted { a,b in a.1 == b.1 ? a.0.id < b.0.id : a.1 > b.1 }
    let grouped=Dictionary(grouping:entries,by:{HealthRecency.bucket($0.1)})
    return ScrollView {
      LazyVStack(alignment:.leading,spacing:24) {
        if entries.isEmpty {
          ContentUnavailableView(tr("暂无记录","暫無記錄","No records"),systemImage:"heart.text.square")
        }
        ForEach(HealthRecency.allCases,id:\.rawValue) { bucket in
          if let members=grouped[bucket],!members.isEmpty {
            VStack(alignment:.leading,spacing:12) {
              Text(bucket.title).font(.title2.bold()).foregroundStyle(.primary)
                .padding(.horizontal,14).accessibilityIdentifier("all-health-group-"+String(bucket.rawValue))
              EqualHeightCardGrid(columns:widePins ? pinnedColumns:1,horizontalSpacing:16,verticalSpacing:12) {
                ForEach(members.map{ $0.0 }) { metric in
                  NavigationLink {
                    destination(metric)
                  } label: {
                    metricCardContent(metric,records:byMetric[metric.id] ?? [],compactLayout:true)
                      .frame(maxWidth:.infinity,minHeight:86,maxHeight:.infinity,alignment:.topLeading)
                      .padding(14)
                      .background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:24,style:.continuous))
                      .contentShape(RoundedRectangle(cornerRadius:24))
                  }.buttonStyle(.plain).accessibilityIdentifier("all-health-"+metric.id)
                }
              }
            }
          }
        }
      }.padding(.horizontal,16).padding(.vertical,12)
    }
    .background(Color(uiColor:.systemGroupedBackground))
    .navigationTitle(allDataTitle)
    .onGeometryChange(for:Int.self){Int($0.size.width)} action:{width in
      let count=width>=825 ? 3:width>=535 ? 2:1
      if pinnedColumns != count {pinnedColumns=count}
    }
  }
  private func plainMetricRow(_ m: Metric, recent: DisplayReading?) -> some View {
    NavigationLink {
      destination(m)
    } label: {
      HStack {
        Image(systemName: m.symbol).foregroundStyle(m.color).frame(width: 24)
        MetricTitle(metric:m)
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
      VStack(alignment: .leading, spacing: compactLayout ? 7 : 9) {
        // Align the semantic glyph to the visual center of the title, not its
        // text baseline (SF Symbols and Chinese text have different ascenders).
        HStack(alignment:.center,spacing:4) {
          HStack(alignment:.center,spacing:5) {
            Image(systemName:m.symbol).foregroundStyle(m.color).accessibilityHidden(true)
            MetricTitle(metric:m).foregroundStyle(m.color)
              .lineLimit(2).fixedSize(horizontal:false,vertical:true)
          }.font(.headline)
          Spacer(minLength:4)
          if let latest=records.first {
            Text(compactMetricDate(latest.date,daily:latest.daily,showTodayTime:true))
              .font(.caption).foregroundStyle(.secondary)
              .lineLimit(1).allowsTightening(true).minimumScaleFactor(0.75).layoutPriority(1)
          }
          if showsChevron {Image(systemName:"chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)}
        }
        if compactLayout {Spacer(minLength:6)}
        if let latest = records.first {
          HStack(alignment: .bottom, spacing: 8) {
            let display = valueAndUnit(latest, metric: m)
            (Text(m.readingText(display.0,latest.secondary,unit:display.1))
              .font(.system(.title, design: .rounded).bold()).foregroundStyle(.primary)
              + Text(" " + metricDisplayUnit(display.1, metric: m)).font(.subheadline).foregroundColor(.secondary))
              .lineLimit(1).minimumScaleFactor(0.75).layoutPriority(1)
            Spacer(minLength: 8)
            if CardMiniTrend.isVisible(id:m.id,categoryKey:m.categoryKey,paired:m.fields != nil) {
              CardMiniChart(data:metricCardTrend(m,records:records),color:m.color)
                .frame(width:compactLayout ? 76:86,height:34)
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
    Button { create = true } label: {
      Label(tr("创建指标", "建立指標", "New metric"),systemImage:"plus")
        .font(.headline).frame(maxWidth:.infinity).padding(.vertical,4)
    }
    .buttonStyle(.bordered).controlSize(.large).tint(Color(uiColor:.label))
    .accessibilityIdentifier("create")
  }
  private func structuredGroups(categoryID:String)->Set<StructuredGroup> {
    switch categoryID {
    case "system-sleep":[.sleep]
    case "system-hearing":[.hearing]
    case "system-heartlungs":[.heart]
    case "system-mental":[.mind]
    case "system-nutrition":[.nutrition]
    case "system-movement":[.activity]
    case "system-cycle":[.cycle]
    case "system-symptoms":[.symptoms]
    case "system-other":[.other]
    default:[]
    }
  }
  private func categoryPage(_ category: BrowseCategory,source:MetricSourceKind) -> some View {
    let byKey = Dictionary(grouping: displayRows, by: \.key)
    let entries = results.filter { $0.sourceKind == source && browseCategory($0).id == category.id }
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
      if source == .system && systemConnected {
        let kinds=StructuredKind.supported.filter{structuredGroups(categoryID:category.id).contains($0.group)}
        if !kinds.isEmpty {
          Section {
            ForEach(kinds){kind in
              NavigationLink {StructuredRecordHistory(kind:kind,health:health)} label:{StructuredKindRow(kind:kind)}
                .accessibilityIdentifier("structured-category-"+kind.id)
            }
          } header:{primarySectionTitle(StructuredWords.title)}
        }
      }
      if category.id == "manual-Custom" { createMetricLink.listRowBackground(Color.clear) }
    }
    .navigationTitle(category.title).navigationBarTitleDisplayMode(.large)
  }
  /// Short names belong only to the tile. Full category names remain in the
  /// destination title, search and VoiceOver label.
  private func categoryTileTitle(_ category: BrowseCategory) -> String {
    let names: [String:[String]] = [
      "manual-Kidney":["肾功能与尿酸","腎功能與尿酸","Kidney & uric acid","腎機能・尿酸","신장·요산","Niere & Harnsäure"],
      "manual-Electrolytes":["电解质与矿物质","電解質與礦物質","Electrolytes / minerals","電解質・ミネラル","전해질·무기질","Elektrolyte & Mineralien"],
      "manual-Hormones":["生殖激素","生殖激素","Sex hormones","性ホルモン","생식 호르몬","Sexualhormone"],
      "manual-Nutrition":["维生素与微量元素","維生素與微量元素","Vitamins & minerals","ビタミン・微量元素","비타민·미량 원소","Vitamine & Mineralien"],
      "manual-Cardiovascular":["心血管标志物","心血管標誌物","Cardiac markers","心血管マーカー","심혈관 표지자","Herzmarker"],
      "manual-Pancreas":["胰腺酶","胰腺酶","Pancreatic enzymes","膵酵素","췌장 효소","Pankreasenzyme"]
    ]
    return names[category.id].map { localizedSix($0) } ?? category.title
  }
  private var browseSingleColumn:Bool { dynamicTypeSize >= .xxLarge }
  private func categoryTile(_ category: BrowseCategory) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      Image(systemName: category.symbol)
        .symbolRenderingMode(.hierarchical)
        .font(.system(size: 32, weight: .medium)).foregroundStyle(category.color)
        .frame(width:40,height:36,alignment:.leading)
        .accessibilityHidden(true)
      Text(browseSingleColumn ? category.title : categoryTileTitle(category))
        .font(.headline).foregroundStyle(.primary)
        .lineLimit(browseSingleColumn ? nil:1)
        .allowsTightening(true).minimumScaleFactor(browseSingleColumn ? 1:0.68)
        .frame(maxWidth:.infinity, alignment:.leading)
        .fixedSize(horizontal:false,vertical:true)
        .frame(height:browseSingleColumn ? nil:23,alignment:.center)
    }
    .padding(.horizontal,20).padding(.top,16).padding(.bottom,14)
    .frame(maxWidth:.infinity,alignment:.topLeading)
    .frame(minHeight:browseSingleColumn ? 99:nil,alignment:.topLeading)
    .frame(height:browseSingleColumn ? nil:99,alignment:.topLeading)
    .background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:20,style:.continuous))
    .contentShape(RoundedRectangle(cornerRadius:20,style:.continuous))
    .accessibilityLabel(category.title)
  }
  private var browseSources:[MetricSourceKind] {
    let scope = !systemConnected && metricScope == .system ? MetricScope.all : metricScope
    return MetricSourceKind.allCases.filter{ source in
      switch source {
      case .system:systemConnected && (scope == .all || scope == .system)
      case .supplement:scope == .all || scope == .supplement
      case .custom:scope == .all || scope == .custom
      }
    }
  }
  private func sourceCategories(_ metrics:[Metric],source:MetricSourceKind)->[BrowseCategory] {
    var unique=metrics.reduce(into:[BrowseCategory]()){ values,metric in
      let category=browseCategory(metric)
      if !values.contains(where:{$0.id==category.id}){values.append(category)}
    }
    if source == .system && systemConnected {
      for (group,id,rank) in [(StructuredGroup.cycle,"system-cycle",10),(.symptoms,"system-symptoms",11)] where StructuredKind.supported.contains(where:{$0.group==group}) {
        if !unique.contains(where:{$0.id==id}) {unique.append(.init(id:id,title:group.title,symbol:group.icon,color:group.color,rank:rank))}
      }
    }
    return unique.sorted{a,b in a.rank==b.rank ? a.title.localizedStandardCompare(b.title) == .orderedAscending:a.rank<b.rank}
  }
  var browse: some View {
    let byKey = Dictionary(grouping: displayRows, by: \.key)
    let filtered = results
    let searching = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let structuredMatches=systemConnected && (metricScope == .all || metricScope == .system) && searching
      ? StructuredKind.supported.filter {kind in (kind.names+[kind.id,kind.title]).contains{$0.localizedCaseInsensitiveContains(query.trimmingCharacters(in:.whitespacesAndNewlines))}}:[]
    let withData = filtered.filter { !(byKey[$0.id] ?? []).isEmpty }
    let withoutData = filtered.filter { (byKey[$0.id] ?? []).isEmpty }
    return NavigationStack {
      Group {
        if searching {
          List {
            if filtered.isEmpty && structuredMatches.isEmpty {
              ContentUnavailableView(
                tr("没有匹配的指标", "沒有符合的指標", "No matching metrics"), systemImage: "magnifyingglass",
                description: Text(tr("试试其他名称或缩写。", "試試其他名稱或縮寫。", "Try a different name or abbreviation.")))
            }
            if !withData.isEmpty {
              Section {
                ForEach(withData) { m in searchMetricCard(m, records: byKey[m.id] ?? []) }
              } header: { primarySectionTitle(tr("数据", "資料", "Data")) }
            }
            if !structuredMatches.isEmpty {
              Section {
                ForEach(structuredMatches){kind in
                  NavigationLink {StructuredRecordHistory(kind:kind,health:health)} label:{StructuredKindRow(kind:kind)}
                    .accessibilityIdentifier("structured-search-"+kind.id)
                }
              } header:{primarySectionTitle(StructuredWords.title)}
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
                // A connection may return no numeric readings while structured
                // records exist. Offer their explicit type-by-type permission
                // chooser, without claiming a numeric or system read grant.
                if healthConnectionChoice=="requested" && health.structuredAccessEnabled {
                  NavigationLink {
                    StructuredRecordsHub(health:health)
                  } label: {
                    Label(StructuredWords.title, systemImage:"heart.text.square")
                      .frame(maxWidth:.infinity,alignment:.leading).padding(16)
                      .background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:20))
                  }.buttonStyle(.plain).foregroundStyle(.primary).accessibilityIdentifier("structured-records")
                }
              }
              ForEach(browseSources,id:\.self) { source in
                let entries=filtered.filter{$0.sourceKind==source}
                VStack(alignment:.leading,spacing:10) {
                  HStack(spacing:8) {
                    Image(systemName:source.symbol)
                      .font(.title2.weight(.semibold)).foregroundStyle(source.color)
                      .accessibilityHidden(true)
                    Text(source.sectionTitle)
                      .font(.title2.bold()).foregroundStyle(Color(uiColor:.label))
                      .accessibilityIdentifier("browse-section-"+source.identifier)
                  }.padding(.horizontal,4)
                  if entries.isEmpty && source == .custom {
                    Text(tr("还没有自定义指标", "尚無自訂指標", "No custom metrics"))
                      .font(.subheadline).foregroundStyle(.secondary)
                      .padding(.horizontal,4).padding(.vertical,6)
                  } else {
                    let ordered=sourceCategories(entries,source:source)
                    LazyVGrid(columns:grid(browseSingleColumn ? 1:browseColumns),spacing:10) {
                      ForEach(ordered) { category in
                        NavigationLink {
                          categoryPage(category,source:source)
                        } label:{categoryTile(category)}
                        .buttonStyle(.plain).accessibilityIdentifier("category-"+category.id)
                      }
                      if source == .system {
                        NavigationLink {
                          StructuredRecordsHub(health:health)
                        } label:{
                          categoryTile(.init(id:"structured-records",title:StructuredWords.title,
                            symbol:"heart.text.square",color:.red,rank:100))
                        }.buttonStyle(.plain).accessibilityIdentifier("structured-records")
                      }
                    }
                  }
                }.padding(.top,4)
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
              if systemConnected { Label(MetricSourceKind.system.title,systemImage:MetricSourceKind.system.symbol).tag(MetricScope.system) }
              Label(MetricSourceKind.supplement.title,systemImage:MetricSourceKind.supplement.symbol).tag(MetricScope.supplement)
              Label(MetricSourceKind.custom.title,systemImage:MetricSourceKind.custom.symbol).tag(MetricScope.custom)
            }
          } label: {
            Image(systemName: "line.3.horizontal.decrease")
          }.accessibilityLabel(tr("筛选指标", "篩選指標", "Filter metrics")).accessibilityIdentifier("browse-filter")
        }
      }
    }
  }
  private var canPublishDesktopPreview:Bool {
    #if DEBUG && targetEnvironment(simulator)
    if ProcessInfo.processInfo.arguments.contains("-uiTest") && ProcessInfo.processInfo.arguments.contains("-widgetTrendQA") { return true }
    #endif
    return preferences === UserDefaults.standard
  }
  private var desktopItems:[DesktopItem] {
    _ = preferenceRevision
    guard !desktopLocked else { return [] }
    return DesktopStore.items(visibleMetrics,rows:rows,health:showSystemHealth && systemConnected ? health.values : [],prefs:preferences)
  }
  private func routeFromDesktop() {
    guard let request=desktopRouter.request else {return}
    desktopRouter.request=nil
    selectedTab=0
    guard let metric=visibleMetrics.first(where:{$0.id==request.metric}) else {return}
    if request.add {add=metric} else {summaryDetailMetric=metric}
  }
  // Existing system reminders are paused only by disabling system health, not
  // by transient read errors. A removed custom metric is excluded immediately.
  private var reminderEligibleIDs:Set<String> {
    var ids=Set(visibleMetrics.map(\.id))
    if showSystemHealth && healthConnectionChoice=="requested" {
      ids.formUnion(health.supportedMetricIDs.subtracting(Metric.componentIDs))
    }
    return ids
  }
  private func routeFromReminder() {
    guard let id=reminderRouter.request else {return}
    guard let item=reminders.rows.first(where:{$0.id==id && $0.enabled}) else {
      reminderRouter.request=nil;unavailableReminder=true;return
    }
    guard let metric=visibleMetrics.first(where:{$0.id==item.metric}) else {
      // A cold notification launch can arrive before HealthKit's first
      // authorized read. Never bypass visibility; wait for that result.
      if showSystemHealth && healthConnectionChoice=="requested" && health.available &&
         health.supportedMetricIDs.contains(item.metric) && (health.loading || health.refreshVersion==0) {return}
      reminderRouter.request=nil;unavailableReminder=true;return
    }
    reminderRouter.request=nil
    selectedTab=0
    settings=false;create=false;editingList=nil;add=nil
    summaryDetailMetric=metric
  }
  private var exportTitle:String {
    languageTag == "ja" ? "書き出す" : languageTag == "ko" ? "내보내기" : languageTag == "de" ? "Exportieren" : tr("导出","匯出","Export")
  }
  private var exportDestination:some View {
    ReportView(health:health,systemConnected:systemConnected,pins:explicitPins,
      hiddenSystemMetricIDs:Set(Metric.all.map(\.id)).subtracting(visibleMetrics.map(\.id)))
  }
  // An actual iPad gets the platform's adaptable tab bar/sidebar. The branch is
  // stable for that device; resizing or rotating the window never recreates
  // Home, its navigation destinations, or its active editing/IME state.
  @ViewBuilder private var navigationTabs:some View {
    if #available(iOS 18.0,*), (UIDevice.current.userInterfaceIdiom == .pad || UIDevice.current.userInterfaceIdiom == .mac) {
      TabView(selection:$selectedTab) {
        Tab(tr("摘要","摘要","Summary"),systemImage:"heart.fill",value:0) {summary}
        Tab(tr("浏览","瀏覽","Browse"),systemImage:"square.grid.2x2.fill",value:1) {browse.id(browseRevision)}
        Tab(exportTitle,systemImage:"square.and.arrow.up",value:2) {exportDestination}
      }.tabViewStyle(.sidebarAdaptable)
    } else {
      TabView(selection: $selectedTab) {
        summary.tabItem {
          Label(tr("摘要", "摘要", "Summary"), systemImage: "heart.fill").accessibilityIdentifier("tab-summary")
        }.tag(0)
        browse.id(browseRevision).tabItem {
          Label(tr("浏览", "瀏覽", "Browse"), systemImage: "square.grid.2x2.fill").accessibilityIdentifier("tab-browse")
        }.tag(1)
        exportDestination.tabItem {
          Label(exportTitle,systemImage:"square.and.arrow.up").accessibilityIdentifier("tab-export")
        }.tag(2)
      }
    }
  }
  var body: some View {
    navigationTabs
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
    .task(id: reminderEligibleIDs) { await reminders.setAllowed(reminderEligibleIDs) }
    .onChange(of:reminderRouter.request,initial:true) {routeFromReminder()}
    .onChange(of:health.refreshVersion) {routeFromReminder()}
    .onChange(of:showSystemHealth) {routeFromReminder()}
    .onChange(of:Set(visibleMetrics.filter{$0.sourceKind == .system}.map(\.id)),initial:true) {_,ids in
      // Shortcuts and widgets use exactly the same verified visible IDs.
      preferences.set(ids.sorted(),forKey:DesktopStore.visibleSystemIDsPreference)
      preferenceRevision += 1
    }
    .onChange(of:systemConnected,initial:true) {_,connected in
      if !connected {
        if summaryDetailMetric?.sourceKind == .system {summaryDetailMetric=nil}
        if searchDetailMetric?.sourceKind == .system {searchDetailMetric=nil}
        if add?.sourceKind == .system {add=nil}
      }
    }
    .onChange(of:scenePhase) { _, phase in
      if phase == .active {
        if canPublishDesktopPreview { DesktopStore.publish(desktopItems) }
        Task {await reminders.refresh()}
      }
    }
    .alert(ReminderText.missingMetric.text,isPresented:$unavailableReminder) {Button(ReminderText.cancel.text,role:.cancel){}}
    #if HEALTHMORE_ICLOUD_SYNC
    .onReceive(NotificationCenter.default.publisher(for:CloudSyncPreferences.changed)) {_ in preferenceRevision += 1}
    #endif
    .onChange(of:desktopRouter.request?.id,initial:true) {routeFromDesktop()}
    .onChange(of:desktopItems,initial:true) { _,items in
      if canPublishDesktopPreview {DesktopStore.publish(items)}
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
      Text(tr("可选择连接 Apple 健康，在衡记中查看系统指标。不启用时，只显示补充和自定义指标。以后可在设置更改。", "可選擇連接 Apple 健康，在衡記中查看系統指標。未啟用時，只顯示補充和自訂指標。之後可在設定更改。", "Optionally connect to Apple Health to see system metrics. Otherwise, only additional and custom metrics are shown. You can change this later in Settings."))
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
        if summaryDetailMetric?.sourceKind == .system {summaryDetailMetric=nil}
        if add?.sourceKind == .system {add=nil}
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
    .sheet(item: $add, onDismiss: { preferenceRevision += 1 }) { Editor(metric: $0,health:health) }.sheet(isPresented: $create) { Editor(metric: nil, reservedNames: reservedMetricNames()) }
      .sheet(isPresented: $settings, onDismiss: {
        guard showSystemHealth, health.available else { return }
        if healthConnectionChoice.isEmpty { presentConnection() }
        else if healthConnectionChoice == "requested" && !newTypeIDs.isEmpty { presentConnection(upgrade: true) }
      }) {
        NavigationStack {
          Form {
            if HealthBridge.platformSupportsSystemHealth { Section {
              Toggle(tr("显示系统健康数据", "顯示系統健康資料", "Show system health data"), isOn: systemHealthBinding)
                .accessibilityIdentifier("show-system-health")
            } header: {
              primarySectionTitle(tr("摘要", "摘要", "Summary"))
            } footer: {
              Text(tr("关闭后只显示补充和自定义指标，不会删除已有记录或撤销健康权限。", "關閉後只顯示補充和自訂指標，不會刪除已有記錄或撤銷健康權限。", "When off, only additional and custom metrics are shown. Existing records and Health permissions are preserved."))
            } }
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
                Text(NativeWriteText.target.text)
                Text(tr("可在健康 App 的个人头像 → App 与服务中更改权限。", "可在健康 App 的個人頭像 → App 與服務中更改權限。", "Change permissions in the Health app under your profile, Apps and Services."))
                Text(tr("摘要显示近期预览；打开指标查看所选时段的完整测量。每日汇总显示近一年，若更早才有数据也显示最近的汇总。", "摘要顯示近期預覽；開啟指標查看所選時段的完整測量。每日彙總顯示近一年，若更早才有資料亦顯示最近的彙總。", "Summary shows recent previews. Open a metric to view complete measurements for the selected period. Daily totals cover the past year, or the latest older total if available."))
              } header: { primarySectionTitle(sourceLabel) }.font(.subheadline)
            }
            SecuritySettingsSection()
            Section {
              #if HEALTHMORE_ICLOUD_SYNC
              CloudSyncSettingsRows()
              #endif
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
