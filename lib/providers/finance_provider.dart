import 'package:flutter/foundation.dart';

import '../db/database_helper.dart';
import '../models/finance.dart';
import '../models/notification_prefs.dart';
import '../services/notification_service.dart';
import '../services/proof_storage.dart';
import '../utils/number_format.dart';
import '../utils/app_time.dart';

/// Ringkasan satu bulan.
class MonthSummary {
  final Month month;
  final double salary;
  final double extraIncome;
  final double fixedExpense;
  final double variableExpense;

  const MonthSummary({required this.month, required this.salary, required this.extraIncome, required this.fixedExpense, required this.variableExpense});

  double get income => salary + extraIncome;
  double get expense => fixedExpense + variableExpense;

  /// Sisa bulan itu; negatif berarti pengeluaran melebihi pendapatan.
  double get surplus => income - expense;
}

/// Rata-rata bulanan dari bulan-bulan yang sudah selesai.
class MonthlyAverage {
  /// Berapa bulan yang dirata-ratakan.
  final int months;

  /// True bila belum ada bulan yang selesai, sehingga rata-ratanya memakai
  /// bulan berjalan sebagai perkiraan sementara.
  final bool provisional;
  final double income;
  final double fixedExpense;
  final double variableExpense;
  final Map<String, double> byCategory;

  const MonthlyAverage({
    required this.months,
    required this.provisional,
    required this.income,
    required this.fixedExpense,
    required this.variableExpense,
    required this.byCategory,
  });

  double get expense => fixedExpense + variableExpense;
  double get surplus => income - expense;
}

/// Rata-rata pengeluaran per kategori sejak [from] sampai bulan ini.
class CategoryAverages {
  final Month from;

  /// Jumlah bulan pembagi, termasuk bulan berjalan.
  final int months;
  final Map<String, double> perMonth;

  const CategoryAverages({required this.from, required this.months, required this.perMonth});
}

/// Ringkasan tab Cicilan untuk satu bulan.
class InstallmentSummary {
  /// Cicilan terikat yang jatuh tempo bulan itu.
  final double perMonth;

  /// Sisa yang belum terbayar setelah bulan itu: cicilan terikat bertenor
  /// ditambah sisa utang tidak terikat.
  final double remaining;

  const InstallmentSummary({required this.perMonth, required this.remaining});
}

/// Status jatuh tempo sebuah pengeluaran tetap pada bulan berjalan.
enum DueState {
  /// Sudah ditandai dibayar bulan ini.
  paid,

  /// Jatuh tempo masih lebih dari dua hari lagi.
  upcoming,

  /// Jatuh tempo besok atau lusa.
  soon,

  /// Jatuh tempo hari ini.
  today,

  /// Lewat jatuh tempo dan belum ditandai dibayar.
  overdue,
}

class DueInfo {
  final DueState state;

  /// Tanggal jatuh tempo bulan itu; null bila tidak diatur.
  final DateTime? date;

  /// Selisih hari dari hari ini ke [date]; negatif bila sudah lewat.
  final int days;

  const DueInfo(this.state, this.date, this.days);

  /// Perlu perhatian: dekat, hari ini, atau terlambat.
  bool get urgent => state == DueState.soon || state == DueState.today || state == DueState.overdue;

  String get label => switch (state) {
        DueState.paid => 'Sudah dibayar',
        DueState.upcoming => 'Jatuh tempo tgl ${date!.day}',
        DueState.soon => days == 1 ? 'Jatuh tempo besok' : 'Jatuh tempo lusa',
        DueState.today => 'Jatuh tempo hari ini',
        DueState.overdue => 'Terlambat ${-days} hari',
      };
}

/// Perkiraan saldo tabungan pada akhir suatu tahun.
class SavingsProjection {
  final int year;
  final double balance;
  const SavingsProjection(this.year, this.balance);
}

