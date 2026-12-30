# 健康益界面验证

[打开离线图册](screenshots/index.html) · [iOS 原图](screenshots/ios/) · [Android 原图](screenshots/android/)

图册覆盖当前原型的摘要、设置、浏览、搜索、创建数值指标、指标详情、历史、添加、编辑、单位与日期时间选择、删除确认，以及空状态、无效输入与深色模式。每组左侧为 iOS，右侧为 Android。使用模拟测量数据，不能作为健康判断依据。

## 验证环境

- iPhone 17e 模拟器，iOS 27.2。SwiftData 使用独立的内存数据库。通过 XCUITest 操作并保存原始附件。深色用例指定 SwiftUI 深色外观。
- Android 15 模拟器，使用本地 Pixel Tablet 镜像的只读实例，调整为 1080 × 2340、420 dpi 竖屏。通过 ADB 操作，读取控件树、保存 PNG 并检查实际画面。Room 的两项回归测试使用内存库，另一项在临时模拟器填入演示记录。
- 图册主要展示简体中文。Android 另检查了繁体中文和英文的摘要、数值与时间格式。

## 数据与操作

| 检查项 | 核对方式 |
|---|---|
| 空状态 | 首次打开、无记录详情、单点图表、移除所有置顶、无搜索结果 |
| 录入 | 62.5 kg、空值与非法数字、选择日期时间、修改备注、删除确认和删除后列表 |
| 浏览 | 新建 Mood、以 LDL 检索低密度脂蛋白胆固醇、无结果反馈 |
| 摘要 | 快捷记录、置顶与取消、隐藏最近记录、从设置返回 |
| 历史 | 同一组 9 个体重样本，间隔 2 天。月视图均值 63.233 kg，最近 7 天 4 条均值 62.875 kg |
| 混合单位 | 138 lb 按每磅 0.45359237 kg 换算，图表读数 62.5957 kg，历史保留 138 lb |
| 持久化 | Android 强制停止后重开，编辑后的备注仍在。iOS 的界面测试使用内存库，未据此判断跨启动持久化 |
| 共享配置 | 101 个指标 ID 唯一，26 个换算规则检查，Lp(a) 不使用固定摩尔质量系数 |

## 验证边界

本次针对现有可运行界面。未进行真机测试、全部字号与辅助功能组合、所有机型横竖屏覆盖或大数据压力测试。系统健康平台、批量模板等尚未实现的页面未纳入图册。

## 本轮结果

iOS 分批运行 7 个 XCUITest 用例，均通过。首次 6 项回归后补测了设置切换、图表选点与混合单位。点选 12 月 16 日后显示 63.7 kg，新增 138 lb 后显示最新值 62.5957 kg。Android 的记录生命周期、重复键保护和演示数据写入均通过，显示精度调整后另复跑前两项。浏览器检查了图册图片的加载、放大、前后切换及关闭。

## 趋势图调整

两端的时间选择器仅保留日、周、月、半年、年，默认月视图。以设备本地日历的明天零点为右侧开区间端点，向前取 1 日、7 日、1 个月、6 个月或 12 个月。标题读数为当前区间的算术平均值，点选或拖动后显示最近的真实测量值。仅一个数据点时直接显示测量值。图下历史记录独立于图表范围。

本轮使用 12 月 12 日至 28 日的 9 条体重记录。半年和年视图中左侧留白对应没有记录的日期。两端点选 12 月 16 日均显示 63.7 kg。

## 导入与导出

两平台通过系统文件选择器导出 JSON 并再次导入；iOS 预览 27 条重复、0 新增；Android 导出 JSON 内容与导入源一致，重复的 2 条正确跳过。新增 6 组界面截图，图册共 38 组、76 张真实模拟器截图。

## 多语言补测

简体、繁体、英语之外新增日语、韩语、德语。双端编译成功；iOS XCUITest 验证新增三语的摘要、浏览、体重、设置及最近记录开关；Android 直接通过 adb instrumentation 验证本地化目录、搜索和动态导入提示。共享覆盖脚本确认每种新增语言均覆盖 207 个界面、指标及分类键，保留 101 个指标 ID 和 26 项单位换算。尚未做每个界面的三语视觉校对或真机验收。

## 桌面小组件和系统快捷操作

