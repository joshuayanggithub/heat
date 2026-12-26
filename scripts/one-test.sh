#!/bin/zsh
# Builds the iPhone app and runs only the named UI tests on the Heat test iPhone, at low priority (the Mac is shared).
# Usage: scripts/one-test.sh testA [testB ...]     Screenshots go to build-sim/one/<name>.png
set -u; cd "${0:A:h}/.."; P=$(cat build-sim/iphone-sim-id)
xcodegen generate >/dev/null
nice -n 10 xcodebuild build-for-testing -project Heat.xcodeproj -scheme Heat -destination "id=$P" -derivedDataPath build-sim/dd -jobs 4 \
  > build-sim/ios-build.log 2>&1 || { grep -E "\.swift.* error:" build-sim/ios-build.log | sort -u | head -20; echo "BUILD FAILED"; exit 1; }
xcrun simctl boot $P 2>/dev/null; xcrun simctl bootstatus $P -b >/dev/null
rm -rf build-sim/one.xcresult build-sim/one; mkdir -p build-sim/one
nice -n 10 xcodebuild test-without-building -project Heat.xcodeproj -scheme Heat -destination "id=$P" -derivedDataPath build-sim/dd \
  -parallel-testing-enabled NO "${@/#/-only-testing:HeatUITests/HeatUITests/}" -resultBundlePath build-sim/one.xcresult > build-sim/one.log 2>&1; R=$?
grep -E "Test Case .*(passed|failed)|^[A-Z]+( [A-Z]+)?: | error:" build-sim/one.log | cut -c1-240
xcrun xcresulttool export attachments --path build-sim/one.xcresult --output-path build-sim/one >/dev/null 2>&1
python3 - <<'P'
import json, os
d = 'build-sim/one/'
if os.path.exists(d + 'manifest.json'):
    for t in json.load(open(d + 'manifest.json')):
        for a in t['attachments']:
            n = a['suggestedHumanReadableName']
            if n.endswith('.png'): os.replace(d + a['exportedFileName'], d + n.split('_')[0] + '.png')
P
echo "tests: $([[ $R == 0 ]] && echo PASS || echo FAIL)"; exit $R
