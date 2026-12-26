#!/bin/zsh
# Builds body.bin (-m) and makes the check picture out/check/body.png:  ./body_check.sh [-m] <zoom> <turns> <body> ...
cd "${0:A:h}"
[[ $1 == -m ]] && { shift; taskpolicy -c utility /Applications/Blender.app/Contents/MacOS/Blender -b -t 2 --python-exit-code 1 --python body_figure.py 2>&1 | grep -E "^(RELIEF|SAVED)|Error:|line " }
cd ../figure-shot; nice -n 12 swift build -c release --jobs 2 --scratch-path .build-body 2>&1 | grep -E "error|Build"
Z=$1; T=$2; shift 2; ZOOM=$Z .build-body/release/figure-shot body ../../iOS/Heat/Figure ../motion/out/check/body.png $T "$@"
