#!/bin/zsh
# One sheet with the main view (start and peak) of many movements:  ./sheet.sh <out.png> <columns> <id> ...
cd "${0:A:h}"/out/check; O=$1; C=$2; shift 2; T=$(mktemp -d); i=0
for id in "$@"; do ffmpeg -y -loglevel error -i $id.png -vf "crop=iw/3:ih:0:0,split[a][b];[a]crop=iw:ih/2:0:0[c];[b]crop=iw:ih/2:0:ih/2[d];[c][d]hstack,scale=420:-1" $T/$(printf %03d $i).png; ((i++)); done
ffmpeg -y -loglevel error -i $T/%03d.png -vf "tile=${C}x$(( (i + C - 1) / C ))" -frames:v 1 $O
