#!/usr/bin/env bash
# Renders the README screenshots with demo accounts (no Keychain access).
# Usage: scripts/screenshots.sh   -> docs/images/screenshots/*.png
#
# Builds a separate, unsandboxed Debug copy so the app can write into the repo.
set -euo pipefail
cd "$(dirname "$0")/.."

xcodegen generate --quiet
xcodebuild -scheme AuthBar -configuration Debug -derivedDataPath build.noindex/Screenshots -quiet \
  ENABLE_APP_SANDBOX=NO CODE_SIGN_ENTITLEMENTS= CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build

out="$PWD/docs/images/screenshots"
mkdir -p "$out"
build.noindex/Screenshots/Build/Products/Debug/AuthBar.app/Contents/MacOS/AuthBar -screenshots "$out"
