# GroU — Detail fitur

> Dokumen ini berisi catatan fitur yang rinci (bahasa Indonesia), dipindahkan dari README lama.
> Ringkasan berbahasa Inggris ada di [README](../README.md); struktur kode, cara menjalankan, dan
> test ada di [DEVELOPMENT.md](DEVELOPMENT.md).

Aplikasi Flutter personal untuk melacak kedisiplinan menjalankan jadwal harian (format 24 jam).
Tampilan mengikuti desain "Daily Track" (handoff dari claude.ai/design); isi template bawaan
(23 kegiatan) dan daftar alasan pembatalan sesuai spesifikasi tertulis.

## Fitur

- **Hari Ini** — timeline vertikal dari template yang berlaku untuk hari itu. Headernya menempel
  (`SliverPersistentHeader`): saat daftar digulung, tanggal dan chip hari beruntun melipat hingga
  tersisa bar progresnya saja. Latar header ikut memudar dan bar progres menjadi kaca buram semi
  transparan, jadi kegiatan terlihat lewat di belakang dan di sekelilingnya, dan baru hilang di
  batas app bar (lonceng notifikasi dan pengaturan).
- **Autentikasi** — Pengaturan → Keamanan → Autentikasi. Bawaannya tidak ada kunci; bisa dipilih
  **Semua** (layar kunci tiap aplikasi dibuka) atau **Pilih bagian** (Keuangan, Dompet Saya,
  Target, Agenda — boleh lebih dari satu). **Metode**: PIN 6 digit atau **pola** (sambungkan minimal
  4 titik di papan 3 × 3; titik yang dilompati di garis lurus ikut tersambung), bisa diganti lewat
  Ubah metode setelah memasukkan yang lama. Biometrik opsional di atasnya, dengan PIN/pola sebagai
  cadangan. Sekali dibuka, aplikasi tetap terbuka sampai ditinggal di latar belakang lebih dari 1
  menit. Lima kali salah → dikunci sementara 30 detik, bertambah tiap kesalahan berikutnya. Saat
  kunci aktif, halaman Autentikasi sendiri juga butuh PIN/pola. PIN/pola disimpan sebagai hash
  SHA-256 bergaram; ini kunci tampilan, data di database tidak dienkripsi. Biometrik di Android
  butuh penyesuaian di `ANDROID_SETUP.md` bagian 4.
- **Notifikasi** — Pengaturan → Pengingat: sakelar **Notifikasi** utama (mati = tidak ada
  notifikasi apa pun) dan **Setelan notifikasi** untuk tiap jenis: kegiatan (10 menit sebelum
  mulai), agenda, ringkasan harian (pagi 06.00, malam 21.30), **pengingat pengeluaran** —
  sekali sebulan saat pengeluaran bulan berjalan mencapai 70% dari pemasukannya — dan
  **pengingat jatuh tempo** (H-2 dan hari H pukul 09.00 untuk tagihan/cicilan yang belum
  ditandai dibayar).
  Paling atas ada **Nada dering** (bawaan perangkat, nada sistem, atau file audio yang
  diunggah) dan **Pustaka nada dering** (nada yang pernah dipakai; bisa diputar, dipakai lagi,
  atau dihapus). File unggahan disalin ke folder `Notifications/GroU` lewat MediaStore supaya
  sistem bisa membunyikannya (butuh Android 10+); tiap nada memakai saluran notifikasi sendiri
  karena di Android 8+ nada saluran tidak bisa diubah setelah dibuat. Sisi native ada di plugin
  lokal `packages/grou_sound`, jadi tidak ada yang perlu diubah di folder `android/`.
