#!/bin/zsh
# Makes the pictures and GIFs of the README (docs/media) on ONE simulator, with made-up data only. Uses the app that is already built.
# Usage: scripts/media.sh [name ...]     Names: the keys of S (pictures) and G (GIFs) below.
set -u; cd "${0:A:h}/.."; P=$(cat build-sim/iphone-sim-id); ID=com.joshuayanggithub.heat; D=docs/media; mkdir -p $D
T=(-strength-test -strength-seed -mobility-test -plan-test -body-test)
typeset -A S; S=(game-heat "-demo soccer -demo-mode Heat" game-runs "-demo soccer -demo-mode Runs" game-stats "-demo soccer -demo-mode Heat -demo-at stats"
  game-run "-demo run -demo-mode Runs" game-pickleball "-demo pickleball -demo-mode Heat"
  game-basketball "-demo basketball -demo-mode Runs" week "-tab week" strength "-tab strength" mobility "-tab mobility" body "-tab body"
  progress "-tab strength -strength-open progress" plans "-tab strength -strength-open plans" guide "-tab strength -strength-open guide back-squat"
  athletes "-tab strength -strength-open athletes")
typeset -A G; G=(replay "-demo soccer -demo-mode Replay -demo-replay 880 -demo-play" exercise "-figure back-squat -figure-play"
  mobility "-figure worlds-greatest-stretch -figure-play" jump "-figure box-jump -figure-play")
xcrun simctl boot $P 2>/dev/null; xcrun simctl bootstatus $P -b >/dev/null
xcrun simctl install $P build-sim/dd/Build/Products/Debug-iphonesimulator/Heat.app
xcrun simctl ui $P appearance light; xcrun simctl status_bar $P override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
# made-up body numbers for the Body tab
A=$(xcrun simctl get_app_container $P $ID data)/Library/Application\ Support; mkdir -p $A
python3 -I - "$A/body-test.json" <<'P'
import json, sys, datetime, uuid
now = datetime.datetime.now(datetime.timezone.utc)
E = [{"id": str(uuid.UUID(int=k + 1)).upper(), "date": (now - datetime.timedelta(days=14 * (6 - k), hours=1)).strftime("%Y-%m-%dT%H:%M:%SZ"),
      "values": {"weight": 66 - .6 * k, "bodyFat": 27 - .7 * k, "waist": 76 - .6 * k}} for k in range(7)]
json.dump({"entries": E, "heightCm": 165, "sex": "female", "lengthUnit": "in"}, open(sys.argv[1], "w"))
P
calm() { for i in {1..90}; do (( $(sysctl -n vm.loadavg | awk '{print int($2)}') < ${MAXLOAD:-40} )) && return; sleep 10; done }     # a busy Mac gives blank or jerky pictures
names=(${@:-${(k)S} ${(k)G/%/.gif}})
for n in $names; do
  calm
  if [[ $n == *.gif ]]; then
    k=${n%.gif}; V=$(mktemp -d)/v.mp4
    xcrun simctl launch --terminate-running-process $P $ID $T ${=G[$k]} >/dev/null 2>&1; sleep ${WAIT:-10}
    xcrun simctl io $P recordVideo --codec h264 --force $V >/dev/null 2>&1 & R=$!; sleep ${LEN:-9}; kill -INT $R; wait $R 2>/dev/null
    Y="(ih-iw*1.3)/2"; [[ $k == replay ]] && Y="ih*0.185"            # the part with the figure or the map
    nice -n 10 ffmpeg -v error -y -i $V -vf "crop=iw:iw*1.3:0:$Y,fps=${FPS:-12},scale=300:-2:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" $D/$n
  else
    xcrun simctl launch --terminate-running-process $P $ID $T ${=S[$n]} >/dev/null 2>&1; F=$(mktemp -d)/s.png
    for try in 1 2 3; do sleep ${WAIT:-10}; xcrun simctl io $P screenshot $F >/dev/null 2>&1; (( $(stat -f %z $F) > 150000 )) && break; done     # a blank page is small
    C=; [[ $n == body ]] && C="crop=iw:iw*1.78:0:0,"                                                                           # no body numbers in the picture
    ffmpeg -v error -y -i $F -vf "${C}scale=600:-2:flags=lanczos" -map_metadata -1 $D/$n.png
  fi
  ls -la $D/$n* | awk '{print $5, $9}'
done
xcrun simctl terminate $P $ID 2>/dev/null; xcrun simctl status_bar $P clear
[[ -n ${KEEP:-} ]] || xcrun simctl shutdown $P
