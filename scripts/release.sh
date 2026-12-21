#!/usr/bin/env bash
# Builds a signed release of AuthBar from the same sandboxed target.
#
#   scripts/release.sh developer-id   # Developer ID → notarize → staple → dist/AuthBar-<ver>.zip + .dmg
#   scripts/release.sh app-store      # App Store Connect build → upload (or export with UPLOAD=0)
#
# Nothing secret lives in the repo. Required environment:
#   TEAM_ID                 Apple Developer team ID
# Notarization (developer-id), one of:
#   NOTARY_PROFILE          name of a `xcrun notarytool store-credentials` keychain profile
#   ASC_KEY_PATH, ASC_KEY_ID, ASC_ISSUER_ID   App Store Connect API key (.p8 path, outside the repo)
# App Store upload / automatic provisioning in CI also uses the ASC_* key if set.
# Manual Developer ID signing (used in CI, where cloud signing is unavailable):
#   DEVELOPER_ID_PROFILE    name of an installed Developer ID provisioning profile;
#                           signs with the local "Developer ID Application" identity
set -euo pipefail

MODE="${1:-}"
[[ "$MODE" == "developer-id" || "$MODE" == "app-store" ]] || { sed -n '2,13p' "$0"; exit 64; }
: "${TEAM_ID:?Set TEAM_ID to your Apple Developer team ID}"

cd "$(dirname "$0")/.."
ROOT="$PWD"
DIST="$ROOT/dist"
# Intermediates live in a .noindex folder so Spotlight doesn't list the exported .app.
WORK="$ROOT/build.noindex/release"
VERSION="$(sed -n 's/^MARKETING_VERSION *= *//p' Config/Base.xcconfig)"
ARCHIVE="$WORK/AuthBar-$VERSION-$MODE.xcarchive"
EXPORT="$WORK/export-$MODE"
mkdir -p "$DIST" "$WORK"
rm -rf "$ARCHIVE" "$EXPORT"

BUNDLE_ID="$(sed -n 's/^AUTHBAR_BUNDLE_ID *= *//p' Config/Base.xcconfig)"
MANUAL=0
[[ "$MODE" == "developer-id" && -n "${DEVELOPER_ID_PROFILE:-}" ]] && MANUAL=1

if [[ "$MANUAL" == 1 ]]; then
  # No Apple account access needed: local identity + installed profile.
  AUTH_ARGS=()
  SIGN_ARGS=(CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Developer ID Application" AUTHBAR_PROFILE="$DEVELOPER_ID_PROFILE")
else
  AUTH_ARGS=(-allowProvisioningUpdates)
  if [[ -n "${ASC_KEY_PATH:-}" ]]; then
    AUTH_ARGS+=(-authenticationKeyPath "$ASC_KEY_PATH" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
  fi
  SIGN_ARGS=(CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development")
fi

echo "==> Generating project"
xcodegen generate --quiet

echo "==> Testing"
swift test --package-path Packages/AuthBarCore --quiet
scripts/test-hosted.sh

echo "==> Archiving AuthBar $VERSION ($MODE)"
xcodebuild archive \
  -project AuthBar.xcodeproj -scheme AuthBar -configuration Release \
  -archivePath "$ARCHIVE" -destination 'generic/platform=macOS' \
  DEVELOPMENT_TEAM="$TEAM_ID" "${SIGN_ARGS[@]}" \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO AUTHBAR_ENTITLEMENTS=AuthBar/AuthBar.Distribution.entitlements \
  ${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"}
[[ -d "$ARCHIVE" ]] || { echo "Archive failed"; exit 1; }

verify_app() {
  local app="$1"
  codesign --verify --deep --strict --verbose=2 "$app"
  [[ "$(plutil -extract CFBundleIdentifier raw -o - "$app/Contents/Info.plist")" == "$BUNDLE_ID" ]] ||
    { echo "Unexpected bundle identifier" >&2; exit 1; }
  codesign -d --entitlements - --xml "$app" | swift scripts/check-release-entitlements.swift "$TEAM_ID" "$BUNDLE_ID"
}

# App Store export can upload immediately, so check the archive first.
verify_app "$ARCHIVE/Products/Applications/AuthBar.app"

OPTIONS="$(mktemp -t authbar-export)"
trap 'rm -f "$OPTIONS"' EXIT
plutil -create xml1 "$OPTIONS"
if [[ "$MODE" == "developer-id" ]]; then
  METHOD=developer-id; DESTINATION=export
else
  METHOD=app-store-connect; DESTINATION=$([[ "${UPLOAD:-1}" == 1 ]] && echo upload || echo export)
fi
/usr/libexec/PlistBuddy -c "Add :method string $METHOD" \
  -c "Add :teamID string $TEAM_ID" \
  -c "Add :destination string $DESTINATION" \
  -c "Add :manageAppVersionAndBuildNumber bool false" "$OPTIONS" >/dev/null
if [[ "$MANUAL" == 1 ]]; then
  /usr/libexec/PlistBuddy -c "Add :signingStyle string manual" \
    -c "Add :signingCertificate string Developer ID Application" \
    -c "Add :provisioningProfiles dict" \
    -c "Add :provisioningProfiles:$BUNDLE_ID string $DEVELOPER_ID_PROFILE" "$OPTIONS" >/dev/null
else
  /usr/libexec/PlistBuddy -c "Add :signingStyle string automatic" "$OPTIONS" >/dev/null
fi

echo "==> Exporting ($METHOD, $DESTINATION)"
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$EXPORT" \
  -exportOptionsPlist "$OPTIONS" ${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"}

if [[ "$MODE" == "app-store" ]]; then
  echo "==> Done. $([[ "$DESTINATION" == upload ]] && echo 'Uploaded to App Store Connect.' || echo "Exported to $EXPORT")"
  exit 0
fi

APP="$EXPORT/AuthBar.app"
echo "==> Verifying signature and entitlements"
verify_app "$APP"

notarize() {
  if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait
  else
    : "${ASC_KEY_PATH:?Set NOTARY_PROFILE or ASC_KEY_PATH/ASC_KEY_ID/ASC_ISSUER_ID}"
    xcrun notarytool submit "$1" --key "$ASC_KEY_PATH" --key-id "$ASC_KEY_ID" --issuer "$ASC_ISSUER_ID" --wait
  fi
}

ZIP="$DIST/AuthBar-$VERSION.zip"
DMG="$DIST/AuthBar-$VERSION.dmg"
rm -f "$ZIP" "$DMG"

echo "==> Notarizing app"
ditto -c -k --keepParent "$APP" "$DIST/notarize.zip"
notarize "$DIST/notarize.zip"
rm -f "$DIST/notarize.zip"
xcrun stapler staple "$APP"

echo "==> Packaging"
ditto -c -k --keepParent "$APP" "$ZIP"
STAGING="$(mktemp -d)"
cp -R "$APP" "$STAGING/"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname "AuthBar" -srcfolder "$STAGING" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGING"
codesign --sign "Developer ID Application" --timestamp "$DMG"
echo "==> Notarizing dmg"
notarize "$DMG"
xcrun stapler staple "$DMG"

echo "==> Gatekeeper assessment"
spctl --assess --type execute --verbose "$APP"
spctl --assess --type open --context context:primary-signature --verbose "$DMG"

(cd "$DIST" && shasum -a 256 "$(basename "$ZIP")" "$(basename "$DMG")") | tee "$DIST/SHA256SUMS-$VERSION.txt"
echo "==> Done: $ZIP, $DMG"