- **Navigasi** — empat tab ikon di bawah (Hari Ini, Agenda, Target, Keuangan), bisa diketuk
  atau digeser kanan-kiri. **Pengaturan** dibuka dari ikon profil di kanan lonceng notifikasi.
  Isi aplikasi berada di panel bersudut bulat di dalam bingkai sewarna tinta tema; navbar hanya
  ikon di bingkai bawah. Tab aktif ditandai **pil cair**: saat tab diketuk, tepi depannya berlari
  duluan sampai menutupi tab asal dan tujuan sambil menipis, lalu tepi belakang menyusul dengan
  pantulan kenyal kecil; saat halaman digeser jari, pil mengikuti dengan gerak yang sama; menekan
  tab lain membuat pil condong ke arahnya. Ikon berganti warna tepat sebatas bentuk pil. Subpage
  yang dibuka dari halaman utama **mengembang dari panel** memenuhi layar, lalu menyusut kembali
  saat ditutup.
- **Keuangan** — pengeluaran bulanan dan rancangan tabungan:
  - **Gaji** diisi sekali dan berlaku tiap bulan sampai diubah; mengubahnya tidak mengubah bulan
    lalu. **Pemasukan lain** (bonus, freelance) dicatat per transaksi.
  - **Pengeluaran tetap** (kos, cicilan, langganan) diisi sekali dan otomatis terhitung tiap
    bulan; mengubah jumlahnya berlaku mulai bulan ini. **Pengeluaran tidak tetap** dicatat per
    transaksi dengan kategori.
  - **Tetap & cicilan** punya halaman sendiri, dibuka dengan mengetuk kartu dompet (bulan lalu
    hanya bisa dilihat); tab Keuangan sendiri hanya berisi riwayat transaksi.
    **Saklar Pengeluaran tetap / Cicilan** di atas daftar (bergeser saat pindah tab), dengan total
    tab di bawahnya. Cicilan ada dua jenis:
    - **Terikat**: nominal per bulan + tenor + bulan mulai; total dihitung, otomatis masuk
      pengeluaran tetap tiap bulan dan berhenti setelah tenor (mis. "3/12 bulan · sisa Rp2,7 jt").
      Tenor boleh dikosongkan lalu diisi nanti; bisa ditandai lunas.
    - **Tidak terikat**: total utang, dibayar kapan saja dengan nominal bebas. Tiap pembayaran
      dicatat sebagai pengeluaran tidak tetap bulan itu; lunas otomatis saat terbayar penuh.
    - Pengeluaran tetap lama berkategori "Cicilan & utang" yang masih berjalan otomatis pindah ke
      tab Cicilan (database v9), tanpa tenor.
  - **Jatuh tempo & sudah dibayar** — pengeluaran tetap dan cicilan terikat bisa diberi
    **tanggal jatuh tempo** tiap bulan (1–31; bulan yang lebih pendek memakai tanggal terakhirnya,
    mis. tgl 31 → 28 Feb). Di sheet-nya ada **Sudah dibayar \<bulan\>** dengan bukti opsional; di
    daftar Tetap & cicilan ada **centang cepat** di tiap baris (mencabut centang yang berbukti
    meminta konfirmasi karena buktinya ikut terhapus) dan status jatuh tempo: *Jatuh tempo tgl 5*,
    *besok/lusa*, *hari ini*, *Terlambat n hari*, atau *Sudah dibayar*. Tab Keuangan menampilkan
    banner **n tagihan perlu dibayar** (maks. tiga baris) untuk yang dekat, hari ini, atau
    terlambat. Notifikasi **Pengingat jatuh tempo** muncul H-2 dan hari H pukul 09.00 untuk yang
    belum dibayar; bulan ini dan bulan depan dijadwalkan sekaligus dan diperbarui tiap data
    keuangan dimuat. Status bayar hanya penanda — jumlahnya tetap terhitung otomatis tiap bulan.
    Mengubah jumlah pengeluaran tetap (yang memecah barisnya) ikut memindahkan status bayar bulan
    ini ke baris baru. Tombol lama "Tandai lunas" di cicilan menjadi **Lunasi & akhiri bulan ini**
    supaya tidak tertukar dengan "Sudah dibayar".
  - **Sertakan bukti** (saklar, mati secara bawaan) di modal **Catat pengeluaran**, **Bayar**
    utang, dan sunting cicilan terikat (bukti bayar bulan ini). Gambar diambil dari **kamera**
    (aplikasi kamera bawaan HP) atau **galeri**; semua format yang bisa dibuka HP diterima (JPEG,
    PNG, WebP, GIF, BMP, HEIC). Sebelum disimpan, gambar selalu direduksi: diputar sesuai
    orientasi kamera, sisi terpanjang maks. 1600 px, transparansi diratakan putih, disimpan ulang
    sebagai JPEG kualitas 70 (±150–400 KB), dan **metadata EXIF dibuang** (termasuk lokasi GPS).
    File disimpan di folder privat aplikasi; database hanya menyimpan namanya (kolom
    `finance_entries.proof`, dan sejak v11 tabel `recurring_payments` per pengeluaran tetap/cicilan
    per bulan — baris berarti sudah dibayar, bukti opsional; isi `installment_payments` v10
    dipindah ke sana). Transaksi
    berbukti diberi ikon klip di riwayat (diketuk → layar penuh, bisa dicubit); bukti bisa
    diganti, dihapus, atau dimatikan saat menyunting. Menghapus transaksi atau cicilan ikut
    menghapus file buktinya.
  - Halaman utamanya ringkas: **dompet** (proyeksi sisa bulan berjalan, atau sisa bulan yang sudah
    lewat: pendapatan − pengeluaran tetap / tidak tetap), tombol pengeluaran & pemasukan,
    pengeluaran tetap, dan transaksi. Bulan sebelumnya bisa dibuka lewat tombol bulan.
  - **Tarik dompet ke bawah** lalu lepas: hanya kartu dompet yang bergerak (menimpa isi di
    bawahnya, halaman tetap diam) dan memantul kembali seperti ketapel, lalu tombol **Dompet Saya**
    muncul di atas dompet. Tarikan ke atas pada kartu tetap menggulir halaman. Dompet Saya berisi tabungan nyata dan proyeksinya,
    lalu **laporan bulan aktif** (pendapatan, pengeluaran tetap dan tidak tetap, dan sisa bulan ini
    dalam angka nyata), lalu **rata-rata per kategori** sejak bulan pertama pencatatan: total tiap
    kategori dibagi jumlah bulan sampai bulan ini, termasuk bulan berjalan dan bulan yang kosong
    (Nov Rp200 rb + Des Rp100 rb = Rp150 rb/bulan), dengan pengeluaran bulan ini sebagai pembanding.
  - **Proyeksi tabungan** memakai sisa rata-rata dari bulan-bulan yang sudah selesai (bulan berjalan
    tidak ikut, kecuali belum ada bulan yang selesai, sebagai perkiraan sementara).
  - **Saldo tabungan** = saldo yang diisi + sisa tiap bulan yang sudah selesai − penarikan
    tabungan. **Proyeksi** saldo di akhir tiap tahun sampai lima tahun ke depan, bila sisa per
    bulan tetap seperti rata-rata.
