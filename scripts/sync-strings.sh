#!/usr/bin/env bash
# Brings AuthBar/Resources/Localizable.xcstrings in line with the source code.
#
# Usage: scripts/sync-strings.sh           -> update the catalog
#        scripts/sync-strings.sh --check   -> fail if the catalog is out of date
#
# The Swift compiler lists every localizable string it sees. This builds the
# app, then merges that list into the catalog: new strings are added, changed
# comments are updated, and strings the code no longer uses are removed (or
# marked stale, if they have translations). Xcode does the same on each build.
# Run it after adding or changing text, then translate what is new.
set -euo pipefail
cd "$(dirname "$0")/.."

catalog="AuthBar/Resources/Localizable.xcstrings"
derived="build.noindex/Strings"

xcodegen generate --quiet
# A stale list from an earlier build would bring back a string that was removed.
rm -rf "$derived/Build/Intermediates.noindex/AuthBar.build"
xcodebuild -project AuthBar.xcodeproj -scheme AuthBar -configuration Release \
  -derivedDataPath "$derived" -destination 'generic/platform=macOS' -quiet \
  CODE_SIGNING_ALLOWED=NO build

lists=()
while IFS= read -r file; do lists+=("$file"); done < <(
  find "$derived/Build/Intermediates.noindex/AuthBar.build/Release/AuthBar.build" -name '*.stringsdata' | sort)
if [ "${#lists[@]}" -eq 0 ]; then
  echo "No .stringsdata files found. Is SWIFT_EMIT_LOC_STRINGS still on?" >&2
  exit 1
fi

if [ "${1:-}" = "--check" ]; then
  copy="$(mktemp -d)/Localizable.xcstrings"
  cp "$catalog" "$copy"
  xcrun xcstringstool sync "$copy" --stringsdata "${lists[@]}"
  if ! diff -u "$catalog" "$copy"; then
    echo "$catalog is out of date. Run scripts/sync-strings.sh and commit the result." >&2
    exit 1
  fi
  echo "$catalog is up to date."
else
  xcrun xcstringstool sync "$catalog" --stringsdata "${lists[@]}"
  echo "Updated $catalog."
fi
