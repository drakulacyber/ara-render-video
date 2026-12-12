#!/usr/bin/env bash
# Render video pakai FFmpeg. Semua parameter lewat environment variable.
set -euo pipefail

INPUT_URL="${INPUT_URL:?INPUT_URL wajib diisi}"
OUTPUT_NAME="${OUTPUT_NAME:-hasil-render.mp4}"
WIDTH="${WIDTH:-1080}"
HEIGHT="${HEIGHT:-1920}"
FPS="${FPS:-30}"
MODE="${MODE:-pad}"
CRF="${CRF:-18}"
PRESET="${PRESET:-medium}"
START_SECONDS="${START_SECONDS:-}"
DURATION_SECONDS="${DURATION_SECONDS:-}"
AUDIO="${AUDIO:-keep}"
# Untuk tes lokal: LOCAL_INPUT=/path/file.mp4 melewati unduhan.
LOCAL_INPUT="${LOCAL_INPUT:-}"

for v in "$WIDTH" "$HEIGHT" "$FPS" "$CRF"; do
  case "$v" in
    ''|*[!0-9]*) echo "Parameter angka tidak valid: $v" >&2; exit 1 ;;
  esac
done
# Batas wajar supaya input salah ketik tidak membakar runner berjam-jam.
if [ "$WIDTH" -lt 16 ] || [ "$WIDTH" -gt 3840 ] || [ "$HEIGHT" -lt 16 ] || [ "$HEIGHT" -gt 3840 ]; then
  echo "Lebar/tinggi harus 16-3840 px" >&2; exit 1
fi
if [ "$FPS" -lt 1 ] || [ "$FPS" -gt 120 ]; then
  echo "FPS harus 1-120" >&2; exit 1
fi
if [ "$CRF" -gt 51 ]; then
  echo "CRF harus 0-51" >&2; exit 1
fi
for v in "$START_SECONDS" "$DURATION_SECONDS"; do
  case "$v" in
    '') ;;
    *[!0-9.]*|*.*.*|.) echo "Detik harus angka (boleh desimal): $v" >&2; exit 1 ;;
  esac
done
case "$MODE" in pad|crop) ;; *) echo "Mode harus pad/crop" >&2; exit 1 ;; esac
case "$PRESET" in ultrafast|veryfast|fast|medium|slow) ;; *) echo "Preset tidak dikenal" >&2; exit 1 ;; esac
case "$AUDIO" in keep|mute) ;; *) echo "Audio harus keep/mute" >&2; exit 1 ;; esac
# Lebar/tinggi harus genap untuk H.264.
WIDTH=$(( WIDTH / 2 * 2 ))
HEIGHT=$(( HEIGHT / 2 * 2 ))

case "$OUTPUT_NAME" in
  */*|*..*|-*) echo "Nama output tidak boleh mengandung path / diawali tanda minus" >&2; exit 1 ;;
esac
case "$OUTPUT_NAME" in
  *.mp4) ;;
  *) OUTPUT_NAME="${OUTPUT_NAME}.mp4" ;;
esac

mkdir -p work output
SRC="work/sumber"
if [ -n "$LOCAL_INPUT" ]; then
  cp "$LOCAL_INPUT" "$SRC"
else
  case "$INPUT_URL" in
    https://*) ;;
    *) echo "INPUT_URL harus https" >&2; exit 1 ;;
  esac
  echo "Mengunduh video sumber..."
  curl -fL --retry 3 --connect-timeout 30 -o "$SRC" "$INPUT_URL"
fi

echo "=== Info sumber ==="
ffprobe -v error -show_entries format=duration,size \
  -show_entries stream=codec_type,codec_name,width,height,r_frame_rate \
  -of default=noprint_wrappers=1 "$SRC" || true

if [ "$MODE" = "crop" ]; then
  VF="scale=${WIDTH}:${HEIGHT}:force_original_aspect_ratio=increase,crop=${WIDTH}:${HEIGHT},fps=${FPS},setsar=1"
else
  VF="scale=${WIDTH}:${HEIGHT}:force_original_aspect_ratio=decrease,pad=${WIDTH}:${HEIGHT}:(ow-iw)/2:(oh-ih)/2:black,fps=${FPS},setsar=1"
fi

ARGS=(-y)
[ -n "$START_SECONDS" ] && ARGS+=(-ss "$START_SECONDS")
ARGS+=(-i "$SRC")
[ -n "$DURATION_SECONDS" ] && ARGS+=(-t "$DURATION_SECONDS")
ARGS+=(-vf "$VF" -c:v libx264 -preset "$PRESET" -crf "$CRF" -pix_fmt yuv420p)
if [ "$AUDIO" = "mute" ]; then
  ARGS+=(-an)
else
  ARGS+=(-c:a aac -b:a 160k -ar 48000)
fi
ARGS+=(-movflags +faststart "output/${OUTPUT_NAME}")

echo "=== Render ${WIDTH}x${HEIGHT} @${FPS}fps mode=${MODE} crf=${CRF} preset=${PRESET} ==="
time ffmpeg "${ARGS[@]}"

echo "=== Info hasil ==="
ffprobe -v error -show_entries format=duration,size \
  -show_entries stream=codec_type,codec_name,width,height,r_frame_rate \
  -of default=noprint_wrappers=1 "output/${OUTPUT_NAME}"
ls -lh "output/${OUTPUT_NAME}"

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "## Render selesai"
    echo ""
    echo "- File: \`${OUTPUT_NAME}\`"
    echo "- Ukuran frame: ${WIDTH}x${HEIGHT} @ ${FPS}fps, mode ${MODE}, CRF ${CRF}, preset ${PRESET}"
    echo "- Unduh dari bagian **Artifacts** di halaman run ini (tersimpan 3 hari)."
  } >> "$GITHUB_STEP_SUMMARY"
fi
