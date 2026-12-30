# iOS 健康益 HealthKit 接入范围（iOS 27.3 SDK 审计，2026-12-30）

实际 SDK 的 `HKTypeIdentifiers.h` 中存在 122 个公开数量类型，全部有现行目录映射；71 个非废弃分类类型（另有已废弃 AudioExposureEvent，对应 EnvironmentalAudioExposureEvent）均有原始结构化记录适配；两种公开关联类型均已覆盖，血压和食物。体能训练支持实际 HKWorkout 记录及可用的训练活动/统计字段。

- 数值指标：按系统 OS 版本、HKObjectType 返回、用户明确读取授权和实际源数据读取。总览离散量使用无时间过滤的最新 60 条记录；累积指标使用真实每日统计，详情历史查询另行分页/扩展。没有伪造缺失值或原系统私有统计。用户新录入的受支持系统指标写入系统，不保留本地影子。
- 结构化指标：体能训练、食物关联、睡眠各阶段、分类事件，以及 ECG、听力图、心搏序列、心理状态、GAD-7/PHQ-9 实际 SDK 类型单独阅读。按记录类别明确请求，未授权不读、不复制到本地。仅有结构化记录且无可读数量样本时，也能在主动连接后进入“系统记录”类别授权；不会将数值授权或未知空数据误报为已授权。
- 有氧适能（VO₂ max）：`HKQuantityTypeIdentifier.vo2Max`，规范单位 mL/(kg·min)，目录稳定 ID VO2max；iOS 表示采用 Apple 系统六语言实际名称，技术名仍可搜索。Apple 依据：<https://support.apple.com/zh-cn/108790>、<https://support.apple.com/zh-tw/108790>、<https://support.apple.com/en-us/108790>、<https://support.apple.com/ja-jp/108790>、<https://support.apple.com/ko-kr/108790>、<https://support.apple.com/de-ch/108790>。不推测苹果自有年龄/性别分类级别。用户主动授权完成后强制重新读取，避免旧正在执行的后台刷新屏蔽新授权。
- 公共但未纳入当前批准的范围：活动环 HKActivitySummary（非普通数值测量记录）、7 个个人特征字段（活动/移动模式、出生日期、性别、参考性别、血型、皮肤类型、轮椅使用）、用户标注药物/用药剂量、视力处方、Workout Route（位置）、CDA/FHIR/可验证临床记录。其权限、敏感数据和部分专门 entitlement 需分开设计和用户决定，不伪装成普通数值指标。系统健康 App 的私有统计卡片、收藏顺序与衍生展示结果非公开读取能力。
- Android 专用或跨平台兼容目录项不强行标为 iOS 可读：FPG/PPG 两个旧 ID 已合并 GLU；此外 bodyWaterMass、boneMass、skinTempDelta、basalMetabolicRate、totalEnergy、activitySpeed、activityPower、stepsCadence、elevationGain、dietaryEnergyFromFat、dietaryUnsaturatedFat、dietaryTransFat、dietaryFolicAcid 属于其他平台定义/不同口径，不推算成无公开原生类型的 iOS 记录。

**权限说明：** HealthKit 不提供第三方查询每个读取授权是否开启的布尔值；空结果可能是未读权限、未产生数据或系统历史访问限制。不得据此声称用户实际没有该指标。在具体指标“数据源与访问”中可以主动请求该公开类型的读取授权，或到系统健康 App 的 App 与服务设置检查。关闭“显示系统健康数据”隐藏全部系统指标和入口，停止读取、清理内存数据，不改变系统授予的权限或数据本身。

### Search terminology

Native identifier mapping and visible/localized titles are independent: the public SDK does not provide the entire Apple Health localized display-name table. Route additional search names to their existing stable IDs; never create another metric for a synonym.

- `VO2max`: Apple calls the feature Cardio Fitness / 有氧适能 ([Apple Support](https://support.apple.com/zh-cn/108790)); technical VO₂max names are retained.
- `distance`: `distanceWalkingRunning` exclusively measures [walking or running distance](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/distancewalkingrunning); include those search terms in six languages.
- `basalEnergy`: `basalEnergyBurned` measures [resting energy](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/basalenergyburned), not a basal metabolic *rate*. Include resting-energy terms without changing any units or ID.
- `SpO2`: Apple uses [Blood Oxygen in Health/Vitals](https://support.apple.com/en-asia/guide/watch/apd7941a2f19/watchos); include that English/common localized wording and technical aliases.

Localized synonyms are not represented as an exhaustive list of proprietary Apple Health labels.
