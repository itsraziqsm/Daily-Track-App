import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grou/db/database_helper.dart';
import 'package:grou/main.dart';
import 'package:grou/models/daily_log.dart';
import 'package:grou/models/day_override.dart';
import 'package:grou/providers/schedule_provider.dart';
import 'package:grou/services/app_lock.dart';
import 'package:grou/services/home_widget_sync.dart';
import 'package:grou/theme/app_theme.dart';
import 'package:grou/utils/app_time.dart';
import 'package:grou_widget/grou_widget.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await initializeDateFormatting('id_ID', null);
    // Font asli: dengan font uji bawaan (kotak lebar) baris-baris sempit meluap.
    final families = {
      AppFonts.body: ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'].map((w) => 'assets/fonts/Onest-$w.ttf'),
      AppFonts.subtitle: ['SemiBold', 'Bold'].map((w) => 'assets/fonts/SchibstedGrotesk-$w.ttf'),
      AppFonts.title: ['Bold', 'ExtraBold'].map((w) => 'assets/fonts/BricolageGrotesque-$w.ttf'),
      'packages/lucide_icons_flutter/Lucide': ['packages/lucide_icons_flutter/assets/lucide.ttf'],
    };
    for (final entry in families.entries) {
      final loader = FontLoader(entry.key);
      for (final asset in entry.value) {
        loader.addFont(rootBundle.load(asset));
      }
      await loader.load();
    }
  });

  setUp(() async {
    AppLock.hashInIsolate = false;
    AppLock.hashIterations = 1000;
    DatabaseHelper.pathOverride = inMemoryDatabasePath;
    await DatabaseHelper.instance.resetForTest();
    AppTime.zone = AppTimeZone.wib;
  });

  group('data widget', () {
    test('7 hari jadwal, status hanya hari ini, libur, warna bingkai', () async {
      final schedule = ScheduleProvider();
      addTearDown(schedule.dispose);
      await schedule.load();
      final first = schedule.activities.first;
      // Kegiatan pertama tercatat selesai hari ini.
      await DatabaseHelper.instance.upsertLog(
        DailyLog(activityId: first.id, date: AppTime.dateKey(AppTime.now()), status: LogStatus.done, timestamp: AppTime.now()),
      );
      final now = AppTime.now();
      await schedule.setDayOverride(from: DateTime(now.year, now.month, now.day + 2), to: DateTime(now.year, now.month, now.day + 2), kind: DayOverrideKind.off, note: 'Mudik');

      final p = buildWidgetPayload(schedule: schedule, colors: AppColors.sol, locked: false);
      final days = p['days']! as List;
      expect(days, hasLength(widgetDays));
      expect(p['tz'], 420);
      expect((p['colors']! as Map)['bg'], AppColors.sol.ink.toARGB32());

      final today = days[0] as Map;
      final acts = today['acts'] as List;
      expect(acts, hasLength(schedule.activities.length));
      expect((acts.first as Map)['t'], first.title);
      expect((acts.first as Map)['s'], first.startMinutes);
      expect((acts.first as Map)['st'], 'done');
      expect(((days[1] as Map)['acts'] as List).every((a) => (a as Map)['st'] == null), isTrue, reason: 'status hanya untuk hari ini');
      expect((days[2] as Map)['off'], isTrue);
      expect((days[2] as Map)['note'], 'Mudik');
      expect((days[2] as Map)['acts'], isEmpty);
      // Bisa di-encode JSON utuh.
      expect(jsonDecode(jsonEncode(p)), isA<Map<String, dynamic>>());
    });

    test('aplikasi dikunci penuh: judul dan keterangan tidak dikirim', () async {
      final schedule = ScheduleProvider();
      addTearDown(schedule.dispose);
      await schedule.load();
      final p = buildWidgetPayload(schedule: schedule, colors: AppColors.sol, locked: true);
      expect(p['locked'], isTrue);
      expect((p['days']! as List).every((d) => ((d as Map)['acts'] as List).isEmpty), isTrue);
    });
  });

  group('ketukan widget', () {
    late List<MethodCall> calls;
    String? pending;

    setUp(() {
      calls = [];
      pending = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(GrouWidget.channel, (call) async {
        calls.add(call);
        if (call.method == 'takeLaunchAction') {
          final a = pending;
          pending = null;
          return a;
        }
        return null;
      });
    });

    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(GrouWidget.channel, null));

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    Future<void> openApp(WidgetTester tester, AppLock lock) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(GroUApp(lock: lock));
      await settle(tester);
    }

    Future<void> closeApp(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }

    testWidgets('dibuka dari "Catat pengeluaran": formulir pengeluaran terbuka, widget diperbarui', (tester) async {
      pending = GrouWidget.quickExpense;
      late AppLock lock;
      await tester.runAsync(() async {
        lock = AppLock();
        await lock.load();
      });
      await openApp(tester, lock);

      expect(find.text('Catat pengeluaran'), findsOneWidget);
      expect(calls.where((c) => c.method == 'takeLaunchAction'), isNotEmpty);
      final update = calls.lastWhere((c) => c.method == 'update');
      final data = jsonDecode((update.arguments as Map)['data'] as String) as Map;
      expect((data['days'] as List).first['acts'], isNotEmpty);
      await closeApp(tester);
    });

    testWidgets('Keuangan dikunci: kode diminta dulu, formulir belum terbuka', (tester) async {
      pending = GrouWidget.quickExpense;
      late AppLock lock;
      await tester.runAsync(() async {
        lock = AppLock();
        await lock.load();
        await lock.setSecret(LockMethod.pin, '246810');
        await lock.setAreas({LockArea.finance});
        await lock.setScope(LockScope.selected);
        lock.lockNow();
      });
      await openApp(tester, lock);

      expect(find.text('Buka Keuangan'), findsOneWidget);
      expect(find.text('Catat pengeluaran'), findsNothing);
      await closeApp(tester);
    });

    testWidgets('aplikasi sudah terbuka: ketukan widget diteruskan lewat actionAvailable', (tester) async {
      late AppLock lock;
      await tester.runAsync(() async {
        lock = AppLock();
        await lock.load();
      });
      await openApp(tester, lock);
      expect(find.text('Catat pengeluaran'), findsNothing);

      pending = GrouWidget.quickExpense;
      await tester.runAsync(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
            GrouWidget.channel.name,
            GrouWidget.channel.codec.encodeMethodCall(const MethodCall('actionAvailable')),
            (_) {},
          ));
      await settle(tester);
      expect(find.text('Catat pengeluaran'), findsOneWidget);
      await closeApp(tester);
    });
  });
}
