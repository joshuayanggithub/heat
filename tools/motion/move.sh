#!/bin/zsh
# Builds movements and, with -p, a picture of each:   ./move.sh [-p] moves/legs.py [id ...]
# The picture out/check/<id>.png has two rows (start and end position) and three views (the chosen view, side, back).
cd "${0:A:h}"; mkdir -p out/check
# at most 3 jobs at a time: the Mac is shared, and several authors work in parallel (the file name chooses the place in the queue)
[[ -z ${HEAT_LOCKED:-} ]] && exec env HEAT_LOCKED=1 /usr/bin/lockf -k out/check/.lock$(( $(print -r -- "$*" | cksum | cut -d' ' -f1) % 3 )) "$PWD/move.sh" "$@"
PIC=0; [[ ${1:-} == -p ]] && { PIC=1; shift }
F=$1; shift; mkdir -p out/check
nice -n 12 /Applications/Blender.app/Contents/MacOS/Blender -b -t 1 --factory-startup out/rig.blend --python-exit-code 1 --python $F -- "$@" 2>&1 | grep -vE "^Blender|^Read|^$|^Info" | tee out/check/last-${F:t:r}.log
(( PIC )) || exit 0
for id in $(grep -oE "^MOVE [a-z0-9~_-]+" out/check/last-${F:t:r}.log | cut -d' ' -f2); do ../figure-shot/.build/release/figure-shot ../../iOS/Heat/Figure $id 0,peak out/check/$id.png view,90,200 460 | grep -v LOADED; done
