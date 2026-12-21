import Foundation

// Read the actual signed entitlements from codesign, never the source template.
func refuse(_ reason: String) -> Never {
    FileHandle.standardError.write(Data("Refusing to ship AuthBar. \(reason)\n".utf8))
    exit(1)
}

guard CommandLine.arguments.count == 3 else { refuse("Expected the team ID and bundle ID.") }
let team = CommandLine.arguments[1]
let bundle = CommandLine.arguments[2]
let data = FileHandle.standardInput.readDataToEndOfFile()
guard let entitlements = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
else { refuse("The signature has no readable entitlement dictionary.") }

let required = ["com.apple.security.app-sandbox", "com.apple.security.device.camera",
                "com.apple.security.files.user-selected.read-write"]
for key in required {
    guard let value = entitlements[key] as? NSNumber, CFGetTypeID(value) == CFBooleanGetTypeID(), value.boolValue
    else { refuse("Missing or invalid entitlement \(key).") }
}
let allowed = Set(required + ["com.apple.application-identifier", "com.apple.developer.team-identifier",
                              "keychain-access-groups"])
for key in entitlements.keys where !allowed.contains(key) {
    refuse("Unexpected entitlement \(key).")
}

// The App ID prefix can differ from the team ID. The sole private Keychain
// group must equal the signed application identifier, including that prefix.
guard !team.isEmpty, entitlements["com.apple.developer.team-identifier"] as? String == team
else { refuse("Unexpected signing team.") }
guard !bundle.isEmpty, let appID = entitlements["com.apple.application-identifier"] as? String,
      let separator = appID.firstIndex(of: "."), appID[..<separator].wholeMatch(of: #/[A-Z0-9]{10}/#) != nil,
      appID[appID.index(after: separator)...] == bundle,
      entitlements["keychain-access-groups"] as? [String] == [appID]
else { refuse("The signed app ID and private Keychain group must match AuthBar.") }
