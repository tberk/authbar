#!/usr/bin/env swift
// Checks that the app's string catalogs are completely and safely translated.
// Usage: swift scripts/check-strings.swift
//
// A language counts as supported once any string has a translation in it. From
// then on every string needs one, in both catalogs. For each translation:
//   - it is marked translated and isn't empty;
//   - it uses the same placeholders (%@, %lld, ...) as the English text, so a
//     translation can't crash the app or show the wrong value;
//   - a plural has an "other" form, and no form uses a placeholder the English
//     text lacks;
//   - a product name made of two words, such as Touch ID, is joined by a
//     no-break space, so it can't wrap onto two lines.
// No string may be stale, which means the code no longer uses it.
//
// This doesn't judge wording. See CONTRIBUTING.md, "Translations".

import Foundation

let catalogs = ["AuthBar/Resources/Localizable.xcstrings", "AuthBar/Resources/InfoPlist.xcstrings"]

typealias JSON = [String: Any]

/// One argument a format string consumes: its position and its type.
struct Argument: Hashable, CustomStringConvertible {
    let position: Int
    let type: String
    var description: String { "%\(position)$\(type)" }
}

/// Reads `%@`, `%2$lld`, `%#@name@` and `%arg` out of a format string.
/// `substitutions` maps a `%#@name@` to the argument it stands for; `%arg`
/// inside a substitution is `own`.
func arguments(in format: String, substitutions: [String: Argument] = [:], own: Argument? = nil) -> Set<Argument> {
    var found: Set<Argument> = []
    var next = 1
    let pattern = #/%(?:(\d+)\$)?(%|@|#@(\w+)@|arg|l{0,2}[du]|l{0,2}[xX]|[fFeEgGsc])/#
    for match in format.matches(of: pattern) {
        let type = String(match.2)
        if type == "%" { continue }
        if type == "arg" {
            if let own { found.insert(own) }
            continue
        }
        if let name = match.3 {
            if let argument = substitutions[String(name)] { found.insert(argument) }
            continue
        }
        let position = match.1.flatMap { Int($0) } ?? next
        if match.1 == nil { next += 1 }
        // %d and %lld take the same argument as far as a translator is concerned.
        let kind = type.hasSuffix("d") || type.hasSuffix("u") ? "d" : type
        found.insert(Argument(position: position, type: kind))
    }
    return found
}

/// Names that must stay on one line, as written with an ordinary space. The
/// English text is exempt: its layout is checked in the English screenshots.
let unbreakableNames = ["Touch ID", "触控 ID"]

var problems: [String] = []
var supported: Set<String> = []
var loaded: [(path: String, source: String, strings: [String: JSON])] = []

for path in catalogs {
    guard let data = FileManager.default.contents(atPath: path),
          let root = try? JSONSerialization.jsonObject(with: data) as? JSON,
          let source = root["sourceLanguage"] as? String,
          let strings = root["strings"] as? [String: JSON] else {
        problems.append("\(path): can't be read as a string catalog")
        continue
    }
    loaded.append((path, source, strings))
    for entry in strings.values {
        for language in (entry["localizations"] as? JSON ?? [:]).keys where language != source {
            supported.insert(language)
        }
    }
}

/// Checks one piece of text (a whole translation, or one plural form).
func check(unit: JSON?, where place: String, isSource: Bool, expected: Set<Argument>, exact: Bool,
           substitutions: [String: Argument] = [:], own: Argument? = nil) {
    guard let unit, let value = unit["value"] as? String else {
        problems.append("\(place): has no text")
        return
    }
    if !isSource {
        if value.isEmpty { problems.append("\(place): is empty") }
        if unit["state"] as? String != "translated" {
            problems.append("\(place): is marked “\(unit["state"] as? String ?? "?")”, not translated")
        }
        for name in unbreakableNames where value.contains(name) {
            problems.append("\(place): join “\(name)” with a no-break space (U+00A0) so it stays on one line")
        }
    }
    let used = arguments(in: value, substitutions: substitutions, own: own)
    let extra = used.subtracting(expected)
    let missing = expected.subtracting(used)
    if !extra.isEmpty {
        problems.append("\(place): uses \(extra.map(\.description).sorted().joined(separator: ", ")), which the English text doesn't have")
    }
    if exact, !missing.isEmpty {
        problems.append("\(place): is missing \(missing.map(\.description).sorted().joined(separator: ", "))")
    }
}

/// Checks the plural forms under `variations`. "other" must carry every
/// argument; the rest may leave one out ("Add Account" for one account).
func check(plural variations: JSON?, where place: String, isSource: Bool, expected: Set<Argument>,
           substitutions: [String: Argument] = [:], own: Argument? = nil) {
    guard let forms = variations?["plural"] as? [String: JSON] else {
        problems.append("\(place): only plural variations are supported")
        return
    }
    if forms["other"] == nil { problems.append("\(place): the plural has no “other” form") }
    for (form, body) in forms {
        check(unit: body["stringUnit"] as? JSON, where: "\(place) (\(form))", isSource: isSource,
              expected: expected, exact: form == "other", substitutions: substitutions, own: own)
    }
}

for (path, source, strings) in loaded {
    for (key, entry) in strings.sorted(by: { $0.key < $1.key }) {
        let name = "\(path): “\(key)”"
        if entry["extractionState"] as? String == "stale" {
            problems.append("\(name): is stale. The code no longer uses it; remove it")
        }
        if entry["shouldTranslate"] as? Bool == false { continue }
        let localizations = entry["localizations"] as? [String: JSON] ?? [:]
        // In Localizable the key is the English text. InfoPlist keys are names
        // (NSCameraUsageDescription), and their text takes no arguments.
        let expected = arguments(in: key)

        for language in supported.union(localizations.keys).sorted() {
            let isSource = language == source
            let place = "\(name) [\(language)]"
            guard let localization = localizations[language] else {
                if !isSource { problems.append("\(place): isn't translated") }
                continue
            }
            // Each %#@name@ stands for one of the string's arguments.
            var substitutions: [String: Argument] = [:]
            let declared = localization["substitutions"] as? [String: JSON] ?? [:]
            for (substitution, body) in declared {
                guard let position = body["argNum"] as? Int, let type = body["formatSpecifier"] as? String else {
                    problems.append("\(place): the substitution “\(substitution)” needs argNum and formatSpecifier")
                    continue
                }
                let kind = type.hasSuffix("d") || type.hasSuffix("u") ? "d" : type
                substitutions[substitution] = Argument(position: position, type: kind)
            }
            for (substitution, body) in declared {
                guard let own = substitutions[substitution] else { continue }
                check(plural: body["variations"] as? JSON, where: "\(place) {\(substitution)}", isSource: isSource,
                      expected: [own], own: own)
            }
            if let unit = localization["stringUnit"] as? JSON {
                check(unit: unit, where: place, isSource: isSource, expected: expected, exact: true,
                      substitutions: substitutions)
            } else if let variations = localization["variations"] as? JSON {
                check(plural: variations, where: place, isSource: isSource, expected: expected)
            } else {
                problems.append("\(place): has no text")
            }
        }
    }
}

if problems.isEmpty {
    let languages = supported.isEmpty ? "English only" : "English, " + supported.sorted().joined(separator: ", ")
    print("String catalogs are complete (\(languages)).")
} else {
    for problem in problems { FileHandle.standardError.write(Data((problem + "\n").utf8)) }
    FileHandle.standardError.write(Data("\(problems.count) problem(s) in the string catalogs.\n".utf8))
    exit(1)
}
