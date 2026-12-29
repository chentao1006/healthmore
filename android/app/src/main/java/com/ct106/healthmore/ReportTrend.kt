package com.ct106.healthmore

import java.time.*
import java.time.temporal.ChronoUnit

/** Report chart only. Raw export rows are never replaced by these derived bins. */
internal enum class ReportTrendBin { HOUR, DAY, WEEK, MONTH, YEAR }
internal data class ReportTrendPoint(val start:Long,val end:Long,val value:Double,val low:Double,val high:Double,val secondary:Double?,val count:Int)
internal data class ReportTrendSeries(val bin:ReportTrendBin,val yearStep:Int,val policy:String,val points:List<ReportTrendPoint>,val start:Long,val end:Long)
internal fun reportTrendSeries(rows:List<ReportRow>,snapshot:ReportSnapshot):ReportTrendSeries {
    require(rows.isNotEmpty())
    val zone=snapshot.zone
    val ordered=rows.sortedBy{it.row.time}
    fun date(r:ReportRow)=Instant.ofEpochMilli(r.row.time).atZone(zone).toLocalDate()
    // All-time uses the actual available span, not a synthetic 1900 date.
    val first=if(snapshot.config.range=="all")date(ordered.first())else snapshot.config.from
    val last=if(snapshot.config.range=="all")date(ordered.last())else snapshot.config.to
    val days=ChronoUnit.DAYS.between(first,last)+1
    val months=ChronoUnit.MONTHS.between(first.withDayOfMonth(1),last.withDayOfMonth(1))+1
    val years=(last.year-first.year+1).coerceAtLeast(1)
    val bin=when {
        snapshot.config.range in setOf("year","thisYear")->ReportTrendBin.MONTH
        snapshot.config.range in setOf("sixMonths","threeMonths")->ReportTrendBin.WEEK
        days<=1 -> ReportTrendBin.HOUR
        days<=31 -> ReportTrendBin.DAY
        days<=183 -> ReportTrendBin.WEEK
        months<=60 -> ReportTrendBin.MONTH
        else -> ReportTrendBin.YEAR
    }
    val yearStep=if(bin==ReportTrendBin.YEAR)((years+59L)/60L).toInt().coerceAtLeast(1) else 1
    fun edge(time:Long):ZonedDateTime {
        val t=Instant.ofEpochMilli(time).atZone(zone)
        val d=t.toLocalDate()
        return when(bin){
            ReportTrendBin.HOUR -> t.truncatedTo(ChronoUnit.HOURS)
            ReportTrendBin.DAY -> d.atStartOfDay(zone)
            ReportTrendBin.WEEK -> d.minusDays((d.dayOfWeek.value-1).toLong()).atStartOfDay(zone)
            ReportTrendBin.MONTH -> d.withDayOfMonth(1).atStartOfDay(zone)
            ReportTrendBin.YEAR -> LocalDate.of(first.year+Math.floorDiv(d.year-first.year,yearStep)*yearStep,1,1).atStartOfDay(zone)
        }
    }
    fun end(start:ZonedDateTime)=when(bin){
        ReportTrendBin.HOUR->start.plusHours(1)
        ReportTrendBin.DAY->start.toLocalDate().plusDays(1).atStartOfDay(zone)
        ReportTrendBin.WEEK->start.toLocalDate().plusWeeks(1).atStartOfDay(zone)
        ReportTrendBin.MONTH->start.toLocalDate().plusMonths(1).atStartOfDay(zone)
        ReportTrendBin.YEAR->start.toLocalDate().plusYears(yearStep.toLong()).atStartOfDay(zone)
    }
    val policy=ordered.first().metric.aggregation
    fun reduce(values:List<Double>)=when(policy){"sum"->values.sum();"latest"->values.last();else->values.average()}
    val points=ordered.groupBy{edge(it.row.time)}.mapNotNull{(start,group)->
        val values=group.map{it.row.value}
        val secondary=group.mapNotNull{r->r.row.secondary?.let{it*(r.metric.factors[r.row.unit]?:1.0)}}
        val value=reduce(values)
        if(!value.isFinite())null else ReportTrendPoint(start.toInstant().toEpochMilli(),end(start).toInstant().toEpochMilli(),value,values.minOrNull()!!,values.maxOrNull()!!,secondary.takeIf{it.isNotEmpty()}?.let(::reduce)?.takeIf{it.isFinite()},group.size)
    }.sortedBy{it.start}
    val visibleStart=edge(first.atStartOfDay(zone).toInstant().toEpochMilli())
    val visibleLast=edge(last.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()-1)
    return ReportTrendSeries(bin,yearStep,policy,points,visibleStart.toInstant().toEpochMilli(),end(visibleLast).toInstant().toEpochMilli())
}

internal fun reportTrendLabel(s:ReportSnapshot,series:ReportTrendSeries):String {
    val bin=when(series.bin){
        ReportTrendBin.HOUR->reportWord(s,"hourly")
        ReportTrendBin.DAY->reportWord(s,"day")
        ReportTrendBin.WEEK->reportWord(s,"week")
        ReportTrendBin.MONTH->reportWord(s,"month")
        ReportTrendBin.YEAR->if(series.yearStep==1)reportWord(s,"year")else "${series.yearStep} "+reportWord(s,"years")
    }
    val mode=when(series.policy){"sum"->reportWord(s,"total");"latest"->reportWord(s,"latest");else->reportWord(s,"mean")}
    return "$bin · $mode · ${series.points.size} "+reportWord(s,"bins")+
        if(series.policy!="sum"&&series.points.any{it.count>1&&it.low!=it.high})" · "+reportWord(s,"minimum")+"–"+reportWord(s,"maximum")else ""
}
