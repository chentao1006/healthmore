import Foundation
import SwiftUI
import UIKit
import UserNotifications

// Dates and recurrence are user preferences only, not health measurements.
enum ReminderRepeat: String, Codable, CaseIterable, Identifiable {
    case once, daily, weekly, monthly
    var id: String { rawValue }
    var title: String { switch self {
    case .once: ReminderText.once.text
    case .daily: ReminderText.daily.text
    case .weekly: ReminderText.weekly.text
    case .monthly: ReminderText.monthly.text
    }}
}

struct MetricReminder: Codable, Identifiable, Equatable {
    var id = UUID()
    var metric: String
    var start: Date
    var frequency: ReminderRepeat = .once
    var interval = 1
    var weekdays: Set<Int> = []
    var end: Date? = nil
    var enabled = true

    var minute: Date { Calendar.current.dateInterval(of: .minute, for: start)?.start ?? start }
    func valid(now: Date = Date()) -> Bool {
        if frequency == .once { return minute > now }
        guard (1...99).contains(interval), frequency != .weekly || (!weekdays.isEmpty && weekdays.allSatisfy{(1...7).contains($0)}) else { return false }
        return end.map { $0 >= max(now, minute) } ?? true
    }

    // Calendar-based interval anchored to the selected start date. Monthly
    // day 29–31 is skipped in months without that date. DST uses the next
    // valid matching time, never schedules duplicate occurrences.
    func occurrences(after now: Date, limit: Int, calendar cal: Calendar = .current) -> [Date] {
        guard limit > 0 else { return [] }
        let anchor = cal.dateInterval(of: .minute, for: start)?.start ?? start
        if frequency == .once { return anchor > now ? [anchor] : [] }
        guard (1...99).contains(interval), frequency != .weekly || !weekdays.isEmpty else { return [] }
        let clock = cal.dateComponents([.hour,.minute],from:anchor)
        let anchorDay = cal.startOfDay(for: anchor)
        // Fixed Monday-to-Sunday phase matches Android, independent of
        // locale's week presentation preference.
        func monday(_ date:Date)->Date {
            let day=cal.startOfDay(for:date)
            return cal.date(byAdding:.day,value:-((cal.component(.weekday,from:day)+5)%7),to:day) ?? day
        }
        let anchorWeek = monday(anchor)
        let anchorMonth = cal.dateInterval(of:.month, for: anchor)?.start ?? anchorDay
        let dayOfMonth = cal.component(.day, from:anchor)
        let first = max(anchorDay,cal.startOfDay(for:now))
        var cursor = first
        var dates: [Date] = []
        // At most 100 years (99 month intervals × 12 occurrences may take
        // decades); skip directly into eligible months where possible.
        let cap = cal.date(byAdding:.year,value:100,to:first) ?? Date.distantFuture
        while dates.count < limit, cursor <= cap, end.map({cursor <= $0}) ?? true {
            let eligible: Bool
            switch frequency {
            case .once: eligible = false
            case .daily:
                eligible = (cal.dateComponents([.day],from:anchorDay,to:cursor).day ?? -1) % interval == 0
            case .weekly:
                let week = monday(cursor)
                let elapsed = cal.dateComponents([.day],from:anchorWeek,to:week).day ?? -7
                eligible = elapsed >= 0 && elapsed / 7 % interval == 0 && weekdays.contains(cal.component(.weekday,from:cursor))
            case .monthly:
                let month = cal.dateInterval(of:.month,for:cursor)?.start ?? cursor
                let elapsed = cal.dateComponents([.month],from:anchorMonth,to:month).month ?? -1
                eligible = elapsed >= 0 && elapsed % interval == 0 && cal.component(.day,from:cursor)==dayOfMonth
            }
            if eligible, let fire = cal.date(bySettingHour:clock.hour ?? 0,minute:clock.minute ?? 0,second:0,of:cursor,
                                                matchingPolicy:.nextTime,repeatedTimePolicy:.first,direction:.forward),
               cal.isDate(fire,inSameDayAs:cursor), fire >= anchor, fire > now, end.map({fire <= $0}) ?? true {
                dates.append(fire)
            }
            let skip: Int
            switch frequency {
            case .daily:
                let elapsed=cal.dateComponents([.day],from:anchorDay,to:cursor).day ?? 0
                skip=max(1,interval-elapsed % interval)
            case .weekly:
                let week=monday(cursor)
                let elapsed=cal.dateComponents([.day],from:anchorWeek,to:week).day ?? 0
                let phase=elapsed / 7 % interval
                let weekdayOffset=cal.dateComponents([.day],from:week,to:cursor).day ?? 0
                skip=phase == 0 ? 1 : max(1,(interval-phase)*7-weekdayOffset)
            case .monthly:
                let month=cal.dateInterval(of:.month,for:cursor)?.start ?? cursor
                let elapsed=cal.dateComponents([.month],from:anchorMonth,to:month).month ?? 0
                let phase=elapsed % interval
                if phase != 0, let next=cal.date(byAdding:.month,value:interval-phase,to:month), next>cursor {
                    cursor=next;continue
                } else if phase == 0 && cal.component(.day,from:cursor) >= dayOfMonth,
                          let next=cal.date(byAdding:.month,value:interval,to:month), next>cursor {
                    cursor=next;continue
                }
                skip=1
            case .once: skip=1
            }
            guard let next=cal.date(byAdding:.day,value:skip,to:cursor), next > cursor else { break }
            cursor=next
        }
        return dates
    }
    // Only schedules whose phase can be represented exactly by a perpetual
    // system trigger are native repeats. All others need a bounded queue.
    func nativeComponents(now: Date, calendar cal:Calendar = .current) -> [DateComponents]? {
        guard frequency != .once, interval == 1, end == nil else { return nil }
        let time=cal.dateComponents([.hour,.minute],from:start)
        let components:[DateComponents]
        switch frequency {
        case .once: return nil
        case .daily: components=[time]
        case .weekly:
            guard !weekdays.isEmpty else { return nil }
            components=weekdays.sorted().map { day in var c=time;c.weekday=day;return c }
        case .monthly: var c=time;c.day=cal.component(.day,from:start);components=[c]
        }
        // Future starts must not emit an earlier occurrence than chosen.
        guard components.allSatisfy({ c in
            (cal.nextDate(after:now,matching:c,matchingPolicy:.strict,repeatedTimePolicy:.first,direction:.forward) ?? Date.distantPast) >= minute
        }) else { return nil }
        return components
    }
}

