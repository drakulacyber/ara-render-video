# Ara Render Video — GitHub Actions

Render video pakai FFmpeg di GitHub Actions. Repo ini **publik** supaya
runner standar GitHub (`ubuntu-latest`) gratis tanpa batas menit.
Repo privat akun Free hanya dapat 2.000 menit/bulan.

## Cara pakai

1. Buka tab **Actions** → **Render Video** → **Run workflow**.
2. Isi `input_url`: URL langsung file video sumber (https, bisa diunduh
   tanpa login).
3. Atur ukuran (default 1080x1920 vertikal 9:16), fps, mode `pad`/`crop`,
   kualitas CRF, lalu jalankan.
4. Hasilnya ada di bagian **Artifacts** pada halaman run, tersimpan 3 hari.

## Workflow lain

- **Render Matrix 4 Platform** — satu video sumber menjadi 4 hasil paralel
  TikTok/IG/FB/Threads 1080x1920, masing-masing dengan QC frame 1 fps
  (contact sheet + laporan hitam/diam). Default senyap untuk fashion Shopee.
- **Render Natal Slideshow 4 Platform** — foto produk (mis. dress marun
  Natal) menjadi slideshow vertikal: latar blur, foto utuh di tengah,
  zoom sangat kecil, crossfade, salju sintetis opsional. Tanpa teks,
  harga, subtitle, atau musik bawaan. Zoom hanya untuk foto produk,
  jangan untuk wajah/karakter.
- `scripts/qc-frames.sh video.mp4` — QC lokal/Actions: frame 1 fps,
  contact sheet, ffprobe JSON, blackdetect, freezedetect.

Hasil render berstatus VIDEO_READY untuk persetujuan Akbar, bukan
posting otomatis ke media sosial.

## Catatan penting

- Repo publik = kode, log run, dan URL sumber yang dimasukkan bisa dilihat
  siapa saja. **Jangan pernah** memasukkan token, kata sandi, atau link
  rahasia ke workflow ini.
- Runner standar tidak punya GPU; render memakai CPU (libx264).
  Untuk render GPU tetap pakai Colab/Kaggle.
- Satu job maksimal 6 jam (workflow ini dibatasi 350 menit).
- File sumber tidak disimpan di repo, hanya diunduh saat render lalu
  dibuang bersama runner.
