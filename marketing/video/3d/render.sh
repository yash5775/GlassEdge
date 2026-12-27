#!/bin/zsh
# Makes the 3D film:  render.sh <folder for the parts> [scale] [voice.wav]
# Scale 1 is 1920 x 1080 and scale 2 is 3840 x 2160. The result is GlassEdge-3D.mp4 in that folder.
# Pictures that exist already are kept: delete the parts after changing film.js.
out=${1:A}; k=${2:-1}; voice=${3:+${3:A}}; mkdir -p $out; cd "${0:A:h}"
# The film is cut where the song has a bar, so the parts begin at bars too. A bar is 240 / 130 seconds.
bars=(0 2 4 6 8 10 11 12 13 14.5 16 17 18 19 20.5 22 24 26 27.5 28.75 30.5 32.5); jobs=(); count=$(($#bars - 1)); parts=()
for b in $bars; do parts+=($(( b * 240.0 / 130.0 ))); done
for i in {1..$count}; do [[ -s $out/part-$k-$i.mp4 ]] || jobs+=($i); done
export PAGE="3d/film.html?film&scale=$k&n=${SAMPLES:-24}"
one(){ node ../shoot.mjs part $out/new-$k-$1.mp4 $k $parts[$1] $parts[$1+1] && mv $out/new-$k-$1.mp4 $out/part-$k-$1.mp4 }
n=${CAMERAS:-2}; for ((w = 1; w <= n; w++)); do ( for ((j = w; j <= $#jobs; j += n)); do one $jobs[j] || one $jobs[j]; done ) & done; wait
: > $out/parts-$k.txt; for i in {1..$count}; do [[ -s $out/part-$k-$i.mp4 ]] || { echo "Part $i is missing"; exit 1 }; echo "file 'part-$k-$i.mp4'" >> $out/parts-$k.txt; done
[[ -n $PICTURES ]] && exit 0
${PYTHON:-python3} -I sound.py $out || exit 1
# Four times as many samples, so that the limiter sees the peaks between them too.
top="aresample=192000,alimiter=limit=0.77:attack=1:release=60:level=0,aresample=48000"
if [[ -n $voice ]]; then # The song steps back while someone speaks.
  mix="[1]volume=-1dB[m];[2]aresample=48000,aformat=channel_layouts=stereo,loudnorm=I=-16:TP=-2:LRA=11,aresample=48000,asplit[v1][v2];[m][v1]sidechaincompress=threshold=0.02:ratio=5:attack=30:release=350:makeup=1[d];[d][v2]amix=2:normalize=0,${top}[a]"; in=(-i $voice)
else mix="[1]volume=2.5dB,${top}[a]"; in=(); fi
ffmpeg -v error -y -f concat -i $out/parts-$k.txt -i $out/sound.wav $in -filter_complex "$mix" -map 0:v -map "[a]" -c:v copy -c:a aac -b:a 256k -t 60 -movflags +faststart $out/GlassEdge-3D.mp4 || exit 1
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,duration -of csv=p=0 $out/GlassEdge-3D.mp4