- iOS 使用 HealthMore scheme 在专用模拟器执行 xcodebuild build。检查包内 HealthMoreWidget.appex 和 Metadata.appintents/extract.actionsdata，确认包含五个可发现的动作。真机签名需要为两个 target 配置 group.com.ct106.healthmore。
- HealthMoreUITests/Flows/testDesktopActions 使用内存库和合成数据依次验证写入、最新值、时间区间、快照、应用锁阻止写入和录入页。首次运行截图确认已进入尿酸录入页，XCTest 查找 input 超时。testQuickAndPinnedEditors 首轮未找到 done-edit-list。两项均以复测结果为准。
- Android API 35 执行 ./gradlew assembleDebug assembleDebugAndroidTest，安装后用 am instrument 运行 DesktopTest 和 AppSecurityStateTest，3 项通过。检查 dumpsys appwidget 注册和两种宽度的 Glance RemoteViews。用 am start -n com.ct106.healthmore/.MainActivity 分别指定 -a com.ct106.healthmore.ADD 和 -a com.ct106.healthmore.OPEN，均附加 --es metric UA，确认首次引导后打开录入页和再次启动进入详情页。
- python3 scripts/test_catalog.py、python3 scripts/test_localizations.py、python3 scripts/test_website.py 通过。尚未在实体桌面验证不同启动器、深色布局、系统刷新延迟、Siri 语音调用与锁定后缓存消失时间。检测模板尚无录入入口。

### 独立选择小组件指标

设置 → 小组件指标。各尺寸共用一份有序列表，最多显示五项。已开启桌面显示的旧版本首次迁移时复制快速记录前五项。随后增删、排序和清空互相独立。

- iOS 模拟器执行 xcodebuild test -only-testing:HealthMoreUITests/Flows/testWidgetSelection 通过。分两次键入 U、A，断言首键和连续内容，添加尿酸后关闭并重开列表，验证选择保留再移除。截图确认添加后搜索文本、光标及键盘仍在。
- Android API 35 运行 am instrument -w -e class com.ct106.healthmore.DesktopTest com.ct106.healthmore.test/androidx.test.runner.AndroidJUnitRunner，两项通过，覆盖一次性迁移、快速记录独立性、顺序与清空、快捷入口、隐私判断和两种宽度的 Glance 渲染。
- 两端 Debug 构建以及 scripts/test_localizations.py 和 scripts/test_website.py 通过。未实测中日韩输入法组合、手动调整选区、Android 搜索焦点、真机桌面刷新及拖动排序。

### iOS 快捷指令直接写入

本次取代上文五动作与跳转录入页的旧验收方式。构建产物 Metadata.appintents/extract.actionsdata 中，快速记录、保存测量记录、最新值和时间范围查询四个可发现动作的 openAppWhenRun 均为 false。小组件专用 DesktopOpen 不对快捷指令公开。

xcodebuild test -only-testing:HealthMoreUITests/Flows/testDesktopActions 在 iOS 模拟器通过。使用内存库直接执行 perform，确认指定时间保存、最新值与范围读取、快速记录按当前时间和偏好单位新增且保留原记录、无效单位及应用锁拒绝写入、没有发送页面跳转请求或呈现输入框。未从真机 Siri 或系统快捷指令 App 进行冷启动端到端验证。网站和本地化检查通过。

### 每个小组件独立选择单项

此版本替代上文的共用五项列表，所有尺寸只显示本实例的一个指标。旧实例需重新选择。iOS 使用系统编辑小组件，Android 添加时配置，支持重新配置的启动器还可再次编辑。

- iOS 模拟器 xcodebuild test -only-testing:HealthMoreUITests/Flows/testDesktopActions 通过，覆盖指定单项、无选择、指标删除及锁定。检查扩展提取的 App Intents 元数据，WidgetChoice 只有一个 metric 参数。未在 iPhone 主屏幕实际编辑两个实例。
- Android API 35 的临时只读模拟器运行 DesktopTest，3 项通过。临时授予 appwidget grantbind 后用 -e widgetHost true 绑定两个独立实例，从配置页分别选择 UA 和 ALT，再将第一个改为 Cr，确认第二个仍为 ALT。测试清理实例并撤销绑定权限。另验证删除单项、隐私锁和两种宽度的 Glance 渲染。
- Android 搜索测试通过无障碍设置文本，未覆盖真实中日韩输入法组合、首键、选区与切换焦点。未覆盖各厂商启动器。六语言网站与本地化检查通过。

### 小组件数值与单位

iOS 模拟器 testDesktopActions 通过，验证快照单独传递本地化单位，无记录时不带单位。SwiftUI 首行基线对齐，大号粗体数字配常规次要色单位。未进行 iOS 主屏幕截图验收。Android API 35 的 DesktopTest.widgetUnitTypography 使用合成尿酸读数和 Glance RemoteViews 在 136、160、320 dp 宽度渲染，检查单位字号小于数值、可见且第一行没有省略。人工检查 136 和 320 dp 渲染，微摩尔/升完整显示。此轮未运行需绑定权限的双实例用例。

### 更名后的官网截图与站点验证

