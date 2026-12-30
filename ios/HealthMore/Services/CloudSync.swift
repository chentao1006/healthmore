#if HEALTHMORE_ICLOUD_SYNC
import CloudKit
import CryptoKit
import SwiftData
import SwiftUI
import UIKit

/// Explicit private CloudKit transport. No SwiftData mirroring: the source filter
/// is applied before a payload is ever created, and the widget has no capability.
@MainActor private final class PrivateCloudStore {
  static let containerID = "iCloud.com.ct106.healthmore"
  let container = CKContainer(identifier: containerID)
  let zoneID: CKRecordZone.ID
  init(zoneName:String="SupplementalRecordsV1") {zoneID = CKRecordZone.ID(zoneName:zoneName,ownerName:CKCurrentUserDefaultName)}
  var database: CKDatabase { container.privateCloudDatabase }
  static let recordType = "SupplementalEntryV1", field = "envelopeV1"
  func account() async throws -> String {
    guard try await container.accountStatus() == .available else { throw CloudSyncIssue.unavailable }
    let id = try await container.userRecordID().recordName
    return SHA256.hash(data: Data(id.utf8)).map { String(format: "%02x", $0) }.joined()
  }
  func fetch(allowCreate: Bool, check: () throws -> Void) async throws -> [String: (CloudSyncEntry, CKRecord)] {
    try check()
    do { _ = try await database.recordZone(for: zoneID) }
    catch let error as CKError where error.code == .zoneNotFound {
      // A missing zone after a successful synchronization might indicate a user
      // purge or encryption-key reset. Do not create it and re-upload history.
      guard allowCreate, error.userInfo[CKErrorUserDidResetEncryptedDataKey] == nil else { throw CloudSyncIssue.missingCloud }
      try check()
      let result = try await database.modifyRecordZones(saving: [CKRecordZone(zoneID: zoneID)], deleting: [])
      guard let saved = result.saveResults[zoneID] else { throw CloudSyncIssue.unavailable }
      _ = try saved.get()
    }
    var result: [String: (CloudSyncEntry, CKRecord)] = [:]
    var token: CKServerChangeToken?
    repeat {
      try check()
      let page = try await database.recordZoneChanges(inZoneWith: zoneID, since: token, desiredKeys: [Self.field], resultsLimit: 200)
      for (id, change) in page.modificationResultsByID {
        let record = try change.get().record
        guard record.recordType == Self.recordType, let data = record.encryptedValues[Self.field] as? Data else { throw CloudSyncIssue.invalid }
        let entry = try JSONDecoder().decode(CloudSyncEntry.self, from: data).checked()
        result[id.recordName] = (entry, record)
      }
      for deletion in page.deletions { result.removeValue(forKey: deletion.recordID.recordName) }
      token = page.changeToken
      if !page.moreComing { return result }
    } while true
  }
  func push(_ entries: [String: CloudSyncEntry], old: [String: (CloudSyncEntry, CKRecord)], account expected: String, check: () throws -> Void) async throws {
    let encoder = JSONEncoder()
    let keys = entries.keys.sorted()
    var batches:[[String]]=[]
    var batch:[String]=[], bytes=0
    for key in keys {
      let size=try encoder.encode(entries[key]!).count
      if !batch.isEmpty && (batch.count>=100 || bytes+size>1_000_000) {batches.append(batch);batch=[];bytes=0}
      batch.append(key);bytes += size
    }
    if !batch.isEmpty {batches.append(batch)}
    // Each chunk is atomic and conditional on the fetched record change tags.
    // Re-running after a failed chunk is idempotent; successful records match.
    for batch in batches {
      try check()
      guard try await account() == expected else { throw CloudSyncIssue.accountChanged }
      try check()
      let records = try batch.map { key -> CKRecord in
        let record = old[key]?.1 ?? CKRecord(recordType: Self.recordType, recordID: .init(recordName: key, zoneID: zoneID))
        record.encryptedValues[Self.field] = try encoder.encode(entries[key]!) as NSData
        return record
      }
      let result = try await database.modifyRecords(saving: records, deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: true)
      for record in records {
        guard let saved = result.saveResults[record.recordID] else { throw CloudSyncIssue.unavailable }
        _ = try saved.get()
      }
    }
  }
}

/// Account-bound metadata only; never put health values into UserDefaults or
/// print payloads. An atomic device-protected file survives offline edits.
private struct CloudSyncLedger: Codable {
  var account: String
  var fingerprints: [String: String] = [:]
  var lastSuccess: Date?
  var preferenceFingerprints:[String:String]?
  static func url() throws -> URL {
    let folder = URL.applicationSupportDirectory.appending(path:"PrivateSync",directoryHint:.isDirectory)
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.complete])
    var directory=folder; var values=URLResourceValues(); values.isExcludedFromBackup=true;try directory.setResourceValues(values)
    return folder.appending(path:"state-v1.json")
  }
  static func load() throws -> Self? {
    let path=try url()
    guard FileManager.default.fileExists(atPath:path.path) else{return nil}
    return try JSONDecoder().decode(Self.self,from:Data(contentsOf:path))
  }
  func save() throws { try JSONEncoder().encode(self).write(to:Self.url(),options:[.atomic,.completeFileProtection]) }
}

