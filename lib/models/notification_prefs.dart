/// Jenis notifikasi yang bisa dinyalakan satu per satu, di bawah sakelar
/// utama [NotificationPrefs.enabled].
enum NotificationKind { each, agenda, morning, night, expense, bill }

extension NotificationKindInfo on NotificationKind {
  String get label => switch (this) {
        NotificationKind.each => 'Notifikasi tiap kegiatan',
        NotificationKind.agenda => 'Agenda',
        NotificationKind.morning => 'Ringkasan pagi',
        NotificationKind.night => 'Ringkasan malam',
        NotificationKind.expense => 'Pengingat pengeluaran',
        NotificationKind.bill => 'Pengingat jatuh tempo',
      };

  /// Nilai bawaan bila belum pernah diatur. Agenda dan pengeluaran menyala:
  /// pengingat agenda sudah diatur per agenda, dan pengingat pengeluaran
  /// hanya muncul sekali sebulan. Jatuh tempo hanya untuk tagihan yang
  /// tanggalnya diisi.
  bool get defaultOn => switch (this) {
        NotificationKind.agenda || NotificationKind.expense || NotificationKind.bill => true,
        _ => false,
      };
}

/// Kunci setelan notifikasi di tabel app_settings.
class NotificationPrefs {
  static const prefix = 'notif.';

  /// Sakelar utama; mati berarti tidak ada notifikasi apa pun.
  static const enabledKey = '${prefix}enabled';

  /// Uri nada dering yang dipakai; tidak ada berarti nada bawaan perangkat.
  static const soundKey = '${prefix}sound';

  /// Pustaka nada dering (JSON, lihat NotificationSound.encodeList).
  static const soundLibraryKey = '${prefix}sounds';

  static String keyOf(NotificationKind kind) => '$prefix${kind.name}';

  /// Membaca nilai tersimpan; null (belum pernah diatur) memakai [fallback].
  static bool read(String? stored, bool fallback) => stored == null ? fallback : stored == 'true';
}
