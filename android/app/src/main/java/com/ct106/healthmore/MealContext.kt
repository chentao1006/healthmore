package com.ct106.healthmore
import android.content.Context

internal val mealContextValues=listOf("unspecified","fasting","before_meal","after_meal")
internal val legacyGlucoseIds=setOf("FPG","PPG")
internal fun displayMetricId(id:String)=if(id in legacyGlucoseIds)"GLU" else id
internal fun isGlucoseMetric(id:String)=displayMetricId(id)=="GLU"
internal fun normalizedDisplayIds(ids:List<String>)=ids.map(::displayMetricId).distinct()
fun readingMealContext(row:Reading):String? = row.mealContext ?: when(row.metric) {
    "FPG" -> "fasting"
    "PPG" -> "after_meal"
    else -> null
}
internal fun validMealContext(metric:String,value:String?):Boolean =
    value==null || (isGlucoseMetric(metric) && value in mealContextValues)
fun mealContextLabel(context:Context,value:String):String? =
    when(value) {
        "unspecified" -> context.getString(R.string.meal_unspecified)
        "fasting" -> context.getString(R.string.meal_fasting)
        "before_meal" -> context.getString(R.string.meal_before)
        "after_meal" -> context.getString(R.string.meal_after)
        else -> null
    }
fun mealContextText(context:Context,row:Reading):String?=readingMealContext(row)?.let{mealContextLabel(context,it)}
