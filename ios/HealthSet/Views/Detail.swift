import Charts
import SwiftData
import SwiftUI

struct Detail: View {
  let metric: Metric
  @Binding var pins: String
  @Binding var add: Metric?
  @Binding var pinsCustomized: Bool
  @Binding var hiddenAutomaticMetrics: String
  @EnvironmentObject private var health: HealthBridge
  @Query(sort: \Reading.date, order: .reverse) var all: [Reading]
  @Environment(\.modelContext) var db
  @State var failed = false
  @State var pending: Reading?
  @State var edit: Reading?
  @State var selected: Date?
  @State var period = 30
  var rows: [DisplayReading] {
    DisplayReading.merged(all.filter { $0.key == metric.id }, health.values.filter { $0.key == metric.id })
  }
  private var ink: Color {
    metric.group[2] == "Body" ? Color(red: 0.61, green: 0.32, blue: 0.92) : metric.color
  }
  private var bounds: ClosedRange<Date> {
    let cal = Calendar.current
    let today = cal.startOfDay(for: Date())
    let end = cal.date(byAdding: .day, value: 1, to: today)!
    if period >= 30 {
      let months = period == 30 ? 1 : (period == 180 ? 6 : 12)
      return cal.date(byAdding: .month, value: -months, to: end)!...end
    }
    return cal.date(byAdding: .day, value: -period, to: end)!...end
  }
  var visible: [DisplayReading] {
    let window = bounds
    return rows.filter { $0.date >= window.lowerBound && $0.date < window.upperBound }
  }
  private func scale(_ data: [DisplayReading]) -> [Double] {
    let values = data.map(\.value)
    let low = values.min() ?? 0
    let high = values.max() ?? 1
    let raw = high > low ? (high - low) / 3 : max(abs(low) * 0.01, 0.1)
    let base = pow(10.0, floor(log10(raw)))
    let step = ([1.0, 2, 2.5, 5, 10].first { $0 * base >= raw } ?? 10) * base
    let mid = ((low / 2 + high / 2) / step).rounded()
    return (-2...2).map { (mid + Double($0)) * step }
  }
  private func ticks(_ range: ClosedRange<Date>) -> [Date] {
    let cal = Calendar.current
    let days = cal.dateComponents([.day], from: range.lowerBound, to: range.upperBound).day ?? 1
    let count = days == 7 ? 7 : 4
    return (0..<count).compactMap { i in
      cal.date(
        byAdding: days == 1 ? .hour : .day, value: days == 1 ? i * 6 : i * days / count,
        to: range.lowerBound)
    }
  }
  private func axisLabel(_ date: Date) -> String {
    let span = bounds.upperBound.timeIntervalSince(bounds.lowerBound)
    let f = DateFormatter()
    f.dateFormat =
      span < 90001
      ? "HH:mm"
      : span < 8 * 86400 ? "EE" : span < 100 * 86400 ? "M/d" : span < 370 * 86400 ? "MMM" : "yy/M"
    return f.string(from: date)
  }
  private func plot(_ data: [DisplayReading], _ current: DisplayReading) -> some View {
    let y = scale(data)
    let x = bounds
    return Chart {
      ForEach(data.reversed()) { r in
        LineMark(x: .value("Date", r.date), y: .value(metric.unit, r.value))
          .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
          .foregroundStyle(ink)
        PointMark(x: .value("Date", r.date), y: .value(metric.unit, r.value))
          .symbol {
            Circle().fill(Color(uiColor: .systemBackground)).stroke(ink, lineWidth: 2.4)
              .frame(width: 7, height: 7)
          }
      }
      if selected != nil {
        RuleMark(x: .value("Date", current.date)).foregroundStyle(Color.secondary.opacity(0.6))
        PointMark(x: .value("Date", current.date), y: .value(metric.unit, current.value))
          .foregroundStyle(ink).symbolSize(105)
      }
    }
    .chartXScale(domain: x, range: .plotDimension(padding: 4))
    .chartYScale(domain: y[0]...y[4], range: .plotDimension(padding: 4))
    .chartYAxis {
      AxisMarks(position: .trailing, values: y) { tick in
        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.65)).foregroundStyle(
          Color.secondary.opacity(0.32))
        AxisValueLabel {
          if let n = tick.as(Double.self) {
            Text(n.formatted(.number.precision(.fractionLength(0...6)))).font(
              .caption.weight(.medium))
          }
        }
      }
    }
    .chartXAxis {
      AxisMarks(values: ticks(x)) { tick in
        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.7, dash: [3, 3])).foregroundStyle(
          Color.secondary.opacity(0.42))
        AxisValueLabel(anchor: .topLeading) {
          if let d = tick.as(Date.self) {
            Text(axisLabel(d)).font(.caption.weight(.medium)).padding(.top, 4)
          }
        }
      }
    }
    .chartXSelection(value: $selected)
    .chartGesture { proxy in
      SpatialTapGesture().onEnded { tap in proxy.selectXValue(at: tap.location.x) }
        .simultaneously(
          with: DragGesture(minimumDistance: 8).onChanged { drag in
            if abs(drag.translation.width) >= abs(drag.translation.height) {
              proxy.selectXValue(at: min(max(0, drag.location.x), proxy.plotSize.width))
            }
          })
    }.frame(height: 238)
  }
  func trend(_ readings: [DisplayReading]) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      Picker(tr("时间范围", "時間範圍", "Period"), selection: $period) {
        Text(tr("日", "日", "D")).tag(1)
        Text(tr("周", "週", "W")).tag(7)
        Text(tr("月", "月", "M")).tag(30)
        Text(tr("半年", "半年", "6M")).tag(180)
        Text(tr("年", "年", "Y")).tag(365)
      }.pickerStyle(.segmented).onChange(of: period) { selected = nil }
      if let latest = readings.first {
        let current =
          selected.flatMap { d in
            readings.min { abs($0.date.timeIntervalSince(d)) < abs($1.date.timeIntervalSince(d)) }
          } ?? latest
        let mean = readings.reduce(0.0) { $0 + $1.value / Double(readings.count) }
        let focus = selected != nil || readings.count == 1
        VStack(alignment: .leading, spacing: 2) {
          Text(focus ? tr("数值", "數值", "Value") : tr("平均值", "平均值", "Average")).font(
            .subheadline.weight(.semibold)
          ).foregroundStyle(.secondary)
          Text(
            (focus ? current.value : mean).formatted(
              .number.precision(.fractionLength(0...(focus ? 4 : 3))))
          ).font(.system(.largeTitle, design: .rounded).bold())
            + Text(" " + metric.unit).font(.headline).foregroundColor(.secondary)
          Text(
            focus
              ? current.date.formatted()
              : (bounds.lowerBound..<bounds.upperBound.addingTimeInterval(-1)).formatted(
                date: .abbreviated, time: .omitted)
          ).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
        }
        plot(readings, current)
        Divider()
        HStack {
          Text(tr("最新", "最新", "Latest")).font(.headline)
          Spacer()
          Text(
            latest.value.formatted(.number.precision(.fractionLength(0...4))) + " " + metric.unit
          ).font(.headline).foregroundStyle(ink)
        }
      } else {
        Text(tr("这段时间没有记录", "這段時間沒有記錄", "No records in this period")).foregroundStyle(.secondary)
          .frame(height: 240)
      }
    }.padding(.vertical, 6)
  }
  var body: some View {
    let keys = !pinsCustomized && pins == "weight,HR,FPG" ? [] : pins.components(separatedBy: ",").filter { !$0.isEmpty }
    let hidden = hiddenAutomaticMetrics.components(separatedBy: ",").filter { !$0.isEmpty }
    let pinned = keys.contains(metric.id) || (!rows.isEmpty && !hidden.contains(metric.id))
    List {
      if rows.isEmpty {
        ContentUnavailableView(
          tr("暂无记录", "暫無記錄", "No records"), systemImage: metric.symbol,
          description: Text(tr("轻点「添加数据」开始记录。", "點一下「加入資料」開始記錄。", "Tap Add data to start.")))
      } else {
        Section {
          trend(visible).listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 12, trailing: 16))
            .listRowBackground(Color(uiColor: .systemBackground))
        }
      }
      Button {
        pinsCustomized = true
        pins = (pinned ? keys.filter { $0 != metric.id } : keys + [metric.id]).joined(separator: ",")
        hiddenAutomaticMetrics = (pinned ? hidden.filter { $0 != metric.id } + [metric.id] : hidden.filter { $0 != metric.id }).joined(separator: ",")
      } label: {
        Label(
          pinned ? tr("取消置顶", "取消置頂", "Unpin") : tr("置顶", "置頂", "Pin"),
          systemImage: pinned ? "pin.slash" : "pin")
      }.accessibilityIdentifier("pin")
      if !rows.isEmpty {
        Section(tr("历史记录", "歷史記錄", "History") + " · " + String(rows.count)) {
          ForEach(rows) { r in
            let content = HStack {
              VStack(alignment: .leading, spacing: 4) {
                Text("\(r.raw.formatted()) \(r.unit)").bold()
                Text(r.daily ? r.date.formatted(date: .abbreviated, time: .omitted) : r.date.formatted()).font(.caption).foregroundStyle(.secondary)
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
            if let manual = r.manual {
              Button { edit = manual } label: { content }
                .buttonStyle(.plain).accessibilityIdentifier("reading")
                .swipeActions(allowsFullSwipe: false) {
                  Button(role: .destructive) { pending = manual } label: {
                    Label(tr("删除", "刪除", "Delete"), systemImage: "trash")
                  }
                }
            } else {
              content.accessibilityElement(children: .combine).accessibilityIdentifier("health-reading")
            }
          }
        }
      }
      if failed { Text(tr("删除失败", "刪除失敗", "Delete failed")) }
    }.onChange(of: rows.first?.id) { selected = nil }.navigationTitle(metric.title).toolbar {
      Button(tr("添加数据", "加入資料", "Add data")) { add = metric }.accessibilityIdentifier("add")
    }
    .toolbar(.hidden, for: .tabBar)
    .sheet(item: $edit) { row in Editor(metric: metric, existing: row) }
    .alert(
      tr("删除这条记录？", "刪除此記錄？", "Delete this record?"),
      isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
      presenting: pending
    ) { row in
      Button(tr("删除", "刪除", "Delete"), role: .destructive) {
        db.delete(row)
        do {
          try db.save()
          selected = nil
        } catch {
          db.rollback()
          failed = true
        }
      }
      Button(tr("取消", "取消", "Cancel"), role: .cancel) {}
    } message: { row in
      Text("\(row.raw.formatted()) \(row.unit) · \(row.date.formatted())")
    }
  }
}
