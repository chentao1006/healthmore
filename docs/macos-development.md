# 健康益 HealthMore Mac 版本

- Mac Catalyst 原生 Mac 目标，macOS 14（SwiftData）及以上；相同 App ID `com.ct106.healthmore`，组件 `com.ct106.healthmore.widget`，现有 App Group 保留。正式 Mac 构建采用 App Sandbox；仅允许用户选择的文件读写，不启用 HealthKit 或联网权限。
- [Apple HealthKit 官方说明](https://developer.apple.com/documentation/healthkit/hkhealthstore/ishealthdataavailable%28%29) 明确 Mac 没有可读写的 HealthKit 数据库。Mac 仅显示补充和自定义指标，不提示连接健康、不显示系统开关或系统数据导出选项；手机及 iPad 不受影响。
- 使用独立可调整 Mac 窗口、原生侧栏、摘要/浏览/导出三块、随窗口宽度调整的卡片列和详情双栏；支持本地快速记录、全部数据、图表、导出与备份恢复等共用业务。

## 构建

```sh
xcodebuild -project ios/HealthMore.xcodeproj -scheme HealthMore -configuration Debug \
  -destination 'generic/platform=macOS,variant=Mac Catalyst' -jobs 2 build
```

仅开发验证可追加 `HEALTHMORE_SYNC_SWIFT_FLAGS=HEALTHMORE_ICLOUD_SYNC HEALTHMORE_MAC_ENTITLEMENTS=HealthMore/HealthMoreMacCloudSync.entitlements`；使用现有私有开发 CloudKit 容器，默认关闭，不上传系统健康资料。普通发行构建不包含此能力；[Apple 审核健康数据规则](https://developer.apple.com/app-store/review/guidelines/#health-and-health-research) 尚需单独确认，不能将开发验证视为商店发布许可。

## 验收

- 2026-12-30 通用 arm64/x86_64 Catalyst 试编译通过；本机 Apple Development 签名、主 App 与 widget 描述文件核验通过。
- 本机真实 Mac 界面使用 `-macUITest` 隔离内存库和偏好域：摘要三列、血尿酸新增 398 后刷新、全部数据、指标详情双栏、JSON 导出生成及关闭预览回到配置、设置不含系统健康开关均验证通过。Mac XCTest runner 已编译但启动阶段阻塞，非自动化通过，不声称全套自动测试通过。
- Mac 开发 CloudKit 私有临时 QA zone 检查已成功：创建、加密写入、读取、CAS 修改、墓碑与清理。只使用非健康合成字符串，不读取或写入真实同步分区。实际用户跨设备记录同步尚未验证，不自动开启。
- 正式商店 Mac 版尚未提交；独立桌面签名、商店材料、WidgetKit 原生桌面放置、通知、快捷指令、六种导出全覆盖及真实多设备同步仍需发布前验证。
- 15:05 修正 Mac 单主窗口场景清单：`UIApplicationSupportsMultipleScenes=false`（仅 Catalyst），实际点击红色关闭按钮后测试进程退出；不使用强制退出或私有 API。iPhone/iPad 原场景清单不变。
