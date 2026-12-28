<picture><source media="(prefers-color-scheme: dark)" srcset="docs/branding/icon-dark.png"><img alt="HealthSet" src="docs/branding/icon-light.png" width="96" height="96"></picture>

# 健康集 / HealthSet

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md)

**目前為開發版本，尚未在商店發布。App 可離線使用，不發起網路請求、不收集使用統計或上傳健康記錄。**

補全系統健康未記錄的指標。 尿酸、肌酐、肝功能、血脂……手動補足系統健康中缺少或不易輸入的健檢與化驗數值，也可連接 Apple 健康或 Health Connect，集中檢視既有紀錄與長期趨勢。

## 為健檢與化驗報告而設計

- **74 項補充化驗指標** — 涵蓋血常規、肝腎功能、血脂、炎症等 12 類化驗指標，可按名稱或縮寫搜尋。啟用系統健康資料後還能檢視本平台支援的指標，也可建立自訂指標。
- **連接系統健康** — 系統健康資料顯示預設關閉。 可選擇連接 Apple 健康（iOS）或 Health Connect（Android），經授權讀取支援的指標，將既有記錄與手動記錄一同檢視。
- **歷史與趨勢** — 透過日、週、月、半年及年檢視趨勢，查看或編輯每筆原始記錄。
- **資料由你掌控** — 無須帳號，資料留在裝置上。可手動匯出加密備份，並在另一裝置合併匯入。 App 可完全離線使用，不傳送使用統計。 可在設定中啟用 App 鎖定，防止他人直接查看記錄。

僅供個人記錄，不提供醫學診斷或治療建議。

## 開發與建置

- iOS 17+：在 Xcode 開啟 `ios/HealthSet.xcodeproj`，選擇 HealthSet 與 iPhone 模擬器。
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
python3 scripts/build_healthset_site.py
python3 scripts/test_website.py
```

- [加密備份與交換規格](docs/transfer.md)
- [需求與界面驗收（中文）](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)
- [Website](zh-Hant/index.html) · [使用指南](zh-Hant/guide/index.html) · [隱私聲明](zh-Hant/privacy/index.html) · [幫助與支援](zh-Hant/support/index.html)
