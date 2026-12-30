import Foundation
import HealthKit
import SwiftUI
import Charts

// Native structured records are not Metric definitions or SwiftData readings.
// Only user-opened, authorized samples enter the in-memory view.
func structuredText(_ values:[String])->String {
  let index=["zh-Hans","zh-Hant","en","ja","ko","de"].firstIndex(of:languageTag) ?? 2
  return values.indices.contains(index) ? values[index]:values[2]
}
enum StructuredGroup:String,CaseIterable {
  case activity,sleep,nutrition,heart,hearing,mind,cycle,symptoms,other
  var title:String {
    switch self {
    case .activity:structuredText(["活动","活動","Activity","アクティビティ","활동","Aktivität"])
    case .sleep:structuredText(["睡眠","睡眠","Sleep","睡眠","수면","Schlaf"])
    case .nutrition:structuredText(["营养","營養","Nutrition","栄養","영양","Ernährung"])
    case .heart:structuredText(["心肺","心肺","Heart","心臓","심장","Herz"])
    case .hearing:structuredText(["听觉","聽覺","Hearing","聴覚","청각","Hören"])
    case .mind:structuredText(["心理健康","心理健康","Mental wellbeing","メンタルウェルビーイング","정신 건강","Mentales Wohlbefinden"])
    case .cycle:structuredText(["生殖健康","生殖健康","Reproductive health","生殖の健康","생식 건강","Reproduktive Gesundheit"])
    case .symptoms:structuredText(["症状","症狀","Symptoms","症状","증상","Symptome"])
    case .other:structuredText(["其他","其他","Other","その他","기타","Sonstiges"])
    }
  }
  var icon:String {
    switch self {case .activity:"figure.walk";case .sleep:"bed.double.fill";case .nutrition:"fork.knife";case .heart:"heart.text.square";case .hearing:"ear";case .mind:"brain.head.profile";case .cycle:"calendar";case .symptoms:"cross.case";case .other:"list.bullet.rectangle"}
  }
  var color:Color {
    switch self {case .activity:.green;case .sleep:.indigo;case .nutrition:.orange;case .heart:.red;case .hearing:.blue;case .mind:.teal;case .cycle:.purple;case .symptoms:.pink;case .other:.gray}
  }
}

