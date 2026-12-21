#!/usr/bin/env bash
# Install the decoded CI profile without replacing an existing profile. Keep
# the staging link until cleanup so we can identify our own file by inode.
set -euo pipefail
: "${RUNNER_TEMP:?Missing runner temporary directory}"
directory="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
source_file="$RUNNER_TEMP/profile.provisionprofile"
record="$RUNNER_TEMP/authbar-profile-install"

case "${1:-}" in
  install) uuid="${2:?Missing profile UUID}" ;;
  cleanup)
    [[ -f "$record" ]] || exit 0
    read -r uuid staging_name < "$record"
    [[ "$staging_name" =~ ^[.]authbar[.][[:alnum:]]{8}$ ]] || exit 1
    staged="$directory/$staging_name"
    ;;
  *) exit 64 ;;
esac
[[ "$uuid" =~ ^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$ ]] ||
  { echo "Invalid provisioning profile UUID" >&2; exit 1; }
profile="$directory/$uuid.provisionprofile"

if [[ "$1" == install ]]; then
  mkdir -p "$directory"
  if [[ -e "$profile" || -L "$profile" ]]; then
    [[ -f "$profile" && ! -L "$profile" ]] && cmp -s "$source_file" "$profile" ||
      { echo "A different profile already exists at the requested UUID" >&2; exit 1; }
    exit 0
  fi
  # RUNNER_TEMP can be on another volume. Create both links in one directory.
  staged="$(mktemp "$directory/.authbar.XXXXXXXX")"
  printf '%s %s\n' "$uuid" "${staged##*/}" > "$record"
  cp "$source_file" "$staged"
  ln "$staged" "$profile"
else
  if [[ ! -L "$profile" && "$profile" -ef "$staged" ]] && cmp -s "$source_file" "$profile"; then
    rm -f "$profile"
  fi
  rm -f "$staged" "$record"
fi
