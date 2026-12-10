# Panduan JSON tema GroU

Satu tema = satu file JSON. Semua warna ditulis sebagai hex 6 digit `"#RRGGBB"` (tanpa alpha).
Palet dipasang di `lib/theme/app_theme.dart` (`AppColors`) dan didaftarkan di
`lib/theme/app_themes.dart` (`AppThemes.all`).

## Kerangka

```
{
  "id": "huruf-kecil-tanpa-spasi",
  "name": "Nama Tema",
  "description": "Satu kalimat pendek, maks ±60 karakter (tampil 2 baris di kartu Pilih tema)",
  "mode": "light" | "dark",
  "colors": { ...37 token wajib + 7 token opsional... }
}
```

- `id`: unik dan tidak boleh berubah setelah dipakai (disimpan di HP pengguna).
- `mode`: `"light"` untuk latar terang (ikon status bar gelap), `"dark"` untuk latar gelap.
- Nama `yellow` dan `orange` hanyalah nama peran, bukan warna wajib.
  - `orange` = aksen utama (tombol utama, isian kartu target, tab aktif).
  - `yellow` = aksen kedua (status hari ini, tombol "Tandai selesai", ring disiplin).

## Token wajib (37)

Dasar
- `bg`: latar layar
- `card`: permukaan kartu dan lembar (sheet)
- `ink`: teks utama
- `inkMuted`: teks keterangan
- `inkMuted2`: teks yang lebih pudar (hint, label kecil)
- `inkMuted3`: teks di chip netral / baris sekunder
- `line`: garis tepi kartu
- `lineSoft`: garis tepi halus, outline input
- `lineSoft2`: pemisah paling halus, latar kosong bar target

Aksen kedua (`yellow`)
- `yellow`: aksen kedua penuh
- `yellowBg`: latar kartu bernuansa yellow (paling muda)
- `yellowBorder`: tepi kartu yellow
- `yellowBorder2`: tepi yang lebih tegas; juga lingkaran latar di layar Pilih tema
- `yellowChipBg`: latar chip yellow; juga warna bawah gradasi layar Pilih tema
- `yellowChipBorder`: tepi chip yellow
- `yellowInk`: teks gelap di atas permukaan yellow muda
- `yellowInk2`: teks/ikon sedang di atas permukaan yellow muda
- `yellowInk3`: label kecil di kartu yellow
- `onYellow`: teks/ikon di atas yellow penuh

Aksen utama (`orange`)
- `orange`: aksen utama penuh
- `orangeChipBg`: latar chip orange; juga dasar panel kartu Pilih tema
- `orangeChipInk`: teks di atas chip orange, tautan kecil ("Ubah")
- `onOrange`: teks/ikon di atas orange penuh

Status & permukaan
- `cancelledDot`: titik/garis kegiatan dibatalkan, lingkaran status kosong
- `cancelledDot2`: versi sedikit lebih gelap (tombol sekunder, titik riwayat batal)
- `rowBg`: latar baris/chip netral, sel kalender berisi
- `cardWarm`: kartu yang disorot (kegiatan berjalan, toggle menyala)
- `cardCancelled`: kartu dibatalkan (sedikit lebih redup dari card)
- `inset`: kotak tersisip di dalam kartu (mis. alasan batal)
- `track`: jalur bar progres
- `iconFaint`: ikon pudar di status dibatalkan
- `dayMuted`: angka tanggal kalender tanpa catatan
- `navIdle`: ikon tab bawah yang tidak aktif
- `shadow`: warna dasar bayangan (biasanya = ink, opasitas diatur aplikasi)

Peringatan (terlambat, perlu dikejar, saldo minus, galat, hapus)
- `warning`: warna penuh (lingkaran "terlambat", tombol hapus)
- `warningBg`: latar chip/kotak peringatan
- `warningInk`: teks di atas warningBg

## Token opsional (7)

Boleh dihapus seluruhnya atau sebagian. Kalau tidak diisi, aplikasi memakai warna lama, jadi
tampilan tema tidak berubah.