- **Hari libur & pengecualian** — Pengaturan → Template kegiatan → **Hari libur &
  pengecualian** (atau **Tandai libur** di bawah daftar agenda tanggal mana pun). Tandai satu
  tanggal atau rentang (maks. 62 hari sekali simpan) sebagai **Libur** dengan keterangan
  (pilihan cepat Sakit, Cuti, Mudik, Libur nasional, atau teks sendiri), atau pakai **Template
  lain** khusus tanggal itu. Pada hari libur:
  - Hari Ini menampilkan kartu **Hari ini libur · keterangan** dengan **Batalkan libur**, tanpa
    daftar kegiatan; pengingat kegiatan tidak berbunyi, ringkasan pagi berbunyi "Hari ini libur".
  - Streak (hari sempurna dan hari lengkap untuk target) **melewati** hari libur: tidak menambah,
    tapi juga tidak memutus. Rata-rata 7 hari di Statistik tidak menghitungnya (batangnya diganti
    tanda *libur*), dan kisi 28 hari di target streak menandainya.
  - Agenda menandai tanggal libur dengan titik kuning tua dan keterangannya.
  Daftar pengecualian dikelompokkan jadi rentang (hari ini & ke depan, lalu yang sudah lewat);
  ketuk untuk menghapus. Rentang baru menimpa pengecualian lama di tanggal yang sama; log yang
  sudah tercatat tidak dihapus. Menghapus template ikut menghapus tanggal yang memakainya.
  Karena pengingat kegiatan dijadwalkan berulang harian dari jadwal hari ini, saat hari ini atau
  besok punya pengecualian pengingatnya dijadwalkan sekali saja untuk sisa hari ini, lalu disusun
  ulang saat aplikasi dibuka. Tersimpan di tabel `day_overrides` (v11), satu baris per tanggal.
