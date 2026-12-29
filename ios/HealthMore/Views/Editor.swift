import SwiftData
import SwiftUI

struct Editor: View {
  @Environment(\.healthPreferences) var preferences
  let metric: Metric?
  var existing: Reading? = nil
  var reservedNames: Set<String> = []
  @Environment(\.modelContext) var db
  @Environment(\.dismiss) var dismiss
  @State var text = ""
  @State private var secondText = ""
  private var secondNumber: Double? {
    Double(secondText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: "."))
  }
  @State var unit = ""
  @State var note = ""
  @State private var mealContext = HealthMealContext.unspecified
  @State var date = Date()
  @State var failed = false
  @State var saving = false
  private enum Field: Hashable { case primary, secondary, note, customUnit }
  @FocusState private var focus: Field?
  @State private var initialized = false
  @State private var focusRequested = false
  var input: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
  var number: Double? {
    Double(input.replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: "."))
  }
  private var duplicateMetricName: Bool { metric == nil && reservedNames.contains(normalizedMetricName(input)) }
  var valid: Bool {
    guard let metric else { return !input.isEmpty && !duplicateMetricName }
    guard let n = number else { return false }
    if metric.fields != nil {
      guard let secondNumber, metric.accepts(secondNumber,unit) else { return false }
    }
    return metric.accepts(n, unit)
  }
  func save() {
    guard valid, !saving else { return }
    saving = true
    if let m = metric, let n = number, let f = m.factors[unit] {
      if let r = existing {
        r.secondary = secondNumber
        r.raw = n
        r.unit = unit
        r.value = n * f
        r.date = date
        r.note = note
        if canonicalMetricID(m.id) == "GLU" { r.mealContext = mealContext.rawValue }
      } else {
        let row = Reading(m, n, unit, date, note)
        if canonicalMetricID(m.id) == "GLU" { row.mealContext = mealContext.rawValue }
        row.secondary = secondNumber
        db.insert(row)
      }
    } else {
      db.insert(Custom(input, unit.trimmingCharacters(in: .whitespacesAndNewlines)))
    }
    do {
      try db.save()
      if let m = metric { preferences.set(unit, forKey: "unit." + m.id) }
      dismiss()
    } catch {
      db.rollback()
      failed = true
      saving = false
    }
  }
  var body: some View {
    NavigationStack {
      Form {
        if let m = metric {
          Section {
            HStack {
              if let first = m.fieldLabels.first { Text(first) }
              TextField(tr("数值", "數值", "Value"), text: $text).keyboardType(.decimalPad).focused($focus, equals: .primary)
              .font(.title2.bold()).accessibilityIdentifier("input")
              if m.factors.count > 1 {
                Picker(tr("单位", "單位", "Unit"), selection: $unit) {
                  ForEach(m.factors.keys.sorted(), id: \.self) { token in Text(metricDisplayUnit(token, metric: m)).tag(token).accessibilityIdentifier(token) }
                }.labelsHidden().pickerStyle(.menu).accessibilityIdentifier("unit")
              } else {
                Text(metricDisplayUnit(unit, metric: m)).foregroundStyle(.secondary)
              }
            }
            if let second = m.fieldLabels.dropFirst().first {
              HStack {
                Text(second)
                TextField(tr("数值", "數值", "Value"), text: $secondText)
                  .keyboardType(.decimalPad).focused($focus, equals: .secondary)
                  .font(.title2.bold()).accessibilityIdentifier("input-secondary")
                Text(metricDisplayUnit(unit, metric: m)).foregroundStyle(.secondary)
              }
            }
            if !input.isEmpty && !valid && (m.fields == nil || !secondText.isEmpty) {
              Text(tr("请输入有效数值", "請輸入有效數值", "Enter a valid number")).foregroundStyle(.red)
            }
            DatePicker(tr("时间", "時間", "Time"), selection: $date)
            if canonicalMetricID(m.id) == "GLU" {
              Picker(tr("进餐情况", "進餐情況", "Meal context"), selection: $mealContext) {
                ForEach(HealthMealContext.allCases, id: \.self) { context in Text(context.label).tag(context) }
              }.accessibilityIdentifier("meal-context")
            }
          } header: { primarySectionTitle(m.title) }
          Section {
            TextField(tr("备注（选填）", "備註（選填）", "Notes (optional)"), text: $note, axis: .vertical)
              .lineLimit(2...5).focused($focus, equals: .note).accessibilityIdentifier("note")
          }
        } else {
          Section {
            TextField(tr("名称", "名稱", "Name"), text: $text).focused($focus, equals: .primary).accessibilityIdentifier(
              "input")
            TextField(tr("单位（选填）", "單位（選填）", "Unit (optional)"), text: $unit)
              .focused($focus, equals: .customUnit).accessibilityIdentifier("customUnit")
            if duplicateMetricName {
              Text(tr("该指标已存在，请从浏览中选择。", "該指標已存在，請從瀏覽中選擇。", "This metric already exists. Select it in Browse."))
                .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("duplicate-metric-name")
            }
          } header: { primarySectionTitle(tr("指标信息", "指標資訊", "Metric details")) }
        }
        if failed {
          Text(tr("保存失败，请重试", "儲存失敗，請重試", "Could not save. Try again.")).foregroundStyle(.red)
        }
      }.navigationTitle(
        metric == nil
          ? tr("创建指标", "建立指標", "New metric")
          : existing == nil ? tr("添加数据", "加入資料", "Add data") : tr("编辑记录", "編輯記錄", "Edit record")
      )
      .navigationBarTitleDisplayMode(.inline)
      .onAppear {
        // Initialize each presented editor once; never reset a live IME draft on reappearance.
        guard !initialized else { return }
        initialized = true
        if let m = metric {
          let saved = preferences.string(forKey: "unit." + m.id) ?? m.unit
          unit = existing?.unit ?? (m.factors[saved] != nil ? saved : m.unit)
        }
        #if DEBUG && targetEnvironment(simulator)
        let args=ProcessInfo.processInfo.arguments
        if args.contains("-uiTest"),args.contains("-labFixtures"),args.contains("-storeScreenshotFixtures"),
           let flag=args.firstIndex(of:"-storeScreenshotRoute"),args.indices.contains(flag+1),
           args[flag+1]=="quick-record",metric?.id=="UA",existing==nil {
          text="386";date=Calendar.current.date(bySettingHour:8,minute:38,second:0,of:Date()) ?? Date()
          focusRequested=true // Keep the real editor visible, without keyboard obscuration.
        }
        #endif
        if let r = existing {
          text = String(r.raw).replacingOccurrences(
            of: ".", with: Locale.current.decimalSeparator ?? ".")
          secondText = r.secondary.map { String($0).replacingOccurrences(of: ".", with: Locale.current.decimalSeparator ?? ".") } ?? ""
          note = r.note
          date = r.date
          mealContext = effectiveMealContext(for: r.key, explicit: r.mealContext) ?? .unspecified
        }
      }
      .onChange(of: focus) { _, field in
        if field != nil { focusRequested = true }
      }
      .task {
        // Wait until the sheet's transition has begun and native input can become first responder.
        // Do not take focus back from a user who already selected another field.
        guard !focusRequested else { return }
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled, !focusRequested, focus == nil else { return }
        focusRequested = true
        focus = .primary
      }
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(tr("取消", "取消", "Cancel")) { dismiss() }.accessibilityIdentifier("cancel")
        }
        ToolbarItem(placement: .confirmationAction) {
          Button(tr("保存", "儲存", "Save"), action: save).disabled(!valid || saving)
            .accessibilityIdentifier("save")
        }
      }
    }
  }
}
