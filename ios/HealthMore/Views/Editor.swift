import SwiftData
import SwiftUI

struct Editor: View {
  @Environment(\.healthPreferences) var preferences
  let metric: Metric?
  var existing: Reading? = nil
  var health:HealthBridge? = nil
  var reservedNames: Set<String> = []
  @Environment(\.modelContext) var db
  @Environment(\.dismiss) var dismiss
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @ScaledMetric(relativeTo: .largeTitle) private var metricIconSize: CGFloat = 80
  @ScaledMetric(relativeTo: .title) private var metricSymbolSize: CGFloat = 38
  @State var text = ""
  @State private var secondText = ""
  private var secondNumber: Double? {
    Double(secondText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: "."))
  }
  @State var unit = ""
  @State private var customIcon:String?=nil
  @State var note = ""
  @State private var nativeNoteExpanded = false
  @State private var mealContext = HealthMealContext.unspecified
  @State var date = Date()
  @State private var startDate=Date()
  @State private var writeError:String?
  @State private var nativeSaved=false
  private var writesSystem:Bool {existing==nil && metric?.sourceKind == .system}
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
    if writesSystem && (!HealthBridge.canRecord(metric) || (HealthBridge.requiresInterval(metric) && startDate>=date)) {return false}
    if metric.fields != nil {
      guard let secondNumber, metric.accepts(secondNumber,unit) else { return false }
    }
    return metric.accepts(n, unit)
  }
  func save() {
    guard valid, !saving else { return }
    saving = true
    if writesSystem,let m=metric,let n=number {
      Task { @MainActor in
        do {
          guard let health else{throw NativeWriteError.denied}
          try await health.writeSample(metric:m,number:n,secondary:secondNumber,unit:unit,start:startDate,end:date,note:note,meal:mealContext,requestAccess:true)
          preferences.set(unit,forKey:"unit."+m.id)
          if health.values.contains(where:{$0.key==m.id}) {dismiss()}
          else {nativeSaved=true}
        } catch {
          if let error=error as? NativeWriteError {
            switch error {case .denied:writeError=NativeWriteText.denied.text;case .unsupported:writeError=NativeWriteText.unsupported.text;case .invalid:writeError=NativeWriteText.interval.text}
          } else {writeError=NativeWriteText.failed.text}
          saving=false
        }
      }
      return
    }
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
      db.insert(Custom(input, unit.trimmingCharacters(in: .whitespacesAndNewlines),icon:customIcon))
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
  // The metric entry sheet follows Health's native grouped, date-first
  // presentation. Custom-metric creation is a separate navigation form.
  private var recordBackground: Color {
    colorScheme == .dark ? Color(red: 28.0/255, green: 28.0/255, blue: 30.0/255) : Color(uiColor: .systemGroupedBackground)
  }
  private var groupBackground: Color {
    colorScheme == .dark ? Color(red: 44.0/255, green: 44.0/255, blue: 46.0/255) : Color(uiColor: .secondarySystemGroupedBackground)
  }
  private var showsInvalidNumber: Bool {
    guard let metric else { return false }
    return !input.isEmpty && !valid && (metric.fields == nil || !secondText.isEmpty)
  }
  private func recordGroup<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    VStack(spacing: 0, content: content)
      .background(groupBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
  }
  private var rowDivider: some View {
    Divider().padding(.horizontal, 20)
  }
  private var valueLabel: String { tr("数值", "數值", "Value") }
  private var dateLabel: String {
    localizedSix(["日期", "日期", "Date", "日付", "날짜", "Datum"])
  }
  private var mealLabel: String {
    ["zh-Hans":"用餐时间", "zh-Hant":"用餐時間", "ja":"食事の時間", "ko":"식사 시간",
     "de":"Mahlzeitenzeitpunkt", "fr":"Moment du repas", "es":"Momento de la comida",
     "it":"Momento del pasto"][languageTag] ?? "Meal Time"
  }
  private func compactPicker(_ label: String, date: Binding<Date>, components: DatePickerComponents, identifier: String) -> some View {
    DatePicker(label, selection: date, displayedComponents: components)
      .labelsHidden()
      .datePickerStyle(.compact)
      .tint(.primary)
      .accessibilityIdentifier(identifier)
      .fixedSize(horizontal: true, vertical: false)
  }
  private func compactDateRow(_ label: String, date: Binding<Date>, components: DatePickerComponents,
                              identifier: String) -> some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 8) {
        Text(label).foregroundStyle(.secondary)
          .fixedSize(horizontal: true, vertical: false)
        Spacer(minLength: 0)
        compactPicker(label, date: date, components: components, identifier: identifier)
      }
      VStack(alignment: .leading, spacing: 8) {
        Text(label).foregroundStyle(.secondary)
        compactPicker(label, date: date, components: components, identifier: identifier)
          .frame(maxWidth: .infinity, alignment: .trailing)
      }
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 14)
    .frame(minHeight: 68)
  }
  // One compact date-and-time row for ordinary records, regardless of the
  // measurement's value type. Interval records need one row per endpoint.
  @ViewBuilder private func recordDateRows(interval: Bool, endLabel: String) -> some View {
    if interval {
      compactDateRow(String(localized: "Start date"), date: $startDate,
                     components: [.date, .hourAndMinute], identifier: "record-start-date")
      rowDivider
      compactDateRow(String(localized: "End date"), date: $date,
                     components: [.date, .hourAndMinute], identifier: "record-end-date")
    } else {
      compactDateRow(endLabel, date: $date, components: [.date, .hourAndMinute], identifier: "record-date")
    }
  }
  private func valueRow(_ label: String, text: Binding<String>, field: Field, identifier: String) -> some View {
    let fieldView = TextField(label, text: text, prompt: Text(valueLabel))
      .keyboardType(.decimalPad)
      .focused($focus, equals: field)
      .multilineTextAlignment(.trailing)
      .accessibilityIdentifier(identifier)
      .frame(minWidth: 84)
    return Group {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 8) {
          Text(label).foregroundStyle(.primary)
          fieldView
        }
      } else {
        HStack(spacing: 12) {
          Text(label).foregroundStyle(.primary)
          Spacer(minLength: 0)
          fieldView
        }
      }
    }
    .font(.body)
    .padding(.horizontal, 20)
    .padding(.vertical, 16)
    .frame(minHeight: 54)
  }
  private func unitPicker(_ m: Metric) -> some View {
    Picker(tr("单位", "單位", "Unit"), selection: $unit) {
      ForEach(m.factors.keys.sorted(), id: \.self) { token in
        Text(metricDisplayUnit(token, metric: m)).tag(token).accessibilityIdentifier(token)
      }
    }
    .labelsHidden()
    .pickerStyle(.menu)
    .tint(.primary)
    .accessibilityIdentifier("unit")
    .fixedSize(horizontal: true, vertical: false)
  }
  private func unitRow(_ m: Metric) -> some View {
    HStack(spacing: 8) {
      Text(tr("单位", "單位", "Unit")).foregroundStyle(.secondary)
      Spacer(minLength: 0)
      unitPicker(m)
    }
    .font(.body)
    .padding(.horizontal, 20)
    .padding(.vertical, 12)
    .frame(minHeight: 54)
  }
  @ViewBuilder private func fixedUnit(_ m: Metric) -> some View {
    if m.factors.count == 1 && !unit.isEmpty {
      Text(metricDisplayUnit(unit, metric: m)).foregroundStyle(.primary)
    }
  }
  private func scalarValueRow(_ m: Metric) -> some View {
    let entry = TextField(m.title, text: $text, prompt: Text(""))
      .keyboardType(.decimalPad)
      .focused($focus, equals: .primary)
      .multilineTextAlignment(.trailing)
      .accessibilityIdentifier("input")
      .frame(minWidth: 48)
      .layoutPriority(1)
    // The visible label is separate from the value field and gets layout
    // priority, so it stays on the left even after focus and typing.
    let label = Text(m.title)
      .foregroundStyle(.secondary)
      .lineLimit(2)
      .fixedSize(horizontal: false, vertical: true)
      .layoutPriority(2)
      .accessibilityIdentifier("record-value-label")
    return Group {
      if dynamicTypeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 8) {
          label
          HStack(spacing: 8) {
            entry
            if m.factors.count > 1 { unitPicker(m) }
            else { fixedUnit(m) }
          }
        }
      } else {
        HStack(spacing: 8) {
          label
          entry
          if m.factors.count > 1 { unitPicker(m) }
          else { fixedUnit(m) }
        }
      }
    }
    .font(.body)
    .padding(.horizontal, 20)
    .padding(.vertical, 16)
    .frame(minHeight: 54)
  }
  private var mealRow: some View {
    HStack(spacing: 8) {
      Text(mealLabel).foregroundStyle(.secondary)
      Spacer(minLength: 0)
      Picker(mealLabel, selection: $mealContext) {
        ForEach(HealthMealContext.allCases, id: \.self) { context in
          Text(context.label).tag(context)
        }
      }
      .labelsHidden()
      .pickerStyle(.menu)
      .tint(.secondary)
      .accessibilityIdentifier("meal-context")
      .fixedSize(horizontal: true, vertical: false)
    }
    .font(.body)
    .padding(.horizontal, 20)
    .padding(.vertical, 12)
    .frame(minHeight: 54)
  }
  private var notesField: some View {
    TextField(tr("备注（选填）", "備註（選填）", "Notes (optional)"), text: $note, axis: .vertical)
      .lineLimit(2...5)
      .focused($focus, equals: .note)
      .accessibilityIdentifier("note")
      .padding(.horizontal, 20)
      .padding(.vertical, 16)
  }
  private func measurementForm(_ m: Metric) -> some View {
    let fields = m.fieldLabels
    let paired = !fields.isEmpty
    let interval = writesSystem && HealthBridge.requiresInterval(m)
    let endLabel = writesSystem && HealthBridge.durationCategory(m) ? String(localized: "End date") : dateLabel
    let hasMealContext = canonicalMetricID(m.id) == "GLU"
    let displayUnit = metricDisplayUnit(unit, metric: m)
    return ScrollView {
      VStack(spacing: 18) {
        VStack(spacing: 20) {
          Image(systemName: m.symbol)
            .font(.system(size: min(metricSymbolSize, 52), weight: .semibold))
            .foregroundStyle(m.color)
            .frame(width: min(metricIconSize, 112), height: min(metricIconSize, 112))
            .background(colorScheme == .dark ? Color(red: 58.0/255, green: 58.0/255, blue: 60.0/255) : Color(uiColor: .tertiarySystemFill), in: Circle())
            .accessibilityHidden(true)
          Text(m.title)
            .font(.largeTitle.bold())
            .foregroundStyle(.primary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("record-metric-title")
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        // Like Health, paired readings show two separate grouped cards. Single
        // measurements share one card with the date, time, value and context.
        if paired {
          recordGroup {
            recordDateRows(interval: interval, endLabel: endLabel)
          }
          recordGroup {
            valueRow(fields[0], text: $text, field: .primary, identifier: "input")
            if let second = fields.dropFirst().first {
              rowDivider
              valueRow(second, text: $secondText, field: .secondary, identifier: "input-secondary")
            }
            if m.factors.count > 1 {
              rowDivider
              unitRow(m)
            }
            if hasMealContext { rowDivider; mealRow }
          }
        } else {
          recordGroup {
            recordDateRows(interval: interval, endLabel: endLabel)
            rowDivider
            scalarValueRow(m)
            if hasMealContext { rowDivider; mealRow }
          }
        }
        if paired && m.factors.count == 1 && !displayUnit.isEmpty && !writesSystem {
          Text(displayUnit)
            .font(.footnote).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
        }
        if showsInvalidNumber {
          Text(tr("请输入有效数值", "請輸入有效數值", "Enter a valid number"))
            .font(.footnote).foregroundStyle(.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
        }
        if writesSystem && !HealthBridge.canRecord(m) {
          Text(NativeWriteText.unsupported.text).font(.footnote).foregroundStyle(.secondary)
        }
        // HealthKit supports our app-owned note metadata. Keep the existing
        // capability, but leave the native measurement card itself uncluttered.
        if writesSystem {
          if nativeNoteExpanded {
            recordGroup { notesField }
          } else {
            Button {
              nativeNoteExpanded = true
            } label: {
              Label(tr("备注（选填）", "備註（選填）", "Notes (optional)"), systemImage: "plus.circle")
                .font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("add-native-note")
            .padding(.horizontal, 20)
          }
        } else {
          recordGroup { notesField }
        }
        if let writeError {
          Text(writeError).foregroundStyle(.red).accessibilityIdentifier("native-write-error")
        }
        if failed {
          Text(tr("保存失败，请重试", "儲存失敗，請重試", "Could not save. Try again.")).foregroundStyle(.red)
        }
      }
      .padding(.horizontal, 16)
      .padding(.top, paired ? 8 : 18)
      .padding(.bottom, 24)
      .frame(maxWidth: 620)
      .frame(maxWidth: .infinity)
    }
    .background(recordBackground)
    .toolbarBackground(recordBackground, for: .navigationBar)
    .toolbarBackground(.visible, for: .navigationBar)
    .scrollDismissesKeyboard(.interactively)
  }
  private var customMetricForm: some View {
    Form {
      Section {
        TextField(tr("名称", "名稱", "Name"), text: $text)
          .focused($focus, equals: .primary).accessibilityIdentifier("input")
        TextField(tr("单位（选填）", "單位（選填）", "Unit (optional)"), text: $unit)
          .focused($focus, equals: .customUnit).accessibilityIdentifier("customUnit")
        NavigationLink {
          CustomMetricIconPicker(selection:$customIcon)
        } label: {
          HStack {
            Text(CustomMetricIcon.title)
            Spacer()
            Image(systemName:CustomMetricIcon.symbol(customIcon)).font(.title3).foregroundStyle(.indigo)
          }
        }.accessibilityIdentifier("custom-icon-picker")
        if duplicateMetricName {
          Text(tr("该指标已存在，请从浏览中选择。", "該指標已存在，請從瀏覽中選擇。", "This metric already exists. Select it in Browse."))
            .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("duplicate-metric-name")
        }
      } header: {
        HStack(alignment:.top,spacing:2) {
          primarySectionTitle(tr("指标信息", "指標資訊", "Metric details"));MetricSourceBadge(source:.custom).padding(.top,1)
        }
      }
      if failed {
        Text(tr("保存失败，请重试", "儲存失敗，請重試", "Could not save. Try again.")).foregroundStyle(.red)
      }
    }
  }
  var body: some View {
    NavigationStack {
      Group {
        if let m = metric { measurementForm(m) }
        else { customMetricForm }
      }
      .navigationTitle(metric == nil ? tr("创建指标", "建立指標", "New metric") : "")
      .navigationBarTitleDisplayMode(.inline)
      .alert(NativeWriteText.saved.text,isPresented:$nativeSaved) {
        Button("OK"){dismiss()}
      }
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
        if args.contains("-uiTest"), args.contains("-uiRecordPreview") { focusRequested = true }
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
        // Both metric recording and custom metric creation focus the primary field once.
        // The screenshot fixture intentionally opts out above.
        guard !focusRequested else { return }
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled, !focusRequested, focus == nil else { return }
        focusRequested = true
        focus = .primary
      }
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button { dismiss() } label: {
            if metric == nil { Text(tr("取消", "取消", "Cancel")) }
            else { Image(systemName: "xmark").foregroundStyle(.primary) }
          }
          .accessibilityLabel(tr("取消", "取消", "Cancel"))
          .tint(metric == nil ? .accentColor : .primary)
          .disabled(saving).accessibilityIdentifier("cancel")
        }
        ToolbarItem(placement: .confirmationAction) {
          Button(action: save) {
            if metric == nil { Text(tr("保存", "儲存", "Save")) }
            else {
              // An explicit primary foreground prevents the system's toolbar
              // from dimming some glass labels. Give disabled confirmation its
              // own semantic color while retaining the true disabled state.
              Image(systemName: "checkmark")
                .foregroundStyle(valid && !saving ? Color.primary : Color(uiColor: .tertiaryLabel))
            }
          }
          .accessibilityLabel(tr("保存", "儲存", "Save"))
          .tint(metric == nil ? .accentColor : (valid && !saving ? .primary : .secondary))
          .disabled(!valid || saving)
          .accessibilityIdentifier("save")
        }
      }
    }
    .interactiveDismissDisabled(metric != nil || saving)
    .presentationBackground(metric == nil ? Color(uiColor: .systemGroupedBackground) : recordBackground)
  }
}

