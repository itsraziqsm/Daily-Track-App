import 'package:flutter_test/flutter_test.dart';
import 'package:grou/db/database_helper.dart';
import 'package:grou/models/notification_prefs.dart';
import 'package:grou/providers/schedule_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    DatabaseHelper.pathOverride = inMemoryDatabasePath;
  });

  test('bawaan: notifikasi menyala, agenda, pengeluaran, dan jatuh tempo menyala, lainnya mati', () async {
    final schedule = ScheduleProvider();
    addTearDown(schedule.dispose);
    await schedule.load();
    expect(schedule.notificationsEnabled, isTrue);
    expect(schedule.notificationKinds, {
      NotificationKind.each: false,
      NotificationKind.agenda: true,
      NotificationKind.morning: false,
      NotificationKind.night: false,
      NotificationKind.expense: true,
      NotificationKind.bill: true,
    });
  });

  test('mematikan sakelar utama dan satu jenis tersimpan', () async {
    final schedule = ScheduleProvider();
    addTearDown(schedule.dispose);
    await schedule.load();
    expect(await schedule.setNotificationsEnabled(false), isTrue);
    expect(await schedule.toggleNotification(NotificationKind.agenda), isTrue);

    final reloaded = ScheduleProvider();
    addTearDown(reloaded.dispose);
    await reloaded.load();
    expect(reloaded.notificationsEnabled, isFalse);
    expect(reloaded.notificationKinds[NotificationKind.agenda], isFalse);
    expect(reloaded.notificationKinds[NotificationKind.expense], isTrue);
  });

  test('nilai lama dari versi sebelumnya tetap terbaca', () async {
    // Versi sebelumnya menyimpan "notif.each" dkk. tanpa sakelar utama.
    await DatabaseHelper.instance.setSetting('notif.each', 'true');
    await DatabaseHelper.instance.setSetting('notif.enabled', 'true');
    final schedule = ScheduleProvider();
    addTearDown(schedule.dispose);
    await schedule.load();
    expect(schedule.notificationKinds[NotificationKind.each], isTrue);
  });
}
