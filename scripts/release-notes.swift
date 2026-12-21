#!/usr/bin/env swift
// Format one JSON commit per line from the GitHub compare API (see publish-github-release.sh).
import Foundation

struct Commit: Decodable {
    let sha: String
    let subject: String
    let name: String
    let login: String?
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

guard CommandLine.arguments.count == 4 else {
    fail("Usage: swift scripts/release-notes.swift owner/repo previous-tag release-tag")
}
let repo = "https://github.com/" + CommandLine.arguments[1]
let previous = CommandLine.arguments[2]
let tag = CommandLine.arguments[3]
let sections = [
    ("feat", "🚀 Enhancements"), ("fix", "🩹 Fixes"), ("perf", "🔥 Performance"),
    ("refactor", "💅 Refactors"), ("docs", "📖 Documentation"), ("build", "📦 Build"),
    ("chore", "🏡 Chore"), ("test", "✅ Tests"), ("ci", "🤖 CI"), ("other", "📌 Other changes")
]
var groups: [String: [String]] = [:]
var contributors: [String: String] = [:]
let maintainer = "tberk"
let maintainerNames = ["Tuğberk Kılıç", "Tugberk Kilic"]
let decoder = JSONDecoder()
while let line = readLine() {
    guard let commit = try? decoder.decode(Commit.self, from: Data(line.utf8)) else {
        fail("Could not read the GitHub commit data.")
    }
    guard commit.subject != "chore(release): \(tag)" else { continue }
    var section = "other"
    var title = commit.subject
    if let match = title.wholeMatch(of: #/([a-z]+)(?:\(([^)]+)\))?(!)?: (.+)/#) {
        let type = String(match.1)
        if sections.contains(where: { $0.0 == type }) { section = type }
        let scope = match.2.map { "**\($0):** " } ?? ""
        let warning = match.3 == nil ? "" : "⚠️ "
        title = warning + scope + match.4.prefix(1).uppercased() + match.4.dropFirst()
    }
    let short = commit.sha.prefix(7)
    groups[section, default: []].append("- \(title) ([\(short)](\(repo)/commit/\(commit.sha)))")

    // Prefer GitHub identity. Older unlinked commits use both spellings.
    let login = commit.login?.lowercased()
    if login == maintainer || (login == nil && maintainerNames.contains(commit.name)) {
        contributors[maintainer] = "Tuğberk Kılıç ([@tberk](https://github.com/tberk))"
    } else if let login {
        contributors[login] = "\(commit.name) ([@\(login)](https://github.com/\(login)))"
    } else {
        contributors["name:\(commit.name)"] = commit.name
    }
}
guard !groups.isEmpty else { fail("No changes found between \(previous) and \(tag).") }
print("## 👉 Changelog\n\n[compare changes](\(repo)/compare/\(previous)...\(tag))")
for (type, heading) in sections {
    guard let entries = groups[type] else { continue }
    print("\n### \(heading)\n")
    print(entries.joined(separator: "\n"))
}
if contributors.keys.contains(where: { $0 != maintainer }) {
    print("\n### ❤️ Contributors\n")
    for credit in contributors.values.sorted() { print("- " + credit) }
}
