import Foundation

/// Run with:
/// swiftc ios/HealthMore/Services/AppSecurity.swift scripts/test_security.swift -o /tmp/healthmore-security-test
/// /tmp/healthmore-security-test
@main struct CheckAppLock {
  static func main() {
    var state = AppLockState(enabled: false)
    precondition(!state.locked && !state.enabled)
    precondition(state.begin(.enable))
    precondition(!state.begin(.enable), "Do not duplicate system authentication")
    state.complete(success: false)
    precondition(!state.enabled && !state.locked, "Failed enable must not enable")
    precondition(state.begin(.enable))
    state.complete(success: true)
    precondition(state.enabled && !state.locked)

    var cold = AppLockState(enabled: state.enabled)
    precondition(cold.enabled && cold.locked, "Cold launch must gate content")
    precondition(!cold.begin(.disable), "Do not bypass lock through settings")
    precondition(cold.begin(.unlock))
    cold.complete(success: false)
    precondition(cold.locked && cold.enabled && cold.autoAttempted, "Failure stays locked; no auto-prompt loop")
    precondition(cold.begin(.unlock), "Manual retry is permitted")
    cold.background()
    cold.complete(success: true)
    precondition(cold.locked && cold.enabled && !cold.autoAttempted, "Stale callbacks after background cannot unlock")
    precondition(cold.begin(.unlock))
    cold.complete(success: true)
    precondition(cold.enabled && !cold.locked)
    cold.background()
    precondition(cold.locked, "Background locks again")
    precondition(cold.begin(.unlock))
    cold.complete(success: true)
    precondition(cold.begin(.disable))
    cold.complete(success: false)
    precondition(cold.enabled && !cold.locked)
    precondition(cold.begin(.disable))
    cold.complete(success: true)
    precondition(!cold.enabled && !cold.locked)
    cold.background()
    precondition(!cold.locked, "Disabled security never imposes a lock")
    print("APP LOCK: all 9 policy scenarios passed")
  }
}