新 bundle/application ID `com.ct106.healthmore`，新版 `HealthMoreUITests/Flows/testWebsiteLocalizedExamples` 在 iPhone 17e 27.2 专用模拟器运行通过（129.424 秒），导出六语 12 张真实附件；Android API 35 专用模拟器 `com.ct106.healthmore.WebsiteScreenshotTest` 英语及其余五语测试均通过（13.743 / 54.007 秒），导出 12 张真实截图。导入脚本确认 24 张有效、独立且图像字节与网站资产一致。未使用真实用户记录。站点 26 页 SEO 与本地链接验证、38 组历史图册验证通过；隔离 Chrome 实测 6 语 × 4 页面 × 320/390/1440 × 浅/深模式 = 144 组，导航、品牌、图像解码、无溢出及新 canonical 均通过。历史图册截图保留原验收画面，勿作为新版本截图。

### 血压搜索与本地录入

iOS 模拟器 testBloodPressureSearch、testDesktopActions 通过。搜索血压仅出现一个组合指标，双值保存后显示 128/85。使用构造的 HKCorrelation 验证读取，模拟器验证快捷录入和三种备份往返。
Android API 35 的投影、交换、语言、输入法和图表等测试共 35 项通过。未实测真实设备健康数据或中日韩输入法候选流程。

## 2026-12-29 全量回归与用户现场反馈

- Android 完整原生 instrumentation：51/51；Lint 0 errors（将受限制的 Glance 颜色重载替换为公开 API）；六语实际搜索、备份界面共 12 张截图。小组件宿主实际绑定后撤销临时测试授权。使用隔离 AVD 和合成数据，未操作用户手机。Android 历史图表后续专项 9/9：日历边界、夏令时和实际横滑空历史、当前边界，数据编辑与导出复测通过。
- iPhone Duo 展开式关键 UI 全套 8/8：适配与草稿、筛选、日期范围持久、首次键入、快速/置顶编辑、逐格式真实导出、预设再生成、等高卡片。导出每格式真实文件、27 条记录的 JSON/CSV/XLSX ID 一致；数据筛选与预设复导仅当日一个指标及主动选定备注。`scripts/test_report_ui_artifacts.py` 可校验测试运行目录，禁止指向正式数据目录。
- 系统健康反馈：原实现对全部读取结果整体替换，临时不成功会丢失前次结果；已改成每种指标分别判定更新、明确不可访问、临时失败。成功空结果是权威的；临时失败保留仅内存中已读取记录并显示提示；明确不授权或关闭系统健康时清除，不把缓存写进普通本地记录/备份。系统健康主动选择由一处持久偏好写入，摘要与详情共享状态。iPhone 17 同 Bundle ID 覆盖安装并启动，未删除或重置数据，实际设备仍需用户观察旧问题是否再现。
- Duo 专项：系统健康开关在开启/关闭后分别重启均保留；原有隐藏/还原、空访问、失败访问回归通过；模拟临时 HealthKit 读取失败后，血糖与血压仍有实际详情和搜索结果；报告逐次授权实际文件验证为 27 本地 vs 27 本地 + 6 模拟系统数据，取得系统记录无需额外权限。本机 HealthKit 合成样本测试验证实际血糖转换、血压相关性、跨天与 DST，以及临时失败、明确无数据和拒绝的分类。
- 图表：模拟器实际右滑到上月、左滑返回、禁止未来测试通过；无需拖动来选择数据点，点击选择保留。局部日期窗口使用 Calendar 计算，变换粒度保留浏览日期，历史数据按需读取。
- 双端功能和导出采用模拟记录，不能替代物理设备上的 HealthKit/Health Connect 实际历史授权、真实生物识别、第三方分享服务兼容性与真实输入法所有情形。构建产物无直接应用联网接口/Android INTERNET 权限，不等于保证 iOS 区域性无线数据权限弹窗永不出现。
- 2026-12-29 后续：使用独立 UUID 的真实磁盘 SwiftData + UserDefaults 测试保存尿酸 382 与备注、置顶，跨进程重启核对；删除并再次重启确认不恢复已删记录且置顶偏好保留。Duo 完整测试通过，未读正式数据库。图表空的上一年也可滑回当前年。
- 年报高频数据回归：iOS 真实模拟器合成 216,777 条（活动强度 55,663；心率 161,114），月聚合每个系列最多 13 个点（测试范围跨 13 个自然月），保留原始计数与范围，实际 PDF 2 页、PNG 合计约 1.1 秒（包含构造合成数据）；非对真实设备 HealthKit 查询时长的承诺。Android 合成 55,663 条、12 月聚合：生成 PDF 278ms、PNG 75ms（单指标、压缩报告），实测中文报告与图表。两端固定顶部导出入口、生成任务与预览解码后台执行，预览关闭返回配置；机器协议原始数据约定不变。

### 2026-12-29 扩大验收（桌面入口、报告和历史）

