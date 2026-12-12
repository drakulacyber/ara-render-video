#!/usr/bin/env bash
# Template video Natal fashion: slideshow foto produk -> video vertikal.
# Tanpa teks/harga/subtitle (aturan Shopee Akbar), tanpa musik bawaan.
# Zoom sangat kecil (1,00->1,05) hanya untuk foto produk; JANGAN pakai
# untuk wajah/karakter Ara (risiko drift karakter saat zoom).
# Env: IMAGE_URLS="https://a.jpg,https://b.jpg" atau LOCAL_IMAGES="a.jpg b.jpg"
#      OUTPUT_NAME, WIDTH, HEIGHT, FPS, SECONDS_PER_IMAGE, CRF, PRESET
#      AUDIO_URL (opsional, https; kosong = senyap), SNOW=1 (salju sintetis ringan)
set -euo pipefail
OUTPUT_NAME="${OUTPUT_NAME:-natal-slideshow.mp4}"
WIDTH="${WIDTH:-1080}"; HEIGHT="${HEIGHT:-1920}"; FPS="${FPS:-30}"
SPI="${SECONDS_PER_IMAGE:-3}"; CRF="${CRF:-18}"; PRESET="${PRESET:-medium}"
SNOW="${SNOW:-0}"; AUDIO_URL="${AUDIO_URL:-}"; LOCAL_AUDIO="${LOCAL_AUDIO:-}"
case "$OUTPUT_NAME" in */*|*..*|-*) echo "Nama output tidak valid" >&2; exit 1;; esac
case "$OUTPUT_NAME" in *.mp4) ;; *) OUTPUT_NAME="${OUTPUT_NAME}.mp4";; esac
for v in "$WIDTH" "$HEIGHT" "$FPS" "$SPI" "$CRF"; do
  case "$v" in ''|*[!0-9]*) echo "Angka tidak valid: $v" >&2; exit 1;; esac
done
mkdir -p work/natal output
rm -f work/natal/img-*
i=0
if [ -n "${LOCAL_IMAGES:-}" ]; then
  for f in $LOCAL_IMAGES; do i=$((i+1)); cp "$f" "work/natal/img-$(printf %03d $i)"; done
else
  [ -n "${IMAGE_URLS:-}" ] || { echo "IMAGE_URLS atau LOCAL_IMAGES wajib" >&2; exit 1; }
  OLDIFS="$IFS"; IFS=','
  for url in $IMAGE_URLS; do
    IFS="$OLDIFS"
    case "$url" in https://*) ;; *) echo "URL gambar harus https: $url" >&2; exit 1;; esac
    i=$((i+1)); curl -fL --retry 3 --connect-timeout 30 -o "work/natal/img-$(printf %03d $i)" "$url"
    IFS=','
  done
  IFS="$OLDIFS"
fi
[ "$i" -ge 1 ] || { echo "Tidak ada gambar" >&2; exit 1; }
FRAMES=$(( SPI * FPS ))
INPUTS=(); FILTER=""
for n in $(seq 1 "$i"); do
  INPUTS+=(-loop 1 -i "work/natal/img-$(printf %03d $n)")
  # Latar blur memenuhi frame + foto utuh di tengah (produk tidak terpotong),
  # zoom halus pada lapisan tengah saja.
  FILTER="${FILTER}[$((n-1)):v]split[a$n][b$n];"
  FILTER="${FILTER}[a$n]scale=${WIDTH}:${HEIGHT}:force_original_aspect_ratio=increase,crop=${WIDTH}:${HEIGHT},gblur=sigma=40,eq=brightness=-0.08:saturation=1.1[bg$n];"
  FILTER="${FILTER}[b$n]scale=${WIDTH}:${HEIGHT}:force_original_aspect_ratio=decrease,zoompan=z='min(1+0.05*on/${FRAMES},1.05)':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=${FRAMES}:s=${WIDTH}x${HEIGHT}:fps=${FPS}[fg$n];"
  FILTER="${FILTER}[bg$n][fg$n]overlay=(W-w)/2:(H-h)/2,trim=duration=${SPI},setpts=PTS-STARTPTS,fps=${FPS},format=yuv420p[v$n];"
done
TOTAL=$(( i*SPI - (i-1) ))
if [ "$i" -eq 1 ]; then
  FILTER="${FILTER}[v1]fade=t=in:st=0:d=0.5,fade=t=out:st=$((SPI-1)):d=0.5[base]"
else
  PREV="v1"; OFFSET=$((SPI-1))
  for n in $(seq 2 "$i"); do
    FILTER="${FILTER}[${PREV}][v${n}]xfade=transition=fade:duration=1:offset=${OFFSET}[x${n}];"
    PREV="x${n}"; OFFSET=$((OFFSET+SPI-1))
  done
  FILTER="${FILTER}[${PREV}]fade=t=in:st=0:d=0.5,fade=t=out:st=$((TOTAL-1)):d=0.5[base]"
fi
if [ "$SNOW" = "1" ]; then
  # Salju sintetis: noise putih jarang, diburamkan. WAJIB trim durasi total,
  # sumber color tak berujung membuat render tidak pernah selesai.
  FILTER="${FILTER};color=c=black:s=${WIDTH}x${HEIGHT}:r=${FPS},noise=alls=90:allf=t,curves=all='0/0 0.92/0 1/1',gblur=sigma=1.2,trim=duration=${TOTAL},setpts=PTS-STARTPTS[snow];[base][snow]blend=all_mode=screen:all_opacity=0.55:shortest=1,trim=duration=${TOTAL},format=yuv420p[outv]"
else
  FILTER="${FILTER};[base]null[outv]"
fi
ARGS=(-y "${INPUTS[@]}")
if [ -n "$LOCAL_AUDIO" ]; then ARGS+=(-i "$LOCAL_AUDIO");
elif [ -n "$AUDIO_URL" ]; then
  case "$AUDIO_URL" in https://*) ;; *) echo "AUDIO_URL harus https" >&2; exit 1;; esac
  curl -fL --retry 3 -o work/natal/audio "$AUDIO_URL"; ARGS+=(-i work/natal/audio)
fi
ARGS+=(-filter_complex "$FILTER" -map "[outv]")
if [ -n "$LOCAL_AUDIO" ] || [ -n "$AUDIO_URL" ]; then
  ARGS+=(-map "${i}:a" -c:a aac -b:a 160k -ar 48000 -shortest)
else
  ARGS+=(-an)
fi
ARGS+=(-c:v libx264 -preset "$PRESET" -crf "$CRF" -pix_fmt yuv420p -movflags +faststart "output/${OUTPUT_NAME}")
echo "=== Natal slideshow: $i foto, ${WIDTH}x${HEIGHT} @${FPS}, snow=${SNOW} ==="
time ffmpeg "${ARGS[@]}"
ffprobe -v error -show_entries format=duration,size -show_entries stream=codec_name,width,height -of default=noprint_wrappers=1 "output/${OUTPUT_NAME}"
ls -lh "output/${OUTPUT_NAME}"