@MainActor enum CloudSyncLocal {
  static let builtIn = Dictionary(uniqueKeysWithValues: Metric.all.filter { $0.sourceKind == .supplement && canonicalMetricID($0.id) == $0.id }.map { ($0.id, $0) })
  static func key(_ prefix: String, _ id: String) throws -> String {
    guard let uuid=UUID(uuidString:id) else { throw CloudSyncIssue.invalid }
    return prefix + uuid.uuidString.lowercased()
  }
  static func snapshot(_ db: ModelContext) throws -> [String: CloudSyncEntry] {
    let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
    let custom=try db.fetch(FetchDescriptor<Custom>())
    let ids=Set(custom.map(\.key))
    var result:[String:CloudSyncEntry]=[:]
    for d in custom {
      let value=Archive.Definition(id:d.key,title:d.title,unit:d.unit,icon:CustomIconKey.normalized(d.icon))
      let k=try key("m-",d.key)
      guard result[k]==nil else{throw CloudSyncIssue.invalid}
      result[k]=try CloudSyncEntry(encoder.encode(value)).checked()
    }
    for r in try db.fetch(FetchDescriptor<Reading>()) where ids.contains(r.key) || builtIn[r.key] != nil {
      // Legacy locally stored system metrics, HealthKit caches, reports, and
      // permissions/preferences are deliberately outside this data set.
      let timestamp=r.date.timeIntervalSince1970*1000
      guard timestamp.isFinite, timestamp >= -62_135_596_800_000, timestamp <= 253_402_300_799_999 else{throw CloudSyncIssue.invalid}
      let value=Archive.Sample(id:r.id.uuidString.lowercased(),metric:r.key,raw:r.raw,unit:r.unit,value:r.value,base:r.base,time:Int64(timestamp.rounded()),note:r.note,mealContext:r.mealContext,secondary:r.secondary)
      let k=try key("r-",value.id)
      guard result[k]==nil else{throw CloudSyncIssue.invalid}
      result[k]=try CloudSyncEntry(encoder.encode(value)).checked()
    }
    return result
  }
  static func archive(_ entries:[String:CloudSyncEntry]) throws -> Archive {
    var defs:[Archive.Definition]=[], rows:[Archive.Sample]=[]
    let decoder=JSONDecoder()
    for (k,v) in entries.sorted(by:{$0.key<$1.key}) {
      _=try v.checked()
      guard k.hasPrefix("m-") || k.hasPrefix("r-"), try key(String(k.prefix(2)),String(k.dropFirst(2)))==k else{throw CloudSyncIssue.invalid}
      guard let p=v.payload else{continue}
      if k.hasPrefix("m-") {
        let d=try decoder.decode(Archive.Definition.self,from:p)
        guard try key("m-",d.id)==k, !d.unit.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{throw CloudSyncIssue.invalid}
        defs.append(d)
      } else {
        let r=try decoder.decode(Archive.Sample.self,from:p)
        guard try key("r-",r.id)==k, r.secondary==nil, r.mealContext==nil else{throw CloudSyncIssue.invalid}
        rows.append(r)
      }
    }
    let ids=Set(defs.map(\.id))
    guard ids.count==defs.count, rows.allSatisfy({builtIn[$0.metric] != nil || ids.contains($0.metric)}) else{throw CloudSyncIssue.invalid}
    let a=Archive(custom:defs,records:rows)
    let validation=try a.plan(local:Archive(custom:[],records:[]),catalog:builtIn.mapValues(\.factors),bases:builtIn.mapValues(\.unit))
    guard validation.records.count==rows.count, validation.custom.count==defs.count else{throw CloudSyncIssue.invalid}
    return a
  }
  /// Apply all incoming edits and removals in one local transaction, after a
  /// second snapshot comparison. Never touch a historical system reading.
  static func apply(_ entries:[String:CloudSyncEntry], expected:[String:CloudSyncEntry], db:ModelContext) throws {
    let a=try archive(entries)
    guard !db.hasChanges, try snapshot(db)==expected else{throw CloudSyncIssue.changedDuringSync}
    if entries.filter({$0.value.payload != nil}) == expected {return}
    let custom=try db.fetch(FetchDescriptor<Custom>()), rows=try db.fetch(FetchDescriptor<Reading>())
    var byMetric=builtIn
    var existing=Dictionary(uniqueKeysWithValues:custom.map{($0.key,$0)})
    let localRows=Dictionary(uniqueKeysWithValues:rows.map{($0.id,$0)})
    let newIDs=Set(a.custom.map(\.id))
    // A collision with a non-syncable local record cannot be overwritten.
    for r in a.records {
      guard let id=UUID(uuidString:r.id) else{throw CloudSyncIssue.invalid}
      let recordKey=try key("r-",r.id)
      if localRows[id] != nil && expected[recordKey] == nil {throw CloudSyncIssue.invalid}
    }
    do {
      for d in a.custom {
        let def:Custom
        if let found=existing.removeValue(forKey:d.id){def=found;if def.title != d.title {def.title=d.title};if def.unit != d.unit {def.unit=d.unit};if def.icon != CustomIconKey.normalized(d.icon) {def.icon=CustomIconKey.normalized(d.icon)}}
        else{def=Custom(d.title,d.unit,icon:d.icon);def.key=d.id;db.insert(def)}
        byMetric[d.id]=def.metric
      }
      let incomingIDs=Set(a.records.compactMap{UUID(uuidString:$0.id)})
      for r in rows where (try? key("r-",r.id.uuidString)).map({expected[$0] != nil}) == true && !incomingIDs.contains(r.id) {db.delete(r)}
      for r in a.records {
        guard let m=byMetric[r.metric],let id=UUID(uuidString:r.id) else{throw CloudSyncIssue.invalid}
        let k=try key("r-",r.id)
        if entries[k]==expected[k] {continue}
        let date=Date(timeIntervalSince1970:Double(r.time)/1000)
        if let found=localRows[id] {found.key=r.metric;found.raw=r.raw;found.value=r.value;found.unit=r.unit;found.base=r.base;found.note=r.note;found.date=date;found.mealContext=nil;found.secondary=nil}
        else {let added=Reading(m,r.raw,r.unit,date,r.note);added.id=id;added.value=r.value;db.insert(added)}
      }
      for d in existing.values where !newIDs.contains(d.key) {db.delete(d)}
      try db.save()
    } catch {db.rollback();throw error}
  }
}

