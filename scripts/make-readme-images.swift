// Composes the README cover, framed screenshot sets and App Store screenshots
// from the raw captures.
// Usage: scripts/screenshots.sh && swift scripts/make-readme-images.swift
//
// Writes docs/app-store/screenshots/0N-*.png (2880×1800, Mac App Store size), and into docs/images:
//   cover.png                      2560×1280 hero / marketing image
//   social-preview.png             1280×640 for GitHub's social preview setting
//   panel-{light,dark}.png         the menu bar panel in three states
//   windows-{light,dark}.png       Google import review and Settings
//   {matrix,amber,synthwave}.png   custom theme teasers: codes and lock screen
import AppKit
import SwiftUI

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let shots = root.appendingPathComponent("docs/images/screenshots")
let out = root.appendingPathComponent("docs/images")
let appStoreOut = root.appendingPathComponent("docs/app-store/screenshots")

// MARK: - Helpers

func shot(_ name: String) -> NSImage {
    guard let image = NSImage(contentsOf: shots.appendingPathComponent(name)),
          let rep = image.representations.first else {
        fatalError("Missing \(name). Run scripts/screenshots.sh first.")
    }
    // Captures are @2x; size the image in points.
    image.size = NSSize(width: rep.pixelsWide / 2, height: rep.pixelsHigh / 2)
    return image
}

func appIcon() -> NSImage {
    let url = root.appendingPathComponent("AuthBar/Resources/Assets.xcassets/AppIcon.appiconset/icon_512x512@2x.png")
    let image = NSImage(contentsOf: url)!
    image.size = NSSize(width: 512, height: 512)
    return image
}

struct Framed: View {
    let image: NSImage
    var radius: CGFloat = 14
    var dark = false
    var shadow: CGFloat = 1

    var body: some View {
        Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .frame(width: image.size.width, height: image.size.height)
            .clipShape(.rect(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(dark ? Color.white.opacity(0.14) : Color.black.opacity(0.10), lineWidth: 1)
            }
            .shadow(color: .black.opacity((dark ? 0.45 : 0.16) * shadow), radius: 28, y: 14)
            .shadow(color: .black.opacity((dark ? 0.3 : 0.08) * shadow), radius: 3, y: 1)
    }
}

@MainActor
func render(_ view: some View, to name: String, scale: CGFloat = 2, in dir: URL = out) {
    let renderer = ImageRenderer(content: view)
    renderer.scale = scale
    guard let cg = renderer.cgImage else { fatalError("Could not render \(name)") }
    let rep = NSBitmapImageRep(cgImage: cg)
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let url = dir.appendingPathComponent(name)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
    compress(url)
    let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    print("Wrote \(url.path.replacingOccurrences(of: root.path + "/", with: "")) (\(cg.width)×\(cg.height), \(bytes / 1024) KB)")
}

/// Shrinks the PNG with pngquant when it is installed (`brew install pngquant`).
func compress(_ url: URL) {
    guard let pngquant = ["/opt/homebrew/bin/pngquant", "/usr/local/bin/pngquant"]
        .first(where: FileManager.default.isExecutableFile(atPath:)) else { return }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: pngquant)
    process.arguments = ["--force", "--skip-if-larger", "--quality", "80-98", "--speed", "1",
                         "--output", url.path, url.path]
    try? process.run()
    process.waitUntilExit()
}

// MARK: - Screenshot sets

struct Caption: View {
    let title: String
    let detail: String
    let dark: Bool

    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(.system(size: 15, weight: .semibold))
                .foregroundStyle(dark ? Color(white: 0.94) : Color(white: 0.1))
            Text(detail).font(.system(size: 13))
                .foregroundStyle(dark ? Color(white: 0.62) : Color(white: 0.42))
        }
        .multilineTextAlignment(.center)
    }
}

struct PanelSet: View {
    let dark: Bool
    var body: some View {
        let suffix = dark ? "dark" : "light"
        HStack(alignment: .top, spacing: 44) {
            item("panel-\(suffix).png", "Hover to see a code", "Pinned accounts stay on top")
            item("search-\(suffix).png", "Type to search", "Press Return to copy the top match")
            item("copied-\(suffix).png", "Click to copy", "Cleared from the clipboard after 30 s")
        }
        .padding(.horizontal, 56)
        .padding(.top, 40)
        .padding(.bottom, 56)
    }

