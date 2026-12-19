import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grou/db/database_helper.dart';
import 'package:grou/models/finance.dart';
import 'package:grou/providers/finance_provider.dart';
import 'package:grou/utils/app_time.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('tanggal jatuh tempo memakai tanggal terakhir di bulan pendek', () {
    const kos = RecurringExpense(title: 'Kos', category: 'Tempat tinggal', amount: 1, from: Month(2026, 1), dueDay: 31);
    expect(kos.dueDateIn(const Month(2027, 2)), DateTime(2027, 2, 28));
    expect(kos.dueDateIn(const Month(2028, 2)), DateTime(2028, 2, 29));
    expect(kos.dueDateIn(const Month(2026, 12)), DateTime(2026, 12, 31));
    expect(kos.copyWith(clearDueDay: true).dueDateIn(const Month(2026, 12)), isNull);
    expect(RecurringExpense.fromMap(kos.copyWith(id: 3).toMap()).dueDay, 31);
  });

  group('jatuh tempo & status bayar', () {
    late FinanceProvider finance;
    var now = DateTime(2026, 9, 15);
    late List<int> scheduled;

    setUp(() async {
      DatabaseHelper.pathOverride = inMemoryDatabasePath;
      await DatabaseHelper.instance.resetForTest();
      AppTime.zone = AppTimeZone.wib;
      now = DateTime(2026, 9, 15);
      scheduled = [];
      finance = FinanceProvider()
        ..clock = (() => now)
        ..scheduleBills = (r) async => scheduled.add(r.length);
      await finance.load();
    });

    Future<RecurringExpense> add(String title, int? due, {bool installment = false}) =>
        finance.saveRecurring(RecurringExpense(title: title, category: 'Tagihan & utilitas', amount: 100000, from: const Month(2026, 8), dueDay: due, installment: installment));

    test('status: jauh, dekat, hari ini, terlambat, dibayar', () async {
      final listrik = await add('Listrik', 20);
      final air = await add('Air', 16);
      final wifi = await add('Wifi', 15);
      final kos = await add('Kos', 5);
      final netflix = await add('Netflix', null);

      expect(finance.dueInfo(listrik)!.state, DueState.upcoming);
      expect(finance.dueInfo(listrik)!.label, 'Jatuh tempo tgl 20');
      expect(finance.dueInfo(air)!.label, 'Jatuh tempo besok');
      expect(finance.dueInfo(wifi)!.state, DueState.today);
      expect(finance.dueInfo(kos)!.label, 'Terlambat 10 hari');
      expect(finance.dueInfo(netflix), isNull, reason: 'tanpa jatuh tempo dan belum dibayar');
      expect(finance.urgentBills.map((b) => b.$1.title), ['Kos', 'Wifi', 'Air']);

      await finance.setPaid(kos, finance.currentMonth, paid: true);
      expect(finance.dueInfo(kos)!.state, DueState.paid);
      expect(finance.isPaid(kos, finance.currentMonth.plus(1)), isFalse, reason: 'bulan depan belum dibayar');
      await finance.setPaid(netflix, finance.currentMonth, paid: true);
      expect(finance.dueInfo(netflix)!.state, DueState.paid);
      expect(finance.urgentBills, hasLength(2));
    });

    test('pengingat H-2 dan hari H pukul 09.00, tanpa yang sudah dibayar', () async {
      final listrik = await add('Listrik', 20);
      await add('Motor', 16, installment: true);
      final nowUtc = DateTime.utc(2026, 9, 15, 3); // 10.00 WIB
      final reminders = finance.billReminders(nowUtc);
      // 09.00 WIB = 02.00 UTC.
      expect(reminders.map((r) => r.at), [
        DateTime.utc(2026, 9, 16, 2), // Motor hari H (H-2 sudah lewat)
        DateTime.utc(2026, 9, 18, 2), // Listrik H-2
        DateTime.utc(2026, 9, 20, 2), // Listrik hari H
        DateTime.utc(2026, 10, 14, 2), // bulan depan ikut dijadwalkan
        DateTime.utc(2026, 10, 16, 2),
        DateTime.utc(2026, 10, 18, 2),
        DateTime.utc(2026, 10, 20, 2),
      ]);
      expect(reminders.first.title, 'Cicilan: Motor');
      expect(reminders[1].title, 'Tagihan: Listrik');
      expect(reminders[1].body, startsWith('Jatuh tempo lusa, 20 Sep'));

      await finance.setPaid(listrik, finance.currentMonth, paid: true);
      expect(finance.billReminders(nowUtc).where((r) => r.title.contains('Listrik')).map((r) => r.at.month), [10, 10]);
      expect(scheduled, isNotEmpty, reason: 'load menjadwalkan ulang pengingat');
    });

    test('mengubah jumlah memindahkan status bayar ke baris baru', () async {
      final kos = await add('Kos', 5);
      await finance.setPaid(kos, finance.currentMonth, paid: true);
      final changed = await finance.saveRecurring(kos.copyWith(amount: 150000));
      expect(changed.id, isNot(kos.id), reason: 'baris lama diakhiri bulan lalu');
      expect(finance.isPaid(changed, finance.currentMonth), isTrue);
      expect(changed.dueDay, 5);
      expect(finance.activeRecurring.single.id, changed.id);
    });
  });

  test('migrasi v10 → v11: bukti cicilan jadi tanda dibayar, kolom jatuh tempo, tabel libur', () async {
    final tmp = await Directory.systemTemp.createTemp('grou_mig11');
    final path = '${tmp.path}/v10.db';
    final old = await databaseFactory.openDatabase(path, options: OpenDatabaseOptions(
      version: 10,
      onCreate: (db, _) async {
        await db.execute('CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
        await db.execute('CREATE TABLE templates (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL)');
        await db.execute('CREATE TABLE recurring_expenses (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, category TEXT NOT NULL, amount REAL NOT NULL, fromMonth TEXT NOT NULL, untilMonth TEXT, installment INTEGER NOT NULL DEFAULT 0)');
        await db.execute('CREATE TABLE installment_payments (recurringId INTEGER NOT NULL, month TEXT NOT NULL, proof TEXT NOT NULL, PRIMARY KEY (recurringId, month))');
      },
    ));
    await old.insert('recurring_expenses', {'title': 'Motor', 'category': 'Cicilan & utang', 'amount': 900000, 'fromMonth': '2026-07', 'installment': 1});
    await old.insert('installment_payments', {'recurringId': 1, 'month': '2026-08', 'proof': 'abc.jpg'});
    await old.close();

    DatabaseHelper.pathOverride = path;
    final db = DatabaseHelper.instance;
    await db.resetForTest();
    final motor = (await db.recurringExpenses()).single;
    expect(motor.dueDay, isNull);
    final payment = (await db.recurringPayments()).single;
    expect((payment.recurringId, payment.month, payment.proof), (1, const Month(2026, 8), 'abc.jpg'));
    expect(await db.dayOverrides(), isEmpty);
    final tables = await (await db.database).rawQuery("SELECT name FROM sqlite_master WHERE name = 'installment_payments'");
    expect(tables, isEmpty, reason: 'tabel lama dibuang');

    DatabaseHelper.pathOverride = inMemoryDatabasePath;
    await db.resetForTest();
    await tmp.delete(recursive: true);
  });
}
