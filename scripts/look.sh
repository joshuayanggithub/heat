#!/bin/zsh
# Pictures of the main screens with ONE simulator and no test runner (light for the Mac). Uses the app that is already built.
# Usage: scripts/look.sh <folder> [light|dark] [text size] [screen ...]     Pictures: build-sim/look/<folder>/<screen>.png
set -u; cd "${0:A:h}/.."; P=$(cat build-sim/iphone-sim-id); D=build-sim/look/$1; L=${2:-light}; Z=${3:-large}; shift $(( $# < 3 ? $# : 3 )); mkdir -p $D
ID=com.joshuayanggithub.heat; T=(-strength-test -strength-seed -mobility-test -plan-test -body-test)
typeset -A S; S=(week "-tab week" activities "-tab activities -seed-game" strength "-tab strength" mobility "-tab mobility" body "-tab body"
  progress "-tab strength -strength-open progress" muscles "-tab strength -strength-open muscles" library "-tab strength -strength-open library"
  guide "-tab strength -strength-open guide back-squat" detail "-tab strength -strength-open detail" session "-tab strength -strength-open session"
  plans "-tab strength -strength-open plans" plan "-tab strength -strength-open plan even-traps"
  athletes "-tab strength -strength-open athletes" athlete "-tab strength -strength-open athlete ronaldo" athlete-plan "-tab strength -strength-open plan ronaldo")
xcrun simctl boot $P 2>/dev/null; xcrun simctl bootstatus $P -b >/dev/null
xcrun simctl install $P build-sim/dd/Build/Products/Debug-iphonesimulator/Heat.app
xcrun simctl ui $P appearance $L; xcrun simctl ui $P content_size $Z
for n in ${@:-${(k)S}}; do
  xcrun simctl launch --terminate-running-process $P $ID $T ${=S[$n]} >/dev/null 2>&1; sleep ${WAIT:-6}
  xcrun simctl io $P screenshot $D/$n.png >/dev/null 2>&1
done
xcrun simctl terminate $P $ID 2>/dev/null; xcrun simctl ui $P appearance light; xcrun simctl ui $P content_size large
[[ -n ${KEEP:-} ]] || xcrun simctl shutdown $P
ls $D