struct StructuredKind:Identifiable,Hashable {
  let id:String
  let group:StructuredGroup
  let major,minor:Int
  let valueKind:String
  let names:[String]
  let categoryName:String?
  var title:String {structuredText(names)}
  var available:Bool {
    guard ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion:major,minorVersion:minor,patchVersion:0)) else{return false}
    return sampleType != nil
  }
  var sampleType:HKSampleType? {
    guard ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion:major,minorVersion:minor,patchVersion:0)) else{return nil}
    if let categoryName {
      switch categoryName {
      case "AppleStandHour": return HKObjectType.categoryType(forIdentifier:.appleStandHour)
      case "EnvironmentalAudioExposureEvent": return HKObjectType.categoryType(forIdentifier:.environmentalAudioExposureEvent)
      case "HeadphoneAudioExposureEvent": return HKObjectType.categoryType(forIdentifier:.headphoneAudioExposureEvent)
      case "HighHeartRateEvent": return HKObjectType.categoryType(forIdentifier:.highHeartRateEvent)
      case "HypertensionEvent": if #available(iOS 26.2,*){return HKObjectType.categoryType(forIdentifier:.hypertensionEvent)};return nil
      case "IrregularHeartRhythmEvent": return HKObjectType.categoryType(forIdentifier:.irregularHeartRhythmEvent)
      case "LowCardioFitnessEvent": return HKObjectType.categoryType(forIdentifier:.lowCardioFitnessEvent)
      case "LowHeartRateEvent": return HKObjectType.categoryType(forIdentifier:.lowHeartRateEvent)
      case "MindfulSession": return HKObjectType.categoryType(forIdentifier:.mindfulSession)
      case "AppleWalkingSteadinessEvent": return HKObjectType.categoryType(forIdentifier:.appleWalkingSteadinessEvent)
      case "HandwashingEvent": return HKObjectType.categoryType(forIdentifier:.handwashingEvent)
      case "ToothbrushingEvent": return HKObjectType.categoryType(forIdentifier:.toothbrushingEvent)
      case "BleedingAfterMenopause": if #available(iOS 27.0,*){return HKObjectType.categoryType(forIdentifier:.bleedingAfterMenopause)};return nil
      case "BleedingAfterPregnancy": if #available(iOS 18.0,*){return HKObjectType.categoryType(forIdentifier:.bleedingAfterPregnancy)};return nil
      case "BleedingDuringPregnancy": if #available(iOS 18.0,*){return HKObjectType.categoryType(forIdentifier:.bleedingDuringPregnancy)};return nil
      case "CervicalMucusQuality": return HKObjectType.categoryType(forIdentifier:.cervicalMucusQuality)
      case "Contraceptive": return HKObjectType.categoryType(forIdentifier:.contraceptive)
      case "InfrequentMenstrualCycles": return HKObjectType.categoryType(forIdentifier:.infrequentMenstrualCycles)
      case "IntermenstrualBleeding": return HKObjectType.categoryType(forIdentifier:.intermenstrualBleeding)
      case "IrregularMenstrualCycles": return HKObjectType.categoryType(forIdentifier:.irregularMenstrualCycles)
      case "Lactation": return HKObjectType.categoryType(forIdentifier:.lactation)
      case "MenopausalState": if #available(iOS 27.0,*){return HKObjectType.categoryType(forIdentifier:.menopausalState)};return nil
      case "MenstrualFlow": return HKObjectType.categoryType(forIdentifier:.menstrualFlow)
      case "OvulationTestResult": return HKObjectType.categoryType(forIdentifier:.ovulationTestResult)
      case "PersistentIntermenstrualBleeding": return HKObjectType.categoryType(forIdentifier:.persistentIntermenstrualBleeding)
      case "Pregnancy": return HKObjectType.categoryType(forIdentifier:.pregnancy)
      case "PregnancyTestResult": return HKObjectType.categoryType(forIdentifier:.pregnancyTestResult)
      case "ProgesteroneTestResult": return HKObjectType.categoryType(forIdentifier:.progesteroneTestResult)
      case "ProlongedMenstrualPeriods": return HKObjectType.categoryType(forIdentifier:.prolongedMenstrualPeriods)
      case "SexualActivity": return HKObjectType.categoryType(forIdentifier:.sexualActivity)
      case "SleepApneaEvent": if #available(iOS 18.0,*){return HKObjectType.categoryType(forIdentifier:.sleepApneaEvent)};return nil
      case "SleepAnalysis": return HKObjectType.categoryType(forIdentifier:.sleepAnalysis)
      case "AbdominalCramps": return HKObjectType.categoryType(forIdentifier:.abdominalCramps)
      case "Acne": return HKObjectType.categoryType(forIdentifier:.acne)
      case "AppetiteChanges": return HKObjectType.categoryType(forIdentifier:.appetiteChanges)
      case "BladderIncontinence": return HKObjectType.categoryType(forIdentifier:.bladderIncontinence)
      case "Bloating": return HKObjectType.categoryType(forIdentifier:.bloating)
      case "BreastPain": return HKObjectType.categoryType(forIdentifier:.breastPain)
      case "ChestTightnessOrPain": return HKObjectType.categoryType(forIdentifier:.chestTightnessOrPain)
      case "Chills": return HKObjectType.categoryType(forIdentifier:.chills)
      case "Constipation": return HKObjectType.categoryType(forIdentifier:.constipation)
      case "Coughing": return HKObjectType.categoryType(forIdentifier:.coughing)
      case "Diarrhea": return HKObjectType.categoryType(forIdentifier:.diarrhea)
      case "Dizziness": return HKObjectType.categoryType(forIdentifier:.dizziness)
      case "DrySkin": return HKObjectType.categoryType(forIdentifier:.drySkin)
      case "Fainting": return HKObjectType.categoryType(forIdentifier:.fainting)
      case "Fatigue": return HKObjectType.categoryType(forIdentifier:.fatigue)
      case "Fever": return HKObjectType.categoryType(forIdentifier:.fever)
      case "GeneralizedBodyAche": return HKObjectType.categoryType(forIdentifier:.generalizedBodyAche)
      case "HairLoss": return HKObjectType.categoryType(forIdentifier:.hairLoss)
      case "Headache": return HKObjectType.categoryType(forIdentifier:.headache)
      case "Heartburn": return HKObjectType.categoryType(forIdentifier:.heartburn)
      case "HotFlashes": return HKObjectType.categoryType(forIdentifier:.hotFlashes)
      case "LossOfSmell": return HKObjectType.categoryType(forIdentifier:.lossOfSmell)
      case "LossOfTaste": return HKObjectType.categoryType(forIdentifier:.lossOfTaste)
      case "LowerBackPain": return HKObjectType.categoryType(forIdentifier:.lowerBackPain)
      case "MemoryLapse": return HKObjectType.categoryType(forIdentifier:.memoryLapse)
      case "MoodChanges": return HKObjectType.categoryType(forIdentifier:.moodChanges)
      case "Nausea": return HKObjectType.categoryType(forIdentifier:.nausea)
      case "NightSweats": return HKObjectType.categoryType(forIdentifier:.nightSweats)
      case "PelvicPain": return HKObjectType.categoryType(forIdentifier:.pelvicPain)
      case "RapidPoundingOrFlutteringHeartbeat": return HKObjectType.categoryType(forIdentifier:.rapidPoundingOrFlutteringHeartbeat)
      case "RunnyNose": return HKObjectType.categoryType(forIdentifier:.runnyNose)
      case "ShortnessOfBreath": return HKObjectType.categoryType(forIdentifier:.shortnessOfBreath)
      case "SinusCongestion": return HKObjectType.categoryType(forIdentifier:.sinusCongestion)
      case "SkippedHeartbeat": return HKObjectType.categoryType(forIdentifier:.skippedHeartbeat)
      case "SleepChanges": return HKObjectType.categoryType(forIdentifier:.sleepChanges)
      case "SoreThroat": return HKObjectType.categoryType(forIdentifier:.soreThroat)
      case "VaginalDryness": return HKObjectType.categoryType(forIdentifier:.vaginalDryness)
      case "Vomiting": return HKObjectType.categoryType(forIdentifier:.vomiting)
      case "Wheezing": return HKObjectType.categoryType(forIdentifier:.wheezing)
      default:return nil
      }
    }
    switch id {
    case "food":return HKObjectType.correlationType(forIdentifier:.food)
    case "workouts":return HKObjectType.workoutType()
    case "audiogram":return HKObjectType.audiogramSampleType()
    case "ecg":return HKObjectType.electrocardiogramType()
    case "heartbeat":return HKSeriesType.heartbeat()
    case "stateOfMind":
      if #available(iOS 18.0,*){return HKObjectType.stateOfMindType()}
      return nil
    case "gad7","phq9":
      if #available(iOS 18.0,*){return id=="gad7" ? HKSamplePredicate<HKGAD7Assessment>.gad7Assessment().sampleType:HKSamplePredicate<HKPHQ9Assessment>.phq9Assessment().sampleType}
      return nil
    default:return nil
    }
  }
  static func category(_ name:String,_ group:StructuredGroup,_ major:Int,_ minor:Int,_ value:String,_ names:[String])->Self {
    .init(id:"category-"+name,group:group,major:major,minor:minor,valueKind:value,names:names,categoryName:name)
  }
  static let all:[Self]=[
    .init(id:"food",group:.nutrition,major:8,minor:0,valueKind:"",names:["食物记录","食物記錄","Food records","食事記録","음식 기록","Lebensmitteleinträge"],categoryName:nil),
    .init(id:"workouts",group:.activity,major:8,minor:0,valueKind:"",names:["体能训练","體能訓練","Workouts","ワークアウト","운동 기록","Trainings"],categoryName:nil),
    .init(id:"audiogram",group:.hearing,major:13,minor:0,valueKind:"",names:["听力图","聽力圖","Audiograms","オージオグラム","청력도","Audiogramme"],categoryName:nil),
    .init(id:"gad7",group:.mind,major:18,minor:0,valueKind:"",names:["GAD-7 焦虑筛查","GAD-7 焦慮篩查","GAD-7 anxiety screening","GAD-7 不安評価","GAD-7 불안 선별 검사","GAD-7 Angst-Screening"],categoryName:nil),
    .init(id:"phq9",group:.mind,major:18,minor:0,valueKind:"",names:["PHQ-9 抑郁筛查","PHQ-9 憂鬱篩查","PHQ-9 depression screening","PHQ-9 抑うつ評価","PHQ-9 우울 선별 검사","PHQ-9 Depressions-Screening"],categoryName:nil),
    .init(id:"stateOfMind",group:.mind,major:18,minor:0,valueKind:"",names:["心理状态","心理狀態","State of mind","心の状態","마음 상태","Gemütszustand"],categoryName:nil),
    .init(id:"ecg",group:.heart,major:14,minor:0,valueKind:"",names:["心电图","心電圖","Electrocardiograms","心電図","심전도","Elektrokardiogramme"],categoryName:nil),
    .init(id:"heartbeat",group:.heart,major:13,minor:0,valueKind:"",names:["心搏序列","心搏序列","Heartbeat series","心拍系列","심박 시계열","Herzschlagserien"],categoryName:nil),
    .category("AppleStandHour",.activity, 9,0,"AppleStandHour",["站立时段", "站立時段", "Stand hour", "スタンド時間", "일어서기 시간", "Stehstunde"]),
    .category("EnvironmentalAudioExposureEvent",.hearing, 14,0,"EnvironmentalAudioExposureEvent",["环境噪声通知", "環境噪音通知", "Environmental sound event", "環境音通知", "환경 소음 알림", "Umgebungsgeräusch-Ereignis"]),
    .category("HeadphoneAudioExposureEvent",.hearing, 14,2,"HeadphoneAudioExposureEvent",["耳机音量通知", "耳機音量通知", "Headphone audio event", "ヘッドフォン音量通知", "헤드폰 소리 알림", "Kopfhörerlautstärke-Ereignis"]),
    .category("HighHeartRateEvent",.heart, 12,2,"Event",["高心率通知", "高心率通知", "High heart rate event", "高心拍数通知", "높은 심박수 알림", "Hohe Herzfrequenz"]),
    .category("HypertensionEvent",.heart, 26,2,"Event",["高血压通知", "高血壓通知", "Hypertension event", "高血圧通知", "고혈압 알림", "Bluthochdruck-Ereignis"]),
    .category("IrregularHeartRhythmEvent",.heart, 12,2,"Event",["心律不齐通知", "心律不整通知", "Irregular heart rhythm event", "不規則な心拍の通知", "불규칙한 심장 박동 알림", "Unregelmäßiger Herzrhythmus"]),
    .category("LowCardioFitnessEvent",.heart, 14,3,"LowCardioFitnessEvent",["心肺适能偏低通知", "心肺適能偏低通知", "Low cardio fitness event", "心肺機能低下の通知", "낮은 심폐 피트니스 알림", "Niedrige Cardiofitness"]),
    .category("LowHeartRateEvent",.heart, 12,2,"Event",["低心率通知", "低心率通知", "Low heart rate event", "低心拍数通知", "낮은 심박수 알림", "Niedrige Herzfrequenz"]),
    .category("MindfulSession",.mind, 10,0,"Event",["正念记录", "正念記錄", "Mindful session", "マインドフルネスセッション", "마음 챙기기 세션", "Achtsamkeitssitzung"]),
    .category("AppleWalkingSteadinessEvent",.activity, 15,0,"AppleWalkingSteadinessEvent",["步行稳定性通知", "步行穩定性通知", "Walking steadiness event", "歩行安定性の通知", "보행 안정성 알림", "Gehstabilitätsereignis"]),
    .category("HandwashingEvent",.other, 14,0,"Event",["洗手记录", "洗手記錄", "Handwashing", "手洗い", "손 씻기", "Händewaschen"]),
    .category("ToothbrushingEvent",.other, 13,0,"Event",["刷牙记录", "刷牙記錄", "Toothbrushing", "歯磨き", "양치질", "Zähneputzen"]),
    .category("BleedingAfterMenopause",.cycle, 27,0,"VaginalBleeding",["绝经后出血", "停經後出血", "Bleeding after menopause", "閉経後の出血", "폐경 후 출혈", "Blutung nach der Menopause"]),
    .category("BleedingAfterPregnancy",.cycle, 18,0,"VaginalBleeding",["妊娠后出血", "妊娠後出血", "Bleeding after pregnancy", "妊娠後の出血", "임신 후 출혈", "Blutung nach der Schwangerschaft"]),
    .category("BleedingDuringPregnancy",.cycle, 18,0,"VaginalBleeding",["妊娠期间出血", "妊娠期間出血", "Bleeding during pregnancy", "妊娠中の出血", "임신 중 출혈", "Blutung während der Schwangerschaft"]),
    .category("CervicalMucusQuality",.cycle, 9,0,"CervicalMucusQuality",["宫颈黏液状态", "子宮頸黏液狀態", "Cervical mucus quality", "子宮頸管粘液の状態", "자궁경부 점액 상태", "Zervixschleimqualität"]),
    .category("Contraceptive",.cycle, 14,3,"Contraceptive",["避孕方式", "避孕方式", "Contraceptive", "避妊法", "피임 방법", "Verhütungsmethode"]),
    .category("InfrequentMenstrualCycles",.cycle, 16,0,"Event",["月经周期稀发", "月經週期稀發", "Infrequent menstrual cycles", "月経周期の間隔が長い", "희발 월경 주기", "Seltene Menstruationszyklen"]),
    .category("IntermenstrualBleeding",.cycle, 9,0,"Event",["经间期出血", "經間期出血", "Intermenstrual bleeding", "月経間出血", "월경 사이 출혈", "Zwischenblutung"]),
    .category("IrregularMenstrualCycles",.cycle, 16,0,"Event",["月经周期不规律", "月經週期不規律", "Irregular menstrual cycles", "不規則な月経周期", "불규칙한 월경 주기", "Unregelmäßige Menstruationszyklen"]),
    .category("Lactation",.cycle, 14,3,"Event",["哺乳期", "哺乳期", "Lactation", "授乳", "수유", "Stillzeit"]),
    .category("MenopausalState",.cycle, 27,0,"MenopausalState",["绝经状态", "停經狀態", "Menopausal state", "閉経状態", "폐경 상태", "Menopausenstatus"]),
    .category("MenstrualFlow",.cycle, 9,0,"VaginalBleeding",["经量", "經量", "Menstrual flow", "月経量", "월경량", "Menstruationsfluss"]),
    .category("OvulationTestResult",.cycle, 9,0,"OvulationTestResult",["排卵测试结果", "排卵測試結果", "Ovulation test result", "排卵検査結果", "배란 검사 결과", "Ovulationstestergebnis"]),
    .category("PersistentIntermenstrualBleeding",.cycle, 16,0,"Event",["持续经间期出血", "持續經間期出血", "Persistent intermenstrual bleeding", "持続する月経間出血", "지속적인 월경 사이 출혈", "Anhaltende Zwischenblutung"]),
    .category("Pregnancy",.cycle, 14,3,"Event",["妊娠", "妊娠", "Pregnancy", "妊娠", "임신", "Schwangerschaft"]),
    .category("PregnancyTestResult",.cycle, 15,0,"PregnancyTestResult",["妊娠测试结果", "妊娠測試結果", "Pregnancy test result", "妊娠検査結果", "임신 검사 결과", "Schwangerschaftstestergebnis"]),
    .category("ProgesteroneTestResult",.cycle, 15,0,"ProgesteroneTestResult",["孕酮测试结果", "黃體素測試結果", "Progesterone test result", "プロゲステロン検査結果", "프로게스테론 검사 결과", "Progesterontestergebnis"]),
    .category("ProlongedMenstrualPeriods",.cycle, 16,0,"Event",["经期延长", "經期延長", "Prolonged menstrual periods", "月経期間の延長", "월경 기간 연장", "Verlängerte Menstruation"]),
    .category("SexualActivity",.cycle, 9,0,"Event",["性活动", "性活動", "Sexual activity", "性的活動", "성적 활동", "Sexuelle Aktivität"]),
    .category("SleepApneaEvent",.sleep, 18,0,"Event",["睡眠呼吸暂停通知", "睡眠呼吸中止通知", "Sleep apnea event", "睡眠時無呼吸の通知", "수면 무호흡 알림", "Schlafapnoe-Ereignis"]),
    .category("SleepAnalysis",.sleep, 8,0,"SleepAnalysis",["睡眠分期记录", "睡眠分期記錄", "Sleep stages", "睡眠ステージ", "수면 단계", "Schlafphasen"]),
    .category("AbdominalCramps",.symptoms, 13,6,"Severity",["腹部痉挛", "腹部痙攣", "Abdominal cramps", "腹部けいれん", "복부 경련", "Bauchkrämpfe"]),
    .category("Acne",.symptoms, 13,6,"Severity",["痤疮", "痤瘡", "Acne", "にきび", "여드름", "Akne"]),
    .category("AppetiteChanges",.symptoms, 13,6,"AppetiteChanges",["食欲变化", "食慾變化", "Appetite changes", "食欲の変化", "식욕 변화", "Appetitveränderungen"]),
    .category("BladderIncontinence",.symptoms, 14,0,"Severity",["尿失禁", "尿失禁", "Bladder incontinence", "尿失禁", "요실금", "Harninkontinenz"]),
    .category("Bloating",.symptoms, 13,6,"Severity",["腹胀", "腹脹", "Bloating", "腹部膨満感", "복부 팽만", "Blähungen"]),
    .category("BreastPain",.symptoms, 13,6,"Severity",["乳房疼痛", "乳房疼痛", "Breast pain", "乳房痛", "유방 통증", "Brustschmerzen"]),
    .category("ChestTightnessOrPain",.symptoms, 13,6,"Severity",["胸闷或胸痛", "胸悶或胸痛", "Chest tightness or pain", "胸の圧迫感や痛み", "흉부 압박감 또는 통증", "Brustenge oder -schmerzen"]),
    .category("Chills",.symptoms, 13,6,"Severity",["寒战", "寒顫", "Chills", "悪寒", "오한", "Schüttelfrost"]),
    .category("Constipation",.symptoms, 13,6,"Severity",["便秘", "便秘", "Constipation", "便秘", "변비", "Verstopfung"]),
    .category("Coughing",.symptoms, 13,6,"Severity",["咳嗽", "咳嗽", "Coughing", "咳", "기침", "Husten"]),
    .category("Diarrhea",.symptoms, 13,6,"Severity",["腹泻", "腹瀉", "Diarrhea", "下痢", "설사", "Durchfall"]),
    .category("Dizziness",.symptoms, 13,6,"Severity",["头晕", "頭暈", "Dizziness", "めまい", "어지럼증", "Schwindel"]),
    .category("DrySkin",.symptoms, 14,0,"Severity",["皮肤干燥", "皮膚乾燥", "Dry skin", "乾燥肌", "피부 건조", "Trockene Haut"]),
    .category("Fainting",.symptoms, 13,6,"Severity",["晕厥", "暈厥", "Fainting", "失神", "실신", "Ohnmacht"]),
    .category("Fatigue",.symptoms, 13,6,"Severity",["疲劳", "疲勞", "Fatigue", "疲労", "피로", "Müdigkeit"]),
    .category("Fever",.symptoms, 13,6,"Severity",["发热", "發熱", "Fever", "発熱", "발열", "Fieber"]),
    .category("GeneralizedBodyAche",.symptoms, 13,6,"Severity",["全身酸痛", "全身痠痛", "Generalized body ache", "全身の痛み", "전신 통증", "Allgemeine Gliederschmerzen"]),
    .category("HairLoss",.symptoms, 14,0,"Severity",["脱发", "脫髮", "Hair loss", "脱毛", "탈모", "Haarausfall"]),
    .category("Headache",.symptoms, 13,6,"Severity",["头痛", "頭痛", "Headache", "頭痛", "두통", "Kopfschmerzen"]),
    .category("Heartburn",.symptoms, 13,6,"Severity",["烧心", "胃灼熱", "Heartburn", "胸やけ", "속쓰림", "Sodbrennen"]),
    .category("HotFlashes",.symptoms, 13,6,"Severity",["潮热", "潮熱", "Hot flashes", "ほてり", "안면 홍조", "Hitzewallungen"]),
    .category("LossOfSmell",.symptoms, 13,6,"Severity",["嗅觉丧失", "嗅覺喪失", "Loss of smell", "嗅覚消失", "후각 상실", "Geruchsverlust"]),
    .category("LossOfTaste",.symptoms, 13,6,"Severity",["味觉丧失", "味覺喪失", "Loss of taste", "味覚消失", "미각 상실", "Geschmacksverlust"]),
    .category("LowerBackPain",.symptoms, 13,6,"Severity",["下背痛", "下背痛", "Lower back pain", "腰痛", "요통", "Schmerzen im unteren Rücken"]),
    .category("MemoryLapse",.symptoms, 14,0,"Severity",["记忆缺失", "記憶缺失", "Memory lapse", "記憶の抜け", "기억력 저하", "Gedächtnislücken"]),
    .category("MoodChanges",.symptoms, 13,6,"Presence",["情绪变化", "情緒變化", "Mood changes", "気分の変化", "기분 변화", "Stimmungsveränderungen"]),
    .category("Nausea",.symptoms, 13,6,"Severity",["恶心", "噁心", "Nausea", "吐き気", "메스꺼움", "Übelkeit"]),
    .category("NightSweats",.symptoms, 14,0,"Severity",["盗汗", "盜汗", "Night sweats", "寝汗", "야간 발한", "Nachtschweiß"]),
    .category("PelvicPain",.symptoms, 13,6,"Severity",["盆腔疼痛", "骨盆疼痛", "Pelvic pain", "骨盤痛", "골반 통증", "Beckenschmerzen"]),
    .category("RapidPoundingOrFlutteringHeartbeat",.symptoms, 13,6,"Severity",["心悸", "心悸", "Rapid, pounding or fluttering heartbeat", "動悸", "두근거림", "Herzrasen oder Herzklopfen"]),
    .category("RunnyNose",.symptoms, 13,6,"Severity",["流鼻涕", "流鼻水", "Runny nose", "鼻水", "콧물", "Laufende Nase"]),
    .category("ShortnessOfBreath",.symptoms, 13,6,"Severity",["气短", "氣促", "Shortness of breath", "息切れ", "호흡 곤란", "Atemnot"]),
    .category("SinusCongestion",.symptoms, 13,6,"Severity",["鼻窦充血", "鼻竇充血", "Sinus congestion", "鼻づまり", "부비동 울혈", "Nebenhöhlenverstopfung"]),
    .category("SkippedHeartbeat",.symptoms, 13,6,"Severity",["心跳漏搏", "心跳漏搏", "Skipped heartbeat", "脈の飛び", "심장 박동 건너뜀", "Herzstolpern"]),
    .category("SleepChanges",.symptoms, 13,6,"Presence",["睡眠变化", "睡眠變化", "Sleep changes", "睡眠の変化", "수면 변화", "Schlafveränderungen"]),
    .category("SoreThroat",.symptoms, 13,6,"Severity",["咽喉痛", "咽喉痛", "Sore throat", "喉の痛み", "인후통", "Halsschmerzen"]),
    .category("VaginalDryness",.symptoms, 14,0,"Severity",["阴道干涩", "陰道乾澀", "Vaginal dryness", "膣の乾燥", "질 건조", "Vaginale Trockenheit"]),
    .category("Vomiting",.symptoms, 13,6,"Severity",["呕吐", "嘔吐", "Vomiting", "嘔吐", "구토", "Erbrechen"]),
    .category("Wheezing",.symptoms, 13,6,"Severity",["喘鸣", "喘鳴", "Wheezing", "喘鳴", "쌕쌕거림", "Pfeifende Atmung"])
  ]
  static var supported:[Self] {all.filter(\.available)}
}
enum StructuredWords {
  static let title=structuredText(["系统记录","系統記錄","System records","システム記録","시스템 기록","Systemeinträge"])
  static let permission=structuredText(["允许读取","允許讀取","Allow reading","読み取りを許可","읽기 허용","Lesen erlauben"])
  static let permissionNote=structuredText(["仅在你允许后读取此类记录。系统保存的数据不会在本地另存一份。","僅在你允許後讀取此類記錄。系統儲存的資料不會在本機另存一份。","Only read this record type with your permission. System records are not copied into local storage.","許可された場合だけ、この種類の記録を読み取ります。システムの記録をローカルに複製しません。","허용한 경우에만 이 기록 유형을 읽습니다. 시스템 기록은 로컬에 복사하지 않습니다.","Diese Eintragsart wird nur mit deiner Erlaubnis gelesen. Systemeinträge werden nicht lokal kopiert."])
  static let readOnly=structuredText(["只读系统记录；在健康 App 中管理。","唯讀系統記錄；請在健康 App 中管理。","Read-only system records; manage them in Apple Health.","読み取り専用のシステム記録です。ヘルスケアで管理してください。","읽기 전용 시스템 기록입니다. Apple 건강에서 관리하세요.","Schreibgeschützte Systemeinträge; in Apple Health verwalten."])
  static let empty=structuredText(["暂无可读取的记录","暫無可讀取的記錄","No readable records","読み取れる記録がありません","읽을 수 있는 기록이 없습니다","Keine lesbaren Einträge"])
  static let readError=structuredText(["读取失败，请重试或检查健康权限。","讀取失敗，請重試或檢查健康權限。","Could not read. Retry or check Health access.","読み取れませんでした。再試行するかヘルスケアの許可を確認してください。","읽지 못했습니다. 다시 시도하거나 건강 권한을 확인하세요.","Lesen fehlgeschlagen. Erneut versuchen oder Health-Zugriff prüfen."])
  static let retry=structuredText(["重试","重試","Retry","再試行","다시 시도","Erneut versuchen"])
  static let more=structuredText(["加载更多","載入更多","Load more","さらに読み込む","더 불러오기","Mehr laden"])
  static let start=structuredText(["开始","開始","Start","開始","시작","Beginn"])
  static let end=structuredText(["结束","結束","End","終了","종료","Ende"])
  static let duration=structuredText(["时长","時長","Duration","継続時間","지속 시간","Dauer"])
  static let source=structuredText(["来源","來源","Source","ソース","출처","Quelle"])
  static let quantity=structuredText(["数值","數值","Value","値","값","Wert"])
  static let kind=structuredText(["类型","類型","Type","種類","유형","Typ"])
  static let labels=structuredText(["感受","感受","Feelings","感情","감정","Gefühle"])
  static let associations=structuredText(["相关因素","相關因素","Associations","関連事項","관련 요소","Zusammenhänge"])
  static let recorded=structuredText(["已记录","已記錄","Recorded","記録あり","기록됨","Erfasst"])
  static let unspecified=structuredText(["未标记","未標記","Unspecified","指定なし","미지정","Nicht angegeben"])
  static let none=structuredText(["没有","沒有","Not present","なし","없음","Nicht vorhanden"])
  static let present=structuredText(["有","有","Present","あり","있음","Vorhanden"])
  static let mild=structuredText(["轻度","輕度","Mild","軽度","경증","Leicht"])
  static let moderate=structuredText(["中度","中度","Moderate","中等度","중등도","Mittel"])
  static let severe=structuredText(["重度","重度","Severe","重度","중증","Schwer"])
  static let light=structuredText(["少量","少量","Light","少量","적음","Leicht"])
  static let medium=structuredText(["中量","中量","Medium","中量","중간","Mittel"])
  static let heavy=structuredText(["大量","大量","Heavy","多量","많음","Stark"])
  static let negative=structuredText(["阴性","陰性","Negative","陰性","음성","Negativ"])
  static let positive=structuredText(["阳性","陽性","Positive","陽性","양성","Positiv"])
  static let indeterminate=structuredText(["不确定","不確定","Indeterminate","判定不能","판정 불가","Unbestimmt"])
  static let low=structuredText(["低","低","Low","低い","낮음","Niedrig"])
  static let veryLow=structuredText(["很低","很低","Very low","非常に低い","매우 낮음","Sehr niedrig"])
  static let left=structuredText(["左耳","左耳","Left ear","左耳","왼쪽 귀","Linkes Ohr"])
  static let right=structuredText(["右耳","右耳","Right ear","右耳","오른쪽 귀","Rechtes Ohr"])
  static let gap=structuredText(["有间断","有間斷","Gap","間隔欠損","간격 결측","Lücke"])
  static let waveform=structuredText(["波形","波形","Waveform","波形","파형","Kurvenform"])
  static let beatTimes=structuredText(["心搏时刻","心搏時刻","Heartbeat times","心拍時刻","심박 시간","Herzschlagzeiten"])
  static let sampleCount=structuredText(["样本数量","樣本數量","Sample count","サンプル数","샘플 수","Anzahl Messpunkte"])
  static let first=structuredText(["首次","首次","Initial","初回","최초","Erstmalig"])
  static let repeatEvent=structuredText(["再次","再次","Repeat","再発","반복","Wiederholt"])
  static func unknown(_ n:Int)->String {
    structuredText(["未识别的代码","未識別的代碼","Unrecognized code","不明なコード","알 수 없는 코드","Unbekannter Code"])+" "+String(n)
  }
  static func durationText(_ t:TimeInterval)->String {
    let f=DateComponentsFormatter();f.allowedUnits=t>=3600 ? [.hour,.minute,.second]:[.minute,.second];f.unitsStyle = .abbreviated
    return f.string(from:max(0,t)) ?? ""
  }
  static func number(_ n:Double)->String {n.formatted(.number.precision(.fractionLength(0...5)))}
}

