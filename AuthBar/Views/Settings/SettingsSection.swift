import SwiftUI

/// A group of settings rows on a card, with an optional heading above it and
/// a warning and a note below.
struct SettingsSection<Content: View>: View {
    private let title: LocalizedStringResource?
    private let warning: LocalizedStringResource?
    private let note: LocalizedStringResource?
    private let content: Content

    init(_ title: LocalizedStringResource? = nil, warning: LocalizedStringResource? = nil,
         note: LocalizedStringResource? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.warning = warning
        self.note = note
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title { SectionLabel(title).padding(.horizontal, 4) }
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .themeGroup()
            if let warning {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(Theme.font(11, weight: .medium))
                        .accessibilityHidden(true)
                    Text(warning)
                        .font(Theme.font(11.5))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Theme.warn)
                .padding(.horizontal, 4)
            }
            if let note { Text(note).themeNote().padding(.horizontal, 4) }
        }
    }
}
