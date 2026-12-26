#!/bin/zsh
# Builds both apps and runs only the named watch UI tests on the Heat test pair, at low priority (the Mac is shared).
# Usage: scripts/watch-test.sh testA [testB ...] [-- iPhoneTestAfterwards ...]     Screenshots: build-sim/watch/<name>.png
set -u; cd "${0:A:h}/.."; P=$(cat build-sim/iphone-sim-id); W=$(cat build-sim/watch-sim-id)
WT=(); PT=(); T=w; for a in "$@"; do [[ $a == -- ]] && { T=p; continue }; [[ $T == w ]] && WT+=(-only-testing:HeatWatchUITests/HeatWatchUITests/$a) || PT+=(-only-testing:HeatUITests/HeatUITests/$a); done
xcodegen generate >/dev/null
for x in "Heat $P ios" "HeatWatch $W watch"; do s=(${=x})
  nice -n 10 xcodebuild build-for-testing -project Heat.xcodeproj -scheme $s[1] -destination "id=$s[2]" -derivedDataPath build-sim/dd -jobs 3 > build-sim/$s[3]-build.log 2>&1 \
    || { grep -E "\.swift.* error:" build-sim/$s[3]-build.log | sort -u | head; echo "BUILD FAILED"; exit 1; }
done
xcrun simctl boot $P 2>/dev/null; xcrun simctl boot $W 2>/dev/null; xcrun simctl bootstatus $P -b >/dev/null; xcrun simctl bootstatus $W -b >/dev/null
xcrun simctl install $P build-sim/dd/Build/Products/Debug-iphonesimulator/Heat.app; sleep 15
xcrun simctl install $W build-sim/dd/Build/Products/Debug-watchsimulator/HeatWatch.app
xcrun simctl privacy $W grant location-always com.joshuayanggithub.heat          # see sim-test.sh
[[ -f build-sim/waypoints.txt ]] && xcrun simctl location $W start --speed=3 --interval=1 - < build-sim/waypoints.txt >/dev/null
rm -rf build-sim/watch.xcresult build-sim/watch build-sim/after.xcresult; mkdir -p build-sim/watch
nice -n 10 xcodebuild test-without-building -project Heat.xcodeproj -scheme HeatWatch -destination "id=$W" -derivedDataPath build-sim/dd $WT -resultBundlePath build-sim/watch.xcresult > build-sim/watch-test.log 2>&1; R=$?
if (( $#PT )); then nice -n 10 xcodebuild test-without-building -project Heat.xcodeproj -scheme Heat -destination "id=$P" -derivedDataPath build-sim/dd $PT -resultBundlePath build-sim/after.xcresult > build-sim/after.log 2>&1 || R=1; fi
grep -hE "Test Case .*(passed|failed)|^[A-Z]+( [A-Z]+)?: | error:" build-sim/watch-test.log build-sim/after.log 2>/dev/null | grep -vE "STATE|SHEET BUTTONS" | cut -c1-240
for b in watch after; do [[ -d build-sim/$b.xcresult ]] && { mkdir -p build-sim/watch/$b; xcrun xcresulttool export attachments --path build-sim/$b.xcresult --output-path build-sim/watch/$b >/dev/null 2>&1; }; done
python3 - <<'P'
import json, os
for d in ('build-sim/watch/watch/', 'build-sim/watch/after/'):
    if os.path.exists(d + 'manifest.json'):
        for t in json.load(open(d + 'manifest.json')):
            for a in t['attachments']:
                n = a['suggestedHumanReadableName']
                if n.endswith('.png') and os.path.exists(d + a['exportedFileName']): os.replace(d + a['exportedFileName'], 'build-sim/watch/' + n.split('_')[0] + '.png')
P
xcrun simctl shutdown $W; xcrun simctl shutdown $P
echo "tests: $([[ $R == 0 ]] && echo PASS || echo FAIL)"; exit $R
