import PDFKit
import SwiftUI
import SwiftData
import UniformTypeIdentifiers

private struct SavedReport: Codable,Identifiable {
  var id=UUID()
  var date=Date()
  var rule:ReportRule
  var fileName:String
  var count:Int
  // Optional preserves decoding older single-file report history.
  var fileNames:[String]? = nil
  var names:[String]{fileNames ?? [fileName]}
  func urls(_ root:URL)->[URL]{names.map{root.appending(path:$0)}}
  func remove(_ root:URL){for url in urls(root){try? FileManager.default.removeItem(at:url)}}
  func renamed(to stem:String,root:URL)throws->SavedReport{
    let newName=stem+"."+rule.format.rawValue
    let old=urls(root)
    let targets=old.indices.map{i in root.appending(path:old.count==1 ? newName:stem+String(format:"-%03d-of-%03d.png",i+1,old.count))}
    var moved:[Int]=[]
    do{for i in old.indices where old[i] != targets[i]{try FileManager.default.moveItem(at:old[i],to:targets[i]);moved.append(i)}}
    catch{for i in moved.reversed(){try? FileManager.default.moveItem(at:targets[i],to:old[i])};throw error}
    var result=self;result.fileName=newName;result.fileNames=targets.count>1 ? targets.map(\.lastPathComponent):nil;return result
  }
}
struct ReportPreset: Codable,Identifiable {
  var id=UUID()
  var name:String
  var rule:ReportRule
}
struct ReportView: View {
  @Environment(\.healthPreferences) private var prefs
  @Query private var rows:[Reading]
  @Query private var custom:[Custom]
  @ObservedObject var health:HealthBridge
  let systemConnected:Bool
  let pins:[String]
  let hiddenSystemMetricIDs:Set<String>
  @State private var recent:[SavedReport]=[]
  @State private var presets:[ReportPreset]=[]
  @State private var selected:ReportRule?
  @State private var active:SavedReport?
  @State private var editPreset:ReportPreset?
  @State private var editingRuleID:UUID?
  @State private var renameReport:SavedReport?
  @State private var renameText=""
  @State private var reportWidth:CGFloat=0
  @Environment(\.dynamicTypeSize) private var reportTypeSize
  // Measure this window, not the physical display; Stage Manager and narrow
  // split-screen windows remain compact and large accessibility text stays linear.
  private var wideReport:Bool {reportWidth>=740 && !reportTypeSize.isAccessibilitySize}
  private var reportColumns:[GridItem] {Array(repeating:GridItem(.flexible(),spacing:12),count:reportWidth>=1100 ? 3 : 2)}
  private var metrics:[Metric] {custom.map(\.metric)+Metric.all.filter{metric in canonicalMetricID(metric.id)==metric.id && !hiddenSystemMetricIDs.contains(metric.id) && (!Metric.componentIDs.contains(metric.id) || rows.contains(where:{$0.key == metric.id}))}}
  private var root:URL {
    #if DEBUG && targetEnvironment(macCatalyst)
    if ProcessInfo.processInfo.arguments.contains("-macUITest") {
      return URL.applicationSupportDirectory.appending(path:"ReportExportsMacUITest",directoryHint:.isDirectory)
    }
    #endif
    #if DEBUG && targetEnvironment(simulator)
    let args=ProcessInfo.processInfo.arguments
    if args.contains("-uiTest") {
      let run=args.firstIndex(of:"-reportUITestRun").flatMap { i in
        args.indices.contains(i+1) ? UUID(uuidString:args[i+1])?.uuidString : nil
      } ?? "default"
      return URL.applicationSupportDirectory.appending(path:"ReportExportsUITest",directoryHint:.isDirectory).appending(path:run,directoryHint:.isDirectory)
    }
    #endif
    return URL.applicationSupportDirectory.appending(path:"ReportExports",directoryHint:.isDirectory)
  }
  private func loc(_ zh:String,_ tw:String,_ en:String,_ ja:String,_ ko:String,_ de:String)->String {
    switch languageTag {case "zh-Hans":zh;case "zh-Hant":tw;case "ja":ja;case "ko":ko;case "de":de;default:localizedEnglish(en)}
  }
  var body:some View {
    NavigationStack {
      List {
        Section(loc("快捷导出","快速匯出","Quick exports","クイック書き出し","빠른 내보내기","Schnellexport")) {
          if wideReport {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:12),count:2),spacing:12){quickReports}
              .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
          } else {quickReports}
        }
        Section(loc("导出格式","匯出格式","Formats","形式","파일 형식","Dateiformate")) {
          if wideReport {
            LazyVGrid(columns:reportColumns,spacing:12){formatReports}
              .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
          } else {formatReports}
        }
        Section(loc("自定义预设","自訂預設","Custom presets","カスタムプリセット","사용자 프리셋","Eigene Vorlagen")) {
          ForEach(presets){preset in
            Button{editingRuleID=nil;selected=preset.rule} label:{reportRow(preset.name,icon:"bookmark",color:.secondary)}
              .buttonStyle(.plain)
              .contextMenu{
                Button{editingRuleID=preset.id;selected=preset.rule}label:{Label(loc("编辑预设","編輯預設","Edit preset","プリセット編集","프리셋 편집","Vorlage bearbeiten"),systemImage:"slider.horizontal.3")}
                Button{editPreset=preset} label:{Label(loc("重命名","重新命名","Rename","名前を変更","이름 변경","Umbenennen"),systemImage:"pencil")}
                Button{var clone=preset;clone.id=UUID();presets.append(clone);savePresets()} label:{Label(loc("复制","複製","Duplicate","複製","복제","Duplizieren"),systemImage:"plus.square.on.square")}
              }
          }.onDelete{presets.remove(atOffsets:$0);savePresets()}
           .onMove{presets.move(fromOffsets:$0,toOffset:$1);savePresets()}
        }
        if !recent.isEmpty {
          Section(loc("最近导出","最近匯出","Recent exports","最近の書き出し","최근 내보내기","Letzte Exporte")){
            ForEach(recent){r in
              Button {active=r} label:{ HStack(spacing:12) {reportIcon(r.rule.format.symbol,color:formatColor(r.rule.format));VStack(alignment:.leading){Text(r.fileName).lineLimit(1);Text(r.date.formatted()).font(.caption).foregroundStyle(.secondary)};Spacer();Text(r.names.count>1 ? String(r.names.count)+" × PNG":String(r.count)).foregroundStyle(.secondary)}.foregroundStyle(.primary)}
                .buttonStyle(.plain)
                .contextMenu{
                  Button{editingRuleID=nil;selected=r.rule}label:{Label(loc("重新生成","重新產生","Regenerate","再生成","다시 생성","Neu erstellen"),systemImage:"arrow.clockwise")}
                  Button{renameText=URL(fileURLWithPath:r.fileName).deletingPathExtension().lastPathComponent;renameReport=r}label:{Label(loc("重命名","重新命名","Rename","名前を変更","이름 변경","Umbenennen"),systemImage:"pencil")}
                }
            }.onDelete{index in for i in index{recent[i].remove(root)};recent.remove(atOffsets:index);saveRecent()}
          }
        }
        Section {} footer:{Text(loc("导出在设备本地完成。报告文件未加密，请谨慎分享。","匯出在裝置本機完成。報告檔案未加密，請謹慎分享。","Exports are generated on-device. Report files are unencrypted; share carefully.","端末内で書き出します。レポートは暗号化されていないため、共有に注意してください。","기기에서 내보냅니다. 보고서는 암호화되지 않으므로 공유에 유의하세요.","Exporte werden lokal erstellt. Berichte sind unverschlüsselt; teilen Sie sie vorsichtig."))}
      }.onGeometryChange(for:Int.self){Int($0.size.width)}action:{reportWidth=CGFloat($0)}
        .navigationTitle(loc("导出","匯出","Export","書き出す","내보내기","Exportieren"))
      .toolbar{EditButton()}
      .sheet(item: Binding(get:{selected.map{RuleItem(rule:$0)}},set:{if $0 == nil{selected=nil;editingRuleID=nil}})){item in
        ReportConfiguration(rule:item.rule,metrics:metrics,rows:rows,health:health,systemConnected:systemConnected,pins:pins,root:root,onGenerated:{report in
          if report.rule.retain {recent.insert(report,at:0);prune()}
        },onPreset:{name,rule in
          if let id=editingRuleID,let i=presets.firstIndex(where:{$0.id==id}) {presets[i].name=name;presets[i].rule=rule}
          else{presets.append(.init(name:name,rule:rule))}
          savePresets()
        },presetName:presets.first(where:{$0.id==editingRuleID})?.name ?? "")
      }
      .sheet(item:$active){r in
        NavigationStack{ReportPreview(report:r,urls:r.urls(root))}
          .onDisappear {if !r.rule.retain {r.remove(root)}}
      }
      .sheet(item:$editPreset){preset in
        NavigationStack {Form{TextField(loc("名称","名稱","Name","名前","이름","Name"),text:Binding(get:{editPreset?.name ?? ""},set:{editPreset?.name=$0})).autocorrectionDisabled()}
          .toolbar{ToolbarItem(placement:.confirmationAction){Button(loc("保存","儲存","Save","保存","저장","Speichern")) {
            if let p=editPreset, !p.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
               let i=presets.firstIndex(where:{$0.id==p.id}){presets[i]=p;savePresets()};editPreset=nil
          }}}
        }
      }
      .sheet(item:$renameReport){r in
        NavigationStack {Form {
          TextField(loc("名称","名稱","Name","名前","이름","Name"),text:$renameText)
          Button(loc("保存","儲存","Save","保存","저장","Speichern")) {
            let clean=renameText.trimmingCharacters(in:.whitespacesAndNewlines)
            guard !clean.isEmpty,clean != ".",clean != "..",!clean.contains("/"),!clean.contains("\\"),let i=recent.firstIndex(where:{$0.id==r.id}) else{return}
            let file=clean+"."+r.rule.format.rawValue
            if file != r.fileName {
              do{recent[i]=try r.renamed(to:clean,root:root);saveRecent()}
              catch{return}
            }
            renameReport=nil
          }
        }.navigationTitle(loc("重命名","重新命名","Rename","名前を変更","이름 변경","Umbenennen"))}
      }
      .onAppear{load()}
    }
  }
  private struct RuleItem:Identifiable {let rule:ReportRule;var id:String{rule.format.rawValue}}
  // Color carries format/category recognition, never the text of an entire row.
  // Dynamic system hues retain contrast in both appearances.
  private func formatColor(_ format:ReportFormat)->Color {
    switch format {
    case .pdf:.red
    case .md:.purple
    case .csv:.green
    case .xlsx:Color(uiColor:UIColor{traits in traits.userInterfaceStyle == .dark ? UIColor(red:0.34,green:0.86,blue:0.55,alpha:1):UIColor(red:0.02,green:0.51,blue:0.26,alpha:1)})
    case .json:.blue
    case .png:.orange
    }
  }
  private func reportIcon(_ icon:String,color:Color)->some View {
    Image(systemName:icon).font(.body.weight(.semibold)).foregroundStyle(color).frame(width:26).accessibilityHidden(true)
  }
  @ViewBuilder private var quickReports:some View {
    quick(loc("就医报告","就醫報告","Medical visit report","受診レポート","진료 보고서","Arztbericht"),"cross.case",.red,.pdf,.sixMonths,"medical")
    quick(loc("AI 分析资料","AI 分析資料","AI analysis notes","AI 分析資料","AI 분석 자료","KI-Analyseunterlagen"),"text.bubble",.indigo,.md,.year,"medical",ai:true)
    quick(loc("年度健康报告","年度健康報告","Annual health report","年間健康レポート","연간 건강 보고서","Jahresgesundheitsbericht"),"calendar",.green,.pdf,.thisYear,"yearly")
    quick(loc("指标对比","指標比較","Metric comparison","指標比較","지표 비교","Messwertvergleich"),"chart.bar.xaxis",.blue,.xlsx,.all,"comparison")
  }
  private var formatReports:some View {
    ForEach(ReportFormat.allCases){format in
      Button {selected=ReportRule(format:format,range:.all)} label:{
        reportRow(format.title,icon:format.symbol,color:formatColor(format))
      }.buttonStyle(.plain).accessibilityIdentifier("export-format-"+format.rawValue)
    }
  }
  @ViewBuilder private func reportRow(_ title:String,icon:String,color:Color)->some View {
    if wideReport {
      VStack(alignment:.leading,spacing:10) {
        Image(systemName:icon).font(.title2.weight(.semibold)).foregroundStyle(color).accessibilityHidden(true)
        Text(title).foregroundColor(Color(uiColor:.label)).font(.headline)
          .lineLimit(2,reservesSpace:true)
          .frame(maxWidth:.infinity,alignment:.leading)
      }.frame(minHeight:85,alignment:.topLeading).padding(16)
        .background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:20,style:.continuous))
        .contentShape(RoundedRectangle(cornerRadius:20,style:.continuous))
    } else {
      HStack(spacing:12){reportIcon(icon,color:color);Text(title).foregroundColor(Color(uiColor:.label));Spacer(minLength:0)}
        .contentShape(Rectangle())
    }
  }
  private func quick(_ title:String,_ icon:String,_ color:Color,_ format:ReportFormat,_ range:ReportRange,_ template:String,ai:Bool=false)->some View {
    Button{selected=ReportRule(format:format,range:range,template:template,aiPrompt:ai)}label:{reportRow(title,icon:icon,color:color)}.buttonStyle(.plain)
  }
  private func load(){
    recent=(try? JSONDecoder().decode([SavedReport].self,from:prefs.data(forKey:"recentReports") ?? Data())) ?? []
    presets=(try? JSONDecoder().decode([ReportPreset].self,from:prefs.data(forKey:"reportPresets") ?? Data())) ?? []
    prune()
  }
  private func saveRecent(){prefs.set(try? JSONEncoder().encode(recent),forKey:"recentReports")}
  private func savePresets(){prefs.set(try? JSONEncoder().encode(presets),forKey:"reportPresets")}
  private func prune() {
    let keep=recent.filter{$0.date > Date().addingTimeInterval(-7*86400) && $0.urls(root).allSatisfy{FileManager.default.fileExists(atPath:$0.path)}}
    let surviving=Array(keep.prefix(10))
    for r in recent where !surviving.contains(where:{$0.id==r.id}){r.remove(root)}
    recent=surviving;saveRecent()
  }
}

