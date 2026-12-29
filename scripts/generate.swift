import Foundation
// One shared aggregation policy for the two native charts. Cumulative recorded quantities
// add their intervals; rates/lab measurements use sample means; logarithmic audio
// values use the latest measurement rather than an invalid arithmetic dB average.
let cumulative: Set<String> = [
 "steps", "distance", "energy", "exercise", "basalEnergy", "totalEnergy",
 "standTime", "standHours", "moveTime", "floors", "cyclingDistance", "swimmingDistance",
 "wheelchairDistance", "rowingDistance", "skiingDistance", "downhillDistance",
 "skatingDistance", "paddleDistance", "elevationGain", "swimmingStrokes", "wheelchairPushes",
 "workoutDuration", "nikeFuel", "fallenCount", "sleep", "deep", "REM", "inBed", "coreSleep",
 "awakeSleep", "insulinDelivery", "daylight", "inhalerUsage", "mindfulness",
 "handwashingDuration", "toothbrushingDuration", "alcoholBeverages"
]
let logarithmic: Set<String> = ["environmentAudio", "headphoneAudio", "soundReduction"]
let aboutData = try Data(contentsOf: URL(fileURLWithPath:"shared/metrics/about.json"))
let about = try JSONDecoder().decode([String:[String:String]].self, from: aboutData)
let aboutLocales: Set<String> = ["zh-Hans", "zh-Hant", "en", "ja", "ko", "de"]
let nativeRecords = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath:"shared/native-records.json"))) as! [String:[String:Any]]
var rows = [[String:Any]]()
var category = [String]()
var categoryKey = ""
func names(_ s:String,_ e:String)->[String] {
 [s,s.applyingTransform(StringTransform("Hans-Hant"),reverse:false)!,e.replacingOccurrences(of:"_",with:" ")]
}
for line in try String(contentsOfFile:"shared/catalog.txt",encoding:.utf8).components(separatedBy:"\n") where !line.isEmpty {
 let p=line.components(separatedBy:" ")
 if line.first=="#" {
  category=names(String(p[0].dropFirst()),p[1])
  categoryKey=p.count > 2 ? p[2] : category[2]
  continue
 }
 let id=p[0], unit=p[3]=="-" ? "" : p[3]
 var factors=[unit:1.0]
 switch id {
 case "weight","lean": factors["lb"]=0.45359237
 case "height","waist","hip": factors.merge(["m":100,"in":2.54,"ft":30.48]){$1}
 case "UA": factors["mg/dL"]=59.48
 case "FPG","PPG","GLU": factors["mg/dL"]=1/18.018
 case "TC","LDL-C","HDL-C": factors["mg/dL"]=1/38.67
 case "TG": factors["mg/dL"]=1/88.57
 default: if unit=="g/L" { factors["g/dL"]=10 }
 }
 let aggregation = logarithmic.contains(id) ? "latest" : (cumulative.contains(id) || id.hasPrefix("dietary") ? "sum" : "mean")
 let supplemental = p.count > 4 && p[4] == "supplemental"
 var row: [String:Any] = ["id":id,"name":names(p[1],p[2]),"group":category,"groupKey":categoryKey,"supplemental":supplemental,"unit":unit,"factors":factors,"aggregation":aggregation]
 if supplemental {
   guard let text = about[id], Set(text.keys) == aboutLocales,
      text.values.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
     fatalError("Missing localized metric information for \(id)")
   }
   row["about"] = text
 } else { precondition(about[id] == nil, "Unexpected information for non-supplemental metric \(id)") }
 if let definition = nativeRecords[id] { row.merge(definition) { _, value in value } }
 rows.append(row)
}
for (key, definition) in nativeRecords {
 let fields = definition["fields"] as! [String]
 let record = rows.first { $0["id"] as? String == key }!
 precondition(fields.count == 2 && Set(fields).count == 2 && !fields.contains(key))
 for field in fields {
   let component = rows.first { $0["id"] as? String == field }!
   precondition(component["unit"] as? String == record["unit"] as? String)
 }
}
try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]).write(to:URL(fileURLWithPath:"shared/metrics/v1.json"))
print(rows.count)
