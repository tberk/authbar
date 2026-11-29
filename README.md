# AuthBar

A macOS menu bar authenticator for two-factor (TOTP) codes. Add accounts by
importing from Google Authenticator, scanning a setup QR code or entering a
setup key, then copy a code with one click.

- **Menu bar only.** No Dock icon, no main window. Click the icon for a compact panel.
- **Touch ID** (or your Mac password) to open. Stays unlocked for a short timeout
  (30 s – 5 min) and locks right away on sleep, screen lock or user switch.
- **Hover** a row to see its code and the 30 s countdown. **Click** to copy.
  Type to search; press Return to copy the first match.
- **Pin**, **rename**, **delete** (with confirmation) and drag to **reorder**.
- **Import** Google Authenticator exports (multi-QR, with progress and a preview),
  scan single `otpauth://` QR codes, or enter a setup key manually
  (SHA-1/256/512, 6 or 8 digits, custom period).
- Copied codes are marked concealed/transient for clipboard managers, kept off
  Universal Clipboard, and cleared after 30 s if still on the clipboard.

See [docs/SECURITY.md](docs/SECURITY.md) for the security model.

## Requirements

- macOS 27 or later, Xcode 27
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

## Build and run locally

```bash
cp Config/Local.xcconfig.example Config/Local.xcconfig   # set DEVELOPMENT_TEAM (git-ignored)
xcodegen generate
open AuthBar.xcodeproj                                    # then Run
```

Or from the command line:

```bash
xcodegen generate && xcodebuild -scheme AuthBar -derivedDataPath build/DerivedData -allowProvisioningUpdates build
open build/DerivedData/Build/Products/Debug/AuthBar.app
```

Without a team, the app is ad-hoc signed ("Sign to Run Locally").

If this Mac is registered as a device in your team, also set
`AUTHBAR_ENTITLEMENTS = AuthBar/AuthBar.Distribution.entitlements` in
`Config/Local.xcconfig` and add `-allowProvisioningUpdates` to `xcodebuild`, so
local builds use the data-protection keychain with per-secret Touch ID, like
release builds. The hosted Keychain test then asks for Touch ID once.

## Tests

```bash
swift test --package-path Packages/AuthBarCore          # TOTP (RFC 6238/4226 vectors), parsers, list logic
xcodebuild -scheme AuthBar -derivedDataPath build/DerivedData -allowProvisioningUpdates test   # Keychain + clipboard (hosted)
```

## Project layout

| Path | Contents |
| --- | --- |
| `Packages/AuthBarCore` | Pure Swift: TOTP, Base32, `otpauth://` and Google migration parsing, ordering/search. No UI, no I/O. |
| `AuthBar/App` | App entry, menu bar item, windows, app state and locking. |
| `AuthBar/Services` | Keychain store, clipboard, camera QR scanner, settings. |
| `AuthBar/Views` | SwiftUI panel, account rows, add-account flows, settings. |
| `scripts/` | Release, GitHub publish and Homebrew cask scripts. |

## Releasing

See [docs/RELEASING.md](docs/RELEASING.md).
