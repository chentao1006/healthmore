package com.ct106.healthmore

private val simplified=mapOf(
        "cm" to "厘米","m" to "米","km" to "公里","kg" to "千克","lb" to "磅","in" to "英寸","ft" to "英尺",
        "bpm" to "次/分","/min" to "次/分","mmHg" to "毫米汞柱","mmol/L" to "毫摩尔/升","mg/dL" to "毫克/分升",
        "μmol/L" to "微摩尔/升","g/L" to "克/升","g/dL" to "克/分升","mg/L" to "毫克/升","μg/L" to "微克/升",
        "°C" to "摄氏度","min" to "分钟","h" to "小时","steps" to "步","kcal" to "千卡","mL" to "毫升","L" to "升",
        "L/min" to "升/分","m/s" to "米/秒","ms" to "毫秒","count" to "次","floors" to "层","pushes" to "次","strokes" to "次",
        "drinks" to "杯","W" to "瓦","rpm" to "转/分","steps/min" to "步/分","score" to "分","index" to "指数",
        "IU" to "国际单位","kcal/day" to "千卡/天","mg" to "毫克","μg" to "微克","g" to "克","kcal/kg/h" to "千卡/千克/小时",
        "mL/kg/min" to "毫升/千克/分","10⁹/L" to "10⁹/升","10¹²/L" to "10¹²/升","IU/L" to "国际单位/升",
        "U/L" to "单位/升","IU/mL" to "国际单位/毫升","ng/mL(FEU)" to "纳克/毫升 (FEU)","ng/mL(DDU)" to "纳克/毫升 (DDU)",
        "mg/L(FEU)" to "毫克/升 (FEU)","mg/L(DDU)" to "毫克/升 (DDU)","μg/L(FEU)" to "微克/升 (FEU)","μg/L(DDU)" to "微克/升 (DDU)",
        "μg/mL(FEU)" to "微克/毫升 (FEU)","μg/mL(DDU)" to "微克/毫升 (DDU)","s" to "秒","mIU/L" to "毫国际单位/升","μIU/mL" to "微国际单位/毫升","ng/mL" to "纳克/毫升",
        "pg/mL" to "皮克/毫升","nmol/L" to "纳摩尔/升","pmol/L" to "皮摩尔/升","fL" to "飞升","pg" to "皮克",
        "mg/g" to "毫克/克","mm/h" to "毫米/小时","kg/m²" to "千克/平方米","mL/min/1.73m²" to "毫升/分/1.73平方米"
    )

/** Localize presentation only. Database, factor keys and exchange always use canonical tokens. */
internal fun localizedUnit(unit:String,language:String,custom:Boolean=false):String {
    if(custom || unit.isBlank()) return unit

    if(language=="zh-Hans") return simplified[unit]?:unit
    if(language=="zh-Hant") return simplified[unit]?.let{value ->
        val traditional=mapOf('尔' to '爾','摄' to '攝','钟' to '鐘','时' to '時','层' to '層','转' to '轉','数' to '數','国' to '國','际' to '際','单' to '單','纳' to '納','飞' to '飛')
        value.map{traditional[it]?:it}.joinToString("")
    }?:unit
    val localized=when(language) {
        "ja"->mapOf("bpm" to "回/分","/min" to "回/分","min" to "分","h" to "時間","steps" to "歩","count" to "回","floors" to "階","pushes" to "回","strokes" to "回","drinks" to "杯","score" to "点","index" to "指数","rpm" to "回転/分","steps/min" to "歩/分")
        "ko"->mapOf("bpm" to "회/분","/min" to "회/분","min" to "분","h" to "시간","steps" to "걸음","count" to "회","floors" to "층","pushes" to "회","strokes" to "회","drinks" to "잔","score" to "점","index" to "지수","rpm" to "회전/분","steps/min" to "걸음/분")
        "de"->mapOf("bpm" to "/min","/min" to "/min","steps" to "Schritte","count" to "Anzahl","floors" to "Etagen","pushes" to "Schübe","strokes" to "Züge","drinks" to "Gläser","score" to "Punkte","index" to "Index","rpm" to "U/min","steps/min" to "Schritte/min")
        "fr"->mapOf("bpm" to "bpm","/min" to "/min","steps" to "pas","count" to "nombre","floors" to "étages","pushes" to "poussées","strokes" to "mouvements","drinks" to "verres","score" to "points","index" to "indice","rpm" to "tr/min","steps/min" to "pas/min")
        "es"->mapOf("bpm" to "lpm","/min" to "/min","steps" to "pasos","count" to "veces","floors" to "pisos","pushes" to "impulsos","strokes" to "brazadas","drinks" to "vasos","score" to "puntos","index" to "índice","rpm" to "rpm","steps/min" to "pasos/min")
        "it"->mapOf("bpm" to "bpm","/min" to "/min","steps" to "passi","count" to "volte","floors" to "piani","pushes" to "spinte","strokes" to "bracciate","drinks" to "bicchieri","score" to "punti","index" to "indice","rpm" to "giri/min","steps/min" to "passi/min")
        else->emptyMap()
    }
    return localized[unit]?:unit
}
