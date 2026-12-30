// Compile this fixture as main.swift together with ios/HealthMore/Services/Exchange.swift. Synthetic definitions only.
import Foundation
let id="F648192A-C02F-49AE-BDD7-CBC199195ADA"
let old=Data("{\"version\":1,\"custom\":[{\"id\":\"F648192A-C02F-49AE-BDD7-CBC199195ADA\",\"title\":\"Legacy\",\"unit\":\"points\"}],\"records\":[]}".utf8)
let legacy=try Archive.decode(old)
precondition(legacy.custom[0].icon==nil)
var fresh=legacy
fresh.custom[0].icon="heart"
for kind in [FileKind.json,.healthmore,.csv] {
  let encoded=try fresh.encode(kind,password:"synthetic-passphrase")
  let decoded=try Archive.decode(encoded,password:"synthetic-passphrase")
  precondition(decoded.custom[0].icon=="heart")
  let plan=try decoded.plan(local:Archive(custom:[],records:[]),catalog:[:],bases:[:])
  precondition(plan.custom.first?.icon=="heart")
  let merge=try decoded.plan(local:legacy,catalog:[:],bases:[:])
  precondition(merge.custom.isEmpty)
  let inverse=try legacy.plan(local:fresh,catalog:[:],bases:[:])
  precondition(inverse.custom.isEmpty)
}
var unknown=fresh;unknown.custom[0].icon="not-a-portable-key"
let safe=try unknown.plan(local:Archive(custom:[],records:[]),catalog:[:],bases:[:])
precondition(safe.custom.first?.icon==nil)
precondition(CustomIconKey.csvToken("healthmore-icon:heart")=="heart")
precondition(CustomIconKey.csvToken("other note")==nil)
print("PASS actual Archive: legacy no icon, new JSON/HSET1/CSV icon roundtrip, no overwrite local on merge, unknown key fallback")
