# Releasing

Both channels ship the **same sandboxed target**, built with
`AuthBar/AuthBar.Distribution.entitlements`. Signing identities and credentials
never go in the repo; they come from your keychain or CI secrets.

## Release checks

Both release channels run the core and hosted macOS tests before archiving.
The hosted tests use an ad-hoc Debug build, isolated Keychain items and a
private clipboard so unattended runs don't need Touch ID.

Before export or upload, the release script verifies the archive's signature,
bundle ID, signing team and signed entitlements. It requires the sandbox,
camera access, read/write access to user-selected files and a single private
Keychain group matching the signed app ID. Any entitlement beyond those four
and the application and team identifiers stops the release. The Developer ID
export is checked again after signing, before notarization.

Run `scripts/test-release-checks.sh` to test these entitlement rules and CI
profile cleanup locally with temporary fixtures. This needs no credentials.
The CI job reuses an identical profile, rejects a conflicting one and removes
only a profile it installed that is still the same file at cleanup.

## Version

Bump `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in `Config/Base.xcconfig`,
commit as `chore(release): v<version>`, then tag `v<version>`.

GitHub release notes group Conventional Commits since the previous tag by
type, including direct commits and commits from pull requests. The publisher
skips merge commits and the version bump, links each change to its commit
and credits contributors by GitHub account when available. It omits the
Contributors section when @tberk is the only contributor. Write commit
subjects for readers of the changelog.

## Direct download (Developer ID, GitHub Releases, Homebrew)

One-time setup on your Mac:

```bash
xcrun notarytool store-credentials authbar-notary   # Apple ID + app-specific password, or an API key
```

Each release:

```bash
TEAM_ID=XXXXXXXXXX NOTARY_PROFILE=authbar-notary scripts/release.sh developer-id
scripts/publish-github-release.sh
scripts/update-cask.sh ~/Projects/homebrew-tap   # then commit + push the tap
```

Publishing requires both tags on GitHub and a checkout with the preceding
tag in its history. Pushing a version tag already triggers publication in CI.
Run the local publish command only if CI isn't publishing that tag.

The cask's `sha256` must match the zip on the GitHub release. If the release was
built in CI, download its zip first so `update-cask.sh` hashes the published file:

```bash
gh release download v<version> -p '*.zip' -D dist --clobber
```

Locally `release.sh` uses automatic signing through your Xcode account. To sign
the way CI does, pass `DEVELOPER_ID_PROFILE="AuthBar Developer ID"` (an installed
Developer ID provisioning profile).

`release.sh` runs the release checks, exports with Developer ID, notarizes
and staples both the app and the `.dmg`, runs a Gatekeeper assessment, and
writes `dist/AuthBar-<version>.zip`, `.dmg` and `SHA256SUMS`.

In CI, pushing a `v*` tag runs `.github/workflows/release.yml` with the secrets
listed at the top of that file, on the `xcode-27` runner with Xcode 27.2. CI signs
manually with the Developer ID certificate and provisioning profile, because Apple
doesn't allow Developer ID cloud signing with a team API key. The API key is only
used for notarization. Running the workflow by hand (Actions > Release > Run
workflow) does a dry run that builds and notarizes but doesn't publish.

The provisioning profile is created once at developer.apple.com > Profiles >
Developer ID (macOS), for the `dev.tberk.AuthBar` App ID and the Developer ID
Application certificate. Renew it when the certificate is renewed, then update the
`DEVELOPER_ID_PROFILE_BASE64` secret.

Users install with:

```bash
brew tap tberk/tap
brew trust --cask tberk/tap/authbar
brew install --cask authbar
```

Updates arrive through `brew upgrade`. There is no auto-updater (it would need
network access). Submit to `homebrew/cask` later, once the app meets its
notability requirements.

## Mac App Store

1. Create the app record in App Store Connect with the bundle ID from `Config/Base.xcconfig`.
   The name, subtitle, description, keywords, URLs, privacy answers and review
   notes are in [app-store/listing.md](app-store/listing.md). The screenshots are in
   `docs/app-store/screenshots/` and are rendered with the README images by
   `swift scripts/make-readme-images.swift`.
2. Build and upload:

   ```bash
   TEAM_ID=XXXXXXXXXX ASC_KEY_PATH=~/keys/AuthKey.p8 ASC_KEY_ID=… ASC_ISSUER_ID=… scripts/release.sh app-store
   ```

   `UPLOAD=0` exports locally instead of uploading.
3. In App Store Connect, pick the uploaded build for the version, paste the
   review notes from [app-store/listing.md](app-store/listing.md) and submit for review.

The privacy policy URL points at [PRIVACY.md](PRIVACY.md). Keep it in step with
`AuthBar/Resources/PrivacyInfo.xcprivacy` if the app ever starts handling data.
