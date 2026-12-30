#!/usr/bin/env python3
"""Test actual prior/new SwiftData model schema against a temporary synthetic local store."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'ios/HealthMore/Models/Metric.swift').read_text()
models=s[s.index('@Model final class Reading'):s.index('// These badges')]
old=models.replace('  // Optional additive migration; existing definitions retain their IDs and default symbol.\n  var icon: String? = nil\n','').replace('init(_ t: String, _ u: String, icon:String?=nil)','init(_ t: String, _ u: String)').replace('    self.icon = CustomIconKey.normalized(icon)\n','').replace(',icon:CustomIconKey.normalized(icon)','')
h='''import Foundation
import SwiftData
struct Metric {let id:String;let name,group:[String];let unit:String;let factors:[String:Double];var icon:String?=nil}
enum CustomIconKey {static func normalized(_ token:String?)->String? {token == "default" ? nil:token}}
'''
body='''@main struct Probe {
 @MainActor static func main()throws {
 let path=URL(fileURLWithPath:CommandLine.arguments[1])
 let model=try ModelContainer(for:Reading.self,Custom.self,configurations:ModelConfiguration(url:path,cloudKitDatabase:.none))
 let db=model.mainContext
'''
end=''' }
}
'''
with tempfile.TemporaryDirectory(prefix='HM-icon-migration-') as d:
 d=Path(d); store=d/'fixture.store'; src=d/'Probe.swift'
 src.write_text(h+old+body+'''
 let def=Custom("Legacy QA","points")
 def.key="F648192A-C02F-49AE-BDD7-CBC199195ADA"
 let row=Reading(def.metric,7.25,"points",Date(timeIntervalSince1970:1730622600),"legacy note")
 row.id=UUID(uuidString:"ea421288-a6c7-494f-b4cb-a8578acc4d04")!
 db.insert(def);db.insert(row);try db.save()
 print("Legacy store written")
 '''+end)
 subprocess.run(['swiftc','-parse-as-library','-module-name','MigrationProbe',str(src),'-o',str(d/'old')],check=True)
 subprocess.run([str(d/'old'),str(store)],check=True)
 src.write_text(h+models+body+'''
 let all=try db.fetch(FetchDescriptor<Custom>()), rows=try db.fetch(FetchDescriptor<Reading>())
 precondition(all.count==1 && all[0].key=="F648192A-C02F-49AE-BDD7-CBC199195ADA" && all[0].icon==nil && all[0].unit=="points")
 precondition(rows.count==1 && rows[0].value==7.25 && rows[0].note=="legacy note" && rows[0].id.uuidString.lowercased()=="ea421288-a6c7-494f-b4cb-a8578acc4d04")
 all[0].icon="leaf"; try db.save()
 print("PASS real SwiftData legacy model store lightweight migration, original ID/raw value/note, default icon, editable icon")
 '''+end)
 subprocess.run(['swiftc','-parse-as-library','-module-name','MigrationProbe',str(src),'-o',str(d/'new')],check=True)
 subprocess.run([str(d/'new'),str(store)],check=True)
