import Foundation

@main struct Checks {
  static func main() throws {
    let a=CloudSyncEntry(Data("a".utf8)), b=CloudSyncEntry(Data("b".utf8)), c=CloudSyncEntry(Data("c".utf8)), d=CloudSyncEntry.deleted
    func check(_ l:[String:CloudSyncEntry],_ r:[String:CloudSyncEntry],_ base:[String:String],_ expect:[String:CloudSyncEntry],_ writes:[String:CloudSyncEntry],_ choice:CloudConflictChoice = .ask) throws {
      let p=try CloudSyncMerge.plan(local:l,remote:r,baseline:base,choice:choice)
      precondition(p.settled==expect && p.writes==writes)
    }
    try check(["a":a],["b":b],[:],["a":a,"b":b],["a":a]) // first device merge
    try check(["a":a],["a":a],[:],["a":a],[:]) // idempotent retry
    try check(["a":b],["a":a],["a":a.fingerprint],["a":b],["a":b]) // local edit
    try check(["a":a],["a":b],["a":a.fingerprint],["a":b],[:]) // remote edit
    try check([:],["a":a],["a":a.fingerprint],["a":d],["a":d]) // local delete
    try check(["a":a],["a":d],["a":a.fingerprint],["a":d],[:]) // remote delete
    try check([:],["a":d],[:],["a":d],[:]) // new device never resurrects
    try check(["a":b],["a":c],["a":a.fingerprint],["a":b],["a":b],.device)
    try check(["a":b],["a":c],["a":a.fingerprint],["a":c],[:],.cloud)
    for (l,r,base,expected) in [(["a":b],["a":c],["a":a.fingerprint],CloudSyncIssue.conflict(1)),(["a":a],["a":d],[:],CloudSyncIssue.conflict(1)),(["a":a],[:],["a":a.fingerprint],CloudSyncIssue.missingCloud)] {
      do { _=try CloudSyncMerge.plan(local:l,remote:r,baseline:base);fatalError("must block") } catch let e as CloudSyncIssue {precondition(e==expected)}
    }
    print("PASS 12 merge scenarios: first sync, idempotency, edits, tombstones, conflicts, purge safety")
  }
}
