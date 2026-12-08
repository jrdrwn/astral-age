#!/usr/bin/env bash
# make_video.sh — builds video.mp4 and keyframes.jpg for the Astral Age pilot.
#
# Astral Age Sprint: One Minute of Star Magic (make.fun).
# A 60-second vertical (1080x1920) MP4, H.264 + AAC, as the pilot for an
# 80s New Age space magic fantasy series. Everything in it is original:
#   - visuals: 8 AI-generated scene images in assets/ (scene-1.webp .. scene-8.webp),
#     one per story beat, all drawn in the same 80s airbrush style with the same
#     lead character (the hooded traveller in a violet cloak, glowing cyan sigil).
#   - motion: a slow Ken Burns push-in on each scene, 1 s crossfades between scenes,
#     title cards burned in with ffmpeg drawtext.
#   - sound: an original synth-pad score, synthesized from sine waves with ffmpeg
#     (four chords, crossfaded, with echo and slow tremolo). No borrowed music.
#
# Run from the repository root:  ./make_video.sh
# Needs: ffmpeg + ffprobe on PATH. Writes video.mp4 and keyframes.jpg here.
set -euo pipefail
cd "$(dirname "$0")"

SCENE_LEN=8.4   # seconds per scene clip
XF=1            # crossfade seconds
FPS=30
W=1080
H=1920
TITLE_FONT=/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf
SUB_FONT=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf

# 1. Per-scene clips: slow Ken Burns zoom-in, 30 fps, 252 frames each.
#    (Skips a clip whose file already exists, so a re-run is cheap.)
for i in 1 2 3 4 5 6 7 8; do
  if [ -f "tmp-scene-$i.mp4" ]; then continue; fi
  ffmpeg -v error -y -framerate $FPS -loop 1 -t $SCENE_LEN -i "assets/scene-$i.webp" \
    -vf "scale=1296:2304,zoompan=z='min(1+0.0006*on,1.12)':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s=${W}x${H}:fps=$FPS,format=yuv420p" \
    -c:v libx264 -preset medium -crf 20 -frames:v 252 "tmp-scene-$i.mp4"
done

# 2. Crossfade the 8 clips (1 s fades) into one ~60 s video.
ffmpeg -v error -y \
  -i tmp-scene-1.mp4 -i tmp-scene-2.mp4 -i tmp-scene-3.mp4 -i tmp-scene-4.mp4 \
  -i tmp-scene-5.mp4 -i tmp-scene-6.mp4 -i tmp-scene-7.mp4 -i tmp-scene-8.mp4 \
  -filter_complex "\
    [0:v][1:v]xfade=transition=fade:duration=$XF:offset=7.4[x1]; \
    [x1][2:v]xfade=transition=fade:duration=$XF:offset=14.8[x2]; \
    [x2][3:v]xfade=transition=fade:duration=$XF:offset=22.2[x3]; \
    [x3][4:v]xfade=transition=fade:duration=$XF:offset=29.6[x4]; \
    [x4][5:v]xfade=transition=fade:duration=$XF:offset=37.0[x5]; \
    [x5][6:v]xfade=transition=fade:duration=$XF:offset=44.4[x6]; \
    [x6][7:v]xfade=transition=fade:duration=$XF:offset=51.8,format=yuv420p[v]" \
  -map "[v]" -c:v libx264 -preset medium -crf 20 tmp-video.mp4

