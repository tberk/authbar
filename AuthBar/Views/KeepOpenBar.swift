import AuthBarCore
import SwiftUI

/// The bottom of the panel while the codes are on screen: when AuthBar locks, a
/// button to keep it open for 24 hours or add 24 more, and Lock Now.
struct KeepOpenBar: View {
    let actions: PanelActions
    @Environment(AppModel.self) private var model
    /// The warning takes the bar over the first time, until it is answered. The
    /// panel's search field needs to know, as it holds the keyboard.
    @Binding var isConfirming: Bool
    /// While the warning has only just appeared or gone.
    @State private var isSettling = false
    /// Briefly takes the button's place once it has worked. It also catches the
    /// second click of a double click, which would otherwise extend a new window.
    @State private var done: LocalizedStringResource?

    var body: some View {
        Group {
            if let end = model.keepOpenUntil {
                TimelineView(.periodic(from: .now, by: 1)) { timeline in
                    running(until: model.keepOpenDisplayEnd ?? end, now: timeline.date)
                }
            } else if isConfirming {
                confirmation
            } else {
                idle
            }
        }
        .onChange(of: model.keepOpenUntil) { old, new in
            isConfirming = false
            guard new != nil else { done = nil; return }
            done = old == nil
                ? LocalizedStringResource("Kept open", comment: "Shown for a moment in place of the button that keeps AuthBar open for 24 hours, once it is on. Keep it short.")
                : LocalizedStringResource("Added 24h", comment: "Shown for a moment in place of the “Extend 24h” button, once it has worked. Keep it short.")
        }
        .onChange(of: model.isPanelVisible) { isConfirming = false }
        .onDisappear { isConfirming = false } // search or a copied code took the bar's place
        .ignoresSecondClick(while: $isSettling)
        .task(id: done) {
            guard done != nil else { return }
            do { try await Task.sleep(for: .seconds(1.8)) } catch { return }
            done = nil
        }
    }

    // MARK: States

    private var idle: some View {
        row {
            Text("Locks after \(shortDuration(model.settings.lockTimeout))",
                 comment: "Bottom of the panel, above “When not in use”. The placeholder is a short time, such as “2 min”.")
                .font(Theme.font(13, weight: .semibold))
                .foregroundStyle(Theme.fg)
            Text("When not in use", comment: "Bottom of the panel, below “Locks after 2 min”. AuthBar isn’t in use once its panel and windows are closed. Keep it short.")
        } buttons: {
            Button {
                if model.settings.hasSeenKeepOpenWarning { actions.startKeepOpen() } else { confirm(true) }
            } label: {
                Text("Keep open 24h", comment: "Button at the bottom of the panel. Keep it short.")
            }
            .buttonStyle(BarButtonStyle())
            .disabled(model.isEditingAccounts)
            .accessibilityLabel("Keep open for 24 hours")
            lockButton
        }
    }

    private var confirmation: some View {
        HStack(spacing: 8) {
            Text("Anyone at this Mac can read your codes for 24 hours.",
                 comment: "Warning at the bottom of the panel, beside the Cancel and “Keep open” buttons. Up to three short lines.")
                .foregroundStyle(Theme.warn)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Cancel") { confirm(false) }
                .buttonStyle(BarButtonStyle())
            Button {
                model.settings.hasSeenKeepOpenWarning = true
                confirm(false)
                actions.startKeepOpen()
            } label: {
                Text("Keep open", comment: "Button (verb) that confirms keeping AuthBar open for 24 hours. Keep it short.")
            }
            .buttonStyle(BarButtonStyle(caution: true))
        }
    }

    private func confirm(_ isConfirming: Bool) {
        self.isConfirming = isConfirming
        isSettling = true
    }

