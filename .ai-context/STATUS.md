# Status Proyek

Pembaruan: 14 Desember 2026

## Ringkasan

WorshipDesk berada pada versi `0.1.0+1` (lihat `pubspec.yaml`). Implementasi aplikasi desktop Windows mencakup fitur F-001 sampai F-014 sebagaimana dijelaskan dalam README dan checklist manual. Catatan yang tersedia menyatakan pengujian manual F-004 selesai dan lulus pada 3 Desember 2026. Checklist F-005 sampai F-014 berisi langkah uji, tetapi tidak mencatat hasil eksekusinya. Status hasil tes otomatis dan build release belum diverifikasi dalam pembaruan ini.

## Status fitur

| ID | Fitur | Implementasi yang tercatat |
|---|---|---|
| F-001 | Aplikasi desktop Windows | Flutter desktop dan konfigurasi installer Inno Setup |
| F-002 | Jendela operator | Panel resource, jadwal, preview, dan live |
| F-003 | Audience Output | Jendela keluaran jemaat terpisah |
| F-004 | Multiple Display | Pemilihan monitor; checklist mencatat lulus manual 3 Desember 2026 |
| F-005 | Song Library | CRUD lagu, pencarian, grup, import/export JSON |
| F-006 | Song Slide Management | Pengelolaan bagian dan slide lagu |
| F-007 | Preview | Preview terpisah dari Live |
| F-008 | Schedule Manager | Jadwal dan item jadwal disimpan lokal |
| F-009 | Preview & Live | Go Live, navigasi, dan kontrol mode keluaran |
| F-010 | Navigasi slide | Daftar slide untuk item jadwal |
| F-011 | Keyboard shortcuts | Shortcut operator dan dialog bantuan |
| F-012 | Basic Theme Management | Tema bernama untuk tampilan lagu dan ayat |
| F-013 | Local Database | SQLite lokal dan pemeriksaan integritas |
| F-014 | Backup & Restore | Backup, verifikasi manifest/checksum, dan restore |

Status implementasi pada tabel merujuk pada kode dan dokumentasi fitur; status itu tidak berarti seluruh kriteria penerimaan sudah diuji.

## Validasi yang tercatat

- F-004: checklist menyatakan lulus setelah uji manual pada 3 Desember 2026.
- F-005–F-014: prosedur uji manual tersedia di `docs/MANUAL_TESTING_F004-F014.md`; hasil per langkah belum dicatat di sana.
- Tes otomatis dan build Windows: belum ada hasil terbaru yang tercatat pada dokumen proyek.

## Batasan yang diketahui

- Pengambilan pasal Alkitab dari SonnyLab memerlukan koneksi internet. Input manual dan data yang sudah disimpan/cache tetap lokal.
- Dukungan platform yang didokumentasikan adalah Windows desktop.
