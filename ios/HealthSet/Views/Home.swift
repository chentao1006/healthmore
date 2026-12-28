import Charts
import SwiftData
import SwiftUI

extension Metric {
  var symbol: String {
    switch group[2] {
    case "Body": return "figure.stand"
    case "Vitals": return "heart.fill"
    case "Glucose": return "drop.fill"
    case "Activity": return "figure.walk"
    case "Sleep": return "bed.double.fill"
    case "Cardiovascular": return "waveform.path.ecg"
    case "Respiratory": return "lungs.fill"
    case "Nutrition": return "leaf.fill"
    case "Custom": return "star.fill"
    default: return "testtube.2"
    }
  }
  var color: Color {
    switch group[2] {
    case "Body", "Respiratory": return .teal
    case "Sleep", "Custom", "Thyroid": return .indigo
    case "Activity", "Nutrition": return .green
    case "Glucose", "Lipids": return .orange
    default: return .pink
    }
  }
}
struct Home: View {
  @Query(sort: \Reading.date, order: .reverse) var rows: [Reading]
  @Query var custom: [Custom]
  @AppStorage("pins") var pins = ""
  @AppStorage("pinsCustomized") var pinsCustomized = false
  @AppStorage("hiddenAutomaticMetrics") var hiddenAutomaticMetrics = ""
  @AppStorage("healthConnectionChoice") var healthConnectionChoice = ""
  @StateObject private var health = HealthBridge()
  @Environment(\.scenePhase) private var scenePhase
  @State private var showHealthIntro = false
  @State private var pendingHealthRequest = false
  @AppStorage("showRecent") var showRecent = true
  @AppStorage("usageAnalyticsEnabled") private var usageAnalyticsEnabled = true
  @State var query = ""
  @State var add: Metric?
  @State var create = false
  @State var settings = false
  var metrics: [Metric] { custom.map(\.metric) + Metric.all }
  var displayRows: [DisplayReading] { DisplayReading.merged(rows, health.values) }
  var explicitPins: [String] {
    // Older builds had three implicit defaults. Preserve actual customized pin lists.
    if !pinsCustomized && pins == "weight,HR,FPG" { return [] }
    return pins.split(separator: ",").map(String.init)
  }
  var pinned: [Metric] {
    let hidden = Set(hiddenAutomaticMetrics.split(separator: ",").map(String.init))
    var keys = explicitPins
    var seen = Set(keys)
    for reading in displayRows where !hidden.contains(reading.key) && seen.insert(reading.key).inserted {
      keys.append(reading.key)
    }
    return keys.compactMap { k in metrics.first { $0.id == k } }
  }
  private var sourceLabel: String { tr("Apple 健康", "Apple 健康", "Apple Health") }
  private func connectHealth() async {
    if await health.request() {
      healthConnectionChoice = "requested"
      await health.refresh()
    } else if healthConnectionChoice.isEmpty {
      healthConnectionChoice = "skipped"
    }
  }
  private var connectionTitle: String { tr("连接 Apple 健康", "連接 Apple 健康", "Connect Apple Health") }
  private var connectionDescription: String {
    tr("在健康集中查看健康应用已有的身体测量、生命体征、运动和睡眠等数据。只读取你允许的项目，不会修改健康数据。",
       "在健康集中查看健康 App 已有的身體測量、生命徵象、運動和睡眠等資料。只讀取你允許的項目，不會修改健康資料。",
       "See existing body measurements, vitals, activity, and sleep from Apple Health. Only data you allow is read; your Health data is not changed.")
  }
  private var healthIntro: some View {
    VStack(spacing: 16) {
      Image(systemName: "heart.text.square.fill").font(.system(size: 46))
        .foregroundStyle(.tint).accessibilityHidden(true)
      Text(connectionTitle).font(.title2.bold()).multilineTextAlignment(.center)
      Text(connectionDescription).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
      Button {
        pendingHealthRequest = true
        showHealthIntro = false
      } label: {
        Text(connectionTitle).font(.headline).frame(maxWidth: .infinity)
      }.buttonStyle(.borderedProminent).controlSize(.large).accessibilityIdentifier("connect-health")
      Button(tr("以后再说", "稍後再說", "Later")) {
        healthConnectionChoice = "skipped"
        showHealthIntro = false
      }.accessibilityIdentifier("skip-health")
    }.padding(24).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
  }
  var results: [Metric] {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return metrics.filter { m in
      term.isEmpty
        || (m.name + m.group + [m.id, m.title, m.groupTitle]).contains { $0.localizedCaseInsensitiveContains(term) }
    }
  }
  func destination(_ m: Metric) -> some View {
    Detail(metric: m, pins: $pins, add: $add, pinsCustomized: $pinsCustomized, hiddenAutomaticMetrics: $hiddenAutomaticMetrics).environmentObject(health)
  }
  func card(_ m: Metric, records: [DisplayReading]) -> some View {
    return VStack(alignment: .leading, spacing: 8) {
      HStack {
        Label(m.title, systemImage: m.symbol).foregroundStyle(m.color).font(.headline)
        Spacer()
        Button {
          add = m
        } label: {
          Image(systemName: "plus.circle.fill").font(.title2).frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.borderless).accessibilityLabel(tr("记录", "記錄", "Add ") + m.title)
        .accessibilityIdentifier("quick-" + m.id)
      }
      NavigationLink {
        destination(m)
      } label: {
        HStack {
          if let r = records.first {
            VStack(alignment: .leading, spacing: 4) {
              Text(r.raw.formatted()).font(.title.bold())
                + Text(" " + r.unit).font(.subheadline).foregroundColor(.secondary)
              Text(r.daily ? r.date.formatted(date: .abbreviated, time: .omitted) : r.date.formatted()).font(.caption)
                .foregroundStyle(.secondary)
              if r.manual == nil {
                Text(sourceLabel + (r.daily ? " · " + tr("日合计", "日合計", "Daily total") : ""))
                  .font(.caption2).foregroundStyle(.secondary)
              }
            }
            Spacer()
            Chart(records.prefix(14).reversed()) { item in
              LineMark(x: .value("Date", item.date), y: .value(m.unit, item.value))
              PointMark(x: .value("Date", item.date), y: .value(m.unit, item.value)).symbolSize(12)
            }.chartXAxis(.hidden).chartYAxis(.hidden).chartYScale(
              domain: .automatic(includesZero: false)
            )
            .foregroundStyle(m.color).frame(width: 85, height: 34).accessibilityHidden(true)
          } else {
            Text(tr("暂无记录", "暫無記錄", "No records")).foregroundStyle(.secondary)
            Spacer()
            Text(m.unit).font(.subheadline).foregroundStyle(.secondary)
          }
        }
      }.accessibilityIdentifier("open-" + m.id)
    }.padding(.bottom, 6)
  }
  var summary: some View {
    let merged = displayRows
    let groups = Dictionary(grouping: merged, by: \.key)
    return NavigationStack {
      List {
        if pinned.isEmpty {
          ContentUnavailableView(
            tr("暂无记录", "尚無記錄", "No records yet"), systemImage: "heart.text.square",
            description: Text(tr("连接健康应用，或从浏览中添加自己的测量数据。", "連接健康 App，或從瀏覽中加入自己的測量資料。", "Connect a health app or add your own measurements in Browse.")))
          if health.available && healthConnectionChoice != "requested" {
            Button(connectionTitle) { showHealthIntro = true }.accessibilityIdentifier("connect-health-empty")
          }
        }
        ForEach(pinned) { m in Section { card(m, records: groups[m.id] ?? []) } }
        if healthConnectionChoice == "requested" && health.available {
          if health.loading {
            HStack { ProgressView(); Text(tr("正在读取健康数据", "正在讀取健康資料", "Reading health data")) }.font(.subheadline)
          } else if health.values.isEmpty {
            Text(tr("健康数据可能为空，或尚未授予读取权限。", "健康資料可能為空，或尚未授予讀取權限。", "Health data may be empty or access may not have been granted."))
              .font(.footnote).foregroundStyle(.secondary)
          }
        }
        if health.failed {
          Text(tr("无法刷新健康数据。", "無法重新整理健康資料。", "Health data could not be refreshed."))
            .font(.footnote).foregroundStyle(.secondary)
        }
        if showRecent && !merged.isEmpty {
          Section(tr("最近记录", "最近記錄", "Recent")) {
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
                    Text("\(r.raw.formatted()) \(r.unit)").font(.subheadline.bold())
                  }
                }
              }
            }
          }
        }
      }.listSectionSpacing(14).navigationTitle(tr("摘要", "摘要", "Summary"))
        .refreshable {
          if healthConnectionChoice == "requested" { await health.refresh() }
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
  var browse: some View {
    NavigationStack {
      List {
        if results.isEmpty {
          ContentUnavailableView(
            tr("没有匹配的指标", "沒有符合的指標", "No matching metrics"), systemImage: "magnifyingglass",
            description: Text(
              tr("试试其他名称或缩写。", "試試其他名稱或縮寫。", "Try a different name or abbreviation.")))
        }
        ForEach(
          NSOrderedSet(array: results.map { $0.groupTitle }).array as? [String] ?? [],
          id: \.self
        ) { g in
          Section(g) {
            ForEach(results.filter { $0.groupTitle == g }) { m in
              NavigationLink {
                destination(m)
              } label: {
                HStack {
                  Image(systemName: m.symbol).foregroundStyle(m.color).frame(width: 24)
                  Text(m.title)
                  Spacer()
                  Text(m.unit).foregroundStyle(.secondary).font(.subheadline)
                }
              }.accessibilityIdentifier("metric-" + m.id)
            }
          }
        }
      }.searchable(
        text: $query, placement: .navigationBarDrawer(displayMode: .always),
        prompt: tr("名称、缩写或分类", "名稱、縮寫或分類", "Name, abbreviation or category")
      )
      .navigationTitle(tr("浏览", "瀏覽", "Browse"))
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button { create = true } label: { Image(systemName: "plus") }
            .accessibilityLabel(tr("创建指标", "建立指標", "New metric")).accessibilityIdentifier("create")
        }
      }
    }
  }
  var body: some View {
    TabView {
      summary.tabItem { Label(tr("摘要", "摘要", "Summary"), systemImage: "heart.fill") }
      browse.tabItem { Label(tr("浏览", "瀏覽", "Browse"), systemImage: "square.grid.2x2.fill") }
    }
    .onChange(of: usageAnalyticsEnabled) { _, enabled in
      if !enabled && !UsageAnalytics.suppressed { UsageAnalytics.shared.stopAndDiscard() }
    }
    .task(id: "\(scenePhase)-\(usageAnalyticsEnabled)") {
      await UsageAnalytics.shared.run(active: scenePhase == .active, enabled: usageAnalyticsEnabled)
    }
    .task {
      guard health.available else { return }
      if healthConnectionChoice == "requested" { await health.refresh() }
      else if healthConnectionChoice.isEmpty {
        try? await Task.sleep(for: .milliseconds(600))
        if !Task.isCancelled && healthConnectionChoice.isEmpty { showHealthIntro = true }
      }
    }
    .onChange(of: scenePhase) { _, state in
      if state == .active && healthConnectionChoice == "requested" {
        Task { await health.refresh() }
      }
    }
    .sheet(isPresented: $showHealthIntro, onDismiss: {
      if pendingHealthRequest {
        pendingHealthRequest = false
        Task { await connectHealth() }
      } else if healthConnectionChoice.isEmpty { healthConnectionChoice = "skipped" }
    }) { healthIntro }
    .sheet(item: $add) { Editor(metric: $0) }.sheet(isPresented: $create) { Editor(metric: nil) }
      .sheet(isPresented: $settings) {
        NavigationStack {
          Form {
            Section(tr("摘要", "摘要", "Summary")) {
              Toggle(isOn: $showRecent) {
                Text(tr("显示最近记录", "顯示最近記錄", "Show recent records"))
                Text(tr("在摘要页显示最近 10 条测量记录；关闭仅隐藏列表。", "在摘要頁顯示最近 10 筆測量記錄；關閉僅隱藏列表。", "Show the last 10 measurements in Summary. Turning this off only hides the list."))
                  .font(.caption).foregroundStyle(.secondary)
              }
            }
            if health.available {
              Section(sourceLabel) {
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
                Text(tr("显示近一年每日汇总及各指标最近最多 1,500 条测量；更早的最近每日数据也可显示。", "顯示近一年每日彙總及各指標最近最多 1,500 筆測量；更早的最近每日資料亦可顯示。", "Shows daily totals for the past year and up to 1,500 recent measurements per metric, with the latest older daily data when available."))
              }.font(.subheadline)
            }
            Section(tr("数据与隐私", "資料與隱私", "Data and privacy")) {
              NavigationLink {
                TransferView()
              } label: {
                Label(
                  tr("导入与导出", "匯入與匯出", "Import & Export"), systemImage: "arrow.up.arrow.down.circle"
                )
              }.accessibilityIdentifier("transfer")
              Label(tr("本地存储", "本機儲存", "Local storage"), systemImage: "lock.shield")
              Text(
                tr(
                  "记录保存在此设备上。删除应用会同时删除本地记录。", "記錄儲存在此裝置上。刪除 App 會一併刪除本機記錄。",
                  "Records are stored on this device. Deleting the app removes local records.")
              ).foregroundStyle(.secondary)
            }
            Section(tr("使用统计", "使用統計", "Usage statistics")) {
              Toggle(isOn: $usageAnalyticsEnabled) {
                Text(tr("匿名使用统计", "匿名使用統計", "Anonymous usage statistics"))
                  .accessibilityIdentifier("usage-analytics-toggle-label")
              }.accessibilityIdentifier("usage-analytics-toggle")
              Text(tr("仅统计应用启动与每日活跃。不会发送健康数据、健康权限状态或设备标识；可随时关闭。",
                      "僅統計 App 啟動與每日活躍。不會傳送健康資料、健康權限狀態或裝置識別碼；可隨時關閉。",
                      "Counts app launches and daily activity only. No health data, health permissions, or device identifiers are sent. You can turn it off at any time."))
                .font(.caption).foregroundStyle(.secondary)
            }
            LabeledContent(
              "HealthSet",
              value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
          }.navigationTitle(tr("设置", "設定", "Settings")).toolbar {
            Button(tr("完成", "完成", "Done")) { settings = false }.accessibilityIdentifier("done")
          }
        }
      }
  }
}
