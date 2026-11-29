import AuthBarCore
import SwiftUI

enum AddAccountMode: String, CaseIterable, Identifiable {
    case googleImport, scanQR, manual
    var id: String { rawValue }
    var title: String {
        switch self {
        case .googleImport: "Google Authenticator"
        case .scanQR: "Setup QR Code"
        case .manual: "Setup Key"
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
            Picker("", selection: $mode) {
                ForEach(AddAccountMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(16)
            Divider()
            Group {
                switch mode {
                case .googleImport: GoogleImportView(close: close)
                case .scanQR: SingleQRView(close: close)
                case .manual: ManualEntryView(close: close)
                }
            }
            .id(mode) // fresh state (and camera session) per mode
        }
        .frame(width: 460, height: 560)
    }
}

// MARK: - Scanner surface shared by both QR modes

struct ScannerSurface: View {
    let onCode: @MainActor @Sendable (String) -> Void
    @State private var scanner = QRScanner()
    @State private var error: String?

    var body: some View {
        ZStack {
            Color.black
            CameraPreview(session: scanner.session)
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.white.opacity(0.8), style: StrokeStyle(lineWidth: 2, dash: [10, 6]))
                .padding(40)
            if let error {
                VStack(spacing: 8) {
                    Image(systemName: "video.slash").font(.largeTitle)
                    Text(error).multilineTextAlignment(.center)
                }
                .foregroundStyle(.white)
                .padding()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .task {
            do { try await scanner.start(onCode: onCode) } catch { self.error = error.localizedDescription }
        }
        .onDisappear { scanner.stop() }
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
        VStack(alignment: .leading, spacing: 12) {
            if reviewing {
                ImportPreview(candidates: session.candidates, issues: session.issues,
                              onBack: session.isComplete ? nil : { reviewing = false }, close: close)
            } else {
                Text("On your phone, open Google Authenticator › Transfer accounts › Export accounts, then hold each QR code up to the camera.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ScannerSurface(onCode: handle)
                HStack {
                    if session.hasStarted {
                        ProgressView(value: Double(session.scannedCount), total: Double(session.batchSize))
                            .frame(width: 120)
                        Text("Scanned \(session.progressText)").monospacedDigit()
                    } else {
                        Text("Waiting for the first QR code…").foregroundStyle(.secondary)
                    }
                    Spacer()
                    if session.hasStarted && !session.isComplete {
                        Button("Review Now") { reviewing = true }
                    }
                }
                if let notice {
                    Text(notice).font(.caption).foregroundStyle(.orange)
                }
            }
        }
        .padding(16)
    }

    private func handle(_ payload: String) {
        guard !reviewing else { return }
        guard GoogleMigration.isMigrationURI(payload) else {
            notice = payload.lowercased().hasPrefix("otpauth://")
                ? "That’s a single-account code. Use the “Setup QR Code” tab for it."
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
        VStack(alignment: .leading, spacing: 12) {
            if let candidate {
                ImportPreview(candidates: [candidate], issues: [], onBack: { self.candidate = nil }, close: close)
            } else {
                Text("Show the setup QR code from the website’s two-factor settings to the camera.")
                    .font(.callout).foregroundStyle(.secondary)
                ScannerSurface(onCode: handle)
                if let notice {
                    Text(notice).font(.caption).foregroundStyle(.orange)
                }
            }
        }
        .padding(16)
    }

    private func handle(_ payload: String) {
        guard candidate == nil else { return }
        if GoogleMigration.isMigrationURI(payload) {
            notice = "That’s a Google Authenticator export. Use the “Google Authenticator” tab for it."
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
        VStack(alignment: .leading, spacing: 12) {
            Text(result == nil ? "Review accounts" : "Import finished").font(.headline)
            List {
                if !candidates.isEmpty {
                    Section("Found \(candidates.count)") {
                        ForEach(candidates) { c in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(c.issuer.isEmpty ? c.name : c.issuer).fontWeight(.medium)
                                    if !c.issuer.isEmpty { Text(c.name).font(.caption).foregroundStyle(.secondary) }
                                }
                                Spacer()
                                if duplicates.contains(c.id) {
                                    Text("Already added – will skip").font(.caption).foregroundStyle(.secondary)
                                } else if c.parameters != .standard {
                                    Text("\(c.parameters.algorithm.displayName) · \(c.parameters.digits) digits · \(c.parameters.period)s")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                if !issues.isEmpty {
                    Section("Can’t import \(issues.count)") {
                        ForEach(issues) { issue in
                            Label {
                                VStack(alignment: .leading) {
                                    Text(issue.label).fontWeight(.medium)
                                    Text(issue.reason).font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                            }
                        }
                    }
                }
            }
            .listStyle(.inset)

            if let error { Text(error).font(.caption).foregroundStyle(.red) }

            HStack {
                if let result {
                    Text("Added \(result.added)" + (result.skipped > 0 ? ", skipped \(result.skipped) duplicate\(result.skipped == 1 ? "" : "s")" : ""))
                    Spacer()
                    Button("Done", action: close).keyboardShortcut(.defaultAction)
                } else {
                    if let onBack { Button("Keep Scanning", action: onBack) }
                    Spacer()
                    Button("Cancel", action: close).keyboardShortcut(.cancelAction)
                    Button(newCount == 1 ? "Add Account" : "Add \(newCount) Accounts", action: save)
                        .keyboardShortcut(.defaultAction)
                        .disabled(newCount == 0)
                }
            }
        }
        .onAppear { duplicates = model.existingDuplicates(among: candidates) }
    }

    private func save() {
        do {
            result = try model.importAccounts(candidates)
        } catch {
            self.error = error.localizedDescription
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
    @State private var showAdvanced = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            Form {
                TextField("Issuer", text: $issuer, prompt: Text("e.g. GitHub"))
                TextField("Account name", text: $name, prompt: Text("e.g. you@example.com"))
                // SecureField: no autocorrect, text services or screen display of the key.
                SecureField("Secret key", text: $secret, prompt: Text("Base32 setup key"))
                DisclosureGroup("Advanced", isExpanded: $showAdvanced) {
                    Picker("Algorithm", selection: $parameters.algorithm) {
                        ForEach(OTPAlgorithm.allCases) { Text($0.displayName).tag($0) }
                    }
                    Picker("Digits", selection: $parameters.digits) {
                        ForEach(OTPParameters.allowedDigits, id: \.self) { Text("\($0)").tag($0) }
                    }
                    Stepper(value: $parameters.period, in: OTPParameters.allowedPeriods, step: 5) {
                        LabeledContent("Period", value: "\(parameters.period) seconds")
                    }
                }
                if let error {
                    Text(error).foregroundStyle(.red).font(.caption)
                }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Cancel", action: close).keyboardShortcut(.cancelAction)
                Button("Add Account", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(secret.isEmpty || (issuer.isEmpty && name.isEmpty))
            }
            .padding(16)
        }
        .onDisappear { secret = "" }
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
