<img alt="HealthMore" src="docs/branding/icon-readme.png" width="96" height="96">

# 衡记 - 补全健康记录

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md)

<!-- distribution-links:start -->
**免费下载**

<a href="https://apps.apple.com/app/id6853467463"><img src="assets/badges/app-store-zh-cn.svg" alt="从 App Store 下载" width="109" height="40"></a> <a href="https://play.google.com/store/apps/details?id=com.ct106.healthmore"><img src="assets/badges/google-play-zh-cn.png" alt="去 Google Play 商店下载" width="135" height="40"></a> <a href="https://healthmore.ct106.com/download/healthmore.apk?v=9"><img src="assets/badges/android-apk.svg" alt="下载 Android APK" width="135" height="40"></a>

App Store 审核中 · Google Play 尚未发布

衡记不收集使用统计，也不向服务器发送健康记录或设备标识。iOS 和 Google Play 版不会主动联网。Android 官网 APK 仅在你主动点击「检查更新」时，向 https://healthmore.ct106.com/download/update_android.json 发出 HTTPS GET 请求，只获取版本信息；服务器普通连接日志可能包含 IP 地址和 User-Agent。没有后台联网。选择下载新版时，由系统浏览器下载。

iOS 与 Google Play 版通过各自商店更新。官网 Android APK 版可在设置中主动检查更新，点击下载后由系统浏览器下载。此操作仅获取版本信息。不同渠道的 APK 签名可能不同，请沿用原安装渠道更新；不要为了切换渠道卸载应用，以免丢失本地记录，先做好加密备份。

当前官网下载版 1.0（构建 9）包含 100 项补充指标。在受支持的系统指标录入页面，用户可明确选择保存到 Apple 健康或 Health Connect，并在系统权限提示中授权该类型写入。系统存储这条记录，应用不另存一份；编辑、删除已有系统记录请在来源健康应用操作。某些结构化记录需单独授权读取、依系统支持在本机查看。不会自动写入或联网。
<!-- distribution-links:end -->



补充系统健康未覆盖或不便录入的化验指标 · Lab & Health Metrics

提供 100 项补充化验指标，涵盖血常规、肝肾功能、血脂、炎症等 14 类报告项目，集中查看长期趋势，也可创建自定义指标。衡记是系统健康应用的补充，不替代医学诊断。系统健康数据显示默认关闭，首次启动可选择开启，随后可选连接 Apple 健康（iOS / iPadOS）或 Health Connect（Android），经授权只读支持的既有记录，与手动记录一起查看。关闭后仅显示补充及自定义指标，不查询系统健康、不提示连接；本机记录、置顶和系统权限均保留，设置中可重新开启。平台数据仅在设备内存中用于展示和用户明确要求的本地报告，仅在用户明确保存并得到授权时写入来源平台，不上传，不进入应用数据库或完整迁移备份。应用的健康记录功能可完全离线使用，不收集使用统计，也不向服务器发送健康记录或设备标识。用户选择的文件存储服务及系统备份由相应服务独立管理。

1.0 首发版本准备发布，商店公开状态以实际审核结果为准。支持简体中文、繁体中文、英文、日语、韩语、德语，随系统/应用语言切换；所有内置指标及界面均已提供对应译文。支持按分类浏览、搜索、快速记录、置顶、创建数值指标、记录数值与备注、查看历史和趋势、编辑记录、确认删除、设置摘要显示内容。手动记录保存在本地数据库；已授权的系统健康数据仅在设备内存中展示。支持手动记录的离线加密备份和双端合并导入，不提供跨平台自动同步。详见[手动备份与换机](docs/transfer.md)。

## 独立导出

底部「导出」提供 PDF 健康报告、Markdown 分析文档、CSV、XLSX、JSON 和 PNG 分享卡的本地生成入口。按时间、指标、来源与适用选项配置，预览、保存或分享文件；默认只包含本机记录且排除备注，系统健康记录需要用户明确选择。普通报告与原有 AES-256-GCM 加密完整备份及合并恢复分开。详见 [报告导出协议](docs/export-protocol.md)。

<!-- record-reminders:start -->
## 记录提醒与通知

