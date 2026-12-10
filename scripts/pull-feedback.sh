#!/usr/bin/env bash
# Copies the feedback captured on the iPhone into a folder on the Mac, checks that every file arrived whole,
# and only then leaves the app a receipt naming the files it may delete (SupportFiles/Feedback, FeedbackNote).
# The phone deletes its own files, and only the ones on the receipt, so a capture made during the copy stays.
# Usage: pull-feedback.sh <device udid> <bundle id> <folder>
set -euo pipefail
dev=$1
bundle=$2
dest=$3
app=(--device "$dev" --domain-type appDataContainer --domain-identifier "$bundle")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# "name<TAB>size" for each capture file on the phone, sorted. Nothing when there is no folder yet.
listing() {
  xcrun devicectl device info files "${app[@]}" --subdirectory Documents/Feedback --no-recurse \
    --json-output "$work/files.json" >/dev/null 2>&1 || return 0
  jq -r '.result.files[]
    | select(.resources.isDirectory | not)
    | select(.name | test("^[^/]+\\.(png|md)$"))
    | "\(.name)\t\(.metadata.size)"' "$work/files.json" | sort
}

onPhone=$(listing)
if [[ -z "$onPhone" ]]; then
  echo "No captures on the phone."
  exit 0
fi

xcrun devicectl device copy from "${app[@]}" --source Documents/Feedback --destination "$work/in" >/dev/null
mkdir -p "$dest"

# Every file the phone listed must be here at the size the phone gave, and must read back the same from the
# folder it is kept in. One mismatch stops everything before the phone is told anything.
while IFS=$'\t' read -r name size; do
  got=$(stat -f %z "$work/in/$name" 2>/dev/null || echo "missing")
  if [[ "$got" != "$size" ]]; then
    echo "error: $name is $got bytes here and $size on the phone. Nothing was removed from the phone." >&2
    exit 1
  fi
  cp -p "$work/in/$name" "$dest/$name"
  if ! cmp -s "$work/in/$name" "$dest/$name"; then
    echo "error: $name did not copy into $dest intact. Nothing was removed from the phone." >&2
    exit 1
  fi
done <<<"$onPhone"

count=$(grep -c $'\\.md\t' <<<"$onPhone" || true)
echo "$count captures copied to $dest/ and checked against the phone."

# The receipt: what was checked, then "end" so the app never acts on half of it.
printf '%s\nend\n' "$onPhone" >"$work/pulled.txt"
xcrun devicectl device copy to "${app[@]}" --source "$work/pulled.txt" --destination Documents/Feedback/pulled.txt \
  >/dev/null

# The app removes them as soon as it sees the receipt, if it is running.
for _ in 1 2 3 4 5 6 7 8; do
  sleep 1
  left=$(comm -12 <(cut -f1 <<<"$onPhone") <(listing | cut -f1))
  if [[ -z "$left" ]]; then
    echo "Removed from the phone."
    exit 0
  fi
done
echo "Still on the phone: HabitPanda removes them the next time it opens."
