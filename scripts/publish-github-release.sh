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

# Include direct commits as well as pull requests. The release tag must already be on GitHub.
tag="v$VERSION"
previous="$(git describe --tags --match 'v[0-9]*' --abbrev=0 "$tag^")"
repo="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"
notes="$(mktemp)"
trap 'rm -f "$notes"' EXIT
gh api "repos/$repo/compare/$previous...$tag?per_page=100" --paginate --jq '
  .commits[] | select((.parents | length) < 2) |
  {sha,subject:(.commit.message | split("\n")[0]),login:.author.login,name:.commit.author.name} | @json' |
  swift scripts/release-notes.swift "$repo" "$previous" "$tag" > "$notes"
gh release create "$tag" "$ZIP" "$DMG" "$SUMS" --verify-tag --title "AuthBar $VERSION" --notes-file "$notes" "$@"
echo
echo "Cask values:"
echo "  version \"$VERSION\""
echo "  sha256 \"$(shasum -a 256 "$ZIP" | cut -d' ' -f1)\""
