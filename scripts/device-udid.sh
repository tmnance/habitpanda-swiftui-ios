#!/usr/bin/env bash
# Prints the UDID of the paired iPhone, after making sure it can be reached.
# Over Wi-Fi the Mac connects to the phone only while a command needs it, and drops the connection soon after,
# so a phone that isn't connected yet is woken here rather than refused.
set -euo pipefail
out=$(mktemp)
trap 'rm -f "$out"' EXIT
xcrun devicectl list devices --json-output "$out" >/dev/null
# A connected one first, then any paired one.
udid=$(jq -r '
  [.result.devices[]
   | select(.hardwareProperties.reality == "physical"
            and .hardwareProperties.deviceType == "iPhone"
            and .connectionProperties.pairingState == "paired")]
  | sort_by(.connectionProperties.tunnelState != "connected")
  | first | .hardwareProperties.udid // empty' "$out")
if [[ -z "$udid" ]]; then
  echo "error: no paired iPhone. Pair it in Xcode's Devices and Simulators window first." >&2
  exit 1
fi
# Reading the phone's details connects to it, or fails with the reason.
if ! xcrun devicectl device info details --device "$udid" >/dev/null 2>"$out"; then
  cat "$out" >&2
  echo "error: couldn't reach the iPhone. Unlock it, keep it on the Mac's Wi-Fi or plug it in, with Developer Mode on." >&2
  exit 1
fi
echo "$udid"
