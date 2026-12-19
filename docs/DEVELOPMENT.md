# GroU — Pengembangan

> Struktur kode, cara menjalankan, dan test (bahasa Indonesia), dipindahkan dari README lama.
> Lihat juga [FEATURES.md](FEATURES.md) dan [ANDROID_SETUP.md](../ANDROID_SETUP.md).

## Struktur kode

```
lib/
  data/seed_activities.dart      # isi template bawaan (23 kegiatan) + daftar alasan batal
  models/                        # Activity, Template, DailyLog (done/late/cancelled), AgendaItem, Target
  db/database_helper.dart        # akses sqflite
  providers/schedule_provider.dart   # state management (Provider/ChangeNotifier), statistik & kalender
  providers/agenda_provider.dart     # agenda, status selesai per tanggal, pengingat agenda
  providers/target_provider.dart     # target, catatan, progres & status laju
  providers/finance_provider.dart    # gaji, pengeluaran, rata-rata, saldo & proyeksi tabungan
  screens/
    shell_screen.dart            # app bar + bottom nav 4 tab (swipe antar halaman)
    manage_templates_screen.dart # daftar template + penugasan per hari
    template_editor_screen.dart  # sunting/buat template
    home_tab.dart                # Hari Ini
    agenda_tab.dart              # Agenda: kalender + daftar agenda per tanggal
    target_tab.dart              # Target: daftar target aktif & arsip
    target_detail_screen.dart    # detail target: grafik / per periode / kisi streak + catatan
    stats_screen.dart            # Pengaturan → Lainnya → Statistik
    cancellation_log_screen.dart # Pengaturan → Lainnya → Log pembatalan
    settings_screen.dart         # Pengaturan (dibuka dari ikon profil)
    day_overrides_screen.dart    # Hari libur & pengecualian: daftar rentang + sheet tambah
    auth_settings_screen.dart    # Pengaturan → Autentikasi
    finance_tab.dart             # Keuangan: dompet dan riwayat transaksi
    fixed_costs_screen.dart      # Tetap & cicilan (dibuka dari kartu dompet)
    wallet_screen.dart           # Dompet Saya: tabungan & proyeksi, per kategori, rata-rata
    notification_feed_screen.dart
  widgets/                       # ActivityTile, sheet alasan batal / zona waktu / tema, ring chart
  theme/app_theme.dart           # palet Sol & Luna (ThemeExtension) dan ThemeData
  theme/app_themes.dart          # daftar tema yang bisa dipilih
  services/notification_service.dart  # notifikasi lokal terjadwal
  providers/sound_provider.dart  # nada dering & pustakanya
  screens/sound_screens.dart     # sheet Nada dering, Pustaka nada dering
  services/app_lock.dart         # kunci aplikasi: cakupan, kode (hash), biometrik, sesi
  services/proof_storage.dart    # gambar bukti: ambil (image_picker), reduksi, simpan/hapus
  services/home_widget_sync.dart # data widget layar utama (jadwal 7 hari, warna tema, kunci)
  widgets/proof_field.dart       # saklar "Sertakan bukti", pratinjau, penampil layar penuh
  utils/app_time.dart            # zona waktu aktif (WIB/WITA/WIT) & helper waktu
assets/branding/                 # logo GroU + turunannya untuk ikon & splash
packages/grou_sound/           # plugin lokal Android: pemilih nada, impor ke MediaStore, pratinjau
packages/grou_widget/          # plugin lokal Android: widget Hari ini & Catat pengeluaran
tool/brand_assets.py             # membangkitkan turunan logo dari grou_source.png
```

## Menjalankan

Repo ini berisi kode Dart/Flutter (`lib/`, `pubspec.yaml`) tanpa folder platform native
(`android/`), karena dibuat tanpa Flutter SDK terpasang di lingkungan pengembangan ini.
Untuk menjalankan di perangkat:

```bash
flutter create --platforms=android .   # membangkitkan folder android/ di sekitar lib/ yang sudah ada
flutter pub get
flutter run
```

Nama yang tampil di launcher diatur di proyek native; lihat bagian "Nama aplikasi" di
[`ANDROID_SETUP.md`](../ANDROID_SETUP.md), termasuk cara memberi nama file APK `GroU.apk`.

