#!/bin/zsh
# Three stills of one frame for a check:  ./new_stills.sh squat 60 [samples] [scale%]
cd "${0:A:h}"; B=/Applications/Blender.app/Contents/MacOS/Blender; EX=$1; F=$2; N=$(printf %04d $F)
nice -n 12 $B -b -t 3 --factory-startup out/anatomy.blend --python-exit-code 1 --python $EX.py > out/$EX.log 2>&1 || { grep -E "Error|line " out/$EX.log; exit 1; }
mkdir -p out/new; for c in CamFront CamSide CamBack; do rm -f out/new/${c}_$N.png
  HEAT_SAMPLES=${3:-16} nice -n 12 $B -b -t 3 out/$EX.blend --python render.py -- $PWD/out/new $c $F $F 1 ${4:-60} > out/new.log 2>&1; done
ffmpeg -y -loglevel error -i out/new/CamFront_$N.png -i out/new/CamSide_$N.png -i out/new/CamBack_$N.png -filter_complex hstack=3 out/new/${EX}_$N.png; echo out/new/${EX}_$N.png
