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

Debug builds run as **AuthBar Dev** (`dev.tberk.AuthBar.debug`, set in
`Config/Debug.xcconfig`), so they can sit beside an installed AuthBar without
being mistaken for it. They keep their own Keychain items, sandbox container and
settings, and never see the accounts in your installed copy. A dot on the menu
bar icon and a "Development build" line in About mark them. Screenshot mode
leaves both out.

If this Mac is registered as a device in your team, also set
`AUTHBAR_ENTITLEMENTS = AuthBar/AuthBar.Distribution.entitlements` in
`Config/Local.xcconfig` and add `-allowProvisioningUpdates` to `xcodebuild`, so
local builds use the data-protection keychain with per-secret Touch ID, like
release builds. The hosted Keychain test then asks for Touch ID once.

## Tests

```bash
swift test --package-path Packages/AuthBarCore          # TOTP (RFC 6238/4226 vectors), parsers, list logic
xcodebuild -scheme AuthBar -derivedDataPath build.noindex/DerivedData -allowProvisioningUpdates test   # Keychain + clipboard (hosted)
scripts/sync-strings.sh --check                         # the string catalog matches the code
swift scripts/check-strings.swift                       # every translation is complete
swift scripts/build-site.swift build.noindex/site       # the website builds in every language
```

## Project layout

| Path | Contents |
| --- | --- |
| `Packages/AuthBarCore` | Pure Swift: TOTP, Base32, `otpauth://` and Google migration parsing, ordering/search. No UI, no I/O, no text for people to read. |
| `AuthBar/App` | App entry, menu bar item, windows, app state and locking. |
| `AuthBar/Services` | Keychain store, clipboard, camera QR scanner, settings. |
| `AuthBar/Views` | SwiftUI panel, account rows, add-account flows, settings. |
| `AuthBar/Resources` | Assets, `Info.plist` and the string catalogs (`Localizable.xcstrings`, `InfoPlist.xcstrings`). |
| `site/` | The website at [authbar.tberk.com](https://authbar.tberk.com): a template and one text file per language, built and deployed with GitHub Pages. |
| `scripts/` | Release, GitHub publish, Homebrew cask, README image, string catalog and website scripts. |

## Pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org) (`feat:`,
  `fix:`, `docs:`).
- Add or update tests for any change in behavior.
- Follow Apple's Human Interface Guidelines and native macOS conventions:
  menus, keyboard shortcuts, the Settings window, Dark Mode and accessibility.
- Keep types small and focused. Logic that needs no UI or I/O belongs in
  `AuthBarCore`.
- Update the docs and code comments when behavior changes.
- Text the user reads goes through the string catalog. See
  [Translations](#translations).
- AuthBar has no network access, and CI fails if a network entitlement is added.

## Translations

The app, the website and the README are written in English and translated from
it. German, Simplified Chinese, Turkish and Japanese are available.
Corrections to a translation are welcome as ordinary pull requests.

### Text in the app

Every string lives in `AuthBar/Resources/Localizable.xcstrings`, with the
English text as its key. The two strings macOS reads from `Info.plist` are in
`InfoPlist.xcstrings`.

When you add or change text:

- Write it so the compiler can see it: a literal passed to a SwiftUI view or to
  a parameter of type `LocalizedStringResource`, or `String(localized:)`
  elsewhere. Run `scripts/sync-strings.sh` and commit the catalog. CI fails if
  the two disagree.
- Write whole sentences. Don't join fragments or insert a word such as "tile"
  into a sentence: other languages order and inflect words differently.
- For a count, write the plural form (`"\(count) matches"`) and add the
  singular as a plural variation in the catalog. Never pick the form in code.
- Format dates, times and durations with the system's formatters, not by hand.
- Add a `comment:` when a word is ambiguous out of context ("Lock" the noun or
  the verb?) or has to stay short.
- `AuthBarCore` has no text. It reports a case, and
  `AuthBar/Services/CoreMessages.swift` words it.

`swift scripts/check-strings.swift` checks every translation: none missing,
none stale, and each one keeps the placeholders (`%@`, `%lld`) of the English
text. It also checks that "Touch ID" is joined by a no-break space (U+00A0) in
translations, so the name never wraps onto two lines.

### Adding a language

One pull request per language, covering all four:

1. **App.** Open the project in Xcode, select `Localizable.xcstrings`, add the
   language and translate every string; then do the same in
   `InfoPlist.xcstrings`. The translator comments say where a string appears.
   Follow the terms macOS itself uses in that language (Touch ID, Keychain,
   System Settings and its panes). Run `scripts/screenshots.sh <language>` and
   look through `build.noindex/Screenshots/<language>/` for clipped or
   truncated text in every theme.
2. **Website.** Copy `site/_i18n/en.json` to `site/_i18n/<language>.json` and
   translate the values. `languageName` is the language's own name ("Deutsch").
   The page is built to `/<language>/`, and every page links to the others.
3. **README.** Translate `README.md` to `README.<language>.md` beside it, and
   link the languages to each other in a line at the top of each README.
4. **App Store.** Translate `docs/app-store/listing.md` to
   `docs/app-store/listing.<language>.md` (subtitle, promotional text, keywords
   and description) and add the slide text to `SlideText` in
   `scripts/make-readme-images.swift`.

Use the language codes Apple does: `de`, `zh-Hans`, `tr`, `ja`.

## Screenshots and cover image

The README images are rendered from the real views with made-up demo accounts
(Debug builds only, no Keychain access):

```bash
scripts/screenshots.sh                 # raw captures -> docs/images/screenshots/ (English)
swift scripts/make-readme-images.swift # cover, social preview, framed sets, theme teasers -> docs/images/
                                       # and App Store screenshots -> docs/app-store/screenshots/
```

`docs/images/social-preview.png` (1280×640) is sized for the repository's
social preview (Settings › General › Social preview).

## Releasing

See [docs/RELEASING.md](docs/RELEASING.md).
