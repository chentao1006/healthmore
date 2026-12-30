import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct TransferDocument: FileDocument {
  static var readableContentTypes: [UTType] { [.data, .json, .commaSeparatedText, .plainText] }
  var data: Data
  init(_ contents: Data) { data = contents }
  init(configuration: ReadConfiguration) throws {
    data = configuration.file.regularFileContents ?? Data()
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: data)
  }
}

extension Archive {
  @MainActor static func snapshot(_ db: ModelContext, _ prefs: UserDefaults) throws -> Archive {
    let custom = try db.fetch(FetchDescriptor<Custom>())
    let keys = Metric.all.map(\.id) + custom.map(\.key)
    var units = [String: String]()
    for key in keys { units[key] = prefs.string(forKey: "unit." + key) }
    let storedPins = prefs.string(forKey: "pins") ?? ""
    let pins = !prefs.bool(forKey: "pinsCustomized") && storedPins == "weight,HR,FPG" ? "" : storedPins
    var settings = Preferences(
      pins: pins.split(separator: ",").map(String.init),
      recent: prefs.object(forKey: "showRecent") as? Bool ?? true, units: units)
    if let data=prefs.data(forKey:"reportPresets"),let presets=try? JSONDecoder().decode([ReportPreset].self,from:data),!presets.isEmpty {
      settings.reportPresets=presets.map{Archive.ReportPresetArchive(preset:$0)}
    }
    let records = try db.fetch(FetchDescriptor<Reading>(sortBy: [SortDescriptor(\.date)]))
    return Archive(
      custom: custom.map { Definition(id: $0.key, title: $0.title, unit: $0.unit,icon:CustomIconKey.normalized($0.icon)) },
      records: records.map {
        Sample(
          id: $0.id.uuidString.lowercased(), metric: $0.key, raw: $0.raw, unit: $0.unit,
          value: $0.value, base: $0.base,
          time: Int64(($0.date.timeIntervalSince1970 * 1000).rounded()), note: $0.note, mealContext: $0.mealContext, secondary: $0.secondary)
      }, settings: settings)
  }
  @MainActor func preview(_ local: Archive) throws -> Plan {
    try plan(
      local: local,
      catalog: Dictionary(uniqueKeysWithValues: Metric.all.map { ($0.id, $0.factors) }),
      bases: Dictionary(uniqueKeysWithValues: Metric.all.map { ($0.id, $0.unit) }), pairedIDs: Set(Metric.all.filter { $0.fields != nil }.map(\.id)))
  }
  @MainActor func apply(_ db: ModelContext, _ prefs: UserDefaults, expected: Archive, restore: Bool)
    throws -> Plan
  {
    let local = try Self.snapshot(db, prefs)
    guard local == expected else { throw ExchangeError.conflict }
    let plan = try preview(local)
    var metrics = Dictionary(uniqueKeysWithValues: Metric.all.map { ($0.id, $0) })
    for d in local.custom + plan.custom {
      metrics[d.id] = Metric(
        id: d.id, name: [d.title, d.title, d.title], group: ["自定义", "自訂", "Custom"], unit: d.unit,
        factors: [d.unit: 1],icon:CustomIconKey.normalized(d.icon))
    }
    guard !db.hasChanges else { throw ExchangeError.conflict }
    do {
      for d in plan.custom {
        let m = Custom(d.title, d.unit,icon:d.icon)
        m.key = d.id
        db.insert(m)
      }
      for r in plan.records {
        guard let m = metrics[r.metric], let id = UUID(uuidString: r.id) else {
          throw ExchangeError.invalid
        }
        let row = Reading(
          m, r.raw, r.unit, Date(timeIntervalSince1970: Double(r.time) / 1000), r.note)
        row.id = id
        row.mealContext = r.mealContext
        row.secondary = r.secondary
        db.insert(row)
      }
      try db.save()
    } catch {
      db.rollback()
      throw error
    }
    if restore, let s = settings {
      prefs.set(s.pins.joined(separator: ","), forKey: "pins")
      prefs.set(true, forKey: "pinsCustomized")
      prefs.set(s.recent, forKey: "showRecent")
      for (key, unit) in s.units { prefs.set(unit, forKey: "unit." + key) }
      if let presets=s.reportPresets {
        let restored=presets.compactMap{$0.preset()}
        if restored.count==presets.count {
          var existing=(try? JSONDecoder().decode([ReportPreset].self,from:prefs.data(forKey:"reportPresets") ?? Data())) ?? []
          var names=Set(existing.map(\.name))
          for preset in restored where names.insert(preset.name).inserted {existing.append(preset)}
          prefs.set(try? JSONEncoder().encode(existing),forKey:"reportPresets")
        }
      }
    }
    return plan
  }
}

