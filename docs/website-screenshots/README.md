# 官网专用截图（合成数据）

- iOS 08-summary.png / 11-detail.png：iPhone 17e，Flows/testWebsiteLabExamples 从 Debug 模拟器隔离内存数据库采集。尿酸、ALT、肌酐均为虚构演示值，不代表医学建议。
- Android 13-browse.png / 34-backup.png：Android 测试模拟器真实肾功能搜索结果及加密备份界面。
- 原 docs/screenshots 界面验收图库保持历史版本。
- 系统亮橙主色浅色 #FF9500、深色 #FF9F0A；指标语义色不随品牌色变更。
- 执行 python3 scripts/build_healthset_site.py 将图片复制到静态站，随后运行 python3 scripts/test_website.py，以 320/390/1440 像素审核。