    private func item(_ file: String, _ title: String, _ detail: String) -> some View {
        VStack(spacing: 26) {
            Framed(image: shot(file), dark: dark)
            Caption(title: title, detail: detail, dark: dark)
        }
    }
}

struct WindowSet: View {
    let dark: Bool
    var body: some View {
        let suffix = dark ? "dark" : "light"
        HStack(alignment: .top, spacing: 44) {
            VStack(spacing: 26) {
                Framed(image: shot("import-\(suffix).png"), radius: 16, dark: dark)
                Caption(title: "Import from Google Authenticator",
                        detail: "Scan the export QR codes, review, then add", dark: dark)
            }
            VStack(spacing: 26) {
                Framed(image: shot("settings-security-\(suffix).png"), radius: 16, dark: dark)
                Caption(title: "Locks itself", detail: "After a timeout, on sleep, screen lock or user switch",
                        dark: dark)
            }
        }
        .padding(.horizontal, 56)
        .padding(.top, 40)
        .padding(.bottom, 56)
    }
}

/// The custom themes are always dark, so each gets one image on its own backdrop.
struct ThemeSet: View {
    struct Style {
        let file: String
        let backdrop: Color
        let glow: Color
        let title: Color
        let detail: Color
        let design: Font.Design
        let panel: (title: String, detail: String)
        let locked: (title: String, detail: String)
    }

    static let matrix = Style(
        file: "matrix", backdrop: Color(hex: 0x020703), glow: Color(hex: 0x00FF41),
        title: Color(hex: 0x00FF41), detail: Color(hex: 0x00FF41).opacity(0.6), design: .monospaced,
        panel: ("Wake up, Neo", "Your codes, in falling green rain"),
        locked: ("Follow the white rabbit", "Touch ID to jack back in"))
    static let amber = Style(
        file: "amber", backdrop: Color(hex: 0x0A0602), glow: Color(hex: 0xFFB000),
        title: Color(hex: 0xFFB000), detail: Color(hex: 0xFFB000).opacity(0.6), design: .monospaced,
        panel: ("Amber Terminal", "Glowing codes on a phosphor screen"),
        locked: ("Login required", "Touch ID to get back to the prompt"))
    static let synthwave = Style(
        file: "synthwave", backdrop: Color(hex: 0x0D0619), glow: Color(hex: 0xFF4FA8),
        title: Color(hex: 0xFF5CB8), detail: Color(hex: 0x4DE8FF).opacity(0.75), design: .default,
        panel: ("Synthwave", "Neon codes over a glowing grid"),
        locked: ("Locked at sunset", "Touch ID to drive back in"))

    let style: Style

    var body: some View {
        HStack(alignment: .top, spacing: 44) {
            item("panel-\(style.file).png", style.panel)
            item("locked-\(style.file).png", style.locked)
        }
        .padding(.horizontal, 56)
        .padding(.top, 40)
        .padding(.bottom, 56)
        .background {
            ZStack {
                style.backdrop
                RadialGradient(colors: [style.glow.opacity(0.16), .clear],
                               center: .top, startRadius: 0, endRadius: 520)
                DotGrid().opacity(0.05)
            }
        }
        .environment(\.colorScheme, .dark)
    }