struct TransferView: View {
  @Environment(\.modelContext) private var db
  @Environment(\.healthPreferences) private var prefs
  @State private var kind = FileKind.healthmore
  @State private var exporting = false
  @State private var importing = false
  @State private var document: TransferDocument?
  @State private var password = ""
  @State private var confirm = ""
  @State private var encrypted: Data?
  @State private var pending: Archive?
  @State private var plan: Archive.Plan?
  @State private var snapshot: Archive?
  @State private var restore = false
  @State private var busy = false
  @State private var result = ""
  @State private var scope = ""
  @State private var from = Date()
  @State private var to = Date()
  @State private var filtered = false
  @Query private var custom: [Custom]
  @Query private var rows: [Reading]
  var hiddenSystemMetricIDs: Set<String> = []
  private var metrics: [Metric] { custom.map(\.metric) + Metric.all }
  private var fileType: UTType {
    switch kind {
    case .healthmore: return .data
    case .json: return .json
    case .csv: return .commaSeparatedText
    case .md: return .plainText
    }
  }
  private var exportName:String {
    #if DEBUG && targetEnvironment(simulator)
    let args=ProcessInfo.processInfo.arguments
    if args.contains("-uiTest"),let i=args.firstIndex(of:"-transferUITestRun"),args.indices.contains(i+1),let id=UUID(uuidString:args[i+1]) {
      return "HealthMore-"+id.uuidString+"."+kind.rawValue
    }
    #endif
    return "HealthMore-\(Int(Date().timeIntervalSince1970)).\(kind.rawValue)"
  }
  private var count: Int {
    rows.filter { matches($0.key, $0.date) }.count
  }
  private func matches(_ key: String, _ date: Date) -> Bool {
    // Complete encrypted backup always preserves all local records. Plain
    // scope/count/file follow the same hidden-system metric policy as reports.
    if kind == .healthmore {return true}
    let cal = Calendar.current
    guard !hiddenSystemMetricIDs.contains(canonicalMetricID(key)) else {return false}
    return (scope.isEmpty || canonicalMetricID(key) == scope)
      && (!filtered
        || (date >= cal.startOfDay(for: from)
          && date < cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: to))!))
  }
  var body: some View {
    Form {
      if busy { ProgressView() }
      if let encrypted {
        Section(tr("解锁备份", "解鎖備份", "Unlock backup")) {
          SecureField(tr("备份密码", "備份密碼", "Backup password"), text: $password).accessibilityIdentifier("transfer-unlock-password")
          Button(tr("预览导入", "預覽匯入", "Preview import")) { load(encrypted) }.disabled(
            password.isEmpty).accessibilityIdentifier("transfer-preview-import")
          Button(tr("取消", "取消", "Cancel")) { reset() }
        }
      } else if let plan {
        Section(tr("导入预览", "匯入預覽", "Import preview")) {
          LabeledContent(tr("新增指标", "新增指標", "New metrics"), value: String(plan.custom.count))
          LabeledContent(tr("新增记录", "新增記錄", "New records"), value: String(plan.records.count)).accessibilityIdentifier("transfer-new-records")
          LabeledContent(tr("跳过重复", "略過重複", "Duplicates skipped"), value: String(plan.skipped)).accessibilityIdentifier("transfer-duplicates")
          LabeledContent(
            tr("冲突，保留本机", "衝突，保留本機", "Conflicts kept locally"), value: String(plan.conflicts))
          if plan.settings != nil {
            Toggle(tr("恢复置顶和单位偏好", "還原置頂和單位偏好", "Restore pins and preferences"), isOn: $restore)
          }
          Button(tr("确认合并", "確認合併", "Confirm merge")) { merge() }.disabled(
            plan.records.isEmpty && plan.custom.isEmpty && !restore).accessibilityIdentifier("transfer-confirm-merge")
          Button(tr("取消", "取消", "Cancel")) { reset() }
        }
      } else {
        Section {
          Button {
            result = ""
            password = ""
            confirm = ""
            importing = true
          } label: {
            Label(tr("选择文件导入", "選擇檔案匯入", "Import from file"), systemImage: "square.and.arrow.down")
          }.accessibilityIdentifier("importFile")
        } footer: {
          Text(
            tr(
              "支持健康益备份、JSON 和健康益格式的 CSV。先预览，再合并。", "支援健康益備份、JSON 和健康益格式的 CSV。先預覽再合併。",
              "Preview and merge HealthMore backups, JSON or HealthMore CSV."))
        }
        Section(tr("导出数据", "匯出資料", "Export data")) {
          Picker(tr("文件格式", "檔案格式", "Format"), selection: $kind) {
            Text(tr("加密备份", "加密備份", "Encrypted backup")).tag(FileKind.healthmore)
            Text("JSON").tag(FileKind.json)
            Text("CSV").tag(FileKind.csv)
            Text("Markdown").tag(FileKind.md)
          }.accessibilityIdentifier("format").onChange(of: kind) {
            password = ""
            confirm = ""
            scope = ""
            filtered = false
            result = ""
          }
          if kind == .healthmore {
            SecureField(
              tr("密码（至少 8 个字符）", "密碼（至少 8 個字元）", "Password (8+ characters)"), text: $password).accessibilityIdentifier("transfer-backup-password")
            SecureField(tr("确认密码", "確認密碼", "Confirm password"), text: $confirm).accessibilityIdentifier("transfer-backup-confirm")
            Text(
              tr(
                "包含全部记录、自定义指标和偏好。忘记密码将无法恢复。", "包含全部記錄、自訂指標和偏好。忘記密碼將無法還原。",
                "Includes all records, custom metrics and preferences. Lost passwords cannot be recovered."
              )
            ).font(.footnote).foregroundStyle(.secondary)
          } else {
            Picker(tr("指标", "指標", "Metric"), selection: $scope) {
              Text(tr("全部指标", "全部指標", "All metrics")).tag("")
              ForEach(metrics.filter { !hiddenSystemMetricIDs.contains($0.id) }) { m in Text(m.title).tag(m.id) }
            }
            Toggle(tr("指定日期范围", "指定日期範圍", "Limit dates"), isOn: $filtered)
            if filtered {
              DatePicker(tr("开始", "開始", "From"), selection: $from, displayedComponents: .date)
              DatePicker(tr("结束", "結束", "To"), selection: $to, displayedComponents: .date)
            }
            Text(
              tr(
                "文件未加密，包含健康数据和备注，请妥善保存。", "檔案未加密，包含健康資料和備註，請妥善儲存。",
                "Unencrypted file includes health data and notes. Store it privately.")
            ).font(.footnote).foregroundStyle(.orange)
          }
          LabeledContent(tr("导出记录", "匯出記錄", "Records"), value: String(count))
          Button {
            export()
          } label: {
            Label(tr("导出到文件", "匯出至檔案", "Export to file"), systemImage: "square.and.arrow.up")
          }
          .accessibilityIdentifier("transfer-export")
          .disabled(
            kind == .healthmore
              ? (password.count < 8 || password != confirm)
              : (filtered && Calendar.current.startOfDay(for: from) > to))
        }
      }
    }
    .disabled(busy)
    .navigationTitle(tr("导入与导出", "匯入與匯出", "Import & Export")).navigationBarTitleDisplayMode(.inline)
    .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { response in
      do {
        let url = try response.get()
        busy = true
        Task {
          do {
            let data = try await Task.detached {
              let access = url.startAccessingSecurityScopedResource()
              defer { if access { url.stopAccessingSecurityScopedResource() } }
              let handle = try FileHandle(forReadingFrom: url)
              defer { try? handle.close() }
              var bytes = Data()
              while let chunk = try handle.read(upToCount: 65536), !chunk.isEmpty {
                bytes.append(chunk)
                guard bytes.count <= Archive.limit else { throw ExchangeError.size }
              }
              return bytes
            }.value
            if data.starts(with: Archive.magic) {
              encrypted = data
              busy = false
            } else {
              load(data)
            }
          } catch { fail(error) }
        }
      } catch { fail(error) }
    }
    .fileExporter(
      isPresented: $exporting, document: document, contentType: fileType,
      defaultFilename: exportName
    ) { response in
      document = nil
      do {
        _ = try response.get()
        result = tr("导出完成", "匯出完成", "Export complete")
      } catch { fail(error) }
    }
    .alert(
      tr("导入与导出", "匯入與匯出", "Import & Export"),
      isPresented: Binding(get: { !result.isEmpty }, set: { if !$0 { result = "" } })
    ) {
      Button(tr("好", "好", "OK")) { result = "" }
    } message: {
      Text(result)
    }
  }
  func reset() {
    password = ""
    confirm = ""
    encrypted = nil
    pending = nil
    plan = nil
    snapshot = nil
    restore = false
    busy = false
  }
  func fail(_ error: Error) {
    busy = false
    switch error {
    case ExchangeError.password:
      result = tr("密码错误或文件损坏", "密碼錯誤或檔案損毀", "Wrong password or damaged backup")
    case ExchangeError.size: result = tr("文件超过 64 MiB", "檔案超過 64 MiB", "File exceeds 64 MiB")
    case ExchangeError.conflict:
      result = tr(
        "本地数据已变更或指标冲突，请重新核对。", "本機資料已變更或指標衝突，請重新核對。",
        "Local data changed or metric conflict. Review again.")
    default:
      result = tr(
        "操作失败，请检查文件格式、版本和访问权限。", "操作失敗，請檢查檔案格式、版本和權限。",
        "Failed. Check format, version and file access.")
    }
  }
  func export() {
    busy = true
    do {
      var data = try Archive.snapshot(db, prefs)
      let omitsHiddenRecords=data.records.contains{hiddenSystemMetricIDs.contains(canonicalMetricID($0.metric))}
      if kind != .healthmore && (!scope.isEmpty || filtered || omitsHiddenRecords) {
        data.settings = nil
        data.custom.removeAll { !scope.isEmpty && $0.id != scope }
        data.records.removeAll {
          !matches($0.metric, Date(timeIntervalSince1970: Double($0.time) / 1000))
        }
      }
      let labels = Dictionary(uniqueKeysWithValues: metrics.map { ($0.id, $0.title) })
      let key = password
      let format = kind
      let archive = data
      Task {
        do {
          let bytes = try await Task.detached {
            try archive.encode(format, password: key, names: labels)
          }.value
          document = TransferDocument(bytes)
          password = ""
          confirm = ""
          busy = false
          exporting = true
        } catch { fail(error) }
      }
    } catch { fail(error) }
  }
  func load(_ bytes: Data) {
    busy = true
    let key = password
    Task {
      do {
        let archive = try await Task.detached { try Archive.decode(bytes, password: key) }.value
        let local = try Archive.snapshot(db, prefs)
        let checked = try archive.preview(local)
        pending = archive
        snapshot = local
        plan = checked
        restore = local.records.isEmpty && local.custom.isEmpty && checked.settings != nil
        password = ""
        encrypted = nil
        busy = false
      } catch { fail(error) }
    }
  }
  func merge() {
    guard let pending, let snapshot else { return }
    do {
      let imported = try pending.apply(db, prefs, expected: snapshot, restore: restore)
      reset()
      result = importedSummary(imported.records.count, imported.custom.count)
    } catch {
      reset()
      fail(error)
    }
  }
}