extension StructuredKind {
  func categoryValue(_ value:Int)->String {
    let w=StructuredWords.self
    let values:[Int:String]
    switch valueKind {
    case "Event":values=[0:w.recorded]
    case "Severity":values=[0:w.unspecified,1:w.none,2:w.mild,3:w.moderate,4:w.severe]
    case "Presence":values=[0:w.present,1:w.none]
    case "VaginalBleeding":values=[1:w.unspecified,2:w.light,3:w.medium,4:w.heavy,5:w.none]
    case "AppetiteChanges":values=[0:w.unspecified,1:structuredText(["无变化","無變化","No change","変化なし","변화 없음","Unverändert"]),2:structuredText(["减退","減退","Decreased","減少","감소","Verringert"]),3:structuredText(["增加","增加","Increased","増加","증가","Erhöht"])]
    case "AppleStandHour":values=[0:structuredText(["已站立","已站立","Stood","スタンド","일어섬","Gestanden"]),1:structuredText(["未站立","未站立","Idle","座位","앉아 있음","Inaktiv"])]
    case "AppleWalkingSteadinessEvent":values=[1:w.first+" · "+w.low,2:w.first+" · "+w.veryLow,3:w.repeatEvent+" · "+w.low,4:w.repeatEvent+" · "+w.veryLow]
    case "CervicalMucusQuality":values=[1:structuredText(["干燥","乾燥","Dry","乾燥","건조","Trocken"]),2:structuredText(["黏稠","黏稠","Sticky","粘着性","끈적함","Klebrig"]),3:structuredText(["乳霜状","乳霜狀","Creamy","クリーム状","크림형","Cremig"]),4:structuredText(["水状","水狀","Watery","水様","물 같음","Wässrig"]),5:structuredText(["蛋清状","蛋清狀","Egg white","卵白状","달걀 흰자형","Eiweißartig"])]
    case "Contraceptive":values=[1:w.unspecified,2:structuredText(["植入剂","植入劑","Implant","インプラント","임플란트","Implantat"]),3:structuredText(["注射","注射","Injection","注射","주사","Injektion"]),4:structuredText(["宫内节育器","子宮內避孕器","IUD","子宮内避妊器具","자궁 내 장치","Spirale"]),5:structuredText(["阴道环","陰道環","Vaginal ring","膣リング","질 링","Vaginalring"]),6:structuredText(["口服","口服","Oral","経口","경구","Oral"]),7:structuredText(["贴剂","貼劑","Patch","パッチ","패치","Pflaster"])]
    case "EnvironmentalAudioExposureEvent":values=[1:structuredText(["瞬时限值","瞬時限值","Momentary limit","瞬間上限","순간 한도","Momentangrenzwert"])]
    case "HeadphoneAudioExposureEvent":values=[1:structuredText(["七天限值","七天限值","Seven-day limit","7日間上限","7일 한도","Sieben-Tage-Grenzwert"])]
    case "LowCardioFitnessEvent":values=[1:w.low]
    case "MenopausalState":values=[1:structuredText(["绝经","停經","Menopause","閉経","폐경","Menopause"]),2:structuredText(["围绝经期","圍停經期","Perimenopause","閉経移行期","폐경 이행기","Perimenopause"]),3:w.none]
    case "OvulationTestResult":values=[1:w.negative,2:structuredText(["黄体生成素峰值","黃體生成素峰值","LH surge","LHサージ","LH 급증","LH-Anstieg"]),3:w.indeterminate,4:structuredText(["雌激素峰值","雌激素峰值","Estrogen surge","エストロゲンサージ","에스트로겐 급증","Östrogenanstieg"])]
    case "PregnancyTestResult","ProgesteroneTestResult":values=[1:w.negative,2:w.positive,3:w.indeterminate]
    case "SleepAnalysis":values=[0:structuredText(["卧床","臥床","In bed","就床","침대에 있음","Im Bett"]),1:structuredText(["睡眠（未分期）","睡眠（未分期）","Asleep (unspecified)","睡眠（段階未指定）","수면(단계 미지정)","Schlaf (nicht spezifiziert)"]),2:structuredText(["清醒","清醒","Awake","覚醒","깨어 있음","Wach"]),3:structuredText(["核心睡眠","核心睡眠","Core sleep","コア睡眠","코어 수면","Kernschlaf"]),4:structuredText(["深度睡眠","深度睡眠","Deep sleep","深い睡眠","깊은 수면","Tiefschlaf"]),5:structuredText(["快速眼动睡眠","快速動眼睡眠","REM sleep","レム睡眠","REM 수면","REM-Schlaf"])]
    default:values=[:]
    }
    return values[value] ?? w.unknown(value)
  }
}
struct StructuredField:Identifiable {
  let id=UUID()
  let label,value:String
}
struct StructuredPoint:Identifiable {
  let id=UUID()
  let x,y:Double
  var gap=false
}
struct StructuredRecord:Identifiable {
  let id:UUID
  let kind:StructuredKind
  let start,end:Date
  let sourceName:String
  let ownSource:Bool
  let title:String
  let fields:[StructuredField]
  let sample:HKSample? // in memory only for the lazy series query
}
struct StructuredPage {
  let rows:[StructuredRecord]
  let before:Date?
}