    private func item(_ file: String, _ caption: (title: String, detail: String)) -> some View {
        VStack(spacing: 26) {
            Framed(image: shot(file), dark: true)
                .shadow(color: style.glow.opacity(0.18), radius: 40)
            VStack(spacing: 4) {
                Text(caption.title).font(.system(size: 15, weight: .semibold, design: style.design))
                    .foregroundStyle(style.title)
                Text(caption.detail).font(.system(size: 13, design: style.design))
                    .foregroundStyle(style.detail)
            }
            .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Cover

struct Cover: View {
    var size = CGSize(width: 1280, height: 640)
    static let menuBarHeight: CGFloat = 30

    /// The menu bar item sits at a fixed distance from the right edge.
    private var iconX: CGFloat { size.width - 295 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            background
            HStack(alignment: .center, spacing: 0) {
                copy.padding(.leading, 88)
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
            .padding(.top, Self.menuBarHeight)

            menuBar
            panel
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    private var background: some View { Backdrop() }

    private var copy: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 18) {
                Image(nsImage: appIcon()).resizable().interpolation(.high).frame(width: 84, height: 84)
                    .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
                Text("AuthBar")
                    .font(.system(size: 64, weight: .bold))
                    .tracking(-1.2)
                    .foregroundStyle(.white)
            }
            .padding(.leading, -8)
            Text("Two-factor codes,\none click away.")
                .font(.system(size: 40, weight: .semibold))
                .tracking(-0.6)
                .lineSpacing(2)
                .foregroundStyle(.white.opacity(0.94))
                .padding(.top, 30)
            Text("A private TOTP authenticator that lives in your Mac’s menu bar.")
                .font(.system(size: 19))
                .foregroundStyle(Color(hex: 0xC9CBF2))
                .padding(.top, 16)
            HStack(spacing: 10) {
                chip("touchid", "Touch ID")
                chip("key.fill", "Keychain only")
                chip("wifi.slash", "No network")
            }
            .padding(.top, 34)
            chip("square.and.arrow.down", "Imports from Google Authenticator")
                .padding(.top, 10)
        }
        .frame(width: 600, alignment: .leading)
    }

    private func chip(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color(hex: 0xA0A2FF))
            Text(text).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.92))
        }
        .padding(.horizontal, 14)
        .frame(height: 36)
        .background(.white.opacity(0.08), in: .capsule)
        .overlay { Capsule().strokeBorder(.white.opacity(0.14)) }
    }

    // A slice of the macOS menu bar, with AuthBar's item selected.

    private var menuBar: some View {
        ZStack(alignment: .leading) {
            Rectangle().fill(.black.opacity(0.28))
                .overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.08)).frame(height: 1) }
            HStack(spacing: 0) {
                Group {
                    Image(systemName: "battery.75percent")
                    Image(systemName: "wifi")
                    Image(systemName: "magnifyingglass")
                    Image(systemName: "switch.2")
                }
                .frame(width: 34)
            }
            .offset(x: iconX + 17)
            Text("Sun 29 Nov  9:41")
                .font(.system(size: 13.5, weight: .medium))
                .offset(x: iconX + 161)
            HStack(spacing: 0) {
                Image(systemName: "cloud").frame(width: 34)
                Image(systemName: "speaker.wave.2").frame(width: 34)
            }
            .offset(x: iconX - 85)
            Image(systemName: "lock.shield")
                .font(.system(size: 15, weight: .medium))
                .frame(width: 38, height: 24)
                .background(.white.opacity(0.22), in: .rect(cornerRadius: 6))
                .offset(x: iconX - 19)
        }
        .font(.system(size: 14.5, weight: .medium))
        .foregroundStyle(.white.opacity(0.95))
        .frame(width: size.width, height: Self.menuBarHeight)
    }

    private var panel: some View {
        let image = shot("panel-dark.png")
        let x = iconX - image.size.width / 2 + 60
        return VStack(spacing: 0) {
            Triangle().fill(Color(hex: 0x17181E))
                .frame(width: 22, height: 10)
                .offset(x: iconX - x - image.size.width / 2)
            Framed(image: image, radius: 14, dark: true, shadow: 1.4)
        }
        .offset(x: x, y: Self.menuBarHeight + 6)
    }
}

// MARK: - App Store screenshots

/// Shared background for the cover and the App Store slides.
struct Backdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x0E0F24), Color(hex: 0x1D1E5C), Color(hex: 0x3B3BC4)],
                           startPoint: .bottomLeading, endPoint: .topTrailing)
            RadialGradient(colors: [Color(hex: 0xA0A2FF).opacity(0.45), .clear],
                           center: UnitPoint(x: 0.78, y: 0.42), startRadius: 0, endRadius: 560)
            RadialGradient(colors: [Color(hex: 0x56D6A0).opacity(0.10), .clear],
                           center: UnitPoint(x: 0.05, y: 1.0), startRadius: 0, endRadius: 560)
            DotGrid().opacity(0.07)
        }
    }
}

/// One 1440×900 pt slide (2880×1800 px at @2x), a size the Mac App Store accepts.
struct Slide<Content: View>: View {
    static var size: CGSize { CGSize(width: 1440, height: 900) }
    enum Layout { case side, top }

    let title: String
    let detail: String
    var layout: Layout = .side
    @ViewBuilder let content: Content

