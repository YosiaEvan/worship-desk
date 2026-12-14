# WorshipDesk

WorshipDesk adalah aplikasi desktop Windows untuk mengelola materi ibadah dan menayangkannya ke layar jemaat. Aplikasi dibuat dengan Flutter dan menyimpan data utama secara lokal menggunakan SQLite.

## Fitur

- Jendela operator dan Audience Output terpisah, termasuk pemilihan monitor.
- Library lagu, editor bagian/slide, serta import dan export JSON.
- Jadwal ibadah dengan item lagu, ayat, presentasi, gambar, video, dan pengumuman.
- Preview dan Live yang terpisah, navigasi slide, shortcut operator, serta mode Black, Clear, dan Logo.
- Tema presentasi yang dapat dipakai ulang.
- Database lokal, cache teks ayat, pemeriksaan integritas, dan backup/restore data serta media.
- Input ayat manual dan impor pasal Alkitab TB melalui layanan SonnyLab. Impor online memerlukan internet; data yang sudah tersimpan/cache tersedia lokal.

## Kebutuhan

- Windows
- Flutter SDK yang memenuhi batas Dart SDK pada `pubspec.yaml` (Dart `^3.4.0`)
- Inno Setup untuk membuat installer

## Menjalankan dari source

```powershell
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run -d windows
```

Menjalankan pengujian proyek:

```powershell
flutter test
```

Membuat executable dan installer:

```powershell
flutter build windows --release
iscc installer\worshipdesk.iss
```

## Data dan privasi

Database, pengaturan, media, backup, dan log aplikasi berada pada folder data lokal pengguna yang ditentukan oleh `lib/core/app_paths.dart`. Fitur aplikasi tidak memerlukan jaringan untuk operasi rutin. Pengambilan pasal Alkitab dari SonnyLab adalah pengecualian yang memakai jaringan; pengguna juga dapat memasukkan teks secara manual.

## Struktur proyek

```text
lib/
  core/                 # lokasi data, provider, database Drift/SQLite
  features/
    audience_output/    # jendela keluaran jemaat
    backup/             # backup, verifikasi, dan restore
    local_data/         # informasi dan integritas database
    main_window/        # operator, jadwal, preview/live, kontrol output
    scripture/          # input, impor, dan pengelolaan ayat
    song_library/       # lagu dan editor slide
    theme/              # tema presentasi
docs/                   # checklist pengujian manual
installer/              # konfigurasi Inno Setup
test/                   # pengujian Flutter
```

## Dokumentasi proyek

- [STATUS.md](STATUS.md) — kondisi fitur dan validasi yang diketahui.
- [PROGRESS.md](PROGRESS.md) — catatan progres dan pekerjaan lanjutan.
- [DECISIONS.md](DECISIONS.md) — keputusan desain yang tercermin dalam implementasi.
- [Checklist uji manual F-004–F-014](docs/MANUAL_TESTING_F004-F014.md).