/// Explicitly allowlisted portable preferences; no device permissions, auth,
/// notification scheduling, health records, reports, or other defaults.
@MainActor enum CloudSyncPreferences {
  struct Value:Codable,Equatable {let key:String;var list:[String]?=nil;var text:String?=nil;var number:Int?=nil}
  static let changed=Notification.Name("HealthMoreCloudPreferencesApplied")
  private static let metrics=Dictionary(Metric.all.map{($0.id,$0)},uniquingKeysWith:{first,_ in first})
  static func recordName(_ key:String)->String {
    if key=="pins" || key=="quickRecordIDs" || key=="detailPeriod" {return "p-"+key}
    return "p-unit-"+SHA256.hash(data:Data(key.utf8)).map{String(format:"%02x",$0)}.joined()
  }
  private static func ids(_ raw:String)->[String] {
    var seen=Set<String>()
    return raw.split(separator:",").map{canonicalMetricID(String($0))}.filter{!$0.isEmpty && seen.insert($0).inserted}
  }
  private static func validID(_ id:String)->Bool {
    // Unknown future built-ins and deleted custom UUIDs can remain pinned, but
    // the UI's own catalog and permission filtering still determine visibility.
    !id.isEmpty && id.utf8.count<=180 && !id.contains(",") && !id.unicodeScalars.contains(where:{CharacterSet.controlCharacters.contains($0)})
  }
  private static func valid(_ value:Value)->Bool {
    switch value.key {
    case "pins","quickRecordIDs":
      guard let list=value.list,value.text==nil,value.number==nil,list.count<=2000 else{return false}
      return Set(list).count==list.count && list.allSatisfy(validID)
    case "detailPeriod":return value.list==nil && value.text==nil && [1,7,30,180,365].contains(value.number ?? -1)
    default:
      guard value.key.hasPrefix("unit."),value.list==nil,value.number==nil,let text=value.text,!text.isEmpty,text.utf8.count<=128 else{return false}
      let id=String(value.key.dropFirst(5))
      guard validID(id) else{return false}
      if let m=metrics[id] {return m.factors[text] != nil}
      return UUID(uuidString:id) != nil
    }
  }
  static func snapshot(_ prefs:UserDefaults) throws->[String:CloudSyncEntry] {
    var result:[String:CloudSyncEntry]=[:]
    let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
    func add(_ value:Value)throws {
      guard valid(value) else{return}
      result[recordName(value.key)]=try CloudSyncEntry(encoder.encode(value)).checked()
    }
    let raw=prefs.string(forKey:"pins") ?? ""
    if prefs.bool(forKey:"pinsCustomized") || (!raw.isEmpty && raw != "weight,HR,FPG") {
      try add(Value(key:"pins",list:ids(raw)))
    }
    let quick=ids(prefs.string(forKey:"quickRecordIDs") ?? "")
    if !quick.isEmpty {try add(Value(key:"quickRecordIDs",list:quick))}
    let period=prefs.integer(forKey:"detailPeriod")
    if period != 0 && period != 30 {try add(Value(key:"detailPeriod",number:period))}
    for (key,value) in prefs.dictionaryRepresentation() where key.hasPrefix("unit.") {
      guard let unit=value as? String else{continue}
      let id=String(key.dropFirst(5))
      if let metric=metrics[id],metric.unit==unit {continue}
      try add(Value(key:key,text:unit))
    }
    return result
  }
  static func validate(_ entries:[String:CloudSyncEntry])throws->[String:Value] {
    var result:[String:Value]=[:]
    for (id,entry) in entries {
      _=try entry.checked()
      guard id.hasPrefix("p-") else{throw CloudSyncIssue.invalid}
      guard let data=entry.payload else{continue}
      let value=try JSONDecoder().decode(Value.self,from:data)
      guard valid(value),recordName(value.key)==id else{throw CloudSyncIssue.invalid}
      result[id]=value
    }
    return result
  }
  static func apply(_ entries:[String:CloudSyncEntry],expected:[String:CloudSyncEntry],prefs:UserDefaults)throws {
    let remote=try validate(entries),local=try validate(expected)
    guard try snapshot(prefs)==expected else{throw CloudSyncIssue.changedDuringSync}
    if entries.filter({$0.value.payload != nil})==expected {return}
    // A missing remote key is not a deletion. Only a settled tombstone clears
    // a previously synced value, so an empty fresh device cannot erase pins.
    for (id,old) in local where entries[id]?.payload==nil && entries[id] != nil {
      if old.key=="pins" {prefs.removeObject(forKey:"pins");prefs.removeObject(forKey:"pinsCustomized")}
      else {prefs.removeObject(forKey:old.key)}
    }
    for (id,value) in remote where entries[id] != expected[id] {
      if let list=value.list {prefs.set(list.joined(separator:","),forKey:value.key);if value.key=="pins"{prefs.set(true,forKey:"pinsCustomized")}}
      else if let number=value.number {prefs.set(number,forKey:value.key)}
      else if let text=value.text {prefs.set(text,forKey:value.key)}
    }
    NotificationCenter.default.post(name:changed,object:prefs)
  }
}

