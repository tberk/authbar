import AppKit
import Foundation
import Observation
import ServiceManagement

/// Non-secret preferences. Nothing account-related is ever stored here.
@MainActor
@Observable
final class AppSettings {
    /// Seconds of inactivity before AuthBar locks.
    static let lockTimeoutChoices = [30, 60, 120, 300]

    @ObservationIgnored private let defaults: UserDefaults

    var lockTimeout: Int {
        didSet {
            guard lockTimeout != oldValue else { return }
            defaults.set(lockTimeout, forKey: "lockTimeout")
            onLockTimeoutChange?()
        }
    }

    @ObservationIgnored var onLockTimeoutChange: (() -> Void)?

    var theme: AppTheme {
        didSet {
            defaults.set(theme.rawValue, forKey: "theme")
            Theme.apply(theme)
            onThemeChange?()
            onMenuBarIconChange?()
        }
    }

    var accent: AppAccent {
        didSet {
            defaults.set(accent.rawValue, forKey: "accent")
            Theme.apply(accent: accent)
            onMenuBarIconChange?()
        }
    }

    /// Square tiles or rows in the panel. Tiles unless the user picked the list.
    var layout: AppLayout {
        didSet { defaults.set(layout.rawValue, forKey: "layout") }
    }

    var density: AppDensity {
        didSet {
            defaults.set(density.rawValue, forKey: "density")
            Theme.apply(density: density)
        }
    }

    var menuBarIcon: MenuBarIcon {
        didSet {
            defaults.set(menuBarIcon.rawValue, forKey: "menuBarIcon")
            onMenuBarIconChange?()
        }
    }

    /// The colours of the menu bar icon, whatever the theme. Monochrome by default, as macOS
    /// expects of status items.
    var menuBarIconColor: MenuBarIconColor {
        didSet {
            defaults.set(menuBarIconColor.rawValue, forKey: "menuBarIconColor")
            onMenuBarIconChange?()
        }
    }

    /// The colours for the menu bar icon, or `nil` to leave it to the menu bar's own black or white,
    /// which is also what Increase Contrast asks for.
    func effectiveMenuBarTint(increasesContrast: Bool) -> MenuBarTint? {
        increasesContrast ? nil : menuBarIconColor.tint(theme: theme)
    }

    /// The panel warns once before "keep open" is first turned on from its bottom
    /// bar. Settings has its own confirmation, shown every time.
    var hasSeenKeepOpenWarning: Bool {
        didSet { defaults.set(hasSeenKeepOpenWarning, forKey: "hasSeenKeepOpenWarning") }
    }

    /// The Settings pane that was open last, shown again the next time.
    var settingsPane: SettingsPane {
        didSet { defaults.set(settingsPane.rawValue, forKey: "settingsPane") }
    }

    /// Lets the window owner repaint chrome that SwiftUI doesn't draw.
    @ObservationIgnored var onThemeChange: (() -> Void)?
    @ObservationIgnored var onMenuBarIconChange: (() -> Void)?

    private(set) var launchAtLogin: Bool
    private(set) var launchAtLoginError: String?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.integer(forKey: "lockTimeout")
        lockTimeout = Self.lockTimeoutChoices.contains(stored) ? stored : 60
        let storedTheme = defaults.string(forKey: "theme").flatMap(AppTheme.init) ?? .system
        theme = storedTheme
        let storedAccent = defaults.string(forKey: "accent").flatMap(AppAccent.init) ?? .blue
        accent = storedAccent
        layout = defaults.string(forKey: "layout").flatMap(AppLayout.init) ?? .tiles
        let storedDensity = defaults.string(forKey: "density").flatMap(AppDensity.init) ?? .comfortable
        density = storedDensity
        menuBarIcon = defaults.string(forKey: "menuBarIcon").flatMap(MenuBarIcon.init) ?? .shield
        // Up to 1.4.0 this was a switch, "Colour icon", for what is now Match theme.
        menuBarIconColor = defaults.string(forKey: "menuBarIconColor").flatMap(MenuBarIconColor.init)
            ?? (defaults.bool(forKey: "menuBarIconUsesColor") ? .theme : .monochrome)
        hasSeenKeepOpenWarning = defaults.bool(forKey: "hasSeenKeepOpenWarning")
        settingsPane = defaults.string(forKey: "settingsPane").flatMap(SettingsPane.init) ?? .general
        launchAtLogin = SMAppService.mainApp.status == .enabled
        Theme.apply(storedTheme)
        Theme.apply(accent: storedAccent)
        Theme.apply(density: storedDensity)
        // Match macOS follows the accent in System Settings as it changes.
        NotificationCenter.default.addObserver(forName: NSColor.systemColorsDidChangeNotification, object: nil,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                Theme.refreshSystemAccent()
                self?.onMenuBarIconChange?() // a coloured icon follows Match macOS
            }
        }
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
            launchAtLoginError = String(localized: "Approve AuthBar in System Settings › General › Login Items.")
        }
    }
}
