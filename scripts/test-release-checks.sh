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
