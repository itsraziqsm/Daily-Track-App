/// Jenis pengecualian untuk satu tanggal.
enum DayOverrideKind {
  /// Hari libur (sakit, cuti, mudik): tidak ada kegiatan yang dihitung,
  /// streak tidak putus, dan statistik tidak turun.
  off,

  /// Memakai template lain khusus tanggal itu.
  template,
}

/// Pengecualian jadwal pada satu tanggal ("yyyy-MM-dd"). Rentang tanggal
/// disimpan sebagai satu baris per tanggal.
class DayOverride {
  final String date;
  final DayOverrideKind kind;

  /// Template yang dipakai bila [kind] adalah [DayOverrideKind.template].
  final int? templateId;

  /// Keterangan bebas, mis. "Mudik" atau "Sakit".
  final String? note;

  const DayOverride({required this.date, required this.kind, this.templateId, this.note});

  bool get isOff => kind == DayOverrideKind.off;

  Map<String, Object?> toMap() => {'date': date, 'kind': kind.name, 'templateId': templateId, 'note': note};

  factory DayOverride.fromMap(Map<String, Object?> map) => DayOverride(
        date: map['date'] as String,
        kind: DayOverrideKind.values.asNameMap()[map['kind']] ?? DayOverrideKind.off,
        templateId: map['templateId'] as int?,
        note: map['note'] as String?,
      );
}
