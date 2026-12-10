#!/usr/bin/env bash
# Measures HabitPanda on synthetic data (BenchmarkData) in the simulator's own store and writes a report to
# Benchmarks/Results. For each data size there are two passes: one counts the SQL each action sends (Core Data's SQL
# log), the other measures the app's CPU time and memory with XCTest metrics, without the log's overhead. The app is
# built optimized (-O) and keeps DEBUG, which the seeding needs. The phone is never touched.
# Usage: bench.sh <simulator name> "<years ...>" <label>
set -euo pipefail
sim_name=$1
years_list=$2
label=$3
root=$(cd "$(dirname "$0")/.." && pwd)
out=$root/build/bench
run=$out/runs/$(date +%Y%m%dT%H%M%S)
mkdir -p "$run" "$root/Benchmarks/Results"
pretty() { if command -v xcbeautify >/dev/null; then xcbeautify --quiet; else cat; fi; }

udid=$("$root/scripts/sim-udid.sh" "$sim_name")
xcrun simctl bootstatus "$udid" -b >/dev/null

echo "Building the app, optimized."
xcodebuild -project "$root/HabitPandaSwiftUI.xcodeproj" -scheme HabitPandaSwiftUI -destination "id=$udid" \
  -derivedDataPath "$out/app" SWIFT_OPTIMIZATION_LEVEL=-O build | pretty
xcrun simctl install "$udid" "$out/app/Build/Products/Debug-iphonesimulator/HabitPandaSwiftUI.app"

echo "Building the harness."
(cd "$root/Benchmarks" && xcodegen generate --quiet)
harness=(-project "$root/Benchmarks/HabitPandaBenchmarks.xcodeproj" -scheme HabitPandaBenchmarks
  -destination "id=$udid" -derivedDataPath "$out/harness")
xcodebuild "${harness[@]}" build-for-testing | pretty

logpid=""
trap '[[ -n "$logpid" ]] && kill "$logpid" 2>/dev/null || true' EXIT
for years in $years_list; do
  echo "$years years: counting SQL."
  xcrun simctl spawn "$udid" log stream --level debug --style ndjson --predicate \
    '(process == "HabitPandaSwiftUI" AND (subsystem == "com.apple.coredata" OR category == "benchmark"))
     OR subsystem == "nyc.tmn.HabitPandaBenchmarks"' >"$run/sql-$years.ndjson" 2>/dev/null &
  logpid=$!
  sleep 3
  TEST_RUNNER_BENCH_YEARS=$years xcodebuild "${harness[@]}" test-without-building \
    -only-testing:HabitPandaBenchmarks/QueryPass -resultBundlePath "$run/queries-$years.xcresult" | pretty
  sleep 3
  kill "$logpid"
  logpid=""

  echo "$years years: measuring CPU time and memory."
  TEST_RUNNER_BENCH_YEARS=$years xcodebuild "${harness[@]}" test-without-building \
    -only-testing:HabitPandaBenchmarks/TimingPass -resultBundlePath "$run/timing-$years.xcresult" | pretty
  xcrun xcresulttool get test-results metrics --path "$run/timing-$years.xcresult" >"$run/metrics-$years.json"
done

device=$(xcrun simctl list devices -j | jq -r --arg udid "$udid" '.devices | to_entries[]
  | (.key | sub(".*SimRuntime\\."; "") | sub("-"; " ") | gsub("-"; ".")) as $runtime
  | .value[] | select(.udid == $udid) | "\(.name) (\($runtime))"')
report=$root/Benchmarks/Results/$(date +%Y-%m-%d)-$label.md
python3 -I "$root/Benchmarks/report.py" "$run" "$years_list" "$label" \
  "$(git -C "$root" rev-parse --short HEAD)$(git -C "$root" diff --quiet HEAD -- HabitPandaSwiftUI || echo ' + uncommitted changes')" \
  "$device" "$(sysctl -n hw.model)" >"$report"
echo "Wrote $report (raw results in $run)."
