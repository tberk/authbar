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
        case .googleImport: "Google import"
        case .scanQR: "Scan QR code"
        case .manual: "Setup key"
        case .backup: "Backup file"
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
                .padding(.top, 6)
                .padding(.bottom, 16)
            Group {
                switch mode {
                case .googleImport: GoogleImportView(close: close)
                case .scanQR: SingleQRView(close: close)
                case .manual: ManualEntryView(close: close)
                case .backup: BackupImportView(close: close)
                }
            }
            .id(mode) // fresh state (and camera session) per mode
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(width: 460, height: 600)
        .background(Theme.panel)
        .foregroundStyle(Theme.fg)
        .tint(Theme.accent)
    }
}

/// Content above a right-aligned row of buttons, the layout every add-account step shares.
struct StepLayout<Content: View, Buttons: View>: View {
    @ViewBuilder var content: () -> Content
    @ViewBuilder var buttons: () -> Buttons

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16, content: content)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            HStack(spacing: 8, content: buttons)
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 18)
        }
    }
}

struct NoticeText: View {
    let text: String
    var color = Theme.warn

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle")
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
        .clipShape(.rect(cornerRadius: Theme.radius(12)))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius(12)).strokeBorder(Theme.line) }
        .background(HostWindowReader(host: host))
        .task {
            // The first time, macOS shows its camera permission prompt. Whichever
            // button is clicked, focus goes back to the previously active app and
            // this window drops behind it, so bring it back to the front.
            let willPrompt = AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined
            do { try await scanner.start(onCode: onCode) } catch { self.error = error.localizedDescription }
            if willPrompt, let window = host.window {
                NSApp.activate()
                window.makeKeyAndOrderFront(nil)
                window.orderFrontRegardless()
            }
        }
        .onDisappear { scanner.stop() }
    }
}

/// Holds the window a SwiftUI view is in, without making SwiftUI observe it.
private final class HostWindow {
    weak var window: NSWindow?
}

/// Records the hosting window into `host` once the view is placed in one.
private struct HostWindowReader: NSViewRepresentable {
    let host: HostWindow

