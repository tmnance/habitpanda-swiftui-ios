#!/usr/bin/env bash
# Prints the UDID of the simulator named $1 on the newest installed iOS runtime that supports
# that model, creating the simulator there first if it doesn't exist yet.
# Usage: scripts/sim-udid.sh "iPhone 16 Pro"
set -euo pipefail
name="${1:?usage: sim-udid.sh <simulator name>}"

runtimes=$(xcrun simctl list runtimes available -j)
runtime=$(jq -r --arg n "$name" '
  [.runtimes[]
   | select(.platform == "iOS" and ([.supportedDeviceTypes[].name] | index($n)))]
  | sort_by(.version | split(".") | map(tonumber))
  | last | .identifier // empty' <<<"$runtimes")
if [[ -z "$runtime" ]]; then
  echo "error: no installed iOS runtime supports '$name'" >&2
  exit 1
fi

udid=$(xcrun simctl list devices available -j | jq -r --arg rt "$runtime" --arg n "$name" '
  (.devices[$rt] // []) | map(select(.name == $n)) | first | .udid // empty')
if [[ -z "$udid" ]]; then
  devicetype=$(jq -r --arg rt "$runtime" --arg n "$name" '
    .runtimes[] | select(.identifier == $rt) | .supportedDeviceTypes[]
    | select(.name == $n) | .identifier' <<<"$runtimes")
  udid=$(xcrun simctl create "$name" "$devicetype" "$runtime")
  echo "Created simulator '$name' on ${runtime##*.}" >&2
fi
echo "$udid"
