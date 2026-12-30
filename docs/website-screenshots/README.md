# 官网专用原生截图（合成数据）

每个支持语言（简体中文、繁体中文、英语、日语、韩语、德语）分别提供四张原生截图，目录为 `<locale>/ios/` 与 `<locale>/android/`。

- iOS `08-summary.png`：当时版本的 HealthMore 摘要原生界面，iPhone 17e Debug 模拟器使用 `-uiTest -labFixtures -annualLabFixtures` 隔离内存数据库运行。本次由新版 `HealthMoreUITests/Flows/testWebsiteLocalizedExamples` 捕获，亦可用 `scripts/capture_website_ios_summaries.sh` 单独补拍摘要；所有尿酸、ALT、肌酐均为虚构示例值。
- iOS `11-detail.png`：同一实验室虚构数据的一年趋势图，`Flows/testWebsiteLocalizedExamples` 真正运行六语言界面并选择年视图，XCUITest 附件导出。
- Android `13-browse.png` / `34-backup.png`：`WebsiteScreenshotTest` 仅在专用模拟器显式 `websiteFixtures=yes` 且本地记录为空时运行，设置应用语言、插入并在结束后移除三条明确命名的虚构记录，实际展示肾功能搜索（新语义色）和带新版品牌的加密备份对话框，不读取真实用户数据。可用 `websiteLocales=ko,de` 指定部分语言补录。
- 使用 `scripts/import_website_screenshots.py` 导入并验证全部 24 张原生 PNG；执行 `python3 scripts/build_healthmore_site.py`，生成每个语言专属的首屏、图集及分享图片链接。`python3 scripts/test_website.py` 验证路由和截图不跨语言复用。
- 旧 `ios/` 与 `android/` 的截图为历史保留；正式生成器只使用当前六语言目录。`docs/screenshots/` 历史界面验收图库保持原样。
- 品牌主色为系统橙，图表语义色由指标定义；示例测量值不代表医学建议。

2026-12-29（北京时间）更名后的实际复测：iOS 六语 XCUITest 129.424 秒、0 失败；Android 英语 13.743 秒、其余五语 54.007 秒，均通过。24 张实拍均为当时新版 HealthMore（旧中文品牌），iOS 查看新版详情说明、快速记录与类别色彩，Android 深色浏览及备份；所有截图由隔离测试模拟器与合成数据取得，人工逐张检查后导入。

中文品牌现更名为「健康益」；以上为旧版真实历史截图及验收记录，不代表新名称已实拍或公开发布。
