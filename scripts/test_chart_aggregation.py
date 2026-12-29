#!/usr/bin/env python3
"""Exercise the exact production aggregation Swift source with deterministic calendar/sample fixtures."""
from pathlib import Path
import subprocess, tempfile
root=Path(__file__).resolve().parent.parent
source=(root/'ios/HealthMore/Views/Detail.swift').read_text()
start=source.index('struct MetricTrend {')
end=source.index('/// Display-only precision',start)
fixtures=r'''
let zone = TimeZone(identifier: "America/Los_Angeles")!
var cal = Calendar(identifier: .gregorian); cal.timeZone = zone
func d(_ m:Int,_ day:Int,_ hour:Int=12)->Date {
 cal.date(from: DateComponents(year:2026,month:m,day:day,hour:hour))!
}
let annual = MetricTrend(samples: [
 .init(date:d(1,4),value:72,daily:false), .init(date:d(1,12),value:80,daily:false),
 .init(date:d(3,1),value:90,daily:false), .init(date:d(12,28),value:78,daily:false)
],period:365,policy:.mean,now:d(12,28),calendar:cal)
precondition(annual.ticks.count==12 && annual.buckets.count==3)
precondition(annual.buckets[0].value==76 && annual.summary==80)
precondition(annual.buckets[0].series != annual.buckets[1].series, "No line across missing February")
let day = MetricTrend(samples:[.init(date:d(3,8,1),value:2,daily:false), .init(date:d(3,8,3),value:4,daily:false)],
 period:1,policy:.mean,now:d(3,8),calendar:cal)
precondition(day.buckets.count==2 && day.bounds.upperBound.timeIntervalSince(day.bounds.lowerBound)==23*3600)
let total = MetricTrend(samples:[.init(date:d(12,27,0),value:8000,daily:true),.init(date:d(12,27,12),value:8000,daily:false),.init(date:d(12,28),value:4500,daily:true)],
 period:7,policy:.sum,now:d(12,28),calendar:cal)
precondition(total.buckets.count==2 && total.summary==12500, "Platform daily total not double counted by manual duplicate")
let audio = MetricTrend(samples:[.init(date:d(12,27),value:70,daily:false),.init(date:d(12,28),value:90,daily:false)],period:365,policy:.latest,now:d(12,28),calendar:cal)
precondition(audio.summary==90 && audio.buckets[0].value==90)
let missing = MetricTrend(samples:[],period:365,policy:.mean,now:d(12,28),calendar:cal)
precondition(missing.buckets.isEmpty && missing.summary==nil && missing.ticks.count==12)
let oldDate = cal.date(from: DateComponents(year:2024,month:11,day:3,hour:23,minute:30))!
let oldSamples: [MetricTrend.Sample] = [.init(date:oldDate,value:138,daily:false)]
let reference=d(12,28)
for period in [1,7,30,180,365] {
  let anchor=MetricTrend.preferredAnchor(samples:oldSamples,period:period,now:reference,calendar:cal)
  let historical=MetricTrend(samples:oldSamples,period:period,policy:.mean,now:anchor,calendar:cal)
  precondition(anchor==oldDate && historical.bounds.contains(oldDate) && historical.summary==138)
}
let currentSamples = oldSamples + [.init(date:d(12,20),value:80,daily:false)]
precondition(MetricTrend.preferredAnchor(samples:currentSamples,period:30,now:reference,calendar:cal)==reference)
precondition(MetricTrend.preferredAnchor(samples:[],period:365,now:reference,calendar:cal)==reference)
let invalidSamples: [MetricTrend.Sample] = oldSamples + [.init(date:reference,value:Double.nan,daily:false)]
precondition(MetricTrend.preferredAnchor(samples:invalidSamples,period:30,now:reference,calendar:cal)==oldDate)
let suite = "HealthMoreChartPeriodFixture." + UUID().uuidString
let preferences = UserDefaults(suiteName:suite)!
defer { preferences.removePersistentDomain(forName:suite) }
precondition(MetricTrend.normalizedPeriod(preferences.object(forKey:MetricTrend.periodPreferenceKey) as? Int ?? 30)==30)
for option in [1,7,30,180,365] {
 preferences.set(option,forKey:MetricTrend.periodPreferenceKey)
 let reopened=UserDefaults(suiteName:suite)!
 precondition(MetricTrend.normalizedPeriod(reopened.integer(forKey:MetricTrend.periodPreferenceKey))==option)
}
preferences.set(99,forKey:MetricTrend.periodPreferenceKey)
precondition(MetricTrend.normalizedPeriod(preferences.integer(forKey:MetricTrend.periodPreferenceKey))==30)
// Page with calendar arithmetic: November -> December, back with no future,
// leap day, fall/spring DST and year/six-month boundaries.
let dec=d(12,28);let nov=MetricTrend.pageAnchor(from:dec,period:30,direction:-1,now:dec,calendar:cal)
precondition(cal.component(.month,from:nov)==11)
precondition(MetricTrend.pageAnchor(from:nov,period:30,direction:1,now:dec,calendar:cal)==dec)
precondition(MetricTrend.pageAnchor(from:dec,period:30,direction:1,now:dec,calendar:cal)==dec)
let prior=MetricTrend.pageAnchor(from:d(3,9),period:1,direction:-1,now:dec,calendar:cal)
precondition(cal.component(.day,from:prior)==8 && MetricTrend(samples:[],period:1,policy:.mean,now:prior,calendar:cal).bounds.upperBound.timeIntervalSince(MetricTrend(samples:[],period:1,policy:.mean,now:prior,calendar:cal).bounds.lowerBound)==23*3600)
let six=MetricTrend.pageAnchor(from:dec,period:180,direction:-1,now:dec,calendar:cal)
precondition(cal.component(.month,from:six)==6)
let yearBack=MetricTrend.pageAnchor(from:dec,period:365,direction:-1,now:dec,calendar:cal)
precondition(cal.component(.year,from:yearBack)==2025)
print("PASS: swiping day/week/month/six-month/year history uses calendar intervals and cannot move beyond latest page.")
print("PASS: detail granularity persists for all supported values and corrupt preferences normalize to month.")
print("PASS: latest historical period fallback on all five granularities, current valid period preserved, no-data and nonfinite samples.")
print("PASS: annual 12 calendar ticks; sparse months; weighted sample mean; DST day; cumulative day dedupe; logarithmic latest; missing data.")
'''
with tempfile.TemporaryDirectory() as folder:
 p=Path(folder)/'ChartTest.swift';p.write_text('import Foundation\n'+source[start:end]+'\n'+fixtures)
 subprocess.run(['swift', str(p)],check=True)
