import AppKit
import AuthBarCore
import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UniformTypeIdentifiers

enum ExportMode: String, CaseIterable, Identifiable {
    case backup, qrCodes
    var id: String { rawValue }
    var title: String {
        switch self {
        case .backup: String(localized: "Backup file", comment: "Tab of the Add Account and Export windows.")
        case .qrCodes: String(localized: "QR codes", comment: "Tab of the Export window.")
        }
    }
}

struct ExportView: View {
    @Environment(AppModel.self) private var model
    @State private var mode: ExportMode = .backup
    @State private var allowPartial = false
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            SegmentedControl(selection: $mode, options: ExportMode.allCases.map { ($0, $0.title) })
                .accessibilityLabel("How to export")
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 12)
            Group {
                if !model.accountLoadState.permitsExport(allowPartial: allowPartial) {
                    StepLayout {
                        AccountLoadWarning()
                        if model.accountLoadState == .partial && !model.accounts.isEmpty {
                            NoticeText("This export will omit unreadable accounts. Keep any earlier backups.")
                        }
                    } buttons: {
                        Spacer()
                        Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
                        if model.accountLoadState == .partial && !model.accounts.isEmpty {
                            Button("Export Readable Accounts Only") { allowPartial = true }
                                .buttonStyle(.themeCaution)
                        }
                    }
                } else {
                    switch mode {
                    case .backup: BackupExportView(allowPartial: allowPartial, close: close)
                    case .qrCodes: QRExportView(allowPartial: allowPartial, close: close)
                    }
                }
            }
            .id(mode) // fresh state per mode; leaving the QR tab drops its codes
        }
        .onChange(of: mode) { allowPartial = false }
        .onChange(of: model.accountLoadState) { allowPartial = false }
        .frame(width: 480)
        .fitsWindow()
        .background(Theme.window)
        .foregroundStyle(Theme.fg)
        .tint(Theme.accent)
    }
}

// MARK: - Encrypted backup file

private struct BackupExportView: View {
    @Environment(AppModel.self) private var model
    let allowPartial: Bool
    let close: () -> Void

    @State private var passphrase = ""
    @State private var confirmation = ""
    @State private var working = false
    @State private var notice: String?
    @State private var savedName: String?
    @State private var host = HostWindow()

    private var isTooShort: Bool { passphrase.count < Backup.minimumPassphraseLength }
    private var mismatch: Bool { !confirmation.isEmpty && confirmation != passphrase }

    var body: some View {
        StepLayout {
            let detail: LocalizedStringResource = allowPartial
                ? "This export will omit unreadable accounts. Keep any earlier backups."
                : "Saves all \(model.accounts.count) accounts, with their names, pins and order, to a file encrypted with your passphrase. Restore it with Add Account › Backup file, on this Mac or another one."
            StepHeading(title: "Export an encrypted backup", detail: detail)
            VStack(alignment: .leading, spacing: 6) {
                VStack(spacing: 0) {
                    FieldRow(label: "Passphrase", text: $passphrase, placeholder: String(localized: "Required"), isSecure: true)
                    ThemeDivider()
                    FieldRow(label: "Confirm", text: $confirmation, placeholder: String(localized: "Type it again"), isSecure: true,
                             accessibilityName: "Confirm passphrase", onSubmit: export)
                }
                .themeGroup()
                .disabled(working)
                Text("At least \(Backup.minimumPassphraseLength) characters. A few unrelated words work well.")
                    .themeNote()
                    .padding(.horizontal, 4)
            }
            if mismatch {
                NoticeText("The passphrases don’t match.")
            }
            NoticeText("AuthBar can’t recover a forgotten passphrase. Without it, the backup can’t be opened.",
                       color: Theme.fg2)
            if let notice { NoticeText(verbatim: notice, color: Theme.danger) }
        } buttons: {
            if let savedName {
                Label("Saved “\(savedName)”", systemImage: "checkmark.circle")
                    .font(Theme.font(12.5, weight: .medium))
                    .foregroundStyle(Theme.ok)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Button(savedName == nil ? "Cancel" : "Done", action: close)
                .buttonStyle(.theme)
                .keyboardShortcut(.cancelAction)
            Button(working ? "Exporting…" : "Export…", action: export)
                .buttonStyle(.themeProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(isTooShort || confirmation != passphrase || working || model.accounts.isEmpty)
        }
        .hostWindow(host)
        .task(id: working) { if working { await saveBackup() } }
        .onDisappear { passphrase = ""; confirmation = "" }
    }

    private func export() {
        guard !isTooShort, confirmation == passphrase, !working else { return }
        working = true
        notice = nil
        savedName = nil
    }

    private func saveBackup() async {
        defer { working = false }
        do {
            var data = try await model.makeBackup(passphrase: passphrase, allowPartial: allowPartial)
            defer { data.wipe() }
            guard !Task.isCancelled, model.isUnlocked else { return }
            host.bringToFront()
            guard let url = chooseDestination(), !Task.isCancelled, model.isUnlocked else { return }
            try data.write(to: url, options: [.atomic])
            passphrase = ""
            confirmation = ""
            savedName = url.lastPathComponent
        } catch {
            guard !Task.isCancelled, model.isUnlocked else { return }
            host.bringToFront()
            if !(error is CancellationError) { notice = error.localizedDescription }
        }
    }

    private func chooseDestination() -> URL? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.authBarBackup]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        let date = Date.now.formatted(.iso8601.year().month().day())
        let name = String(localized: "AuthBar Backup \(date)", comment: "Suggested file name for a backup. The date reads 2027-01-15.")
        panel.nameFieldStringValue = "\(name).\(Backup.fileExtension)"
        panel.message = String(localized: "Keep the backup somewhere safe, like an external drive or your password manager.")
        return panel.runModal() == .OK ? panel.url : nil
    }
}

