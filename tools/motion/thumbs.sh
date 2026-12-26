#!/bin/zsh
# Makes the small list picture (iOS/Heat/Figure/<id>.jpg) of each movement:  ./thumbs.sh [id ...]
cd "${0:A:h}"; F=../../iOS/Heat/Figure; T=$(mktemp -d); IDS=("$@"); (( $# )) || IDS=($(ls $F | grep "\.motion$" | grep -v "~" | sed "s/\.motion$//"))
for id in $IDS; do
  ../figure-shot/.build/release/figure-shot $F $id peak $T/x.png view 400 | grep -E "NO MOTION"
  ffmpeg -y -loglevel error -i $T/x.png -vf "crop=iw:iw,scale=168:168:flags=lanczos" -q:v 5 $F/$id.jpg
done; echo "THUMBS ${#IDS}"
