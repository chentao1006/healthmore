#!/usr/bin/env python3
"""Exercise the actual Swift card mini-trend projection using synthetic observations."""
from pathlib import Path
import subprocess, tempfile, struct
p=Path(__file__).resolve().parents[1]/'ios/HealthMoreWidget/Desktop.swift'
s=p.read_text();code=s[s.index('struct CardMiniTrend:'):s.index('struct CardMiniChart:View')]
tests=r'''
let t=Date(timeIntervalSinceReferenceDate:1e6)
func obs(_ delta:Double,_ value:Double)->CardMiniTrend.Observation {.init(date:t.addingTimeInterval(delta),value:value)}
let single=CardMiniTrend([obs(0,67)],rangePreview:false)
assert(single.points.count==1 && single.ranges.isEmpty && single.latest!.value==67)
let ordinary=CardMiniTrend([obs(200,67.2),obs(100,67),obs(0,67.1)],rangePreview:false)
assert(ordinary.points.map(\.value)==[67.1,67,67.2] && ordinary.ranges.isEmpty)
assert(abs(ordinary.normalizedY(67.2)-ordinary.normalizedY(67))<0.03)
let sparse=CardMiniTrend([obs(200*86400,6),obs(10*86400,5),obs(9*86400,4),obs(0,5)],rangePreview:false)
assert(sparse.points.count==4 && sparse.scalarSegments.count==3)
assert(sparse.scalarSegments.last!.1.date.timeIntervalSince(sparse.scalarSegments.last!.0.date)>60*86400)
let pair=CardMiniTrend([.init(date:t.addingTimeInterval(90*86400),value:128,secondary:85),.init(date:t,value:133,secondary:86)],rangePreview:false,paired:true)
assert(pair.paired && pair.points.count==2 && pair.latest?.secondary==85)
assert(pair.normalizedY(128)>pair.normalizedY(85))
let pairSingle=CardMiniTrend([.init(date:t,value:128,secondary:85)],rangePreview:false,paired:true)
assert(pairSingle.paired && pairSingle.latest?.secondary==85)
assert(CardMiniTrend([obs(0,128)],rangePreview:false,paired:true).points.isEmpty)
let cal=Calendar(identifier:.gregorian)
let day=cal.startOfDay(for:t)
let daily=CardMiniTrend([.init(date:day,value:7342),.init(date:cal.date(byAdding:.day,value:-2,to:day)!,value:4810),.init(date:cal.date(byAdding:.day,value:-8,to:day)!,value:9000)],rangePreview:false,dailyColumns:true,calendar:cal)
assert(daily.dailyColumns==true && daily.points.count==2 && daily.lower==0 && daily.upper==7342)
assert(daily.latest?.value==7342 && daily.normalizedY(0)==0)
let dailyRoundTrip=try JSONDecoder().decode(CardMiniTrend.self,from:JSONEncoder().encode(daily))
assert(dailyRoundTrip==daily)
let encodedPair=try JSONEncoder().encode(pair)
let decodedPair=try JSONDecoder().decode(CardMiniTrend.self,from:encodedPair)
assert(decodedPair==pair)
let hours=(0..<48).reversed().map{ obs(Double($0)*900,Double(60+($0%6)*7)) }
let hr=CardMiniTrend(hours,rangePreview:true)
assert(hr.ranges.count<=8 && hr.ranges.count>0 && hr.ranges.allSatisfy{$0.high >= $0.low})
assert(hr.latest!.date==hours.first!.date && hr.latest!.value==hours.first!.value)
let same=(0..<16).reversed().map{obs(Double($0)*900,72)}
let uniform=CardMiniTrend(same,rangePreview:true)
assert(uniform.ranges.allSatisfy{$0.low==72 && $0.high==72})
for t in [single,ordinary,sparse,hr,uniform]{ assert(t.points.allSatisfy{ t.normalizedY($0.value)>=0 && t.normalizedY($0.value)<=1 }) }
let extreme=CardMiniTrend([obs(10,Double.greatestFiniteMagnitude),obs(0,-Double.greatestFiniteMagnitude)],rangePreview:false)
assert(extreme.points.allSatisfy{extreme.normalizedY($0.value).isFinite})
let data=try JSONEncoder().encode(hr)
let projected=try JSONDecoder().decode(CardMiniTrend.self,from:data)
assert(projected==hr)
assert(CardMiniTrend.isVisible(id:"BP",categoryKey:"Vitals",paired:true))
assert(!CardMiniTrend.isVisible(id:"VO2max",categoryKey:"Activity",paired:false))
assert(!CardMiniTrend.isVisible(id:"SLEEP",categoryKey:"Sleep",paired:false))
assert(CardMiniTrend.isVisible(id:"UA",categoryKey:"Kidney",paired:false))
print("PASS actual observed mini-trend: singleton, near-flat variation, connected sparse observations, paired measurements, observed HR ranges, uniform bins, extreme finite values")
'''
with tempfile.TemporaryDirectory() as directory:
    loc=Path(directory)/'MiniChart.swift'
    loc.write_text('import Foundation\n'+code+tests)
    subprocess.run(['swift',str(loc)],check=True)

# WidgetKit archives source pixels, not the rendered frame. Keep both brand variants small.
for brand in (p.parent/'Assets.xcassets/WidgetBrand.imageset').glob('*.png'):
    w,h=struct.unpack('>II',brand.read_bytes()[16:24])
    assert max(w,h)<=128, f'{brand.name} exceeds the native widget image budget: {w}×{h}'
print('PASS widget brand assets within 128px source budget')
