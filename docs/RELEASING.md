# Releasing

The Mac App Store and the direct download ship the same sandboxed app. Signing
identities and credentials never go in the repo; they come from your keychain or
CI secrets.

`scripts/release.sh` runs the tests and stops if the signature, bundle ID, team
or [entitlements](SECURITY.md#sandbox-and-permissions) aren't what it expects.
`scripts/test-release-checks.sh` tests those checks without credentials.

## Version

Bump `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `Config/Base.xcconfig`,
commit as `chore(release): v<version>`, then tag `v<version>`.

## GitHub and Homebrew

Pushing the tag runs [release.yml](../.github/workflows/release.yml), which
builds, notarizes and publishes the release. The secrets it needs are listed at
the top of the file. Running it by hand (Actions > Release > Run workflow) is a
dry run that doesn't publish.

Then update the cask from the published zip, so its `sha256` matches:

```bash
gh release download v<version> -p '*.zip' -D dist --clobber
scripts/update-cask.sh ~/Projects/homebrew-tap   # then commit and push the tap
```

### Signing in CI

CI signs with a Developer ID provisioning profile, created at
developer.apple.com > Profiles > Developer ID (macOS) for the `dev.tberk.AuthBar`
App ID and the Developer ID Application certificate. When the certificate is
renewed, renew the profile and update the `DEVELOPER_ID_PROFILE_BASE64` secret.

### Releasing from your Mac

Publish locally only if CI isn't publishing that tag:

```bash
xcrun notarytool store-credentials authbar-notary   # once; Apple ID + app-specific password, or an API key
TEAM_ID=XXXXXXXXXX NOTARY_PROFILE=authbar-notary scripts/release.sh developer-id
scripts/publish-github-release.sh
```

Publishing needs this tag and the preceding one on GitHub, and a checkout with the
preceding tag in its history. Signing goes through your Xcode account; to sign the
way CI does, set `DEVELOPER_ID_PROFILE="AuthBar Developer ID"` (an installed
profile).

## Mac App Store

1. In [app-store/listing.md](app-store/listing.md) and its translations, write
   What's New to cover everything since the last version on the App Store. Update
   the description, review notes and
   [screenshots](../CONTRIBUTING.md#screenshots) if the app changed.
2. Build and upload. Every upload needs a new `CURRENT_PROJECT_VERSION`.

   ```bash
   TEAM_ID=XXXXXXXXXX ASC_KEY_PATH=~/keys/AuthKey.p8 ASC_KEY_ID=… ASC_ISSUER_ID=… scripts/release.sh app-store
   ```

   `UPLOAD=0` exports locally instead.
3. In App Store Connect, add a macOS version with the same number as
   `MARKETING_VERSION`. Fill it in from the listing for every language, and pick
   the build once it has finished processing. Check that the review notes didn't
   end up in the description, then submit for review.
4. When the version is live, check the public page.
