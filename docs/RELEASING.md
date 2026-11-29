# Releasing

Both channels ship the **same sandboxed target**, built with
`AuthBar/AuthBar.Distribution.entitlements`. Signing identities and credentials
never go in the repo; they come from your keychain or CI secrets.

## Version

Bump `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in `Config/Base.xcconfig`,
commit, then tag `v<version>`.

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

The cask's `sha256` must match the zip on the GitHub release. If the release was
built in CI, download its zip first so `update-cask.sh` hashes the published file:

```bash
gh release download v<version> -p '*.zip' -D dist --clobber
```

Locally `release.sh` uses automatic signing through your Xcode account. To sign
the way CI does, pass `DEVELOPER_ID_PROFILE="AuthBar Developer ID"` (an installed
Developer ID provisioning profile).

`release.sh` runs the core tests, archives, exports with Developer ID, checks the
entitlements, notarizes and staples both the app and the `.dmg`, runs a Gatekeeper
assessment, and writes `dist/AuthBar-<version>.zip`, `.dmg` and `SHA256SUMS`.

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
2. Build and upload:

   ```bash
   TEAM_ID=XXXXXXXXXX ASC_KEY_PATH=~/keys/AuthKey.p8 ASC_KEY_ID=… ASC_ISSUER_ID=… scripts/release.sh app-store
   ```

   `UPLOAD=0` exports locally instead of uploading.
3. App Review notes: camera is used only to scan QR codes. User-selected file
   access is used only to save and open encrypted backups the user picks in an
   Open/Save panel. No network, no data collection (see `AuthBar/Resources/PrivacyInfo.xcprivacy`).
