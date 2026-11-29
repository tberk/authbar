import AuthBarCore
import UniformTypeIdentifiers

extension UTType {
    /// AuthBar's encrypted backup (declared in Info.plist via project.yml).
    static let authBarBackup = UTType(exportedAs: "dev.tberk.authbar.backup", conformingTo: .data)
}
