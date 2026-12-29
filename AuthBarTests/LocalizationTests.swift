import AuthBarCore
import Foundation
import Testing
@testable import AuthBar

struct LocalizationTests {
    /// One language's strings, whatever language the Mac running the tests uses.
    private static func strings(_ language: String) throws -> Bundle {
        try #require(Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)))
    }

    private static func english() throws -> Bundle { try strings("en") }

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

    /// German has its own singular forms, and puts the counts where its grammar wants them.
    @Test func germanPluralsComeFromTheCatalog() throws {
        let de = try Self.strings("de")
        #expect(String(localized: "\(1) matches", bundle: de) == "1 Treffer")
        #expect(String(localized: "\(1) QR codes to go", bundle: de) == "Noch 1 QR-Code")
        #expect(String(localized: "\(2) QR codes to go", bundle: de) == "Noch 2 QR-Codes")
        #expect(String(localized: "Add \(1) Accounts", bundle: de) == "Konto hinzufügen")
        #expect(String(localized: "Add \(3) Accounts", bundle: de) == "3 Konten hinzufügen")
        #expect(String(localized: "\(1) seconds left", bundle: de) == "Noch 1 Sekunde")
        #expect(String(localized: "Added \(3), skipped \(1) duplicates", bundle: de) == "3 hinzugefügt, 1 Duplikat übersprungen")
        #expect(String(localized: "Added \(1), skipped \(2) duplicates", bundle: de) == "1 hinzugefügt, 2 Duplikate übersprungen")
        #expect(String(localized: "\(2) of \(3) QR codes scanned", bundle: de) == "2 von 3 QR-Codes gescannt")
    }

    /// The system's German prompt reads “„AuthBar“ möchte …”, so each reason ends in an infinitive.
    @Test func germanTouchIDReasonsFitTheSystemPrompt() throws {
        let de = try Self.strings("de")
        #expect(String(localized: "unlock your authenticator codes", bundle: de) == "deine Authenticator-Codes entsperren")
        #expect(String(localized: "export your authenticator accounts", bundle: de) == "deine Authenticator-Konten exportieren")
        #expect(String(localized: "keep AuthBar open for 24 hours", bundle: de) == "24 Stunden geöffnet bleiben")
        #expect(String(localized: "keep AuthBar open for another 24 hours", bundle: de) == "weitere 24 Stunden geöffnet bleiben")
    }

    /// Chinese has one form for every count, and its own word order.
    @Test func simplifiedChinesePluralsComeFromTheCatalog() throws {
        let zh = try Self.strings("zh-Hans")
        #expect(String(localized: "\(1) matches", bundle: zh) == "1 个匹配项")
        #expect(String(localized: "\(1) QR codes to go", bundle: zh) == "还剩 1 个二维码")
        #expect(String(localized: "Add \(1) Accounts", bundle: zh) == "添加 1 个账户")
        #expect(String(localized: "Add \(3) Accounts", bundle: zh) == "添加 3 个账户")
        #expect(String(localized: "\(1) seconds left", bundle: zh) == "剩余 1 秒")
        #expect(String(localized: "Added \(3), skipped \(1) duplicates", bundle: zh) == "已添加 3 个，跳过 1 个重复项")
        #expect(String(localized: "\(2) of \(3) QR codes scanned", bundle: zh) == "已扫描 2 个二维码，共 3 个")
    }

    /// The system's Chinese prompt reads ““AuthBar”正在尝试…”, so each reason starts with its verb.
    @Test func simplifiedChineseTouchIDReasonsFitTheSystemPrompt() throws {
        let zh = try Self.strings("zh-Hans")
        #expect(String(localized: "unlock your authenticator codes", bundle: zh) == "解锁你的验证码")
        #expect(String(localized: "export your authenticator accounts", bundle: zh) == "导出你的身份验证器账户")
        #expect(String(localized: "keep AuthBar open for 24 hours", bundle: zh) == "保持打开 24 小时")
        #expect(String(localized: "keep AuthBar open for another 24 hours", bundle: zh) == "再保持打开 24 小时")
    }

