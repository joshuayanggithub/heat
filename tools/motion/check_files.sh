#!/bin/zsh
# The files in the app must be exactly the movements and mistakes in moves/*.py, each correct movement with a list picture.  ./check_files.sh
cd "${0:A:h}"; F=../../iOS/Heat/Figure
A=$( (grep -hoE '^mistake\("[a-z0-9-]+", [0-9]+' moves/*.py | sed 's/mistake("//;s/", /~/'; grep -hoE '^@movement\("[a-z0-9-]+' moves/*.py | cut -d'"' -f2) | sort)
D=$(diff <(echo $A) <(ls $F | sed -n 's/\.motion$//p' | sort)); P=$(diff <(echo $A | grep -v '~') <(ls $F | sed -n 's/\.jpg$//p' | sort))
[[ -z $D$P ]] && echo "FILES OK: $(echo $A | wc -l | tr -d ' ')" || { echo "FILES WRONG (< missing, > extra)"; echo "$D"; echo "$P"; exit 1; }
