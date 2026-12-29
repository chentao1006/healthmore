package com.ct106.healthmore

import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate
import java.time.ZoneId

class HealthChartTest {
    private val zone=ZoneId.of("America/Los_Angeles")
    private fun d(month:Int,day:Int,hour:Int=12)=LocalDate.of(2026,month,day).atTime(hour,0).atZone(zone).toInstant().toEpochMilli()
    @Test fun annualMonthlyBinsAndMissingData() {
        val trend=metricTrend(listOf(TrendSample(d(1,4),72.0),TrendSample(d(1,12),80.0),TrendSample(d(3,1),90.0),TrendSample(d(12,28),78.0)),365,TrendPolicy.MEAN,d(12,28),zone)
        assertEquals(12,trend.ticks.size);assertEquals(3,trend.buckets.size)
        assertEquals(76.0,trend.buckets.first().value,0.0001);assertEquals(80.0,trend.summary!!,0.0001)
        assertNotEquals(trend.buckets.first().series,trend.buckets[1].series)
        val empty=metricTrend(emptyList(),365,TrendPolicy.MEAN,d(12,28),zone)
        assertNull(empty.summary);assertTrue(empty.buckets.isEmpty())
    }
    @Test fun calendarDSTAndCumulativeDailyDeduplication() {
        val day=metricTrend(listOf(TrendSample(d(3,8,1),2.0),TrendSample(d(3,8,3),4.0)),1,TrendPolicy.MEAN,d(3,8),zone)
        assertEquals(23L*3600*1000,day.end-day.start);assertEquals(2,day.buckets.size)
        val total=metricTrend(listOf(TrendSample(d(12,27,0),8000.0,true),TrendSample(d(12,27),8000.0),TrendSample(d(12,28),4500.0,true)),7,TrendPolicy.SUM,d(12,28),zone)
        assertEquals(12500.0,total.summary!!,0.0001);assertEquals(2,total.buckets.size)
    }
    @Test fun logarithmicAudioUsesLatest() {
        val trend=metricTrend(listOf(TrendSample(d(12,27),70.0),TrendSample(d(12,28),90.0)),365,TrendPolicy.LATEST,d(12,28),zone)
        assertEquals(90.0,trend.summary!!,0.0001);assertEquals(90.0,trend.buckets.single().value,0.0001)
    }
    @Test fun latestHistoricalViewportAtEachGranularity() {
        val old=LocalDate.of(2024,11,3).atTime(23,30).atZone(zone).toInstant().toEpochMilli()
        val now=d(12,28)
        val samples=listOf(TrendSample(old,138.0))
        for(period in listOf(1,7,30,180,365)) {
            val anchor=preferredTrendAnchor(samples,period,now,zone)
            val chart=metricTrend(samples,period,TrendPolicy.MEAN,anchor,zone)
            assertEquals(old,anchor)
            assertTrue(old in chart.start until chart.end)
            assertEquals(138.0,chart.summary!!,0.0001)
        }
        assertEquals(now,preferredTrendAnchor(samples+TrendSample(d(12,20),80.0),30,now,zone))
        assertEquals(now,preferredTrendAnchor(emptyList(),365,now,zone))
        assertEquals(old,preferredTrendAnchor(samples+TrendSample(now,Double.NaN),30,now,zone))
    }
    @Test fun selectedDetailGranularityPersistsWithoutHealthData() {
        val context=androidx.test.platform.app.InstrumentationRegistry.getInstrumentation().targetContext
        val name="test-chart-period-"+java.util.UUID.randomUUID()
        val prefs=context.getSharedPreferences(name,android.content.Context.MODE_PRIVATE)
        try {
            assertEquals(30,readDetailPeriod(prefs))
            for(period in listOf(1,7,30,180,365)) {
                writeDetailPeriod(prefs,period)
                val reopened=context.getSharedPreferences(name,android.content.Context.MODE_PRIVATE)
                assertEquals(period,readDetailPeriod(reopened))
            }
            prefs.edit().putInt(DETAIL_PERIOD_KEY,99).commit()
            assertEquals(30,readDetailPeriod(prefs))
            assertEquals(setOf(DETAIL_PERIOD_KEY),prefs.all.keys)
        } finally {context.deleteSharedPreferences(name)}
    }
    @Test fun swipeCalendarPagesRespectMonthYearAndDST() {
        fun bounds(anchor:Long,p:Int)=metricTrend(emptyList(),p,TrendPolicy.MEAN,anchor,zone)
        val now=d(12,28)
        val marchDay=d(3,8)
        val day=bounds(marchDay,1)
        val previousDay=bounds(pageTrendAnchor(marchDay,1,-1,now,zone),1)
        assertEquals(day.start,previousDay.end)
        assertEquals(23L*3600*1000,day.end-day.start)
        val week=bounds(d(3,10),7)
        assertEquals(week.start,bounds(pageTrendAnchor(d(3,10),7,-1,now,zone),7).end)
        val february=bounds(pageTrendAnchor(d(3,31),30,-1,now,zone),30)
        assertEquals(LocalDate.of(2026,2,1).atStartOfDay(zone).toInstant().toEpochMilli(),february.start)
        assertEquals(LocalDate.of(2026,3,1).atStartOfDay(zone).toInstant().toEpochMilli(),february.end)
        val half=bounds(d(12,28),180)
        assertEquals(half.start,bounds(pageTrendAnchor(now,180,-1,now,zone),180).end)
        val year=bounds(now,365)
        assertEquals(year.start,bounds(pageTrendAnchor(now,365,-1,now,zone),365).end)
        for(p in listOf(1,7,30,180,365)){
            val older=pageTrendAnchor(now,p,-1,now,zone)
            val restored=pageTrendAnchor(older,p,1,now,zone)
            assertEquals(bounds(now,p).start,bounds(restored,p).start)
            assertEquals(now,pageTrendAnchor(now,p,1,now,zone))
            val empty=metricTrend(listOf(TrendSample(now,10.0)),p,TrendPolicy.MEAN,older,zone)
            assertTrue(empty.buckets.isEmpty())
        }
        val future=LocalDate.of(2028,1,1).atStartOfDay(zone).toInstant().toEpochMilli()
        assertEquals(now,preferredTrendAnchor(listOf(TrendSample(future,1.0)),30,now,zone))
    }
    @Test fun weeklyNewerClampReachesCurrentWindowInsteadOfFuture(){
        val now=d(12,28)
        val past=d(12,25)
        val next=pageTrendAnchor(past,7,1,now,zone)
        assertEquals(now,next)
        assertEquals(metricTrend(emptyList(),7,TrendPolicy.MEAN,now,zone).end,metricTrend(emptyList(),7,TrendPolicy.MEAN,next,zone).end)
    }
    @Test fun compatibleDisplayUnitConversionUsesActualCatalog() {
        val context=androidx.test.platform.app.InstrumentationRegistry.getInstrumentation().targetContext
        val metrics=catalog(context).associateBy{it.id}
        val weight=metrics.getValue("weight");val glucose=metrics.getValue("GLU");val uric=metrics.getValue("UA");val heart=metrics.getValue("HR")
        assertEquals(138.0,metricConvertedValue(138*weight.factors.getValue("lb"),weight,"lb"),0.00001)
        assertEquals(5.5/glucose.factors.getValue("mg/dL"),metricConvertedValue(5.5,glucose,"mg/dL"),0.00001)
        assertEquals(360/uric.factors.getValue("mg/dL"),metricConvertedValue(360.0,uric,"mg/dL"),0.00001)
        assertEquals("bpm",metricPreferredUnit(heart,"kg"))
        assertEquals("kg",metricPreferredUnit(weight,null))
        assertEquals(72.0,metricConvertedValue(72.0,heart,"kg"),0.00001)
        val values=listOf(62.0,63.0,64.0)
        assertEquals(metricConvertedValue(values.average(),weight,"lb"),values.map{metricConvertedValue(it,weight,"lb")}.average(),0.00001)
    }
}
