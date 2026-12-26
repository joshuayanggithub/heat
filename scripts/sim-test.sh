#!/bin/zsh
# Runs Heat's simulator tests end to end, headless:
#   1. a paired iPhone + Apple Watch simulator pair (made once, ids kept in build-sim/)
#   2. watch UI test: permissions, Soccer, moving simulated GPS, Pause/Resume, End + confirm, "Saved … N GPS points"
#   3. iPhone UI tests: Health permission, a seeded game page, Start (opens the watch app), newest game has a route
# Usage: scripts/sim-test.sh      Results: build-sim/*.xcresult, logs build-sim/*-test.log
set -u
cd "${0:A:h}/.."
mkdir -p build-sim
xcodegen generate >/dev/null
P=$(cat build-sim/iphone-sim-id 2>/dev/null) || true
W=$(cat build-sim/watch-sim-id 2>/dev/null) || true
if [[ -z "${P:-}" ]] || ! xcrun simctl list devices | grep -q "$P"; then
  P=$(xcrun simctl create "Heat Test iPhone 16" com.apple.CoreSimulator.SimDeviceType.iPhone-16 \
      com.apple.CoreSimulator.SimRuntime.iOS-27-2); echo $P > build-sim/iphone-sim-id
fi
if [[ -z "${W:-}" ]] || ! xcrun simctl list devices | grep -q "$W"; then
  W=$(xcrun simctl create "Heat Test Watch" com.apple.CoreSimulator.SimDeviceType.Apple-Watch-SE-3-44mm \
      com.apple.CoreSimulator.SimRuntime.watchOS-27-2); echo $W > build-sim/watch-sim-id
  xcrun simctl pair $W $P
fi
xcrun simctl boot $P 2>/dev/null; xcrun simctl boot $W 2>/dev/null
xcrun simctl bootstatus $P -b >/dev/null; xcrun simctl bootstatus $W -b >/dev/null
# A walk around a 60 x 30 m pitch, repeated, at 3 m/s
python3 - > build-sim/waypoints.txt <<'P'
import math
lat0, lon0 = 51.55412, -0.02704   # centre of a pitch on Hackney Marshes, London (OSM way 294260274)
for rep in range(40):
    for (u, v) in [(-30,-15),(30,-15),(30,15),(-30,15),(0,0),(25,5),(-25,-5)]:
        print(f"{lat0 + v/111320:.7f},{lon0 + u/(111320*math.cos(math.radians(lat0))):.7f}")
P
# Build and install BOTH apps first, then grant location. If the phone still holds an older build, the pairing
# pushes its older watch app onto the watch after a new build number, and that resets location to "denied".
xcodebuild build-for-testing -project Heat.xcodeproj -scheme Heat -destination "id=$P" -derivedDataPath build-sim/dd \
  > build-sim/ios-build.log 2>&1
xcrun simctl install $P build-sim/dd/Build/Products/Debug-iphonesimulator/Heat.app
xcodebuild build-for-testing -project Heat.xcodeproj -scheme HeatWatch -destination "id=$W" -derivedDataPath build-sim/dd \
  > build-sim/watch-build.log 2>&1
sleep 20   # let the pairing settle before the watch app is installed directly
WAPP=build-sim/dd/Build/Products/Debug-watchsimulator/HeatWatch.app
xcrun simctl install $W "$WAPP"
# The watch keeps a companion app's location permission under the IPHONE app's ID (com.joshuayanggithub.heat),
# not the watch app's ID. A denied prompt there means "GPS off" on the watch, so grant that ID on the watch.
xcrun simctl privacy $W grant location-always com.joshuayanggithub.heat
LOC=$(plutil -convert xml1 -o - ~/Library/Developer/CoreSimulator/Devices/$W/data/Library/Caches/locationd/clients.plist 2>/dev/null \
  | grep -A3 "<key>icom.joshuayanggithub.heat:</key>" | grep -A1 Authorization | grep -o "[0-9]")
echo "watch location for Heat: ${LOC:-none} (2 or 4 = allowed, 1 = denied)"
xcrun simctl location $W start --speed=3 --interval=1 - < build-sim/waypoints.txt >/dev/null
rm -rf build-sim/watch-tests.xcresult build-sim/ios-tests.xcresult
xcodebuild test-without-building -project Heat.xcodeproj -scheme HeatWatch -destination "id=$W" -derivedDataPath build-sim/dd \
  -resultBundlePath build-sim/watch-tests.xcresult > build-sim/watch-test.log 2>&1; WS=$?
xcodebuild test-without-building -project Heat.xcodeproj -scheme Heat -destination "id=$P" -derivedDataPath build-sim/dd \
  -resultBundlePath build-sim/ios-tests.xcresult > build-sim/ios-test.log 2>&1; IS=$?
grep -hE "Test Case .*(passed|failed)|GPS LINE|SAVED|START MESSAGE|NEWEST ROW|MAP LABEL|FIELD|RECOVERY|SHARE|FORMAT|LIVE ROW|STRENGTH|watch location| error:" build-sim/watch-test.log build-sim/ios-test.log
xcrun simctl location $W clear >/dev/null
xcrun simctl terminate $W com.joshuayanggithub.heat.watchkitapp 2>/dev/null   # the Start test leaves a game running
echo "watch tests: $([[ $WS == 0 ]] && echo PASS || echo FAIL)   iPhone tests: $([[ $IS == 0 ]] && echo PASS || echo FAIL)"
[[ $WS == 0 && $IS == 0 ]]
