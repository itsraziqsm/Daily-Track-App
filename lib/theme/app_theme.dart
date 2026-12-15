import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/app_frame.dart';

/// Tiga famili huruf, semuanya dibundel lokal di `assets/fonts/`.
class AppFonts {
  /// Judul layar dan angka display.
  static const title = 'BricolageGrotesque';

  /// Label bagian, eyebrow, dan baris keterangan di bawah judul.
  static const subtitle = 'SchibstedGrotesk';

  /// Sisanya — huruf dasar seluruh aplikasi.
  static const body = 'Onest';
}

/// Palet aplikasi, dipasang sebagai [ThemeExtension] supaya tiap widget
/// mengambil warnanya dari tema yang sedang aktif lewat [AppColors.of].
///
/// Tiap tema (lihat [AppThemes]) adalah satu palet lengkap. [sol] diambil
/// persis dari desain "Daily Track" (claude.ai/design handoff). [luna]
/// menurunkannya: latar cokelat hangat yang sangat gelap alih-alih hitam
/// netral, kuning dan oranye aksen tetap sama, dan permukaan bernuansa
/// kuning/oranye diganti versi redupnya dengan tinta yang terang.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Brightness brightness;

  final Color bg;
  final Color card;
  final Color ink;
  final Color inkMuted;
  final Color inkMuted2;
  final Color inkMuted3;
  final Color line;
  final Color lineSoft;
  final Color lineSoft2;

  final Color yellow;
  final Color yellowBg;
  final Color yellowBorder;
  final Color yellowBorder2;
  final Color yellowChipBg;
  final Color yellowChipBorder;
  final Color yellowInk;
  final Color yellowInk2;
  final Color yellowInk3;

  /// Tinta di atas tombol kuning penuh.
  final Color onYellow;

  final Color orange;
  final Color orangeChipBg;
  final Color orangeChipInk;

  final Color cancelledDot;
  final Color cancelledDot2;
  final Color rowBg;

  /// Kartu yang sedang disorot: kegiatan berjalan, toggle menyala, catatan.
  final Color cardWarm;

  /// Kartu kegiatan yang dibatalkan, sedikit lebih redup dari [card].
  final Color cardCancelled;

  /// Kotak tersisip di dalam kartu, mis. baris alasan pembatalan.
  final Color inset;

  /// Jalur bar progres dan ring di atas kartu kuning.
  final Color track;

  /// Ikon pudar di lingkaran status yang dibatalkan.
  final Color iconFaint;

  /// Tanggal kalender tanpa catatan.
  final Color dayMuted;

  /// Ikon tab yang tidak aktif.
  final Color navIdle;

  /// Warna dasar bayangan.
  final Color shadow;

  /// Teks/ikon di atas warna [orange] penuh (tombol utama).
  final Color onOrange;

  /// Peringatan: terlambat, perlu dikejar, saldo minus, galat, hapus. Di
  /// Sol/Luna sama dengan oranye; tema dengan aksen dingin memakai warna
  /// hangat tersendiri supaya artinya tetap terbaca.
  final Color warning;
  final Color warningBg;
  final Color warningInk;

  // Token opsional. Tema yang tidak mengisinya memakai warna lama
  // (lihat getter di bawah), jadi tampilannya tidak berubah.
  final Color? _progress;
  final Color? _progressTrack;
  final Color? _success;
  final Color? _successBg;
  final Color? _successInk;
  final Color? _tabActive;
  final Color? _targetFill;

  /// Isian bar progres berbentuk garis. Bawaan: [yellow].
  Color get progress => _progress ?? yellow;

  /// Jalur di belakang bar progres. Bawaan: [track].
  Color get progressTrack => _progressTrack ?? track;

  /// Status selesai/tercapai: centang, titik riwayat, hari beruntun.
  /// Bawaan: [yellow].
  Color get success => _success ?? yellow;

  /// Latar chip berstatus berhasil. Bawaan: [yellowChipBg].
  Color get successBg => _successBg ?? yellowChipBg;

  /// Tinta chip berstatus berhasil. Bawaan: [yellowInk].
  Color get successInk => _successInk ?? yellowInk;

  /// Ikon tab bawah yang aktif. Bawaan: [orange].
  Color get tabActive => _tabActive ?? orange;

  /// Isian kartu target (dicampur tipis di atas [card]) dan tepi kartu yang
  /// tercapai. Bawaan: [orange].
  Color get targetFill => _targetFill ?? orange;

  /// Seperti [progress], untuk tempat yang dulu memakai [before] (mis.
  /// oranye di bar cicilan) supaya tema tanpa token ini tetap sama.
  Color progressOr(Color before) => _progress ?? before;

  /// Seperti [progressTrack], dengan warna lama [before].
  Color progressTrackOr(Color before) => _progressTrack ?? before;

  /// Seperti [successInk], dengan warna lama [before].
  Color successInkOr(Color before) => _successInk ?? before;

  const AppColors({
    required this.brightness,
    required this.bg,
    required this.card,
    required this.ink,
    required this.inkMuted,
    required this.inkMuted2,
    required this.inkMuted3,
    required this.line,
    required this.lineSoft,
    required this.lineSoft2,
    required this.yellow,
    required this.yellowBg,
    required this.yellowBorder,
    required this.yellowBorder2,
    required this.yellowChipBg,
    required this.yellowChipBorder,
    required this.yellowInk,
    required this.yellowInk2,
    required this.yellowInk3,
    required this.onYellow,
    required this.orange,
    required this.orangeChipBg,
    required this.orangeChipInk,
    required this.cancelledDot,
    required this.cancelledDot2,
    required this.rowBg,
    required this.cardWarm,
    required this.cardCancelled,
    required this.inset,
    required this.track,
    required this.iconFaint,
    required this.dayMuted,
    required this.navIdle,
    required this.shadow,
    required this.onOrange,
    required this.warning,
    required this.warningBg,
    required this.warningInk,
    Color? progress,
    Color? progressTrack,
    Color? success,
    Color? successBg,
    Color? successInk,
    Color? tabActive,
    Color? targetFill,
  })  : _progress = progress,
        _progressTrack = progressTrack,
        _success = success,
        _successBg = successBg,
        _successInk = successInk,
        _tabActive = tabActive,
        _targetFill = targetFill;

  /// Tema Sol: krem terang.
  static const sol = AppColors(
    brightness: Brightness.light,
    bg: Color(0xFFF4F2EE),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF2B251E),
    inkMuted: Color(0xFF6F6555),
    inkMuted2: Color(0xFF7D7263),
    inkMuted3: Color(0xFF6B6153),
    line: Color(0xFFF1EBE0),
    lineSoft: Color(0xFFECE5D9),
    lineSoft2: Color(0xFFF4F0E8),
    yellow: Color(0xFFFFC93C),
    yellowBg: Color(0xFFFFFBF0),
    yellowBorder: Color(0xFFFFEDBF),
    yellowBorder2: Color(0xFFFFDE8F),
    yellowChipBg: Color(0xFFFFF4D1),
    yellowChipBorder: Color(0xFFFFE08A),
    yellowInk: Color(0xFF5C4408),
    yellowInk2: Color(0xFF7A5C12),
    yellowInk3: Color(0xFF6D5A2F),
    onYellow: Color(0xFF4A3708),
    orange: Color(0xFFF0871F),
    orangeChipBg: Color(0xFFFFF1E2),
    orangeChipInk: Color(0xFFA2500C),
    cancelledDot: Color(0xFFE4DDD1),
    cancelledDot2: Color(0xFFDCD4C6),
    rowBg: Color(0xFFFDFCF9),
    cardWarm: Color(0xFFFFFCF3),
    cardCancelled: Color(0xFFFAF8F4),
    inset: Color(0xFFF7F4EE),
    track: Color(0xFFF3E6C8),
    iconFaint: Color(0xFFD8CFBE),
    dayMuted: Color(0xFFD0C7B6),
    navIdle: Color(0xFF9C927F),
    shadow: Color(0xFF2B251E),
    onOrange: Color(0xFFFFFFFF),
    warning: Color(0xFFF0871F),
    warningBg: Color(0xFFFFF1E2),
    warningInk: Color(0xFFA2500C),
  );

  /// Tema Luna: cokelat gelap.
  static const luna = AppColors(
    brightness: Brightness.dark,
    bg: Color(0xFF16130F),
    card: Color(0xFF221E18),
    ink: Color(0xFFF3EDE3),
    inkMuted: Color(0xFFB2A794),
    inkMuted2: Color(0xFFA09581),
    inkMuted3: Color(0xFFBDB2A0),
    line: Color(0xFF332D24),
    lineSoft: Color(0xFF3E372D),
    lineSoft2: Color(0xFF2C271F),
    yellow: Color(0xFFFFC93C),
    yellowBg: Color(0xFF282012),
    yellowBorder: Color(0xFF4A3B17),
    yellowBorder2: Color(0xFF6A5319),
    yellowChipBg: Color(0xFF3A2E12),
    yellowChipBorder: Color(0xFF6B5419),
    yellowInk: Color(0xFFFFE4A3),
    yellowInk2: Color(0xFFF2CE78),
    yellowInk3: Color(0xFFD8BE85),
    onYellow: Color(0xFF4A3708),
    orange: Color(0xFFF0871F),
    orangeChipBg: Color(0xFF3B2514),
    orangeChipInk: Color(0xFFFFAE6B),
    cancelledDot: Color(0xFF4A4237),
    cancelledDot2: Color(0xFF574E42),
    rowBg: Color(0xFF29241D),
    cardWarm: Color(0xFF2A2215),
    cardCancelled: Color(0xFF1C1914),
    inset: Color(0xFF2B261F),
    track: Color(0xFF41351A),
    iconFaint: Color(0xFF6B6153),
    dayMuted: Color(0xFF5E5549),
    navIdle: Color(0xFF7E7465),
    shadow: Color(0xFF000000),
    onOrange: Color(0xFFFFFFFF),
    warning: Color(0xFFF0871F),
    warningBg: Color(0xFF3B2514),
    warningInk: Color(0xFFFFAE6B),
  );

  /// Tema Soren (bahasa Biak: laut), terinspirasi Raja Ampat: pasir pantai
  /// dengan air biru kehijauan.
  static const soren = AppColors(
    brightness: Brightness.light,
    bg: Color(0xFFF7F2E6),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF12354C),
    inkMuted: Color(0xFF4B6577),
    inkMuted2: Color(0xFF607887),
    inkMuted3: Color(0xFF3D596C),
    line: Color(0xFFE0E5E8),
    lineSoft: Color(0xFFEBEEF0),
    lineSoft2: Color(0xFFF3F5F6),
    yellow: Color(0xFF2CCFC0),
    yellowBg: Color(0xFFECFBF9),
    yellowBorder: Color(0xFFC0F1EC),
    yellowBorder2: Color(0xFF8BE5DC),
    yellowChipBg: Color(0xFFD5F5F2),
    yellowChipBorder: Color(0xFF96E7E0),
    yellowInk: Color(0xFF0D3E3A),
    yellowInk2: Color(0xFF166860),
    yellowInk3: Color(0xFF166360),
    onYellow: Color(0xFF0F443F),
    orange: Color(0xFF0A7FA3),
    orangeChipBg: Color(0xFFDFEEF3),
    orangeChipInk: Color(0xFF086481),
    cancelledDot: Color(0xFFDCDBD4),
    cancelledDot2: Color(0xFFD0D2CC),
    rowBg: Color(0xFFFCFAF6),
    cardWarm: Color(0xFFF3FCFC),
    cardCancelled: Color(0xFFFAF7EF),
    inset: Color(0xFFF9F5EB),
    track: Color(0xFFBBF0EB),
    iconFaint: Color(0xFFC5C8C4),
    dayMuted: Color(0xFFC0C5C1),
    navIdle: Color(0xFF788C99),
    shadow: Color(0xFF12354C),
    onOrange: Color(0xFFFFFFFF),
    warning: Color(0xFFFF6B57),
    warningBg: Color(0xFFFFECE8),
    warningInk: Color(0xFFB3321F),
  );

  /// Tema Parvata (Sanskerta: gunung): biru kabut dengan pucuk willow.
  static const parvata = AppColors(
    brightness: Brightness.light,
    bg: Color(0xFFF2F6F9),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF1C2B3D),
    inkMuted: Color(0xFF596471),
    inkMuted2: Color(0xFF6E7783),
    inkMuted3: Color(0xFF4C5866),
    line: Color(0xFFE1E3E6),
    lineSoft: Color(0xFFECEDEF),
    lineSoft2: Color(0xFFF4F4F5),
    yellow: Color(0xFFB5D334),
    yellowBg: Color(0xFFF8FBED),
    yellowBorder: Color(0xFFE9F2C2),
    yellowBorder2: Color(0xFFD6E78F),
    yellowChipBg: Color(0xFFF0F6D6),
    yellowChipBorder: Color(0xFFDAE99A),
    yellowInk: Color(0xFF363F10),
    yellowInk2: Color(0xFF576519),
    yellowInk3: Color(0xFF53621F),
    onYellow: Color(0xFF3F4A12),
    orange: Color(0xFF3A76B0),
    orangeChipBg: Color(0xFFE5EDF5),
    orangeChipInk: Color(0xFF2F608F),
    cancelledDot: Color(0xFFD8DEE2),
    cancelledDot2: Color(0xFFCED3D9),
    rowBg: Color(0xFFFAFCFD),
    cardWarm: Color(0xFFFBFDF4),
    cardCancelled: Color(0xFFF7F9FB),
    inset: Color(0xFFF5F8FA),
    track: Color(0xFFE7F1BE),
    iconFaint: Color(0xFFC3C9D0),
    dayMuted: Color(0xFFBFC5CC),
    navIdle: Color(0xFF838C97),
    shadow: Color(0xFF1C2B3D),
    onOrange: Color(0xFFFFFFFF),
    warning: Color(0xFFFF6B57),
    warningBg: Color(0xFFFFECE8),
    warningInk: Color(0xFFB3321F),
  );

  /// Imperium: terakota Forum di atas marmer Atrium, progres zaitun dan
  /// status selesai hijau.
  static const imperium = AppColors(
    brightness: Brightness.light,
    bg: Color(0xFFF5F0E6),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF2E2B28),
    inkMuted: Color(0xFF62605E),
    inkMuted2: Color(0xFF757371),
    inkMuted3: Color(0xFF565351),
    line: Color(0xFFE4E3E3),
    lineSoft: Color(0xFFEDEDED),
    lineSoft2: Color(0xFFF5F4F4),
    yellow: Color(0xFFE2A06B),
    yellowBg: Color(0xFFFCF6F2),
    yellowBorder: Color(0xFFF6E2D3),
    yellowBorder2: Color(0xFFEFCBAE),
    yellowChipBg: Color(0xFFF9ECE1),
    yellowChipBorder: Color(0xFFF0D0B5),
    yellowInk: Color(0xFF483322),
    yellowInk2: Color(0xFF7A563A),
    yellowInk3: Color(0xFF725339),
    onYellow: Color(0xFF443020),
    orange: Color(0xFFC2502C),
    orangeChipBg: Color(0xFFF7E8E4),
    orangeChipInk: Color(0xFF9B4023),
    cancelledDot: Color(0xFFDDD8CF),
    cancelledDot2: Color(0xFFD3CFC6),
    rowBg: Color(0xFFFCFAF6),
    cardWarm: Color(0xFFFDFAF7),
    cardCancelled: Color(0xFFF8F5EF),
    inset: Color(0xFFF7F3EB),
    track: Color(0xFFF6E1D0),
    iconFaint: Color(0xFFC9C5BC),
    dayMuted: Color(0xFFC5C1B8),
    navIdle: Color(0xFF8C8881),
    shadow: Color(0xFF2E2B28),
    onOrange: Color(0xFFFFFFFF),
    warning: Color(0xFFC8274F),
    warningBg: Color(0xFFFCE9EE),
    warningInk: Color(0xFF8E1B3A),
    progress: Color(0xFF7D7B3A),
    progressTrack: Color(0xFFD5D5C0),
    success: Color(0xFF3E7D4F),
    successBg: Color(0xFFEAF3EA),
    successInk: Color(0xFF2D5A39),
  );

  /// Abyssus: biru-hijau palung Mariana dengan seafoam lembut (gelap).
  static const abyssus = AppColors(
    brightness: Brightness.dark,
    bg: Color(0xFF0D2229),
    card: Color(0xFF153844),
    ink: Color(0xFFE3F0F1),
    inkMuted: Color(0xFFB4C3C5),
    inkMuted2: Color(0xFF9CACAF),
    inkMuted3: Color(0xFFCBD9DB),
    line: Color(0xFF385761),
    lineSoft: Color(0xFF2C4C57),
    lineSoft2: Color(0xFF21434E),
    yellow: Color(0xFF9ED3B0),
    yellowBg: Color(0xFF223C3C),
    yellowBorder: Color(0xFF375148),
    yellowBorder2: Color(0xFF496151),
    yellowChipBg: Color(0xFF2A3E38),
    yellowChipBorder: Color(0xFF465D4D),
    yellowInk: Color(0xFFF9FCFA),
    yellowInk2: Color(0xFFBDE1C9),
    yellowInk3: Color(0xFFA8D7BA),
    onYellow: Color(0xFF334438),
    orange: Color(0xFF5FB3B0),
    orangeChipBg: Color(0xFF1B3638),
    orangeChipInk: Color(0xFF8FCAC8),
    cancelledDot: Color(0xFF365560),
    cancelledDot2: Color(0xFF42606A),
    rowBg: Color(0xFF1C3E4A),
    cardWarm: Color(0xFF1D3A3F),
    cardCancelled: Color(0xFF112C35),
    inset: Color(0xFF1F414D),
    track: Color(0xFF3E5649),
    iconFaint: Color(0xFF536F78),
    dayMuted: Color(0xFF4D6A73),
    navIdle: Color(0xFF607277),
    shadow: Color(0xFF000000),
    onOrange: Color(0xFF172B2A),
    warning: Color(0xFFE0506F),
    warningBg: Color(0xFF3A1822),
    warningInk: Color(0xFFFFB3C4),
    progress: Color(0xFFB4D88C),
    progressTrack: Color(0xFF3E6257),
    success: Color(0xFF4F9D3C),
    successBg: Color(0xFF1B3C2C),
    successInk: Color(0xFFA9CF9F),
  );

  /// Gründorf: padang hijau di bawah langit biru muda.
  static const grundorf = AppColors(
    brightness: Brightness.light,
    bg: Color(0xFFE8F3FC),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF1E3A4A),
    inkMuted: Color(0xFF506572),
    inkMuted2: Color(0xFF647782),
    inkMuted3: Color(0xFF405865),
    line: Color(0xFFE2E5E7),
    lineSoft: Color(0xFFECEEF0),
    lineSoft2: Color(0xFFF4F5F6),
    yellow: Color(0xFF7BC25A),
    yellowBg: Color(0xFFF3FAF0),
    yellowBorder: Color(0xFFD7EDCE),
    yellowBorder2: Color(0xFFB6DDA4),
    yellowChipBg: Color(0xFFE5F3DE),
    yellowChipBorder: Color(0xFFBDE0AC),
    yellowInk: Color(0xFF273E1D),
    yellowInk2: Color(0xFF416730),
    yellowInk3: Color(0xFF3D6234),
    onYellow: Color(0xFF263C1C),
    orange: Color(0xFF2F6F4A),
    orangeChipBg: Color(0xFFE4ECE7),
    orangeChipInk: Color(0xFF2C6745),
    cancelledDot: Color(0xFFD0DDE7),
    cancelledDot2: Color(0xFFC6D4DE),
    rowBg: Color(0xFFF7FBFE),
    cardWarm: Color(0xFFF8FCF6),
    cardCancelled: Color(0xFFF0F7FD),
    inset: Color(0xFFEDF5FD),
    track: Color(0xFFD5EBCA),
    iconFaint: Color(0xFFBCCAD5),
    dayMuted: Color(0xFFB8C7D1),
    navIdle: Color(0xFF778B98),
    shadow: Color(0xFF1E3A4A),
    onOrange: Color(0xFFFFFFFF),
    warning: Color(0xFFC8274F),
    warningBg: Color(0xFFFCE9EE),
    warningInk: Color(0xFF8E1B3A),
    progress: Color(0xFF4F9FE3),
    progressTrack: Color(0xFFCAE2F7),
    success: Color(0xFF1E8F86),
    successBg: Color(0xFFDFEFEE),
    successInk: Color(0xFF125752),
    tabActive: Color(0xFF1A837E),
    targetFill: Color(0xFF2E8643),
  );

  bool get isDark => brightness == Brightness.dark;

  static AppColors of(BuildContext context) => Theme.of(context).extension<AppColors>()!;

  @override
  AppColors copyWith() => this;

  // Peralihan antartema memudarkan tiap warna, bukan melompat.
  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    Color? o(Color? a, Color? b, Color fa, Color fb) => a == null && b == null ? null : c(a ?? fa, b ?? fb);
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      bg: c(bg, other.bg),
      card: c(card, other.card),
      ink: c(ink, other.ink),
      inkMuted: c(inkMuted, other.inkMuted),
      inkMuted2: c(inkMuted2, other.inkMuted2),
      inkMuted3: c(inkMuted3, other.inkMuted3),
      line: c(line, other.line),
      lineSoft: c(lineSoft, other.lineSoft),
      lineSoft2: c(lineSoft2, other.lineSoft2),
      yellow: c(yellow, other.yellow),
      yellowBg: c(yellowBg, other.yellowBg),
      yellowBorder: c(yellowBorder, other.yellowBorder),
      yellowBorder2: c(yellowBorder2, other.yellowBorder2),
      yellowChipBg: c(yellowChipBg, other.yellowChipBg),
      yellowChipBorder: c(yellowChipBorder, other.yellowChipBorder),
      yellowInk: c(yellowInk, other.yellowInk),
      yellowInk2: c(yellowInk2, other.yellowInk2),
      yellowInk3: c(yellowInk3, other.yellowInk3),
      onYellow: c(onYellow, other.onYellow),
      orange: c(orange, other.orange),
      orangeChipBg: c(orangeChipBg, other.orangeChipBg),
      orangeChipInk: c(orangeChipInk, other.orangeChipInk),
      cancelledDot: c(cancelledDot, other.cancelledDot),
      cancelledDot2: c(cancelledDot2, other.cancelledDot2),
      rowBg: c(rowBg, other.rowBg),
      cardWarm: c(cardWarm, other.cardWarm),
      cardCancelled: c(cardCancelled, other.cardCancelled),
      inset: c(inset, other.inset),
      track: c(track, other.track),
      iconFaint: c(iconFaint, other.iconFaint),
      dayMuted: c(dayMuted, other.dayMuted),
      navIdle: c(navIdle, other.navIdle),
      shadow: c(shadow, other.shadow),
      onOrange: c(onOrange, other.onOrange),
      warning: c(warning, other.warning),
      warningBg: c(warningBg, other.warningBg),
      warningInk: c(warningInk, other.warningInk),
      // Token opsional: tetap kosong bila kedua tema tidak mengisinya.
      progress: o(_progress, other._progress, yellow, other.yellow),
      progressTrack: o(_progressTrack, other._progressTrack, track, other.track),
      success: o(_success, other._success, yellow, other.yellow),
      successBg: o(_successBg, other._successBg, yellowChipBg, other.yellowChipBg),
      successInk: o(_successInk, other._successInk, yellowInk, other.yellowInk),
      tabActive: o(_tabActive, other._tabActive, orange, other.orange),
      targetFill: o(_targetFill, other._targetFill, orange, other.orange),
    );
  }
}

