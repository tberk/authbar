#!/usr/bin/env bash
# Writes Casks/authbar.rb into a local checkout of your Homebrew tap
# (e.g. github.com/<you>/homebrew-tap) for the current version.
#   scripts/update-cask.sh /path/to/homebrew-tap
set -euo pipefail
TAP="${1:?Usage: $0 /path/to/homebrew-tap}"
cd "$(dirname "$0")/.."
VERSION="$(sed -n 's/^MARKETING_VERSION *= *//p' Config/Base.xcconfig)"
ZIP="dist/AuthBar-$VERSION.zip"
[[ -f "$ZIP" ]] || { echo "Missing $ZIP"; exit 1; }
REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
SHA="$(shasum -a 256 "$ZIP" | cut -d' ' -f1)"
mkdir -p "$TAP/Casks"
sed -e "s/@VERSION@/$VERSION/" -e "s/@SHA256@/$SHA/" -e "s#@REPO@#$REPO#" \
  packaging/homebrew/authbar.rb.template > "$TAP/Casks/authbar.rb"
echo "Wrote $TAP/Casks/authbar.rb — review, then commit and push the tap."
