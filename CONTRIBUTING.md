# Contributing to AuthBar

Bug reports, ideas and pull requests are welcome. For anything larger than a
small fix, please open an issue first so we can agree on the approach.

Report vulnerabilities [privately](docs/SECURITY.md#reporting-a-vulnerability),
not in a public issue.

## Build and run

You need macOS 27 or later, Xcode 27 and
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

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

Without a team, the app is ad-hoc signed.

Debug builds run as **AuthBar Dev** with their own bundle ID, Keychain items and
settings, so they never see the accounts in your installed copy.

If this Mac is registered as a device in your team, also set
`AUTHBAR_ENTITLEMENTS = AuthBar/AuthBar.Distribution.entitlements` in
`Config/Local.xcconfig`. Local builds then protect each secret with Touch ID,
like release builds, and the hosted Keychain test asks for Touch ID once.

## Tests

```bash
swift test --package-path Packages/AuthBarCore          # core logic
xcodebuild -scheme AuthBar -derivedDataPath build.noindex/DerivedData -allowProvisioningUpdates test   # app (hosted)
scripts/sync-strings.sh --check                         # the string catalog matches the code
swift scripts/check-strings.swift                       # every translation is complete
swift scripts/build-site.swift build.noindex/site       # the website builds in every language
scripts/test-release-checks.sh                          # the release checks catch bad builds
```

AuthBar is maintained by one person, who runs these locally before merging. There
is no CI on pull requests apart from the website build, so please run them before
you open one.

## Project layout

- `Packages/AuthBarCore`: code generation, parsing, backups and list logic. No
  UI, no I/O and no text for people to read.
- `AuthBar`: the app.
- `site`: the website at [authbar.tberk.com](https://authbar.tberk.com), deployed
  with GitHub Pages.
- `scripts`: release, image, translation and website tools.

## Pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org) (`feat:`,
  `fix:`, `docs:`). Commit subjects become the release notes, so write them for
  readers of the changelog.
- Update tests, docs and code comments when behavior changes.
- Follow Apple's Human Interface Guidelines and native macOS conventions,
  including keyboard shortcuts and accessibility.
- Put logic that needs no UI or I/O in `AuthBarCore`.
- AuthBar has no network access. Release builds with a network entitlement are
  refused.

## Translations

The app, the website and the README are written in English and translated from
it. Corrections to a translation are welcome as ordinary pull requests.

### Text in the app

Text lives in `AuthBar/Resources/Localizable.xcstrings`, with the English as its
key. `InfoPlist.xcstrings` holds the text macOS reads from `Info.plist`.

- Write text where the compiler can see it: a literal passed to a SwiftUI view
  or a `LocalizedStringResource` parameter, or `String(localized:)`. Then run
  `scripts/sync-strings.sh` and commit the catalog.
- Write whole sentences. Don't join fragments: other languages order and inflect
  words differently.
- For a count, write the plural (`"\(count) matches"`) and add the singular as a
  variation in the catalog, not in code.
- Format dates, times and durations with the system's formatters.
- Add a `comment:` when a word is ambiguous out of context or has to stay short.
- `AuthBarCore` reports cases, and `AuthBar/Services/CoreMessages.swift` words
  them.

### Adding a language

Open one pull request per language, with Apple's language code (`de`, `zh-Hans`):

1. **App.** Add the language to both string catalogs in Xcode and translate every
   string, using the terms macOS itself uses. Run
   `scripts/screenshots.sh <language>` and check
   `build.noindex/Screenshots/<language>/` for clipped text in every theme.
2. **Website.** Copy `site/_i18n/en.json` to `site/_i18n/<language>.json` and
   translate the values. `languageName` is the language's own name ("Deutsch").
3. **README.** Translate `README.md` to `README.<language>.md` and link it at the
   top of each README.
4. **App Store.** Translate the subtitle, promotional text, keywords and
   description in `docs/app-store/listing.md` to `listing.<language>.md`, and add
   the slide text to `SlideText` in `scripts/make-readme-images.swift`.

## Screenshots

The README and App Store images are rendered from the real views with made-up
accounts:

```bash
scripts/screenshots.sh && swift scripts/make-readme-images.swift         # into docs/
scripts/screenshots.sh de && swift scripts/make-readme-images.swift de   # App Store images for a language, into build.noindex/app-store/de/ (not committed)
```

## Releasing

See [docs/RELEASING.md](docs/RELEASING.md).
