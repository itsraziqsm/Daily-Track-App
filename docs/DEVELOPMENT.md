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
  utils/app_time.dart            # zona waktu aktif (WIB/WITA/WIT) & helper waktu
assets/branding/                 # logo GroU + turunannya untuk ikon & splash
packages/grou_sound/           # plugin lokal Android: pemilih nada, impor ke MediaStore, pratinjau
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