    func makeNSView(context: Context) -> NSView { Reader(host: host) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class Reader: NSView {
        let host: HostWindow
        init(host: HostWindow) {
            self.host = host
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            host.window = window
        }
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
                if let notice { NoticeText(text: notice) }
                VStack(alignment: .leading, spacing: 9) {
                    step(1, "On your phone, open **Google Authenticator**")
                    step(2, "Choose **Transfer accounts › Export accounts**")
                    step(3, "Hold each QR code up to the camera")
                }
                .padding(.horizontal, 14)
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
                    Text("Scanned \(session.progressText)").font(Theme.font(13, weight: .semibold).monospacedDigit())
                    Spacer()
                    Text(left == 1 ? "1 QR code to go" : "\(left) QR codes to go").themeNote()
                }
                HStack(spacing: 4) {
                    ForEach(0..<session.batchSize, id: \.self) { index in
                        Capsule()
                            .fill(index < session.scannedCount ? Theme.accent : Theme.tile)
                            .overlay { if index >= session.scannedCount { Capsule().strokeBorder(Theme.line) } }
                            .frame(height: 6)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(session.progressText) QR codes scanned")
            }
        } else {
            Text("Waiting for the first QR code…").font(Theme.font(13, weight: .semibold))
        }
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(Theme.mono(10.5))
                .foregroundStyle(Theme.fg2)
                .frame(width: 18, height: 18)
                .background(Theme.panel, in: .circle)
                .overlay { Circle().strokeBorder(Theme.line) }
            Text(text).font(Theme.font(12.5)).foregroundStyle(Theme.fg2)
        }
    }

    private func handle(_ payload: String) {
        guard !reviewing else { return }
        guard GoogleMigration.isMigrationURI(payload) else {
            notice = payload.lowercased().hasPrefix("otpauth://")
                ? "That’s a single-account code. Use the “\(AddAccountMode.scanQR.title)” tab for it."
                : "That QR code isn’t a Google Authenticator export."
            return
        }
        do {
            let batch = try GoogleMigration.parse(payload)
            switch session.add(batch) {
            case .added:
                notice = nil
                if session.isComplete { reviewing = true }
            case .alreadyScanned:
                if session.batchSize > 1 { notice = "Already scanned that one. Show the next QR code." }
            case .differentExport:
                notice = "That QR code is from a different export. Finish this one first, or close and start again."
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
                ScannerSurface(onCode: handle).frame(height: 320)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Show the setup QR code to the camera").font(Theme.font(13, weight: .semibold))
                    Text("You’ll find it in the website’s two-factor settings, usually under “Authenticator app”.")
                        .themeNote()
                }
                if let notice { NoticeText(text: notice) }
            } buttons: {
                Spacer()
                Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
            }
        }
    }

    private func handle(_ payload: String) {
        guard candidate == nil else { return }
        if GoogleMigration.isMigrationURI(payload) {
            notice = "That’s a Google Authenticator export. Use the “\(AddAccountMode.googleImport.title)” tab for it."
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

    @State private var duplicates: Set<UUID> = []
    @State private var result: AppModel.ImportResult?
    @State private var error: String?

    private var newCount: Int { candidates.count - duplicates.count }

    var body: some View {
        StepLayout {
            Text(result == nil ? "Review accounts" : "Import finished").font(Theme.font(16, weight: .semibold))
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !candidates.isEmpty {
                        group("Found \(candidates.count)", items: candidates) { candidateRow($0) }
                    }
                    if !issues.isEmpty {
                        group("Can’t import \(issues.count)", items: issues) { issueRow($0) }
                    }
                }
                .padding(1) // keeps the group outlines from clipping
            }
            if let error { NoticeText(text: error, color: Theme.danger) }
        } buttons: {
            if let result {
                Text("Added \(result.added)" + (result.skipped > 0 ? ", skipped \(result.skipped) duplicate\(result.skipped == 1 ? "" : "s")" : ""))
                    .font(Theme.font(12.5, weight: .medium))
                    .foregroundStyle(Theme.ok)
                Spacer()
                Button("Done", action: close).buttonStyle(.themeProminent).keyboardShortcut(.defaultAction)
            } else {
                if let onBack { Button("Keep Scanning", action: onBack).buttonStyle(.theme) }
                Spacer()
                Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
                Button(newCount == 1 ? "Add Account" : "Add \(newCount) Accounts", action: save)
                    .buttonStyle(.themeProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(newCount == 0)
            }
        }
        .onAppear { duplicates = model.existingDuplicates(among: candidates) }
    }

    private func group<Item: Identifiable>(_ title: String, items: [Item],
                                           @ViewBuilder row: @escaping (Item) -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title).padding(.horizontal, 2)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { ThemeDivider() }
                    row(item)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 48)
                }
            }
            .themeGroup()
        }
    }

    private func candidateRow(_ c: ImportCandidate) -> some View {
        let isDuplicate = duplicates.contains(c.id)
        return HStack(spacing: 10) {
            MonogramTile(title: c.issuer.isEmpty ? c.name : c.issuer)
            VStack(alignment: .leading, spacing: 1) {
                Text(c.issuer.isEmpty ? c.name : c.issuer).font(Theme.font(13, weight: .semibold))
                if !c.issuer.isEmpty { Text(c.name).font(Theme.font(11.5)).foregroundStyle(Theme.fg3) }
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            if isDuplicate {
                Text("Already added – will skip").themeNote()
            } else if c.parameters != .standard {
                Text("\(c.parameters.algorithm.displayName) · \(c.parameters.digits) digits · \(c.parameters.period)s")
                    .themeNote()
            }
        }
        .opacity(isDuplicate ? 0.6 : 1)
    }

    private func issueRow(_ issue: ImportIssue) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(Theme.font(13))
                .foregroundStyle(Theme.warn)
                .frame(width: 30, height: 30)
                .background(Theme.warnSoft, in: .rect(cornerRadius: Theme.radius(9)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(issue.label).font(Theme.font(13, weight: .semibold)).lineLimit(1)
                Text(issue.reason).themeNote()
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
    }

    private func save() {
        do {
            result = try model.importAccounts(candidates)
        } catch {
            self.error = error.localizedDescription
        }
    }
}

// MARK: - AuthBar backup file

struct BackupImportView: View {
    let close: () -> Void

    /// A hostile or wrong file shouldn't be read into memory whole.
    private static let maxFileSize = 4 * 1024 * 1024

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
                VStack(alignment: .leading, spacing: 4) {
                    Text("Restore an AuthBar backup").font(Theme.font(13, weight: .semibold))
                    Text("Choose a .\(Backup.fileExtension) file you exported from AuthBar, then enter its passphrase. Accounts you already have are skipped.")
                        .themeNote()
                }
                HStack(spacing: 10) {
                    Image(systemName: file == nil ? "doc" : "doc.badge.lock")
                        .font(Theme.font(15))
                        .foregroundStyle(file == nil ? Theme.fg3 : Theme.accent)
                        .frame(width: 30, height: 30)
                        .accessibilityHidden(true)
                    Text(file?.name ?? "No file chosen")
                        .font(Theme.font(13, weight: file == nil ? .regular : .semibold))
                        .foregroundStyle(file == nil ? Theme.fg3 : Theme.fg)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 8)
                    Button(file == nil ? "Choose File…" : "Change…", action: chooseFile).buttonStyle(.theme)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 52)
                .themeGroup()
                if file != nil {
                    LabeledField(label: "Passphrase") {
                        SecureField("Passphrase", text: $passphrase,
                                    prompt: Text("The passphrase you set when exporting").foregroundStyle(Theme.fg3))
                            .onSubmit(decrypt)
                    }
                }
                if let notice { NoticeText(text: notice, color: Theme.danger) }
            } buttons: {
                Spacer()
                Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
                Button(decrypting ? "Opening…" : "Open Backup", action: decrypt)
                    .buttonStyle(.themeProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(file == nil || passphrase.isEmpty || decrypting)
            }
            .onDisappear { passphrase = "" }
        }
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.authBarBackup]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Choose an AuthBar backup"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= Self.maxFileSize else { throw Backup.Error.notABackup }
            let data = try Data(contentsOf: url)
            try Backup.validateHeader(data)
            file = (url.lastPathComponent, data)
            notice = nil
        } catch {
            file = nil
            notice = error.localizedDescription
        }
    }

    private func decrypt() {
        guard let data = file?.data, !passphrase.isEmpty, !decrypting else { return }
        decrypting = true
        let passphrase = passphrase
        Task {
            defer { decrypting = false }
            do {
                result = try await Task.detached(priority: .userInitiated) {
                    try Backup.decrypt(data, passphrase: passphrase)
                }.value
                self.passphrase = ""
                notice = nil
            } catch {
                notice = error.localizedDescription
            }
        }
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
    @State private var error: String?

    var body: some View {
        StepLayout {
            LabeledField(label: "Issuer") {
                TextField("Issuer", text: $issuer, prompt: Text("e.g. GitHub").foregroundStyle(Theme.fg3))
            }
            LabeledField(label: "Account name") {
                TextField("Account name", text: $name, prompt: Text(verbatim: "e.g. you@example.com").foregroundStyle(Theme.fg3))
            }
            LabeledField(label: "Secret key", note: "The Base32 setup key the website shows next to its QR code.") {
                // SecureField: no autocorrect, text services or screen display of the key.
                SecureField("Secret key", text: $secret, prompt: Text("Base32 setup key").foregroundStyle(Theme.fg3))
            }
            VStack(spacing: 0) {
                optionRow("Algorithm") {
                    SegmentedControl(selection: $parameters.algorithm,
                                     options: OTPAlgorithm.allCases.map { ($0, $0.displayName) }, tone: .accent)
                        .frame(width: 232)
                        .accessibilityLabel("Algorithm")
                }
                ThemeDivider()
                optionRow("Digits") {
                    SegmentedControl(selection: $parameters.digits,
                                     options: OTPParameters.allowedDigits.map { ($0, "\($0)") }, tone: .accent)
                        .frame(width: 108)
                        .accessibilityLabel("Digits")
                }
                ThemeDivider()
                optionRow("Period") {
                    Text("\(parameters.period) seconds")
                        .font(Theme.font(13).monospacedDigit())
                        .foregroundStyle(Theme.fg2)
                    Stepper("Period", value: $parameters.period, in: OTPParameters.allowedPeriods, step: 5)
                        .labelsHidden()
                }
            }
            .themeGroup()
            if let error { NoticeText(text: error, color: Theme.danger) }
        } buttons: {
            Spacer()
            Button("Cancel", action: close).buttonStyle(.theme).keyboardShortcut(.cancelAction)
            Button("Add Account", action: save)
                .buttonStyle(.themeProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(secret.isEmpty || (issuer.isEmpty && name.isEmpty))
        }
        .onDisappear { secret = "" }
    }

    private func optionRow(_ label: String, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 8) {
            Text(label).font(Theme.font(12, weight: .semibold))
            Spacer()
            control()
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
    }

    private func save() {
        do {
            let bytes = try Base32.decode(secret)
            let candidate = ImportCandidate(issuer: issuer, name: name, parameters: parameters, secret: bytes)
            let result = try model.importAccounts([candidate])
            secret = ""
            if result.added == 0 {
                error = "This account is already in AuthBar."
            } else {
                close()
            }
        } catch is Base32.Error {
            error = "The secret key isn’t valid. It should contain only letters A–Z and digits 2–7."
        } catch {
            self.error = error.localizedDescription
        }
    }
}
