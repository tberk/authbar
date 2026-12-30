import AppKit
import AVFoundation
import AuthBarCore
import SwiftUI
import UniformTypeIdentifiers

enum AddAccountMode: String, CaseIterable, Identifiable {
    case googleImport, scanQR, manual, backup
    var id: String { rawValue }
    var title: String {
        switch self {
        case .googleImport: String(localized: "Google import", comment: "Tab of the Add Account window.")
        case .scanQR: String(localized: "Scan QR code", comment: "Tab of the Add Account window.")
        case .manual: String(localized: "Setup key", comment: "Tab of the Add Account window.")
        case .backup: String(localized: "Backup file", comment: "Tab of the Add Account and Export windows.")
        }
    }
}

struct AddAccountView: View {
    @State var mode: AddAccountMode
    let close: () -> Void

    init(initialMode: AddAccountMode, close: @escaping () -> Void) {
        _mode = State(initialValue: initialMode)
        self.close = close
    }

    var body: some View {
        VStack(spacing: 0) {
            SegmentedControl(selection: $mode, options: AddAccountMode.allCases.map { ($0, $0.title) })
                .accessibilityLabel("How to add")
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 12)
            Group {
                switch mode {
                case .googleImport: GoogleImportView(close: close)
                case .scanQR: SingleQRView(close: close)
                case .manual: ManualEntryView(close: close)
                case .backup: BackupImportView(close: close)
                }
            }
            .id(mode) // fresh state (and camera session) per mode
        }
        .frame(width: 480)
        .fitsWindow()
        .background(Theme.window)
        .foregroundStyle(Theme.fg)
        .tint(Theme.accent)
    }
}

/// Content above a right-aligned row of buttons, the layout every add-account step shares.
/// On a display too short for both, the content scrolls and the buttons stay in view.
struct StepLayout<Content: View, Buttons: View>: View {
    @ViewBuilder var content: () -> Content
    @ViewBuilder var buttons: () -> Buttons

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16, content: content)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 4) // keeps card shadows from clipping
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            HStack(spacing: 8, content: buttons)
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 20)
        }
    }
}

struct NoticeText: View {
    private let text: Text
    private let color: Color

    init(_ text: LocalizedStringResource, color: Color = Theme.warn) {
        self.text = Text(text)
        self.color = color
    }

    /// For text that is already in the user's language, such as an error's description.
    init(verbatim text: String, color: Color = Theme.warn) {
        self.text = Text(verbatim: text)
        self.color = color
    }