enum StructuredNativeNames {
  // Apple workout enum values; the original numeric code is always retained.
  // Known labels are localized; future unknown codes are shown explicitly.
  static let workouts:[Int:[String]]=[
    1:["美式橄榄球","美式足球","American football","アメリカンフットボール","미식축구","American Football"],
    2:["射箭","射箭","Archery","アーチェリー","양궁","Bogenschießen"],
    3:["澳式足球","澳式足球","Australian football","オーストラリアンフットボール","호주식 축구","Australian Football"],
    4:["羽毛球","羽球","Badminton","バドミントン","배드민턴","Badminton"],
    5:["棒球","棒球","Baseball","野球","야구","Baseball"],
    6:["篮球","籃球","Basketball","バスケットボール","농구","Basketball"],
    7:["保龄球","保齡球","Bowling","ボウリング","볼링","Bowling"],
    8:["拳击","拳擊","Boxing","ボクシング","복싱","Boxen"],
    9:["攀岩","攀岩","Climbing","クライミング","클라이밍","Klettern"],
    10:["板球","板球","Cricket","クリケット","크리켓","Cricket"],
    11:["交叉训练","交叉訓練","Cross training","クロストレーニング","크로스 트레이닝","Crosstraining"],
    12:["冰壶","冰壺","Curling","カーリング","컬링","Curling"],
    13:["骑行","騎乘單車","Cycling","サイクリング","사이클링","Radfahren"],
    14:["舞蹈","舞蹈","Dance","ダンス","댄스","Tanzen"],
    15:["舞蹈训练","舞蹈訓練","Dance-inspired training","ダンス系トレーニング","댄스 훈련","Tanztraining"],
    16:["椭圆机","橢圓機","Elliptical","エリプティカル","일립티컬","Crosstrainer"],
    17:["马术","馬術","Equestrian sports","馬術","승마","Reitsport"],
    18:["击剑","擊劍","Fencing","フェンシング","펜싱","Fechten"],
    19:["钓鱼","釣魚","Fishing","釣り","낚시","Angeln"],
    20:["功能性力量训练","功能性肌力訓練","Functional strength training","機能的筋力トレーニング","기능성 근력 운동","Funktionelles Krafttraining"],
    21:["高尔夫","高爾夫","Golf","ゴルフ","골프","Golf"],
    22:["体操","體操","Gymnastics","体操","체조","Turnen"],
    23:["手球","手球","Handball","ハンドボール","핸드볼","Handball"],
    24:["徒步","健行","Hiking","ハイキング","하이킹","Wandern"],
    25:["曲棍球","曲棍球","Hockey","ホッケー","하키","Hockey"],
    26:["狩猎","狩獵","Hunting","狩猟","사냥","Jagd"],
    27:["长曲棍球","長曲棍球","Lacrosse","ラクロス","라크로스","Lacrosse"],
    28:["武术","武術","Martial arts","武道","무술","Kampfsport"],
    29:["身心训练","身心訓練","Mind and body","マインド＆ボディ","심신 운동","Körper und Geist"],
    30:["混合代谢有氧训练","混合代謝有氧訓練","Mixed metabolic cardio training","複合代謝有酸素運動","혼합 대사 유산소 운동","Gemischtes Stoffwechsel-Ausdauertraining"],
    31:["桨类运动","槳類運動","Paddle sports","パドルスポーツ","패들 스포츠","Paddelsport"],
    32:["玩耍","玩耍","Play","遊び","놀이","Spielen"],
    33:["准备与恢复","準備與恢復","Preparation and recovery","準備と回復","준비 및 회복","Vorbereitung und Erholung"],
    34:["短柄墙球","短柄牆球","Racquetball","ラケットボール","라켓볼","Racquetball"],
    35:["划船","划船","Rowing","ローイング","로잉","Rudern"],
    36:["橄榄球","橄欖球","Rugby","ラグビー","럭비","Rugby"],
    37:["跑步","跑步","Running","ランニング","달리기","Laufen"],
    38:["帆船","帆船","Sailing","セーリング","세일링","Segeln"],
    39:["滑冰运动","滑冰運動","Skating sports","スケート","스케이트","Skating"],
    40:["雪上运动","雪上運動","Snow sports","スノースポーツ","설상 스포츠","Schneesport"],
    41:["足球","足球","Soccer","サッカー","축구","Fußball"],
    42:["垒球","壘球","Softball","ソフトボール","소프트볼","Softball"],
    43:["壁球","壁球","Squash","スカッシュ","스쿼시","Squash"],
    44:["爬楼梯","爬樓梯","Stair climbing","階段昇降","계단 오르기","Treppensteigen"],
    45:["冲浪运动","衝浪運動","Surfing sports","サーフィン","서핑","Surfsport"],
    46:["游泳","游泳","Swimming","水泳","수영","Schwimmen"],
    47:["乒乓球","桌球","Table tennis","卓球","탁구","Tischtennis"],
    48:["网球","網球","Tennis","テニス","테니스","Tennis"],
    49:["田径","田徑","Track and field","陸上競技","육상","Leichtathletik"],
    50:["传统力量训练","傳統肌力訓練","Traditional strength training","筋力トレーニング","전통 근력 운동","Krafttraining"],
    51:["排球","排球","Volleyball","バレーボール","배구","Volleyball"],
    52:["步行","步行","Walking","ウォーキング","걷기","Gehen"],
    53:["水上健身","水中健身","Water fitness","水中フィットネス","수중 운동","Wasserfitness"],
    54:["水球","水球","Water polo","水球","수구","Wasserball"],
    55:["水上运动","水上運動","Water sports","ウォータースポーツ","수상 스포츠","Wassersport"],
    56:["摔跤","摔角","Wrestling","レスリング","레슬링","Ringen"],
    57:["瑜伽","瑜伽","Yoga","ヨガ","요가","Yoga"],
    58:["把杆训练","把桿訓練","Barre","バレエバー","바레","Barre"],
    59:["核心训练","核心訓練","Core training","体幹トレーニング","코어 운동","Core-Training"],
    60:["越野滑雪","越野滑雪","Cross-country skiing","クロスカントリースキー","크로스컨트리 스키","Skilanglauf"],
    61:["高山滑雪","高山滑雪","Downhill skiing","ダウンヒルスキー","다운힐 스키","Abfahrtsski"],
    62:["柔韧性训练","柔軟度訓練","Flexibility","柔軟運動","유연성 운동","Beweglichkeit"],
    63:["高强度间歇训练","高強度間歇訓練","HIIT","高強度インターバルトレーニング","고강도 인터벌 훈련","HIIT"],
    64:["跳绳","跳繩","Jump rope","縄跳び","줄넘기","Seilspringen"],
    65:["踢拳","踢拳","Kickboxing","キックボクシング","킥복싱","Kickboxen"],
    66:["普拉提","皮拉提斯","Pilates","ピラティス","필라테스","Pilates"],
    67:["单板滑雪","單板滑雪","Snowboarding","スノーボード","스노보드","Snowboarden"],
    68:["楼梯训练","樓梯訓練","Stairs","階段","계단 운동","Treppen"],
    69:["踏板训练","踏板訓練","Step training","ステップトレーニング","스텝 운동","Step-Training"],
    70:["轮椅步行速度","輪椅步行速度","Wheelchair walk pace","車椅子ウォーキング","휠체어 걷기 속도","Rollstuhl-Gehtempo"],
    71:["轮椅跑步速度","輪椅跑步速度","Wheelchair run pace","車椅子ランニング","휠체어 달리기 속도","Rollstuhl-Lauftempo"],
    72:["太极拳","太極拳","Tai chi","太極拳","태극권","Tai Chi"],
    73:["混合有氧训练","混合有氧訓練","Mixed cardio","ミックスカーディオ","혼합 유산소","Gemischtes Ausdauertraining"],
    74:["手摇自行车","手搖自行車","Hand cycling","ハンドサイクリング","핸드 사이클링","Handcycling"],
    75:["飞盘运动","飛盤運動","Disc sports","ディスクスポーツ","디스크 스포츠","Discsport"],
    76:["健身游戏","健身遊戲","Fitness gaming","フィットネスゲーム","피트니스 게임","Fitness-Gaming"],
    77:["有氧舞蹈","有氧舞蹈","Cardio dance","カーディオダンス","유산소 댄스","Cardio-Tanz"],
    78:["社交舞蹈","社交舞蹈","Social dance","ソーシャルダンス","소셜 댄스","Gesellschaftstanz"],
    79:["匹克球","匹克球","Pickleball","ピックルボール","피클볼","Pickleball"],
    80:["整理运动","緩和運動","Cooldown","クールダウン","정리 운동","Abkühlen"],
    82:["游泳骑行跑步","游泳騎行跑步","Swim-bike-run","スイム・バイク・ラン","수영·사이클·달리기","Schwimmen-Radfahren-Laufen"],
    83:["转换","轉換","Transition","トランジション","전환","Wechsel"],
    84:["水下潜水","水下潛水","Underwater diving","ダイビング","잠수","Tauchen"],
    3000:["其他训练","其他訓練","Other workout","その他のワークアウト","기타 운동","Sonstiges Training"]
  ]
  static func workout(_ type:HKWorkoutActivityType)->String {
    let code=Int(type.rawValue)
    return workouts[code].map(structuredText) ?? StructuredWords.unknown(code)
  }
  static func mood(_ code:Int)->String {
    let names=[
      ["非常不愉快","非常不愉快","Very unpleasant","非常に不快","매우 불쾌함","Sehr unangenehm"],
      ["不愉快","不愉快","Unpleasant","不快","불쾌함","Unangenehm"],
      ["稍不愉快","稍不愉快","Slightly unpleasant","やや不快","약간 불쾌함","Etwas unangenehm"],
      ["中性","中性","Neutral","中立","보통","Neutral"],
      ["稍愉快","稍愉快","Slightly pleasant","やや快い","약간 즐거움","Etwas angenehm"],
      ["愉快","愉快","Pleasant","快い","즐거움","Angenehm"],
      ["非常愉快","非常愉快","Very pleasant","非常に快い","매우 즐거움","Sehr angenehm"]
    ]
    return names.indices.contains(code-1) ? structuredText(names[code-1]):StructuredWords.unknown(code)
  }
  static let moodLabels:[[String]]=[
    ["惊奇","驚奇","Amazed","驚嘆","놀라움","Erstaunt"],["开心","開心","Amused","愉快","즐거움","Amüsiert"],
    ["愤怒","憤怒","Angry","怒り","화남","Wütend"],["焦虑","焦慮","Anxious","不安","불안","Ängstlich"],
    ["羞愧","羞愧","Ashamed","恥じる","수치심","Beschämt"],["勇敢","勇敢","Brave","勇敢","용감함","Mutig"],
    ["平静","平靜","Calm","落ち着き","차분함","Ruhig"],["满足","滿足","Content","満ち足りた","만족","Zufrieden"],
    ["失望","失望","Disappointed","失望","실망","Enttäuscht"],["气馁","氣餒","Discouraged","落胆","낙담","Entmutigt"],
    ["厌恶","厭惡","Disgusted","嫌悪","혐오","Angewidert"],["尴尬","尷尬","Embarrassed","困惑","당황","Verlegen"],
    ["兴奋","興奮","Excited","興奮","신남","Aufgeregt"],["沮丧","沮喪","Frustrated","いらだち","좌절","Frustriert"],
    ["感激","感激","Grateful","感謝","감사","Dankbar"],["内疚","內疚","Guilty","罪悪感","죄책감","Schuldig"],
    ["快乐","快樂","Happy","幸せ","행복","Glücklich"],["绝望","絕望","Hopeless","絶望","절망","Hoffnungslos"],
    ["烦躁","煩躁","Irritated","いらいら","짜증","Gereizt"],["嫉妒","嫉妒","Jealous","嫉妬","질투","Eifersüchtig"],
    ["喜悦","喜悅","Joyful","喜び","기쁨","Freudig"],["孤独","孤獨","Lonely","孤独","외로움","Einsam"],
    ["热情","熱情","Passionate","情熱","열정","Leidenschaftlich"],["安宁","安寧","Peaceful","安らぎ","평온","Friedlich"],
    ["自豪","自豪","Proud","誇り","자부심","Stolz"],["如释重负","如釋重負","Relieved","安堵","안도","Erleichtert"],
    ["悲伤","悲傷","Sad","悲しみ","슬픔","Traurig"],["害怕","害怕","Scared","恐怖","두려움","Verängstigt"],
    ["压力","壓力","Stressed","ストレス","스트레스","Gestresst"],["惊讶","驚訝","Surprised","驚き","놀람","Überrascht"],
    ["担忧","擔憂","Worried","心配","걱정","Besorgt"],["烦恼","煩惱","Annoyed","迷惑","성가심","Genervt"],
    ["自信","自信","Confident","自信","자신감","Selbstbewusst"],["精疲力尽","精疲力盡","Drained","疲弊","기진맥진","Erschöpft"],
    ["充满希望","充滿希望","Hopeful","希望","희망","Hoffnungsvoll"],["漠然","漠然","Indifferent","無関心","무관심","Gleichgültig"],
    ["不堪重负","不堪重負","Overwhelmed","圧倒","벅참","Überfordert"],["满意","滿意","Satisfied","満足","만족","Befriedigt"]
  ]
  static let moodAssociations:[[String]]=[
    ["社区","社區","Community","地域社会","지역 사회","Gemeinschaft"],["时事","時事","Current events","時事","시사","Aktuelle Ereignisse"],
    ["约会","約會","Dating","デート","데이트","Dating"],["教育","教育","Education","教育","교육","Bildung"],
    ["家庭","家庭","Family","家族","가족","Familie"],["健身","健身","Fitness","フィットネス","운동","Fitness"],
    ["朋友","朋友","Friends","友人","친구","Freunde"],["健康","健康","Health","健康","건강","Gesundheit"],
    ["爱好","愛好","Hobbies","趣味","취미","Hobbys"],["身份认同","身分認同","Identity","アイデンティティ","정체성","Identität"],
    ["财务","財務","Money","お金","돈","Geld"],["伴侣","伴侶","Partner","パートナー","파트너","Partner"],
    ["自我照顾","自我照顧","Self-care","セルフケア","자기 돌봄","Selbstfürsorge"],["精神生活","精神生活","Spirituality","精神性","영성","Spiritualität"],
    ["任务","任務","Tasks","タスク","일","Aufgaben"],["旅行","旅行","Travel","旅行","여행","Reisen"],
    ["工作","工作","Work","仕事","직장","Arbeit"],["天气","天氣","Weather","天気","날씨","Wetter"]
  ]
  static func lookup(_ labels:[[String]],_ code:Int)->String {
    labels.indices.contains(code-1) ? structuredText(labels[code-1]):StructuredWords.unknown(code)
  }
  static func ecg(_ code:Int)->String {
    let names:[Int:[String]]=[
      1:["窦性心律","竇性心律","Sinus rhythm","洞調律","동리듬","Sinusrhythmus"],
      2:["房颤","心房顫動","Atrial fibrillation","心房細動","심방세동","Vorhofflimmern"],
      3:["无法判定：心率偏低","無法判定：心率偏低","Inconclusive: low heart rate","判定不能：低心拍数","판정 불가: 낮은 심박수","Nicht eindeutig: niedrige Herzfrequenz"],
      4:["无法判定：心率偏高","無法判定：心率偏高","Inconclusive: high heart rate","判定不能：高心拍数","판정 불가: 높은 심박수","Nicht eindeutig: hohe Herzfrequenz"],
      5:["无法判定：信号质量不足","無法判定：訊號品質不足","Inconclusive: poor recording","判定不能：記録品質不足","판정 불가: 신호 품질 낮음","Nicht eindeutig: schlechte Aufzeichnung"],
      6:["无法判定","無法判定","Inconclusive","判定不能","판정 불가","Nicht eindeutig"]
    ]
    return code==0 ? StructuredWords.unspecified:names[code].map(structuredText) ?? StructuredWords.unknown(code)
  }
}