/// Curated native pictograms use portable semantic identifiers, not platform image names.
enum CustomMetricIcon {
  static let symbols=["default":"star.fill","heart":"heart.fill","drop":"drop.fill","flask":"testtube.2","pills":"pills.fill","leaf":"leaf.fill","bolt":"bolt.fill","moon":"moon.stars.fill","sun":"sun.max.fill","figure":"figure.walk","scale":"scalemass.fill","lungs":"lungs.fill","brain":"brain.head.profile","fork":"fork.knife","water":"water.waves","thermometer":"thermometer.medium","clock":"clock.fill","star":"star.circle.fill"]
  static let words:[String:[String]]=[
    "default":["默认","預設","Default","デフォルト","기본값","Standard"],
    "heart":["爱心","愛心","Heart","ハート","하트","Herz"],
    "drop":["水滴","水滴","Drop","しずく","물방울","Tropfen"],
    "flask":["试管","試管","Test tubes","試験管","시험관","Reagenzgläser"],
    "pills":["药物","藥物","Medication","薬","약","Medikamente"],
    "leaf":["叶子","葉子","Leaf","葉","잎","Blatt"],
    "bolt":["能量","能量","Energy","エネルギー","에너지","Energie"],
    "moon":["月亮","月亮","Moon","月","달","Mond"],
    "sun":["太阳","太陽","Sun","太陽","태양","Sonne"],
    "figure":["步行","步行","Walking","歩行","걷기","Gehen"],
    "scale":["体重秤","體重計","Scale","体重計","체중계","Waage"],
    "lungs":["肺","肺","Lungs","肺","폐","Lunge"],
    "brain":["大脑","大腦","Brain","脳","뇌","Gehirn"],
    "fork":["饮食","飲食","Food","食事","음식","Essen"],
    "water":["水","水","Water","水","물","Wasser"],
    "thermometer":["温度","溫度","Temperature","温度","온도","Temperatur"],
    "clock":["时间","時間","Time","時間","시간","Zeit"],
    "star":["星星","星星","Star","星","별","Stern"]
  ]
  static func localized(_ values:[String])->String {
    localizedSix(values)
  }
  static func titleFor(_ key:String?)->String {localized(words[CustomIconKey.normalized(key) ?? "default"]!)}
  static func symbol(_ key:String?)->String {symbols[CustomIconKey.normalized(key) ?? "default"]!}
  static var title:String {localized(["图标","圖示","Icon","アイコン","아이콘","Symbol"])}
  static var selectTitle:String {localized(["选择图标","選擇圖示","Choose icon","アイコンを選択","아이콘 선택","Symbol auswählen"])}
}

