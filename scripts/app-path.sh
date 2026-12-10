#!/usr/bin/env bash
# Prints the path of the built .app for an xcodebuild destination.
# Usage: scripts/app-path.sh <project> <scheme> <destination>
set -euo pipefail
xcodebuild -showBuildSettings -json -project "$1" -scheme "$2" -destination "$3" 2>/dev/null \
  | jq -r '.[] | select(.buildSettings.WRAPPER_EXTENSION == "app")
           | .buildSettings | "\(.TARGET_BUILD_DIR)/\(.FULL_PRODUCT_NAME)"' \
  | head -1
