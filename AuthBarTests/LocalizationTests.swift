import AuthBarCore
import Foundation
import Testing
@testable import AuthBar

struct LocalizationTests {
    /// The English strings, whatever language the Mac running the tests uses.
    private static func english() throws -> Bundle {
        try #require(Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
    }

    /// Counts pick their form from the catalog, not from code.
    @Test func englishPluralsComeFromTheCatalog() throws {
        let en = try Self.english()
        #expect(String(localized: "\(1) matches", bundle: en) == "1 match")
        #expect(String(localized: "\(4) matches", bundle: en) == "4 matches")
        #expect(String(localized: "\(1) QR codes to go", bundle: en) == "1 QR code to go")
        #expect(String(localized: "Add \(1) Accounts", bundle: en) == "Add Account")
        #expect(String(localized: "Add \(3) Accounts", bundle: en) == "Add 3 Accounts")
        #expect(String(localized: "\(1) seconds left", bundle: en) == "1 second left")
        #expect(String(localized: "Added \(3), skipped \(1) duplicates", bundle: en) == "Added 3, skipped 1 duplicate")
        #expect(String(localized: "Added \(1), skipped \(2) duplicates", bundle: en) == "Added 1, skipped 2 duplicates")
    }

    /// AuthBarCore's errors carry no text. Without the app's wording, a view
    /// would show the system's "The operation couldn’t be completed".
    @Test func everyCoreErrorHasItsOwnMessage() {
        let errors: [any Error] = [
            Backup.Error.notABackup, Backup.Error.unsupportedVersion(2), Backup.Error.wrongPassphraseOrDamaged,
            Backup.Error.invalidContents, Backup.Error.passphraseTooShort, Backup.Error.keyDerivationFailed,
            GoogleMigration.Error.notMigrationURI, GoogleMigration.Error.invalidPayload,
            OTPAuthURI.Error.notOTPAuth, OTPAuthURI.Error.unsupportedType("hotp"),
            OTPAuthURI.Error.unsupportedType("steam"), OTPAuthURI.Error.missingSecret,
            OTPAuthURI.Error.invalidSecret, OTPAuthURI.Error.unsupportedAlgorithm("MD5"),
            OTPAuthURI.Error.invalidDigits, OTPAuthURI.Error.invalidPeriod,
        ]
        let messages = errors.map(\.localizedDescription)
        for (error, message) in zip(errors, messages) {
            #expect(error is LocalizedError, "\(error)")
            #expect(!message.isEmpty && !message.contains("AuthBarCore"), "\(error): \(message)")
        }
        #expect(Set(messages).count == messages.count)
        // What the user typed or scanned is quoted back.
        #expect(OTPAuthURI.Error.unsupportedType("steam").localizedDescription.contains("steam"))
        #expect(OTPAuthURI.Error.unsupportedAlgorithm("MD5").localizedDescription.contains("MD5"))
        #expect(OTPAuthURI.Error.unsupportedType("HOTP").localizedDescription == ImportIssue.Reason.counterBased.message)
    }

    @Test func everyImportIssueHasItsOwnMessage() {
        let reasons: [ImportIssue.Reason] = [
            .counterBased, .unknownType, .md5Algorithm, .unknownAlgorithm, .unsupportedDigits,
            .unsupportedDigitsOrPeriod, .missingSecret, .periodNotExportable(seconds: 60),
        ]
        let messages = reasons.map(\.message)
        #expect(messages.allSatisfy { !$0.isEmpty })
        #expect(Set(messages).count == messages.count)
        #expect(ImportIssue.Reason.periodNotExportable(seconds: 60).message.contains("60"))
    }

    @Test func namesAnEntryThatHasNoLabel() {
        #expect(ImportIssue(label: "Bank (me)", reason: .missingSecret).displayLabel == "Bank (me)")
        #expect(!ImportIssue(label: "", reason: .missingSecret).displayLabel.isEmpty)
    }
}
