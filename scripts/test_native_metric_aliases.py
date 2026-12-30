from pathlib import Path
import subprocess, json, tempfile
root=Path.cwd(); s=(root/'ios/HealthMore/Services/Language.swift').read_text(); t=(root/'ios/HealthMore/Models/Metric.swift').read_text(); a=t.index('  static let nativeDisplayTitles:'); b=t.index('  var title:',a)
code='import Foundation\nstruct Metric { let id:String; let aliases:[String]?; let fields:[String]?\n'+t[a:b]+'}\n'+s[s.index('private let nativeMetricSearchTerms:'):s.index('func normalizedMetricName')]
code+='''\nlet cases:[String:[String]]=["distance":["步行与跑步距离","Walking + Running Distance","ウォーキング＋ランニングの距離","걷기 및 달리기 거리","Geh- und Laufdistanz"],"basalEnergy":["静息能量","靜息能量","Resting Energy","安静時消費エネルギー","안정 시 에너지","Ruheenergie"],"SpO2":["Blood Oxygen","SpO₂","혈중 산소","Blutsauerstoff"],"VO2max":["有氧适能","Cardio Fitness","最大摄氧量"],"GLU":["空腹血糖","餐后血糖","Blood sugar"]]
for (id,queries) in cases {
 let aliases=metricSearchAliases(Metric(id:id,aliases:["retained"],fields:["field"]))
 precondition(aliases.contains("retained") && aliases.contains("field"))
 for query in queries {precondition(aliases.contains(where:{$0.localizedCaseInsensitiveContains(query)}),id+query)}
}
precondition(!metricSearchAliases(Metric(id:"basalMetabolicRate",aliases:nil,fields:nil)).contains("Resting Energy"))
precondition(metricSearchAliases(Metric(id:"other",aliases:["old"],fields:["value"])).sorted()==["old","value"])
print("PASS: actual Swift aliases, all tested localized terms, BMR distinct, old aliases/fields preserved")
'''
with tempfile.TemporaryDirectory() as d:
 p=Path(d)/'main.swift';p.write_text(code);subprocess.run(['swift',str(p)], check=True)
