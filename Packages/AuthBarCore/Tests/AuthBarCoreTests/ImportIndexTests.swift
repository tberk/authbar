import AuthBarCore
import Foundation
import Testing

struct ImportIndexTests {
    private func candidate(_ issuer: String, _ key: UInt8, period: Int = 30) -> ImportCandidate {
        ImportCandidate(issuer: issuer, name: "work", parameters: .init(period: period),
                        secret: SensitiveBytes(bytes: [key]))
    }

    @Test func readsOnlyMatchingSecretsOnceAndWipesThem() throws {
        let account = Account(issuer: "Straße", name: "WORK")
        let candidates = [candidate("STRASSE", 1), candidate("Straße", 2), candidate("straße", 2),
                          candidate("Straße", 1, period: 60), candidate("Café", 1)]
        let stored = SensitiveBytes(bytes: [1])
        var reads: [UUID] = []
        let duplicates = try ImportIndex.duplicates(candidates, in: [
            account, Account(issuer: "Cafe", name: "work"), Account(issuer: "Straße", name: "home")
        ]) { id in
            reads.append(id)
            return stored
        }
        #expect(reads == [account.id])
        #expect(stored.isEmpty)
        #expect(duplicates == [candidates[0].id, candidates[2].id])
        #expect(candidates.allSatisfy { !$0.secret.isEmpty })
    }

    @Test func readFailureCannotSilentlyCreateADuplicate() {
        enum Failure: Error { case unavailable }
        let accounts = [Account(issuer: "Example", name: "work")]
        #expect(throws: Failure.unavailable) {
            try ImportIndex.duplicates([candidate("example", 1)], in: accounts) { _ in throw Failure.unavailable }
        }
    }
}
