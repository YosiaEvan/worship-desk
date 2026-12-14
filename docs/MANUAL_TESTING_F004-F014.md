# Manual Testing Checklist — F-004 sampai F-014

Gunakan build terbaru dari workspace. Jalankan `flutter pub get` setelah perubahan dependensi, lalu `flutter run -d windows` dari folder proyek.

## F-004 — Multiple Display

**Status: LULUS — testing manual selesai (3 Desember 2026).** Audience Output sudah diuji dan teks materi tampil.

1. Sambungkan monitor kedua dan pilih **Extend** di Windows Display Settings.
2. Buka WorshipDesk, pilih **View → Pilih monitor output**.
3. Pastikan daftar menampilkan monitor yang terhubung dengan nama dan resolusinya.
4. Pilih monitor kedua. Jika Audience Output belum dibuka, buka melalui **View → Buka Audience Output**.
5. Pastikan Audience Output muncul fullscreen pada monitor yang dipilih, sementara jendela operator tetap di monitor utama.
6. Buka kembali pemilihan monitor dan pilih monitor utama; pastikan output berpindah ke sana.
7. Pilih monitor kedua lagi, lalu putuskan monitor tersebut atau nonaktifkan di Windows Display Settings. Pastikan aplikasi memberi tahu bahwa output kembali ke monitor utama.
8. Tutup dan buka ulang aplikasi, lalu pilih monitor output. Pilihan terakhir seharusnya tetap tersimpan selama monitor itu masih tersedia.

## F-005 — Song Library

1. Pilih **Songs → Song Library**, lalu klik **Tambah lagu**.
2. Isi judul, penulis, copyright, CCLI (opsional), grup, dan lirik. Simpan dan pastikan lagu tampil di daftar.
3. Cari lagu menggunakan judul, nama penulis, atau potongan lirik. Pastikan hasil sesuai kata pencarian.
4. Gunakan filter **Grup** dan pastikan hanya lagu pada grup yang dipilih tampil.
5. Ubah metadata atau lirik lagu, simpan, lalu pastikan perubahan terlihat.
6. Buka **Ubah lagu**. Pastikan semua lirik berada dalam satu area teks dan petunjuk pemisahan slide terlihat.
7. Tambahkan lagu ke Schedule dari daftar; pastikan judulnya muncul pada panel Schedule.
8. Pilih **Songs → Export lagu (JSON)**, tentukan nama/lokasi file, lalu pastikan file berisi metadata lagu dan waktu dibuat/diperbarui.
9. Pilih **Songs → Import lagu (JSON)** dan pilih file JSON. Pastikan lagu yang diimpor muncul di library.
10. Hapus satu lagu dan konfirmasi; pastikan lagu hilang dari daftar.

Contoh format file import:

```json
[
  {
    "title": "Kasih Setia-Mu",
    "author": "Nama Penulis",
    "copyright": "2026 Nama Penerbit",
    "ccliNumber": "1234567",
    "lyrics": "Bait pertama lirik lagu",
    "group": "Pujian",
    "createdAt": "2026-11-19T09:00:00.000",
    "updatedAt": "2026-11-19T09:00:00.000"
  }
]
```

`title` wajib ada. Properti lainnya boleh kosong atau tidak disertakan.

## F-006 — Song Slide Management

1. Dari Song Library, pilih **Tambah lagu** atau **Ubah lagu**. Pastikan seluruh lirik dimasukkan pada satu area teks.
2. Masukkan beberapa baris lirik dalam bait pertama, tekan Enter sekali untuk baris berikutnya dalam bait yang sama, lalu sisipkan satu baris kosong sebelum bait kedua.
3. Simpan dan buka kembali lagu. Pastikan teks penuh beserta baris kosong tetap tersimpan.
4. Tambahkan lagu ke Schedule dan buka tampilan **Slides**. Pastikan tiap bait yang dipisahkan baris kosong menjadi slide tersendiri, sedangkan baris baru biasa tetap pada slide yang sama.
5. Ubah lirik dan posisi baris kosong, simpan, lalu tambahkan kembali lagu ke Schedule. Pastikan jumlah dan isi slide diperbarui.
6. Coba lirik tanpa baris kosong dan lirik dengan baris kosong di bagian akhir. Pastikan yang pertama menjadi satu slide dan baris kosong ekstra tidak membuat slide kosong.
7. Preview slide lagu lalu tekan **Go Live**. Pastikan teks slide yang sama tampil di Live dan Audience Output.

## F-007 — Preview

1. Tambahkan lagu yang sudah memiliki slide ke Schedule. Untuk memastikan struktur terbaru termuat, tambahkan lagu setelah menyimpan perubahan di editor slide.
2. Pilih item lagu di Schedule lalu klik **Preview pilihan**. Pastikan Preview menampilkan teks slide pertama, sementara Live tidak berubah.
3. Dari editor lagu, klik ikon **Preview slide ini** pada slide lain. Pastikan teks Preview operator berubah ke slide tersebut dan Live tetap sama.
4. Klik **Go Live**. Pastikan Live operator dan Audience Output menampilkan teks Preview yang sama.
5. Pilih atau preview slide lain tanpa menekan Go Live. Pastikan isi Live/Audience Output tidak berubah.
6. Klik **Berikutnya** dan **Sebelumnya**. Pastikan Live berpindah slide dan Audience Output mengikuti, sementara Preview tetap independen.
7. Klik **Clear**. Pastikan Live/Audience Output kosong; materi Preview tidak ikut terhapus.