- iPhone Air 全量 41 个用例中 40 个首次通过；额外语言用例因搜索键盘遮挡导航的测试定位问题修正后，单项真实界面复测通过。Duo 核心 8/8 用例、重启持久化、历史横滑、系统数据选择及临时故障独立回归通过；iPhone 17 已覆盖安装带详细导出错误的新版本。
- 最新 iOS 导出 UI 6 个用例：五项首次通过，方图说明的界面自动化需下滚到实际说明，修正后单项通过。31 项真实合成数据触发可见提示，不产生截断报告；6 种实际文件打开预览检查通过。Android 51 项全量回归通过，导出后续压力及布局错误专项均通过。双端全部使用合成数据；JSON、CSV、XLSX 216,777 个原始记录的身份与数值逐条校验一致。
- Android Pixel Launcher 隔离 AVD 中实际长按图标并点击快捷记录及打开详情；从系统小组件列表添加，选择尿酸，显示 382，点击 + 后写入 399，回到桌面确认 399 和趋势自动刷新，点击小组件进详情。真实运行测试，不仅验证源码或模拟 RemoteViews。截图均保留；转场黑屏截图不纳入验收。
- 目录、单位、聚合、HealthKit 映射、六语言、本地网站共 6 个脚本于最新源代码再次通过。223 指标、74 个补充指标的 444 条多语言说明、122 个 HealthKit 数值类型映射、26 HTML 页面和 24 张真实语言匹配截图均完成检查。
- iPhone Air 系统桌面实测：通过真实 SpringBoard 添加应用小组件（测试时为旧中文品牌）、编辑选择尿酸，显示 321 μmol/L；点击读数打开指标详情，点击小组件快速记录并输入 334，保存后回到桌面约 2 秒实际时间线刷新为 334，App Group 测试快照保留两条记录。截图为真实系统桌面与编辑界面。未触及用户物理手机的健康记录。
- iOS 系统快捷指令实际目录识别四个可用操作（保存测量记录、快速记录、当地最新值、范围记录查询），弹出实体选择器，搜索 UA 返回尿酸及尿白蛋白肌酐比等真实目录。四个 AppIntent 的直接 perform 测试通过，但 Shortcuts 系统 App 的 XCUITest 在键盘/idle quiescence 阶段卡住，未能认证从系统 App 执行到持久写入的完整链路；不能声称真机 Siri/快捷指令已经端到端通过。仅影响外部系统 UI 自动化验证，未确认生产故障。
- 两个隔离测试环境（Android AVD 与 iPhone Air）已关闭，原有设备与生产数据保留。所有测试及修复未提交/推送 GitHub，未发布到商店。


### 2026-12-29: PNG auto-pagination, report language, and Settings data transfer

- Removed fixed metric-count caps on both platforms. Synthetic native render checks cover 55/133 populated metrics and small single-page reports. iOS used 4/9 vertical pages and 28/67 square pages (actual trend charts); Android 2/5 vertical pages and 11/27 square pages. Every metric ID is present exactly once; actual PNG headers and sizes match manifests. The number of pages varies with content and layout, rather than a metric cap.
- Actual iOS XCUITest 55- and 133-metric export paths passed; page navigation, retaining configuration, and opening the native multi-item share sheet verified. 55-metric UI export saved four real files through Files, independently verified byte-identical to the originals. Android isolated simulator two independent UI cases passed (41.368 s), including native share-all, actual SAF folder save and SHA-256 verification of all five pages, preview navigation and returning to configuration. No third-party share was sent.
- Report Markdown UI defaults to English for English app, switching explicitly to Chinese and back to app language works on both platforms; native generated files verify localized fields/metrics/units. User-entered notes retain their original text.
- Backup/import/export returned to Settings. On iOS, three separate actual system Files export→empty store→import/merge→duplicate rejection tests passed: CSV (65.162 s), encrypted backup (75.583 s), JSON (63.004 s). Each had 27 synthetic records with real restored value; incorrect password rejected and HSET1 authenticated independently. Android performed the actual system export/delete/import/recovery path for encrypted backup, JSON and CSV, checks restored UUID, value, unit, timestamp and note, wrong password rejection, duplicate import skipped. Tests used isolated synthetic stores only.
- Six-language website guide and translations updated, static website checks pass. No publication or physical-device installation performed for this revision.

### 更新送审候选的系统健康验收边界

当前开发实现中，系统健康默认关闭，已有系统记录保持只读。受支持的系统指标用户主动新增并确认保存时，按类型申请原生写入权限并仅写入 Apple 健康或 Health Connect，不另存应用数据库；关闭或拒绝权限不得继续写入。结构化系统记录需单独授权对应类型，按原结构只读展示，不冒充数值图表或复制成本地记录。此段描述实际代码的验收目标，具体签名版本及设备测试结果以原生团队测试记录为准。