# 3. Title cards: series title over the opening, episode line over the close.
ffmpeg -v error -y -i tmp-video.mp4 -vf "\
  drawtext=fontfile=$TITLE_FONT:text='ASTRAL AGE':fontsize=110:fontcolor=white:shadowcolor=black:shadowx=3:shadowy=3:x=(w-text_w)/2:y=300:enable='between(t,1,7)':alpha='if(lt(t,2),(t-1),if(lt(t,6),1,(7-t)))', \
  drawtext=fontfile=$SUB_FONT:text='EPISODE ONE\: THE STAR HEART':fontsize=34:fontcolor=white:shadowcolor=black:shadowx=2:shadowy=2:x=(w-text_w)/2:y=450:enable='between(t,1.5,7)':alpha='if(lt(t,2.5),(t-1.5),if(lt(t,6),1,(7-t)))', \
  drawtext=fontfile=$SUB_FONT:text='THE JOURNEY HAS ONLY BEGUN':fontsize=38:fontcolor=white:shadowcolor=black:shadowx=2:shadowy=2:x=(w-text_w)/2:y=1560:enable='between(t,53,59.5)':alpha='if(lt(t,54),(t-53),if(lt(t,58.5),1,(59.5-t)))', \
  format=yuv420p" \
  -c:v libx264 -preset medium -crf 20 -an tmp-titled.mp4

# 4. Original synth-pad score: four chords, crossfaded, echo + slow swell.
#    Chords (Hz): Cmaj9, Am9, Fmaj9, G9 — each 17.25 s, five sine voices.
chord() {
  local out="$1"; shift
  local inputs=() filt="" n=0
  for f in "$@"; do
    inputs+=(-f lavfi -i "sine=frequency=$f:sample_rate=48000:duration=17.25")
    filt+="[$n:a]"; n=$((n+1))
  done
  ffmpeg -v error -y "${inputs[@]}" \
    -filter_complex "${filt}amix=inputs=$n:normalize=0,volume=0.12,tremolo=f=0.1:d=0.4[a]" \
    -map "[a]" "$out"
}
chord tmp-c1.wav 130.81 164.81 196.00 246.94 293.66
chord tmp-c2.wav 110.00 130.81 164.81 196.00 246.94
chord tmp-c3.wav 87.31 110.00 130.81 164.81 196.00
chord tmp-c4.wav 98.00 123.47 146.83 185.00 220.00
ffmpeg -v error -y -i tmp-c1.wav -i tmp-c2.wav -i tmp-c3.wav -i tmp-c4.wav \
  -filter_complex "\
    [0:a][1:a]acrossfade=d=3:c1=tri:c2=tri[a12]; \
    [a12][2:a]acrossfade=d=3:c1=tri:c2=tri[a123]; \
    [a123][3:a]acrossfade=d=3:c1=tri:c2=tri, \
    aecho=0.8:0.7:60|90:0.25|0.18, afade=t=in:st=0:d=3, afade=t=out:st=57:d=3, \
    volume=0.9, aformat=sample_rates=48000:channel_layouts=stereo[a]" \
  -map "[a]" -c:a aac -b:a 128k tmp-audio.m4a

# 5. Mux picture + sound, exactly 60 s, faststart for posting.
ffmpeg -v error -y -i tmp-titled.mp4 -i tmp-audio.m4a \
  -map 0:v -map 1:a -c:v copy -c:a copy -t 60 -movflags +faststart video.mp4

# 6. The 8-still sheet, with exactly the commands RULES.txt gives.
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 video.mp4)
for i in 0 1 2 3 4 5 6 7; do
  T=$(awk -v i=$i -v d="$D" 'BEGIN { printf "%.3f", (i + 0.5) * d / 8 }')
  ffmpeg -v error -y -ss "$T" -i video.mp4 -frames:v 1 \
    -vf "scale=248:441:force_original_aspect_ratio=decrease,pad=248:441:(ow-iw)/2:(oh-ih)/2:black" "still-$i.png"
done
ffmpeg -v error -y -i still-%d.png -vf "tile=4x2:padding=4:color=black" -frames:v 1 -q:v 3 keyframes.jpg
rm -f still-*.png

# 7. Clean up intermediates.
rm -f tmp-scene-*.mp4 tmp-video.mp4 tmp-titled.mp4 tmp-c*.wav tmp-audio.m4a

echo "built video.mp4 and keyframes.jpg"
ffprobe -v error -show_entries format=duration,size -show_entries stream=codec_type,codec_name,width,height -of default=noprint_wrappers=1 video.mp4
identify keyframes.jpg 2>/dev/null || ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 keyframes.jpg
ls -l video.mp4 keyframes.jpg