struct CustomMetricIconPicker:View {
  @Binding var selection:String?
  var body:some View {
    ScrollView {
      LazyVGrid(columns:[GridItem(.adaptive(minimum:72),spacing:12)],spacing:12) {
        ForEach(CustomIconKey.keys,id:\.self){key in
          let chosen=(CustomIconKey.normalized(selection) ?? "default")==key
          Button {
            selection=CustomIconKey.normalized(key)
          } label:{
            VStack(spacing:6){
              Image(systemName:CustomMetricIcon.symbol(key)).font(.system(size:26,weight:.medium))
              Text(CustomMetricIcon.titleFor(key)).font(.caption).lineLimit(2).multilineTextAlignment(.center)
            }.foregroundStyle(chosen ? Color.indigo:Color.primary)
              .frame(maxWidth:.infinity,minHeight:70)
              .background(chosen ? Color.indigo.opacity(0.13):Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:12))
              .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(chosen ? Color.indigo:.clear,lineWidth:2))
          }.buttonStyle(.plain)
           .accessibilityLabel(CustomMetricIcon.titleFor(key))
           .accessibilityAddTraits(chosen ? .isSelected:[])
           .accessibilityIdentifier("custom-icon-"+key)
        }
      }.padding()
    }.background(Color(uiColor:.systemGroupedBackground))
      .navigationTitle(CustomMetricIcon.selectTitle).navigationBarTitleDisplayMode(.inline)
  }
}

struct EditCustomMetricIcon:View {
  let custom:Custom
  @Environment(\.modelContext) private var db
  @Environment(\.dismiss) private var dismiss
  @State private var choice:String?
  @State private var failed=false
  init(_ custom:Custom){self.custom=custom;_choice=State(initialValue:custom.icon)}
  var body:some View {
    CustomMetricIconPicker(selection:$choice)
      .toolbar {
        ToolbarItem(placement:.topBarTrailing) {
          Button(tr("保存","儲存","Save")){
            custom.icon=CustomIconKey.normalized(choice)
            do {try db.save();dismiss()}
            catch {db.rollback();failed=true}
          }.accessibilityIdentifier("save-custom-icon")
        }
      }
      .alert(tr("保存失败，请重试","儲存失敗，請重試","Could not save. Try again."),isPresented:$failed){Button("OK"){}}
  }
}