    /// Turkish keeps the noun singular after a number, and puts the verb last.
    @Test func turkishPluralsComeFromTheCatalog() throws {
        let tr = try Self.strings("tr")
        #expect(String(localized: "\(1) matches", bundle: tr) == "1 eşleşme")
        #expect(String(localized: "\(4) matches", bundle: tr) == "4 eşleşme")
        #expect(String(localized: "\(2) QR codes to go", bundle: tr) == "2 QR kodu kaldı")
        #expect(String(localized: "Add \(1) Accounts", bundle: tr) == "Hesap Ekle")
        #expect(String(localized: "Add \(3) Accounts", bundle: tr) == "3 Hesap Ekle")
        #expect(String(localized: "\(1) seconds left", bundle: tr) == "1 saniye kaldı")
        #expect(String(localized: "Added \(3), skipped \(1) duplicates", bundle: tr) == "3 hesap eklendi, 1 yinelenen hesap atlandı")
        #expect(String(localized: "\(2) of \(3) QR codes scanned", bundle: tr) == "3 QR kodundan 2 tanesi tarandı")
    }

    /// The system's Turkish prompt reads “AuthBar şu işlemi yapmaya çalışıyor: …”, so each reason is a verbal noun.
    @Test func turkishTouchIDReasonsFitTheSystemPrompt() throws {
        let tr = try Self.strings("tr")
        #expect(String(localized: "unlock your authenticator codes", bundle: tr) == "doğrulama kodlarınızın kilidini açma")
        #expect(String(localized: "export your authenticator accounts", bundle: tr) == "kimlik doğrulama hesaplarınızı dışa aktarma")
        #expect(String(localized: "keep AuthBar open for 24 hours", bundle: tr) == "AuthBar’ı 24 saat açık tutma")
        #expect(String(localized: "keep AuthBar open for another 24 hours", bundle: tr) == "AuthBar’ı 24 saat daha açık tutma")
    }

    /// Japanese has one form for every count, and puts the total before the part.
    @Test func japanesePluralsComeFromTheCatalog() throws {
        let ja = try Self.strings("ja")
        #expect(String(localized: "\(1) matches", bundle: ja) == "1件一致")
        #expect(String(localized: "\(4) matches", bundle: ja) == "4件一致")
        #expect(String(localized: "\(1) QR codes to go", bundle: ja) == "残り1個のQRコード")
        #expect(String(localized: "Add \(1) Accounts", bundle: ja) == "1件のアカウントを追加")
        #expect(String(localized: "Add \(3) Accounts", bundle: ja) == "3件のアカウントを追加")
        #expect(String(localized: "\(1) seconds left", bundle: ja) == "残り1秒")
        #expect(String(localized: "Added \(3), skipped \(1) duplicates", bundle: ja) == "3件を追加、1件の重複をスキップしました")
        #expect(String(localized: "\(2) of \(3) QR codes scanned", bundle: ja) == "3個中2個のQRコードをスキャン済み")
    }

    /// The system's Japanese prompt reads “AuthBarで次の操作を実行しようとしています: …”, so each reason names the action.
    @Test func japaneseTouchIDReasonsFitTheSystemPrompt() throws {
        let ja = try Self.strings("ja")
        #expect(String(localized: "unlock your authenticator codes", bundle: ja) == "認証コードのロック解除")
        #expect(String(localized: "export your authenticator accounts", bundle: ja) == "認証アカウントの書き出し")
        #expect(String(localized: "keep AuthBar open for 24 hours", bundle: ja) == "AuthBarを24時間開いたままにする")
        #expect(String(localized: "keep AuthBar open for another 24 hours", bundle: ja) == "AuthBarをさらに24時間開いたままにする")
    }

    /// AuthBarCore's errors carry no text. Without the app's wording, a view
    /// would show the system's "The operation couldn’t be completed".
    @Test func everyCoreErrorHasItsOwnMessage() {
        let errors: [any Error] = [
            Backup.Error.tooLarge, Backup.Error.notABackup, Backup.Error.unsupportedVersion(2), Backup.Error.wrongPassphraseOrDamaged,
            Backup.Error.invalidContents, Backup.Error.passphraseTooShort, Backup.Error.keyDerivationFailed,
            GoogleMigration.Error.transferTooLarge, GoogleMigration.Error.notMigrationURI, GoogleMigration.Error.invalidPayload,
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
            .unsupportedDigitsOrPeriod, .missingSecret, .tooLargeForQR, .periodNotExportable(seconds: 60),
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
