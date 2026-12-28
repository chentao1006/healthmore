import SwiftData
import SwiftUI

struct Editor: View {
  @Environment(\.healthPreferences) var preferences
  let metric: Metric?
  var existing: Reading? = nil
  @Environment(\.modelContext) var db
  @Environment(\.dismiss) var dismiss
  @State var text = ""
  @State var unit = ""
  @State var note = ""
  @State var date = Date()
  @State var failed = false
  @State var saving = false
  @FocusState var focus: Bool
  var input: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
  var number: Double? {
    Double(input.replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: "."))
  }
  var valid: Bool {
    guard let metric else { return !input.isEmpty }
    guard let n = number, let f = metric.factors[unit] else { return false }
    return (n * f).isFinite
  }
  func save() {
    guard valid, !saving else { return }
    saving = true
    if let m = metric, let n = number, let f = m.factors[unit] {
      if let r = existing {
        r.raw = n
        r.unit = unit
        r.value = n * f
        r.date = date
        r.note = note
      } else {
        db.insert(Reading(m, n, unit, date, note))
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
          Section(m.title) {
            HStack {
              TextField(tr("数值", "數值", "Value"), text: $text).keyboardType(.decimalPad).focused(
                $focus
              )
              .font(.title2.bold()).accessibilityIdentifier("input")
              if m.factors.count > 1 {
                Picker(tr("单位", "單位", "Unit"), selection: $unit) {
                  ForEach(m.factors.keys.sorted(), id: \.self) { Text($0) }
                }.labelsHidden().pickerStyle(.menu).accessibilityIdentifier("unit")
              } else {
                Text(unit).foregroundStyle(.secondary)
              }
            }
            if !input.isEmpty && !valid {
              Text(tr("请输入有效数值", "請輸入有效數值", "Enter a valid number")).foregroundStyle(.red)
            }
            DatePicker(tr("时间", "時間", "Time"), selection: $date)
          }
          Section {
            TextField(tr("备注（选填）", "備註（選填）", "Notes (optional)"), text: $note, axis: .vertical)
              .lineLimit(2...5).accessibilityIdentifier("note")
          }
        } else {
          Section(tr("指标信息", "指標資訊", "Metric details")) {
            TextField(tr("名称", "名稱", "Name"), text: $text).focused($focus).accessibilityIdentifier(
              "input")
            TextField(tr("单位（选填）", "單位（選填）", "Unit (optional)"), text: $unit)
              .accessibilityIdentifier("customUnit")
          }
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
        if let m = metric {
          let saved = preferences.string(forKey: "unit." + m.id) ?? m.unit
          unit = existing?.unit ?? (m.factors[saved] != nil ? saved : m.unit)
        }
        if let r = existing {
          text = String(r.raw).replacingOccurrences(
            of: ".", with: Locale.current.decimalSeparator ?? ".")
          note = r.note
          date = r.date
        }
        focus = true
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
