#!/usr/bin/env bash
# Run after XcodeGen. Ad-hoc signing keeps automated tests off Touch ID.
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -project AuthBar.xcodeproj -scheme AuthBar -configuration Debug \
  -derivedDataPath build.noindex/DerivedData -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= AUTHBAR_ENTITLEMENTS=AuthBar/AuthBar.entitlements test
