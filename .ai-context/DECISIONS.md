# Keputusan Desain

Dokumen ini merangkum keputusan yang terlihat pada implementasi saat ini. Dokumen ini bukan riwayat ADR; tanggal keputusan historis tidak tersedia.

## Windows desktop dengan Flutter

WorshipDesk dibangun sebagai aplikasi Flutter desktop dan pengiriman Windows menggunakan executable serta installer Inno Setup. Ini sesuai dengan target penggunaan operator ibadah di komputer Windows.

## Penyimpanan utama lokal

SQLite melalui Drift menyimpan pengaturan dan data aplikasi. Folder data pengguna ditentukan di `lib/core/app_paths.dart`. Pilihan ini mendukung penggunaan rutin tanpa internet dan menjaga data di perangkat pengguna.

## Output jemaat terpisah

Audience Output menggunakan jendela terpisah dari jendela operator. Pemisahan ini memungkinkan kontrol operator tetap terlihat saat keluaran ditampilkan ke monitor jemaat.

## Preview dipisahkan dari Live

Preview adalah ruang persiapan. Perubahan pilihan tidak diteruskan ke keluaran Live sampai operator menjalankan Go Live; navigasi dan kontrol output mengubah materi yang sedang ditayangkan.

## Materi lagu disusun sebagai bagian dan slide

Lirik dapat dikelompokkan dalam bagian dan slide yang tersimpan terpisah pada tabel lagu. Pemisahan ini mendukung pengurutan, pengulangan bagian, preview, dan navigasi per slide.

## Ayat tersedia lewat input lokal dan impor daring

Pengguna dapat memasukkan teks ayat manual. Impor pasal TB memakai layanan SonnyLab dan menyimpan hasilnya ke database/cache lokal agar materi yang telah diperoleh dapat digunakan kembali tanpa permintaan jaringan.

## Backup diverifikasi sebelum restore

Backup menyertakan database, media, dan manifest dengan checksum. Restore memerlukan konfirmasi pengguna agar penggantian data aktif dilakukan secara sadar.
