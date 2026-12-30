import SwiftUI

/// A picture to pick, with its name below it and a ring around it while it is selected.
struct PictureChoice<Picture: View>: View {
    let label: String
    let isSelected: Bool
    let height: CGFloat
    let select: () -> Void
    @ViewBuilder let picture: Picture

    var body: some View {
        Button(action: select) {
            VStack(spacing: 5) {
                picture
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .clipShape(.rect(cornerRadius: 7))
                    .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.edge) }
                    .padding(3)
                    .overlay {
                        if isSelected { RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.accent, lineWidth: 2) }
                    }
                Text(label)
                    .font(Theme.font(12, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Theme.fg : Theme.fg2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A theme's picture. System is light on the left and dark on the right.
struct ThemePicture: View {
    let theme: AppTheme

    var body: some View {
        if theme == .system {
            panel(isDark: false).overlay {
                panel(isDark: true).mask { HStack(spacing: 0) { Color.clear; Color.black } }
            }
        } else {
            panel(isDark: theme == .dark)
        }
    }

    private func panel(isDark: Bool) -> some View {
        MiniaturePanel(colors: Theme.miniature(of: theme, isDark: isDark))
    }
}

/// The panel in miniature: the search field and a few accounts, the first one selected.
struct MiniaturePanel: View {
    let colors: MiniatureColors
    var layout = AppLayout.list
    var density = AppDensity.comfortable

    var body: some View {
        colors.panel
            .overlay(alignment: .top) {
                VStack(spacing: 4) {
                    Capsule().fill(colors.surface)
                        .overlay { Capsule().strokeBorder(colors.line, lineWidth: 0.75) }
                        .frame(height: 8)
                    switch layout {
                    case .tiles:
                        ForEach(0..<2, id: \.self) { row in
                            HStack(spacing: 4) {
                                ForEach(0..<3, id: \.self) { tile($0, isSelected: row == 0 && $0 == 0) }
                            }
                        }
                    case .list:
                        // As many as fill the picture; the last ones are cut off.
                        ForEach(0..<(density == .compact ? 7 : 5), id: \.self) { row($0, isSelected: $0 == 0) }
                    }
                }
                .padding(8)
            }
            .clipped()
            .accessibilityHidden(true)
    }

    private func row(_ index: Int, isSelected: Bool) -> some View {
        let height: CGFloat = density == .compact ? 9 : 14
        return HStack(spacing: 4) {
            monogram(index, size: height - 6, isFilled: fills(isSelected))
            Capsule().fill(fills(isSelected) ? colors.onAccent.opacity(0.85) : colors.text.opacity(0.7))
                .frame(width: [24, 18, 28][index % 3], height: 2.5)
            Spacer(minLength: 0)
            code(isFilled: fills(isSelected))
        }
        .padding(.horizontal, 4)
        .frame(height: height)
        .background { card(isSelected: isSelected) }
    }

    private func tile(_ index: Int, isSelected: Bool) -> some View {
        VStack(spacing: 3) {
            monogram(index, size: 7, isFilled: fills(isSelected))
            code(isFilled: fills(isSelected))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 24)
        .background { card(isSelected: isSelected) }
    }

    /// Whether the selection fills the account with the accent, rather than outlining it.
    private func fills(_ isSelected: Bool) -> Bool { isSelected && !colors.outlinesSelection }

    private func monogram(_ index: Int, size: CGFloat, isFilled: Bool) -> some View {
        RoundedRectangle(cornerRadius: min(2, colors.cornerRadius))
            .fill(isFilled ? colors.onAccent.opacity(0.6) : colors.tiles[index % colors.tiles.count])
            .frame(width: size, height: size)
    }

    private func code(isFilled: Bool) -> some View {
        Capsule().fill(isFilled ? AnyShapeStyle(colors.onAccent) : colors.code).frame(width: 17, height: 3)
    }

    @ViewBuilder
    private func card(isSelected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: colors.cornerRadius)
        if fills(isSelected) {
            shape.fill(colors.accent)
        } else {
            shape.fill(colors.surface)
                .overlay {
                    shape.strokeBorder(isSelected ? colors.accent : AnyShapeStyle(colors.line),
                                       lineWidth: isSelected ? 1.25 : 0.75)
                }
        }
    }
}
