import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../data/seed_activities.dart';
import '../models/activity.dart';
import '../models/agenda_item.dart';
import '../models/daily_log.dart';
import '../models/day_override.dart';
import '../models/finance.dart';
import '../models/target.dart';
import '../models/template.dart';

/// Penyimpanan lokal (sqflite): catatan harian, template kegiatan beserta
/// penugasannya per hari, dan setelan aplikasi.
///
/// Satu kegiatan hanya punya satu status per tanggal (unique activityId+date):
/// menandai ulang sebuah kegiatan pada hari yang sama menimpa catatan sebelumnya.
class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  Database? _db;

  /// Lokasi database pengganti untuk test (mis. [inMemoryDatabasePath]),
  /// supaya file test yang berjalan paralel tidak berbagi satu berkas.
  @visibleForTesting
  static String? pathOverride;

  /// Menutup database supaya pemanggilan berikutnya membuka yang baru; dengan
  /// [inMemoryDatabasePath] berarti database kosong.
  @visibleForTesting
  Future<void> resetForTest() async {
    await _db?.close();
    _db = null;
  }

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final path = pathOverride ?? join(await getDatabasesPath(), 'jadwal_harian.db');
    return openDatabase(
      path,
      version: 11,
      onCreate: (db, version) async {
        await db.execute(_createLogs);
        await db.execute(_createSettings);
        await db.execute(_createTemplates);
        await db.execute(_createTemplateActivities);
        await db.execute(_createDayAssignments);
        await db.execute(_createAgendaItems);
        await db.execute(_createAgendaOccurrences);
        await db.execute(_createTargets);
        await db.execute(_createTargetEntries);
        await _createFinanceTables(db);
        await db.execute(_createDayOverrides);
        await _seedDefaultTemplate(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await db.execute(_createSettings);
        if (oldVersion < 3) {
          await db.execute(_createTemplates);
          await db.execute(_createTemplateActivities);
          await db.execute(_createDayAssignments);
          // Kegiatan lama memakai id 1..23 yang sama dengan seed, jadi log yang
          // sudah tercatat tetap menunjuk ke kegiatan yang benar.
          await _seedDefaultTemplate(db);
        }
        if (oldVersion < 4) {
          await db.execute(_createAgendaItems);
          await db.execute(_createAgendaOccurrences);
        }
        if (oldVersion < 5) {
          await db.execute(_createTargets);
          await db.execute(_createTargetEntries);
        }
        if (oldVersion < 6) await _createFinanceTables(db);
        // Database yang dibuat di v5–v6 belum punya kolom pembelian target.
        if (oldVersion >= 5 && oldVersion < 7) {
          await db.execute('ALTER TABLE targets ADD COLUMN purchasedAt TEXT');
          await db.execute('ALTER TABLE targets ADD COLUMN purchaseEntryId INTEGER');
        }
        // Agenda yang dibuat di v4–v7 belum punya tautan ke kegiatan.
        // Dicek per kolom: aman juga untuk database yang tabelnya tidak lengkap.
        if (oldVersion >= 4 && oldVersion < 8) {
          final columns = await db.rawQuery('PRAGMA table_info(agenda_items)');
          if (columns.isNotEmpty && !columns.any((c) => c['name'] == 'activityId')) {
            await db.execute('ALTER TABLE agenda_items ADD COLUMN activityId INTEGER');
          }
        }
        // v9: cicilan. Database v6–v8 sudah punya tabel keuangan versi lama.
        if (oldVersion >= 6 && oldVersion < 9) {
          await _addColumnIfMissing(db, 'recurring_expenses', 'installment', 'INTEGER NOT NULL DEFAULT 0');
          await _addColumnIfMissing(db, 'finance_entries', 'debtId', 'INTEGER');
          await db.execute(_createDebts);
          // Pengeluaran tetap "Cicilan & utang" yang masih berjalan pindah ke
          // tab Cicilan, tanpa tenor sampai diisi.
          if ((await db.rawQuery('PRAGMA table_info(recurring_expenses)')).isNotEmpty) {
            await db.update('recurring_expenses', {'installment': 1}, where: "category = 'Cicilan & utang' AND untilMonth IS NULL");
          }
        }
        // v10: gambar bukti transaksi dan bukti bayar cicilan terikat.
        if (oldVersion >= 6 && oldVersion < 10) {
          await _addColumnIfMissing(db, 'finance_entries', 'proof', 'TEXT');
          await db.execute(_createInstallmentPayments);
        }
        // v11: jatuh tempo, status bayar untuk semua pengeluaran tetap
        // (menggantikan installment_payments), dan hari libur/pengecualian.
        if (oldVersion >= 6 && oldVersion < 11) {
          await _addColumnIfMissing(db, 'recurring_expenses', 'dueDay', 'INTEGER');
          await db.execute(_createRecurringPayments);
          final old = await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'installment_payments'");
          if (old.isNotEmpty) {
            // Bukti bayar cicilan lama berarti bulan itu sudah dibayar.
            await db.execute('INSERT OR IGNORE INTO recurring_payments (recurringId, month, proof) SELECT recurringId, month, proof FROM installment_payments');
            await db.execute('DROP TABLE installment_payments');
          }
        }
        if (oldVersion < 11) await db.execute(_createDayOverrides);
      },
    );
  }

  static const _createLogs = '''
    CREATE TABLE daily_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      activityId INTEGER NOT NULL,
      date TEXT NOT NULL,
      status TEXT NOT NULL,
      reason TEXT,
      timestamp TEXT NOT NULL,
      UNIQUE(activityId, date)
    )
  ''';

  static const _createSettings = '''
    CREATE TABLE app_settings (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL
    )
  ''';

  static const _createTemplates = '''
    CREATE TABLE templates (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL
    )
  ''';

  static const _createTemplateActivities = '''
    CREATE TABLE template_activities (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      templateId INTEGER NOT NULL,
      startTime TEXT NOT NULL,
      endTime TEXT NOT NULL,
      title TEXT NOT NULL,
      category TEXT NOT NULL,
      sortOrder INTEGER NOT NULL
    )
  ''';

  /// weekday mengikuti `DateTime.weekday` (1 = Senin … 7 = Minggu).
  static const _createDayAssignments = '''
    CREATE TABLE day_assignments (
      weekday INTEGER PRIMARY KEY,
      templateId INTEGER NOT NULL
    )
  ''';

  static const _createAgendaItems = '''
    CREATE TABLE agenda_items (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      note TEXT,
      date TEXT NOT NULL,
      startTime TEXT,
      endTime TEXT,
      repeat TEXT NOT NULL,
      repeatDays TEXT NOT NULL,
      repeatUntil TEXT,
      reminderMinutes INTEGER,
      activityId INTEGER
    )
  ''';

  /// Status per tanggal untuk agenda (selesai, atau dilewati khusus tanggal
  /// itu). Tanggal tanpa baris berarti agenda biasa yang belum selesai.
  static const _createAgendaOccurrences = '''
    CREATE TABLE agenda_occurrences (
      itemId INTEGER NOT NULL,
      date TEXT NOT NULL,
      state TEXT NOT NULL,
      PRIMARY KEY (itemId, date)
    )
  ''';

  static const _createTargets = '''
    CREATE TABLE targets (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      kind TEXT NOT NULL,
      title TEXT NOT NULL,
      unit TEXT,
      startValue REAL,
      targetValue REAL NOT NULL,
      period TEXT NOT NULL,
      deadline TEXT,
      createdAt TEXT NOT NULL,
      archived INTEGER NOT NULL DEFAULT 0,
      purchasedAt TEXT,
      purchaseEntryId INTEGER
    )
  ''';

  static const _createTargetEntries = '''
    CREATE TABLE target_entries (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      targetId INTEGER NOT NULL,
      date TEXT NOT NULL,
      value REAL NOT NULL,
      note TEXT
    )
  ''';

  static Future<void> _createFinanceTables(Database db) async {
    await db.execute('''
      CREATE TABLE salary_changes (
        fromMonth TEXT PRIMARY KEY,
        amount REAL NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE finance_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        date TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT,
        note TEXT,
        debtId INTEGER,
        proof TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE recurring_expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        amount REAL NOT NULL,
        fromMonth TEXT NOT NULL,
        untilMonth TEXT,
        installment INTEGER NOT NULL DEFAULT 0,
        dueDay INTEGER
      )
    ''');
    await db.execute(_createDebts);
    await db.execute(_createRecurringPayments);
  }

  /// Hanya untuk migrasi v10; isinya dipindah ke recurring_payments di v11.
  static const _createInstallmentPayments = '''
    CREATE TABLE IF NOT EXISTS installment_payments (
      recurringId INTEGER NOT NULL,
      month TEXT NOT NULL,
      proof TEXT NOT NULL,
      PRIMARY KEY (recurringId, month)
    )
  ''';

  static const _createRecurringPayments = '''
    CREATE TABLE IF NOT EXISTS recurring_payments (
      recurringId INTEGER NOT NULL,
      month TEXT NOT NULL,
      proof TEXT,
      PRIMARY KEY (recurringId, month)
    )
  ''';

  /// Pengecualian per tanggal: libur, atau memakai template lain.
  static const _createDayOverrides = '''
    CREATE TABLE IF NOT EXISTS day_overrides (
      date TEXT PRIMARY KEY,
      kind TEXT NOT NULL,
      templateId INTEGER,
      note TEXT
    )
  ''';

  static const _createDebts = '''
    CREATE TABLE IF NOT EXISTS debts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      category TEXT NOT NULL,
      total REAL NOT NULL,
      createdAt TEXT NOT NULL
    )
  ''';

  static Future<void> _addColumnIfMissing(Database db, String table, String column, String definition) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    if (columns.isNotEmpty && !columns.any((c) => c['name'] == column)) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _seedDefaultTemplate(Database db) async {
    await db.insert('templates', {'id': 1, 'name': defaultTemplateName});
    final batch = db.batch();
    for (final a in seedActivities) {
      batch.insert('template_activities', a.toMap());
    }
    for (var weekday = 1; weekday <= 7; weekday++) {
      batch.insert('day_assignments', {'weekday': weekday, 'templateId': 1});
    }
    await batch.commit(noResult: true);
  }

  // ---- Setelan ----

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query('app_settings', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- Template ----

  Future<List<Template>> allTemplates() async {
    final db = await database;
    final rows = await db.query('templates', orderBy: 'id');
    final acts = await db.query('template_activities', orderBy: 'sortOrder, id');
    final byTemplate = <int, List<Activity>>{};
    for (final r in acts) {
      final a = Activity.fromMap(r);
      byTemplate.putIfAbsent(a.templateId, () => []).add(a);
    }
    return rows
        .map((r) => Template(
              id: r['id'] as int,
              name: r['name'] as String,
              activities: byTemplate[r['id'] as int] ?? const [],
            ))
        .toList();
  }

  Future<Map<int, int>> dayAssignments() async {
    final db = await database;
    final rows = await db.query('day_assignments');
    return {for (final r in rows) r['weekday'] as int: r['templateId'] as int};
  }

  Future<void> assignDay(int weekday, int templateId) async {
    final db = await database;
    await db.insert(
      'day_assignments',
      {'weekday': weekday, 'templateId': templateId},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> createTemplate(String name, List<Activity> activities) async {
    final db = await database;
    final id = await db.insert('templates', {'name': name});
    // Template baru selalu mendapat baris kegiatan baru.
    await _writeActivities(db, id, [for (final a in activities) a.copyWith(id: 0)]);
    return id;
  }

  /// Menyimpan nama dan seluruh isi template. Kegiatan yang sudah ada
  /// diperbarui di tempat supaya id-nya tetap — log harian menunjuk ke id itu,
  /// jadi menulis ulang semuanya akan memutus log lama dari kegiatannya.
  /// Kegiatan baru (id 0) ditambahkan, yang dihapus di editor ikut dihapus.
  Future<void> updateTemplate(int templateId, String name, List<Activity> activities) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update('templates', {'name': name}, where: 'id = ?', whereArgs: [templateId]);
      final kept = [for (final a in activities) if (a.id > 0) a.id];
      await txn.delete(
        'template_activities',
        where: kept.isEmpty ? 'templateId = ?' : 'templateId = ? AND id NOT IN (${List.filled(kept.length, '?').join(', ')})',
        whereArgs: [templateId, ...kept],
      );
      await _writeActivities(txn, templateId, activities);
    });
  }

  Future<void> _writeActivities(DatabaseExecutor db, int templateId, List<Activity> activities) async {
    final batch = db.batch();
    for (var i = 0; i < activities.length; i++) {
      final a = activities[i];
      final map = a.toMap()
        ..remove('id')
        ..['templateId'] = templateId
        ..['sortOrder'] = i;
      if (a.id > 0) {
        batch.update('template_activities', map, where: 'id = ? AND templateId = ?', whereArgs: [a.id, templateId]);
      } else {
        batch.insert('template_activities', map);
      }
    }
    await batch.commit(noResult: true);
  }

  /// Menghapus template, memindahkan hari yang memakainya ke [fallbackId].
  Future<void> deleteTemplate(int templateId, int fallbackId) async {
    final db = await database;
    await db.update(
      'day_assignments',
      {'templateId': fallbackId},
      where: 'templateId = ?',
      whereArgs: [templateId],
    );
    await db.delete('template_activities', where: 'templateId = ?', whereArgs: [templateId]);
    await db.delete('templates', where: 'id = ?', whereArgs: [templateId]);
    // Tanggal yang memakai template ini kembali ke template harinya.
    await db.delete('day_overrides', where: "kind = 'template' AND templateId = ?", whereArgs: [templateId]);
  }

  // ---- Hari libur & pengecualian ----

  Future<List<DayOverride>> dayOverrides() async {
    final db = await database;
    final rows = await db.query('day_overrides', orderBy: 'date');
    return rows.map(DayOverride.fromMap).toList();
  }

  /// Menyimpan pengecualian untuk beberapa tanggal sekaligus; menimpa yang
  /// sudah ada di tanggal yang sama.
  Future<void> saveDayOverrides(List<DayOverride> overrides) async {
    final db = await database;
    final batch = db.batch();
    for (final o in overrides) {
      batch.insert('day_overrides', o.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteDayOverrides(List<String> dates) async {
    if (dates.isEmpty) return;
    final db = await database;
    await db.delete('day_overrides', where: 'date IN (${List.filled(dates.length, '?').join(', ')})', whereArgs: dates);
  }

  // ---- Catatan harian ----

  Future<void> upsertLog(DailyLog log) async {
    final db = await database;
    await db.insert(
      'daily_logs',
      log.toMap()..remove('id'),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteLogForActivityOnDate(int activityId, String date) async {
    final db = await database;
    await db.delete(
      'daily_logs',
      where: 'activityId = ? AND date = ?',
      whereArgs: [activityId, date],
    );
  }

  Future<List<DailyLog>> logsForDate(String date) async {
    final db = await database;
    final rows = await db.query('daily_logs', where: 'date = ?', whereArgs: [date]);
    return rows.map(DailyLog.fromMap).toList();
  }

  Future<List<DailyLog>> cancelledLogs() async {
    final db = await database;
    final rows = await db.query(
      'daily_logs',
      where: 'status = ?',
      whereArgs: [LogStatus.cancelled.value],
      orderBy: 'date DESC, timestamp DESC',
    );
    return rows.map(DailyLog.fromMap).toList();
  }

  /// Seluruh log, terbaru dulu. Dipakai untuk kalender, statistik, dan streak.
  Future<List<DailyLog>> allLogs() async {
    final db = await database;
    final rows = await db.query('daily_logs', orderBy: 'date DESC, timestamp DESC');
    return rows.map(DailyLog.fromMap).toList();
  }

  // ---- Agenda ----

  Future<List<AgendaItem>> allAgendaItems() async {
    final db = await database;
    final rows = await db.query('agenda_items', orderBy: 'date, startTime, id');
    return rows.map(AgendaItem.fromMap).toList();
  }

  /// Menyimpan agenda: id 0 berarti baru. Mengembalikan id-nya.
  Future<int> saveAgendaItem(AgendaItem item) async {
    final db = await database;
    final map = item.toMap()..remove('id');
    if (item.id == 0) return db.insert('agenda_items', map);
    await db.update('agenda_items', map, where: 'id = ?', whereArgs: [item.id]);
    return item.id;
  }

  Future<void> deleteAgendaItem(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('agenda_occurrences', where: 'itemId = ?', whereArgs: [id]);
      await txn.delete('agenda_items', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Status per tanggal, dengan kunci `"itemId|yyyy-MM-dd"`.
  Future<Map<String, AgendaOccurrenceState>> agendaOccurrences() async {
    final db = await database;
    final rows = await db.query('agenda_occurrences');
    return {
      for (final r in rows)
        '${r['itemId']}|${r['date']}':
            AgendaOccurrenceState.values.byName(r['state'] as String),
    };
  }

  /// Mengisi atau menghapus (bila [state] null) status satu kemunculan.
  Future<void> setAgendaOccurrence(int itemId, String date, AgendaOccurrenceState? state) async {
    final db = await database;
    if (state == null) {
      await db.delete('agenda_occurrences', where: 'itemId = ? AND date = ?', whereArgs: [itemId, date]);
    } else {
      await db.insert(
        'agenda_occurrences',
        {'itemId': itemId, 'date': date, 'state': state.name},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  // ---- Target ----

  Future<List<Target>> allTargets() async {
    final db = await database;
    final rows = await db.query('targets', orderBy: 'id');
    return rows.map(Target.fromMap).toList();
  }

  Future<int> saveTarget(Target target) async {
    final db = await database;
    final map = target.toMap()..remove('id');
    if (target.id == 0) return db.insert('targets', map);
    await db.update('targets', map, where: 'id = ?', whereArgs: [target.id]);
    return target.id;
  }

  Future<void> deleteTarget(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('target_entries', where: 'targetId = ?', whereArgs: [id]);
      await txn.delete('targets', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Semua catatan, urut tanggal lalu urutan pencatatan.
  Future<List<TargetEntry>> allTargetEntries() async {
    final db = await database;
    final rows = await db.query('target_entries', orderBy: 'date, id');
    return rows.map(TargetEntry.fromMap).toList();
  }

  Future<int> addTargetEntry(TargetEntry entry) async {
    final db = await database;
    return db.insert('target_entries', entry.toMap()..remove('id'));
  }

  Future<void> deleteTargetEntry(int id) async {
    final db = await database;
    await db.delete('target_entries', where: 'id = ?', whereArgs: [id]);
  }

  // ---- Keuangan ----

  Future<List<SalaryChange>> salaryChanges() async {
    final db = await database;
    final rows = await db.query('salary_changes', orderBy: 'fromMonth');
    return [for (final r in rows) SalaryChange(Month.parse(r['fromMonth'] as String), (r['amount'] as num).toDouble())];
  }

  /// Mencatat gaji yang berlaku mulai [from]; menimpa perubahan di bulan yang
  /// sama.
  Future<void> setSalary(Month from, double amount) async {
    final db = await database;
    await db.insert('salary_changes', {'fromMonth': from.key, 'amount': amount}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<FinanceEntry>> financeEntries() async {
    final db = await database;
    final rows = await db.query('finance_entries', orderBy: 'date, id');
    return rows.map(FinanceEntry.fromMap).toList();
  }

  Future<int> addFinanceEntry(FinanceEntry entry) async {
    final db = await database;
    return db.insert('finance_entries', entry.toMap()..remove('id'));
  }

  Future<void> updateFinanceEntry(FinanceEntry entry) async {
    final db = await database;
    await db.update('finance_entries', entry.toMap()..remove('id'), where: 'id = ?', whereArgs: [entry.id]);
  }

  Future<void> deleteFinanceEntry(int id) async {
    final db = await database;
    await db.delete('finance_entries', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<RecurringExpense>> recurringExpenses() async {
    final db = await database;
    final rows = await db.query('recurring_expenses', orderBy: 'fromMonth, id');
    return rows.map(RecurringExpense.fromMap).toList();
  }

  Future<int> saveRecurringExpense(RecurringExpense e) async {
    final db = await database;
    final map = e.toMap()..remove('id');
    if (e.id == 0) return db.insert('recurring_expenses', map);
    await db.update('recurring_expenses', map, where: 'id = ?', whereArgs: [e.id]);
    return e.id;
  }

  Future<void> deleteRecurringExpense(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('recurring_payments', where: 'recurringId = ?', whereArgs: [id]);
      await txn.delete('recurring_expenses', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<RecurringPayment>> recurringPayments() async {
    final db = await database;
    final rows = await db.query('recurring_payments', orderBy: 'month');
    return rows.map(RecurringPayment.fromMap).toList();
  }

  Future<void> saveRecurringPayment(RecurringPayment payment) async {
    final db = await database;
    await db.insert('recurring_payments', payment.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteRecurringPayment(int recurringId, Month month) async {
    final db = await database;
    await db.delete('recurring_payments', where: 'recurringId = ? AND month = ?', whereArgs: [recurringId, month.key]);
  }

  Future<List<Debt>> debts() async {
    final db = await database;
    final rows = await db.query('debts', orderBy: 'createdAt, id');
    return rows.map(Debt.fromMap).toList();
  }

  Future<int> saveDebt(Debt debt) async {
    final db = await database;
    final map = debt.toMap()..remove('id');
    if (debt.id == 0) return db.insert('debts', map);
    await db.update('debts', map, where: 'id = ?', whereArgs: [debt.id]);
    return debt.id;
  }

  /// Menghapus utang. Pembayarannya tetap tercatat sebagai pengeluaran biasa,
  /// karena uangnya memang sudah keluar.
  Future<void> deleteDebt(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update('finance_entries', {'debtId': null}, where: 'debtId = ?', whereArgs: [id]);
      await txn.delete('debts', where: 'id = ?', whereArgs: [id]);
    });
  }
}
