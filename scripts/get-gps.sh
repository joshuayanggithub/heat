#!/bin/zsh
# Copies all GPS paths from Heat on the iPhone to this Mac: GPX files and index.csv. The iPhone must be unlocked.
# Usage: HEAT_DEVICE=<UDID> scripts/get-gps.sh [folder]   (or write the UDID in ~/.config/heat/device)     Prints counts only, no positions.
set -u; cd "${0:A:h}"
D=${HEAT_DEVICE:-$(cat ~/.config/heat/device 2>/dev/null)}; [[ -n $D ]] || { echo "Set HEAT_DEVICE to the UDID of your iPhone (xcrun devicectl list devices)."; exit 1; }
 APP=com.joshuayanggithub.heat; OUT=${1:-$HOME/Downloads/heat-gps-$(date +%Y-%m-%d_%H%M)}
[[ -e $OUT ]] && { echo "$OUT exists already"; exit 1; }
T=$(mktemp -d); trap 'rm -rf $T' EXIT; BEGAN=$(date +%s)
xcrun devicectl device process launch --terminate-existing --device $D $APP -- -export-gps $BEGAN > $T/log 2>&1 || { tail -5 $T/log; echo "Could not start Heat. Unlock the iPhone and try again."; exit 1; }
for i in {1..60}; do
  sleep 3; rm -rf $T/got
  xcrun devicectl device copy from --device $D --domain-type appDataContainer --domain-identifier $APP --source tmp/heat-gps --destination $T/got > $T/log 2>&1 || continue
  F=$T/got/done-$BEGAN; [[ -e $F ]] || continue                    # written last, by this run only
  [[ -s $F ]] && { cat $F; echo; exit 1; }
  rm $F; mkdir -p ${OUT:h}; mv $T/got $OUT; echo "Files: $OUT"
  python3 -I check_gps.py $OUT; exit $?
done
tail -5 $T/log; echo "No complete export in time."; exit 1