private struct ReportConfiguration:View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.healthPreferences) private var prefs
  @State var rule:ReportRule
  let metrics:[Metric]
  let rows:[Reading]
  @ObservedObject var health:HealthBridge
  let systemConnected:Bool
  let pins:[String]
  let root:URL
  let onGenerated:(SavedReport)->Void
  let onPreset:(String,ReportRule)->Void
  @State private var busy=false
  @State private var confirmation=false
  @State private var pendingGenerate=false
  @State private var approvedSystem=false
  @State private var initialized=false
  @State private var preview:SavedReport?
  let presetName:String
  @State private var name=""
  @State private var error=""
  @State private var showError=false
  @State private var job:Task<Void,Never>?
  private func l(_ zh:String,_ tw:String,_ en:String,_ ja:String,_ ko:String,_ de:String)->String {
    switch languageTag{case "zh-Hans":zh;case "zh-Hant":tw;case "ja":ja;case "ko":ko;case "de":de;default:localizedEnglish(en)}
  }
  private var available:[Metric] {
    // Only currently visible metric definitions are supplied to this report
    // configuration. Complete encrypted backups preserve all local records.
    let keys=rule.includeLocal ? Set(rows.map{canonicalMetricID($0.key)}):[]
    return metrics.filter{keys.contains($0.id)||(rule.includeSystem && systemConnected && health.supportedMetricIDs.contains($0.id))}
  }
  private var selected:[Metric] {
    switch rule.scope{
    case "pins":available.filter{pins.contains($0.id)}
    case "manual":available.filter{rule.ids.contains($0.id)}
    case "categories":available.filter{rule.ids.contains($0.categoryKey)}
    default:available
    }
  }
  private var bounds:(Date?,Date){rule.range.bounds(from:rule.from,to:rule.to)}
  private var localCount:Int {guard rule.includeLocal else{return 0};let keys=Set(selected.map(\.id));return rows.filter{keys.contains(canonicalMetricID($0.key)) && $0.date >= (bounds.0 ?? .distantPast) && $0.date < bounds.1}.count}
  private var canGenerate:Bool { !busy && !selected.isEmpty && (localCount > 0 || rule.includeSystem) && !(bounds.0.map{$0 >= bounds.1} ?? false) }
  var body:some View{
    NavigationStack{
      Form{
        if busy {Section{ProgressView(l("正在生成","正在產生","Generating","作成中","생성 중","Wird erstellt"))}}
        if !error.isEmpty {Section{Text(error).foregroundStyle(.red)}}
        dateSection
        scopeSection
        optionsSection
        generateSection
      }.disabled(busy).navigationTitle(rule.format.title)
        .toolbar{
          ToolbarItem(placement:.cancellationAction){
            Button(l("取消","取消","Cancel","キャンセル","취소","Abbrechen")){job?.cancel();dismiss()}.accessibilityIdentifier("close-report-configuration")
          }
          ToolbarItem(placement:.confirmationAction){
            Button(l("导出","匯出","Export","書き出す","내보내기","Exportieren")){requestExport()}
              .accessibilityIdentifier("generate-report").disabled(!canGenerate)
          }
        }
        .sheet(item:$preview){r in
          NavigationStack{ReportPreview(report:r,urls:r.urls(root))}
            .onDisappear {if !r.rule.retain {r.remove(root)}}
        }
        .alert(l("导出系统健康数据？","匯出系統健康資料？","Export Apple Health data?","Appleヘルスケアを書き出しますか？","Apple 건강 데이터를 내보낼까요?","Apple-Health-Daten exportieren?"),isPresented:$confirmation){
          Button(l("取消","取消","Cancel","キャンセル","취소","Abbrechen"),role:.cancel){
            approvedSystem=false
            if !pendingGenerate {rule.includeSystem=false}
            pendingGenerate=false
          }
          Button(l("确认","確認","Confirm","確認","확인","Bestätigen")){
            approvedSystem=true
            if pendingGenerate {pendingGenerate=false;generate()}
          }
        }message:{Text(l("这些敏感信息将写入未加密文件。","這些敏感資訊將寫入未加密檔案。","This sensitive information will be written to an unencrypted file.","機密情報が暗号化されていないファイルに書き込まれます。","민감한 정보가 암호화되지 않은 파일에 기록됩니다.","Sensible Daten werden in eine unverschlüsselte Datei geschrieben."))}
        .onAppear{if !initialized{rule.includeSystem=false;name=presetName;initialized=true}}
        .onDisappear{if busy {job?.cancel()}}
    }.alert(l("无法导出","無法匯出","Unable to export","書き出せません","내보낼 수 없음","Export nicht möglich"),isPresented:$showError){
      Button(l("好","好","OK","OK","확인","OK"),role:.cancel){}
    }message:{Text(error)}
  }
  @ViewBuilder private var dateSection: some View {
        Section(l("时间范围","時間範圍","Date range","期間","날짜 범위","Zeitraum")){
          Picker(l("范围","範圍","Range","期間","범위","Zeitraum"),selection:$rule.range){ForEach(ReportRange.allCases){Text($0.title).tag($0)}}.accessibilityIdentifier("report-range")
          if rule.range == .custom{
            DatePicker(l("开始","開始","From","開始","시작","Von"),selection:$rule.from,displayedComponents:.date)
            DatePicker(l("结束","結束","To","終了","종료","Bis"),selection:$rule.to,displayedComponents:.date)
          }
        }
  }
  private func selectionBinding(_ id:String)->Binding<Bool> {
    Binding(get:{rule.ids.contains(id)},set:{checked in
      if checked { _ = rule.ids.insert(id) } else { _ = rule.ids.remove(id) }
    })
  }
  @ViewBuilder private var scopeSection: some View {
        Section {
          Picker(l("指标","指標","Metrics","指標","지표","Messwerte"),selection:$rule.scope){
            Text(l("全部","全部","All","すべて","전체","Alle")).tag("all")
            Text(l("置顶","置頂","Pinned","ピン留め","고정","Angeheftet")).tag("pins")
            Text(l("手动选择","手動選擇","Select manually","手動選択","직접 선택","Manuell auswählen")).tag("manual")
            Text(l("按分类","依分類","By category","カテゴリ別","카테고리별","Nach Kategorie")).tag("categories")
          }.accessibilityIdentifier("report-scope")
          if rule.scope == "manual" || rule.scope == "categories"{
            NavigationLink(l("选择指标","選擇指標","Choose metrics","指標を選択","지표 선택","Messwerte auswählen")){
              List {
                ForEach(Array(Set(available.map(\.categoryKey))).sorted(),id:\.self){cat in
                  Section(available.first(where:{$0.categoryKey==cat})?.groupTitle ?? cat){
                    if rule.scope == "categories" {
                      Toggle(available.first(where:{$0.categoryKey==cat})?.groupTitle ?? cat,isOn:selectionBinding(cat))
                    } else {
                      ForEach(available.filter{$0.categoryKey==cat}){metric in
                        Toggle(isOn:selectionBinding(metric.id)){MetricTitle(metric:metric)}.accessibilityIdentifier("report-metric-"+metric.id)
                      }
                    }
                  }
                }
              }.navigationTitle(l("选择指标","選擇指標","Choose metrics","指標を選択","지표 선택","Messwerte auswählen"))
            }
          }
          Toggle(l("包含本地记录","包含本機記錄","Include local records","ローカル記録を含める","로컬 기록 포함","Lokale Datensätze einbeziehen"),isOn:$rule.includeLocal)
          if systemConnected{
            Toggle(l("包含系统健康数据","包含系統健康資料","Include Apple Health data","Appleヘルスケアを含める","Apple 건강 데이터 포함","Apple Health einbeziehen"),isOn:$rule.includeSystem)
              .accessibilityIdentifier("report-system-source").onChange(of:rule.includeSystem){_,new in
                approvedSystem=false
                if new{pendingGenerate=false;confirmation=true}
              }
          }
          Toggle(l("包含备注","包含備註","Include notes","メモを含める","메모 포함","Notizen einbeziehen"),isOn:$rule.notes).accessibilityIdentifier("report-notes")
          LabeledContent(l("本地记录","本機記錄","Local records","ローカル記録","로컬 기록","Lokale Datensätze"),value:String(localCount))
          LabeledContent(l("所选指标","所選指標","Selected metrics","選択した指標","선택한 지표","Ausgewählte Messwerte"),value:String(selected.count))
        } header:{Text(l("数据范围","資料範圍","Data scope","データ範囲","데이터 범위","Datenumfang"))} footer:{if HealthBridge.platformSupportsSystemHealth {Text(l("系统数据在生成时查询。无法区分未授权与无数据。","系統資料在產生時查詢。無法區分未授權與無資料。","System records are queried at generation. Missing permissions cannot be distinguished from no data.","生成時にシステム記録を照会します。権限なしとデータなしは区別できません。","생성 시 시스템 기록을 조회합니다. 권한 없음과 데이터 없음을 구분할 수 없습니다.","Systemdaten werden bei Erstellung abgefragt. Fehlende Rechte und fehlende Daten sind nicht unterscheidbar."))}}
  }
  @ViewBuilder private var optionsSection: some View {
        Section(l("报告选项","報告選項","Report options","レポート設定","보고서 옵션","Berichtoptionen")){
          Picker(l("语言","語言","Language","言語","언어","Sprache"),selection:$rule.language){Text(l("跟随系统","跟隨系統","Follow system","システムに従う","시스템 따르기","Systemsprache")).tag("");ForEach(["zh-Hans","zh-Hant","en","ja","ko","de","fr","es","it"],id:\.self){tag in Text(Locale(identifier:tag).localizedString(forIdentifier:tag) ?? tag).tag(tag)}}.accessibilityIdentifier("report-language")
          if [.pdf,.md,.png].contains(rule.format){
            Picker(l("单位","單位","Units","単位","단위","Einheiten"),selection:$rule.units){
              Text(l("原始单位","原始單位","Original","元の単位","원래 단위","Original")).tag("original")
              Text(l("显示单位","顯示單位","Display","表示単位","표시 단위","Anzeige")).tag("display")
              Text(l("标准单位","標準單位","Canonical","標準単位","표준 단위","Standard")).tag("canonical")
            }
          }
          if rule.format == .pdf{
            Picker(l("纸张","紙張","Paper","用紙","용지","Papier"),selection:$rule.paper){Text("A4").tag("A4");Text("Letter").tag("Letter")}
            Picker(l("模板","範本","Template","テンプレート","템플릿","Vorlage"),selection:$rule.template){
              Text(l("就医报告","就醫報告","Medical visit","受診","진료","Arztbesuch")).tag("medical")
              Text(l("年度报告","年度報告","Annual","年間","연간","Jahresbericht")).tag("yearly")
              Text(l("指标对比","指標比較","Comparison","比較","비교","Vergleich")).tag("comparison")
            }
          }
          if rule.format == .md{
            Toggle(l("附加 AI 分析提示","附加 AI 分析提示","Add AI analysis prompt","AI 分析プロンプトを追加","AI 분석 프롬프트 추가","KI-Analysehinweis hinzufügen"),isOn:$rule.aiPrompt)
            if rule.aiPrompt {TextField(l("自定义提示（可选）","自訂提示（選填）","Custom prompt (optional)","カスタムプロンプト（任意）","사용자 프롬프트 (선택)","Eigener Prompt (optional)"),text:$rule.prompt,axis:.vertical)}
          }
          if rule.format == .pdf || rule.format == .png{
            Toggle(l("趋势图","趨勢圖","Trend charts","推移グラフ","추세 차트","Verlaufsdiagramme"),isOn:$rule.trend)
          }
          if rule.format == .pdf{
            Toggle(l("描述统计","描述統計","Descriptive statistics","記述統計","기술 통계","Deskriptive Statistik"),isOn:$rule.statistics)
            Toggle(l("仅总览和趋势","僅總覽與趨勢","Overview & trends only","概要と推移のみ","개요 및 추세만","Nur Übersicht & Verlauf"),isOn:$rule.compact)
          }
          if rule.format == .png{
            Text(l("仅总览和趋势","僅總覽與趨勢","Overview & trends only","概要と推移のみ","개요 및 추세만","Nur Übersicht & Verlauf")).font(.caption).foregroundStyle(.secondary)
            Toggle(l("深色主题","深色主題","Dark theme","ダークテーマ","다크 테마","Dunkles Design"),isOn:$rule.dark)
            Toggle(l("正方形","正方形","Square","正方形","정사각형","Quadratisch"),isOn:$rule.square)
              .accessibilityIdentifier("report-square")
            Text(l("图片将按实际内容和像素尺寸自动分页，全部有记录的指标都会保留。","圖片將依實際內容與像素尺寸自動分頁，全部有記錄的指標都會保留。","Images are split automatically according to content and pixel size. All metrics with records are included.","内容とピクセルサイズに応じて自動的に分割し、記録のあるすべての指標を含めます。","내용과 픽셀 크기에 따라 자동으로 분할하며 기록이 있는 모든 지표를 포함합니다.","Bilder werden nach Inhalt und Pixelgröße automatisch aufgeteilt. Alle Messgrößen mit Daten sind enthalten.")).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("report-pagination-info")
          }
          Toggle(l("保留到最近导出","保留至最近匯出","Keep in recent exports","最近の書き出しに保存","최근 내보내기에 보관","In letzten Exporten behalten"),isOn:$rule.retain)
          if rule.format == .csv || rule.format == .xlsx {
            Toggle(l("宽表（每个指标一列）","寬表（每個指標一欄）","Wide table (per metric)","横長表（指標ごと）","넓은 표 (지표별)","Breite Tabelle (je Messwert)"),isOn:$rule.wide)
            if rule.wide {
              Picker(l("时间对齐","時間對齊","Time alignment","時間の整列","시간 정렬","Zeitausrichtung"),selection:$rule.wideInterval){
                Text(l("原始时间","原始時間","Exact timestamp","元の時刻","원래 시간","Exakter Zeitpunkt")).tag("exact")
                Text(l("按日","按日","Day","日別","일별","Tag")).tag("day")
                Text(l("按周","按週","Week","週別","주별","Woche")).tag("week")
                Text(l("按月","按月","Month","月別","월별","Monat")).tag("month")
              }
              if rule.wideInterval != "exact"{
                Text(l("按期间生成汇总；原始记录使用长表导出。","按期間產生彙總；原始記錄使用長表匯出。","Period summaries are derived; use the long table for original records.","期間別の集計です。原記録は縦長表を使用してください。","기간 집계입니다. 원본 기록은 긴 표로 내보내세요.","Periodenzusammenfassung. Originalwerte im langen Tabellenformat exportieren.")).font(.caption).foregroundStyle(.secondary)
              }
            }
          }
        }
  }
  @ViewBuilder private var generateSection: some View {
        Section {
          TextField(l("预设名称","預設名稱","Preset name","プリセット名","프리셋 이름","Vorlagenname"),text:$name).accessibilityIdentifier("report-preset-name")
          Button(l("保存为预设","儲存為預設","Save as preset","プリセットとして保存","프리셋으로 저장","Als Vorlage sichern")){
            var safe=rule;safe.includeSystem=false;onPreset(name.trimmingCharacters(in:.whitespacesAndNewlines),safe);name=""
          }.accessibilityIdentifier("report-preset-save").disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || busy)
        }footer:{Text(l("报告未加密，仅在本地生成。","報告未加密，僅在本機產生。","Reports are unencrypted and generated locally.","レポートは暗号化されず、端末内で作成されます。","보고서는 암호화되지 않으며 기기에서 생성됩니다.","Berichte sind unverschlüsselt und werden lokal erstellt."))}
  }
  private func requestExport(){
    guard canGenerate else{return}
    if rule.includeSystem && !approvedSystem {pendingGenerate=true;confirmation=true;return}
    generate()
  }
  private func generate(){
    guard canGenerate else{return}
    approvedSystem=false // Each export of system health uses fresh confirmation.
    busy=true;error=""
    let configuration=rule,selection=selected,interval=bounds
    // Extract immutable values on the model actor; neither SwiftData nor the
    // HealthKit store can cross into the detached file generation task.
    let preferred=Dictionary(uniqueKeysWithValues:selection.compactMap{m in prefs.string(forKey:"unit."+m.id).map{(m.id,$0)}})
    let factors=Dictionary(uniqueKeysWithValues:selection.map{($0.id,$0.factors)})
    let definitions=ReportSnapshot.definitions(metrics:selection,rule:configuration)
    let zone=TimeZone.current.identifier
    let selectedKeys=Set(selection.map(\.id))
    let outputRoot=root
    let filename=reportAppName(locale:definitions.locale)+"-"+ISO8601DateFormatter().string(from:Date()).replacingOccurrences(of:":",with:"-")+"-"+UUID().uuidString.prefix(6)+"."+configuration.format.rawValue
    job=Task{@MainActor in
      do{
        await Task.yield()
        let local=try await ReportSnapshot.localMeasurementsAsync(metrics:selection,rows:rows,rule:configuration,start:interval.0,end:interval.1)
        let remote:(rows:[HealthDatum],unavailable:Int)
        do{
          remote=configuration.includeSystem ? try await health.exportHistory(keys:selectedKeys,from:interval.0,to:interval.1) : (rows:[],unavailable:0)
        }catch{
          if Task.isCancelled{throw CancellationError()}
          throw ReportExportError.healthReadFailed
        }
        try Task.checkCancellation()
        let worker=Task.detached(priority:.userInitiated){() throws -> (Int,[String]) in
          try Task.checkCancellation()
          let snapshot=ReportSnapshot.assemble(definitions:definitions,local:local,health:remote.rows,rule:configuration,start:interval.0,end:interval.1,unavailable:remote.unavailable,timezone:zone)
          let renderer=ReportRenderer(snapshot:snapshot,rule:configuration,preferred:preferred,factors:factors)
          try Task.checkCancellation()
          do{
            try FileManager.default.createDirectory(at:outputRoot,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.complete])
            var folder=outputRoot;var resource=URLResourceValues();resource.isExcludedFromBackup=true;try folder.setResourceValues(resource)
          }catch{throw ReportExportError.diskError(error)}
          let target=outputRoot.appending(path:filename)
          let files=try renderer.write(to:target)
          do{try Task.checkCancellation()}
          catch{for file in files{try? FileManager.default.removeItem(at:file)};throw error}
          return (snapshot.measurements.count,files.map(\.lastPathComponent))
        }
        let (count,files)=try await withTaskCancellationHandler(operation:{try await worker.value},onCancel:{worker.cancel()})
        let report=SavedReport(rule:configuration,fileName:filename,count:count,fileNames:files.count>1 ? files:nil)
        if Task.isCancelled {report.remove(outputRoot);throw CancellationError()}
        busy=false
        onGenerated(report)
        preview=report
      }catch is CancellationError{busy=false}
      catch let failure as ReportExportError{busy=false;error=describe(failure);showError=true}
      catch{busy=false;self.error=describe(.failed);showError=true}
    }
  }
  private func describe(_ failure:ReportExportError)->String {
    switch failure {
    case .empty:
      return l("在所选日期、指标和数据来源中没有符合条件的记录。请检查日期范围或选择其他指标。","在所選日期、指標和資料來源中沒有符合條件的記錄。請檢查日期範圍或選擇其他指標。","No records match the chosen dates, metrics and sources. Check the date range or select other metrics.","選択した日付、指標、データソースに該当する記録がありません。期間または指標を確認してください。","선택한 날짜, 지표 및 출처에 해당하는 기록이 없습니다. 기간이나 지표를 확인하세요.","Keine Datensätze passen zu den ausgewählten Daten, Messgrößen und Quellen. Zeitraum oder Messgrößen prüfen.")
    case .healthReadFailed:
      return l("未能读取所选系统健康数据。请检查健康连接和读取权限，或仅导出本地记录。","未能讀取所選系統健康資料。請檢查健康連線和讀取權限，或僅匯出本機記錄。","Unable to read the selected Apple Health data. Check the connection and read permissions, or export local records only.","選択したヘルスケアデータを読み取れません。接続と読み取り権限を確認するか、ローカル記録のみを書き出してください。","선택한 Apple 건강 데이터를 읽을 수 없습니다. 연결 및 읽기 권한을 확인하거나 로컬 기록만 내보내세요.","Die ausgewählten Apple-Health-Daten konnten nicht gelesen werden. Verbindung und Leserechte prüfen oder nur lokale Datensätze exportieren.")
    case .workbookRows(let actual,let limit):
      return ["fr","es","it"].contains(languageTag) ? localizedEnglish(#"The worksheet has \(actual) rows including its header; Excel supports at most \(limit). Narrow the dates or use CSV/JSON."#).replacingOccurrences(of:#"\(actual)"#,with:String(actual)).replacingOccurrences(of:#"\(limit)"#,with:String(limit)) : l("工作表有 \(actual) 行（含表头），Excel 最多支持 \(limit) 行。请缩小日期范围，或使用 CSV/JSON。","工作表有 \(actual) 列（含表頭），Excel 最多支援 \(limit) 列。請縮小日期範圍，或使用 CSV/JSON。","The worksheet has \(actual) rows including its header; Excel supports at most \(limit). Narrow the dates or use CSV/JSON.","シートはヘッダーを含め \(actual) 行で、Excel の上限は \(limit) 行です。期間を短くするか CSV/JSON を使用してください。","워크시트에 헤더 포함 \(actual)행이 있으며 Excel은 최대 \(limit)행입니다. 기간을 줄이거나 CSV/JSON을 사용하세요.","Das Blatt hat \(actual) Zeilen einschließlich Überschrift; Excel unterstützt höchstens \(limit). Zeitraum verkleinern oder CSV/JSON verwenden.")
    case .workbookColumns(let actual,let limit):
      return ["fr","es","it"].contains(languageTag) ? localizedEnglish(#"The worksheet has \(actual) columns; Excel supports at most \(limit). Select fewer metrics, use a long table or CSV/JSON."#).replacingOccurrences(of:#"\(actual)"#,with:String(actual)).replacingOccurrences(of:#"\(limit)"#,with:String(limit)) : l("工作表有 \(actual) 列，Excel 最多支持 \(limit) 列。请减少指标、改用长表或 CSV/JSON。","工作表有 \(actual) 欄，Excel 最多支援 \(limit) 欄。請減少指標、改用長表或 CSV/JSON。","The worksheet has \(actual) columns; Excel supports at most \(limit). Select fewer metrics, use a long table or CSV/JSON.","シートは \(actual) 列で、Excel の上限は \(limit) 列です。指標を減らすか縦長表、CSV/JSON を使用してください。","워크시트에 \(actual)열이 있으며 Excel은 최대 \(limit)열입니다. 지표를 줄이거나 긴 표 또는 CSV/JSON을 사용하세요.","Das Blatt hat \(actual) Spalten; Excel unterstützt höchstens \(limit). Weniger Messgrößen, eine lange Tabelle oder CSV/JSON verwenden.")
    case .workbookCell(let actual,let limit):
      return ["fr","es","it"].contains(languageTag) ? localizedEnglish(#"A cell contains \(actual) characters; Excel supports at most \(limit). Exclude notes or use CSV/JSON."#).replacingOccurrences(of:#"\(actual)"#,with:String(actual)).replacingOccurrences(of:#"\(limit)"#,with:String(limit)) : l("某个单元格包含 \(actual) 个字符，Excel 最多支持 \(limit) 个。请关闭备注导出或改用 CSV/JSON。","某個儲存格包含 \(actual) 個字元，Excel 最多支援 \(limit) 個。請關閉備註匯出或改用 CSV/JSON。","A cell contains \(actual) characters; Excel supports at most \(limit). Exclude notes or use CSV/JSON.","セルに \(actual) 文字あり、Excel の上限は \(limit) 文字です。メモを除外するか CSV/JSON を使用してください。","셀에 \(actual)자가 있으며 Excel은 최대 \(limit)자입니다. 메모를 제외하거나 CSV/JSON을 사용하세요.","Eine Zelle enthält \(actual) Zeichen; Excel unterstützt höchstens \(limit). Notizen ausschließen oder CSV/JSON verwenden.")
    case .workbookZipLimit:
      return l("工作簿超出当前 XLSX 的 4 GB 文件限制。请分段导出，或改用 CSV/JSON。","活頁簿超出目前 XLSX 的 4 GB 檔案限制。請分段匯出，或改用 CSV/JSON。","The workbook exceeds the current XLSX 4 GB file limit. Export in smaller ranges or use CSV/JSON.","ブックが現在の XLSX の4 GB上限を超えています。期間を分けるか CSV/JSON を使用してください。","통합 문서가 현재 XLSX의 4GB 파일 제한을 초과했습니다. 기간을 나누거나 CSV/JSON을 사용하세요.","Die Arbeitsmappe überschreitet die aktuelle XLSX-Dateigrenze von 4 GB. In kleineren Zeiträumen exportieren oder CSV/JSON verwenden.")
    case .storageFull:
      return l("设备可用存储空间不足，未完成导出。请释放空间后重试。","裝置可用儲存空間不足，未完成匯出。請釋放空間後重試。","There is not enough device storage. Export was not completed. Free space and try again.","端末の空き容量が不足し、書き出しが完了しませんでした。空き容量を確保して再試行してください。","기기 저장 공간이 부족하여 내보내기를 완료하지 못했습니다. 공간을 확보하고 다시 시도하세요.","Nicht genügend Gerätespeicher. Export nicht abgeschlossen. Speicher freigeben und erneut versuchen.")
    case .storageWrite:
      return l("无法写入本地导出文件。请确认设备已解锁且存储可用，再重试。","無法寫入本機匯出檔案。請確認裝置已解鎖且儲存可用，再重試。","Could not write the local export file. Make sure the device is unlocked and storage is available, then try again.","ローカル書き出しファイルを書き込めません。端末のロックを解除し、空き容量を確認して再試行してください。","로컬 내보내기 파일을 쓸 수 없습니다. 기기 잠금을 해제하고 저장 공간을 확인한 후 다시 시도하세요.","Die lokale Exportdatei konnte nicht geschrieben werden. Gerät entsperren, Speicher prüfen und erneut versuchen.")
    case .failed:
      return l("报告生成过程中出现错误，未创建完整文件。请重试，或选择另一种导出格式。","報告產生過程中出現錯誤，未建立完整檔案。請重試，或選擇另一種匯出格式。","An error occurred while creating the report. No complete file was created. Try again or choose another format.","レポート作成中にエラーが発生し、完全なファイルは作成されませんでした。再試行するか別の形式を選択してください。","보고서 생성 중 오류가 발생하여 완전한 파일을 만들지 못했습니다. 다시 시도하거나 다른 형식을 선택하세요.","Bei der Berichtserstellung ist ein Fehler aufgetreten. Es wurde keine vollständige Datei erstellt. Erneut versuchen oder ein anderes Format wählen.")
    }
  }

}

private struct ReportPreview: View {
  let report:SavedReport
  let urls:[URL]
  var url:URL{urls[0]}
  @Environment(\.dismiss) private var dismiss
  @State private var save=false
  var body:some View{
    Group {
      switch report.rule.format{
      case .pdf: PDFReportPreview(url:url)
      case .png: PNGSetPreview(urls:urls)
      case .md,.json,.csv: TextReportPreview(url:url)
      case .xlsx: WorkbookPreview(url:url)
      }
    }.navigationTitle(report.rule.format.title).navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement:.cancellationAction){Button(tr("关闭","關閉","Close")){dismiss()}.accessibilityIdentifier("close-report-preview")}
        ToolbarItemGroup(placement:.primaryAction){
          if report.rule.format == .md{Button{UIPasteboard.general.string=try? String(contentsOf:url,encoding:.utf8)}label:{Image(systemName:"doc.on.doc").accessibilityLabel(tr("复制","複製","Copy"))}}
          if report.rule.format == .pdf {
            if UIDevice.current.userInterfaceIdiom == .pad {ReportPadPrintButton(url:url).frame(width:44,height:44)}
            else {Button{let c=UIPrintInteractionController.shared;c.printingItem=url;c.present(animated:true)}label:{Image(systemName:"printer").accessibilityLabel(tr("打印","列印","Print"))}}
          }
          Button{save=true}label:{Image(systemName:"folder").accessibilityLabel(tr("存储文件","儲存檔案","Save file"))}.accessibilityIdentifier("report-save-all")
          ShareLink(items:urls){Image(systemName:"square.and.arrow.up").accessibilityLabel(tr("分享","分享","Share"))}.accessibilityIdentifier("report-share-all")
        }
      }.sheet(isPresented:$save){ReportFilePicker(urls:urls)}
  }
}
// UIKit printing on iPad uses an anchored popover. The toolbar button itself
// supplies that anchor, even when the scene is resized or in Stage Manager.
private struct ReportPadPrintButton:UIViewRepresentable {
  let url:URL
  func makeCoordinator()->Coordinator {Coordinator(url:url)}
  func makeUIView(context:Context)->UIButton {
    let button=UIButton(type:.system)
    button.setImage(UIImage(systemName:"printer"),for:.normal)
    button.accessibilityLabel=tr("打印","列印","Print")
    button.accessibilityIdentifier="report-print"
    button.addTarget(context.coordinator,action:#selector(Coordinator.present(_:)),for:.touchUpInside)
    return button
  }
  func updateUIView(_ button:UIButton,context:Context){context.coordinator.url=url}
  final class Coordinator:NSObject {
    var url:URL
    init(url:URL){self.url=url}
    @objc func present(_ sender:UIButton) {
      let controller=UIPrintInteractionController.shared
      controller.printingItem=url
      controller.present(from:sender.bounds,in:sender,animated:true,completionHandler:nil)
    }
  }
}
private struct PNGSetPreview:View {
  let urls:[URL]
  @State private var index=0
  private var pageLabel:String {
    let i=index+1,n=urls.count
    return switch languageTag {
    case "zh-Hans","zh-Hant":"\(i) / \(n)"
    case "ja":"\(i) / \(n) 枚"
    case "ko":"\(i) / \(n)장"
    case "de":"Bild \(i) von \(n)"
    default:"Image \(i) of \(n)"
    }
  }
  var body:some View {
    VStack(spacing:0){
      if urls.count>1{
        HStack {
          Button{index-=1}label:{Image(systemName:"chevron.left").accessibilityLabel(languageTag=="ja" ? "前の画像":languageTag=="ko" ? "이전 이미지":languageTag=="de" ? "Vorheriges Bild":tr("上一张","上一張","Previous image"))}.disabled(index==0).accessibilityIdentifier("report-png-previous")
          Spacer();Text(pageLabel).accessibilityIdentifier("report-png-page");Spacer()
          Button{index+=1}label:{Image(systemName:"chevron.right").accessibilityLabel(languageTag=="ja" ? "次の画像":languageTag=="ko" ? "다음 이미지":languageTag=="de" ? "Nächstes Bild":tr("下一张","下一張","Next image"))}.disabled(index==urls.count-1).accessibilityIdentifier("report-png-next")
        }.padding().background(.bar)
      }
      PNGPagePreview(url:urls[index]).id(index)
    }
  }
}
private struct PNGPagePreview:View {
  let url:URL
  @State private var image:UIImage?
  @State private var loading=true
  var body:some View {
    Group{
      if let image{ScrollView{Image(uiImage:image).resizable().scaledToFit().padding().accessibilityIdentifier("report-png-image")}}
      else if loading{ProgressView()}
      else{ContentUnavailableView(languageTag=="ja" ? "画像を開けません":languageTag=="ko" ? "이미지를 열 수 없음":languageTag=="de" ? "Bild kann nicht geöffnet werden":tr("无法打开图片","無法開啟圖片","Unable to open image"),systemImage:"photo")}
    }.task(id:url){
      let path=url.path
      let preview=await Task.detached(priority:.userInitiated){UIImage(contentsOfFile:path)}.value
      if !Task.isCancelled{image=preview;loading=false}
    }
  }
}
private struct ReportFilePicker:UIViewControllerRepresentable {
  let urls:[URL]
  @Environment(\.dismiss) private var dismiss
  final class Coordinator:NSObject,UIDocumentPickerDelegate {
    let finished:()->Void
    init(_ finished:@escaping()->Void){self.finished=finished}
    func documentPickerWasCancelled(_ controller:UIDocumentPickerViewController){finished()}
    func documentPicker(_ controller:UIDocumentPickerViewController,didPickDocumentsAt urls:[URL]){finished()}
  }
  func makeCoordinator()->Coordinator{Coordinator{dismiss()}}
  func makeUIViewController(context:Context)->UIDocumentPickerViewController{
    let picker=UIDocumentPickerViewController(forExporting:urls,asCopy:true)
    picker.delegate=context.coordinator;return picker
  }
  func updateUIViewController(_ controller:UIDocumentPickerViewController,context:Context){}
}
private struct TextReportPreview:View {
  let url:URL
  @State private var content=""
  @State private var truncated=false
  @State private var loaded=false
  var body:some View{
    Group{
      if loaded{
        ScrollView{VStack(alignment:.leading){
          if truncated{Text(tr("仅预览前 100,000 个字符，原文件完整。","僅預覽前 100,000 個字元，原檔案完整。","Preview is limited to 100,000 characters; the file is complete.")).font(.caption)}
          Text(content).font(.system(.body,design:.monospaced)).textSelection(.enabled)
        }.frame(maxWidth:.infinity,alignment:.leading).padding()}
      }else{ProgressView()}
    }.task{
      let path=url
      let pair=await Task.detached(priority:.userInitiated){()->(String,Bool) in
        guard let file=try? FileHandle(forReadingFrom:path) else{return("",false)}
        defer{try? file.close()}
        guard let bytes=try? file.read(upToCount:400_000) else{return("",false)}
        let size=(try? path.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? bytes.count
        let text=String(decoding:bytes,as:UTF8.self)
        return(String(text.prefix(100_000)),size>bytes.count || text.count>100_000)
      }.value
      content=pair.0;truncated=pair.1;loaded=true
    }
  }
}
private struct PDFReportPreview:UIViewRepresentable {
  let url:URL
  func makeUIView(context:Context)->PDFView{let v=PDFView();v.autoScales=true;v.document=PDFDocument(url:url);return v}
  func updateUIView(_ view:PDFView,context:Context){}
}

/// Read the actual generated (stored-ZIP) OOXML, independent of Quick Look's
/// asynchronous remote view. Preview bounds never alter the exported workbook.
private struct WorkbookPreview:View {
  let url:URL
  @State private var sheets:[WorkbookSheetPreview]=[]
  @State private var selection=0
  @State private var loaded=false
  private var active:WorkbookSheetPreview? {sheets.indices.contains(selection) ? sheets[selection] : nil}
  var body:some View {
    Group {
      if let sheet=active {
        VStack(alignment:.leading,spacing:10) {
          Picker(tr("工作表","工作表","Worksheet"),selection:$selection) {
            ForEach(sheets.indices,id:\.self){i in Text(sheets[i].name).tag(i)}
          }.pickerStyle(.menu).accessibilityIdentifier("workbook-sheet-picker")
          if sheet.truncated {
            Text(tr("仅预览前 100 行、40 列；导出文件完整。","僅預覽前 100 行、40 欄；匯出檔案完整。","Preview is limited to the first 100 rows and 40 columns; the exported file is complete.")).font(.caption).foregroundStyle(.secondary)
          }
          ScrollView([.horizontal,.vertical]) {
            LazyVStack(alignment:.leading,spacing:0) {
              ForEach(sheet.rows.indices,id:\.self){i in
                HStack(alignment:.top,spacing:0) {
                  ForEach(sheet.rows[i].indices,id:\.self){j in
                    Text(sheet.rows[i][j]).font(i==0 ? .caption.weight(.semibold):.caption)
                      .foregroundStyle(.primary).lineLimit(3)
                      .frame(width:j==1 ? 180:130,alignment:.leading).frame(minHeight:38,alignment:.leading)
                      .padding(.horizontal,8)
                      .background(i==0 ? Color(uiColor:.secondarySystemGroupedBackground) : Color(uiColor:.systemBackground))
                      .overlay(alignment:.trailing){Divider()}
                      .accessibilityIdentifier("workbook-cell-\(i)-\(j)")
                  }
                }.overlay(alignment:.bottom){Divider()}
              }
            }.padding(.bottom,8)
          }.accessibilityIdentifier("workbook-table")
        }.padding(12)
      } else if loaded {
        ContentUnavailableView(tr("无法预览工作簿","無法預覽活頁簿","Workbook preview unavailable"),systemImage:"tablecells",description:Text(tr("可以保存文件并在电子表格应用中打开。","可以儲存檔案並在試算表應用程式中開啟。","Save the file to open it in a spreadsheet app.")))
      } else { ProgressView() }
    }.task {
      if !loaded {
        let path=url
        sheets=await Task.detached(priority:.userInitiated){WorkbookSheetPreview.load(path)}.value
        loaded=true
      }
    }
  }
}
private struct WorkbookSheetPreview:Sendable {
  let name:String
  let rows:[[String]]
  let truncated:Bool
  static func load(_ url:URL)->[Self] {
    guard let data=try? Data(contentsOf:url,options:.mappedIfSafe) else{return []}
    func number(_ pos:Int,_ count:Int)->Int? {
      guard pos>=0,count>=0,pos<=data.count-count else{return nil}
      return (0..<count).reduce(0){a,i in a | (Int(data[pos+i]) << (8*i))}
    }
    var names:[String]=[],parts:[Int:(Data,Bool)]=[:],offset=0
    while number(offset,4)==0x04034b50 {
      guard let flags=number(offset+6,2),let method=number(offset+8,2),let size=number(offset+18,4),let namelen=number(offset+26,2),let extralen=number(offset+28,2),
            method==0,flags & 8 == 0,namelen<=1024 else{return []}
      let nameStart=offset+30,body=nameStart+namelen+extralen
      guard nameStart<=data.count-namelen,body<=data.count,size<=data.count-body else{return []}
      let name=String(data:data[nameStart..<nameStart+namelen],encoding:.utf8) ?? ""
      if name=="xl/workbook.xml" {
        let parser=WorkbookXMLReader();let xml=XMLParser(data:data.subdata(in:body..<body+size));xml.shouldResolveExternalEntities=false;xml.delegate=parser
        if xml.parse(){names=parser.names}
      } else if name.hasPrefix("xl/worksheets/sheet"),name.hasSuffix(".xml"),let index=Int(name.dropFirst("xl/worksheets/sheet".count).dropLast(4)),index>0,index<=32 {
        let maxBytes=2*1024*1024
        let length=min(size,maxBytes)
        parts[index]=(data.subdata(in:body..<body+length),length<size)
      }
      offset=body+size
    }
    return names.enumerated().compactMap {i,name in
      guard let part=parts[i+1] else{return nil}
      let delegate=WorkbookXMLReader();let xml=XMLParser(data:part.0);xml.shouldResolveExternalEntities=false;xml.delegate=delegate
      guard xml.parse() || delegate.truncated || (part.1 && !delegate.rows.isEmpty) else{return nil}
      return Self(name:name,rows:delegate.rows,truncated:delegate.truncated || part.1)
    }
  }
}
private final class WorkbookXMLReader:NSObject,XMLParserDelegate {
  var names:[String]=[],rows:[[String]]=[],row:[String]=[],cell="",inValue=false,truncated=false
  func parser(_ parser:XMLParser,didStartElement element:String,namespaceURI:String?,qualifiedName:String?,attributes:[String:String]) {
    switch element {
    case "sheet": if let name=attributes["name"]{names.append(name)}
    case "row": if rows.count>=100{truncated=true;parser.abortParsing()} else{row=[]}
    case "c":cell=""
    case "v","t":inValue=true
    default:break
    }
  }
  func parser(_ parser:XMLParser,foundCharacters string:String){if inValue && cell.count<4096{cell+=String(string.prefix(4096-cell.count))}}
  func parser(_ parser:XMLParser,didEndElement element:String,namespaceURI:String?,qualifiedName:String?) {
    switch element {
    case "v","t":inValue=false
    case "c":if row.count<40{row.append(cell)}else{truncated=true}
    case "row":if rows.count<100{rows.append(row)}
    default:break
    }
  }
}