enum ReminderPlan {
    struct Entry {
        let id:UUID
        let fire:Date
        let components:DateComponents
        let repeating:Bool
        let ordinal:Int
        var identifier:String { "healthmore-reminder-"+id.uuidString+"-"+String(ordinal) }
    }
    static func entries(_ rows:[MetricReminder], now:Date, capacity:Int, calendar cal:Calendar = .current) -> [Entry] {
        var candidates:[Entry]=[]
        for row in rows where row.enabled {
            if let native=row.nativeComponents(now:now,calendar:cal) {
                for (i,c) in native.enumerated() {
                    if let next=cal.nextDate(after:now,matching:c,matchingPolicy:.strict,repeatedTimePolicy:.first,direction:.forward) {
                        candidates.append(.init(id:row.id,fire:next,components:c,repeating:true,ordinal:i))
                    }
                }
            } else {
                for (i,date) in row.occurrences(after:now,limit:capacity,calendar:cal).enumerated() {
                    var c=cal.dateComponents([.year,.month,.day,.hour,.minute,.second],from:date)
                    c.calendar=cal;c.timeZone=cal.timeZone
                    candidates.append(.init(id:row.id,fire:date,components:c,repeating:false,ordinal:i))
                }
            }
        }
        let ordered=candidates.sorted { a,b in a.fire == b.fire ? a.identifier < b.identifier : a.fire < b.fire }
        // First cover each distinct reminder's nearest occurrence. This avoids
        // one dense finite rule starving a native recurrence or one-off rule.
        // If there are more rules than slots, the nearest deadlines win.
        var used=Set<String>(),covered=Set<UUID>(),result:[Entry]=[]
        func append(_ entry:Entry) {
            guard result.count<capacity,used.insert(entry.identifier).inserted else{return}
            result.append(entry)
        }
        for entry in ordered where covered.insert(entry.id).inserted {append(entry)}
        // Additional native weekday triggers cover all subsequent occurrences
        // without requiring refills; use remaining capacity for those first.
        for entry in ordered where entry.repeating {append(entry)}
        for entry in ordered {append(entry)}
        return result.sorted {a,b in a.fire == b.fire ? a.identifier < b.identifier : a.fire < b.fire}
    }
}

