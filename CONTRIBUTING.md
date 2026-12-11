# Contributing to AuthBar

Bug reports, ideas and pull requests are welcome. For anything larger than a
small fix, please open an issue first so we can agree on the approach.

To report a vulnerability, follow
[docs/SECURITY.md](docs/SECURITY.md#reporting-a-vulnerability) and don't open a
public issue.

## Requirements

- macOS 27 or later, Xcode 27
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

## Build and run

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

## Project layout

| Path | Contents |
| --- | --- |
| `Packages/AuthBarCore` | Pure Swift: TOTP, Base32, `otpauth://` and Google migration parsing, ordering/search. No UI, no I/O. |
| `AuthBar/App` | App entry, menu bar item, windows, app state and locking. |
| `AuthBar/Services` | Keychain store, clipboard, camera QR scanner, settings. |
| `AuthBar/Views` | SwiftUI panel, account rows, add-account flows, settings. |
| `site/` | The website at [authbar.tberk.com](https://authbar.tberk.com), deployed with GitHub Pages. |
| `scripts/` | Release, GitHub publish, Homebrew cask and README image scripts. |

## Pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org) (`feat:`,
  `fix:`, `docs:`).
- Add or update tests for any change in behavior.
- Follow Apple's Human Interface Guidelines and native macOS conventions:
  menus, keyboard shortcuts, the Settings window, Dark Mode and accessibility.
- Keep types small and focused. Logic that needs no UI or I/O belongs in
  `AuthBarCore`.
- Update the docs and code comments when behavior changes.
- AuthBar has no network access, and CI fails if a network entitlement is added.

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

## Releasing

See [docs/RELEASING.md](docs/RELEASING.md).
