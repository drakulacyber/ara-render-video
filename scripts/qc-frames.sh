#!/usr/bin/env bash
# QC frame 1 fps: contact sheet + laporan ffprobe/blackdetect/freezedetect.
# Pakai: bash scripts/qc-frames.sh output/video.mp4 [folder-qc]
set -euo pipefail
VIDEO="${1:?path video wajib}"
OUTDIR="${2:-qc}"
[ -f "$VIDEO" ] || { echo "Video tidak ditemukan: $VIDEO" >&2; exit 1; }
mkdir -p "$OUTDIR"
ffprobe -v error -show_format -show_streams -of json "$VIDEO" > "$OUTDIR/ffprobe.json"
# 1 frame per detik, diperkecil, lalu contact sheet tile.
ffmpeg -y -v error -i "$VIDEO" -vf "fps=1,scale=270:480:force_original_aspect_ratio=decrease,pad=270:480:(ow-iw)/2:(oh-ih)/2:black" "$OUTDIR/frame-%03d.jpg"
COUNT=$(ls "$OUTDIR"/frame-*.jpg 2>/dev/null | wc -l)
COLS=5
ROWS=$(( (COUNT + COLS - 1) / COLS ))
[ "$ROWS" -lt 1 ] && ROWS=1
ffmpeg -y -v error -framerate 1 -i "$OUTDIR/frame-%03d.jpg" \
  -filter_complex "tile=${COLS}x${ROWS}:margin=4:padding=4" -frames:v 1 "$OUTDIR/contact-sheet.jpg" || true
{
  echo "=== QC $VIDEO ==="
  echo "Frame 1fps: $COUNT"
  echo "-- blackdetect (layar hitam >0,5 dtk) --"
  ffmpeg -i "$VIDEO" -vf "blackdetect=d=0.5:pix_th=0.10" -an -f null - 2>&1 | grep -E "black_start|black_end" || echo "tidak ada"
  echo "-- freezedetect (gambar diam >2 dtk) --"
  ffmpeg -i "$VIDEO" -vf "freezedetect=n=-60dB:d=2" -an -f null - 2>&1 | grep -E "freeze_start|freeze_end" || echo "tidak ada"
} | tee "$OUTDIR/qc-report.txt"
echo "QC selesai: $OUTDIR/contact-sheet.jpg + qc-report.txt"