private enum SyncCopy {
  case title, explanation, enable, cancel, now, ready, off, syncing, success, failed, conflicts, device, cloud, account, missing, unavailable, confirm, noSyncTest, statusLabel, lastSync, resolve, failureStatus, serverRejected
  var text:String {
    let values:[String]
    switch self {
    case .failureStatus:values=["同步失败","同步失敗","Sync failed","同期失敗","동기화 실패","Synchronisierung fehlgeschlagen"]
    case .serverRejected:values=["iCloud 服务暂时拒绝请求（错误 15）。本机记录安全保留，下次进入应用时重试。","iCloud 服務暫時拒絕請求（錯誤 15）。本機記錄安全保留，下次進入 App 時重試。","iCloud rejected the request (error 15). Local records are safe; sync will retry when you return to the app.","iCloud がリクエストを拒否しました（エラー15）。端末の記録は保持されています。しばらくして再試行してください。","iCloud에서 요청을 거부했습니다(오류 15). 기기 기록은 안전하며 나중에 다시 시도할 수 있습니다.","iCloud hat die Anfrage abgelehnt (Fehler 15). Lokale Einträge bleiben erhalten; bitte später erneut versuchen."]
    case .statusLabel:values=["同步状态","同步狀態","Sync Status","同期状況","동기화 상태","Synchronisierungsstatus"]
    case .lastSync:values=["上次同步","上次同步","Last Sync","最終同期","마지막 동기화","Letzte Synchronisierung"]
    case .resolve:values=["处理冲突","處理衝突","Resolve Conflicts","競合を解決","충돌 해결","Konflikte lösen"]
    case .title:values=["iCloud 同步","iCloud 同步","iCloud Sync","iCloud 同期","iCloud 동기화","iCloud-Synchronisierung"]
    case .explanation:values=["同步补充、自定义指标及记录，以及置顶、快速记录、单位和图表范围设置至个人 iCloud。系统健康数据不重复同步。关闭后保留本机与云端已有记录。","將補充、自訂指標及記錄，以及置頂、快速記錄、單位和圖表範圍設定同步至個人 iCloud。系統健康資料不重複同步。關閉後保留本機與雲端已有記錄。","Sync additional and custom metrics and records, pins, quick recording, units and chart range with your private iCloud. System health data is not copied. Turning sync off keeps existing local and cloud records.","補足・カスタム指標と記録、ピン留め、クイック記録、単位、グラフ範囲を個人の iCloud に同期します。システムの健康データはコピーしません。オフにしても既存の記録は保持されます。","추가 및 사용자 지정 지표와 기록, 고정, 빠른 기록, 단위 및 차트 범위를 개인 iCloud에 동기화합니다. 시스템 건강 데이터는 복제하지 않으며, 끄더라도 기존 기록은 유지됩니다.","Ergänzende und eigene Messwerte, Einträge, Favoriten, Schnellerfassung, Einheiten und Diagrammbereich werden mit Ihrer privaten iCloud synchronisiert. System-Gesundheitsdaten werden nicht kopiert. Beim Ausschalten bleiben vorhandene Einträge erhalten."]
    case .enable:values=["开启同步","開啟同步","Enable Sync","同期を有効にする","동기화 켜기","Synchronisierung aktivieren"]
    case .cancel:values=["取消","取消","Cancel","キャンセル","취소","Abbrechen"]
    case .now:values=["立即同步","立即同步","Sync Now","今すぐ同期","지금 동기화","Jetzt synchronisieren"]
    case .ready:values=["等待同步","等待同步","Waiting to sync","同期待ち","동기화 대기 중","Wartet auf Synchronisierung"]
    case .off:values=["已关闭","已關閉","Off","オフ","꺼짐","Aus"]
    case .syncing:values=["正在同步…","正在同步…","Syncing…","同期中…","동기화 중…","Synchronisierung läuft …"]
    case .success:values=["已同步","已同步","Synced","同期済み","동기화 완료","Synchronisiert"]
    case .failed:values=["同步失败，本机记录仍然保留，下次进入应用时重试。","同步失敗，本機記錄仍保留，下次進入 App 時重試。","Sync could not finish. Local records are preserved. Sync retries when you return to the app.","同期できませんでした。端末の記録は保持されています。再試行してください。","동기화하지 못했습니다. 기기 기록은 유지됩니다. 다시 시도하세요.","Synchronisierung nicht abgeschlossen. Lokale Einträge bleiben erhalten. Erneut versuchen."]
    case .conflicts:values=["发现 {n} 项冲突。选择保留本机或 iCloud 的冲突记录；其他记录正常合并。","發現 {n} 項衝突。選擇保留本機或 iCloud 的衝突記錄；其他記錄正常合併。","{n} conflicts found. Choose which copy to keep for conflicting records; other records merge normally.","{n} 件の競合があります。競合した記録の保持先を選択してください。その他は通常どおり統合されます。","충돌 {n}건을 발견했습니다. 충돌하는 기록의 사본을 선택하세요. 나머지는 병합됩니다.","{n} Konflikte gefunden. Wählen Sie die Version der betroffenen Einträge; andere werden zusammengeführt."]
    case .device:values=["保留本机冲突记录","保留本機衝突記錄","Keep Device Conflicts","端末の競合記録を保持","기기 충돌 기록 유지","Lokale Konflikte behalten"]
    case .cloud:values=["保留 iCloud 冲突记录","保留 iCloud 衝突記錄","Keep iCloud Conflicts","iCloud の競合記録を保持","iCloud 충돌 기록 유지","iCloud-Konflikte behalten"]
    case .account:values=["iCloud 账号已变化。请切回原账号，防止混合同步。","iCloud 帳號已變更。請切回原帳號，防止混合同步。","Your iCloud account changed. Return to the original account to avoid mixing records.","iCloud アカウントが変わりました。記録の混在を防ぐため元のアカウントに戻してください。","iCloud 계정이 변경되었습니다. 기록 혼합을 방지하려면 이전 계정으로 돌아가세요.","Ihr iCloud-Account hat sich geändert. Wechseln Sie zum ursprünglichen Account zurück, um Einträge nicht zu vermischen."]
    case .missing:values=["云端记录或加密密钥已被重置。为保护本机数据，已暂停同步。","雲端記錄或加密金鑰已重設。為保護本機資料，已暫停同步。","Cloud records or encryption keys were reset. Sync is paused to protect local data.","クラウドの記録または暗号化キーがリセットされました。端末のデータ保護のため同期を一時停止しました。","클라우드 기록 또는 암호화 키가 재설정되었습니다. 기기 데이터를 보호하기 위해 동기화를 일시 중지했습니다.","Cloud-Einträge oder Schlüssel wurden zurückgesetzt. Zum Schutz lokaler Daten wurde die Synchronisierung pausiert."]
    case .unavailable:values=["iCloud 不可用。请检查系统 iCloud 登录或网络。","iCloud 無法使用。請檢查系統 iCloud 登入或網路。","iCloud is unavailable. Check your system iCloud sign-in or connection.","iCloud を利用できません。システムの iCloud サインインまたは接続を確認してください。","iCloud를 사용할 수 없습니다. 시스템 iCloud 로그인 또는 연결을 확인하세요.","iCloud ist nicht verfügbar. Prüfen Sie die iCloud-Anmeldung oder Verbindung."]
    case .confirm:values=["将记录同步至个人 iCloud？","將記錄同步至個人 iCloud？","Sync records to your private iCloud?","記録を個人の iCloud に同期しますか？","개인 iCloud에 기록을 동기화할까요?","Einträge mit privater iCloud synchronisieren?"]
    case .noSyncTest:values=["模拟测试：不连接 iCloud","模擬測試：不連接 iCloud","Simulated test: no iCloud connection","模擬テスト：iCloud に接続しません","모의 테스트: iCloud 연결 없음","Simulationstest: keine iCloud-Verbindung"]
    }
    return values[["zh-Hans":0,"zh-Hant":1,"en":2,"ja":3,"ko":4,"de":5][languageTag] ?? 2]
  }
}

