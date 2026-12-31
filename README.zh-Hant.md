<img alt="HealthMore" src="docs/branding/icon-readme.png" width="96" height="96">

# 衡記 - 補全健康記錄

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md)

<!-- distribution-links:start -->
**免費下載**

<a href="https://apps.apple.com/app/id6853467463"><img src="assets/badges/app-store-zh-tw.svg" alt="從 App Store 下載" width="109" height="40"></a> <a href="https://play.google.com/store/apps/details?id=com.ct106.healthmore"><img src="assets/badges/google-play-zh-tw.png" alt="Google Play 立即下載" width="135" height="40"></a> <a href="https://healthmore.ct106.com/download/healthmore.apk?v=9"><img src="assets/badges/android-apk.svg" alt="下載 Android APK" width="135" height="40"></a>

App Store 審核中 · Google Play 尚未發布
<!-- distribution-links:end -->

**1.0 首發版本準備發布，商店公開狀態以實際審核結果為準。App 可離線使用，不收集使用統計或上傳健康記錄。**

衡記不收集使用統計，也不向伺服器傳送健康記錄或裝置識別碼。iOS 和 Google Play 版不會主動連網。Android 官網 APK 僅在你主動點選「檢查更新」時，向 https://healthmore.ct106.com/download/update_android.json 發出 HTTPS GET 請求，只取得版本資訊；伺服器一般連線日誌可能包含 IP 位址及 User-Agent。沒有背景連網。選擇下載新版時，由系統瀏覽器下載。

iOS 與 Google Play 版透過各自商店更新。官網 Android APK 版可在設定中主動檢查更新，點選下載後由系統瀏覽器下載。此操作僅取得版本資訊。不同管道的 APK 簽章可能不同，請沿用原安裝管道更新；不要為了切換管道解除安裝 App，以免遺失本機記錄，請先做好加密備份。

目前官網下載版 1.0（建置 9）包含 100 項補充指標。在支援的系統指標輸入頁面，你可明確選擇儲存至 Apple 健康或 Health Connect，並依系統提示授權相關類型寫入。系統儲存該記錄，App 不另存副本；編輯或刪除既有系統記錄請在原健康 App 操作。部分結構化記錄須另行授權讀取，依系統支援於裝置內查看。不會自動寫入或連網。

補全系統健康未記錄的指標。 尿酸、肌酐、肝功能、血脂……手動補足系統健康中缺少或不易輸入的健檢與化驗數值，也可連接 Apple 健康或 Health Connect，集中檢視既有紀錄與長期趨勢。

## 為健檢與化驗報告而設計

- **100 項補充化驗指標** — 涵蓋血常規、肝腎功能、血脂、炎症等 14 類化驗指標，可按名稱或縮寫搜尋。啟用系統健康資料後還能檢視本平台支援的指標，也可建立自訂指標。
- **連接系統健康** — 系統健康資料顯示預設關閉。 可選擇連接 Apple 健康（iOS / iPadOS）或 Health Connect（Android），經授權讀取支援的指標，將既有記錄與手動記錄一同檢視。
- **歷史與趨勢** — 透過日、週、月、半年及年檢視趨勢，查看或編輯每筆原始記錄。
- **資料由你掌控** — 無須帳號，資料留在裝置上。可手動匯出加密備份，並在另一裝置合併匯入。 App 可完全離線使用，不傳送使用統計。 可在設定中啟用 App 鎖定，防止他人直接查看記錄。
- **獨立資料匯出** — 依時間、指標及來源產生 PDF 健康報告、Markdown 分析文件、CSV、XLSX、JSON 或 PNG 分享卡，全部在裝置上處理。
- **記錄提醒與通知** — 為每個指標設定多筆本機記錄提醒，支援單次及自訂按日、週、月重複；點選通知開啟對應指標的記錄入口。可隨時暫停、啟用、編輯或刪除，不需要連網。

僅供個人記錄，不提供醫學診斷或治療建議。

## 記錄提醒與通知

在指標詳細資料中新增提醒，設定日期與時間，選擇單次、每天或每 N 天、每週或每 N 週（選星期）、每月或每 N 月（選日期），重複提醒還可設定結束日期。可啟停、編輯或刪除每筆提醒，點選通知進入對應指標的記錄入口。提醒在裝置上排定，不傳送健康資料。iOS 僅能事先排定部分非系統原生支援的重複提醒，需定期開啟 App 補充排程；Android 的通知與準時提醒受系統權限及系統限制影響。

## 開發與建置

- iOS / iPadOS 17+：在 Xcode 開啟 `ios/HealthMore.xcodeproj`，選擇 HealthMore 與 iPhone 或 iPad 模擬器。
- Android 10+：在 Android Studio 開啟 `android/`，使用 JDK 17 / API 36。

```sh
cd android
./gradlew assembleDebug
```

## 測試與資料規約

量測資料保留原值和原單位；標準值為原值乘單位係數。只合併匯入，不覆蓋舊資料；無自動同步。

```sh
swift scripts/generate.swift
python3 scripts/test_catalog.py
python3 scripts/test_localizations.py
python3 scripts/build_healthmore_site.py
python3 scripts/test_website.py
```

- [加密備份與交換規格](docs/transfer.md)
- [需求與界面驗收（中文）](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)
- [Website](zh-Hant/index.html) · [使用指南](zh-Hant/guide/index.html) · [隱私聲明](zh-Hant/privacy/index.html) · [幫助與支援](zh-Hant/support/index.html)

## 小工具與捷徑

每個小工具只顯示一個指標。iOS 長按並編輯小工具來選取指標，Android 新增時選取。檢視多個指標請新增多個小工具。點讀數看詳情，點加號輸入。Android 可長按圖示，iOS 可在「捷徑」搜尋衡記，儲存或查詢本機記錄。iOS「快速記錄」接收指標與數值，直接以目前時間新增記錄，無須開啟 App。未指定單位時使用該指標的偏好單位。另可指定時間儲存測量記錄。

新增小工具後，他人可能看到所選指標名稱、本機讀數與時間。小工具可顯示已連接且獲授權的系統健康讀數，僅在本機保留有限的顯示預覽，不寫入本機記錄庫。應用程式鎖會關閉顯示並阻止捷徑讀寫。請留意其他捷徑動作如何使用查詢結果。
