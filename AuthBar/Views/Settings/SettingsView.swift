import AppKit
import SwiftUI

@MainActor
struct SettingsActions {
    var exportAccounts: () -> Void
    var importBackup: () -> Void

    static let none = SettingsActions(exportAccounts: {}, importBackup: {})
}

/// The panes of the Settings window, in the order of their tabs.
enum SettingsPane: String, CaseIterable, Sendable {
    case general, appearance, security, backup, about

    var title: LocalizedStringResource {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .security: "Security"
        case .backup: "Backup"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintpalette"
        case .security: "lock"
        case .backup: "archivebox"
        case .about: "info.circle"
        }
    }
}

/// The Settings window: a row of tabs and the pane of the selected one. Like
/// the system's own settings windows, it is as tall as its pane and named after it.
/// A pane too tall for the display scrolls under the tabs.
struct SettingsView: View {
    static let width: CGFloat = 480

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var host = HostWindow()
    /// `nil` until the first pane is measured: the window opens at that pane's height.
    @State private var shownHeight: CGFloat?
    @State private var tabsHeight: CGFloat = 0
    /// The pane's full height, also while it scrolls.
    @State private var paneHeight: CGFloat?
    /// The usable height of the window's display. `nil` until the first pane is measured.
    @State private var displayHeight: CGFloat?
    var actions = SettingsActions.none

    var body: some View {
        @Bindable var settings = model.settings
        let pane = settings.settingsPane
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                SettingsTabBar(selection: $settings.settingsPane)
                ThemeDivider()
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tabsHeight = $0 }
            let room = roomForPane
            let fits = (paneHeight ?? 0) <= room
            ScrollView {
                Group {
                    switch pane {
                    case .general: GeneralSettings()
                    case .appearance: AppearanceSettings()
                    case .security: SecuritySettings()
                    case .backup: BackupSettings(actions: actions)
                    case .about: AboutSettings()
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 20)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                    paneHeight = $0
                    displayHeight = currentDisplayHeight
                }
            }
            .id(pane) // each pane starts at its top
            .scrollDisabled(fits)
            .scrollIndicators(fits ? .never : .automatic)
            .frame(height: paneHeight.map { min($0, room) })
        }
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        // The window is as tall as this view, and grows and shrinks at its
        // bottom edge. Its height follows the pane's over a moment, also when a
        // pane itself changes (a confirmation opens, an error appears); until
        // it gets there the pane is pinned to the top and cut off below.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            withAnimation(shownHeight == nil || reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                shownHeight = height
            }
        }
        .frame(height: shownHeight, alignment: .top)
        .clipped()
        .background(Theme.window)
        .foregroundStyle(Theme.fg)
        .tint(Theme.accent)
        .hostWindow(host)
        // The window may move to another display, and a display may change its resolution.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didMoveNotification)) {
            if $0.object as? NSWindow === host.window { displayHeight = currentDisplayHeight }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            displayHeight = currentDisplayHeight
        }
        .onChange(of: pane) {
            host.window?.title = String(localized: pane.title)
            host.window?.restyleCenteredTitle()
        }
    }

    /// What the window's display leaves for a pane, below the title bar and the tabs.
    private var roomForPane: CGFloat {
        guard let height = displayHeight ?? currentDisplayHeight else { return .infinity }
        // The title bar with its empty compact toolbar, until the window is there to be measured.
        let titleBarHeight = host.window.map { $0.frame.height - $0.contentLayoutRect.height } ?? 40
        return height - titleBarHeight - tabsHeight
    }

    private var currentDisplayHeight: CGFloat? {
        (host.window.flatMap(Display.holdingTitleBar)?.visibleFrame ?? NSScreen.main?.visibleFrame)?.height
    }
}

/// The tabs along the top of the Settings window: a symbol over the pane's name.
private struct SettingsTabBar: View {
    @Binding var selection: SettingsPane

    var body: some View {
        HStack(spacing: 4) {
            ForEach(SettingsPane.allCases, id: \.self) { pane in
                SettingsTab(pane: pane, isSelected: pane == selection) { selection = pane }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 2)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

private struct SettingsTab: View {
    let pane: SettingsPane
    let isSelected: Bool
    let select: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: select) {
            VStack(spacing: 4) {
                Image(systemName: pane.symbol)
                    .font(Theme.font(17))
                    .frame(height: 22)
                    .accessibilityHidden(true)
                // Sized by the semibold label, so selecting a tab never shifts the others.
                Text(pane.title)
                    .font(Theme.font(11.5, weight: .semibold))
                    .hidden()
                    .overlay { Text(pane.title).font(Theme.font(11.5, weight: isSelected ? .semibold : .regular)) }
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isSelected ? Theme.accentStyle : AnyShapeStyle(Theme.fg2))
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .frame(minWidth: 78) // equally wide, unless a translation needs more
            .background(isSelected ? Theme.field : isHovered ? Theme.hover : .clear,
                        in: .rect(cornerRadius: Theme.radius(8)))
            .overlay {
                if isSelected { RoundedRectangle(cornerRadius: Theme.radius(8)).strokeBorder(Theme.fieldEdge) }
            }
            .contentShape(.rect(cornerRadius: Theme.radius(8)))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(pane.title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
