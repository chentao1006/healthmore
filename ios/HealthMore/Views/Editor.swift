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
  @State var text = ""
  @State private var secondText = ""
  private var secondNumber: Double? {
    Double(secondText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: "."))
  }
  @State var unit = ""
  @State private var customIcon:String?=nil
  @State var note = ""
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
            if writesSystem && HealthBridge.requiresInterval(m) {
              DatePicker(String(localized:"Start date"),selection:$startDate)
              DatePicker(String(localized:"End date"),selection:$date)
            } else {
              DatePicker(writesSystem && HealthBridge.durationCategory(m) ? String(localized:"End date"):tr("时间", "時間", "Time"), selection: $date)
            }
            if canonicalMetricID(m.id) == "GLU" {
              Picker(tr("进餐情况", "進餐情況", "Meal context"), selection: $mealContext) {
                ForEach(HealthMealContext.allCases, id: \.self) { context in Text(context.label).tag(context) }
              }.accessibilityIdentifier("meal-context")
            }
          } header: { MetricTitle(metric:m).font(.headline).foregroundStyle(Color(uiColor:.label)).textCase(nil) }
          footer: {if writesSystem {Text(HealthBridge.canRecord(m) ? NativeWriteText.target.text:NativeWriteText.unsupported.text)}}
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
          } header: { HStack(alignment:.top,spacing:2) { primarySectionTitle(tr("指标信息", "指標資訊", "Metric details"));MetricSourceBadge(source:.custom).padding(.top,1) } }
        }
        if let writeError {Text(writeError).foregroundStyle(.red).accessibilityIdentifier("native-write-error")}
        if failed {
          Text(tr("保存失败，请重试", "儲存失敗，請重試", "Could not save. Try again.")).foregroundStyle(.red)
        }
      }.navigationTitle(
        metric == nil
          ? tr("创建指标", "建立指標", "New metric")
          : existing == nil ? tr("添加数据", "加入資料", "Add data") : tr("编辑记录", "編輯記錄", "Edit record")
      )
      .navigationBarTitleDisplayMode(.inline)
      .interactiveDismissDisabled(saving)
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
          Button(tr("取消", "取消", "Cancel")) { dismiss() }.disabled(saving).accessibilityIdentifier("cancel")
        }
        ToolbarItem(placement: .confirmationAction) {
          Button(tr("保存", "儲存", "Save"), action: save).disabled(!valid || saving)
            .accessibilityIdentifier("save")
        }
      }
    }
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
    values[["zh-Hans","zh-Hant","en","ja","ko","de"].firstIndex(of:languageTag) ?? 2]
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
