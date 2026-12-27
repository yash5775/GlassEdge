#!/bin/zsh
# Makes the film:  render.sh <folder for the parts> [scale] [voice.wav]
# Scale 1 is 1920 x 1080 and scale 2 is 3840 x 2160. The result is GlassEdge.mp4 in that folder.
# Pictures that exist already are kept: delete the parts after changing film.html.
out=${1:A}; k=${2:-1}; voice=${3:+${3:A}}; mkdir -p $out; cd "${0:A:h}"
parts=(0 3.4 6.6 10.8 14.6 18.6 23 26.95 30.5 34 37.6 41.2 44.6 48.4 52.6 57); jobs=(); count=$(($#parts - 1))
for i in {1..$count}; do [[ -s $out/part-$k-$i.mp4 ]] || jobs+=($i); done
one(){ node shoot.mjs part $out/new-$k-$1.mp4 $k $parts[$1] $parts[$1+1] && mv $out/new-$k-$1.mp4 $out/part-$k-$1.mp4 }
n=${CAMERAS:-2}; for ((w = 1; w <= n; w++)); do ( for ((j = w; j <= $#jobs; j += n)); do one $jobs[j] || one $jobs[j]; done ) & done; wait
: > $out/parts-$k.txt; for i in {1..$count}; do [[ -s $out/part-$k-$i.mp4 ]] || { echo "Part $i is missing"; exit 1 }; echo "file 'part-$k-$i.mp4'" >> $out/parts-$k.txt; done
${PYTHON:-python3} -I sound.py $out || exit 1
# Four times as many samples, so that the limiter sees the peaks between them too.
top="aresample=192000,alimiter=limit=0.8:attack=1:release=60:level=0,aresample=48000"
if [[ -n $voice ]]; then # The effects step back while someone speaks.
  mix="[1]volume=3dB[e];[2]aresample=48000,aformat=channel_layouts=stereo,asplit[v1][v2];[e][v1]sidechaincompress=threshold=0.03:ratio=3:attack=40:release=300:makeup=1[d];[d][v2]amix=2:normalize=0,loudnorm=I=-15:TP=-1.5:LRA=11,${top}[a]"; in=(-i $voice)
else mix="[1]volume=14dB,${top}[a]"; in=(); fi
ffmpeg -v error -y -f concat -i $out/parts-$k.txt -i $out/effects.wav $in -filter_complex "$mix" -map 0:v -map "[a]" -c:v copy -c:a aac -b:a 256k -movflags +faststart $out/GlassEdge.mp4 || exit 1
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,duration -of csv=p=0 $out/GlassEdge.mp4
