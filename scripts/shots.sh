#!/bin/bash
# Debug demo screenshots on the iPhone simulator: scripts/shots.sh <out-dir> [light|dark]
# Each shot: sport, map mode, scroll anchor.
set -e
cd "$(dirname "$0")/.."
P=$(cat build-sim/iphone-sim-id); OUT=${1:-build-sim/shots}; mkdir -p "$OUT"
xcrun simctl ui $P appearance ${2:-light}
xcodebuild -project Heat.xcodeproj -scheme Heat -configuration Debug -destination "id=$P" -derivedDataPath build-sim/dd build > build-sim/build.log 2>&1 || { grep " error:" build-sim/build.log | sort -u; exit 1; }
xcrun simctl install $P build-sim/dd/Build/Products/Debug-iphonesimulator/Heat.app
shot() { xcrun simctl terminate $P com.joshuayanggithub.heat 2>/dev/null || true
  xcrun simctl launch $P com.joshuayanggithub.heat -demo $1 -demo-mode $2 ${3:+-demo-at $3} ${4:+-demo-replay $4} $EXTRA >/dev/null
  sleep ${WAIT:-14}; xcrun simctl io $P screenshot "$OUT/$1-$2${3:+-$3}.png" >/dev/null 2>&1; }
while read -r a b c d; do [ -n "$a" ] && shot $a $b "${c/#-/}" $d; done <<< "${SHOTS:-soccer Heat
soccer Runs
soccer Replay - 900
soccer Heat stats
soccer Heat intensity
run Heat stats
basketball Runs}"
echo "$OUT"
