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
    case general, appearance, backup, about

    var title: LocalizedStringResource {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .backup: "Backup"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintpalette"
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
    @State private var host = HostWindow()
    var actions = SettingsActions.none

    var body: some View {
        @Bindable var settings = model.settings
        let pane = settings.settingsPane
        VStack(spacing: 0) {
            SettingsTabBar(selection: $settings.settingsPane)
            ThemeDivider()
            ScrollView {
                Group {
                    switch pane {
                    case .general: GeneralSettings()
                    case .appearance: AppearanceSettings()
                    case .backup: BackupSettings(actions: actions)
                    case .about: AboutSettings()
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 20)
            }
            .id(pane) // each pane starts at its top
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(width: Self.width)
        .fitsWindow()
        .background(Theme.window)
        .foregroundStyle(Theme.fg)
        .tint(Theme.accent)
        .hostWindow(host)
        .onChange(of: pane) {
            host.window?.title = String(localized: pane.title)
            host.window?.restyleCenteredTitle()
        }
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
