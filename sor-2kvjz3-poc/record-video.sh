#!/usr/bin/env bash
# Record the attack run as a video (Xvfb + xterm + ffmpeg).
# Falls back to running the attack directly (text log only) if the
# video toolchain is unavailable.
set -u
OUT_DIR="${OUT_DIR:-/tmp/poc-out}"
POC_DIR="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$OUT_DIR"

if ! command -v Xvfb >/dev/null 2>&1 || ! command -v xterm >/dev/null 2>&1 || ! command -v ffmpeg >/dev/null 2>&1; then
  echo "[record-video] video toolchain missing (Xvfb/xterm/ffmpeg) — running attack without video"
  timeout 1500 bash "$POC_DIR/attack.sh"
  echo "VIDEO_UNAVAILABLE=1" > "$OUT_DIR/video-status.txt"
  exit 0
fi

echo "[record-video] starting Xvfb :99 (1280x800)..."
Xvfb :99 -screen 0 1280x800x24 > "$OUT_DIR/xvfb.log" 2>&1 &
XVFB_PID=$!
export DISPLAY=:99
sleep 2
if ! kill -0 "$XVFB_PID" 2>/dev/null; then
  echo "[record-video] Xvfb failed to start; see xvfb.log — running attack without video"
  timeout 1500 bash "$POC_DIR/attack.sh"
  echo "VIDEO_UNAVAILABLE=1" > "$OUT_DIR/video-status.txt"
  exit 0
fi

echo "[record-video] starting ffmpeg screen capture..."
ffmpeg -y -f x11grab -video_size 1280x800 -framerate 10 -i :99 \
  -c:v libx264 -pix_fmt yuv420p -preset veryfast \
  "$OUT_DIR/video-poc.mp4" > "$OUT_DIR/ffmpeg.log" 2>&1 &
FFMPEG_PID=$!
sleep 2

echo "[record-video] running attack in a visible terminal (this is what the video shows)..."
# `timeout` bounds the attack so a hung step can never stall the job
# (T2+T3+T4 take ~4 min total; 25 min is a generous cap).
xterm -fa Monospace -fs 13 -bg black -fg white -geometry 1280x800+0+0 \
  -e "timeout 1500 bash $POC_DIR/attack.sh; echo; echo '=== POC DONE — window stays open 10s ==='; sleep 10"

echo "[record-video] stopping capture..."
kill -INT "$FFMPEG_PID" 2>/dev/null || true
sleep 3
kill "$FFMPEG_PID" 2>/dev/null || true
kill "$XVFB_PID" 2>/dev/null || true
sleep 1

if [ -f "$OUT_DIR/video-poc.mp4" ]; then
  ls -la "$OUT_DIR/video-poc.mp4"
  ffprobe -v error -show_entries format=duration,size -of default=nw=1 "$OUT_DIR/video-poc.mp4" || true
  echo "VIDEO_OK=1" > "$OUT_DIR/video-status.txt"
else
  echo "[record-video] WARNING: video-poc.mp4 was not produced; see ffmpeg.log"
  echo "VIDEO_UNAVAILABLE=1" > "$OUT_DIR/video-status.txt"
fi
