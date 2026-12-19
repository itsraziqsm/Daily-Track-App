/// Bulan kalender, disimpan sebagai "yyyy-MM". Dipakai untuk semua
/// perhitungan keuangan, yang berjalan per bulan.
class Month implements Comparable<Month> {
  final int year;
  final int month;

  const Month(this.year, this.month);

  factory Month.of(DateTime d) => Month(d.year, d.month);

  factory Month.parse(String key) {
    final [y, m] = key.split('-');
    return Month(int.parse(y), int.parse(m));
  }

  /// Bulan ke-[n] sesudah (atau sebelum, bila negatif) bulan ini.
  Month plus(int n) {
    final index = year * 12 + (month - 1) + n;
    return Month(index ~/ 12, index % 12 + 1);
  }

  /// Jumlah bulan dari [other] ke bulan ini.
  int monthsSince(Month other) => (year * 12 + month) - (other.year * 12 + other.month);

  DateTime get start => DateTime(year, month);
  bool contains(DateTime d) => d.year == year && d.month == month;
  bool isBefore(Month other) => compareTo(other) < 0;
  bool isAfter(Month other) => compareTo(other) > 0;

  String get key => '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';

  @override
  int compareTo(Month other) => monthsSince(other);

  @override
  bool operator ==(Object other) => other is Month && other.year == year && other.month == month;

  @override
  int get hashCode => year * 12 + month;

  @override
  String toString() => key;
}

/// Kategori pengeluaran bawaan.
class ExpenseCategories {
  static const all = [
    'Makan & minum',
    'Transportasi',
    'Tempat tinggal',
    'Tagihan & utilitas',
    'Cicilan & utang',
    'Belanja',
    'Kesehatan',
    'Pendidikan',
    'Hiburan',
    'Keluarga & sosial',
    'Lainnya',
  ];
}

/// Perubahan gaji: [amount] per bulan berlaku mulai [from] sampai ada
/// perubahan berikutnya. Menyimpan riwayatnya membuat rata-rata bulan lalu
/// tidak ikut berubah saat gaji naik.
class SalaryChange {
  final Month from;
  final double amount;
  const SalaryChange(this.from, this.amount);
}

/// Jenis catatan keuangan satuan.
enum FinanceEntryKind {
  /// Pemasukan di luar gaji, mis. bonus atau freelance.
  income,

  /// Pengeluaran tidak tetap, dicatat per transaksi.
  expense,

  /// Penarikan dari tabungan, mis. membeli barang dari target finansial.
  /// Mengurangi saldo tanpa ikut menaikkan rata-rata pengeluaran bulanan.
  withdrawal,
}

class FinanceEntry {
  final int id;
  final FinanceEntryKind kind;
  final DateTime date;
  final double amount;
  final String? category;
  final String? note;

  /// Utang (cicilan tidak terikat) yang dibayar oleh pengeluaran ini.
  final int? debtId;

  /// Nama file gambar bukti (lihat ProofStorage); null bila tanpa bukti.
  final String? proof;

  FinanceEntry({this.id = 0, required this.kind, required DateTime date, required this.amount, this.category, this.note, this.debtId, this.proof})
      : date = DateTime(date.year, date.month, date.day);

  FinanceEntry withProof(String? proof, {int? id}) =>
      FinanceEntry(id: id ?? this.id, kind: kind, date: date, amount: amount, category: category, note: note, debtId: debtId, proof: proof);

  static String _key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, Object?> toMap() => {
        'id': id,
        'kind': kind.name,
        'date': _key(date),
        'amount': amount,
        'category': category,
        'note': note,
        'debtId': debtId,
        'proof': proof,
      };

  factory FinanceEntry.fromMap(Map<String, Object?> map) => FinanceEntry(
        id: map['id'] as int,
        kind: FinanceEntryKind.values.byName(map['kind'] as String),
        date: DateTime.parse(map['date'] as String),
        amount: (map['amount'] as num).toDouble(),
        category: map['category'] as String?,
        note: map['note'] as String?,
        debtId: map['debtId'] as int?,
        proof: map['proof'] as String?,
      );
}

/// Pengeluaran tetap: dihitung otomatis setiap bulan dari [from] sampai
/// [until] (inklusif; null berarti masih berjalan).
///
/// Cicilan terikat ([installment]) memakai mesin yang sama: nominal per
/// bulan, mulai [from], dan tenor = jumlah bulan sampai [until]. Tanpa
/// [until], cicilannya berjalan sampai ditandai lunas.
class RecurringExpense {
  final int id;
  final String title;
  final String category;
  final double amount;
  final Month from;
  final Month? until;
  final bool installment;

  /// Tanggal jatuh tempo tiap bulan (1–31); null bila tidak diatur. Bulan
  /// yang lebih pendek memakai tanggal terakhirnya, mis. tgl 31 → 28 Feb.
  final int? dueDay;