@MainActor final class CloudSyncController:ObservableObject {
  static let preference="supplementalCloudSyncEnabledV1"
  @Published private(set) var enabled:Bool
  @Published private(set) var syncing=false
  @Published private(set) var lastSuccess:Date?
  @Published private(set) var message:String?
  @Published private(set) var conflictCount=0
  private var generation=UUID()
  private let prefs:UserDefaults
  private let testMode:Bool
  private var mockRemote:[String:CloudSyncEntry]=[:]
  private var mockBaseline:[String:String]=[:]
  private var conflictPreview:[String:String]=[:]
  @Published private(set) var diagnostic:String?
  private var retryAfter:Date?
  private var skipInitialForegroundSync=false
  private var observedPreferences:[String:CloudSyncEntry]=[:]
  private(set) var applyingRemote=false
  init(preferences:UserDefaults) {
    prefs=preferences;enabled=preferences.bool(forKey:Self.preference)
    #if DEBUG
    skipInitialForegroundSync=ProcessInfo.processInfo.arguments.contains("-cloudSyncSkipInitialForeground")
    #endif
    #if DEBUG && targetEnvironment(macCatalyst)
    testMode=ProcessInfo.processInfo.arguments.contains("-macUITest")
    #elseif DEBUG && targetEnvironment(simulator)
    testMode=ProcessInfo.processInfo.arguments.contains("-uiTest")
    #else
    testMode=false
    #endif
    observedPreferences=(try? CloudSyncPreferences.snapshot(prefs)) ?? [:]
    if enabled && !testMode {lastSuccess=(try? CloudSyncLedger.load())?.lastSuccess}
  }
  func setEnabled(_ value:Bool) {
    generation=UUID();enabled=value;skipInitialForegroundSync=false;prefs.set(value,forKey:Self.preference)
    message=nil;diagnostic=nil;retryAfter=nil;conflictCount=0;conflictPreview=[:]
  }
  private func dataEntries(_ entries:[String:CloudSyncEntry])->[String:CloudSyncEntry] {entries.filter{!$0.key.hasPrefix("p-")}}
  private func preferenceEntries(_ entries:[String:CloudSyncEntry])->[String:CloudSyncEntry] {entries.filter{$0.key.hasPrefix("p-")}}
  private func snapshot(_ db:ModelContext)throws->[String:CloudSyncEntry] {
    try CloudSyncLocal.snapshot(db).merging(CloudSyncPreferences.snapshot(prefs)){first,_ in first}
  }
  private func validate(_ entries:[String:CloudSyncEntry])throws {
    _=try CloudSyncLocal.archive(dataEntries(entries))
    _=try CloudSyncPreferences.validate(preferenceEntries(entries))
  }
  private func applyRemote(_ entries:[String:CloudSyncEntry], expected:[String:CloudSyncEntry], db:ModelContext) throws {
    guard try snapshot(db)==expected else{throw CloudSyncIssue.changedDuringSync}
    applyingRemote=true
    defer {applyingRemote=false;observedPreferences=(try? CloudSyncPreferences.snapshot(prefs)) ?? [:]}
    try CloudSyncLocal.apply(dataEntries(entries),expected:dataEntries(expected),db:db)
    try CloudSyncPreferences.apply(preferenceEntries(entries),expected:preferenceEntries(expected),prefs:prefs)
  }
  func preferencesChanged()->Bool {
    guard !applyingRemote,let next=try? CloudSyncPreferences.snapshot(prefs),next != observedPreferences else{return false}
    observedPreferences=next;return true
  }
  func syncOnForeground(_ db:ModelContext)async {
    if skipInitialForegroundSync {skipInitialForegroundSync=false;return}
    await syncWhenIdle(db)
  }
  func syncWhenIdle(_ db:ModelContext) async {
    while syncing {
      do {try await Task.sleep(for:.milliseconds(200))} catch{return}
    }
    guard !Task.isCancelled else{return}
    await sync(db)
  }
  func sync(_ db:ModelContext, choice:CloudConflictChoice = .ask, userInitiated:Bool=false) async {
    guard enabled, !syncing, UIApplication.shared.isProtectedDataAvailable, UIApplication.shared.applicationState == .active else{return}
    if conflictCount>0 && choice == .ask {return}
    if !userInitiated && (retryAfter.map{$0>Date()} ?? false) {return}
    if userInitiated {retryAfter=nil}
    syncing=true;message=nil;diagnostic=nil
    var stage="local-ledger"
    let current=generation
    defer {syncing=false}
    func check() throws {guard enabled,prefs.bool(forKey:Self.preference),generation==current,!Task.isCancelled,UIApplication.shared.isProtectedDataAvailable,UIApplication.shared.applicationState == .active else{throw CloudSyncIssue.cancelled}}
    do {
      try check()
      // UI regression uses a strictly isolated mock and synthetic in-memory data.
      if testMode {
        let local=try snapshot(db)
        let plan=try CloudSyncMerge.plan(local:local,remote:mockRemote,baseline:mockBaseline,choice:choice)
        try validate(plan.settled)
        try applyRemote(plan.settled,expected:local,db:db)
        mockRemote=plan.settled;mockBaseline=plan.fingerprints
        lastSuccess=Date();message=SyncCopy.noSyncTest.text;conflictCount=0;return
      }
      let cachedLedger=try CloudSyncLedger.load()
      lastSuccess=cachedLedger?.lastSuccess
      stage="account"
      let transport=PrivateCloudStore()
      let account=try await transport.account();try check()
      var ledger=cachedLedger ?? CloudSyncLedger(account:account)
      guard ledger.account==account else{throw CloudSyncIssue.accountChanged}
      // Pin the account before any cloud write, even if first sync is interrupted.
      stage="ledger-write"
      try ledger.save()
      stage="local-read"
      let local=try snapshot(db)
      stage="cloud-read"
      let remote=try await transport.fetch(allowCreate:ledger.lastSuccess==nil && ledger.fingerprints.isEmpty,check:check)
      try check()
      stage="preferences-cloud-read"
      let preferenceTransport=PrivateCloudStore(zoneName:"HealthMorePreferencesV1")
      let remotePreferences=try await preferenceTransport.fetch(allowCreate:ledger.preferenceFingerprints==nil,check:check)
      try check()
      stage="merge"
      guard remote.keys.allSatisfy({!$0.hasPrefix("p-")}),remotePreferences.keys.allSatisfy({$0.hasPrefix("p-")}) else{throw CloudSyncIssue.invalid}
      let remoteValues=remote.mapValues{$0.0}.merging(remotePreferences.mapValues{$0.0}){first,_ in first}
      let baseline=ledger.fingerprints.merging(ledger.preferenceFingerprints ?? [:]){first,_ in first}
      let tentative=try CloudSyncMerge.plan(local:local,remote:remoteValues,baseline:baseline,choice:choice == .ask ? .device : choice)
      let conflicts=Dictionary(uniqueKeysWithValues:tentative.conflicts.map { key in (key,(local[key]?.fingerprint ?? "deleted")+":"+(remoteValues[key]?.fingerprint ?? "missing")) })
      if !conflicts.isEmpty && (choice == .ask || conflicts != conflictPreview) {
        conflictPreview=conflicts
        throw CloudSyncIssue.conflict(conflicts.count)
      }
      let plan=tentative
      try validate(plan.settled)
      // Evaluate the full merge before any network mutation; do not race a local edit.
      guard !db.hasChanges,try snapshot(db)==local else{throw CloudSyncIssue.changedDuringSync}
      stage="cloud-write"
      try await transport.push(dataEntries(plan.writes),old:remote,account:account,check:check)
      try check()
      stage="preferences-cloud-write"
      try await preferenceTransport.push(preferenceEntries(plan.writes),old:remotePreferences,account:account,check:check)
      try check();guard try await transport.account()==account else{throw CloudSyncIssue.accountChanged};try check()
      stage="local-apply"
      try applyRemote(plan.settled,expected:local,db:db)
      stage="ledger-update"
      ledger.fingerprints=plan.fingerprints.filter{!$0.key.hasPrefix("p-")};ledger.preferenceFingerprints=plan.fingerprints.filter{$0.key.hasPrefix("p-")};ledger.lastSuccess=Date();try ledger.save()
      lastSuccess=ledger.lastSuccess;conflictCount=0;conflictPreview=[:]
    } catch {
      guard enabled,prefs.bool(forKey:Self.preference),generation==current,!Task.isCancelled else{return}
      switch error {
      case CloudSyncIssue.conflict(let count):conflictCount=count;message=SyncCopy.conflicts.text.replacingOccurrences(of:"{n}",with:String(count))
      case CloudSyncIssue.accountChanged:message=SyncCopy.account.text
      case CloudSyncIssue.missingCloud:message=SyncCopy.missing.text
      case CloudSyncIssue.unavailable:message=SyncCopy.unavailable.text
      case CloudSyncIssue.cancelled:return
      case let cloud as CKError where cloud.code == .serverRejectedRequest:
        message=SyncCopy.serverRejected.text
        diagnostic="\(stage): CKErrorDomain (15)"
        retryAfter=Date().addingTimeInterval(300)
      case let cloud as CKError where [.notAuthenticated,.networkUnavailable,.networkFailure,.serviceUnavailable,.requestRateLimited].contains(cloud.code):message=SyncCopy.unavailable.text
      default:message=SyncCopy.failed.text
        diagnostic="\(stage): \((error as NSError).domain) (\((error as NSError).code))"
        #if DEBUG
        print("CLOUD_SYNC: "+(diagnostic ?? ""))
        #endif
      }
    }
  }
  var status:String {syncing ? SyncCopy.syncing.text : !enabled ? SyncCopy.off.text : ((message != nil && !testMode) ? SyncCopy.failureStatus.text : lastSuccess != nil ? SyncCopy.success.text : SyncCopy.ready.text)}
}