struct StructuredKindRow:View {
  let kind:StructuredKind
  var body:some View {
    Label {
      Text(kind.title).foregroundStyle(.primary)
    } icon:{
      Image(systemName:kind.group.icon).foregroundStyle(kind.group.color).frame(width:25)
        .accessibilityHidden(true)
    }
  }
}
struct StructuredRecordsHub:View {
  @ObservedObject var health:HealthBridge
  @Environment(\.dismiss) private var dismiss
  @State private var search=""
  var body:some View {
    List {
      ForEach(StructuredGroup.allCases,id:\.self){group in
        let kinds=StructuredKind.supported.filter{$0.group==group && (search.isEmpty || $0.names.contains{ $0.localizedCaseInsensitiveContains(search) } || $0.id.localizedCaseInsensitiveContains(search))}
        if !kinds.isEmpty {
          Section {
            ForEach(kinds) {kind in
              NavigationLink {StructuredRecordHistory(kind:kind,health:health)} label:{StructuredKindRow(kind:kind)}
                .accessibilityIdentifier("structured-kind-"+kind.id)
            }
          } header:{primarySectionTitle(group.title)}
        }
      }
    }
    .listStyle(.insetGrouped)
    .searchable(text:$search,prompt:structuredText(["搜索系统记录","搜尋系統記錄","Search system records","システム記録を検索","시스템 기록 검색","Systemeinträge suchen"]))
    .navigationTitle(StructuredWords.title)
    .navigationBarTitleDisplayMode(.inline)
    .onChange(of:health.refreshVersion){_,_ in if !health.structuredAccessEnabled{dismiss()}}
    #if DEBUG && targetEnvironment(simulator)
    .task {
      if ProcessInfo.processInfo.arguments.contains("-uiStructuredFixture"){try! health.verifyStructuredFixtures()}
    }
    #endif
  }
}
struct StructuredRecordHistory:View {
  let kind:StructuredKind
  @ObservedObject var health:HealthBridge
  @Environment(\.dismiss) private var dismiss
  @Environment(\.healthPreferences) var preferences
  @State private var requested=false
  @State private var initialized=false
  @State private var requesting=false
  @State private var rows:[StructuredRecord]=[]
  @State private var before:Date?
  @State private var loading=false
  @State private var error=false
  @State private var token=UUID()
  @State private var loadTask:Task<Void,Never>?
  @State private var requestTask:Task<Void,Never>?
  private let preferenceKey="structuredHealthReadRequests.v1"
  private func authorize() async {
    guard !requesting else{return}
    requesting=true;error=false
    defer{requesting=false}
    let captured=token
    let completed=await health.requestStructured(kind)
    guard !Task.isCancelled,token==captured else{return}
    guard completed else{error=true;return}
    var ids=Set(preferences.stringArray(forKey:preferenceKey) ?? [])
    ids.insert(kind.id);preferences.set(ids.sorted(),forKey:preferenceKey)
    requested=true;await load(reset:true)
  }
  private func load(reset:Bool=false) async {
    if reset {token=UUID();rows=[];before=nil;loading=false}
    guard !loading,requested else{return}
    let captured=token
    loading=true;error=false
    defer{if token==captured{loading=false}}
    do {
      let page=try await health.structuredPage(kind,before:before)
      guard !Task.isCancelled,token==captured else{return}
      let known=Set(rows.map(\.id));rows += page.rows.filter{!known.contains($0.id)}
      before=page.before
    } catch {if !Task.isCancelled,token==captured{self.error=true}}
  }
  var body:some View {
    List {
      if !requested {
        Section {
          Text(StructuredWords.permissionNote).foregroundStyle(.secondary)
          Button(StructuredWords.permission){requestTask=Task{await authorize()}}
            .disabled(requesting).accessibilityIdentifier("structured-request")
          if requesting {ProgressView()}
        }
      } else {
        if rows.isEmpty && !loading {
          ContentUnavailableView(StructuredWords.empty,systemImage:kind.group.icon)
        }
        Section {
          ForEach(rows){record in
            NavigationLink {
              StructuredRecordDetail(record:record,health:health)
            } label:{
              HStack(spacing:10){
                StructuredSourceIcon(own:record.ownSource,group:record.kind.group)
                VStack(alignment:.leading,spacing:3){
                  Text(record.title).font(.body.weight(.medium)).foregroundStyle(.primary)
                  if !record.sourceName.isEmpty {Text(record.sourceName).font(.caption2).foregroundStyle(.secondary)}
                }
                Spacer(minLength:6)
                Text(compactMetricDate(record.end)+" "+record.end.formatted(.dateTime.hour().minute()))
                  .font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
              }
            }.accessibilityIdentifier("structured-record")
          }
          if loading {ProgressView().frame(maxWidth:.infinity)}
          if before != nil && !loading {Button(StructuredWords.more){loadTask=Task{await load()}}.accessibilityIdentifier("structured-load-more")}
        }
        Section {
          Text(StructuredWords.readOnly).font(.footnote).foregroundStyle(.secondary)
          Button(StructuredWords.permission){requestTask=Task{await authorize()}}
            .disabled(requesting).accessibilityIdentifier("structured-request")
          Button(StructuredWords.retry){loadTask=Task{await load(reset:true)}}
            .disabled(loading).accessibilityIdentifier("structured-refresh")
        }
      }
      if error {Text(StructuredWords.readError).foregroundStyle(.secondary).accessibilityIdentifier("structured-error")}
    }
    .listStyle(.insetGrouped)
    .navigationTitle(kind.title)
    .navigationBarTitleDisplayMode(.inline)
    .task {
      guard !initialized else{return};initialized=true
      requested=(preferences.stringArray(forKey:preferenceKey) ?? []).contains(kind.id)
      if requested {await load(reset:true)}
    }
    .onChange(of:health.refreshVersion){_,_ in
      if !health.structuredAccessEnabled {
        loadTask?.cancel();requestTask?.cancel();token=UUID();rows=[];before=nil;dismiss()
      }
    }
    .onDisappear {
      // Navigating into a detail keeps the selected already-authorized list in
      // memory. In-flight page results can't repopulate a departed view.
      loadTask?.cancel();requestTask?.cancel()
      token=UUID();loading=false;requesting=false
    }
  }
}
private struct StructuredSourceIcon:View {
  let own:Bool
  let group:StructuredGroup
  var body:some View {
    if own {
      Image("HistorySourceIcon").resizable().scaledToFit().frame(width:28,height:28)
        .clipShape(RoundedRectangle(cornerRadius:6)).accessibilityHidden(true)
    } else {
      Image(systemName:"heart.text.square").font(.system(size:22)).foregroundStyle(group.color)
        .frame(width:28).accessibilityHidden(true)
    }
  }
}
struct StructuredRecordDetail:View {
  let record:StructuredRecord
  @ObservedObject var health:HealthBridge
  @Environment(\.dismiss) private var dismiss
  @State private var series:[StructuredPoint]=[]
  @State private var loading=false
  @State private var error=false
  @State private var queryTask:Task<Void,Never>?
  var body:some View {
    List {
      Section {
        HStack(spacing:10) {
          StructuredSourceIcon(own:record.ownSource,group:record.kind.group)
          Text(record.title).font(.title2.bold()).foregroundStyle(.primary)
        }
        LabeledContent(StructuredWords.start,value:record.start.formatted())
        if record.end != record.start {LabeledContent(StructuredWords.end,value:record.end.formatted())}
        LabeledContent(StructuredWords.source,value:record.sourceName)
      }
      if !record.fields.isEmpty {
        Section {
          ForEach(record.fields){field in
            LabeledContent {
              Text(field.value).multilineTextAlignment(.trailing).foregroundStyle(.secondary)
                .fixedSize(horizontal:false,vertical:true)
            } label:{Text(field.label).foregroundStyle(.primary).fixedSize(horizontal:false,vertical:true)}
            .accessibilityIdentifier("structured-field")
          }
        } header:{primarySectionTitle(record.kind.title)}
      }
      if record.kind.id=="ecg" || record.kind.id=="heartbeat" {
        Section {
          if loading {ProgressView().frame(maxWidth:.infinity)}
          else if error {Text(StructuredWords.readError).foregroundStyle(.secondary);Button(StructuredWords.retry){queryTask=Task{await loadSeries()}}}
          else if series.isEmpty {Text(StructuredWords.empty).foregroundStyle(.secondary)}
          else if record.kind.id=="ecg" {
            StructuredWaveform(points:series).frame(height:210).accessibilityElement(children:.ignore).accessibilityLabel(StructuredWords.waveform).accessibilityIdentifier("structured-waveform")
            Text(StructuredWords.sampleCount+": "+String(series.count)).font(.caption).foregroundStyle(.secondary)
          } else {
            ForEach(series){point in
              LabeledContent(StructuredWords.number(point.x)+" s",value:point.gap ? StructuredWords.gap:"")
                .accessibilityIdentifier("structured-heartbeat")
            }
          }
        } header:{primarySectionTitle(record.kind.id=="ecg" ? StructuredWords.waveform:StructuredWords.beatTimes)}
      }
      Text(StructuredWords.readOnly).foregroundStyle(.secondary).font(.footnote)
    }.navigationTitle(record.kind.title).navigationBarTitleDisplayMode(.inline)
      .task {if record.kind.id=="ecg" || record.kind.id=="heartbeat" {await loadSeries()}}
      .onChange(of:health.refreshVersion){_,_ in if !health.structuredAccessEnabled{queryTask?.cancel();series=[];dismiss()}}
      .onDisappear {queryTask?.cancel();series=[]}
  }
  private func loadSeries() async {
    guard !loading else{return};loading=true;error=false
    defer{loading=false}
    do {let data=try await health.structuredSeries(record);if !Task.isCancelled {series=data}}
    catch {if !Task.isCancelled{self.error=true}}
  }
}
/// Draw the recorded samples at their actual times, not an interpolated ECG
/// template. Axis labels are raw voltage/time, with no diagnostic interpretation.
private struct StructuredWaveform:View {
  let points:[StructuredPoint]
  var body:some View {
    GeometryReader{geometry in
      let low=points.map(\.y).min() ?? 0,high=points.map(\.y).max() ?? 0
      let first=points.first?.x ?? 0,last=points.last?.x ?? 0
      let span=max(high-low,0.001),duration=max(last-first,0.001)
      VStack(alignment:.leading,spacing:3) {
        HStack{Text(StructuredWords.number(high)+" µV");Spacer()}
          .font(.caption2).foregroundStyle(.secondary)
        Canvas{ctx,size in
          let gridPath=Path{p in
            for i in 0...4 {let y=size.height*CGFloat(i)/4;p.move(to:.init(x:0,y:y));p.addLine(to:.init(x:size.width,y:y))}
          }
          ctx.stroke(gridPath,with:.color(.secondary.opacity(0.2)),lineWidth:0.7)
          let waveform=Path{p in
            for (i,v) in points.enumerated(){
              let xy=CGPoint(x:size.width*CGFloat((v.x-first)/duration),y:size.height*CGFloat((high-v.y)/span))
              if i==0 || v.gap {p.move(to:xy)} else{p.addLine(to:xy)}
            }
          }
          ctx.stroke(waveform,with:.color(.red),lineWidth:1.0)
        }.clipped()
        HStack{Text(StructuredWords.number(low)+" µV");Spacer()}
          .font(.caption2).foregroundStyle(.secondary)
        HStack{Text(StructuredWords.number(first)+" s");Spacer();Text(StructuredWords.number(last)+" s")}
          .font(.caption2).foregroundStyle(.secondary)
      }
    }
  }
}