  const RecurringExpense({
    this.id = 0,
    required this.title,
    required this.category,
    required this.amount,
    required this.from,
    this.until,
    this.installment = false,
    this.dueDay,
  });

  /// Tanggal jatuh tempo pada bulan [m]; null bila tanpa jatuh tempo.
  DateTime? dueDateIn(Month m) {
    final d = dueDay;
    if (d == null) return null;
    final last = DateTime(m.year, m.month + 1, 0).day;
    return DateTime(m.year, m.month, d < last ? d : last);
  }

  bool activeIn(Month m) => !m.isBefore(from) && (until == null || !m.isAfter(until!));

  /// Jumlah bulan cicilan; null bila tanpa tenor.
  int? get tenor => until == null ? null : until!.monthsSince(from) + 1;

  /// Berapa bulan yang sudah terbayar sampai akhir bulan [m].
  int paidMonthsBy(Month m) {
    final n = m.monthsSince(from) + 1;
    if (n <= 0) return 0;
    final t = tenor;
    return t == null || n < t ? n : t;
  }

  /// Sisa yang belum terbayar setelah bulan [m]; null bila tanpa tenor.
  double? remainingAfter(Month m) {
    final t = tenor;
    return t == null ? null : (t - paidMonthsBy(m)) * amount;
  }

  double? get total => tenor == null ? null : tenor! * amount;

  RecurringExpense copyWith({
    int? id,
    String? title,
    String? category,
    double? amount,
    Month? from,
    Month? until,
    bool clearUntil = false,
    bool? installment,
    int? dueDay,
    bool clearDueDay = false,
  }) =>
      RecurringExpense(
        id: id ?? this.id,
        title: title ?? this.title,
        category: category ?? this.category,
        amount: amount ?? this.amount,
        from: from ?? this.from,
        until: clearUntil ? null : (until ?? this.until),
        installment: installment ?? this.installment,
        dueDay: clearDueDay ? null : (dueDay ?? this.dueDay),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'category': category,
        'amount': amount,
        'fromMonth': from.key,
        'untilMonth': until?.key,
        'installment': installment ? 1 : 0,
        'dueDay': dueDay,
      };

  factory RecurringExpense.fromMap(Map<String, Object?> map) => RecurringExpense(
        id: map['id'] as int,
        title: map['title'] as String,
        category: map['category'] as String,
        amount: (map['amount'] as num).toDouble(),
        from: Month.parse(map['fromMonth'] as String),
        until: map['untilMonth'] == null ? null : Month.parse(map['untilMonth'] as String),
        installment: (map['installment'] as int? ?? 0) == 1,
        dueDay: map['dueDay'] as int?,
      );
}

/// Tanda "sudah dibayar" sebuah pengeluaran tetap atau cicilan terikat
/// untuk satu bulan, beserta gambar buktinya bila ada. Pengeluaran tetap
/// dihitung otomatis tanpa transaksi, jadi status bayarnya dicatat di sini;
/// bulan tanpa baris berarti belum ditandai dibayar.
class RecurringPayment {
  final int recurringId;
  final Month month;

  /// Nama file gambar bukti (lihat ProofStorage); null bila tanpa bukti.
  final String? proof;

  const RecurringPayment({required this.recurringId, required this.month, this.proof});

  Map<String, Object?> toMap() => {'recurringId': recurringId, 'month': month.key, 'proof': proof};

  factory RecurringPayment.fromMap(Map<String, Object?> map) => RecurringPayment(
        recurringId: map['recurringId'] as int,
        month: Month.parse(map['month'] as String),
        proof: map['proof'] as String?,
      );
}

/// Cicilan tidak terikat: utang sebesar [total] tanpa jadwal maupun nominal
/// minimal. Tiap pembayaran dicatat sebagai pengeluaran tidak tetap yang
/// menunjuk ke utang ini ([FinanceEntry.debtId]).
class Debt {
  final int id;
  final String title;
  final String category;
  final double total;
  final DateTime createdAt;

  Debt({this.id = 0, required this.title, this.category = 'Cicilan & utang', required this.total, required DateTime createdAt})
      : createdAt = DateTime(createdAt.year, createdAt.month, createdAt.day);

  Debt copyWith({String? title, double? total}) =>
      Debt(id: id, title: title ?? this.title, category: category, total: total ?? this.total, createdAt: createdAt);

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'category': category,
        'total': total,
        'createdAt': FinanceEntry._key(createdAt),
      };

  factory Debt.fromMap(Map<String, Object?> map) => Debt(
        id: map['id'] as int,
        title: map['title'] as String,
        category: map['category'] as String,
        total: (map['total'] as num).toDouble(),
        createdAt: DateTime.parse(map['createdAt'] as String),
      );
}