@MainActor final class ReminderRouter: ObservableObject {
    static let shared=ReminderRouter()
    @Published var request:UUID?
}
final class ReminderAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application:UIApplication,didFinishLaunchingWithOptions launchOptions:[UIApplication.LaunchOptionsKey:Any]?=nil)->Bool {
        UNUserNotificationCenter.current().delegate=self
        return true
    }
    func userNotificationCenter(_ center:UNUserNotificationCenter,willPresent notification:UNNotification,withCompletionHandler completionHandler:@escaping (UNNotificationPresentationOptions)->Void) {
        completionHandler([.banner,.sound,.list])
    }
    func userNotificationCenter(_ center:UNUserNotificationCenter,didReceive response:UNNotificationResponse,withCompletionHandler completionHandler:@escaping ()->Void) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           let token=response.notification.request.content.userInfo["reminder"] as? String,
           let id=UUID(uuidString:token) {
            Task { @MainActor in ReminderRouter.shared.request=id; completionHandler() }
        } else { completionHandler() }
    }
}

@MainActor final class ReminderStore: ObservableObject {
    @Published private(set) var rows:[MetricReminder]
    @Published private(set) var authorization:UNAuthorizationStatus = .notDetermined
    @Published private(set) var scheduled=Set<UUID>()
    @Published private(set) var fullyScheduled=Set<UUID>()
    @Published private(set) var error=false
    @Published private(set) var busy=false
    #if DEBUG && targetEnvironment(simulator)
    @Published private(set) var qaSummary=""
    #endif
    private var allowed=Set<String>()
    private var needsRefresh=false
    private let prefs:UserDefaults
    private let center=UNUserNotificationCenter.current()
    static let key="metricReminders.v1"
    static let prefix="healthmore-reminder-"
    init(preferences:UserDefaults) {
        prefs=preferences
        rows=(preferences.data(forKey:Self.key).flatMap{try? JSONDecoder().decode([MetricReminder].self,from:$0)}) ?? []
    }
    func items(_ metric:String)->[MetricReminder] { rows.filter{$0.metric==metric}.sorted{$0.start<$1.start} }
    private func persist() { if let data=try? JSONEncoder().encode(rows) { prefs.set(data,forKey:Self.key) } }
    var permitted:Bool { [.authorized,.provisional,.ephemeral].contains(authorization) }
    func setAllowed(_ ids:Set<String>) async { allowed=ids; await refresh() }
    func save(_ row:MetricReminder) async {
        if row.enabled {
            authorization=await center.notificationSettings().authorizationStatus
            if authorization == .notDetermined {
                _=try? await center.requestAuthorization(options:[.alert,.sound])
            }
        }
        if let index=rows.firstIndex(where:{$0.id==row.id}) { rows[index]=row } else { rows.append(row) }
        persist()
        await refresh()
    }
    func remove(_ row:MetricReminder) async {
        rows.removeAll{$0.id==row.id};persist()
        await refresh()
    }
    func refresh() async {
        needsRefresh=true
        guard !busy else { return }
        busy=true
        defer{busy=false}
        while needsRefresh {
            needsRefresh=false
            let pending=await center.pendingNotificationRequests()
            let ours=pending.filter{$0.identifier.hasPrefix(Self.prefix)}
            center.removePendingNotificationRequests(withIdentifiers:ours.map(\.identifier))
            // Delivered stale reminders should disappear when deleted/disabled.
            let delivered=await center.deliveredNotifications()
            let activeIDs=Set(rows.filter{$0.enabled && allowed.contains($0.metric)}.map{ $0.id.uuidString })
            center.removeDeliveredNotifications(withIdentifiers:delivered.filter{
                $0.request.identifier.hasPrefix(Self.prefix) && !activeIDs.contains($0.request.content.userInfo["reminder"] as? String ?? "")
            }.map{$0.request.identifier})
            authorization=await center.notificationSettings().authorizationStatus
            scheduled=[];fullyScheduled=[];error=false
            guard permitted else { continue }
            let now=Date()
            let active=rows.filter{$0.enabled && allowed.contains($0.metric)}
            // Reserve room for any other notifications in this app. iOS supports
            // at most 64 pending requests; keep 60 as a conservative ceiling.
            let capacity=max(0,60-(pending.count-ours.count))
            let entries=ReminderPlan.entries(active,now:now,capacity:capacity)
            var success:[UUID:Int]=[:]
            for entry in entries {
                let content=UNMutableNotificationContent()
                content.title=ReminderText.notificationTitle.text
                content.body=ReminderText.notificationBody.text
                content.sound = .default
                // No metric name, value, or free-form note is exposed on a lock screen.
                content.userInfo=["reminder":entry.id.uuidString]
                let trigger=UNCalendarNotificationTrigger(dateMatching:entry.components,repeats:entry.repeating)
                guard trigger.nextTriggerDate() != nil else { error=true;continue }
                do {
                    try await center.add(.init(identifier:entry.identifier,content:content,trigger:trigger))
                    success[entry.id,default:0]+=1
                } catch { self.error=true }
            }
            scheduled=Set(success.keys)
            #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("-uiReminderQA") {
                let actual=await center.pendingNotificationRequests().filter{$0.identifier.hasPrefix(Self.prefix)}
                let native=actual.filter{($0.trigger as? UNCalendarNotificationTrigger)?.repeats == true}.count
                let safe=actual.allSatisfy{$0.content.title==ReminderText.notificationTitle.text && $0.content.body==ReminderText.notificationBody.text && Set($0.content.userInfo.keys.compactMap{$0 as? String})==["reminder"]}
                qaSummary="pending=\(actual.count),native=\(native),private=\(safe)"
            }
            #endif
            // A finite queue without all remaining events is deliberately
            // presented as a limited horizon, even when no scheduling error.
            for row in active {
                if let native=row.nativeComponents(now:now), success[row.id]==native.count {fullyScheduled.insert(row.id)}
                else if (row.frequency == .once || row.end != nil) && row.occurrences(after:now,limit:capacity+1).count==success[row.id,default:0] {fullyScheduled.insert(row.id)}
            }
        }
    }
}

