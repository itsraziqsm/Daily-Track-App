import 'package:flutter_test/flutter_test.dart';
import 'package:grou/db/database_helper.dart';
import 'package:grou/models/daily_log.dart';
import 'package:grou/models/day_override.dart';
import 'package:grou/providers/schedule_provider.dart';
import 'package:grou/screens/day_overrides_screen.dart';
import 'package:grou/utils/app_time.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late ScheduleProvider schedule;
  late DateTime today;
  final db = DatabaseHelper.instance;

  setUp(() async {
    DatabaseHelper.pathOverride = inMemoryDatabasePath;
    await db.resetForTest();
    AppTime.zone = AppTimeZone.wib;
    schedule = ScheduleProvider();
    await schedule.load();
    final now = AppTime.now();
    today = DateTime(now.year, now.month, now.day);
  });

  tearDown(() => schedule.dispose());

  DateTime ago(int days) => DateTime(today.year, today.month, today.day - days);

  Future<void> fill(DateTime day) async {
    for (final a in schedule.templateForDate(day)!.activities) {
      await db.upsertLog(DailyLog(activityId: a.id, date: AppTime.dateKey(day), status: LogStatus.done, timestamp: day));
    }
  }

  test('rentang libur disimpan per tanggal dan bisa dibatalkan', () async {
    await schedule.setDayOverride(from: today, to: ago(-2), kind: DayOverrideKind.off, note: '  Mudik  ');
    expect(schedule.dayOverrides.map((o) => o.date), [for (var i = 0; i < 3; i++) AppTime.dateKey(ago(-i))]);
    expect(schedule.dayOverrides.first.note, 'Mudik');
    expect(schedule.isOffToday, isTrue);
    expect(schedule.activeTemplate, isNull);
    expect(schedule.activities, isEmpty);
    expect(schedule.totalCount, 0);

    await schedule.clearDayOverrides([AppTime.dateKey(today)]);
    expect(schedule.isOffToday, isFalse);
    expect(schedule.activities, isNotEmpty);
    expect(schedule.dayOverrides, hasLength(2));
  });

  test('rentang dibatasi ${ScheduleProvider.maxOverrideDays} hari', () async {
    await schedule.setDayOverride(from: today, to: ago(-200), kind: DayOverrideKind.off);
    expect(schedule.dayOverrides, hasLength(ScheduleProvider.maxOverrideDays));
  });

  test('template khusus tanggal menggantikan template harinya', () async {
    await schedule.saveTemplate(name: 'Ujian', activities: [schedule.activities.first.copyWith(id: 0)]);
    final ujian = schedule.templates.firstWhere((t) => t.name == 'Ujian');
    await schedule.setDayOverride(from: today, to: today, kind: DayOverrideKind.template, templateId: ujian.id);
    expect(schedule.activeTemplate!.id, ujian.id);
    expect(schedule.activities, hasLength(1));
    expect(schedule.templateForDate(ago(-1))!.id, isNot(ujian.id), reason: 'besok kembali ke template harinya');

    await schedule.deleteTemplate(ujian.id);
    expect(schedule.dayOverrides, isEmpty, reason: 'menghapus template ikut menghapus pengecualiannya');
  });

  test('hari libur tidak memutus streak dan tidak menurunkan statistik', () async {
    // Lengkap 5 dan 4 hari lalu, libur 3–2 hari lalu, lengkap kemarin.
    await fill(ago(5));
    await fill(ago(4));
    await fill(ago(1));
    await schedule.setDayOverride(from: ago(3), to: ago(2), kind: DayOverrideKind.off, note: 'Sakit');
    await schedule.load();

    expect(schedule.completedStreak, 3, reason: 'libur dilewati, tidak dihitung');
    expect(schedule.perfectStreak, 3);
    expect(schedule.bestCompletedStreak, 3);
    expect(schedule.isCompletedDay(ago(2)), isFalse);

    // Statistik 7 hari: dua hari libur tidak ikut rata-rata.
    final week = schedule.last7DaysCompletion;
    expect(week.where((e) => schedule.isOffDay(e.key)), hasLength(2));
    final counted = week.where((e) => !schedule.isOffDay(e.key)).toList();
    expect(schedule.weekDisciplinePct, closeTo(counted.fold(0.0, (a, e) => a + e.value) / 5, 1e-9));
    expect(schedule.weekDisciplinePct, closeTo(3 / 5, 1e-9));

    // Tanpa libur, hari kosong itu memutus streak.
    await schedule.clearDayOverrides([AppTime.dateKey(ago(3)), AppTime.dateKey(ago(2))]);
    expect(schedule.completedStreak, 1);
  });

  test('hari ini libur: streak tetap dari hari-hari sebelumnya', () async {
    await fill(ago(2));
    await fill(ago(1));
    await schedule.setDayOverride(from: today, to: today, kind: DayOverrideKind.off);
    expect(schedule.completedStreak, 2);
  });

  test('progres hari ini hanya menghitung kegiatan yang aktif', () async {
    await fill(today);
    await schedule.load();
    expect(schedule.doneCount, schedule.totalCount);

    await schedule.setDayOverride(from: today, to: today, kind: DayOverrideKind.off);
    expect(schedule.totalCount, 0);
    expect(schedule.doneCount, 0, reason: 'log lama tidak tampil sebagai 3/0');
  });

  test('pengelompokan tanggal berurutan jadi rentang', () {
    String k(int d) => AppTime.dateKey(DateTime(2026, 12, d));
    final ranges = groupOverrides([
      DayOverride(date: k(24), kind: DayOverrideKind.off, note: 'Mudik'),
      DayOverride(date: k(22), kind: DayOverrideKind.off, note: 'Mudik'),
      DayOverride(date: k(23), kind: DayOverrideKind.off, note: 'Mudik'),
      DayOverride(date: k(26), kind: DayOverrideKind.off, note: 'Mudik'),
      DayOverride(date: k(27), kind: DayOverrideKind.template, templateId: 2),
    ]);
    expect(ranges.map((r) => (r.from.day, r.to.day, r.days)), [(22, 24, 3), (26, 26, 1), (27, 27, 1)]);
  });
}