extension StructuredNativeNames {
  static func assessmentRisk(_ code:Int,phq:Bool)->String {
    let labels:[Int:String]=[
      1:structuredText(["无或极轻","無或極輕","None to minimal","なし〜ごく軽度","없음~최소","Keine bis minimal"]),
      2:StructuredWords.mild,3:StructuredWords.moderate,
      4:phq ? structuredText(["中重度","中重度","Moderately severe","中等度〜重度","중등도 이상","Mäßig schwer"]):StructuredWords.severe,
      5:StructuredWords.severe]
    return labels[code] ?? StructuredWords.unknown(code)
  }
  static func assessmentAnswer(_ code:Int)->String {
    let labels:[Int:[String]]=[
      0:["完全没有","完全沒有","Not at all","まったくない","전혀 없음","Überhaupt nicht"],
      1:["有几天","有幾天","Several days","数日","며칠","An mehreren Tagen"],
      2:["超过一半天数","超過一半天數","More than half the days","半分以上の日","절반 이상의 날","An mehr als der Hälfte der Tage"],
      3:["几乎每天","幾乎每天","Nearly every day","ほぼ毎日","거의 매일","Beinahe jeden Tag"],
      4:["不愿回答","不願回答","Prefer not to answer","回答したくない","답변하지 않음","Keine Antwort bevorzugt"]]
    return labels[code].map(structuredText) ?? StructuredWords.unknown(code)
  }
}