enum ReminderText {
    case reminders,add,edit,once,daily,weekly,monthly,start,time,repeatLabel,every,weekdays,ends,end,enabled,delete,save,cancel
    case noReminders,permission,settings,notScheduled,limited,expired,invalid,privacy,monthRule,notificationTitle,notificationBody,missingMetric,next
    var text:String {
        let words:[String]
        switch self {
        case .reminders: words=["提醒","提醒","Reminders","リマインダー","미리 알림","Erinnerungen"]
        case .add: words=["添加提醒","新增提醒","Add Reminder","リマインダーを追加","미리 알림 추가","Erinnerung hinzufügen"]
        case .edit: words=["编辑提醒","編輯提醒","Edit Reminder","リマインダーを編集","미리 알림 편집","Erinnerung bearbeiten"]
        case .once: words=["一次性","一次性","Once","1回のみ","한 번","Einmal"]
        case .daily: words=["每天","每天","Daily","毎日","매일","Täglich"]
        case .weekly: words=["每周","每週","Weekly","毎週","매주","Wöchentlich"]
        case .monthly: words=["每月","每月","Monthly","毎月","매월","Monatlich"]
        case .start: words=["开始日期","開始日期","Start date","開始日","시작 날짜","Startdatum"]
        case .time: words=["时间","時間","Time","時刻","시간","Uhrzeit"]
        case .repeatLabel: words=["重复","重複","Repeat","繰り返し","반복","Wiederholen"]
        case .every: words=["重复间隔","重複間隔","Repeat interval","繰り返し間隔","반복 간격","Wiederholungsintervall"]
        case .weekdays: words=["星期","星期","Days of week","曜日","요일","Wochentage"]
        case .ends: words=["结束日期","結束日期","End date","終了日","종료 날짜","Enddatum"]
        case .end: words=["结束重复","結束重複","End repeating","繰り返しを終了","반복 종료","Wiederholung beenden"]
        case .enabled: words=["启用","啟用","Enabled","有効","활성화","Aktiv"]
        case .delete: words=["删除提醒","刪除提醒","Delete Reminder","リマインダーを削除","미리 알림 삭제","Erinnerung löschen"]
        case .save: words=["保存","儲存","Save","保存","저장","Sichern"]
        case .cancel: words=["取消","取消","Cancel","キャンセル","취소","Abbrechen"]
        case .noReminders: words=["尚未设置提醒","尚未設定提醒","No reminders","リマインダーがありません","미리 알림 없음","Keine Erinnerungen"]
        case .permission: words=["通知权限未开启，提醒不会送达。","通知權限未開啟，提醒不會送達。","Notifications are disabled. Reminders won't be delivered.","通知が無効なので、リマインダーは届きません。","알림이 꺼져 있어 미리 알림을 받을 수 없습니다.","Mitteilungen sind deaktiviert. Erinnerungen werden nicht zugestellt."]
        case .settings: words=["打开通知设置","開啟通知設定","Open notification settings","通知設定を開く","알림 설정 열기","Mitteilungseinstellungen öffnen"]
        case .notScheduled: words=["未安排通知，请检查权限或减少提醒。","未排定通知，請檢查權限或減少提醒。","Not scheduled. Check permission or reduce reminders.","未設定です。通知の許可や件数を確認してください。","예약되지 않았습니다. 권한이나 알림 수를 확인하세요.","Nicht geplant. Prüfen Sie die Berechtigung oder reduzieren Sie Erinnerungen."]
        case .limited: words=["系统仅能提前安排部分通知；定期打开应用补充安排。","系統僅能提前排定部分通知；請定期開啟 App 補充排程。","iOS can schedule only a limited number of upcoming notifications. Open the app periodically to schedule more.","iOS が事前に登録できる通知数には上限があります。定期的にアプリを開いて更新してください。","iOS는 예정된 알림 수를 제한합니다. 앱을 주기적으로 열어 추가 예약하세요.","iOS begrenzt geplante Mitteilungen. Öffnen Sie die App regelmäßig, um weitere zu planen."]
        case .next: words=["下次","下次","Next","次回","다음","Nächste"]
        case .expired: words=["已结束","已結束","Ended","終了済み","종료됨","Beendet"]
        case .invalid: words=["请选择未来时间、有效的重复日期和结束时间。","請選擇未來時間、有效的重複日期和結束時間。","Choose a future time and valid repeat days and end date.","未来の時刻、有効な曜日と終了日を選んでください。","미래 시간과 유효한 반복 요일 및 종료 날짜를 선택하세요.","Wählen Sie eine zukünftige Zeit, gültige Wochentage und ein Enddatum."]
        case .privacy: words=["通知仅提示记录，不显示指标名称、数值或备注。提醒保存在本机。","通知僅提示記錄，不顯示指標名稱、數值或備註。提醒儲存在裝置上。","Notifications only prompt you to record; metric names, values and notes are hidden. Reminders stay on this device.","通知には記録の案内のみ表示し、項目名・値・メモは表示しません。リマインダーは端末内に保存されます。","알림에는 기록 안내만 표시되며 지표 이름, 값, 메모는 숨겨집니다. 알림은 기기에 저장됩니다.","Mitteilungen erinnern nur ans Erfassen; Namen, Werte und Notizen bleiben verborgen. Erinnerungen bleiben auf dem Gerät."]
        case .monthRule: words=["按开始日期的每月同一天重复，不存在的日期（如2月30日）会跳过。","依開始日期的每月同一天重複，不存在的日期（如2月30日）會略過。","Repeats on the same day of the month as the start date. Missing days, such as February 30, are skipped.","開始日と同じ日付で毎月繰り返します。2月30日など存在しない日はスキップします。","시작 날짜와 같은 매월 날짜에 반복하며 2월 30일처럼 없는 날짜는 건너뜁니다.","Wiederholung am Kalendertag des Startdatums. Nicht vorhandene Tage (z. B. 30. Februar) werden übersprungen."]
        case .notificationTitle: words=["记录提醒","記錄提醒","Record reminder","記録リマインダー","기록 미리 알림","Erfassungserinnerung"]
        case .notificationBody: words=["该记录健康数据了。","該記錄健康資料了。","It's time to record your health data.","健康データを記録する時間です。","건강 데이터를 기록할 시간입니다.","Zeit, Ihre Gesundheitsdaten zu erfassen."]
        case .missingMetric: words=["指标当前不可用","指標目前無法使用","Metric is currently unavailable","この項目は現在利用できません","현재 사용할 수 없는 지표입니다","Messwert derzeit nicht verfügbar"]
        }
        return words[["zh-Hans":0,"zh-Hant":1,"en":2,"ja":3,"ko":4,"de":5][languageTag] ?? 2]
    }
}

