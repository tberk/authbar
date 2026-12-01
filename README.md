<p align="center">
  <img src="docs/images/cover.png" alt="AuthBar: two-factor codes, one click away, in your Mac's menu bar" width="100%">
</p>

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
- **Back up** to an encrypted `.authbar` file (passphrase, AES-256-GCM) and restore
  it on this Mac or a new one, or **move accounts to your phone** with Google
  Authenticator transfer QR codes. Every export asks for Touch ID again.
- **Themes:** follow the system, Light, Dark, or **Matrix**.
- Copied codes are marked concealed/transient for clipboard managers, kept off
  Universal Clipboard, and cleared after 30 s if still on the clipboard.

See [docs/SECURITY.md](docs/SECURITY.md) for the security model and
[docs/PRIVACY.md](docs/PRIVACY.md) for the privacy policy.

## Screenshots

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark.png">
  <img src="docs/images/panel-light.png" alt="The AuthBar panel: a hovered account showing its code and countdown, a search with the top match selected, and a copied code">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/windows-dark.png">
  <img src="docs/images/windows-light.png" alt="Reviewing accounts found in a Google Authenticator export, and the Settings window">
</picture>

### Matrix theme

Pick **Matrix** in Settings › Appearance for green-on-black codes, a monospaced
face and digital rain behind the list.

<img src="docs/images/matrix.png" alt="The Matrix theme: green monospaced codes over falling digital rain, and the lock screen">

## No cloud sync: back up your accounts

AuthBar is offline by design. It has no network access, no iCloud or other cloud
sync, and no account. Your secrets live only in this Mac's Keychain, marked
device-only, so they don't sync to iCloud Keychain and aren't restored to another
Mac from a Time Machine or migration backup.

**If AuthBar is the only place your codes live, make a backup.** Use an encrypted
`.authbar` backup, or move them into Google Authenticator on your phone. Keep the
backup somewhere safe, along with your services' recovery codes. If you lose this
Mac or reset it without a backup, you won't be able to get the accounts back.

## Install

With [Homebrew](https://brew.sh):

```sh
brew tap tberk/tap
brew trust --cask tberk/tap/authbar
brew install --cask authbar
```

Homebrew asks you to trust casks from third-party taps before it installs them.
Later releases arrive with `brew upgrade`.

Or download it yourself: signed and notarized builds are published on the
[Releases](https://github.com/tberk/authbar/releases) page. Download the `.dmg`,
drag AuthBar to Applications and open it. Each release lists SHA-256 checksums.
You can also build it yourself (below).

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
xcodegen generate && xcodebuild -scheme AuthBar -derivedDataPath build.noindex/DerivedData -allowProvisioningUpdates build
open build.noindex/DerivedData/Build/Products/Debug/AuthBar.app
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
xcodebuild -scheme AuthBar -derivedDataPath build.noindex/DerivedData -allowProvisioningUpdates test   # Keychain + clipboard (hosted)
```

## Screenshots and cover image

The README images are rendered from the real views with made-up demo accounts
(Debug builds only, no Keychain access):

```bash
scripts/screenshots.sh                 # raw captures -> docs/images/screenshots/
swift scripts/make-readme-images.swift # cover, social preview, framed sets, Matrix teaser -> docs/images/
                                       # and App Store screenshots -> docs/app-store/screenshots/
```

`docs/images/social-preview.png` (1280×640) is sized for the repository's
social preview (Settings › General › Social preview).

## Project layout

| Path | Contents |
| --- | --- |
| `Packages/AuthBarCore` | Pure Swift: TOTP, Base32, `otpauth://` and Google migration parsing, ordering/search. No UI, no I/O. |
| `AuthBar/App` | App entry, menu bar item, windows, app state and locking. |
| `AuthBar/Services` | Keychain store, clipboard, camera QR scanner, settings. |
| `AuthBar/Views` | SwiftUI panel, account rows, add-account flows, settings. |
| `scripts/` | Release, GitHub publish, Homebrew cask and README image scripts. |

## Releasing

See [docs/RELEASING.md](docs/RELEASING.md).

## Security

To report a vulnerability, see [docs/SECURITY.md](docs/SECURITY.md#reporting-a-vulnerability).
Please don't open a public issue for it.

## License

[MIT](LICENSE)
