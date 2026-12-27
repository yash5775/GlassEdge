#!/bin/zsh
# Makes the flat film:  render.sh <folder for the parts> [scale]
# Scale 1 is 1920 x 1080 and scale 2 is 3840 x 2160. The result is GlassEdge-2D.mp4 in that folder.
# Parts that exist already are kept: delete them after changing film.js or tools.js.
# sound.m4a is the song (Mixkit) with the recorded sounds of ../sfx. sound.py makes it; after changing sound.py:
#   python3 -I sound.py <folder> && ffmpeg -y -i <folder>/sound.wav -af volume=2.5dB,aresample=192000,alimiter=limit=0.77:attack=1:release=60:level=0,aresample=48000 -c:a aac -b:a 256k -t 60 sound.m4a
out=${1:A}; k=${2:-1}; mkdir -p $out; cd "${0:A:h}"; export PAGE="2d/film.html?film&scale=$k&n=${SAMPLES:-16}"; n=6
one(){ [[ -s $out/part-$k-$1.mp4 ]] || { node ../shoot.mjs part $out/new-$k-$1.mp4 $k $(($1 * 10)) $(($1 * 10 + 10)) && mv $out/new-$k-$1.mp4 $out/part-$k-$1.mp4 } }
for w in 0 1; do ( for ((j = w; j < n; j += 2)); do one $j || one $j; done ) & done; wait
: > $out/parts-$k.txt; for ((i = 0; i < n; i++)); do [[ -s $out/part-$k-$i.mp4 ]] || { echo "Part $i is missing"; exit 1 }; echo "file 'part-$k-$i.mp4'" >> $out/parts-$k.txt; done
ffmpeg -v error -y -f concat -i $out/parts-$k.txt -i sound.m4a -map 0:v -map 1:a -c copy -t 60 -movflags +faststart $out/GlassEdge-2D.mp4 || exit 1
ffprobe -v error -count_packets -show_entries stream=codec_name,width,height,r_frame_rate,duration,nb_read_packets -of csv=p=0 $out/GlassEdge-2D.mp4
