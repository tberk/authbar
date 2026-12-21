import AuthBarCore
import Foundation
import Testing
@testable import AuthBar

@MainActor
struct BackupSafetyTests {
    @Test func partialExportRequiresAcknowledgment() {
        typealias State = AppModel.AccountLoadState
        #expect(State.complete.permitsExport(allowPartial: false))
        #expect(!State.partial.permitsExport(allowPartial: false))
        #expect(State.partial.permitsExport(allowPartial: true))
        #expect(!State.failed.permitsExport(allowPartial: false))
        #expect(!State.failed.permitsExport(allowPartial: true))
    }

    @Test func checksFileTypeAndSizeBeforeOpening() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        #expect(throws: Backup.Error.notABackup) { try BackupImportView.readBackup(at: directory) }
        let url = directory.appendingPathComponent("test.authbar")
        try Data(repeating: 0, count: Backup.maxFileSize + 1).write(to: url)
        #expect(throws: Backup.Error.tooLarge) { try BackupImportView.readBackup(at: url) }
        try Data().write(to: url)
        #expect(throws: Backup.Error.notABackup) { try BackupImportView.readBackup(at: url) }
        let file = try Backup.encrypt([], passphrase: UUID().uuidString, iterations: 100_000)
        try file.write(to: url)
        #expect(try BackupImportView.readBackup(at: url) == file)
    }
}
