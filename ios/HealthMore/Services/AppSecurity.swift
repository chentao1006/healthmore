import Foundation

/// Device authentication controls access to UI, not cryptographic storage or exports.
struct AppLockState {
  enum Action { case enable, disable, unlock }
  private(set) var enabled: Bool
  private(set) var locked: Bool
  private(set) var pending: Action?
  private(set) var autoAttempted = false

  init(enabled: Bool) {
    self.enabled = enabled
    locked = enabled
  }

  mutating func begin(_ action: Action) -> Bool {
    guard pending == nil else { return false }
    switch action {
    case .enable: guard !enabled else { return false }
    case .disable: guard enabled && !locked else { return false }
    case .unlock: guard enabled && locked else { return false }; autoAttempted = true
    }
    pending = action
    return true
  }

  mutating func complete(success: Bool) {
    guard let action = pending else { return }
    pending = nil
    guard success else { return }
    switch action {
    case .enable: enabled = true; locked = false
    case .disable: enabled = false; locked = false
    case .unlock: locked = false
    }
  }

  mutating func background() {
    pending = nil
    if enabled { locked = true }
    autoAttempted = false
  }
}

#if canImport(UIKit)
import LocalAuthentication
import SwiftUI
import UIKit

/// Separate from the shared metric dictionary so this security feature can be
/// localized independently of catalog changes.
private enum LockCopy: String {
  case security, requireAuth, description, prompt, locked, unlock, failed, unavailable, privacy
  private var strings: [String] {
    #if targetEnvironment(macCatalyst)
    switch self {
    case .description:return ["使用 Touch ID 或 Mac 登录密码验证身份。","使用 Touch ID 或 Mac 登入密碼驗證身分。","Authenticate with Touch ID or your Mac login password.","Touch ID または Mac のログインパスワードで認証します。","Touch ID 또는 Mac 로그인 암호로 인증합니다.","Mit Touch ID oder dem Mac-Anmeldepasswort authentifizieren."]
    case .unavailable:return ["无法验证身份。请检查 Mac 登录密码与 Touch ID 设置。","無法驗證身分。請檢查 Mac 登入密碼與 Touch ID 設定。","Authentication is unavailable. Check your Mac login password and Touch ID settings.","認証できません。Mac のログインパスワードと Touch ID の設定を確認してください。","인증할 수 없습니다. Mac 로그인 암호와 Touch ID 설정을 확인하세요.","Authentifizierung nicht verfügbar. Prüfen Sie Mac-Anmeldepasswort und Touch-ID-Einstellungen."]
    case .privacy:return ["启用后在应用锁定时隐藏健康数据。","啟用後在 App 鎖定時隱藏健康資料。","Hides health data when the app is locked.","アプリのロック中は健康データを非表示にします。","앱이 잠겨 있는 동안 건강 데이터를 숨깁니다.","Blendet Gesundheitsdaten aus, solange die App gesperrt ist."]
    default:break
    }
    #endif
    switch self {
    // zh-Hans, zh-Hant, en, ja, ko, de
    case .security: return ["安全", "安全", "Security", "セキュリティ", "보안", "Sicherheit"]
    case .requireAuth: return ["需要验证身份", "需要驗證身分", "Require authentication", "認証を要求", "본인 인증 필요", "Authentifizierung erforderlich"]
    case .description: return ["打开应用或从后台返回时，使用 Face ID、Touch ID 或设备密码验证身份。", "開啟 App 或從背景返回時，使用 Face ID、Touch ID 或裝置密碼驗證身分。", "Verify your identity with Face ID, Touch ID or the device passcode when opening or returning to the app.", "アプリを開くときやバックグラウンドから戻るときに、Face ID、Touch ID またはデバイスのパスコードで認証します。", "앱을 열거나 백그라운드에서 돌아올 때 Face ID, Touch ID 또는 기기 암호로 본인 인증을 합니다.", "Beim Öffnen der App und bei der Rückkehr aus dem Hintergrund mit Face ID, Touch ID oder Gerätecode authentifizieren."]
    case .prompt: return ["验证身份以保护你的健康数据。", "驗證身分以保護你的健康資料。", "Verify your identity to protect your health data.", "健康データを保護するために認証してください。", "건강 데이터를 보호하기 위해 본인 인증을 진행하세요.", "Authentifizieren Sie sich, um Ihre Gesundheitsdaten zu schützen."]
    case .locked: return ["健康益已锁定", "健康益已鎖定", "HealthMore is locked", "HealthMore はロックされています", "HealthMore이 잠겨 있습니다", "HealthMore ist gesperrt"]
    case .unlock: return ["验证身份", "驗證身分", "Authenticate", "認証する", "본인 인증", "Authentifizieren"]
    case .failed: return ["未完成身份验证，请重试。", "未完成身分驗證，請重試。", "Authentication was not completed. Try again.", "認証が完了しませんでした。もう一度お試しください。", "인증이 완료되지 않았습니다. 다시 시도하세요.", "Authentifizierung nicht abgeschlossen. Erneut versuchen."]
    case .unavailable: return ["无法验证身份。请在系统设置中设置设备密码后重试。", "無法驗證身分。請在系統設定中設定裝置密碼後重試。", "Authentication is unavailable. Set a device passcode in Settings and try again.", "認証を利用できません。設定でデバイスのパスコードを設定してから再試行してください。", "인증을 사용할 수 없습니다. 시스템 설정에서 기기 암호를 설정한 후 다시 시도하세요.", "Authentifizierung nicht verfügbar. Richten Sie in den Einstellungen einen Gerätecode ein und versuchen Sie es erneut."]
    case .privacy: return ["启用后隐藏应用切换器中的健康数据预览。", "啟用後隱藏 App 切換器中的健康資料預覽。", "Hides health data in the app switcher when enabled.", "有効にするとアプリスイッチャーで健康データのプレビューを非表示にします。", "활성화하면 앱 전환 화면에서 건강 데이터 미리보기가 숨겨집니다.", "Blendet bei Aktivierung Gesundheitsdaten in der App-Übersicht aus."]
    }
  }
  var text: String {
    strings[["zh-Hans":0,"zh-Hant":1,"en":2,"ja":3,"ko":4,"de":5][languageTag] ?? 2]
  }
}