- **Widget layar utama (Android)** — dua widget dari plugin lokal `packages/grou_widget`:
  - **GroU · Hari ini** (3 × 2, bisa diubah ukurannya): kegiatan **sekarang** (yang sedang berjalan
    dan belum dicentang) atau **berikutnya** dengan jam dan "n mnt lagi", atau kegiatan pertama
    **besok**/hari kerja berikutnya bila hari ini sudah habis; progres hari ini (mis. 3/23) dengan
    batang progres (Android 12+); kartu libur pada hari libur. Ketuk → Hari Ini.
  - **GroU · Catat pengeluaran** (3 × 1): ketuk → tab Keuangan lalu formulir **Catat
    pengeluaran**. Kunci tetap berlaku: layar kunci aplikasi dan kunci bagian Keuangan dibuka
    dulu. Widget ini tidak menampilkan angka keuangan apa pun.
  - Warnanya mengikuti bingkai tema aktif (latar tinta, teks warna latar, aksen oranye).
  - Aplikasi mengirim jadwal 7 hari ke depan (status centang hanya untuk hari ini) beserta offset
    zona waktu aplikasi, hanya bila isinya berubah; widget menghitung sendiri kegiatan yang
    berjalan dari jam HP, jadi tetap benar seminggu walau aplikasi tidak dibuka, dan menyegarkan
    diri sekitar batas kegiatan berikutnya lewat alarm inexact (tanpa izin alarm presis).
  - Bila kunci **Semua** aktif, widget hanya menampilkan "Terkunci" tanpa judul kegiatan.
- **Tampilan default polos** — kartu kegiatan tampil apa adanya. Tombol **Batalkan** dan **Tandai
  selesai** hanya muncul pada kegiatan yang jamnya sedang berjalan (di dalam rentang
  mulai–selesai); kegiatan lain tetap bisa ditandai lewat lingkaran centang di kanan kartu.
- **Tandai selesai** — status ditentukan otomatis: *selesai tepat waktu*, atau *terlambat* bila
  ditandai lebih lama dari jendela toleransi setelah rentang waktunya **usai**. Toleransinya
  bisa diatur di Pengaturan → Aturan pelacakan (0 mnt–2 jam, bawaan 35 mnt) dan tersimpan di
  database; status yang sudah tercatat tidak dihitung ulang.
- **Ikon & layar pembuka GroU** — ikon launcher (termasuk adaptif Android) dan splash native
  dibangkitkan dari `assets/branding/` lewat `flutter_launcher_icons` dan
  `flutter_native_splash`. Begitu Flutter siap, `LaunchSplash` melanjutkan dari frame yang sama:
  logo melambung kecil lalu memudar ke layar Hari Ini (dipersingkat bila animasi sistem
  dimatikan).
