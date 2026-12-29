# iOS offline verification

HealthMore's manual records, optional Apple Health reads, encrypted backups, widgets and shortcuts do not require application-owned network connections. Do not add analytics, network reachability monitors, HTTP clients, CloudKit sync, push capabilities, or private API workarounds.

## 2026-12-29 investigation

The observed dialog is iOS's **wireless data** permission (WLAN/cellular), not Local Network privacy or HealthKit authorization. It appeared after returning to the app on an iPhone running iOS 27.3, and when opening an editor before saving.

A target-only Instruments System Call Trace recorded the main app from process launch over 36.315 seconds: 36,873 system call records; none was a socket/connect/connectx/sendto/sendmsg or NECP network call. A separate short widget trace recorded 72 system calls, also without a direct network call. The phone had already denied wireless access. The measured run alone does not establish all possible future paths. Network Connections exposed device-wide connection metadata without reliable process attribution; that observation cannot attribute a request to this app.

The only network-related initialization stack located in the main target was UIApplicationMain → system app-launch metrics (alm_app_did_present_with_metrics_payload) → nw_activity_complete_with_reason → nw_activity_opentelemetry_enabled → networkd_settings_* reading local settings and notifying system services. This is an Apple system stack, not an app-owned HTTP client. It is evidence of internal OS initialization, not proof of the cause of the permission modal or of remote traffic.

Verified built Debug/Release executables and widget imports with scripts/test_offline_ios.py. Both had no direct network API imports or cloud/push/LAN capabilities. SwiftData explicitly uses cloudKitDatabase: .none; system HealthKit store construction and queries are deferred until opted in. Foreground health refresh now distinguishes actual background return from transient inactive phases (for instance a system alert); manual refresh remains.

Run the same script against every signed app bundle before distribution:

    python3 scripts/test_offline_ios.py /path/to/HealthMore.app

The mainland-China wireless permission dialog is OS-controlled and may not occur in an iOS simulator. The simulator is useful for the ordinary UI flow, background/foreground behavior, local editor and data tests, but cannot certify that this device-specific prompt has been eliminated. Do not reset a real user's permissions or clear their data for testing. Do not claim a definitive fix until an independently reproduced real-device prompt no longer occurs.

## Duo simulator comparison

Recorded a minimal, separately built SwiftUI form with no HealthKit, widgets, analytics, network code or other app functionality for 12.579 seconds (13,032 calls). Then recorded the actual offline HealthMore simulator startup with isolated test preferences for 15.661 seconds (18,070 calls). **Both** show the same Apple app-launch metrics / networkd settings initialization stack found on the phone. Each simulator target had one socket/connect/sendto sequence: family 0x1 (AF_UNIX), type 0x2, stack in os_log_simple_send / system logging — local IPC, not an IPv4/IPv6 connection. No app-owned Internet connection was found in these recordings. The control establishes that this Apple stack is not specific to HealthMore, HealthKit or a telemetry SDK; it still cannot definitively attribute the real handset's system permission modal.

Duo UI tests cover cold start, state and system-health toggles, filter and data CRUD. Manual closed → open → partially open → closed transition retained an unsaved synthetic value and keyboard; expanded detail uses chart/options side by side. No actual user health records were inspected.
