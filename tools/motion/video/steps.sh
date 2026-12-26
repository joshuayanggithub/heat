#!/bin/bash
# The three movements of steps_test.py: fit, build, measure, and a side-by-side clip. Nothing goes to the app.
#   ./steps.sh <work folder> [lunge] [row] [jump]
# <work folder>/w_<name>/all.mp4 is the cut of the video and all.json its track (bin/track all.mp4 all.json 0 99 flat). The folder needs env/, see follow.sh.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); export WORK=$(realpath "$1"); shift; shot=$here/../../figure-shot/.build/release/figure-shot; app=$here/../../../iOS/Heat/Figure
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1; mkdir -p "$WORK/fig"; ln -sf "$app/figure.bin" "$WORK/fig/"
one() { # name, app id, the settings of the fit, first picture of the movement in the video, in the fit, left side of the crop (part of the width)
  local n=$1 id=$2 opt=$3 a=$4 k=$5 x=$6 w=960 h=540; local D=$WORK/w_$n; cp "$app/$id.motion" "$WORK/fig/"
  nice "$WORK/env/bin/python" "$here/fit_steps.py" "$D/all.json" "$D/fit.json" $opt > "$D/fit.log"
  (cd "$here/.." && CHECK=1 HEAT_OUT=$WORK/fig nice /Applications/Blender.app/Contents/MacOS/Blender -b -t 1 --factory-startup out/rig.blend --python-exit-code 1 --python video/steps_test.py -- "$id-video") > "$D/angles.log" 2>&1 || { tail -20 "$D/angles.log"; exit 1; }
  local c fps yaw; c=$(grep -c ^ANGLE "$D/angles.log"); read -r fps yaw <<< "$(python3 -c "import json,math; d=json.load(open('$D/fit.json')); print(d['fps'], round(math.degrees(d['camera']['yaw'])))")"
  rm -rf "$D"/m_*; mkdir -p "$D/m_over" "$D/m_new" "$D/m_old"
  "$shot" movie "$WORK/fig" "$id-video" "$id" "$D/m_over" "$D/fit.json" $w $h "$fps" "$c" > /dev/null; "$shot" movie "$WORK/fig" "$id-video" "$id" "$D/m_new" "$yaw" 480 $h "$fps" "$c" > /dev/null; "$shot" movie "$WORK/fig" "$id" "$id" "$D/m_old" "$yaw" 480 $h "$fps" "$c" > /dev/null
  "$WORK/env/bin/python" - "$D/label.png" <<'P'
import sys
from PIL import Image, ImageDraw, ImageFont
im = Image.new('RGB', (1920, 40), (16, 18, 22)); d = ImageDraw.Draw(im); f = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 22)
for k, t in enumerate(('Video', 'New figure on the video', 'New figure', 'Old figure')): d.text((480 * k + 240, 20), t, font=f, fill='white', anchor='mm')
im.save(sys.argv[1])
P
  nice ffmpeg -y -loglevel error -threads 2 -i "$D/all.mp4" -framerate "$fps" -i "$D/m_over/%04d.png" -framerate "$fps" -i "$D/m_new/%04d.png" -framerate "$fps" -i "$D/m_old/%04d.png" -i "$D/label.png" -filter_complex \
   "[0:v]trim=start_frame=$a:end_frame=$((a + c)),setpts=PTS-STARTPTS,scale=$w:$h,split[v][u];[1:v]format=rgba,colorchannelmixer=aa=0.6[o];[u][o]overlay=shortest=1,crop=480:$h:iw*$x:0[q];[v]crop=480:$h:iw*$x:0[p];[2:v]format=yuv420p[n];[3:v]format=yuv420p[b];[p][q][n][b]hstack=4[r];[4:v][r]vstack,loop=1:$c:0" -c:v libx264 -crf 21 -pix_fmt yuv420p -movflags +faststart "$D/side.mp4"
  echo "== $n"; grep cost "$D/fit.log" | cut -c1-90; grep -E '^MOVE|^   !' "$D/angles.log"; "$WORK/env/bin/python" "$here/measure.py" "$D/fit.json" "$D/angles.log" "$k" 2>/dev/null | grep -v nan
}
for n in ${@:-lunge row jump}; do case $n in
  lunge) one lunge forward-lunge "--view -80 --from 126 --to 284 --lean 8 --front L:150-246" 131 5 .17 & ;;
  row) one row barbell-row "--view 45 --hands bar --feet level --from 40 --to 110 --lean 45" 43 3 .13 & ;;
  jump) one jump split-squat-jump "--view -50 --from 8 --to 180 --lean 20" 22 14 .1 & ;; esac; done
for j in $(jobs -p); do wait "$j"; done