| Token | Dipakai untuk | Bawaan bila kosong |
|---|---|---|
| `progress` | isian bar progres berbentuk garis (progres hari ini, proyeksi, cicilan, detail target) | `yellow` (di bar cicilan/proyeksi: `orange`) |
| `progressTrack` | jalur di belakang bar progres | `track` |
| `success` | status selesai: lingkaran centang, titik "hari sempurna" | `yellow` |
| `successBg` | latar chip "Tercapai", "Dana cukup" | `yellowChipBg` |
| `successInk` | teks chip sukses; bar cicilan yang sudah lunas | `yellowInk` |
| `tabActive` | ikon tab bawah yang aktif | `orange` |
| `targetFill` | isian kartu target (dicampur tipis di atas `card`) dan tepi kartu yang tercapai | `orange` |

## Aturan kontras (WCAG)

- `ink` di atas `bg`, `card`, dan `orangeChipBg` ≥ 4.5 : 1
- `inkMuted` di atas `card` ≥ 4.5 : 1
- `onOrange` di atas `orange` ≥ 4.5 : 1
- `onYellow` di atas `yellow` ≥ 4.5 : 1
- `yellowInk` di atas `yellowChipBg`, `orangeChipInk` di atas `orangeChipBg`, `warningInk` di atas
  `warningBg`, `successInk` di atas `successBg`: masing-masing ≥ 4.5 : 1
- Ikon PUTIH digambar di atas `warning` dan `success` (centang/tanda seru): keduanya ≥ 3 : 1
  terhadap `#FFFFFF`
- `warning` harus jelas beda dari `orange` (artinya "terlambat/bahaya", bukan aksen)
- `progress` dan `success` harus jelas beda dari `targetFill` (bawaan `orange`), karena kartu target memakai warna itu
- `tabActive` di atas `card` ≥ 3 : 1 (ikon)

## Di luar JSON

Ikon tema (Lucide) dan objek latar di layar Pilih tema (mis. gunung Parvata) diatur di kode.
Sebutkan ikon yang diinginkan saat mengirim JSON.

## Keluaran yang diminta

Kirim satu blok JSON lengkap sesuai kerangka di atas, tanpa komentar di dalam JSON.

## Contoh: Imperium

```json
{
  "id": "imperium",
  "name": "Imperium",
  "description": "Terakota Forum di atas marmer Atrium",
  "mode": "light",
  "colors": {
    "bg": "#F5F0E6",
    "card": "#FFFFFF",
    "ink": "#2E2B28",
    "inkMuted": "#62605E",
    "inkMuted2": "#757371",
    "inkMuted3": "#565351",
    "line": "#E4E3E3",
    "lineSoft": "#EDEDED",
    "lineSoft2": "#F5F4F4",
    "yellow": "#E2A06B",
    "yellowBg": "#FCF6F2",
    "yellowBorder": "#F6E2D3",
    "yellowBorder2": "#EFCBAE",
    "yellowChipBg": "#F9ECE1",
    "yellowChipBorder": "#F0D0B5",
    "yellowInk": "#483322",
    "yellowInk2": "#7A563A",
    "yellowInk3": "#725339",
    "onYellow": "#443020",
    "orange": "#C2502C",
    "orangeChipBg": "#F7E8E4",
    "orangeChipInk": "#9B4023",
    "cancelledDot": "#DDD8CF",
    "cancelledDot2": "#D3CFC6",
    "rowBg": "#FCFAF6",
    "cardWarm": "#FDFAF7",
    "cardCancelled": "#F8F5EF",
    "inset": "#F7F3EB",
    "track": "#F6E1D0",
    "iconFaint": "#C9C5BC",
    "dayMuted": "#C5C1B8",
    "navIdle": "#8C8881",
    "shadow": "#2E2B28",
    "onOrange": "#FFFFFF",
    "warning": "#C8274F",
    "warningBg": "#FCE9EE",
    "warningInk": "#8E1B3A",
    "progress": "#7D7B3A",
    "progressTrack": "#D5D5C0",
    "success": "#3E7D4F",
    "successBg": "#EAF3EA",
    "successInk": "#2D5A39"
  }
}
```
