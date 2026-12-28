#!/usr/bin/env python3
"""Use actual catalog conversion factors and production Swift display conversion."""
import json, subprocess, tempfile
from pathlib import Path
root=Path(__file__).resolve().parent.parent
src=(root/'ios/HealthMore/Views/Detail.swift').read_text()
a=src.index('func metricPreferredUnit('); b=src.index('struct Detail: View',a)
catalog=json.loads((root/'shared/metrics/v1.json').read_text())
metrics={x['id']:x for x in catalog}
def fixture(id):
 x=metrics[id]
 factors=', '.join(json.dumps(k,ensure_ascii=False)+': '+repr(v) for k,v in x['factors'].items())
 return 'Metric(unit: '+json.dumps(x['unit'],ensure_ascii=False)+', factors: ['+factors+'])'
script='''import Foundation
struct Metric { let unit:String; let factors:[String:Double] }
'''+src[a:b]+'''
let weight = '''+fixture('weight')+'''
let glucose = '''+fixture('GLU')+'''
let uric = '''+fixture('UA')+'''
let heart = '''+fixture('HR')+'''
func close(_ a:Double,_ b:Double) { precondition(abs(a-b)<0.00001) }
close(metricConvertedValue(138*weight.factors["lb"]!,metric:weight,unit:"lb"),138)
close(metricConvertedValue(5.5,metric:glucose,unit:"mg/dL"),5.5/glucose.factors["mg/dL"]!)
close(metricConvertedValue(360,metric:uric,unit:"mg/dL"),360/uric.factors["mg/dL"]!)
precondition(metricPreferredUnit(heart,candidate:"kg")=="bpm")
precondition(metricPreferredUnit(weight,candidate:nil)=="kg")
close(metricConvertedValue(72,metric:heart,unit:"kg"),72)
let count = [62.0,63.0,64.0]
let directMean = metricConvertedValue(count.reduce(0,+)/Double(count.count),metric:weight,unit:"lb")
let convertedMean = count.map{metricConvertedValue($0,metric:weight,unit:"lb")}.reduce(0,+)/Double(count.count)
close(directMean,convertedMean)
print("PASS: actual catalog weight/glucose/uric conversions, fixed and invalid units, round trips and linear aggregation.")
'''
with tempfile.TemporaryDirectory() as t:
 p=Path(t)/'DisplayUnitTest.swift';p.write_text(script)
 subprocess.run(['swift',str(p)],check=True)
