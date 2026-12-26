#!/bin/zsh
# Fast check that the iPhone and watch code compiles (apps and UI tests), with no Xcode build and no simulator.
cd "${0:A:h}/.."; R=0
check() {   # name, sdk, target, app folder, UI test folder
  local T=build-sim/typecheck-$1 SDK=$(xcrun --sdk $2 --show-sdk-path) X=$(xcrun --sdk $2 --show-sdk-platform-path)/Developer; mkdir -p $T
  local A=(-target $3 -sdk $SDK -swift-version 5)
  nice -n 15 xcrun swiftc $A -module-name HeatCore -emit-module -emit-module-path $T/HeatCore.swiftmodule -parse-as-library Packages/HeatCore/Sources/HeatCore/*.swift || return 1
  nice -n 15 xcrun swiftc $A -D DEBUG -I $T -typecheck $(find $4 -name '*.swift') 2>&1 | grep "error:" && R=1
  nice -n 15 xcrun swiftc $A -F $X/Library/Frameworks -I $X/usr/lib -typecheck $5/*.swift 2>&1 | grep "error:" && R=1
  echo "TYPECHECK $1 finished"
}
check phone iphonesimulator arm64-apple-ios17.0-simulator iOS/Heat iOS/HeatUITests || R=1
check watch watchsimulator arm64-apple-watchos10.0-simulator watchOS/HeatWatch watchOS/HeatWatchUITests || R=1
exit $R
