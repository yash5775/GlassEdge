#!/bin/zsh
# Renders long strips for the options page:  render.sh <scale> <style-version>...
cd "${0:h}"; k=$1; shift; out=${OUT:-$PWD/strips}; mkdir -p $out
for s in "$@"; do ( n=10; [[ $s == edge* || $s == desk* ]] && n=8; d=$(mktemp -d); "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --user-data-dir=$d --no-first-run --hide-scrollbars --allow-file-access-from-files --force-device-scale-factor=$k --window-size=$((n*1440)),900 --virtual-time-budget=4000 --screenshot=$out/$s.png "file://$PWD/strip.html?s=${s%-*}&v=${s#*-}" >/dev/null 2>&1 & p=$!; for i in {1..90}; do kill -0 $p 2>/dev/null || break; sleep .4; done; kill $p 2>/dev/null; rm -rf $d ) & done; wait