- **Tema khas** — tidak ada lagi mode terang/gelap; tiap tema punya palet sendiri. Pengaturan →
  Tampilan → Tema: *Ikuti perangkat* (Sol saat HP terang, Luna saat gelap), **Sol** (krem
  terang, persis desain), **Luna** (cokelat hangat gelap), atau **Soren** (bahasa Biak untuk laut,
  bertema Raja Ampat: pasir pantai dengan aksen biru dan toska), atau **Parvata** (Sanskerta untuk
  gunung: biru kabut dengan aksen hijau willow), atau **Imperium** (terakota Romawi di atas
  marmer, progres zaitun, status selesai hijau), atau **Abyssus** (gelap: biru-hijau palung
  Mariana dengan seafoam), atau **Gründorf** (padang hijau di bawah langit biru muda;
  objek latar di Pilih tema masih placeholder). Objek latar Sol, Luna, Soren, Imperium,
  Abyssus, dan Gründorf masih placeholder (`lib/theme/theme_objects.dart`). Format JSON palet ada di `docs/THEME_JSON.md`. Semua dipilih dari layar penuh *Pilih tema*
  (`lib/screens/theme_picker_screen.dart`): carousel satu tema per halaman, seluruh layar ikut
  berganti warna saat digeser, dan baru disimpan saat menekan *Pakai*; peringatan tetap merah koral lewat token `warning`. Pilihan tersimpan di database
  dan dibaca sebelum frame pertama; pilihan lama terang/gelap otomatis jadi Sol/Luna. Daftar
  tema ada di `lib/theme/app_themes.dart`, paletnya (`AppColors`, sebuah `ThemeExtension`) di
  `lib/theme/app_theme.dart`; widget mengambilnya lewat `AppColors.of(context)`, jadi tidak ada
  warna hex yang ditulis langsung di layar. Tema baru cukup menambah satu palet dan satu entri.
- **Zona waktu bisa dipilih** — WIB / WITA / WIT, diatur lewat Pengaturan → Zona waktu dan
  tersimpan di database. Seluruh perhitungan (jendela aktif, keterlambatan, tanggal log, streak,
  statistik) memakai zona itu lewat `lib/utils/app_time.dart`, bukan zona waktu perangkat.
  Ketiganya offset tetap dan Indonesia tanpa DST, jadi tidak perlu basis data zona waktu IANA.
- **Guard status** — kegiatan yang jam mulainya belum tiba tidak bisa dicentang; kegiatan
  berstatus *terlambat* langsung final (tanpa ini, mencabut centang lalu menandai ulang akan
  menghapus keterlambatannya); dan catatan yang sudah lewat jendela toleransi dari akhir rentang juga
  terkunci. Ketukan yang terblokir menjelaskan alasannya lewat snackbar.
- **Tahan kartu: Batalkan / Ingatkan** — tahan (long-press) kartu kegiatan mana pun.
  **Batalkan** membuka sheet alasan (selama catatannya belum terkunci), termasuk kegiatan yang
  belum dimulai. **Ingatkan** memasang pengingat n menit sebelum mulai (5/10/15/30 mnt, 1 jam,
  atau angka sendiri), bawaannya sekali untuk hari ini; pilih hari Sen–Min di popup yang sama
  supaya berulang. Kegiatannya otomatis masuk Agenda sebagai agenda tertaut (ikon daftar
  tugas di kartunya), memakai nada dering dan sakelar notifikasi agenda; bila notifikasi mati,
  popup menawarkan untuk menyalakannya. Kartu yang punya pengingat hari ini menampilkan ikon
  lonceng. Membatalkan kegiatan melewati pengingatnya untuk hari itu saja. Judul dan jam agenda
  tertaut otomatis mengikuti kegiatannya saat template diubah; bila kegiatannya dihapus dari
  template, agendanya tetap ada sebagai agenda biasa.