    var body: some View {
        Group {
            switch layout {
            case .side:
                HStack(spacing: 64) {
                    copy(alignment: .leading).frame(width: 420, alignment: .leading)
                    content.frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 88)
            case .top:
                VStack(spacing: 48) {
                    copy(alignment: .center)
                    content
                }
                .padding(.top, 20)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background { Backdrop() }
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    private func copy(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 18) {
            Text(title)
                .font(.system(size: 50, weight: .bold))
                .tracking(-0.8)
                .foregroundStyle(.white)
            Text(detail)
                .font(.system(size: 22))
                .lineSpacing(4)
                .foregroundStyle(Color(hex: 0xC9CBF2))
        }
        .multilineTextAlignment(alignment == .center ? .center : .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

@MainActor
func renderAppStore() {
    // 1. Hero: the cover, re-laid out at 16:10.
    render(Cover(size: Slide<EmptyView>.size), to: "01-menu-bar.png", in: appStoreOut)

    render(Slide(title: "Hover, click, done.",
                 detail: "Hover an account to see its code. Click to copy it, or type to search and press Return.",
                 layout: .top) {
        HStack(alignment: .top, spacing: 40) {
            Framed(image: shot("panel-dark.png"), dark: true)
            Framed(image: shot("search-dark.png"), dark: true)
            Framed(image: shot("copied-dark.png"), dark: true)
        }
    }, to: "02-copy.png", in: appStoreOut)

    render(Slide(title: "Bring your accounts.",
                 detail: "Import Google Authenticator exports, scan a setup QR code, enter a setup key or restore an encrypted backup.") {
        ZStack(alignment: .topLeading) {
            Framed(image: shot("manual-dark.png"), radius: 16, dark: true)
                .scaleEffect(0.82, anchor: .topLeading)
            Framed(image: shot("import-dark.png"), radius: 16, dark: true, shadow: 1.4)
                .offset(x: 230, y: 90)
        }
        .frame(width: 700, height: 740, alignment: .topLeading)
    }, to: "03-import.png", in: appStoreOut)

    render(Slide(title: "Private by design.",
                 detail: "Touch ID to open. Locks on sleep and screen lock. Secrets stay in this Mac’s Keychain, and AuthBar never connects to the network.") {
        HStack(alignment: .center, spacing: 40) {
            Framed(image: shot("locked-dark.png"), dark: true)
            Framed(image: shot("settings-security-dark.png"), radius: 16, dark: true)
        }
    }, to: "04-private.png", in: appStoreOut)

    // Five panels don't fit side by side at full size, so the row is scaled down.
    let themes: [(file: String, glow: Color?)] = [
        ("light", nil), ("dark", nil), ("matrix", ThemeSet.matrix.glow),
        ("amber", ThemeSet.amber.glow), ("synthwave", ThemeSet.synthwave.glow),
    ]
    let panel = shot("panel-dark.png").size
    let spacing: CGFloat = 36
    let scale: CGFloat = 0.74
    let rowWidth = panel.width * CGFloat(themes.count) + spacing * CGFloat(themes.count - 1)
    render(Slide(title: "Six themes.",
                 detail: "Follow the system, pick Light or Dark, or go further with Matrix, Amber Terminal and Synthwave.",
                 layout: .top) {
        HStack(alignment: .top, spacing: spacing) {
            ForEach(themes, id: \.file) { theme in
                Framed(image: shot("panel-\(theme.file).png"), dark: theme.file != "light")
                    .shadow(color: (theme.glow ?? .clear).opacity(0.18), radius: 40)
            }
        }
        .scaleEffect(scale)
        .frame(width: rowWidth * scale, height: panel.height * scale)
    }, to: "05-themes.png", in: appStoreOut)
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY),
                          control: CGPoint(x: rect.midX - 3, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY),
                          control: CGPoint(x: rect.midX + 3, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

struct DotGrid: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 22
            for x in stride(from: step / 2, to: size.width, by: step) {
                for y in stride(from: step / 2, to: size.height, by: step) {
                    context.fill(Path(ellipseIn: CGRect(x: x - 1, y: y - 1, width: 2, height: 2)), with: .color(.white))
                }
            }
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Main

MainActor.assumeIsolated {
    render(Cover(), to: "cover.png")
    render(Cover(), to: "social-preview.png", scale: 1)
    for dark in [false, true] {
        let suffix = dark ? "dark" : "light"
        render(PanelSet(dark: dark), to: "panel-\(suffix).png")
        render(WindowSet(dark: dark), to: "windows-\(suffix).png")
    }
    for style in [ThemeSet.matrix, ThemeSet.amber, ThemeSet.synthwave] {
        render(ThemeSet(style: style), to: "\(style.file).png")
    }
    renderAppStore()
}