### Test

```bash
flutter test                                                   # semua layar, tema Sol & Luna
flutter test --update-goldens --dart-define=SCREENSHOTS=true   # + tangkapan layar ke test/screenshots/
```

`test/theme_screens_test.dart` menggambar tiap layar dan sheet dengan data nyata (sqflite lewat
FFI) di kedua mode dan gagal bila ada overflow atau exception layout.

Locale tanggal Indonesia (`id_ID`) diinisialisasi otomatis saat aplikasi start.

## Keamanan

Pemetaan ke OWASP Mobile Top 10 (2024). Aplikasi ini offline: tanpa server, akun, atau
jaringan, jadi M1 (kredensial), M3 (autentikasi server), M5 (komunikasi) sebagian besar tidak
berlaku.

| Risiko | Penanganan |
|---|---|
| M2 Rantai pasok | Dependensi dipin di `pubspec.yaml`/`pubspec.lock`; font dan ikon dibundel lokal, tidak diambil dari CDN. |
| M3 Autentikasi | Kunci aplikasi: kode 6 digit atau pola, biometrik opsional (`biometricOnly`). 5 kali salah → dikunci sementara, makin lama tiap salah berikutnya. Pencocokan berjalan satu per satu, jadi percobaan bersamaan tidak bisa melewati batas. |
| M4 Validasi masukan | Query database memakai parameter (`whereArgs`); nama tabel/kolom di migrasi hanya konstanta. Gambar bukti maks. 40 MB sebelum didekode; nama file bukti dibuat aplikasi dan dicek polanya, jadi tidak bisa menunjuk ke luar foldernya. Impor nada dering hanya menerima `audio/*`, maks. 20 MB (dicek juga saat menyalin), nama berkas dibersihkan dari pemisah folder dan karakter kendali. Kanal `delete` hanya menerima URI MediaStore. Receiver widget tidak diekspor (`exported=false`); intent dari widget hanya membawa nama aksi, yang dicocokkan dengan daftar tetap di Dart. |
| M6 Privasi | Notifikasi memakai `NotificationVisibility.private`: isi (nama kegiatan, nominal pengeluaran) disembunyikan di layar kunci yang aman. Gambar bukti disimpan ulang tanpa EXIF (lokasi GPS, merek HP, waktu foto) dan hanya di folder privat aplikasi, tidak di galeri. Widget layar utama tidak menampilkan angka keuangan; dengan kunci *Semua*, widget Hari ini hanya menulis "Terkunci" dan judul kegiatan tidak dikirim ke widget. Ketukan widget Catat pengeluaran tetap melewati layar kunci aplikasi dan kunci Keuangan. |
| M8 Konfigurasi | Lihat `ANDROID_SETUP.md` bagian 4b: `allowBackup=false`, aturan ekstraksi data, tanpa cleartext, `FLAG_SECURE` opsional. |
| M9 Penyimpanan data | Kode kunci disimpan sebagai PBKDF2-HMAC-SHA256 bergaram acak 16 byte, 120.000 putaran, dibandingkan dengan waktu konstan. Hash lama (SHA-256 satu putaran) otomatis diganti saat kode benar dimasukkan. |
| M10 Kriptografi | `Random.secure()` untuk garam; PBKDF2 diuji terhadap vektor RFC 7914. |
| M7 Proteksi biner | Build rilis dengan `--obfuscate --split-debug-info`. |

Batasan yang diketahui:

- **Database tidak dienkripsi.** Kunci aplikasi adalah kunci tampilan. Di HP yang di-root atau
  lewat cadangan (bila `allowBackup` belum dimatikan), isi database bisa dibaca. Enkripsi penuh
  butuh dependensi baru (mis. SQLCipher) dan migrasi data, jadi belum dikerjakan.
- **Kode 6 digit hanya punya 1 juta kemungkinan.** PBKDF2 memperlambat percobaan offline
  (±0,4 detik per tebakan di desktop) tapi tidak membuatnya mustahil bagi yang sudah memegang
  isi database.
- **Penguncian sementara memakai jam perangkat**, jadi memajukan jam bisa mempersingkatnya.