- **Animasi status** — selesai, terlambat, dan dibatalkan memakai urutan yang sama: cincin
  menyapu melingkar, lingkaran terisi, lalu tandanya digambar goresan demi goresan (centang;
  tanda seru untuk terlambat, garis lalu titiknya; silang untuk dibatalkan, dua goresan tanpa
  isian) (`lib/widgets/animated_check_circle.dart`). Irama dan proporsinya diambil dari aset animasi
  yang disediakan, tapi digambar sebagai vektor agar transparan, tajam, dan ikut warna palet.
- **Data lokal** — sqflite dengan skema v11: `daily_logs`, `app_settings`, `templates`,
  `template_activities`, `day_assignments`, `day_overrides`, `agenda_items`, `agenda_occurrences`,
  `targets`, `target_entries`, `salary_changes`, `finance_entries`, `recurring_expenses` (dengan
  `dueDay`), `recurring_payments`, `debts`. Migrasi dari
  skema lama menjaga log yang sudah ada. Menyunting template mempertahankan id kegiatannya, jadi
  log lama tetap menunjuk ke kegiatan yang benar.
- **Batalkan kegiatan** — bottom sheet memilih alasan singkat (chip) termasuk opsi teks bebas
  ("Lainnya"), tercatat ke riwayat dengan tanggal & jam.
- **Agenda** — acara dan rencana di luar rutinitas template (rapat, ujian, gym). Kalender bulanan
  menandai tanggal yang punya agenda (titik oranye, pudar bila semuanya selesai); ketuk tanggal
  untuk melihat daftarnya, ketuk agenda untuk menyunting.
  - Sepanjang hari atau berjam, dengan catatan opsional.
  - **Berulang**: harian, mingguan (pilih harinya), bulanan, tahunan, dengan tanggal akhir
    opsional. Tanggal yang tidak ada di bulan itu (mis. 31) dilewati. Menghapus agenda berulang
    bisa untuk satu tanggal saja atau semuanya.
  - **Ditandai selesai** per tanggal, jadi agenda berulang tidak ikut selesai di minggu berikutnya.
  - **Pengingat** X menit sebelum mulai (atau pukul 06.00 / H-1 20.00 untuk agenda sepanjang
    hari), dijadwalkan untuk 30 hari ke depan dan diperbarui tiap aplikasi dibuka. Kemunculan yang
    sudah selesai tidak diingatkan.
  - Titik status riwayat (sempurna / terlambat / batal) tidak lagi tampil di sini, tapi tetap
    tersedia di `lib/widgets/history_status.dart` untuk dipakai lagi.
- **Target** — empat jenis, masing-masing dengan halaman detail:
  - **Streak**: hari beruntun yang semua kegiatannya selesai (terlambat tetap dihitung, pembatalan
    memutus), dihitung otomatis dari log. Hari ini yang belum lengkap tidak memutus streak, begitu
    juga hari libur.
    Detailnya menampilkan rekor terpanjang dan kisi 28 hari terakhir.
  - **Angka**: catat nilai menuju target, naik atau turun (berat badan 80 → 72 kg, bench press
    60 → 100 kg). Detailnya berisi grafik garis riwayat dengan garis target. Bila riwayat
    lebih dari 2 minggu, minggu-minggu lalu diratakan (rata-rata per minggu Senin–Minggu) menjadi
    kurva mulus tanpa titik (monoton, tanpa puncak palsu), menyambung ke input minggu ini yang
    tetap tampil per titik. Geser grafik untuk membaca nilai: di kurva nilainya perkiraan (≈),
    di minggu ini nilai aslinya.
  - **Hitungan**: tambah +1 dari halaman detail (tahan untuk jumlah lain), total atau direset per
    minggu/bulan/tahun. Detailnya menampilkan jumlah per periode.
  - **Finansial & keinginan** (dana darurat, laptop): progresnya dibaca dari saldo tabungan di
    Keuangan, tanpa menyisihkan apa pun — target ini pengingat. Selama saldo belum cukup, kartunya
    menampilkan perkiraan bulan saat dana cukup dengan sisa rata-rata per bulan. Bila sudah cukup:
    **Dana sangat mencukupi** kalau sisa setelah beli ≥ 80% saldo, selain itu **Dana cukup**. Saldo
    baru berkurang setelah ditandai **Sudah dibeli** (dengan konfirmasi), dicatat sebagai penarikan
    tabungan, dan target pindah ke arsip; pembeliannya bisa dibatalkan dari detail target.
  - Status **Tercapai / Sesuai jalur / Perlu dikejar / Lewat tenggat** dibandingkan dengan laju
    yang dibutuhkan menuju tenggat atau akhir periode. Target bisa diarsipkan atau dihapus.
