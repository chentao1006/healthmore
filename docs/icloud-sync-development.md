# 可选 iCloud 同步（开发验证）

用户于 2026-12-30 明确要求实现。当前 App Store 送审 1.0(7) 不变；普通 Debug/Release 和 Android 仍保持原先本地存储策略。此分支是显式开启的 iOS 开发候选，尚未获 App Review 确认，不能声称已正式提供 iCloud 同步。

## 范围与行为

- 设置「数据与隐私」中的 iCloud 同步默认关闭；开启前明确提示数据去向、范围和关闭后的保留行为。不用开发者账号、不用自建服务器、不加入统计或广告。
- 只同步补充、自定义指标及其实际本地记录和定义（名称、单位和图标），另同步置顶和排序、快速记录、单位偏好、图表日期范围。系统指标的测量记录、旧版手动系统记录、HealthKit 原始资料、缓存、报告文件、系统权限、身份验证、通知及设备独有设置不上传。Android 不接入 iCloud。
- 主 App 在开启、每次回到前台以及本地记录保存后（合并短时间连续写入）自动同步；不再固定周期轮询。开启时立即同步，不再提供手动同步按钮；另一设备的修改在再次进入前台时拉取。上次同步显示实际日期和时间，不使用相对计时。后台和锁屏后停止新请求，不承诺后台持续、即时或离线跨设备同步。关闭后不再发新请求，已在途的云请求可能先完成；本机记录和已有 iCloud 记录保持不变。用户可在系统 iCloud 存储设置管理云端数据。
- 主 App 显式使用 `CKContainer(identifier: "iCloud.com.ct106.healthmore").privateCloudDatabase`，专用 zone `SupplementalRecordsV1`，记录类型 `SupplementalEntryV1`，值仅存于 `encryptedValues["envelopeV1"]`，每条采用稳定 UUID、版本化数据、删除墓碑。个性化配置单独写入私有分区 HealthMorePreferencesV1（加密同一字段、固定键），与旧版仅记录的分区隔离，首次无配置的设备不会用空默认值覆盖已有置顶。SwiftData 本地库路径与 `.none` 配置不变，widget 没有 CloudKit 权限。Apple 的加密机制与用户实际 iCloud 设置有关，不宣称所有情况下端到端加密。
- 字段加密、账号绑定、检测被重置的 zone、记录 CAS（`.ifServerRecordUnchanged`）、分批原子写入、本地一次事务和二次快照核验。首次合并独立新记录；同 UUID 的修改与删除基于上次成功同步指纹进行三方合并。双向修改不一致时不自动覆盖，必须选择冲突副本；用户确认后新出现的冲突重新提示。删除墓碑保留，避免新设备静默复活数据。
- 同步指纹和账号哈希存在设备保护文件、不进入备份；不存健康值、云账号明文或日志。登录账号变化和云端重置均阻断写入。请求错误本机数据保留。真实运行需互联网与系统登录；未开启时不创建 CloudKit 实例。

## 构建及测试

Dev 编译参数：`HEALTHMORE_SYNC_SWIFT_FLAGS=HEALTHMORE_ICLOUD_SYNC`。真实设备开发签名时另加 `HEALTHMORE_MAIN_ENTITLEMENTS=HealthMore/HealthMoreCloudSync.entitlements`，已在 Apple Developer 注册专用容器 `iCloud.com.ct106.healthmore`，仅关联主 App ID，已重新生成开发 provisioning profile。开发签名明确限定 `Development`。正常 Release 不包含该登录/同步入口、CloudKit 代码或 entitlement（不修改现有生产签名）。尚未部署生产 schema。生产上线前需要审核书面确认、CloudKit 开发/生产 schema 验证、双实体设备的合成数据全流程和隐私声明/商店披露六语更新。严禁在用户真实健康数据库上进行云端联调。

合并纯逻辑测试：`swiftc ios/HealthMore/Services/CloudSyncMerge.swift scripts/test_icloud_sync_merge.swift -o /tmp/hm-icloud-check && /tmp/hm-icloud-check`。模拟器 `-uiTest -cloudSyncCheck` 使用两独立内存库，只写测试结果文件；`Flows/testCloudSyncOptInAndOff` 使用 mock，不连接 iCloud。只有真实 CloudKit 开发容器的合成记录测试通过之后才可声称完成线上传输验收。

## 实际验收（2026-12-30）

- 纯 Swift 合并测试 12/12 通过。iPhone 18 Pro Max 模拟器两独立 SwiftData 内存库新增/编辑/删除回流、系统数据隔离、异常云端系统记录拒绝测试通过。真实 UI 流程默认关→取消→开启→mock 同步→关闭测试通过。
- iOS 真机开发签名构建通过；验签主 App 只关联专用 CloudKit 容器，widget 无 iCloud entitlement。
- 模拟器未登录 iCloud。13:45–13:49 在 iPhone 17 的隔离开发模式中，账号可用，但 SDK 的私有分区查询两次失败，返回 CKErrorDomain 15 / CKInternalErrorDomain 2000 / HTTP 500。CloudKit Console 已核对专用开发容器存在，可查询默认私有分区。再次运行同一真机探针成功：独立 zone 创建、加密字段写入、读取、CAS 修改、墓碑读写以及临时 zone 清理全部通过。根因属于当时的 Apple 云端请求失败，不能断定初始化控制台就是修复原因。仅测试非健康合成字符串，未访问真实健康数据库或普通同步 zone。跨实体设备及生产环境仍未验证。
- 失败状态明确显示同步失败，服务拒绝请求错误 15 提示本地记录安全并接下来五分钟内自动触发暂停，再次进入应用时重试。正常版不提供手动同步入口。诊断启动可以使用 `-cloudSyncSkipInitialForeground` 跳过已开启设备的首次前台事件；新开启同步仍立即执行。

- 14:02 双独立偏好域验证通过：首轮拉取、两端置顶顺序变化、快速记录删除、单位恢复默认、明确清空置顶、日期范围、权限/身份验证不复制；模拟器首次启用立即同步和手动入口不存在的 UI 测试通过。