每个指标可设置多条本地记录提醒。在指标详情中添加提醒，设置日期和时间，选择单次、每天或每 N 天、每周或每 N 周（选星期）、每月或每 N 月（选日期），重复提醒还可设置结束日期。可启停、编辑或删除每条提醒，点击通知进入相应指标的记录入口。提醒在设备上安排，不需要联网，也不发送健康数据。iOS 仅能提前排定部分非系统原生支持的重复提醒，需定期打开 App 补充安排；Android 的通知和准时提醒受系统权限及系统限制影响。
<!-- record-reminders:end -->

## 本地开发

- iOS / iPadOS 17+ · 用 Xcode 打开 `ios/HealthMore.xcodeproj`，选择 HealthMore 和 iPhone 或 iPad 模拟器。
- Android 10+ · 用 Android Studio 打开 `android/`，或在该目录执行 `./gradlew assembleDebug`。使用 JDK 17 和 Android SDK 36。
- 共享指标 · 修改 `shared/catalog.txt` 后在仓库根目录执行 `swift scripts/generate.swift`，再运行 `python3 scripts/test_catalog.py` 和 `python3 scripts/test_localizations.py`。发布后保留既有 ID 和标准单位。其他语言的界面、指标和分类译文放在共享的 `shared/metrics/translations.json`，不改变指标 ID 或数据格式。繁体术语由转换生成，仍须校对。

## 数据约定

`shared/metrics/v1.json` 的名称和分类依次对应简体、繁体、英文。每个指标独立定义单位系数，标准值等于录入值乘以所选单位的系数。保留原值和原单位，图表使用标准值。当前仅支持乘法换算。记录时间在 Android 以 Unix 毫秒表示，在 iOS 使用 Date。

## 进度

完整范围见 [产品需求](docs/requirements.md)。下一阶段包括非数值类型、分类管理、参考范围、批量模板及自动备份。已支持可选应用锁（默认关闭），启用后通过系统验证解锁、冷启动和后台返回时重锁；仅为本地访问防护，不等同数据加密。目前不提供跨端自动同步。模拟器验证不能替代真机验收。

## 界面与回归测试

- [双端截图图册](docs/screenshots/index.html) 直接用浏览器打开。原始 PNG 在同目录的 ios 和 android 子目录。更换截图后在仓库根目录运行 `python3 scripts/gallery.py`。
- iOS 在 Xcode 中选择 HealthMore 和 iPhone 或 iPad 模拟器，按 ⌘U。测试通过内存数据库和独立偏好设置运行，截图保存在测试附件中。
- Android 在一次性模拟器上运行 `cd android && ./gradlew connectedDebugAndroidTest`。数据库回归测试使用内存库。截图用例需显式指定 instrumentation 参数 `fixtures=yes`，仅在空记录的模拟器中使用，会写入 27 条演示记录并设置置顶项。

## 官网与声明

[官网预览](zh-Hans/index.html) · [使用指南](zh-Hans/guide/index.html) · [隐私声明](zh-Hans/privacy/index.html) · [帮助与支持](zh-Hans/support/index.html)。官网地址：[healthmore.ct106.com](https://healthmore.ct106.com/)。应用尚未在商店发布。

```sh
python3 scripts/build_healthmore_site.py
python3 scripts/test_website.py
python3 -m http.server 8000 --bind 127.0.0.1
```

## 小组件与快捷指令

每个小组件只显示一个指标。iOS 长按小组件，轻点「编辑小组件」选指标。Android 添加时选择。查看多个指标请添加多个小组件。点读数查详情，点加号录入。Android 可长按应用图标，iOS 可在「快捷指令」中搜索衡记，保存或查询本地记录。iOS「快速记录」接收指标和数值，直接按当前时间新增记录，无需打开 App。未指定单位时使用该指标的偏好单位。要指定时间，请用「保存测量记录」。

添加小组件后，他人可能看到所选指标名称、本地读数和时间。小组件可显示已连接且获授权的系统健康读数，仅在本机保留有限的显示预览，不写入本地记录库。应用锁会关闭桌面显示并阻止快捷指令读写。请留意其他快捷指令动作如何使用查询结果。

## 血压

一次输入收缩压和舒张压，共用测量时间和备注。原有单项记录保留，不自动配对。系统数据只读。