- **Pengaturan → Lainnya**
  - **Statistik** — ring disiplin mingguan, grafik batang per hari, peringkat alasan pembatalan
    paling sering, dan catatan otomatis (kegiatan yang paling sering dibatalkan).
  - **Log pembatalan** — semua pembatalan dalam daftar, dikelompokkan per hari: hari terbaru
    terbuka, sisanya terlipat.
- **Template & Kelola Template** — Pengaturan menampilkan template yang aktif hari ini, dan kartu
  **Kelola Template** membuka layar untuk menyunting template, membuat yang baru, menghapus, serta
  menentukan template mana yang dipakai pada hari apa (Senin–Minggu).
- **Notifikasi terjadwal** — pengingat tiap kegiatan (10 menit sebelum mulai), ringkasan pagi
  06:00, dan ringkasan malam 21:30, lewat `flutter_local_notifications`. Izin sistem diminta saat
  toggle dinyalakan. Lihat `ANDROID_SETUP.md` untuk penyesuaian manifest yang perlu ditambahkan.
- **Feed notifikasi** — dibangun dari log aktivitas nyata (bukan data contoh). App bar hanya
  memuat tombol lonceng ini, tanpa border.
- **Ikon Lucide** — seluruh ikon memakai `lucide_icons_flutter`, yang membundel `lucide.ttf`
  sebagai aset paket sehingga tidak ada pengambilan dari CDN saat aplikasi berjalan.
- **Tipografi tanpa CDN** — tiga famili huruf dibundel lokal di `assets/fonts/`: **Bricolage
  Grotesque** untuk judul, **Schibsted Grotesk** untuk label & keterangan, dan **Onest** untuk
  sisanya (lihat `AppFonts` di `lib/theme/app_theme.dart`). Paket `google_fonts` sudah dilepas
  karena mengunduh font saat runtime.
- Data disimpan lokal dengan `sqflite`, tanpa backend.

## Rencana ke depan

- **Laporan progres nyata (PDF)** — saat target angka tercapai, ada opsi melihat dan mengekspor
  progres aslinya: semua input per tanggal, bukan kurva rata-rata mingguan di grafik.
- **Multi-bahasa** — fondasinya baru sebagian: `flutter_localizations` dan `intl` sudah terpasang,
  tapi hanya `id_ID`. Langkahnya:
  1. Pindahkan ±380 teks UI yang masih tertulis langsung ke `lib/l10n/app_id.arb` (`gen-l10n`),
     lalu panggil lewat `AppLocalizations.of(context)`.
  2. Kalimat rangkaian (mis. `'${n} agenda'`, "Terbayar X dari Y") diubah ke format ICU supaya
     urutan kata dan bentuk jamak bisa berbeda per bahasa.
  3. Label/keterangan enum di `lib/models/` dan teks notifikasi di `NotificationService` ikut
     diterjemahkan (notifikasi butuh akses terjemahan di luar widget).
  4. Ganti `'id_ID'` yang tertulis langsung di 16 file dengan lokal bahasa aktif; tambah pilihan
     Bahasa di Pengaturan.
  5. Tambah `app_en.arb` sebagai bahasa kedua. Data yang sudah tersimpan (kategori bawaan, data
     contoh) tetap dalam bahasa saat dibuat.
