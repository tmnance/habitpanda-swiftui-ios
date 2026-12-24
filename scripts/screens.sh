#!/usr/bin/env bash
# Captures every screen of HabitPanda in the simulator, in light, dark, and the largest text size, into
# Design/Screens/<date>-<label>/, with an index.html that shows the three side by side: the before and after of the
# look and feel work. The app is installed afresh, so the first launch is a real one (an empty store, and the
# notification prompt after the first reminder), and each pass then seeds the same synthetic data (BenchmarkData), with
# the walk's own habits added (ScreensData).
# This replaces the simulator app's data; the phone is never touched.
# Usage: screens.sh <simulator name> <label>
set -euo pipefail
sim_name=$1
label=${2:?a label for the folder}
root=$(cd "$(dirname "$0")/.." && pwd)
out=$root/build/screens
dest=$root/Design/Screens/$(date +%Y-%m-%d)-$label
bundle=nyc.tmn.HabitPandaSwiftUI
pretty() { if command -v xcbeautify >/dev/null; then xcbeautify --quiet; else cat; fi; }

udid=$("$root/scripts/sim-udid.sh" "$sim_name")
xcrun simctl bootstatus "$udid" -b >/dev/null
appearance=$(xcrun simctl ui "$udid" appearance)
text_size=$(xcrun simctl ui "$udid" content_size)
put_back() {
  xcrun simctl ui "$udid" appearance "$appearance"
  xcrun simctl ui "$udid" content_size "$text_size"
  xcrun simctl status_bar "$udid" clear
}
trap put_back EXIT

echo "Building the app."
xcodebuild -project "$root/HabitPandaSwiftUI.xcodeproj" -scheme HabitPandaSwiftUI -destination "id=$udid" \
  -derivedDataPath "$out/app" build | pretty

echo "Building the harness."
(cd "$root/Benchmarks" && xcodegen generate --quiet)
harness=(-project "$root/Benchmarks/HabitPandaBenchmarks.xcodeproj" -scheme HabitPandaBenchmarks
  -destination "id=$udid" -derivedDataPath "$out/harness")
xcodebuild "${harness[@]}" build-for-testing | pretty

# A rerun with the same label replaces that run's screenshots, and only those.
rm -rf "${dest:?}" "${out:?}/runs"
mkdir -p "$dest" "$out/runs"
xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3
xcrun simctl uninstall "$udid" "$bundle"
xcrun simctl install "$udid" "$out/app/Build/Products/Debug-iphonesimulator/HabitPandaSwiftUI.app"

# walk <folder> <appearance> <text size> <test>
walk() {
  echo "$1: $4."
  mkdir -p "$dest/$1"
  xcrun simctl ui "$udid" appearance "$2"
  xcrun simctl ui "$udid" content_size "$3"
  TEST_RUNNER_SCREENS_DIR="$dest/$1" xcodebuild "${harness[@]}" test-without-building \
    -only-testing:"HabitPandaBenchmarks/ScreensWalk/$4" -resultBundlePath "$out/runs/$1-$4.xcresult" | pretty
}
walk light light large testFirstLaunch
walk light light large testEveryScreen
walk light light large testEveryMark
walk light light large testTheSkies
walk dark dark large testEveryScreen
walk dark dark large testEveryMark
walk dark dark large testTheSkies
walk largest-text light accessibility-extra-extra-extra-large testEveryScreen
walk largest-text light accessibility-extra-extra-extra-large testEveryMark

sets=(light dark largest-text)
{
  echo "<!DOCTYPE html><html lang=\"en\"><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width\">"
  echo "<title>HabitPanda screens, $(date +%Y-%m-%d) $label</title>"
  echo "<style>body{font:15px -apple-system,system-ui,sans-serif;margin:16px}table{border-collapse:collapse}"
  echo "th,td{padding:8px;vertical-align:top;text-align:left}img{width:240px;border:1px solid #8884;border-radius:16px}</style>"
  echo "<h1>HabitPanda screens, $(date +%Y-%m-%d) $label</h1><table><tr><th>Screen</th>"
  for set in "${sets[@]}"; do echo "<th>$set</th>"; done
  echo "</tr>"
  # Every name any of the sets has: the first launch is only in light, and what's longer than the screen at the largest
  # text size has more pictures there.
  find "$dest" -name '*.png' -exec basename {} .png \; | LC_ALL=C sort -u | while read -r name; do
    echo "<tr><th>$name</th>"
    for set in "${sets[@]}"; do
      if [[ -f "$dest/$set/$name.png" ]]; then
        echo "<td><a href=\"$set/$name.png\"><img src=\"$set/$name.png\" loading=\"lazy\" alt=\"$name, $set\"></a></td>"
      else
        echo "<td></td>"
      fi
    done
    echo "</tr>"
  done
  echo "</table></html>"
} >"$dest/index.html"
echo "Wrote $(find "$dest" -name '*.png' | wc -l | tr -d ' ') screenshots and $dest/index.html."
