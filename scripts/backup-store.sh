#!/usr/bin/env bash
# Copies the app's store and its settings from the iPhone into a new dated folder on the Mac. The copy is
# kept only when every file arrived at the size the phone gave, the store did not change while it was copied, the
# store opens as a sound database and the settings read as a property list. Nothing on the phone is written or
# removed.
# Usage: backup-store.sh <device udid> <bundle id> <folder>
set -euo pipefail
dev=$1
bundle=$2
dest=$3
app=(--device "$dev" --domain-type appDataContainer --domain-identifier "$bundle")
folder="Library/Application Support"
store=HabitPandaSwiftUI.sqlite
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# "name<TAB>size<TAB>modified" for the store and its two side files, sorted. SQLite keeps the latest saves
# in the -wal file, so the store alone is not the data.
listing() {
  xcrun devicectl device info files "${app[@]}" --subdirectory "$folder" --no-recurse \
    --json-output "$work/files.json" >/dev/null
  jq -r '.result.files[]
    | select(.name | test("^HabitPandaSwiftUI\\.sqlite(-wal|-shm)?$"))
    | "\(.name)\t\(.metadata.size)\t\(.metadata.lastModDate)"' "$work/files.json" | sort
}

# The -shm file is an index the database rebuilds, and it changes when the app only reads.
written() { grep -v -e '-shm' <<<"$1" || true; }

for attempt in 1 2 3; do
  before=$(listing)
  if ! grep -q $'^HabitPandaSwiftUI\\.sqlite\t' <<<"$before"; then
    echo "error: no store on the phone. Open HabitPanda once, then run this again." >&2
    exit 1
  fi
  rm -rf "$work/in"
  mkdir -p "$work/in"
  while IFS=$'\t' read -r name _; do
    xcrun devicectl device copy from "${app[@]}" --source "$folder/$name" --destination "$work/in/$name" >/dev/null
  done <<<"$before"
  after=$(listing)
  if [[ "$(written "$before")" == "$(written "$after")" ]]; then
    break
  fi
  if [[ $attempt == 3 ]]; then
    echo "error: the store kept changing while it was copied. Leave the app alone and run this again." >&2
    exit 1
  fi
  echo "The app saved during the copy; copying again."
done

# The app's settings (UserDefaults): Current Focus's last time window and the day it was chosen (mrw_lastTimeWindowID,
# mrw_lastDay, or mrw_lastDate from an older build). The file appears once the app first saves a setting, and the system writes it a moment after the
# app does, so a setting changed in the last few seconds may not be in it yet. No Preferences folder means no file.
settings=$bundle.plist
settings_size=""
if xcrun devicectl device info files "${app[@]}" --subdirectory Library/Preferences --no-recurse \
  --json-output "$work/settings.json" >/dev/null 2>&1; then
  settings_size=$(jq -r --arg name "$settings" \
    '.result.files[] | select(.name == $name) | .metadata.size' "$work/settings.json")
fi
if [[ -n "$settings_size" ]]; then
  xcrun devicectl device copy from "${app[@]}" --source "Library/Preferences/$settings" \
    --destination "$work/in/$settings" >/dev/null
fi

# Every file must be here at the size the phone gave.
while IFS=$'\t' read -r name size _; do
  got=$(stat -f %z "$work/in/$name" 2>/dev/null || echo "missing")
  if [[ "$name" != *-shm && "$got" != "$size" ]]; then
    echo "error: $name is $got bytes here and $size on the phone. Nothing was kept." >&2
    exit 1
  fi
done <<<"$before"
if [[ -n "$settings_size" ]]; then
  got=$(stat -f %z "$work/in/$settings" 2>/dev/null || echo "missing")
  if [[ "$got" != "$settings_size" ]]; then
    echo "error: $settings is $got bytes here and $settings_size on the phone. Nothing was kept." >&2
    exit 1
  fi
  if ! plutil -lint -s "$work/in/$settings"; then
    echo "error: $settings is not a readable property list. Nothing was kept." >&2
    exit 1
  fi
fi

# The check opens the database, which folds the -wal file into the store, so it runs on a second copy and the
# files that are kept stay as the phone had them.
mkdir -p "$work/check"
cp "$work/in"/* "$work/check/"
verdict=$(sqlite3 "$work/check/$store" "PRAGMA integrity_check;" 2>&1 || true)
if [[ "$verdict" != "ok" ]]; then
  echo "error: the copy is not a sound database ($verdict). Nothing was kept." >&2
  exit 1
fi
counts=$(sqlite3 -separator ' ' "$work/check/$store" \
  "SELECT (SELECT count(*) FROM ZHABIT),
          (SELECT count(*) FROM ZCHECKIN),
          (SELECT count(*) FROM ZREMINDER);" 2>/dev/null || true)

kept="$dest/$(date +%Y-%m-%dT%H%M%S)"
mkdir -p "$kept"
for file in "$work/in"/*; do
  cp -p "$file" "$kept/"
  if ! cmp -s "$file" "$kept/$(basename "$file")"; then
    echo "error: $(basename "$file") did not copy into $kept intact." >&2
    exit 1
  fi
done

echo "Copied the phone's store to $kept/ and checked it against the phone and as a database."
if [[ -n "$counts" ]]; then
  read -r habits checkins reminders <<<"$counts"
  plural() { [[ $1 == 1 ]] && echo "$1 $2" || echo "$1 $2s"; }
  echo "It holds $(plural "$habits" habit), $(plural "$checkins" check-in) and $(plural "$reminders" reminder)."
else
  echo "Its tables could not be counted, so look at the app before trusting what it holds."
fi
if [[ -n "$settings_size" ]]; then
  echo "The app's settings came too, as $settings, checked against the phone."
else
  echo "The phone has no settings file yet (the app writes one when it first saves a setting), so none came."
fi
