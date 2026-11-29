import Foundation
import Observation
import ServiceManagement

/// Non-secret preferences. Nothing account-related is ever stored here.
@MainActor
@Observable
final class AppSettings {
    static let lockTimeoutChoices: [(seconds: Int, label: String)] = [
        (30, "30 seconds"), (60, "1 minute"), (120, "2 minutes"), (300, "5 minutes"),
    ]

    @ObservationIgnored private let defaults = UserDefaults.standard

    var lockTimeout: Int {
        didSet { defaults.set(lockTimeout, forKey: "lockTimeout") }
    }

    private(set) var launchAtLogin: Bool
    private(set) var launchAtLoginError: String?

    init() {
        let stored = UserDefaults.standard.integer(forKey: "lockTimeout")
        lockTimeout = stored > 0 ? stored : 60
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = nil
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            launchAtLoginError = error.localizedDescription
        }
        refreshLaunchAtLogin()
    }

    func refreshLaunchAtLogin() {
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled
        if status == .requiresApproval {
            launchAtLoginError = "Approve AuthBar in System Settings › General › Login Items."
        }
    }
}
