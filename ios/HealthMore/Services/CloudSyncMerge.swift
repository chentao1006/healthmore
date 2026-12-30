import Foundation
import CryptoKit

/// Private-zone envelope. A tombstone has no measurement payload and is retained
/// so a stale or reinstalled device cannot silently resurrect a deleted record.
struct CloudSyncEntry: Codable, Equatable, Sendable {
  let schema: Int
  let payload: Data?
  init(_ payload: Data?) { schema = 1; self.payload = payload }
  static let deleted = Self(nil)
  var fingerprint: String {
    guard let payload else { return "deleted" }
    return SHA256.hash(data: payload).map { String(format: "%02x", $0) }.joined()
  }
  func checked() throws -> Self {
    guard schema == 1, (payload?.count ?? 0) <= 512_000 else { throw CloudSyncIssue.invalid }
    return self
  }
}

enum CloudSyncIssue: Error, Equatable { case invalid, conflict(Int), accountChanged, missingCloud, unavailable, changedDuringSync, cancelled }
enum CloudConflictChoice: Sendable { case ask, device, cloud }
struct CloudSyncMerge: Sendable {
  let settled: [String: CloudSyncEntry]
  let writes: [String: CloudSyncEntry]
  let conflicts: [String]
  var fingerprints: [String: String] { settled.mapValues(\.fingerprint) }

  /// Three-way comparison with the last successfully committed baseline. Never
  /// infer deletion from absence on a device that has not yet seen that record.
  /// A conflict blocks the entire merge until the user explicitly chooses a side.
  static func plan(local: [String: CloudSyncEntry], remote: [String: CloudSyncEntry], baseline: [String: String], choice: CloudConflictChoice = .ask) throws -> Self {
    var settled: [String: CloudSyncEntry] = [:], writes: [String: CloudSyncEntry] = [:]
    var conflicts: [String] = []
    for key in Set(local.keys).union(remote.keys).union(baseline.keys).sorted() {
      let l = local[key], r = remote[key], b = baseline[key]
      // A server-side purge/reset is not the same as a deliberate record deletion.
      // Never recreate or erase a previously synchronized record after such a reset.
      if b != nil && r == nil { throw CloudSyncIssue.missingCloud }
      let lv = l ?? .deleted
      let winner: CloudSyncEntry
      if let r, lv == r { winner = r }
      else if let b, let r {
        if lv.fingerprint == b { winner = r }
        else if r.fingerprint == b { winner = lv }
        else { conflicts.append(key); winner = choice == .cloud ? r : lv }
      } else if let l, let r {
        // Same UUID, different payload on first merge, including remote tombstone.
        conflicts.append(key); winner = choice == .cloud ? r : l
      } else if let l { winner = l }
      else if let r { winner = r }
      else { continue }
      settled[key] = winner
      if winner != r { writes[key] = winner }
    }
    if choice == .ask && !conflicts.isEmpty { throw CloudSyncIssue.conflict(conflicts.count) }
    return Self(settled: settled, writes: writes, conflicts: conflicts)
  }
}
