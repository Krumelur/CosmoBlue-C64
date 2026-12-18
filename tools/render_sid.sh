#!/bin/sh
# Record a PSID file to WAV and MP3 with VICE's vsid in real time (#72).
#   tools/render_sid.sh SID SECONDS OUT_BASENAME [6581|8580]
# vsid only writes samples when it runs at normal speed (not in warp mode), so this
# takes SECONDS. Uses VICE_PORT (default 6524) for the remote monitor to quit vsid.
set -e
SID=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
SECS=$2
OUT=$(cd "$(dirname "$3")" && pwd)/$(basename "$3")
MODEL=${4:-6581}
PORT=${VICE_PORT:-6524}
VSID=${VSID:-/Applications/vice-arm64-gtk3-3.9/bin/vsid}
case $MODEL in 6581) ENG=256 ;; 8580) ENG=257 ;; *) echo "model 6581 or 8580"; exit 1 ;; esac
rm -f "$OUT.wav"
"$VSID" -config vicerc -pal -sidenginemodel $ENG -sounddev wav -soundarg "$OUT.wav" \
    -soundrate 44100 -soundoutput 1 -remotemonitor \
    -remotemonitoraddress ip4://127.0.0.1:$PORT "$SID" > "$OUT.log" 2>&1 &
sleep "$SECS"
printf 'quit\n' | nc -w 2 127.0.0.1 "$PORT" > /dev/null || true
wait
ffmpeg -loglevel error -y -i "$OUT.wav" -af "afade=t=out:st=$((SECS - 3)):d=3" -b:a 192k "$OUT.mp3"
echo "$OUT.mp3"