    private func running(until end: Date, now: Date) -> some View {
        let minutes = KeepOpen.minutes(until: end, now: now)
        let isLow = minutes < 60
        return row {
            Text("\(Self.timeLeft(minutes, width: .narrow)) left",
                 comment: "The time left, such as “6h 42m left” in the panel or “23 hours, 59 minutes left” in VoiceOver.")
                .font(Theme.font(13, weight: .semibold))
                .foregroundStyle(isLow ? Theme.warn : Theme.fg)
                .accessibilityLabel(Text("\(Self.timeLeft(minutes, width: .wide)) left",
                                         comment: "The time left, such as “6h 42m left” in the panel or “23 hours, 59 minutes left” in VoiceOver."))
            Text(KeepOpen.lockTime(end, now: now))
        } buttons: {
            if let done {
                Text(done)
                    .font(Theme.font(12, weight: .semibold))
                    .foregroundStyle(Theme.ok)
                    .padding(.horizontal, 6)
            } else {
                Button(action: actions.extendKeepOpen) {
                    Text("Extend 24h", comment: "Button at the bottom of the panel that adds 24 hours to the time left. Keep it short.")
                }
                .buttonStyle(BarButtonStyle(caution: isLow))
                .disabled(!model.canExtendKeepOpen || model.isEditingAccounts)
                .help(model.canExtendKeepOpen ? "Add 24 hours" : "You can extend again once 24 hours or less are left.")
                .accessibilityLabel("Add 24 hours")
            }
            lockButton
        }
        .monospacedDigit()
        // The part of the window still left, along the bar's top edge.
        .background(alignment: .topLeading) {
            GeometryReader { bar in
                Rectangle()
                    .fill(isLow ? AnyShapeStyle(Theme.warn) : Theme.accentStyle)
                    .frame(width: bar.size.width * model.keepOpenFractionLeft, height: 2)
            }
            .padding(.horizontal, -PanelFooter.inset)
            .accessibilityHidden(true)
        }
    }

    // MARK: Pieces

    private func row(@ViewBuilder text: () -> some View, @ViewBuilder buttons: () -> some View) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2, content: text)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6, content: buttons)
                .fixedSize()
        }
        .frame(maxHeight: .infinity)
    }

    private var lockButton: some View {
        Button(action: actions.lock) { Image(systemName: "lock") }
            .buttonStyle(BarButtonStyle(isIcon: true))
            .help("Lock now")
            .accessibilityLabel("Lock now")
    }

    private static func timeLeft(_ minutes: Int, width: Duration.UnitsFormatStyle.UnitWidth) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: width))
    }
}

/// Ignores the second click of a double click after buttons were replaced, as it
/// would land on one that wasn't there for the first.
struct SecondClickGuard: ViewModifier {
    @Binding var isSettling: Bool
    static var settleTime = NSEvent.doubleClickInterval // tests on a busy machine need longer

    func body(content: Content) -> some View {
        content
            .allowsHitTesting(!isSettling)
            .task(id: isSettling) {
                guard isSettling else { return }
                do { try await Task.sleep(for: .seconds(Self.settleTime)) } catch { return }
                isSettling = false
            }
    }
}

extension View {
    /// Set `isSettling` together with the change; it is cleared once a double click is over.
    func ignoresSecondClick(while isSettling: Binding<Bool>) -> some View {
        modifier(SecondClickGuard(isSettling: isSettling))
    }
}

/// A 26 pt button for the panel's bottom bar, tighter than the ones in Settings
/// so that two fit beside the text in every language.
private struct BarButtonStyle: ButtonStyle {
    var caution = false
    var isIcon = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radius(7))
        // A disabled button drops the warning fill, which would be unreadable faded.
        let isFilled = caution && isEnabled
        configuration.label
            .font(Theme.font(12, weight: .semibold))
            .foregroundStyle(isFilled ? Theme.onWarn : isEnabled ? Theme.fg : Theme.fg2)
            .lineLimit(1)
            .padding(.horizontal, isIcon ? 0 : 9)
            .frame(width: isIcon ? 30 : nil, height: 26)
            .background(isFilled ? Theme.warn : isEnabled ? Theme.button : .clear, in: shape)
            .overlay { if !isFilled { shape.strokeBorder(Theme.buttonEdge) } }
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(shape)
    }
}

extension KeepOpen {
    /// "Locks tomorrow at 14:32". Whole sentences, so each language can place
    /// the day and the time itself.
    static func lockTime(_ end: Date, now: Date) -> LocalizedStringResource {
        let time = clockTime(end)
        switch endDay(of: end, now: now) {
        case .today: return "Locks today at \(time)"
        case .tomorrow: return "Locks tomorrow at \(time)"
        case .later:
            let weekday = end.formatted(.dateTime.weekday(.wide))
            return LocalizedStringResource("Locks \(weekday) at \(time)", comment: "The placeholders are a weekday and a time, such as “Locks Thursday at 14:32”.")
        }
    }
}

/// "30 sec", "2 min" in the user's language: short enough for the choices to sit on the row.
func shortDuration(_ seconds: Int) -> String {
    Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated))
}

/// "14:32", or "2:32 PM" where the Mac uses the 12-hour clock.
func clockTime(_ date: Date) -> String {
    date.formatted(date: .omitted, time: .shortened)
}
