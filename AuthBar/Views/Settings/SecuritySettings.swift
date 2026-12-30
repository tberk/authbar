import AuthBarCore
import SwiftUI

/// The end of the General pane: when AuthBar locks, and the 24-hour exception to it.
struct SecuritySettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // Typed here, not at the call: the compiler lists only the first branch
        // for translation when a choice like this is passed as an optional argument.
        let warning: LocalizedStringResource = model.keepOpenUntil == nil
            ? "Risky. While AuthBar is kept open, anyone who can use this Mac can read your codes, even after it sleeps. Only turn it on somewhere you trust."
            : "Risky. Anyone who can use this Mac can read your codes until the timer ends. Lock now if you step away."
        let note: LocalizedStringResource = model.keepOpenUntil == nil
            ? "AuthBar also locks right away when your Mac sleeps, the screen locks or you switch users."
            : "AuthBar stays open through sleep and screen lock until then. It still locks when you switch users or quit."
        // The note belongs to locking until AuthBar is kept open, then to that. The sections
        // themselves stay put: replacing the second one would cancel the start it is waiting for.
        let isKeptOpen = model.keepOpenUntil != nil
        VStack(spacing: 18) {
            SettingsSection("Security", note: isKeptOpen ? nil : note) { LockTimeoutRow() }
            SettingsSection(warning: warning, note: isKeptOpen ? note : nil) { KeepOpenGroup() }
        }
    }
}

/// How long AuthBar stays unlocked without being used.
private struct LockTimeoutRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings
        FormRow(label: "Lock after") {
            if model.keepOpenUntil != nil {
                Text("Paused · back to \(shortDuration(settings.lockTimeout)) after",
                     comment: "Beside “Lock after” while AuthBar is kept open for 24 hours. The placeholder is the usual timeout, such as “2 min”.")
                    .font(Theme.font(12))
                    .foregroundStyle(Theme.fg2)
            } else {
                SegmentedControl(selection: $settings.lockTimeout,
                                 options: AppSettings.lockTimeoutChoices.map { ($0, shortDuration($0)) },
                                 compact: true)
                    .accessibilityLabel("Lock after")
            }
        }
    }
}

/// "Keep open for 24 hours" as a row, its inline confirmation, or its countdown while it runs.
private struct KeepOpenGroup: View {
    @Environment(AppModel.self) private var model
    @State private var isConfirming = false
    @State private var isStarting = false
    /// While the buttons have only just changed. A window at the bottom of the display grows
    /// upwards, which puts the confirming button where "Turn on…" was.
    @State private var isSettling = false

    var body: some View {
        VStack(spacing: 0) {
            if let deadline = model.keepOpenUntil {
                KeepOpenCountdown(deadline: deadline, lock: model.lock)
            } else if isConfirming {
                KeepOpenConfirmation(isStarting: isStarting, error: model.keepOpenError,
                                     cancel: { confirm(false) }, start: { isStarting = true })
            } else {
                FormRow(label: "Keep open for 24 hours") {
                    Button("Turn on…") { model.keepOpenError = nil; confirm(true) }
                        .buttonStyle(.themeRow)
                        .accessibilityLabel("Keep open for 24 hours")
                }
            }
        }
        .task(id: isStarting) {
            guard isStarting else { return }
            defer { isStarting = false }
            if await model.startKeepOpen() { confirm(false) }
        }
        .ignoresSecondClick(while: $isSettling)
    }

    private func confirm(_ isConfirming: Bool) {
        self.isConfirming = isConfirming
        isSettling = true
    }
}

struct KeepOpenConfirmation: View {
    let isStarting: Bool
    let error: String?
    let cancel: () -> Void
    let start: () -> Void

    var body: some View {
        VStack(alignment: .trailing, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                // A window that starts now always ends tomorrow.
                Text("Keep AuthBar open until tomorrow at \(clockTime(.now.addingTimeInterval(KeepOpen.duration)))?")
                    .font(Theme.font(13, weight: .semibold))
                    .foregroundStyle(Theme.warn)
                Text("Your codes stay visible without Touch ID for the next 24 hours, even after your Mac sleeps or the screen locks. Anyone who can use this Mac can read them.")
                    .font(Theme.font(12))
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Theme.warnSoft, in: .rect(cornerRadius: Theme.radius(8)))
            if let error, !isStarting { NoticeText(verbatim: error, color: Theme.danger) }
            HStack(spacing: 8) {
                if isStarting {
                    ProgressView().controlSize(.small).accessibilityLabel("Keep open for 24 hours")
                }
                Button("Cancel", action: cancel)
                    .buttonStyle(.theme)
                    .keyboardShortcut(.cancelAction)
                    .disabled(isStarting)
                Button("Keep open for 24h", action: start)
                    .buttonStyle(.themeCaution)
                    .disabled(isStarting)
            }
        }
        .padding(12)
    }
}

/// Hours, minutes and seconds left, each on its own tile, ticking once a second
/// while the Settings window is on screen.
private struct KeepOpenCountdown: View {
    let deadline: Date
    let lock: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let deadline = model.keepOpenDisplayEnd ?? self.deadline
            let left = KeepOpen.remaining(until: deadline, now: timeline.date)
            VStack(alignment: .leading, spacing: 12) {
                Text("Open without Touch ID for")
                    .font(Theme.font(12, weight: .semibold))
                    .foregroundStyle(Theme.warn)
                HStack(spacing: 8) {
                    tile(left.hours, LocalizedStringResource("hours", comment: "Caption under the hours of a countdown, whatever the number."))
                    tile(left.minutes, LocalizedStringResource("minutes", comment: "Caption under the minutes of a countdown, whatever the number."))
                    tile(left.seconds, LocalizedStringResource("seconds", comment: "Caption under the seconds of a countdown, whatever the number."))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(Self.spoken(left)) left",
                                         comment: "The time left, such as “6h 42m left” in the panel or “23 hours, 59 minutes left” in VoiceOver."))
                HStack {
                    Text(KeepOpen.lockTime(deadline, now: timeline.date))
                        .font(Theme.font(12))
                        .foregroundStyle(Theme.fg2)
                    Spacer()
                    Button("Lock now", action: lock).buttonStyle(.themeRow)
                }
            }
            .padding(12)
        }
    }

    /// "23 hours, 59 minutes", worded by the system for the user's language.
    private static func spoken(_ left: KeepOpen.Remaining) -> String {
        Duration.seconds(left.hours * 3600 + left.minutes * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }

    private func tile(_ value: Int, _ unit: LocalizedStringResource) -> some View {
        VStack(spacing: 2) {
            Text(String(format: "%02d", value))
                .font(Theme.mono(36))
                .contentTransition(.numericText(countsDown: true))
                .animation(reduceMotion ? nil : .snappy(duration: 0.45), value: value)
            Text(unit)
                .font(Theme.font(11))
                .foregroundStyle(Theme.fg2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.field, in: .rect(cornerRadius: Theme.radius(10)))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius(10)).strokeBorder(Theme.line) }
    }
}