    var body: some View {
        Label { text } icon: { Image(systemName: "exclamationmark.triangle") }
            .font(Theme.font(12, weight: .medium))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Scanner surface shared by both QR modes

struct ScannerSurface: View {
    let onCode: @MainActor @Sendable (String) -> Void
    @State private var scanner = QRScanner()
    @State private var error: String?
    @State private var host = HostWindow()

    var body: some View {
        ZStack {
            Theme.camera
            CameraPreview(session: scanner.session)
            if let error {
                VStack(spacing: 8) {
                    Image(systemName: "video.slash").font(Theme.font(28))
                    Text(error).font(Theme.font(12.5)).multilineTextAlignment(.center)
                }
                .foregroundStyle(.white)
                .padding()
            } else {
                ViewfinderCorners()
                    .stroke(Theme.viewfinder, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .frame(width: 150, height: 150)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if error == nil {
                HStack(spacing: 6) {
                    Circle().fill(Color(red: 0.34, green: 0.84, blue: 0.63)).frame(width: 6, height: 6)
                    Text("Looking for a QR code")
                }
                .font(Theme.font(11.5, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .frame(height: 24)
                .background(.black.opacity(0.45), in: .capsule)
                .padding(12)
            }
        }
        .clipShape(.rect(cornerRadius: Theme.radius(10)))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius(10)).strokeBorder(Theme.line) }
        .hostWindow(host)
        .task {
            // The first time, macOS shows its camera permission prompt. Whichever
            // button is clicked, focus goes back to the previously active app and
            // this window drops behind it, so bring it back to the front.
            let willPrompt = AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined
            do {
                try await scanner.start(onCode: onCode)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                self.error = error.localizedDescription
            }
            if willPrompt, !Task.isCancelled { host.bringToFront() }
        }
        .onDisappear { scanner.stop() }
    }
}

/// Four rounded corner brackets marking where to hold the QR code.
private struct ViewfinderCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let arm: CGFloat = 20, radius: CGFloat = 12
        var path = Path()
        // (corner, direction towards the inside along x, along y)
        let corners: [(CGPoint, CGFloat, CGFloat)] = [
            (CGPoint(x: rect.minX, y: rect.minY), 1, 1), (CGPoint(x: rect.maxX, y: rect.minY), -1, 1),
            (CGPoint(x: rect.maxX, y: rect.maxY), -1, -1), (CGPoint(x: rect.minX, y: rect.maxY), 1, -1),
        ]
        for (corner, dx, dy) in corners {
            path.move(to: CGPoint(x: corner.x, y: corner.y + dy * (radius + arm)))
            path.addLine(to: CGPoint(x: corner.x, y: corner.y + dy * radius))
            path.addQuadCurve(to: CGPoint(x: corner.x + dx * radius, y: corner.y), control: corner)
            path.addLine(to: CGPoint(x: corner.x + dx * (radius + arm), y: corner.y))
        }
        return path
    }
}

// MARK: - Google Authenticator export

struct GoogleImportView: View {
    @Environment(AppModel.self) private var model
    let close: () -> Void

    @State private var session = MigrationSession()
    @State private var reviewing = false
    @State private var notice: String?

    var body: some View {
        if reviewing {
            ImportPreview(candidates: session.candidates, issues: session.issues,
                          onBack: session.isComplete ? nil : { reviewing = false }, close: close)
        } else {
            StepLayout {
                ScannerSurface(onCode: handle).frame(height: 250)
                progress
                if let notice { NoticeText(verbatim: notice) }
                VStack(alignment: .leading, spacing: 9) {
                    step(1, "On your phone, open **Google Authenticator**")
                    step(2, "Choose **Transfer accounts › Export accounts**")
                    step(3, "Hold each QR code up to the camera")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .themeGroup()
            } buttons: {
                Spacer()
                Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
                Button("Review Now") { reviewing = true }
                    .buttonStyle(.themeProminent)
                    .disabled(!session.hasStarted || session.isComplete)
            }
        }
    }

    @ViewBuilder private var progress: some View {
        if session.hasStarted {
            let left = session.batchSize - session.scannedCount
            VStack(spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Scanned \(session.scannedCount) of \(session.batchSize)").font(Theme.font(13, weight: .semibold).monospacedDigit())
                    Spacer()
                    Text("\(left) QR codes to go").themeNote()
                }
                HStack(spacing: 4) {
                    ForEach(0..<session.batchSize, id: \.self) { index in
                        Capsule()
                            .fill(index < session.scannedCount ? Theme.accent : Theme.field)
                            .overlay { if index >= session.scannedCount { Capsule().strokeBorder(Theme.fieldEdge) } }
                            .frame(height: 6)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(session.scannedCount) of \(session.batchSize) QR codes scanned")
            }
        } else {
            Text("Waiting for the first QR code…").font(Theme.font(13, weight: .semibold))
        }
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

    private func handle(_ payload: String) {
        guard !reviewing else { return }
        guard GoogleMigration.isMigrationURI(payload) else {
            notice = payload.lowercased().hasPrefix("otpauth://")
                ? String(localized: "That’s a single-account code. Use the “\(AddAccountMode.scanQR.title)” tab for it.")
                : String(localized: "That QR code isn’t a Google Authenticator export.")
            return
        }
        do {
            let batch = try GoogleMigration.parse(payload)
            switch session.add(batch) {
            case .added:
                notice = nil
                if session.isComplete { reviewing = true }
            case .alreadyScanned:
                if session.batchSize > 1 { notice = String(localized: "Already scanned that one. Show the next QR code.") }
            case .differentExport:
                notice = String(localized: "That QR code is from a different export. Finish this one first, or close and start again.")
            }
        } catch {
            notice = error.localizedDescription
        }
    }
}

// MARK: - Single otpauth:// code

struct SingleQRView: View {
    let close: () -> Void
    @State private var candidate: ImportCandidate?
    @State private var notice: String?

    var body: some View {
        if let candidate {
            ImportPreview(candidates: [candidate], issues: [], onBack: { self.candidate = nil }, close: close)
        } else {
            StepLayout {
                ScannerSurface(onCode: handle).frame(height: 300)
                StepHeading(title: "Show the setup QR code to the camera",
                            detail: "You’ll find it in the website’s two-factor settings, usually under “Authenticator app”.")
                if let notice { NoticeText(verbatim: notice) }
            } buttons: {
                Spacer()
                Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
            }
        }
    }

    private func handle(_ payload: String) {
        guard candidate == nil else { return }
        if GoogleMigration.isMigrationURI(payload) {
            notice = String(localized: "That’s a Google Authenticator export. Use the “\(AddAccountMode.googleImport.title)” tab for it.")
            return
        }
        do {
            candidate = try OTPAuthURI.parse(payload)
            notice = nil
        } catch {
            notice = error.localizedDescription
        }
    }
}

// MARK: - Preview before saving

struct ImportPreview: View {
    @Environment(AppModel.self) private var model
    let candidates: [ImportCandidate]
    let issues: [ImportIssue]
    let onBack: (() -> Void)?
    let close: () -> Void

    // nil means verification hasn't succeeded. An empty set means all are new.
    @State private var duplicates: Set<UUID>?
    @State private var checking = true
    @State private var saving = false
    @State private var result: AppModel.ImportResult?
    @State private var error: String?

    var body: some View {
        StepLayout {
            StepHeading(title: result == nil ? "Review accounts" : "Import finished")
            HeightLimit(maxHeight: 400) { // a long list scrolls
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !candidates.isEmpty {
                            group(duplicates?.isEmpty == true ? "\(candidates.count) ready to add" : "Found \(candidates.count)",
                                  items: candidates) { candidateRow($0) }
                        }
                        if !issues.isEmpty {
                            group("\(issues.count) can’t be imported", items: issues) { issueRow($0) }
                        }
                    }
                    .padding(1) // keeps the group outlines from clipping
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            if let error { NoticeText(verbatim: error, color: Theme.danger) }
        } buttons: {
            if let result {
                Text(result.skipped > 0 ? "Added \(result.added), skipped \(result.skipped) duplicates" : "Added \(result.added)")
                    .font(Theme.font(12.5, weight: .medium))
                    .foregroundStyle(Theme.ok)
                Spacer()
                Button("Done", action: close).buttonStyle(.themeProminent).keyboardShortcut(.defaultAction)
            } else {
                if let onBack { Button("Keep Scanning", action: onBack).buttonStyle(.theme).disabled(saving) }
                if checking || saving { ProgressView().controlSize(.small) }
                Spacer()
                Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
                if let duplicates {
                    let newCount = candidates.count - duplicates.count
                    Button("Add \(newCount) Accounts") { saving = true }
                        .buttonStyle(.themeProminent)
                        .keyboardShortcut(.defaultAction)
                        .disabled(newCount == 0 || checking || saving)
                } else if !checking && !saving {
                    Button("Retry") { checking = true }
                        .buttonStyle(.themeProminent)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .task(id: checking) {
            guard checking else { return }
            defer { checking = false }
            error = nil
            await checkDuplicates()
        }
        .task(id: saving) { if saving { await save() } }
    }

    private func group<Item: Identifiable>(_ title: LocalizedStringResource, items: [Item],
                                           @ViewBuilder row: @escaping (Item) -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(title).padding(.horizontal, 4)
            LazyVStack(spacing: 0) {
                ForEach(items) { item in
                    if item.id != items.first?.id { ThemeDivider() }
                    row(item)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 48)
                }
            }
            .themeGroup()
        }
    }

    private func candidateRow(_ c: ImportCandidate) -> some View {
        let isDuplicate = duplicates?.contains(c.id) == true
        return HStack(spacing: 10) {
            MonogramTile(title: c.issuer.isEmpty ? c.name : c.issuer, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(c.issuer.isEmpty ? c.name : c.issuer).font(Theme.font(13, weight: .semibold))
                if !c.issuer.isEmpty { Text(c.name).font(Theme.font(11.5)).foregroundStyle(Theme.fg2) }
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            if isDuplicate {
                Text("Already added – will skip").themeNote()
            } else {
                if c.parameters != .standard {
                    Text("\(c.parameters.algorithm.displayName) · \(c.parameters.digits) digits · \(c.parameters.period)s",
                         comment: "An account’s unusual settings, such as “SHA-256 · 8 digits · 60s”: the algorithm, the code length, and the seconds each code lasts.")
                        .themeNote()
                }
                if duplicates != nil {
                    Image(systemName: "checkmark")
                        .font(Theme.font(12, weight: .bold))
                        .foregroundStyle(Theme.accentText)
                        .accessibilityLabel("Ready")
                }
            }
        }
        .opacity(isDuplicate ? 0.6 : 1)
    }

    private func issueRow(_ issue: ImportIssue) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(Theme.font(13, weight: .medium))
                .foregroundStyle(Theme.warn)
                .frame(width: 28, height: 28)
                .background(Theme.warnSoft, in: .rect(cornerRadius: Theme.radius(8)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(issue.displayLabel).font(Theme.font(13, weight: .semibold)).lineLimit(1)
                Text(issue.reason.message).themeNote()
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
    }

    private func checkDuplicates() async {
        duplicates = nil
        do {
            let ids = try await model.existingDuplicates(among: candidates)
            if !Task.isCancelled { duplicates = ids }
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    private func save() async {
        defer { saving = false }
        do {
            let saved = try await model.importAccounts(candidates)
            guard !Task.isCancelled else { return }
            result = saved
            error = nil
        } catch {
            guard !Task.isCancelled else { return }
            self.error = error.localizedDescription
            // Don't immediately prompt again if the user declined authentication.
            if case KeychainError.authorizationRequired = error {
                duplicates = nil
            } else {
                // Accounts saved before the failure now count as already added.
                await checkDuplicates()
            }
        }
    }
}

// MARK: - AuthBar backup file

struct BackupImportView: View {
    let close: () -> Void

    @State private var file: (name: String, data: Data)?
    @State private var passphrase = ""
    @State private var decrypting = false
    @State private var result: (candidates: [ImportCandidate], issues: [ImportIssue])?
    @State private var notice: String?

    var body: some View {
        if let result {
            ImportPreview(candidates: result.candidates, issues: result.issues, onBack: nil, close: close)
        } else {
            StepLayout {
                StepHeading(title: "Restore an AuthBar backup",
                            detail: "Choose a .authbar file you exported from AuthBar, then enter its passphrase. Accounts you already have are skipped.")
                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Image(systemName: file == nil ? "doc" : "doc.badge.lock")
                            .font(Theme.font(15))
                            .foregroundStyle(file == nil ? Theme.fg2 : Theme.accentText)
                            .frame(width: 28, height: 28)
                            .accessibilityHidden(true)
                        (file.map { Text(verbatim: $0.name) } ?? Text("No file chosen"))
                            .font(Theme.font(13, weight: file == nil ? .regular : .semibold))
                            .foregroundStyle(file == nil ? Theme.fg2 : Theme.fg)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 8)
                        Button(file == nil ? "Choose File…" : "Change…", action: chooseFile).buttonStyle(.themeRow)
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 52)
                    if file != nil {
                        ThemeDivider()
                        FieldRow(label: "Passphrase", text: $passphrase,
                                 placeholder: String(localized: "The one you set when exporting"),
                                 isSecure: true, onSubmit: decrypt)
                    }
                }
                .themeGroup()
                .disabled(decrypting)
                if let notice { NoticeText(verbatim: notice, color: Theme.danger) }
            } buttons: {
                Spacer()
                Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
                Button(decrypting ? "Opening…" : "Open Backup", action: decrypt)
                    .buttonStyle(.themeProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(file == nil || passphrase.isEmpty || decrypting)
            }
            .task(id: decrypting) { if decrypting { await openBackup() } }
            .onDisappear { passphrase = "" }
        }
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.authBarBackup]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = String(localized: "Choose an AuthBar backup")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Self.readBackup(at: url)
            file = (url.lastPathComponent, data)
            notice = nil
        } catch {
            file = nil
            notice = error.localizedDescription
        }
    }

    static func readBackup(at url: URL) throws -> Data {
        // The same URL can be selected again after the user replaces a backup.
        var url = url
        url.removeAllCachedResourceValues()
        let properties = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard properties.isRegularFile == true, let size = properties.fileSize else { throw Backup.Error.notABackup }
        guard size <= Backup.maxFileSize else { throw Backup.Error.tooLarge }
        // Bound the read too, in case the file grew after the size check.
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: Backup.maxFileSize + 1) ?? Data()
        try Backup.validateHeader(data)
        return data
    }

    private func decrypt() {
        guard file != nil, !passphrase.isEmpty, !decrypting else { return }
        decrypting = true
    }

    private func openBackup() async {
        defer { decrypting = false }
        guard let data = file?.data else { return }
        do {
            let opened = try await Self.decrypt(data, passphrase: passphrase)
            guard !Task.isCancelled else {
                opened.candidates.forEach { $0.secret.wipe() }
                return
            }
            result = opened
            passphrase = ""
            notice = nil
        } catch {
            if !Task.isCancelled { notice = error.localizedDescription }
        }
    }

    @concurrent
    private static func decrypt(_ data: Data, passphrase: String) async throws
        -> (candidates: [ImportCandidate], issues: [ImportIssue]) {
        try Task.checkCancellation()
        return try Backup.decrypt(data, passphrase: passphrase)
    }
}

// MARK: - Manual entry

struct ManualEntryView: View {
    @Environment(AppModel.self) private var model
    let close: () -> Void

    @State private var issuer = ""
    @State private var name = ""
    @State private var secret = ""
    @State private var parameters = OTPParameters.standard
    @State private var saving = false
    @State private var error: String?

    var body: some View {
        StepLayout {
            StepHeading(title: "Enter a setup key",
                        detail: "The key is the text a service shows next to its QR code, sometimes called a secret key.")
            VStack(spacing: 0) {
                FieldRow(label: "Service", text: $issuer, placeholder: "GitHub")
                ThemeDivider()
                FieldRow(label: "Account", text: $name, placeholder: "alex@example.com")
                ThemeDivider()
                // The placeholders are examples that read the same in every language.
                // Secure: no autocorrect, text services or screen display of the key.
                FieldRow(label: "Setup key", text: $secret, placeholder: "JBSW Y3DP EHPK 3PXP", isSecure: true, isMono: true)
            }
            .themeGroup()
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel("Advanced").padding(.horizontal, 4)
                VStack(spacing: 0) {
                    FormRow(label: "Algorithm") {
                        SegmentedControl(selection: $parameters.algorithm,
                                         options: OTPAlgorithm.allCases.map { ($0, $0.displayName) }, compact: true)
                            .accessibilityLabel("Algorithm")
                    }
                    ThemeDivider()
                    FormRow(label: "Digits") {
                        SegmentedControl(selection: $parameters.digits,
                                         options: OTPParameters.allowedDigits.map { ($0, "\($0)") }, compact: true)
                            .accessibilityLabel("Digits")
                    }
                    ThemeDivider()
                    FormRow(label: "Period") {
                        Text("\(parameters.period) seconds", comment: "How long each code lasts, from 15 to 120 seconds.")
                            .font(Theme.font(13).monospacedDigit())
                            .foregroundStyle(Theme.fg2)
                        Stepper("Period", value: $parameters.period, in: OTPParameters.allowedPeriods, step: 5)
                            .labelsHidden()
                    }
                }
                .themeGroup()
                Text("Most services use SHA-1, 6 digits and 30 seconds. Change these only if the service says so.")
                    .themeNote()
                    .padding(.horizontal, 4)
            }
            if let error { NoticeText(verbatim: error, color: Theme.danger) }
        } buttons: {
            Spacer()
            Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
            Button("Add Account") { saving = true }
                .buttonStyle(.themeProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(secret.isEmpty || (issuer.isEmpty && name.isEmpty))
        }
        .disabled(saving)
        .task(id: saving) { if saving { await save() } }
        .onDisappear { secret = "" }
    }

    private func save() async {
        defer { saving = false }
        do {
            let bytes = try Base32.decode(secret)
            let candidate = ImportCandidate(issuer: issuer, name: name, parameters: parameters, secret: bytes)
            let result = try await model.importAccounts([candidate])
            guard !Task.isCancelled else { return }
            secret = ""
            if result.added == 0 {
                error = String(localized: "This account is already in AuthBar.")
            } else {
                close()
            }
        } catch is Base32.Error {
            error = String(localized: "The setup key isn’t valid. It should contain only letters A–Z and digits 2–7.")
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }
}