struct CloudSyncRoot<Content:View>:View {
  @StateObject private var sync:CloudSyncController
  @Environment(\.modelContext) private var db
  @Environment(\.scenePhase) private var phase
  @State private var saveRevision = 0
  let content:()->Content
  init(preferences:UserDefaults,@ViewBuilder content:@escaping ()->Content){_sync=StateObject(wrappedValue:CloudSyncController(preferences:preferences));self.content=content}
  var body:some View {
    content().environmentObject(sync)
      .onReceive(NotificationCenter.default.publisher(for:ModelContext.didSave)) { _ in
        if sync.enabled && phase == .active && !sync.applyingRemote {saveRevision += 1}
      }
      .onReceive(NotificationCenter.default.publisher(for:UserDefaults.didChangeNotification).receive(on:RunLoop.main)) { _ in
        if sync.preferencesChanged() && sync.enabled && phase == .active {saveRevision += 1}
      }
      .task(id:saveRevision) {
        guard saveRevision>0,sync.enabled,phase == .active else{return}
        do {try await Task.sleep(for:.seconds(2))} catch{return}
        guard sync.enabled,phase == .active else{return}
        await sync.syncWhenIdle(db)
      }
      .task(id:sync.enabled && phase == .active) {
        guard sync.enabled,phase == .active else{return}
        await sync.syncOnForeground(db)
      }
  }
}

struct CloudSyncSettingsRows:View {
  @EnvironmentObject private var sync:CloudSyncController
  @Environment(\.modelContext) private var db
  @State private var enablePrompt=false
  @State private var conflictPrompt=false
  var body:some View {
    Group {
      Toggle(isOn:Binding(get:{sync.enabled},set:{value in if value {enablePrompt=true} else {sync.setEnabled(false)}})) {
        Label(SyncCopy.title.text,systemImage:"icloud")
      }.accessibilityIdentifier("icloud-sync-toggle")
        .alert(SyncCopy.confirm.text,isPresented:$enablePrompt){Button(SyncCopy.enable.text){sync.setEnabled(true)};Button(SyncCopy.cancel.text,role:.cancel){}} message:{Text(SyncCopy.explanation.text)}
      if sync.enabled {
        LabeledContent(SyncCopy.statusLabel.text,value:sync.status).accessibilityIdentifier("icloud-sync-status")
        if let date=sync.lastSuccess {LabeledContent(SyncCopy.lastSync.text){Text(date.formatted(Date.FormatStyle(date:.numeric,time:.shortened).locale(Locale(identifier:languageTag)))).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8).accessibilityIdentifier("icloud-sync-last-time")}}
        if let message=sync.message {Text(message).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("icloud-sync-message")}
        if let diagnostic=sync.diagnostic {Text(diagnostic).font(.caption2).foregroundStyle(.secondary).textSelection(.enabled)}
        if sync.conflictCount>0 {Button(SyncCopy.resolve.text){conflictPrompt=true}
          .confirmationDialog(SyncCopy.conflicts.text.replacingOccurrences(of:"{n}",with:String(sync.conflictCount)),isPresented:$conflictPrompt,titleVisibility:.visible){
            Button(SyncCopy.device.text){Task{await sync.sync(db,choice:.device,userInitiated:true)}}
            Button(SyncCopy.cloud.text,role:.destructive){Task{await sync.sync(db,choice:.cloud,userInitiated:true)}}
            Button(SyncCopy.cancel.text,role:.cancel){}
          }
        }
      }
      Text(SyncCopy.explanation.text).font(.footnote).foregroundStyle(.secondary)
    }
  }
}
#endif

