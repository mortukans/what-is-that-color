#!/bin/bash
# Owner's Mac mini: unit tests, then every screen on the smallest and the largest iPhone. Push a commit to
# refs/heads/mac-test/<name>. Uses only simulators made here and deletes them at the end.
set -uo pipefail
cd "$(dirname "$0")/.."
CREATED=(); FAILED=""
cleanup() { for id in "${CREATED[@]:-}"; do [ -n "$id" ] && { xcrun simctl shutdown "$id"; xcrun simctl delete "$id"; } >/dev/null 2>&1; done; }
trap cleanup EXIT
{ git rev-parse HEAD; git rev-parse HEAD:app; xcodebuild -version; } | tee "$RESULTS_DIR/BUILD-INFO.txt"
RT=$(xcrun simctl list runtimes -j | python3 -c "import json,sys; r=[x for x in json.load(sys.stdin)['runtimes'] if x.get('isAvailable') and x.get('platform')=='iOS']; r.sort(key=lambda x:[int(p) for p in x['version'].split('.')]); print(r[-1]['identifier'])")
(cd app && xcodegen generate) || exit 1
X=(-project app/WhatColor.xcodeproj -scheme WhatColor -configuration Debug -derivedDataPath "$DERIVED_DATA" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO)
xcodebuild build-for-testing "${X[@]}" -destination "id=$SIMULATOR_ID" > "$RESULTS_DIR/build.log" 2>&1
grep -E "error:|warning: .*(deprecated|unused)" "$RESULTS_DIR/build.log" | sort -u | head -60
grep -qF "** TEST BUILD SUCCEEDED **" "$RESULTS_DIR/build.log" || exit 1
run() { # label, simulator, what
  xcodebuild test-without-building "${X[@]}" -destination "id=$2" "-only-testing:$3" > "$RESULTS_DIR/$1.log" 2>&1 || FAILED="$FAILED $1"
  grep -E "error:|Test Case .* (passed|failed)|TIMING|Executed [0-9]+ tests" "$RESULTS_DIR/$1.log" | sort -u | tee "$RESULTS_DIR/$1-summary.txt"
}
run unit "$SIMULATOR_ID" WhatColorTests
screens() { # label, device types to try
  local label=$1 id=""; shift
  for t in "$@"; do id=$(xcrun simctl create "WhatColor-$label-$$" "com.apple.CoreSimulator.SimDeviceType.$t" "$RT" 2>/dev/null) && break; done
  [ -n "$id" ] || { echo "no simulator for $label"; FAILED="$FAILED $label"; return; }
  CREATED+=("$id"); echo "$label: $t $RT" >> "$RESULTS_DIR/BUILD-INFO.txt"
  xcrun simctl boot "$id"; xcrun simctl bootstatus "$id" -b >/dev/null
  mkdir -p "$RESULTS_DIR/$label"
  export TEST_RUNNER_SCREENSHOT_DIR="$RESULTS_DIR/$label"
  run "ui-$label" "$id" WhatColorUITests/ScreensUITests
  for f in "$RESULTS_DIR/$label"/*.png; do sips -Z 1100 -s format jpeg -s formatOptions 80 "$f" --out "${f%.png}.jpg" >/dev/null 2>&1 && rm "$f"; done
  xcrun simctl shutdown "$id" >/dev/null 2>&1
}
screens small iPhone-SE-3rd-generation iPhone-17e iPhone-16e
screens large iPhone-17-Pro-Max iPhone-16-Pro-Max
echo "failed:${FAILED:- none}" | tee "$RESULTS_DIR/RESULT.txt"
[ -z "$FAILED" ]
