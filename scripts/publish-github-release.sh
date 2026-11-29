#!/usr/bin/env bash
# Publishes the notarized artifacts from scripts/release.sh as a GitHub Release
# and prints the Homebrew cask stanza values.
#   scripts/publish-github-release.sh [--draft]
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="$(sed -n 's/^MARKETING_VERSION *= *//p' Config/Base.xcconfig)"
ZIP="dist/AuthBar-$VERSION.zip"; DMG="dist/AuthBar-$VERSION.dmg"; SUMS="dist/SHA256SUMS-$VERSION.txt"
for f in "$ZIP" "$DMG" "$SUMS"; do [[ -f "$f" ]] || { echo "Missing $f — run scripts/release.sh developer-id first"; exit 1; }; done
xcrun stapler validate "$DMG"

gh release create "v$VERSION" "$ZIP" "$DMG" "$SUMS" --title "AuthBar $VERSION" --generate-notes "$@"
echo
echo "Cask values:"
echo "  version \"$VERSION\""
echo "  sha256 \"$(shasum -a 256 "$ZIP" | cut -d' ' -f1)\""
