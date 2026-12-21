#!/usr/bin/env bash
# Synthetic signing data only. No signing identities, installed profiles or uploads.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

reject() {
  if "$@" 2>"$work/error"; then
    echo "Expected rejection: $*" >&2
    exit 1
  fi
}

swiftc scripts/check-release-entitlements.swift -o "$work/check"
team=ABCDE12345
bundle=dev.tberk.AuthBar
app_id="ZYXWV12345.$bundle"
valid="$work/valid.plist"
# Start with the project's distribution template and simulate Xcode signing it.
sed "s|\$(AppIdentifierPrefix)\$(PRODUCT_BUNDLE_IDENTIFIER)|$app_id|" \
  AuthBar/AuthBar.Distribution.entitlements > "$valid"
/usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $app_id" \
  -c "Add :com.apple.developer.team-identifier string $team" "$valid"
"$work/check" "$team" "$bundle" < "$valid"
reject "$work/check" WRONGTEAM1 "$bundle" < "$valid"
reject "$work/check" "$team" "$bundle.debug" < "$valid"
reject "$work/check" "$team" "$bundle" < /dev/null
reject "$work/check" "$team" "$bundle" <<< 'invalid plist'

reject_change() {
  cp "$valid" "$work/bad.plist"
  /usr/libexec/PlistBuddy -c "$1" "$work/bad.plist"
  reject "$work/check" "$team" "$bundle" < "$work/bad.plist"
}
for key in app-sandbox device.camera files.user-selected.read-write; do
  reject_change "Delete :com.apple.security.$key"
  reject_change "Set :com.apple.security.$key false"
done
for key in com.apple.security.network.client com.apple.security.network.server com.apple.security.get-task-allow \
           get-task-allow task_for_pid-allow com.apple.private.example; do
  reject_change "Add :$key bool true"
done
reject_change "Add :com.apple.developer.icloud-services array"
reject_change "Add :com.apple.developer.networking.networkextension array"
reject_change "Delete :com.apple.application-identifier"
reject_change "Delete :com.apple.developer.team-identifier"
reject_change "Delete :keychain-access-groups"
reject_change "Set :keychain-access-groups:0 $app_id.debug"
reject_change "Add :keychain-access-groups:1 string OTHER12345.$bundle"

export HOME="$work/home" RUNNER_TEMP="$work/runner"
dir="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$RUNNER_TEMP" "$dir"
uuid=12345678-ABCD-4321-9876-1234567890AB
staged="$RUNNER_TEMP/profile.provisionprofile"
target="$dir/$uuid.provisionprofile"
printf 'sample' > "$staged"
printf 'unrelated' > "$dir/unrelated.provisionprofile"
reject scripts/release-profile.sh install '../bad'
scripts/release-profile.sh cleanup
scripts/release-profile.sh install "$uuid"
cmp "$staged" "$target"
scripts/release-profile.sh cleanup
[[ ! -e "$target" ]]

# A pre-existing identical profile is reused. A conflicting one aborts.
cp "$staged" "$target"
scripts/release-profile.sh install "$uuid"
scripts/release-profile.sh cleanup
cmp "$staged" "$target"
printf 'different' > "$target"
reject scripts/release-profile.sh install "$uuid"
scripts/release-profile.sh cleanup
[[ "$(cat "$target")" == different ]]

# Another process may have replaced our installation before cleanup.
rm "$target"
scripts/release-profile.sh install "$uuid"
rm "$target"
printf 'replacement' > "$target"
scripts/release-profile.sh cleanup
[[ "$(cat "$target")" == replacement ]]
rm "$target"
scripts/release-profile.sh install "$uuid"
printf 'edited' > "$target"
scripts/release-profile.sh cleanup
[[ "$(cat "$target")" == edited ]]
[[ "$(cat "$dir/unrelated.provisionprofile")" == unrelated ]]
[[ -z "$(find "$dir" -name '.authbar.*' -print)" ]]
echo "Release entitlement and profile cleanup checks passed."

# Include direct fixes and PRs, but never list the version bump as a change.
swiftc scripts/release-notes.swift -o "$work/notes"
cat > "$work/commits" <<'JSON'
{"sha":"abc1234abc","subject":"fix: keep codes visible","login":"tberk","name":"Tugberk Kilic"}
{"sha":"def5678def","subject":"feat(ui): add tiles (#2)","login":"tberk","name":"Tuğberk Kılıç"}
{"sha":"1122334455","subject":"Update the website","login":null,"name":"Example Contributor"}
{"sha":"1234567890","subject":"chore(release): v1.2.3","login":"release-bot","name":"Release Bot"}
JSON
"$work/notes" example/app v1.2.2 v1.2.3 < "$work/commits" > "$work/result"
cat > "$work/expected" <<'MARKDOWN'
## 👉 Changelog

[compare changes](https://github.com/example/app/compare/v1.2.2...v1.2.3)

### 🚀 Enhancements

- **ui:** Add tiles (#2) ([def5678](https://github.com/example/app/commit/def5678def))

### 🩹 Fixes

- Keep codes visible ([abc1234](https://github.com/example/app/commit/abc1234abc))

### 📌 Other changes

- Update the website ([1122334](https://github.com/example/app/commit/1122334455))

### ❤️ Contributors

- Example Contributor
- Tuğberk Kılıç ([@tberk](https://github.com/tberk))
MARKDOWN
diff -u "$work/expected" "$work/result"
# The maintainer alone needs no credits section, even with an unlinked commit.
sed -e '3d' -e '2s/"login":"tberk"/"login":null/' "$work/commits" |
  "$work/notes" example/app v1.2.2 v1.2.3 > "$work/solo"
grep -q 'Keep codes visible' "$work/solo"
if grep -Eq 'Contributors|@tberk' "$work/solo"; then
  echo "Unexpected credits for a maintainer-only release" >&2
  exit 1
fi
# A single guest still gets credit, even if their display name matches.
"$work/notes" example/app v1.2.2 v1.2.3 > "$work/guest" <<'JSON'
{"sha":"abc1234abc","subject":"fix: keep codes visible","login":"guest","name":"Tugberk Kilic"}
JSON
grep -Fxq '### ❤️ Contributors' "$work/guest"
grep -Fq '[@guest](https://github.com/guest)' "$work/guest"
reject "$work/notes" example/app v1.2.2 v1.2.3 < /dev/null
reject "$work/notes" example/app v1.2.2 v1.2.3 <<< 'invalid JSON'
echo "Release note checks passed."