## F-008 — Schedule Manager

1. Jalankan aplikasi, pilih **File → Jadwal baru**, masukkan nama jadwal, lalu pastikan panel Schedule menampilkan nama tersebut dan daftar item kosong.
2. Klik tombol **+** pada panel Schedule. Buat item **Scripture** dengan judul dan dua blok konten yang dipisahkan satu baris kosong. Pastikan item dan jenisnya tampil.
3. Tambahkan item bertipe **Song**, **Presentation**, **Image**, **Video**, dan **Announcement** dengan judul serta konten contoh. Pastikan setiap jenis muncul pada daftar.
4. Gunakan ikon pensil pada item Schedule untuk mengubah jenis, judul, dan isi. Simpan dan pastikan item yang sama diperbarui.
5. Tambahkan lagu dari **Songs → Song Library**. Pastikan item tersebut ditambahkan dengan jenis Song.
6. Seret item Schedule ke posisi lain. Pastikan urutannya berubah.
7. Ubah nama jadwal melalui ikon pensil di samping judul.
8. Klik **Simpan jadwal**. Pastikan aplikasi menampilkan konfirmasi bahwa jadwal tersimpan.
9. Pilih **File → Jadwal baru**, buat jadwal lain, lalu simpan.
10. Pilih **File → Buka jadwal**. Buka jadwal pertama dan pastikan nama, tipe, konten, dan urutan item kembali seperti saat disimpan.
11. Tutup lalu jalankan ulang aplikasi. Pastikan jadwal terakhir yang disimpan dimuat otomatis.
12. Buka daftar jadwal tersimpan lagi, hapus satu jadwal, konfirmasi, lalu pastikan jadwal tersebut tidak lagi muncul.

## F-009 — Preview & Live Presentation

1. Buka Audience Output dan siapkan jadwal yang berisi beberapa slide.
   Pastikan area gambar pada panel Preview dan Live berbentuk 16:9.
2. Pilih item Schedule lalu klik **Preview pilihan**. Pastikan Preview berubah sementara Live dan Audience Output tidak berubah.
3. Tekan **Ctrl+Alt+Enter**. Pastikan materi Preview dikirim ke Live dan Audience Output.
4. Pilih atau preview materi lain tanpa Go Live. Pastikan Live dan Audience Output tetap menampilkan materi yang sedang tayang.
5. Tekan **→** atau **↓**, atau klik **Berikutnya**. Pastikan slide Live dan Audience Output maju bersama.
6. Tekan **←** atau **↑**, atau klik **Sebelumnya**. Pastikan slide Live dan Audience Output mundur bersama.
7. Tekan **Ctrl+Alt+B** atau klik **Black**. Audience Output harus menjadi hitam. Gunakan Go Live atau navigasi untuk kembali menampilkan materi.
8. Tekan **Ctrl+Alt+C** atau klik **Clear**. Audience Output harus kosong dengan latar clear. Preview tetap tampil dan tidak berubah.
9. Tekan **Ctrl+Alt+L** atau klik **Logo**. Audience Output menampilkan Logo Screen WorshipDesk.
10. Setelah Black, Clear, dan Logo Screen, pilih Preview lain dan pastikan mode output saat ini tidak berubah sampai ada perintah output berikutnya.

## F-010 — Navigasi Slide

1. Siapkan jadwal dengan satu item lagu atau presentasi yang memiliki beberapa slide.
2. Pada panel Schedule, ubah tampilan dari **Items** ke **Slides**. Pastikan daftar slide milik item terpilih ditampilkan berurutan.
3. Klik slide kedua. Pastikan Preview operator berpindah ke slide tersebut dan Live/Audience Output tidak berubah.
4. Klik ikon preview pada slide lain; pastikan efeknya sama dan penanda slide yang dipilih ikut berpindah.
5. Klik **Go Live**. Pastikan Live dan Audience Output menampilkan slide yang dipilih dari navigator.
6. Saat satu slide sedang Live, pilih slide lain di navigator. Pastikan Live/Audience Output tetap pada slide sebelumnya sampai **Go Live** ditekan.
7. Navigasikan melewati batas antaritem dengan tombol Berikutnya/Sebelumnya. Pastikan slide Live dan indikator item terpilih mengikuti urutan jadwal.
8. Pilih item jadwal lain lalu kembali ke tampilan **Items**. Pastikan item Schedule masih dapat dipilih dan diurutkan seperti sebelumnya.
9. Double-click item Schedule. Pastikan slide pertama item itu langsung tampil di Live dan Audience Output.
10. Buka tampilan **Slides**, lalu double-click slide lain. Pastikan slide tersebut langsung tampil di Live dan Audience Output.