/// State tab Keuangan: gaji, pemasukan lain, pengeluaran tetap dan tidak
/// tetap, saldo tabungan, dan proyeksinya.
class FinanceProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  final ProofStorage _proofs = ProofStorage.instance;

  /// Bagian pemasukan bulanan yang memicu pengingat pengeluaran.
  static const spendingAlertShare = 0.7;
  static const _spendingAlertKey = 'notif.expense.lastMonth';

  /// Pengirim notifikasi pengingat pengeluaran; diganti di test.
  @visibleForTesting
  Future<void> Function(String title, String body) notify = NotificationService.instance.showSpendingAlert;

  static const _openingKey = 'savings.opening';
  static const _openingMonthKey = 'savings.openingMonth';

  /// Sumber tanggal hari ini; diganti di test.
  @visibleForTesting
  DateTime Function() clock = () {
    final n = AppTime.now();
    return DateTime(n.year, n.month, n.day);
  };

  /// Hari ini menurut zona aplikasi.
  DateTime get today => clock();

  List<SalaryChange> _salary = [];
  List<FinanceEntry> _entries = [];
  List<RecurringExpense> _recurring = [];
  List<Debt> _debts = [];
  List<RecurringPayment> _payments = [];
  double _opening = 0;
  Month? _openingMonth;

  Month get currentMonth => Month.of(today);
  List<RecurringExpense> get recurring => _recurring;

  /// Saldo tabungan yang diisi pengguna, beserta bulan berlakunya (saldo pada
  /// awal bulan itu). Null bila belum pernah diisi.
  double get openingBalance => _opening;
  Month? get openingMonth => _openingMonth;

  Future<void> load() async {
    _salary = await _db.salaryChanges();
    _entries = await _db.financeEntries();
    _recurring = await _db.recurringExpenses();
    _debts = await _db.debts();
    _payments = await _db.recurringPayments();
    _opening = double.tryParse(await _db.getSetting(_openingKey) ?? '') ?? 0;
    final m = await _db.getSetting(_openingMonthKey);
    _openingMonth = m == null ? null : Month.parse(m);
    notifyListeners();
    await _checkSpendingAlert();
    await scheduleBills(billReminders(DateTime.now().toUtc()));
  }

  /// Penjadwal pengingat tagihan; diganti di test.
  @visibleForTesting
  Future<void> Function(List<AgendaReminder>) scheduleBills = NotificationService.instance.setBillReminders;

  /// Jam pengingat tagihan menurut zona aplikasi.
  static const billReminderHour = 9;

  /// Pengingat tagihan yang belum dibayar untuk bulan ini dan bulan depan:
  /// dua hari sebelum dan pada hari jatuh tempo, pukul [billReminderHour].
  /// Bulan depan ikut dijadwalkan supaya pengingat tetap muncul walau
  /// aplikasi tidak dibuka beberapa minggu.
  List<AgendaReminder> billReminders(DateTime nowUtc) {
    final out = <AgendaReminder>[];
    final offset = AppTime.zone.offset;
    for (final m in [currentMonth, currentMonth.plus(1)]) {
      for (final r in recurringIn(m)) {
        final due = r.dueDateIn(m);
        if (due == null || isPaid(r, m)) continue;
        for (final before in const [2, 0]) {
          final day = DateTime(due.year, due.month, due.day - before);
          final at = DateTime.utc(day.year, day.month, day.day, billReminderHour).subtract(offset);
          if (!at.isAfter(nowUtc)) continue;
          final when = before == 0 ? 'hari ini' : 'lusa, ${due.day} ${_monthShort(due)}';
          out.add(AgendaReminder(
            title: '${r.installment ? 'Cicilan' : 'Tagihan'}: ${r.title}',
            body: 'Jatuh tempo $when · ${formatRupiah(r.amount)}',
            at: at,
          ));
        }
      }
    }
    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  static String _monthShort(DateTime d) => _months[d.month - 1];

  /// Mengingatkan sekali per bulan begitu pengeluaran bulan berjalan
  /// mencapai [spendingAlertShare] dari pemasukannya, bila notifikasi dan
  /// jenis ini menyala di Pengaturan.
  Future<void> _checkSpendingAlert() async {
    final month = currentMonth;
    final s = summaryOf(month);
    if (s.income <= 0 || s.expense < s.income * spendingAlertShare) return;
    if (!NotificationPrefs.read(await _db.getSetting(NotificationPrefs.enabledKey), true)) return;
    if (!NotificationPrefs.read(await _db.getSetting(NotificationPrefs.keyOf(NotificationKind.expense)), NotificationKind.expense.defaultOn)) return;
    if (await _db.getSetting(_spendingAlertKey) == month.key) return;
    await _db.setSetting(_spendingAlertKey, month.key);
    final pct = (s.expense / s.income * 100).round();
    await notify(
      'Pengeluaran sudah $pct% dari pemasukan',
      'Bulan ini ${formatRupiah(s.expense)} dari ${formatRupiah(s.income)}. Sisa ${formatRupiah(s.surplus)}.',
    );
  }

  // ---- Perubahan data ----

  /// Gaji baru berlaku mulai bulan ini; bulan-bulan sebelumnya tetap memakai
  /// gaji lama.
  Future<void> setSalary(double amount) async {
    await _db.setSalary(currentMonth, amount);
    await load();
  }

  /// Mencatat [entry]. [proof] adalah gambar bukti yang sudah direduksi.
  Future<FinanceEntry> addEntry(FinanceEntry entry, {Uint8List? proof}) async {
    final name = proof == null ? entry.proof : await _proofs.save(proof);
    final saved = entry.withProof(name);
    final id = await _db.addFinanceEntry(saved);
    await load();
    return saved.withProof(name, id: id);
  }

  /// Menyimpan perubahan [entry]; bukti lamanya dipertahankan, diganti, atau
  /// dihapus menurut [proof]. File lama baru dihapus setelah database
  /// tersimpan.
  Future<void> updateEntry(FinanceEntry entry, {ProofEdit proof = const ProofEdit.keep()}) async {
    final old = _entries.where((e) => e.id == entry.id).firstOrNull?.proof;
    final name = proof.isKeep ? old : (proof.bytes == null ? null : await _proofs.save(proof.bytes!));
    await _db.updateFinanceEntry(entry.withProof(name));
    if (old != name) await _proofs.delete(old);
    await load();
  }

  Future<void> deleteEntry(FinanceEntry entry) => deleteEntryById(entry.id);

  Future<void> deleteEntryById(int id) async {
    final proof = _entries.where((e) => e.id == id).firstOrNull?.proof;
    await _db.deleteFinanceEntry(id);
    await _proofs.delete(proof);
    await load();
  }

  /// Menyimpan pengeluaran tetap. Bila jumlah atau kategorinya berubah
  /// sementara pengeluaran itu sudah berjalan sejak bulan lalu, baris lama
  /// diakhiri bulan lalu dan baris baru dimulai bulan ini — bulan-bulan yang
  /// sudah lewat tetap tercatat dengan angka lamanya.
  ///
  /// Cicilan tidak dipecah: nominal dan tenornya berlaku untuk seluruh masa
  /// cicilan.
  ///
  /// Mengembalikan baris yang berlaku bulan ini (id-nya bisa baru).
  Future<RecurringExpense> saveRecurring(RecurringExpense e) async {
    final old = e.id == 0 ? null : _recurring.where((r) => r.id == e.id).firstOrNull;
    final now = currentMonth;
    final changed = old != null && !e.installment && (old.amount != e.amount || old.category != e.category);
    RecurringExpense saved;
    if (old != null && changed && old.from.isBefore(now)) {
      await _db.saveRecurringExpense(old.copyWith(until: now.plus(-1)));
      saved = e.copyWith(id: 0, from: now, clearUntil: true);
      saved = saved.copyWith(id: await _db.saveRecurringExpense(saved));
      // Status bayar bulan ini dan sesudahnya ikut pindah ke baris baru.
      for (final p in _payments.where((p) => p.recurringId == old.id && !p.month.isBefore(now))) {
        await _db.saveRecurringPayment(RecurringPayment(recurringId: saved.id, month: p.month, proof: p.proof));
        await _db.deleteRecurringPayment(old.id, p.month);
      }
    } else {
      saved = e.copyWith(id: await _db.saveRecurringExpense(e));
    }
    await load();
    return saved;
  }

  /// Menghentikan pengeluaran tetap mulai bulan ini. Bila baru dimulai bulan
  /// ini, barisnya dihapus saja.
  Future<void> stopRecurring(RecurringExpense e) async {
    final now = currentMonth;
    if (!e.from.isBefore(now)) {
      await _deleteRecurringWithProofs(e.id);
    } else {
      await _db.saveRecurringExpense(e.copyWith(until: now.plus(-1)));
    }
    await load();
  }

  /// Menandai cicilan terikat lunas: bulan ini cicilan terakhirnya. Cicilan
  /// yang belum mulai dihapus saja.
  Future<void> markInstallmentPaid(RecurringExpense e) async {
    final now = currentMonth;
    if (e.from.isAfter(now)) {
      await _deleteRecurringWithProofs(e.id);
    } else {
      await _db.saveRecurringExpense(e.copyWith(until: now));
    }
    await load();
  }

  Future<void> deleteRecurring(RecurringExpense e) async {
    await _deleteRecurringWithProofs(e.id);
    await load();
  }

  Future<void> _deleteRecurringWithProofs(int id) async {
    final proofs = [for (final p in _payments) if (p.recurringId == id) p.proof];
    await _db.deleteRecurringExpense(id);
    for (final p in proofs) {
      await _proofs.delete(p);
    }
  }

  RecurringPayment? paymentOf(RecurringExpense e, Month m) =>
      _payments.where((p) => p.recurringId == e.id && p.month == m).firstOrNull;

  /// [e] sudah ditandai dibayar untuk bulan [m].
  bool isPaid(RecurringExpense e, Month m) => paymentOf(e, m) != null;

  /// Nama file bukti bayar [e] pada bulan [m]; null bila belum ada.
  String? paymentProof(RecurringExpense e, Month m) => paymentOf(e, m)?.proof;

  /// Menandai [e] sudah atau belum dibayar untuk bulan [m]. Buktinya
  /// dipertahankan, diganti, atau dihapus menurut [proof]; menandai belum
  /// dibayar selalu menghapus buktinya.
  Future<void> setPaid(RecurringExpense e, Month m, {required bool paid, ProofEdit proof = const ProofEdit.keep()}) async {
    final old = paymentProof(e, m);
    String? name;
    if (paid) {
      name = proof.isKeep ? old : (proof.bytes == null ? null : await _proofs.save(proof.bytes!));
      await _db.saveRecurringPayment(RecurringPayment(recurringId: e.id, month: m, proof: name));
    } else {
      await _db.deleteRecurringPayment(e.id, m);
    }
    if (old != name) await _proofs.delete(old);
    await load();
  }

  /// Status jatuh tempo [e] pada bulan berjalan; null bila belum dibayar dan
  /// tanpa tanggal jatuh tempo.
  DueInfo? dueInfo(RecurringExpense e) {
    final m = currentMonth;
    final date = e.dueDateIn(m);
    final t = today;
    // Dihitung dalam UTC supaya pergantian DST perangkat tidak menggeser hari.
    final days = date == null ? 0 : DateTime.utc(date.year, date.month, date.day).difference(DateTime.utc(t.year, t.month, t.day)).inDays;
    if (isPaid(e, m)) return DueInfo(DueState.paid, date, days);
    if (date == null) return null;
    if (days < 0) return DueInfo(DueState.overdue, date, days);
    if (days == 0) return DueInfo(DueState.today, date, days);
    if (days <= 2) return DueInfo(DueState.soon, date, days);
    return DueInfo(DueState.upcoming, date, days);
  }

  /// Pengeluaran tetap dan cicilan bulan ini yang jatuh temponya dekat,
  /// hari ini, atau sudah lewat dan belum dibayar; paling mendesak dulu.
  List<(RecurringExpense, DueInfo)> get urgentBills {
    final out = [
      for (final r in activeRecurring)
        if (dueInfo(r) case final info? when info.urgent) (r, info),
    ];
    out.sort((a, b) => a.$2.days.compareTo(b.$2.days));
    return out;
  }

  Future<Debt> saveDebt(Debt debt) async {
    final id = await _db.saveDebt(debt);
    await load();
    return _debts.firstWhere((d) => d.id == id);
  }

  /// Menghapus utang; pembayaran yang sudah dicatat tetap jadi pengeluaran.
  Future<void> deleteDebt(Debt debt) async {
    await _db.deleteDebt(debt.id);
    await load();
  }

  /// Mencatat pembayaran utang sebagai pengeluaran tidak tetap.
  Future<void> payDebt(Debt debt, double amount, {DateTime? date, Uint8List? proof}) async {
    await addEntry(
      FinanceEntry(
        kind: FinanceEntryKind.expense,
        date: date ?? today,
        amount: amount,
        category: debt.category,
        note: debt.title,
        debtId: debt.id,
      ),
      proof: proof,
    );
  }

  /// Mengisi saldo tabungan nyata saat ini. Dianggap sebagai saldo pada awal
  /// bulan ini, jadi sisa bulan-bulan sebelumnya tidak dijumlahkan lagi.
  Future<void> setBalance(double amount) async {
    await _db.setSetting(_openingKey, '$amount');
    await _db.setSetting(_openingMonthKey, currentMonth.key);
    await load();
  }

  // ---- Perhitungan ----

  double salaryFor(Month m) {
    double amount = 0;
    for (final s in _salary) {
      if (!s.from.isAfter(m)) amount = s.amount;
    }
    return amount;
  }

  double get currentSalary => salaryFor(currentMonth);

  List<FinanceEntry> entriesIn(Month m, {FinanceEntryKind? kind}) =>
      _entries.where((e) => m.contains(e.date) && (kind == null || e.kind == kind)).toList();

  List<RecurringExpense> recurringIn(Month m) => _recurring.where((r) => r.activeIn(m)).toList();

  /// Pengeluaran tetap yang masih berjalan bulan ini.
  List<RecurringExpense> get activeRecurring => recurringIn(currentMonth);

  /// Pengeluaran tetap bukan cicilan pada bulan [m].
  List<RecurringExpense> fixedIn(Month m) => recurringIn(m).where((r) => !r.installment).toList();

  /// Cicilan terikat yang jatuh tempo bulan [m].
  List<RecurringExpense> installmentsIn(Month m) => recurringIn(m).where((r) => r.installment).toList();

  List<Debt> get debts => _debts;

  /// Pembayaran utang [debt], terbaru dulu.
  List<FinanceEntry> paymentsOf(Debt debt) =>
      _entries.where((e) => e.debtId == debt.id).toList()..sort((a, b) => b.date.compareTo(a.date));

  /// Total terbayar untuk [debt] sampai akhir bulan [by] (semua bila null).
  double paidOf(Debt debt, {Month? by}) => _entries
      .where((e) => e.debtId == debt.id && (by == null || !Month.of(e.date).isAfter(by)))
      .fold(0.0, (a, e) => a + e.amount);

  /// Utang yang tampil pada bulan [m]: sudah dibuat dan belum lunas sebelum
  /// bulan itu dimulai. Yang lunas bulan ini tetap tampil sebagai lunas.
  List<Debt> debtsIn(Month m) => _debts
      .where((d) => !Month.of(d.createdAt).isAfter(m) && paidOf(d, by: m.plus(-1)) < d.total)
      .toList();

  InstallmentSummary installmentSummaryOf(Month m) {
    var perMonth = 0.0;
    var remaining = 0.0;
    for (final r in installmentsIn(m)) {
      perMonth += r.amount;
      remaining += r.remainingAfter(m) ?? 0;
    }
    for (final d in debtsIn(m)) {
      final left = d.total - paidOf(d, by: m);
      if (left > 0) remaining += left;
    }
    return InstallmentSummary(perMonth: perMonth, remaining: remaining);
  }

  MonthSummary summaryOf(Month m) {
    double sum(Iterable<double> xs) => xs.fold(0.0, (a, b) => a + b);
    return MonthSummary(
      month: m,
      salary: salaryFor(m),
      extraIncome: sum(entriesIn(m, kind: FinanceEntryKind.income).map((e) => e.amount)),
      fixedExpense: sum(recurringIn(m).map((r) => r.amount)),
      variableExpense: sum(entriesIn(m, kind: FinanceEntryKind.expense).map((e) => e.amount)),
    );
  }

  /// Pengeluaran per kategori pada bulan [m], tetap dan tidak tetap digabung.
  Map<String, double> byCategory(Month m) {
    final out = <String, double>{};
    for (final r in recurringIn(m)) {
      out[r.category] = (out[r.category] ?? 0) + r.amount;
    }
    for (final e in entriesIn(m, kind: FinanceEntryKind.expense)) {
      final c = e.category ?? 'Lainnya';
      out[c] = (out[c] ?? 0) + e.amount;
    }
    return out;
  }

  /// Bulan pertama yang punya data keuangan apa pun; null bila belum ada.
  Month? get firstMonth {
    final months = [
      for (final s in _salary) s.from,
      for (final e in _entries) Month.of(e.date),
      for (final r in _recurring) r.from,
      if (_openingMonth != null) _openingMonth!,
    ];
    if (months.isEmpty) return null;
    return months.reduce((a, b) => a.isBefore(b) ? a : b);
  }

  /// Bulan-bulan yang sudah selesai sejak pencatatan dimulai.
  List<Month> get completedMonths {
    final first = firstMonth;
    if (first == null) return const [];
    final last = currentMonth.plus(-1);
    return [for (var m = first; !m.isAfter(last); m = m.plus(1)) m];
  }

  /// Rata-rata bulanan dari bulan yang sudah selesai; bila belum ada, bulan
  /// berjalan dipakai sebagai perkiraan sementara.
  MonthlyAverage get average {
    final completed = completedMonths;
    final months = completed.isEmpty ? [currentMonth] : completed;
    final n = months.length;
    final summaries = months.map(summaryOf).toList();
    final categories = <String, double>{};
    for (final m in months) {
      byCategory(m).forEach((k, v) => categories[k] = (categories[k] ?? 0) + v / n);
    }
    double avg(double Function(MonthSummary) f) => summaries.fold(0.0, (a, s) => a + f(s)) / n;
    return MonthlyAverage(
      months: n,
      provisional: completed.isEmpty,
      income: avg((s) => s.income),
      fixedExpense: avg((s) => s.fixedExpense),
      variableExpense: avg((s) => s.variableExpense),
      byCategory: categories,
    );
  }

  /// Rata-rata pengeluaran per kategori dari bulan pertama pencatatan sampai
  /// bulan ini (termasuk bulan berjalan dan bulan yang kosong): total semua
  /// pengeluaran kategori itu dibagi jumlah bulannya. Null bila belum ada data.
  CategoryAverages? get categoryAverages {
    final first = firstMonth;
    if (first == null) return null;
    final months = currentMonth.monthsSince(first) + 1;
    final totals = <String, double>{};
    for (var m = first; !m.isAfter(currentMonth); m = m.plus(1)) {
      byCategory(m).forEach((k, v) => totals[k] = (totals[k] ?? 0) + v);
    }
    return CategoryAverages(from: first, months: months, perMonth: {for (final e in totals.entries) e.key: e.value / months});
  }

  /// Saldo tabungan sampai akhir bulan lalu: saldo yang diisi, ditambah sisa
  /// tiap bulan yang sudah selesai sejak itu, dikurangi penarikan tabungan.
  double get balance {
    final start = _openingMonth ?? firstMonth;
    if (start == null) return 0;
    var total = _opening;
    for (var m = start; m.isBefore(currentMonth); m = m.plus(1)) {
      total += summaryOf(m).surplus;
    }
    total -= _entries
        .where((e) => e.kind == FinanceEntryKind.withdrawal && !Month.of(e.date).isBefore(start))
        .fold(0.0, (a, e) => a + e.amount);
    return total;
  }

  /// Perkiraan saldo pada akhir tiap tahun, mulai tahun ini sampai [years]
  /// tahun ke depan, bila sisa bulanan tetap seperti rata-rata selama ini.
  /// Bulan berjalan dihitung dengan rata-rata juga, karena belum selesai.
  List<SavingsProjection> projection({int years = 5}) {
    final perMonth = average.surplus;
    final now = currentMonth;
    return [
      for (var y = now.year; y <= now.year + years; y++)
        SavingsProjection(y, balance + perMonth * (Month(y, 12).monthsSince(now) + 1)),
    ];
  }

  /// Berapa bulan lagi sampai saldo mencapai [amount] dengan laju rata-rata;
  /// 0 bila sudah tercapai, null bila sisa bulanan tidak positif.
  int? monthsUntil(double amount) {
    final b = balance;
    if (b >= amount) return 0;
    final perMonth = average.surplus;
    if (perMonth <= 0) return null;
    return ((amount - b) / perMonth).ceil();
  }
}