#if HEALTHMORE_ICLOUD_SYNC && DEBUG && targetEnvironment(simulator)
@MainActor enum CloudSyncLocalCheck {
  static func run(_ container:ModelContainer) {
    let db=container.mainContext
    let resultURL=URL.documentsDirectory.appending(path:"cloud-sync-result.txt")
    do {
      let ua=Metric.all.first{$0.id=="UA"}!, system=Metric.all.first{$0.id=="GLU"}!
      let d=Custom("Synthetic custom", "score",icon:"star");db.insert(d)
      let r=Reading(ua,321,ua.unit,Date(timeIntervalSince1970:1_730_000_000),"synthetic")
      let s=Reading(system,5.5,system.unit,Date(timeIntervalSince1970:1_730_000_000),"synthetic excluded")
      let c=Reading(d.metric,4,"score",Date(timeIntervalSince1970:1_730_000_000),"synthetic custom")
      db.insert(r);db.insert(s);db.insert(c);try db.save()
      let original=try CloudSyncLocal.snapshot(db)
      guard original.count==3, original[try CloudSyncLocal.key("r-",s.id.uuidString)]==nil else{throw CloudSyncIssue.invalid}
      let first=try CloudSyncMerge.plan(local:original,remote:[:],baseline:[:]);guard first.writes.count==3 else{throw CloudSyncIssue.invalid}
      let bad=Archive.Sample(id:s.id.uuidString.lowercased(),metric:s.key,raw:s.raw,unit:s.unit,value:s.value,base:s.base,time:1_730_000_000_000,note:"synthetic")
      let badKey=try CloudSyncLocal.key("r-",bad.id)
      var malformed=first.settled;malformed[badKey]=CloudSyncEntry(try JSONEncoder().encode(bad))
      do {_ = try CloudSyncLocal.archive(malformed);throw CloudSyncIssue.conflict(1)} catch CloudSyncIssue.invalid {}
      let other=try ModelContainer(for:Reading.self,Custom.self,configurations:ModelConfiguration(isStoredInMemoryOnly:true,cloudKitDatabase:.none))
      let second=try CloudSyncMerge.plan(local:[:],remote:first.settled,baseline:[:]);try CloudSyncLocal.apply(second.settled,expected:[:],db:other.mainContext)
      guard try CloudSyncLocal.snapshot(other.mainContext)==original else{throw CloudSyncIssue.invalid}
      let edit=try other.mainContext.fetch(FetchDescriptor<Reading>()).first{$0.id==r.id}!
      edit.raw=333;edit.value=333*(ua.factors[ua.unit] ?? 1);try other.mainContext.save()
      let changed=try CloudSyncLocal.snapshot(other.mainContext)
      let outgoing=try CloudSyncMerge.plan(local:changed,remote:first.settled,baseline:first.fingerprints)
      let incoming=try CloudSyncMerge.plan(local:original,remote:outgoing.settled,baseline:first.fingerprints)
      try CloudSyncLocal.apply(incoming.settled,expected:original,db:db)
      guard r.raw==333,s.raw==5.5 else{throw CloudSyncIssue.invalid}
      other.mainContext.delete(edit);try other.mainContext.save()
      let deleted=try CloudSyncLocal.snapshot(other.mainContext)
      let next=try CloudSyncMerge.plan(local:deleted,remote:outgoing.settled,baseline:outgoing.fingerprints)
      let back=try CloudSyncMerge.plan(local:changed,remote:next.settled,baseline:outgoing.fingerprints)
      try CloudSyncLocal.apply(back.settled,expected:changed,db:db)
      let final=try db.fetch(FetchDescriptor<Reading>())
      guard final.count==2,final.contains(where:{$0.id==s.id}),!final.contains(where:{$0.id==r.id}) else{throw CloudSyncIssue.invalid}
      // Two independent private preference domains: source has real selections,
      // a fresh destination's empty defaults must not overwrite them.
      let nameA="CloudPrefQA-"+UUID().uuidString,nameB="CloudPrefQA-"+UUID().uuidString
      let pa=UserDefaults(suiteName:nameA)!,pb=UserDefaults(suiteName:nameB)!
      defer{pa.removePersistentDomain(forName:nameA);pb.removePersistentDomain(forName:nameB)}
      pa.set("UA,GLU",forKey:"pins");pa.set(true,forKey:"pinsCustomized")
      pa.set("UA",forKey:"quickRecordIDs");pa.set(365,forKey:"detailPeriod")
      pa.set(true,forKey:"showSystemHealth");pa.set(true,forKey:"identityVerificationEnabled")
      pb.set(false,forKey:"showSystemHealth");pb.set(false,forKey:"identityVerificationEnabled")
      let alt=ua.factors.keys.sorted().first{$0 != ua.unit}!
      pa.set(alt,forKey:"unit.UA")
      let a=try CloudSyncPreferences.snapshot(pa),b=try CloudSyncPreferences.snapshot(pb)
      guard a.count==4,b.isEmpty else{throw CloudSyncIssue.invalid}
      let firstPrefs=try CloudSyncMerge.plan(local:a,remote:b,baseline:[:])
      let incomingPrefs=try CloudSyncMerge.plan(local:b,remote:firstPrefs.settled,baseline:[:])
      try CloudSyncPreferences.apply(incomingPrefs.settled,expected:b,prefs:pb)
      guard try CloudSyncPreferences.snapshot(pb)==a,
        pb.string(forKey:"pins")=="UA,GLU",pb.bool(forKey:"pinsCustomized"),
        pb.string(forKey:"quickRecordIDs")=="UA",pb.integer(forKey:"detailPeriod")==365,
        pb.string(forKey:"unit.UA")==alt,!pb.bool(forKey:"showSystemHealth"),!pb.bool(forKey:"identityVerificationEnabled") else {throw CloudSyncIssue.invalid}
      // Reorder then clear quick records and revert the unit on the second device.
      pb.set("GLU,UA",forKey:"pins");pb.set("",forKey:"quickRecordIDs");pb.set(ua.unit,forKey:"unit.UA")
      let changedPrefs=try CloudSyncPreferences.snapshot(pb)
      let outgoingPrefs=try CloudSyncMerge.plan(local:changedPrefs,remote:firstPrefs.settled,baseline:firstPrefs.fingerprints)
      let backPrefs=try CloudSyncMerge.plan(local:a,remote:outgoingPrefs.settled,baseline:firstPrefs.fingerprints)
      try CloudSyncPreferences.apply(backPrefs.settled,expected:a,prefs:pa)
      guard try CloudSyncPreferences.snapshot(pa)==changedPrefs,pa.string(forKey:"pins")=="GLU,UA",
        (pa.string(forKey:"quickRecordIDs") ?? "").isEmpty,pa.string(forKey:"unit.UA")==nil,
        pa.bool(forKey:"showSystemHealth"),pa.bool(forKey:"identityVerificationEnabled") else{throw CloudSyncIssue.invalid}
      // Pins emptied deliberately must stay empty, rather than restoring a remote list.
      pa.set("",forKey:"pins");pa.set(true,forKey:"pinsCustomized")
      let emptyPins=try CloudSyncPreferences.snapshot(pa)
      let cleared=try CloudSyncMerge.plan(local:emptyPins,remote:outgoingPrefs.settled,baseline:outgoingPrefs.fingerprints)
      try CloudSyncPreferences.apply(cleared.settled,expected:changedPrefs,prefs:pb)
      guard pb.string(forKey:"pins")=="",pb.bool(forKey:"pinsCustomized") else{throw CloudSyncIssue.invalid}
      let invalid=CloudSyncPreferences.Value(key:"identityVerificationEnabled",number:1)
      do {_ = try CloudSyncPreferences.validate([CloudSyncPreferences.recordName(invalid.key):CloudSyncEntry(try JSONEncoder().encode(invalid))]);throw CloudSyncIssue.conflict(1)} catch CloudSyncIssue.invalid {}
      let controller=CloudSyncController(preferences:pa)
      pa.set("UA",forKey:"quickRecordIDs")
      guard controller.preferencesChanged(),!controller.preferencesChanged() else{throw CloudSyncIssue.invalid}
      pa.set(false,forKey:"identityVerificationEnabled")
      guard !controller.preferencesChanged() else{throw CloudSyncIssue.invalid}
      try Data("PASS: two isolated SwiftData stores; record scope, first sync, remote edit/delete, retained system entry; two preference suites: first sync, pin order, quick record deletion, unit reset, empty pins, date range and device permission exclusion".utf8).write(to:resultURL,options:.atomic)
    }catch{try? Data("FAIL: local sync check".utf8).write(to:resultURL,options:.atomic)}
  }
}
#endif

