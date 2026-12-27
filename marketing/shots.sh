#!/bin/zsh
# Saves ten pictures at 2880 x 1800:  shots.sh <light|dark> <icon file> <folder> [tilt|see|cards|objects]
# see, cards and objects (more.js) are drawn in light only.
cd "${0:h}"; v=$1 icon=$2 out=${3:a} s=${4:-tilt}; mkdir -p $out
one(){ d=$(mktemp -d); "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --user-data-dir=$d --no-first-run --hide-scrollbars --allow-file-access-from-files --force-device-scale-factor=2 --window-size=1440,900 --virtual-time-budget=4000 --screenshot=$out/GlassEdge-$(printf %02d $1).png "file://$PWD/strip.html?s=$s&v=$v&icon=$icon&shot=$1" >/dev/null 2>&1 & p=$!; for i in {1..60}; do kill -0 $p 2>/dev/null || break; sleep .3; done; kill $p 2>/dev/null; rm -rf $d }
for r in "1 2 3 4 5" "6 7 8 9 10"; do for n in ${=r}; do one $n & done; wait; done