@MainActor final class AppSecurity: ObservableObject {
  static let preference = "identityVerificationEnabled"
  @Published private(set) var state: AppLockState
  @Published private(set) var message: String?
  private let preferences: UserDefaults
  private var context: LAContext?
  private var token: UUID?
  private let coverTag = 0x48736563

  init(preferences: UserDefaults) {
    self.preferences = preferences
    state = AppLockState(enabled: preferences.bool(forKey: Self.preference))
  }

  private func finish(_ id: UUID, success: Bool, unavailable: Bool = false) {
    guard token == id else { return }
    token = nil
    context = nil
    state.complete(success: success)
    if success {
      preferences.set(state.enabled, forKey: Self.preference)
      if state.enabled && preferences === UserDefaults.standard {
        DesktopStore.publish([])
      }
      message = nil
    } else {
      message = (unavailable ? LockCopy.unavailable : .failed).text
    }
  }

  func authenticate(_ action: AppLockState.Action) {
    guard state.begin(action) else { return }
    message = nil
    let id = UUID()
    token = id
    #if DEBUG && targetEnvironment(simulator)
    // Test-only, isolated in-memory UI-test data. No production authentication bypass.
    if ProcessInfo.processInfo.arguments.contains("-uiTest") {
      if ProcessInfo.processInfo.arguments.contains("-securityTestAccept") {
        finish(id, success: true); return
      }
      if ProcessInfo.processInfo.arguments.contains("-securityTestReject") {
        finish(id, success: false); return
      }
      if ProcessInfo.processInfo.arguments.contains("-securityTestUnavailable") {
        finish(id, success: false, unavailable: true); return
      }
    }
    #endif
    let la = LAContext()
    la.touchIDAuthenticationAllowableReuseDuration = 0
    let policy = LAPolicy.deviceOwnerAuthentication
    var error: NSError?
    guard la.canEvaluatePolicy(policy, error: &error) else { finish(id, success: false, unavailable: true); return }
    context = la
    // Never inspect, retain, or log credentials or biometric data.
    la.evaluatePolicy(policy, localizedReason: LockCopy.prompt.text) { [weak self] success, _ in
      Task { @MainActor in self?.finish(id, success: success) }
    }
  }