#if HEALTHMORE_ICLOUD_SYNC && DEBUG
/// This probe uses a fresh randomly named development-only zone and synthetic
/// non-health bytes; the user's actual dataset and normal sync zone are untouched.
@MainActor enum CloudSyncTransportCheck {
  static var requested:Bool {ProcessInfo.processInfo.arguments.contains("-cloudTransportCheck")}
  static func run() async {
    let url=URL.documentsDirectory.appending(path:"cloud-transport-result.txt")
    var stage="account"
    let transport=PrivateCloudStore(zoneName:"HealthMoreQA-"+UUID().uuidString)
    var created=false
    var result="FAIL: cloud transport"
    do {
      let account=try await transport.account()
      stage="list private zones"
      _=try await transport.database.allRecordZones()
      stage="create QA zone"
      let zoneResult=try await transport.database.modifyRecordZones(saving:[CKRecordZone(zoneID:transport.zoneID)],deleting:[])
      guard let saved=zoneResult.saveResults[transport.zoneID] else{throw CloudSyncIssue.unavailable}
      _=try saved.get();created=true
      stage="read empty QA zone"
      let empty=try await transport.fetch(allowCreate:false,check:{})
      guard empty.isEmpty else{throw CloudSyncIssue.invalid}
      let key="r-"+UUID().uuidString.lowercased()
      let one=CloudSyncEntry(Data("synthetic QA only v1".utf8)),two=CloudSyncEntry(Data("synthetic QA only v2".utf8))
      stage="first encrypted write"
      try await transport.push([key:one],old:empty,account:account,check:{})
      stage="encrypted read"
      let first=try await transport.fetch(allowCreate:false,check:{})
      guard first[key]?.0==one else{throw CloudSyncIssue.invalid}
      stage="CAS update"
      try await transport.push([key:two],old:first,account:account,check:{})
      stage="updated read"
      let changed=try await transport.fetch(allowCreate:false,check:{})
      guard changed[key]?.0==two else{throw CloudSyncIssue.invalid}
      stage="tombstone write"
      try await transport.push([key:.deleted],old:changed,account:account,check:{})
      stage="tombstone read"
      let tombstone=try await transport.fetch(allowCreate:false,check:{})
      guard tombstone[key]?.0 == .deleted else{throw CloudSyncIssue.invalid}
      result="PASS: actual CloudKit development private-zone create, encrypted write, read, CAS edit and tombstone."
    }catch CloudSyncIssue.unavailable{result="BLOCKED: iCloud account unavailable."}
    catch let cloud as CKError{
      let inner=(cloud as NSError).userInfo[NSUnderlyingErrorKey] as? NSError
      let http=inner?.userInfo["CKHTTPStatus"] as? Int ?? 0
      result="BLOCKED: \(stage), CloudKit code \(cloud.errorCode), HTTP \(http), underlying code \(inner?.code ?? 0) (no health data sent)."
    }
    catch{result="FAIL: \(stage), \((error as NSError).domain) \((error as NSError).code) (no health data sent)."}
    if created {
      do {let deletion=try await transport.database.modifyRecordZones(saving:[],deleting:[transport.zoneID]);guard let deleted=deletion.deleteResults[transport.zoneID] else{throw CloudSyncIssue.invalid};try deleted.get();result += " QA zone removed."}
      catch{result += " QA zone cleanup pending."}
    }
    print("CLOUD_QA: "+result)
    try? Data(result.utf8).write(to:url,options:.atomic)
  }
}
#endif
