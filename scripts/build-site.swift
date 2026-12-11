#!/usr/bin/env swift
// Builds the website: one page per language from site/_template.html.
// Usage: swift scripts/build-site.swift <output-directory> [asset-version]
//
// site/_i18n/en.json holds the English text, one entry per {{key}} in the
// template. Each other file there (de.json, zh-Hans.json, ...) is a
// translation with the same keys. English is written to /index.html, and every
// other language to its own folder: /de/index.html, /zh-hans/index.html.
// Everything else in site/ is copied as it is, except names starting with "_".
//
// The build fails if a translation misses a key, has one English doesn't, is
// empty, or drops a {placeholder}. Text is escaped, so it can't carry markup.
//
// `asset-version` is added to the stylesheet and script URLs. Browsers keep
// those files for hours but the page for minutes, so a deploy that changes
// both would otherwise pair the new page with old assets.
//
// Foundation only: this also runs on the Linux runner that deploys the site.

import Foundation

let origin = "https://authbar.tberk.com"
let sourceLanguage = "en"
let site = URL(fileURLWithPath: "site", isDirectory: true)
let files = FileManager.default

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("build-site: \(message)\n".utf8))
    exit(1)
}

let arguments = CommandLine.arguments
guard arguments.count >= 2 else { fail("usage: swift scripts/build-site.swift <output-directory> [asset-version]") }
let output = URL(fileURLWithPath: arguments[1], isDirectory: true)
let assetVersion = arguments.count > 2 && !arguments[2].isEmpty ? "?v=\(arguments[2])" : ""

func escape(_ text: String) -> String {
    text.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
        .replacingOccurrences(of: "\"", with: "&quot;")
}

/// The `{name}` placeholders in a text, which the page's script fills in.
func placeholders(in text: String) -> [String] {
    var found: [String] = []
    var rest = Substring(text)
    while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
        found.append(String(rest[open...close]))
        rest = rest[rest.index(after: close)...]
    }
    return found.sorted()
}

/// The `{{key}}` names a template uses.
func keys(in template: String) -> Set<String> {
    var found: Set<String> = []
    var rest = Substring(template)
    while let open = rest.range(of: "{{"), let close = rest[open.upperBound...].range(of: "}}") {
        found.insert(String(rest[open.upperBound..<close.lowerBound]))
        rest = rest[close.upperBound...]
    }
    return found
}

func load(_ language: String) -> [String: String] {
    let url = site.appendingPathComponent("_i18n/\(language).json")
    guard let data = try? Data(contentsOf: url),
          let text = try? JSONSerialization.jsonObject(with: data) as? [String: String] else {
        fail("\(url.path) must be a JSON object of text")
    }
    return text
}

/// Where a language's page lives: "/" for English, "/de/" for German.
func path(for language: String) -> String {
    language == sourceLanguage ? "/" : "/\(language.lowercased())/"
}

// MARK: Read and check

guard let template = try? String(contentsOf: site.appendingPathComponent("_template.html"), encoding: .utf8) else {
    fail("site/_template.html is missing")
}
let english = load(sourceLanguage)
let translationFiles = (try? files.contentsOfDirectory(atPath: site.appendingPathComponent("_i18n").path)) ?? []
let languages = [sourceLanguage] + translationFiles
    .filter { $0.hasSuffix(".json") }
    .map { String($0.dropLast(5)) }
    .filter { $0 != sourceLanguage }
    .sorted()

/// Filled in by this script, not by a translation.
let computed: Set<String> = ["lang", "url", "home", "alternates", "languages", "assetVersion"]
/// Translated, but used by this script to build the language links.
let unseen: Set<String> = ["languageName", "languagesLabel"]

var problems: [String] = []
let used = keys(in: template).subtracting(computed)
for key in used.subtracting(english.keys).sorted() { problems.append("en: the template uses {{\(key)}}, which has no text") }
for key in Set(english.keys).subtracting(used).subtracting(unseen).sorted() { problems.append("en: “\(key)” isn't used by the template") }
for key in unseen.subtracting(english.keys).sorted() { problems.append("en: “\(key)” is missing") }

var texts: [String: [String: String]] = [sourceLanguage: english]
for language in languages.dropFirst() {
    let text = load(language)
    texts[language] = text
    for key in Set(english.keys).subtracting(text.keys).sorted() { problems.append("\(language): “\(key)” isn't translated") }
    for key in Set(text.keys).subtracting(english.keys).sorted() { problems.append("\(language): “\(key)” isn't in en.json") }
    for (key, value) in text.sorted(by: { $0.key < $1.key }) {
        guard let source = english[key] else { continue }
        if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { problems.append("\(language): “\(key)” is empty") }
        if placeholders(in: value) != placeholders(in: source) {
            problems.append("\(language): “\(key)” must keep \(placeholders(in: source).joined(separator: ", "))")
        }
    }
}
guard problems.isEmpty else { fail(problems.joined(separator: "\nbuild-site: ")) }

// MARK: Write

try? files.removeItem(at: output)
do {
    try files.createDirectory(at: output, withIntermediateDirectories: true)
    for name in try files.contentsOfDirectory(atPath: site.path) where !name.hasPrefix("_") && !name.hasPrefix(".") {
        try files.copyItem(at: site.appendingPathComponent(name), to: output.appendingPathComponent(name))
    }
} catch {
    fail("can't copy the site: \(error.localizedDescription)")
}

// Search engines learn of each language from every page. A one-language site says nothing.
let alternates = languages.count < 2 ? "" : (languages.map {
    "\n<link rel=\"alternate\" hreflang=\"\($0)\" href=\"\(origin)\(path(for: $0))\">"
} + ["\n<link rel=\"alternate\" hreflang=\"x-default\" href=\"\(origin)/\">"]).joined()

for language in languages {
    guard let text = texts[language] else { continue }
    let links = languages.count < 2 ? "" : "  <nav class=\"langs\" aria-label=\"\(escape(text["languagesLabel"] ?? ""))\">\n"
        + languages.map { other in
            let name = escape(texts[other]?["languageName"] ?? other)
            let current = other == language ? " aria-current=\"page\"" : ""
            return "    <a href=\"\(path(for: other))\" lang=\"\(other)\" hreflang=\"\(other)\"\(current)>\(name)</a>\n"
        }.joined() + "  </nav>\n"

    var values = text.mapValues(escape)
    values["lang"] = language
    values["url"] = origin + path(for: language)
    values["home"] = path(for: language)
    values["alternates"] = alternates
    values["languages"] = links
    values["assetVersion"] = assetVersion

    var page = template
    for (key, value) in values { page = page.replacingOccurrences(of: "{{\(key)}}", with: value) }

    let folder = language == sourceLanguage ? output : output.appendingPathComponent(language.lowercased(), isDirectory: true)
    do {
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(page.utf8).write(to: folder.appendingPathComponent("index.html"))
    } catch {
        fail("can't write the \(language) page: \(error.localizedDescription)")
    }
}
print("Built \(languages.count) language(s) into \(output.path): \(languages.joined(separator: ", "))")
