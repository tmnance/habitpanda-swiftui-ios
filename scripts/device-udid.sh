#!/usr/bin/env bash
# Prints the UDID of the first connected physical iPhone.
set -euo pipefail
out=$(mktemp)
trap 'rm -f "$out"' EXIT
xcrun devicectl list devices --json-output "$out" >/dev/null
udid=$(jq -r '
  [.result.devices[]
   | select(.hardwareProperties.reality == "physical"
            and .hardwareProperties.deviceType == "iPhone"
            and .connectionProperties.tunnelState == "connected")]
  | first | .hardwareProperties.udid // empty' "$out")
if [[ -z "$udid" ]]; then
  echo "error: no connected iPhone. Connect it by cable or on the same Wi-Fi, unlocked, with Developer Mode on." >&2
  exit 1
fi
echo "$udid"