  func setEnabled(_ value: Bool) {
    authenticate(value ? .enable : .disable)
  }

  func protectPreview() {
    guard state.enabled else { return }
    for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
      for window in scene.windows where !window.isHidden {
        if let existing = window.viewWithTag(coverTag) {
          window.bringSubviewToFront(existing)
          continue
        }
        // Covers the actual UIWindow (including any presented settings/editor sheets),
        // not just the root SwiftUI view. Use an opaque cover, never a blurred preview.
        let cover = UIView(frame: window.bounds)
        cover.tag = coverTag
        cover.backgroundColor = .systemBackground
        cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cover.accessibilityViewIsModal = true
        window.addSubview(cover)
      }
    }
  }

  func removePreviewCover() {
    for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
      scene.windows.forEach { $0.viewWithTag(coverTag)?.removeFromSuperview() }
    }
  }

  func enteredBackground() {
    // A legitimate in-app authentication prompt typically makes the scene inactive,
    // not background. Cancel outstanding work only on an actual background transition.
    protectPreview()
    token = nil
    context?.invalidate()
    context = nil
    state.background()
    message = nil
  }

  func returnedToForeground() {
    // The root is already gated before the privacy cover is removed.
    removePreviewCover()
    if state.locked && !state.autoAttempted && state.pending == nil { authenticate(.unlock) }
  }
}

struct SecurityRoot<Content: View>: View {
  @StateObject private var security: AppSecurity
  @Environment(\.scenePhase) private var phase
  let content: () -> Content

  init(preferences: UserDefaults, @ViewBuilder content: @escaping () -> Content) {
    _security = StateObject(wrappedValue: AppSecurity(preferences: preferences))
    self.content = content
  }

  var body: some View {
    Group {
      if security.state.locked {
        VStack(spacing: 20) {
          Image(systemName: "lock.shield.fill").font(.system(size: 62))
            .foregroundStyle(.tint).accessibilityHidden(true)
          Text(LockCopy.locked.text).font(.title2.bold())
            .accessibilityIdentifier("security-locked")
          Text(LockCopy.prompt.text).foregroundStyle(.secondary).multilineTextAlignment(.center)
          Button(LockCopy.unlock.text) { security.authenticate(.unlock) }
            .buttonStyle(.borderedProminent).controlSize(.large)
            .accessibilityIdentifier("security-unlock").disabled(security.state.pending != nil)
          if let message = security.message {
            Text(message).font(.footnote).foregroundStyle(.secondary)
              .multilineTextAlignment(.center).accessibilityIdentifier("security-error")
          }
        }.padding(28).frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(Color(uiColor: .systemBackground).ignoresSafeArea())
      } else {
        content().environmentObject(security)
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
      security.protectPreview()
    }
    .onChange(of: phase, initial: true) { _, value in
      switch value {
      case .background: security.enteredBackground()
      case .inactive: security.protectPreview()
      case .active:
        // Allow the lock branch to replace any presented sensitive sheet first.
        Task { @MainActor in
          await Task.yield()
          guard phase == .active else { return }
          security.returnedToForeground()
        }
      @unknown default: break
      }
    }
  }
}

struct SecuritySettingsSection: View {
  @EnvironmentObject private var security: AppSecurity

  var body: some View {
    Section(LockCopy.security.text) {
      Toggle(isOn: Binding(get: { security.state.enabled }, set: { security.setEnabled($0) })) {
        Text(LockCopy.requireAuth.text)
      }.disabled(security.state.pending != nil).accessibilityIdentifier("security-toggle")
      Text(LockCopy.description.text).font(.caption).foregroundStyle(.secondary)
      Text(LockCopy.privacy.text).font(.caption).foregroundStyle(.secondary)
      if let message = security.message { Text(message).font(.footnote).foregroundStyle(.secondary)
        .accessibilityIdentifier("security-error") }
    }
  }
}
#endif