// MARK: - Google Authenticator transfer QR codes

private struct QRExportView: View {
    @Environment(AppModel.self) private var model
    let allowPartial: Bool
    let close: () -> Void

    @State private var export: GoogleMigration.Export?
    @State private var page = 0
    @State private var working = false
    @State private var notice: String?
    @State private var host = HostWindow()

    var body: some View {
        Group {
            if let export, !export.codes.isEmpty {
                codes(export)
            } else {
                intro
            }
        }
        .hostWindow(host)
        .task(id: working) { if working { await prepareCodes() } }
        .onDisappear(perform: wipe)
    }

    private var intro: some View {
        StepLayout {
            StepHeading(title: "Move accounts to your phone",
                        detail: "Shows your accounts as Google Authenticator transfer QR codes. Most authenticator apps can scan them, including Google Authenticator.")
            VStack(alignment: .leading, spacing: 9) {
                step(1, "On your phone, open your authenticator app")
                step(2, "Choose to import or **transfer accounts** and scan a QR code")
                step(3, "Scan each code AuthBar shows")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .themeGroup()
            NoticeText("Stop screen sharing and recording before showing these codes. Anyone who sees them can copy your accounts.")
            if let export, export.codes.isEmpty {
                NoticeText("None of your accounts can be shown as QR codes.", color: Theme.danger)
                skippedList(export.skipped)
            }
            if let notice { NoticeText(verbatim: notice, color: Theme.danger) }
        } buttons: {
            Spacer()
            Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
            Button(working ? "Preparing…" : "Show QR Codes", action: show)
                .buttonStyle(.themeProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(working || model.accounts.isEmpty)
        }
    }

    private func codes(_ export: GoogleMigration.Export) -> some View {
        StepLayout {
            HStack(alignment: .firstTextBaseline) {
                Text(export.codes.count == 1 ? "Scan this code" : "Code \(page + 1) of \(export.codes.count)")
                    .font(Theme.font(13, weight: .semibold).monospacedDigit())
                Spacer()
                if export.codes.count > 1 {
                    Text(page + 1 < export.codes.count ? "Scan, then show the next one" : "Last code").themeNote()
                }
            }
            QRCodeImage(payload: export.codes[page])
                .id(page) // retire the previous protected frame before showing the next
                .frame(maxWidth: .infinity)
            if !export.skipped.isEmpty {
                NoticeText("\(export.skipped.count) accounts aren’t included. Add them on your phone by hand.")
                skippedList(export.skipped)
            }
        } buttons: {
            if export.codes.count > 1 {
                Button("Previous") { page -= 1 }.buttonStyle(.theme).disabled(page == 0)
                Button("Next") { page += 1 }
                    .buttonStyle(.theme)
                    .disabled(page + 1 >= export.codes.count)
            }
            Spacer()
            Button("Done", action: finish).buttonStyle(.themeProminent).keyboardShortcut(.defaultAction)
        }
    }

    private func skippedList(_ issues: [ImportIssue]) -> some View {
        HeightLimit(maxHeight: 110) {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(issues) { issue in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(issue.displayLabel).font(Theme.font(12, weight: .semibold)).lineLimit(1)
                            Text(issue.reason.message).themeNote()
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .themeGroup()
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(verbatim: "\(number)")
                .font(Theme.font(10.5, weight: .semibold).monospacedDigit())
                .foregroundStyle(Theme.fg2)
                .frame(width: 18, height: 18)
                .background(Theme.field, in: .circle)
                .overlay { Circle().strokeBorder(Theme.fieldEdge) }
            Text(text).font(Theme.font(12.5)).foregroundStyle(Theme.fg)
        }
    }

    private func show() {
        guard !working else { return }
        working = true
        notice = nil
    }

    private func prepareCodes() async {
        defer { working = false }
        do {
            var result = try await model.makeGoogleExport(allowPartial: allowPartial)
            guard !Task.isCancelled, model.isUnlocked else { result.wipe(); return }
            host.bringToFront()
            page = 0
            export = result
        } catch {
            guard !Task.isCancelled, model.isUnlocked else { return }
            host.bringToFront()
            if !(error is CancellationError) { notice = error.localizedDescription }
        }
    }

    private func finish() {
        wipe()
        close()
    }

    /// Best effort, like the rest of AuthBar's secret handling: zero the
    /// payloads in place, then drop them.
    private func wipe() {
        export?.wipe()
        export = nil
    }
}

/// Renders a QR code from raw payload bytes, without going through a `String`.
struct QRCodeImage: View {
    let payload: Data
    @State private var image: CGImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image, !failed {
                ProtectedImage(image: image) { failed = true }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Transfer QR code")
            } else if failed {
                Text("This QR code couldn’t be displayed. Use an encrypted backup instead.")
                    .foregroundStyle(.black)
                    .padding()
            } else {
                Color.clear
            }
        }
        .frame(width: 280, height: 280)
        .padding(14)
        // Phone cameras need dark modules on a light background, whatever the theme.
        .background(.white, in: .rect(cornerRadius: Theme.radius(10)))
        .task(id: payload) {
            image = Self.render(payload)
            failed = image == nil
        }
        .onDisappear { image = nil }
    }

    private static func render(_ payload: Data) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = payload
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        // Scale by a whole number so every module stays sharp.
        let scale = max(1, (560 / output.extent.width).rounded(.down))
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        return CIContext(options: [.cacheIntermediates: false]).createCGImage(scaled, from: scaled.extent)
    }
}