## F-011 — Keyboard Shortcuts

1. Buka **Help → Keyboard shortcuts**. Pastikan dialog mencantumkan semua shortcut berikut.
2. Pilih item jadwal yang memiliki slide, lalu tekan **Ctrl+Alt+P**. Pastikan slide pertama item tersebut muncul di Preview tanpa mengubah Live.
3. Tekan **Ctrl+Alt+Enter**. Pastikan Preview dikirim ke Live dan Audience Output.
4. Tekan **→** atau **↓**, lalu **←** atau **↑**. Pastikan Live maju dan mundur satu slide.
5. Tekan **Ctrl+Alt+Home** lalu **Ctrl+Alt+End**. Pastikan Live berpindah ke slide pertama dan terakhir jadwal.
6. Tekan **Ctrl+Alt+B**, **Ctrl+Alt+C**, dan **Ctrl+Alt+L** satu per satu. Pastikan Audience Output menampilkan mode Black, Clear, dan Logo yang sesuai.
7. Saat fokus di jendela operator, pastikan tombol panah mengubah slide. Fokuskan kolom teks dan pastikan tombol panah tetap menggerakkan kursor teks, bukan mengubah slide.

## F-012 — Basic Theme Management

1. Buka **View → Kelola tema presentasi**. Pastikan tema Default dan kontrol font, ukuran manual (px) dan slider, warna teks, latar solid atau gambar bawaan, perataan, posisi, bayangan, serta outline tersedia.
2. Ubah nama tema menjadi **Tema Minggu**, ketik ukuran font secara manual, lalu uji slider. Pastikan angka ukuran dan preview mengikuti perubahan. Pilih font/warna, ubah latar ke salah satu gambar bawaan, perataan, lalu aktifkan bayangan dan outline. Pastikan pratinjau tema menampilkan gambar tersebut, lalu simpan.
3. Siapkan slide lagu dan ayat Alkitab. Pastikan Preview langsung memakai tema yang dipilih, termasuk posisi teks dan background.
4. Pastikan Live dan Audience Output yang sedang tayang belum berubah ketika tema baru disimpan.
5. Tekan **Go Live**. Pastikan teks, warna, gambar latar, perataan, posisi, bayangan, dan outline di Live serta Audience Output mengikuti tema.
6. Buka kembali pengelola tema. Pastikan **Tema Minggu** dapat dipilih dan nilai-nilainya tersimpan. Buat tema kedua, lalu berganti tema dan pastikan Preview ikut berubah.
7. Tutup dan buka ulang aplikasi. Pastikan daftar tema dan tema aktif tetap tersimpan.

## F-013 — Local Database

1. Pilih **File → Database lokal**. Pastikan lokasi `worshipdesk.db` berada di folder application support pengguna.
2. Pastikan panel menampilkan jumlah baris untuk pengaturan aplikasi, lagu, bagian/slide lagu, jadwal/item jadwal, dan cache/data ayat lokal.
3. Klik **Periksa lagi**. Pastikan pemeriksaan integritas SQLite menunjukkan `ok`.
4. Buat atau ubah satu lagu dan satu jadwal, tutup aplikasi, lalu buka lagi. Pastikan perubahan tetap ada.
5. Putuskan koneksi internet dan jalankan ulang aplikasi. Pastikan data lagu/jadwal lokal tetap dapat dibuka dan database lokal tetap dapat diperiksa.
6. Jika data ayat Alkitab sudah diimpor, pastikan jumlah ayat/perikop tercatat dan materi yang tersimpan dapat dipakai tanpa jaringan.

## F-014 — Backup & Restore

1. Siapkan data yang mudah dikenali: satu lagu, satu jadwal dengan beberapa item, tema tersimpan, dan bila tersedia satu file contoh di folder `media` aplikasi.
2. Pilih **File → Buat backup data**, tentukan folder tujuan. Pastikan aplikasi membuat folder `WorshipDesk-<waktu>` yang berisi `worshipdesk.db`, `media`, dan `manifest.json`.
3. Pilih **File → Verifikasi backup**, pilih folder backup tersebut. Pastikan dialog melaporkan status **valid**, integritas database `ok`, dan jumlah file media.
4. Salin backup untuk percobaan, ubah isi satu file media tanpa mengubah ukurannya atau hapus file (atau ubah `manifest.json`), lalu verifikasi salinan. Pastikan checksum/manifest membuat aplikasi menolak backup yang berubah atau tidak lengkap.
5. Ubah atau hapus data uji dari aplikasi. Pilih **File → Restore backup**, lalu pilih backup asli.
6. Pada dialog konfirmasi, pilih **Batal**. Pastikan data aktif dan file media tidak berubah.
7. Ulangi restore dan kali ini pilih **Restore data**. Pastikan aplikasi mengonfirmasi keberhasilan dan jadwal, lagu, tema, ayat lokal, serta file media kembali seperti saat backup.
8. Buka menu **File → Database lokal** dan pastikan integritas setelah restore tetap `ok`. Tutup lalu buka ulang aplikasi untuk memastikan data hasil restore bertahan.