ThemeData buildAppTheme(AppColors colors) {
  final isDark = colors.isDark;
  final base = isDark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
  return ThemeData(
    useMaterial3: true,
    // Subpage mengembang dari panel isi halaman utama (lihat app_frame.dart).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FramePageTransitionsBuilder(),
        TargetPlatform.iOS: FramePageTransitionsBuilder(),
        TargetPlatform.linux: FramePageTransitionsBuilder(),
        TargetPlatform.macOS: FramePageTransitionsBuilder(),
        TargetPlatform.windows: FramePageTransitionsBuilder(),
        TargetPlatform.fuchsia: FramePageTransitionsBuilder(),
      },
    ),
    brightness: colors.brightness,
    fontFamily: AppFonts.body,
    scaffoldBackgroundColor: colors.bg,
    extensions: [colors],
    colorScheme: base.colorScheme.copyWith(
      primary: colors.orange,
      onPrimary: colors.onOrange,
      error: colors.warning,
      secondary: colors.yellow,
      onSecondary: colors.onYellow,
      surface: colors.card,
      onSurface: colors.ink,
      onSurfaceVariant: colors.inkMuted,
      outline: colors.lineSoft,
      outlineVariant: colors.line,
      surfaceContainerHighest: colors.rowBg,
      // Snackbar memakai warna kebalikan permukaan.
      inverseSurface: isDark ? colors.lineSoft : colors.ink,
      onInverseSurface: isDark ? colors.ink : colors.bg,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: AppFonts.body,
      bodyColor: colors.ink,
      displayColor: colors.ink,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.orange,
      selectionColor: colors.yellow.withValues(alpha: 0.4),
      selectionHandleColor: colors.orange,
    ),
    inputDecorationTheme: InputDecorationTheme(
      hintStyle: TextStyle(color: colors.inkMuted2, fontWeight: FontWeight.w600),
    ),
    dialogTheme: DialogThemeData(backgroundColor: colors.card, surfaceTintColor: Colors.transparent),
    timePickerTheme: TimePickerThemeData(backgroundColor: colors.card),
    appBarTheme: AppBarTheme(
      // Sewarna dengan latar utama. surfaceTint & scrolledUnderElevation
      // dimatikan supaya Material 3 tidak menaburkan warna elevasi saat konten
      // digulung ke belakang app bar.
      backgroundColor: colors.bg,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      foregroundColor: colors.ink,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
    ),
    dividerColor: colors.line,
  );
}