extension Archive.ReportPresetArchive {
  private static func dateFormatter()->DateFormatter {
    let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.calendar=Calendar(identifier:.gregorian);f.timeZone = .current;f.dateFormat="yyyy-MM-dd";f.isLenient=false;return f
  }
  init(preset:ReportPreset) {
    let r=preset.rule;let f=Self.dateFormatter()
    self.init(name:preset.name,config:.init(format:r.format.rawValue,range:r.range.rawValue,scope:r.scope,ids:r.ids.sorted(),from:f.string(from:r.from),to:f.string(from:r.to),includeSystem:r.includeSystem,notes:r.notes,language:r.language,units:r.units,template:r.template,aiPrompt:r.aiPrompt,wide:r.wide,local:r.includeLocal,prompt:r.prompt,statistics:r.statistics,trend:r.trend,dark:r.dark,square:r.square,compact:r.compact,retain:r.retain,paper:r.paper,wideInterval:r.wideInterval))
  }
  func preset()->ReportPreset? {
    let f=Self.dateFormatter()
    guard valid(),let format=ReportFormat(rawValue:config.format),let range=ReportRange(rawValue:config.range),
          let from=f.date(from:config.from),let to=f.date(from:config.to),f.string(from:from)==config.from,f.string(from:to)==config.to else{return nil}
    return ReportPreset(name:name,rule:.init(format:format,range:range,scope:config.scope,ids:Set(config.ids),from:from,to:to,includeSystem:false,includeLocal:config.local ?? true,notes:config.notes,language:config.language,units:config.units,template:config.template,aiPrompt:config.aiPrompt,wide:config.wide,prompt:config.prompt ?? "",statistics:config.statistics ?? true,trend:config.trend ?? true,dark:config.dark ?? false,square:config.square ?? false,compact:config.compact ?? false,retain:config.retain ?? true,paper:config.paper ?? "A4",wideInterval:config.wideInterval ?? "exact"))
  }
}
