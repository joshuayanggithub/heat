#!/bin/bash
# A squat animation that follows a video, picture by picture. Nothing goes to the app: all files go to the work folder.
#   ./follow.sh <video> <work folder> <start s> <end s> <view: 0 front, 90 left side of the person> [first picture] [last picture]
# The video must show the full body with both feet, from a camera that does not move, with no text on the body.
# The work folder needs env/ (uv venv env; uv pip install --python env/bin/python numpy scipy pillow). Result: <work folder>/side.mp4
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); video=$(realpath "$1"); W=$(realpath "$2"); a=$3; b=$4; view=$5; first=${6:-0}; last=${7:-0}
shot=$here/../../figure-shot/.build/release/figure-shot; mkdir -p "$W/bin" "$W/fig" "$W/m_over" "$W/m_new" "$W/m_old"; cd "$W"
if [ ! -x bin/track ] || [ "$here/track.swift" -nt bin/track ]; then cp "$here/track.swift" bin/main.swift; swiftc -O bin/main.swift -o bin/track; fi
ffmpeg -y -loglevel error -threads 2 -i "$video" -an -c:v libx264 -crf 14 -pix_fmt yuv420p all.mp4
./bin/track all.mp4 all.json "$a" "$b" flat
python3 "$here/clip.py" all.mp4 all.json "$a" "$b" rep.mp4 | tee clip.log
./bin/track rep.mp4 rep.json 0 1e9 flat
# the centre of the lens is the centre of the full picture, not of the box
centre=$(python3 -c "
import json,re; d=json.load(open('all.json')); w,h,x,y=map(int,re.search(r'box (\d+) x (\d+) at (\d+),(\d+)',open('clip.log').read()).groups()); print(f\"{(d['width']/2-x)*960/h:.0f},{(d['height']/2-y)*960/h:.0f}\")")
env/bin/python "$here/fit.py" rep.json fit.json --view="$view" --centre="$centre"
ln -sf "$here/../../../iOS/Heat/Figure/figure.bin" "$here/../../../iOS/Heat/Figure/back-squat.motion" fig/
(cd "$here/.." && FIT=$W/fit.json FIRST=$first LAST=$last CHECK=1 HEAT_OUT=$W/fig /Applications/Blender.app/Contents/MacOS/Blender -b -t 1 --factory-startup out/rig.blend --python-exit-code 1 --python video/squat_test.py --) > angles.log 2>&1 || { tail -20 angles.log; exit 1; }
grep MOVE angles.log; env/bin/python "$here/measure.py" fit.json angles.log "$first"
read -r w h fps turn <<< "$(python3 -c "import json,math; d=json.load(open('fit.json')); print(d['width'],d['height'],d['fps'],round(math.degrees(d['camera']['yaw'])))")"; n=$(grep -c ANGLE angles.log)
rm -f m_over/*.png m_new/*.png m_old/*.png
"$shot" movie fig back-squat-video back-squat m_over fit.json "$w" "$h" "$fps" "$n" & p1=$!
"$shot" movie fig back-squat-video back-squat m_new "$turn" "$w" "$h" "$fps" "$n" & p2=$!
"$shot" movie fig back-squat back-squat m_old "$turn" "$w" "$h" "$fps" "$n" & p3=$!
wait $p1; wait $p2; wait $p3
env/bin/python - "$w" <<'P'
import sys
from PIL import Image, ImageDraw, ImageFont
w = int(sys.argv[1]); im = Image.new('RGB', (w * 4, 60), (16, 18, 22)); d = ImageDraw.Draw(im); f = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 30)
for k, t in enumerate(('Video', 'New figure on the video', 'New figure', 'Old figure')): d.text((w * k + w / 2, 30), t, font=f, fill='white', anchor='mm')
im.save('label.png')
P
ffmpeg -y -loglevel error -threads 2 -i rep.mp4 -framerate "$fps" -i m_over/%04d.png -framerate "$fps" -i m_new/%04d.png -framerate "$fps" -i m_old/%04d.png -i label.png -filter_complex \
 "[0:v]trim=start_frame=$first:end_frame=$((first + n)),setpts=PTS-STARTPTS,split[v][u];[1:v]format=rgba,colorchannelmixer=aa=0.6[o];[u][o]overlay=shortest=1[q];[2:v]format=yuv420p[a];[3:v]format=yuv420p[b];[v][q][a][b]hstack=4[r];[4:v][r]vstack,loop=2:$n:0,scale=1600:-2" -c:v libx264 -crf 20 -pix_fmt yuv420p -movflags +faststart side.mp4
echo "SAVED $W/side.mp4"
