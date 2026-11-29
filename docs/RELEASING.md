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
scripts/update-cask.sh ~/src/homebrew-tap   # then commit + push the tap
```

`release.sh` runs the core tests, archives, exports with Developer ID, checks the
entitlements, notarizes and staples both the app and the `.dmg`, runs a Gatekeeper
assessment, and writes `dist/AuthBar-<version>.zip`, `.dmg` and `SHA256SUMS`.

In CI, pushing a `v*` tag runs `.github/workflows/release.yml` with the secrets
listed at the top of that file.

Users install with:

```bash
brew install --cask <you>/tap/authbar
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
