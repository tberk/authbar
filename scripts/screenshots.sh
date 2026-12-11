#!/usr/bin/env bash
# Renders the app's screens with demo accounts (no Keychain access).
#
# Usage: scripts/screenshots.sh            -> docs/images/screenshots/*.png (English, for the README)
#        scripts/screenshots.sh de         -> build.noindex/Screenshots/de/*.png
#        scripts/screenshots.sh --double   -> build.noindex/Screenshots/double/*.png
#
# With a language, the screens are rendered in it, to check a translation in
# every theme: look for clipped, truncated or overlapping text. --double
# renders English with every string doubled, a quick test of how the layout
# takes long text.
#
# Builds a separate, unsandboxed Debug copy so the app can write into the repo.
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
  "") out="$PWD/docs/images/screenshots"; args=(-AppleLanguages "(en)") ;;
  --double) out="$PWD/build.noindex/Screenshots/double"; args=(-AppleLanguages "(en)" -NSDoubleLocalizedStrings YES) ;;
  -*) echo "Usage: scripts/screenshots.sh [language | --double]" >&2; exit 2 ;;
  *) out="$PWD/build.noindex/Screenshots/$1"; args=(-AppleLanguages "($1)") ;;
esac

xcodegen generate --quiet
xcodebuild -scheme AuthBar -configuration Debug -derivedDataPath build.noindex/Screenshots -quiet \
  ENABLE_APP_SANDBOX=NO CODE_SIGN_ENTITLEMENTS= CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build

mkdir -p "$out"
build.noindex/Screenshots/Build/Products/Debug/AuthBar.app/Contents/MacOS/AuthBar -screenshots "$out" "${args[@]}"