struct MetricRemindersView: View {
    let metric:Metric
    @EnvironmentObject private var store:ReminderStore
    private struct EditRequest:Identifiable {
        let row:MetricReminder
        let isNew:Bool
        var id:UUID { row.id }
    }
    @State private var editing:EditRequest?
    @Environment(\.openURL) private var openURL
    private func add() {
        #if DEBUG && targetEnvironment(simulator)
        let minutes=ProcessInfo.processInfo.arguments.contains("-uiReminderTapQA") ? 2:5
        #else
        let minutes=5
        #endif
        let next=Calendar.current.date(byAdding:.minute,value:minutes,to:Date()) ?? Date().addingTimeInterval(300)
        editing=EditRequest(row:MetricReminder(metric:metric.id,start:next,weekdays:[Calendar.current.component(.weekday,from:next)]),isNew:true)
    }
    var body:some View {
        List {
            if store.authorization == .denied {
                Section {
                    Text(ReminderText.permission.text).foregroundStyle(.secondary)
                    Button(ReminderText.settings.text) {
                        if let url=URL(string:UIApplication.openNotificationSettingsURLString) {openURL(url)}
                    }
                }
            }
            Section {
                if store.items(metric.id).isEmpty {
                    Text(ReminderText.noReminders.text).foregroundStyle(.secondary)
                }
                ForEach(store.items(metric.id)) { row in
                    let next=row.occurrences(after:Date(),limit:1).first
                    HStack {
                        Button {
                            editing=EditRequest(row:row,isNew:false)
                        } label: {
                            VStack(alignment:.leading,spacing:5) {
                                Text(row.frequency.title).foregroundStyle(.primary)
                                    .font(.headline)
                                Text(row.start.formatted(date:row.frequency == .once ? .abbreviated : .omitted,time:.shortened))
                                    .foregroundStyle(.secondary)
                                if row.interval>1 && row.frequency != .once { Text(ReminderText.every.text+" × "+row.interval.formatted()).font(.caption).foregroundStyle(.secondary) }
                                if row.frequency == .weekly {
                                    Text(row.weekdays.sorted().map {Calendar.current.shortWeekdaySymbols[$0-1]}.joined(separator:", ")).font(.caption).foregroundStyle(.secondary)
                                }
                                if let end = row.end, row.frequency != .once { Text(ReminderText.ends.text+" · "+end.formatted(date:.abbreviated,time:.shortened)).font(.caption).foregroundStyle(.secondary) }
                                if row.enabled {
                                    if row.frequency != .once, let next { Text(ReminderText.next.text+" · "+next.formatted(date:.abbreviated,time:.shortened)).font(.caption).foregroundStyle(.secondary) }
                                    if next == nil { Text(ReminderText.expired.text).font(.caption).foregroundStyle(.secondary) }
                                    else if !store.busy && !store.scheduled.contains(row.id) { Text(ReminderText.notScheduled.text).font(.caption).foregroundStyle(.secondary) }
                                    else if !store.busy && !store.fullyScheduled.contains(row.id) { Text(ReminderText.limited.text).font(.caption).foregroundStyle(.secondary) }
                                }
                            }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("reminder-edit-"+row.id.uuidString)
                        Toggle(ReminderText.enabled.text,isOn:Binding(get:{row.enabled},set:{flag in
                            var updated=row;updated.enabled=flag
                            Task {await store.save(updated)}
                        })).labelsHidden().disabled(store.busy || (!row.enabled && next==nil))
                            .accessibilityIdentifier("reminder-enabled-"+row.id.uuidString)
                    }
                    .swipeActions(edge:.trailing) {
                        Button(role:.destructive) {Task {await store.remove(row)}} label:{Label(ReminderText.delete.text,systemImage:"trash")}
                    }
                }
                Button(action:add) {
                    Label(ReminderText.add.text,systemImage:"plus.circle.fill")
                }.accessibilityIdentifier("reminder-add").disabled(store.busy)
            } footer: {Text(ReminderText.privacy.text)}
        }
        #if DEBUG && targetEnvironment(simulator)
        .overlay(alignment:.bottom) {
            if ProcessInfo.processInfo.arguments.contains("-uiReminderQA") {
                Text(store.qaSummary).font(.caption2).accessibilityIdentifier("reminder-qa")
            }
        }
        #endif
        .navigationTitle(ReminderText.reminders.text)
        .navigationBarTitleDisplayMode(.inline)
        .task {await store.refresh()}
        .sheet(item:$editing) { request in
            ReminderEditor(draft:request.row,isNew:request.isNew)
        }
    }
}

struct ReminderEditor: View {
    @State var draft:MetricReminder
    var isNew:Bool
    @EnvironmentObject private var store:ReminderStore
    @Environment(\.dismiss) private var dismiss
    @State private var saving=false
    @State private var confirmDelete=false
    private var endBinding:Binding<Date> { Binding(get:{draft.end ?? draft.start},set:{draft.end=$0}) }
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    Picker(ReminderText.repeatLabel.text,selection:$draft.frequency) {
                        ForEach(ReminderRepeat.allCases){Text($0.title).tag($0)}
                    }.accessibilityIdentifier("reminder-repeat")
                    DatePicker(ReminderText.start.text,selection:$draft.start,displayedComponents:.date)
                        .accessibilityIdentifier("reminder-date")
                    DatePicker(ReminderText.time.text,selection:$draft.start,displayedComponents:.hourAndMinute)
                        .accessibilityIdentifier("reminder-time")
                    if draft.frequency != .once {
                        Stepper(ReminderText.every.text+": "+draft.interval.formatted(),value:$draft.interval,in:1...99)
                            .accessibilityIdentifier("reminder-interval")
                        if draft.frequency == .monthly { Text(ReminderText.monthRule.text).font(.caption).foregroundStyle(.secondary) }
                    }
                }
                if draft.frequency == .weekly {
                    Section(ReminderText.weekdays.text) {
                        ForEach(0..<7,id:\.self) { offset in
                            let day=(offset+Calendar.current.firstWeekday-1)%7+1
                            Toggle(Calendar.current.weekdaySymbols[day-1],isOn:Binding(get:{draft.weekdays.contains(day)},set:{flag in
                                if flag {draft.weekdays.insert(day)} else {draft.weekdays.remove(day)}
                            })).accessibilityIdentifier("reminder-weekday-"+String(day))
                        }
                    }
                }
                if draft.frequency != .once {
                    Section {
                        Toggle(ReminderText.end.text,isOn:Binding(get:{draft.end != nil},set:{flag in
                            draft.end=flag ? Calendar.current.date(byAdding:.day,value:30,to:max(draft.start,Date())) : nil
                        })).accessibilityIdentifier("reminder-end-toggle")
                        if draft.end != nil { DatePicker(ReminderText.ends.text,selection:endBinding,in:max(draft.start,Date())...,displayedComponents:[.date,.hourAndMinute]) }
                    } footer: {Text(ReminderText.limited.text)}
                }
                Section {
                    Toggle(ReminderText.enabled.text,isOn:$draft.enabled).accessibilityIdentifier("reminder-editor-enabled")
                    if !draft.valid() {Text(ReminderText.invalid.text).foregroundStyle(.secondary).font(.footnote)}
                }
                if !isNew {
                    Section {
                        Button(ReminderText.delete.text,role:.destructive){confirmDelete=true}
                            .accessibilityIdentifier("reminder-delete")
                    }
                }
            }.navigationTitle(isNew ? ReminderText.add.text:ReminderText.edit.text)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar{
                    ToolbarItem(placement:.cancellationAction){Button(ReminderText.cancel.text){dismiss()}.disabled(saving)}
                    ToolbarItem(placement:.confirmationAction){
                        Button(ReminderText.save.text) {
                            saving=true
                            var row=draft
                            if row.frequency == .once {row.end=nil;row.interval=1}
                            Task {await store.save(row);dismiss()}
                        }.disabled(!draft.valid() || saving).accessibilityIdentifier("reminder-save")
                    }
                }
                .interactiveDismissDisabled(saving)
                .confirmationDialog(ReminderText.delete.text,isPresented:$confirmDelete,titleVisibility:.visible){
                    Button(ReminderText.delete.text,role:.destructive){saving=true;Task {await store.remove(draft);dismiss()}}
                }
        }
    }
}

struct ReminderRoot<Content:View>:View {
    @StateObject private var store:ReminderStore
    let content:()->Content
    init(preferences:UserDefaults,@ViewBuilder content:@escaping ()->Content) {
        _store=StateObject(wrappedValue:ReminderStore(preferences:preferences))
        self.content=content
    }
    var body:some View { content().environmentObject(store) }
}
