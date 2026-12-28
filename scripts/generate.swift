import Foundation
var rows = [[String:Any]]()
var category = [String]()
func names(_ s:String,_ e:String)->[String] {
 [s,s.applyingTransform(StringTransform("Hans-Hant"),reverse:false)!,e.replacingOccurrences(of:"_",with:" ")]
}
for line in try String(contentsOfFile:"shared/catalog.txt",encoding:.utf8).components(separatedBy:"\n") where !line.isEmpty {
 let p=line.components(separatedBy:" ")
 if line.first=="#" { category=names(String(p[0].dropFirst()),p[1]); continue }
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
 rows.append(["id":id,"name":names(p[1],p[2]),"group":category,"unit":unit,"factors":factors])
}
try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]).write(to:URL(fileURLWithPath:"shared/metrics/v1.json"))
print(rows.count)
