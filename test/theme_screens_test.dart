// Menggambar setiap layar dengan data nyata (sqflite lewat FFI) dalam mode
// terang dan gelap, lalu memastikan tidak ada exception layout seperti
// overflow. Jalankan dengan
//
//   flutter test --update-goldens --dart-define=SCREENSHOTS=true
//
// untuk sekaligus menyimpan tangkapan layar tiap layar ke test/screenshots/.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grou/data/seed_activities.dart';
import 'package:grou/db/database_helper.dart';
import 'package:grou/models/agenda_item.dart';
import 'package:grou/models/daily_log.dart';
import 'package:grou/models/day_override.dart';
import 'package:grou/models/finance.dart';
import 'package:grou/providers/finance_provider.dart';
import 'package:grou/screens/finance_tab.dart';
import 'package:grou/screens/wallet_screen.dart';
import 'package:grou/widgets/activity_tile.dart';
import 'package:grou/widgets/finance_sheets.dart';
import 'package:grou/widgets/segmented_switch.dart';
import 'package:grou/widgets/lock_screen.dart';
import 'package:grou/models/target.dart';
import 'package:grou/providers/agenda_provider.dart';
import 'package:grou/providers/target_provider.dart';
import 'package:grou/providers/schedule_provider.dart';
import 'package:grou/providers/sound_provider.dart';
import 'package:grou/models/notification_prefs.dart';
import 'package:grou/models/notification_sound.dart';
import 'package:grou/screens/cancellation_log_screen.dart';
import 'package:grou/screens/home_tab.dart';
import 'package:grou/screens/manage_templates_screen.dart';
import 'package:grou/screens/notification_feed_screen.dart';
import 'package:grou/screens/agenda_tab.dart';
import 'package:grou/screens/auth_settings_screen.dart';
import 'package:grou/screens/settings_screen.dart';
import 'package:grou/services/app_lock.dart';
import 'package:grou/services/proof_storage.dart';
import 'package:grou/widgets/app_frame.dart';
import 'package:image/image.dart' as img;
import 'package:grou/screens/shell_screen.dart';
import 'package:grou/screens/stats_screen.dart';
import 'package:grou/screens/target_detail_screen.dart';
import 'package:grou/screens/target_tab.dart';
import 'package:grou/widgets/progress_line_chart.dart';
import 'package:grou/widgets/target_sheets.dart';
import 'package:grou/screens/template_editor_screen.dart';
import 'package:grou/theme/app_theme.dart';
import 'package:grou/theme/app_themes.dart';
import 'package:grou/screens/theme_picker_screen.dart';
import 'package:grou/screens/day_overrides_screen.dart';
import 'package:grou/screens/fixed_costs_screen.dart';
import 'package:grou/utils/app_time.dart';
import 'package:grou/widgets/sheet_parts.dart';
import 'package:grou/widgets/skip_reason_dialog.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _screenshots = bool.fromEnvironment('SCREENSHOTS');

Future<void> _loadFonts() async {
  final families = {
    AppFonts.body: ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'].map((w) => 'assets/fonts/Onest-$w.ttf'),
    AppFonts.subtitle: ['SemiBold', 'Bold'].map((w) => 'assets/fonts/SchibstedGrotesk-$w.ttf'),
    AppFonts.title: ['Bold', 'ExtraBold'].map((w) => 'assets/fonts/BricolageGrotesque-$w.ttf'),
    'packages/lucide_icons_flutter/Lucide': ['packages/lucide_icons_flutter/assets/lucide.ttf'],
    'MaterialIcons': ['fonts/MaterialIcons-Regular.otf'],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final asset in entry.value) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
}

/// Mengisi log hari ini (selesai, terlambat, dibatalkan) dan beberapa hari
/// sebelumnya, supaya kalender, statistik, dan feed punya isi.
Future<void> _seedLogs(ScheduleProvider provider) async {
  final db = DatabaseHelper.instance;
  final activities = provider.activities;
  final today = AppTime.now();
  for (var back = 0; back < 5; back++) {
    final day = today.subtract(Duration(days: back));
    final key = AppTime.dateKey(day);
    for (var i = 0; i < 4; i++) {
      final status = [LogStatus.done, LogStatus.late, LogStatus.cancelled, LogStatus.done][(i + back) % 4];
      await db.upsertLog(DailyLog(
        activityId: activities[i].id,
        date: key,
        status: status,
        reason: status == LogStatus.cancelled ? skipReasons[back % skipReasons.length] : null,
        timestamp: day,
      ));
    }
  }
  await provider.load();
}

/// Agenda contoh di sekitar hari ini: satu berjam dengan catatan, satu
/// sepanjang hari, satu berulang yang sudah selesai, dan satu di hari lain.
Future<void> _seedAgenda(AgendaProvider agenda) async {
  final now = AppTime.now();
  final today = DateTime(now.year, now.month, now.day);
  await agenda.save(AgendaItem(title: 'Kumpul tugas akhir', date: today));
  await agenda.save(AgendaItem(
    title: 'Rapat proyek',
    note: 'Bawa laptop dan draf laporan minggu ini',
    date: today,
    startTime: '13.00',
    endTime: '14.00',
    reminderMinutes: 15,
  ));
  await agenda.save(AgendaItem(
    title: 'Gym',
    date: today,
    startTime: '18.00',
    endTime: '19.30',
    repeat: AgendaRepeat.weekly,
    repeatDays: [today.weekday, (today.weekday + 1) % 7 + 1],
    reminderMinutes: 30,
  ));
  await agenda.save(AgendaItem(title: 'Bayar kos', date: today.add(const Duration(days: 3)), repeat: AgendaRepeat.monthly));
  await agenda.toggleDone(agenda.items.firstWhere((i) => i.title == 'Gym'), today);
}

/// Target contoh: streak, angka (berat badan dengan riwayat beberapa minggu),
/// dan dua hitungan (mingguan dan per tahun).
Future<void> _seedTargets(TargetProvider targets) async {
  final now = AppTime.now();
  final today = DateTime(now.year, now.month, now.day);
  await targets.save(Target(kind: TargetKind.streak, title: 'Konsisten 2 minggu', targetValue: 14, createdAt: today));
  await targets.save(Target(
    kind: TargetKind.value,
    title: 'Berat badan',
    unit: 'kg',
    startValue: 80,
    targetValue: 72,
    deadline: today.add(const Duration(days: 60)),
    createdAt: today.subtract(const Duration(days: 42)),
  ));
  await targets.save(Target(kind: TargetKind.count, title: 'Gym', unit: 'sesi', targetValue: 3, period: TargetPeriod.week, createdAt: today.subtract(const Duration(days: 30))));
  await targets.save(Target(kind: TargetKind.count, title: 'Baca buku', unit: 'buku', targetValue: 12, period: TargetPeriod.year, createdAt: today.subtract(const Duration(days: 90))));
  final [_, weight, gym, books] = targets.active;
  // Ditimbang tiap dua hari selama enam minggu, naik-turun seperti aslinya;
  // grafiknya meratakan minggu-minggu lalu dan merinci minggu ini.
  const noise = [0.4, -0.3, 0.6, -0.5, 0.1, 0.5, -0.2, -0.6, 0.3];
  for (var back = 40, i = 0; back >= 0; back -= 2, i++) {
    final kg = 75.2 + back * 0.1 + noise[i % noise.length];
    await targets.addEntry(TargetEntry(
      targetId: weight.id,
      date: today.subtract(Duration(days: back)),
      value: double.parse(kg.toStringAsFixed(1)),
      note: back == 0 ? 'Pagi, sebelum sarapan' : null,
    ));
  }
  for (var d = 1; d < 30; d += 3) {
    await targets.addEntry(TargetEntry(targetId: gym.id, date: today.subtract(Duration(days: d)), value: 1));
  }
  for (final (i, title) in ['Atomic Habits', 'Laskar Pelangi', 'Deep Work'].indexed) {
    await targets.addEntry(TargetEntry(targetId: books.id, date: today.subtract(Duration(days: 60 - i * 25)), value: 1, note: title));
  }
}

/// Data keuangan contoh: gaji dan pengeluaran tetap sejak tiga bulan lalu,
/// transaksi tiap bulan, dan pemasukan tambahan bulan ini.
Future<void> _seedFinance(FinanceProvider finance) async {
  final db = DatabaseHelper.instance;
  final now = finance.currentMonth;
  final start = now.plus(-3);
  await db.setSalary(start, 6500000);
  await db.setSetting('savings.opening', '12000000');
  await db.setSetting('savings.openingMonth', start.key);
  // Jatuh tempo relatif terhadap hari ini: Kos sudah dibayar, Internet
  // besok, cicilan motor hari ini, paylater terlambat.
  final d = finance.today.day;
  final kosId = await db.saveRecurringExpense(RecurringExpense(title: 'Kos', category: 'Tempat tinggal', amount: 1500000, from: start, dueDay: 1));
  await db.saveRecurringPayment(RecurringPayment(recurringId: kosId, month: now));
  await db.saveRecurringExpense(RecurringExpense(title: 'Internet', category: 'Tagihan & utilitas', amount: 350000, from: start, dueDay: d < 28 ? d + 1 : 28));
  await db.saveRecurringExpense(RecurringExpense(
      title: 'Cicilan motor', category: 'Cicilan & utang', amount: 900000, from: now.plus(-2), until: now.plus(9), installment: true, dueDay: d));
  await db.saveRecurringExpense(
      RecurringExpense(title: 'Paylater', category: 'Cicilan & utang', amount: 250000, from: now.plus(-1), installment: true, dueDay: d > 3 ? d - 3 : 1));
  final debtId = await db.saveDebt(Debt(title: 'Utang ke Budi', total: 2000000, createdAt: start.start));
  await db.addFinanceEntry(
      FinanceEntry(kind: FinanceEntryKind.expense, date: now.start, amount: 500000, category: 'Cicilan & utang', note: 'Utang ke Budi', debtId: debtId));
  for (var i = 0; i <= 3; i++) {
    final m = start.plus(i);
    final spends = [
      (3, 85000.0 + i * 10000, 'Makan & minum', 'Belanja mingguan'),
      (9, 420000.0, 'Makan & minum', null),
      (12, 150000.0, 'Transportasi', 'Bensin'),
      (18, 275000.0 - i * 20000, 'Hiburan', 'Nonton'),
      (22, 310000.0, 'Belanja', null),
    ];
    for (final (day, amount, cat, note) in spends) {
      if (m == now && day > finance.today.day) continue;
      await db.addFinanceEntry(FinanceEntry(kind: FinanceEntryKind.expense, date: DateTime(m.year, m.month, day), amount: amount, category: cat, note: note));
    }
  }
  await db.addFinanceEntry(FinanceEntry(kind: FinanceEntryKind.income, date: now.start, amount: 750000, note: 'Freelance desain'));
  await finance.load();
}

void main() {
  late ScheduleProvider provider;
  late FinanceProvider finance;
  late AppLock lock;
  late SoundProvider sounds;
  late AgendaProvider agenda;
  late TargetProvider targets;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    DatabaseHelper.pathOverride = inMemoryDatabasePath;
    await initializeDateFormatting('id_ID', null);
  });

  for (final mode in AppThemes.all) {
    testWidgets('semua layar tergambar rapi dalam mode ${mode.id}', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await _loadFonts();
        provider = ScheduleProvider(themeId: mode.id);
        await provider.load();
        if (provider.allLogs.isEmpty) await _seedLogs(provider);
        agenda = AgendaProvider();
        await agenda.load();
        if (agenda.items.isEmpty) await _seedAgenda(agenda);
        lock = AppLock();
        await lock.load();
        await DatabaseHelper.instance.setSetting(
          NotificationPrefs.soundLibraryKey,
          NotificationSound.encodeList(const [
            NotificationSound(uri: 'content://media/external/audio/media/31', title: 'Lonceng pagi', source: SoundSource.upload),
            NotificationSound(uri: 'content://media/internal/audio/media/12', title: 'Ceria', source: SoundSource.system),
          ]),
        );
        await DatabaseHelper.instance.setSetting(NotificationPrefs.soundKey, 'content://media/external/audio/media/31');
        sounds = SoundProvider()..applySound = (_) async {};
        await sounds.load();
        finance = FinanceProvider();
        await finance.load();
        if (finance.firstMonth == null) await _seedFinance(finance);
        targets = TargetProvider()
          ..schedule = provider
          ..finance = finance;
        await targets.load();
        if (targets.active.isEmpty) {
          await _seedTargets(targets);
          final now = finance.today;
          await targets.save(Target(kind: TargetKind.finance, title: 'Laptop kerja', targetValue: 15000000, createdAt: now));
          await targets.save(Target(
            kind: TargetKind.finance,
            title: 'Dana darurat',
            targetValue: 60000000,
            deadline: DateTime(now.year + 1, now.month, 28),
            createdAt: now,
          ));
          await targets.save(Target(kind: TargetKind.finance, title: 'Headphone', targetValue: 1500000, createdAt: now));
        }
      });
      addTearDown(targets.dispose);
      addTearDown(finance.dispose);
      addTearDown(lock.dispose);
      addTearDown(sounds.dispose);
      addTearDown(provider.dispose);
      addTearDown(agenda.dispose);

      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider),
            ChangeNotifierProvider.value(value: agenda),
            ChangeNotifierProvider.value(value: targets),
            ChangeNotifierProvider.value(value: finance),
            ChangeNotifierProvider.value(value: lock),
            ChangeNotifierProvider.value(value: sounds),
          ],
          child: MaterialApp(
            navigatorKey: navigatorKey,
            navigatorObservers: [FrameRouteObserver.instance],
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(mode.colors),
            home: const ShellScreen(),
          ),
        ),
      );
      // ShellScreen memuat ulang data setelah frame pertama, di dalam waktu
      // palsu test. Tiap langkah database butuh waktu nyata untuk selesai dan
      // satu pump untuk melanjutkan ke langkah berikutnya; panggilan yang
      // tertinggal akan mengunci database untuk test berikutnya.
      Future<void> settleDatabase() async {
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
          await tester.pump();
        }
      }

      await settleDatabase();
      await tester.pumpAndSettle();

      Future<void> shot(String name) async {
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$name (${mode.id})');
        if (_screenshots) {
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/${mode.id}_$name.png'));
        }
      }

      await shot('1_hari_ini');
      // Tergulung: header menyisakan bar progres kaca; kegiatan lewat di
      // belakangnya sampai batas app bar.
      final homeScroll = find.descendant(of: find.byType(HomeTab), matching: find.byType(Scrollable)).first;
      await tester.drag(homeScroll, const Offset(0, -520));
      await shot('1a_hari_ini_tergulung');
      await tester.drag(homeScroll, const Offset(0, 2000));
      await tester.pumpAndSettle();
      // Tahan kartu kegiatan: Batalkan / Ingatkan. Ingatkan dengan hari
      // dipilih, supaya hasilnya tidak bergantung pada jam test berjalan.
      final firstTile = find.byType(ActivityTile).first;
      final firstTitle = tester.widget<ActivityTile>(firstTile).activity.title;
      await tester.longPress(firstTile);
      await shot('1b_tahan_kegiatan');
      expect(find.text('Batalkan'), findsWidgets);
      await tester.tap(find.text('Ingatkan'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SheetChip, '15 mnt'));
      for (final day in ['Sen', 'Rab', 'Jum']) {
        final chip = find.widgetWithText(SheetChip, day);
        // Database yang dipakai ulang mode gelap sudah berisi pengingat ini.
        final selected = tester.widget<SheetChip>(chip).selected;
        if (!selected) await tester.tap(chip);
      }
      await shot('1c_ingatkan');
      await tester.tap(find.byType(SheetPrimaryButton));
      await settleDatabase();
      await tester.pumpAndSettle();
      final linked = agenda.items.where((i) => i.activityId != null).single;
      expect(linked.title, firstTitle);
      expect(linked.reminderMinutes, 15);
      expect(linked.repeatDays, [1, 3, 5]);
      ScaffoldMessenger.of(navigatorKey.currentContext!).removeCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Agenda'));
      await shot('2_agenda');
      expect(find.text('Rapat proyek'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Gym'),
        200,
        scrollable: find.descendant(of: find.byType(AgendaTab), matching: find.byType(Scrollable)).last,
      );
      await tester.ensureVisible(find.text('Gym'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gym'));
      await shot('2b_sheet_agenda');
      expect(find.text('Edit agenda'), findsOneWidget);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      // Tahan tanggal di kalender: pintasan membuat agenda di tanggal itu.
      final agendaList = find.descendant(of: find.byType(AgendaTab), matching: find.byType(Scrollable)).last;
      await tester.drag(agendaList, const Offset(0, 4000));
      await tester.pumpAndSettle();
      await tester.longPress(find.descendant(of: find.byType(AgendaTab), matching: find.text('15')).first);
      await tester.pumpAndSettle();
      expect(find.text('Agenda baru'), findsOneWidget);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Target'));
      await shot('3_target');
      expect(find.text('Berat badan'), findsOneWidget);
      final targetList = find.descendant(of: find.byType(TargetTab), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.text('Headphone'), 300, scrollable: targetList);
      await shot('3a_target_finansial');
      expect(find.text('Dana sangat mencukupi'), findsOneWidget);
      expect(find.text('Dana cukup'), findsOneWidget);
      for (final (name, title) in [('3b_detail_angka', 'Berat badan'), ('3c_detail_hitungan', 'Gym'), ('3d_detail_streak', 'Konsisten 2 minggu'), ('3g_detail_finansial', 'Laptop kerja'), ('3h_detail_finansial_kurang', 'Dana darurat')]) {
        // Kembali ke atas daftar lalu gulir turun sampai kartunya terlihat;
        // kartu yang jauh dari layar belum dibangun oleh ListView.
        await tester.drag(targetList, const Offset(0, 4000));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text(title), 200, scrollable: targetList);
        await tester.ensureVisible(find.text(title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(title));
        await shot(name);
        expect(find.byType(TargetDetailScreen), findsOneWidget);
        if (title == 'Berat badan') {
          // Menahan jari di bagian kurva: nilai perkiraan mengikuti kurva.
          final chart = tester.getRect(find.byType(ProgressLineChart));
          final gesture = await tester.startGesture(chart.centerLeft + Offset(chart.width * 0.35, 0));
          await gesture.moveBy(const Offset(30, 0));
          await tester.pump();
          await shot('3i_grafik_geser');
          await gesture.up();
          await tester.pumpAndSettle();
        }
        navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();
      }
      showTargetSheet(navigatorKey.currentContext!);
      await shot('3e_sheet_target_baru');
      navigatorKey.currentState!.pop();
      showTargetEntrySheet(navigatorKey.currentContext!, targets.active.firstWhere((t) => t.title == 'Berat badan'));
      await shot('3f_sheet_catat');
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Keuangan'));
      await shot('4_keuangan');
      final financeList = find.descendant(of: find.byType(FinanceTab), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.text('Freelance desain'), 300, scrollable: financeList);
      await shot('4a_keuangan_transaksi');

      // Catat pengeluaran dengan bukti: gambar dari "galeri" palsu.
      ProofStorage.instance
        ..reduceInIsolate = false
        ..picker = (_) async {
          final receipt = img.Image(width: 300, height: 420, numChannels: 3);
          img.fill(receipt, color: img.ColorRgb8(245, 240, 228));
          img.fillRect(receipt, x1: 30, y1: 40, x2: 270, y2: 60, color: img.ColorRgb8(60, 60, 60));
          img.fillRect(receipt, x1: 30, y1: 100, x2: 200, y2: 112, color: img.ColorRgb8(120, 120, 120));
          img.fillRect(receipt, x1: 30, y1: 130, x2: 230, y2: 142, color: img.ColorRgb8(120, 120, 120));
          return img.encodePng(receipt);
        };
      showFinanceEntrySheet(navigatorKey.currentContext!, kind: FinanceEntryKind.expense, date: DateTime(2026, 9, 15));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sertakan bukti'));
      await tester.tap(find.text('Sertakan bukti'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Galeri'));
      await tester.tap(find.text('Galeri'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.bySemanticsLabel('Lihat bukti'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await shot('4b_sheet_pengeluaran_bukti');
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      // Tab Keuangan hanya berisi riwayat transaksi; pengeluaran tetap dan
      // cicilan dibuka dengan mengetuk kartu dompet.
      expect(find.byType(SegmentedSwitch), findsNothing);
      expect(find.text('RIWAYAT TRANSAKSI'), findsOneWidget);
      tester.state<ScrollableState>(financeList).position.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('PROYEKSI'));
      await shot('4s_tetap_cicilan');
      expect(find.byType(FixedCostsScreen), findsOneWidget);
      expect(find.text('Kos'), findsOneWidget);
      expect(find.text('Sudah dibayar'), findsOneWidget, reason: 'Kos ditandai dibayar bulan ini');
      // Sheet pengeluaran tetap: jatuh tempo dan "Sudah dibayar".
      await tester.tap(find.text('Kos'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.textContaining('Sudah dibayar '));
      await shot('4t_sheet_tetap_jatuh_tempo');
      expect(find.text('Tiap tanggal 1'), findsOneWidget);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Cicilan motor'), findsNothing, reason: 'cicilan ada di tab Cicilan');
      await tester.tap(find.text('Cicilan'));
      await tester.pump(const Duration(milliseconds: 160));
      if (_screenshots) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/${mode.id}_4p_keuangan_cicilan_geser.png'));
      }
      await shot('4p_keuangan_cicilan');
      expect(find.text('Kos'), findsNothing);
      expect(find.text('3/12 bulan · sisa Rp8,1 jt'), findsOneWidget);
      expect(find.text('Terbayar Rp500.000 dari Rp2 jt'), findsOneWidget);
      expect(find.textContaining('Rp1.150.000 / bulan · sisa'), findsOneWidget);
      showInstallmentSheet(navigatorKey.currentContext!);
      await shot('4q_sheet_cicilan');
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Utang ke Budi'));
      await shot('4r_sheet_bayar_utang');
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.byType(FixedCostsScreen), findsNothing);
      expect(find.text('Dompet Saya'), findsNothing, reason: 'tombol baru muncul setelah dompet ditarik');

      // Tarik dompet ke bawah: tahan di tengah tarikan untuk tangkapan
      // layar, lalu lepas supaya tombol Dompet Saya muncul.
      tester.state<ScrollableState>(financeList).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text('Dompet Saya'), findsNothing);
      final titleTop = tester.getTopLeft(find.text('Keuangan')).dy;
      final pull = await tester.startGesture(tester.getCenter(find.textContaining('PROYEKSI')));
      // Seperti jari sungguhan: bergetar sedikit (naik dan ke samping) saat
      // menyentuh, lalu menarik turun pelan-pelan.
      for (final jitter in const [Offset(0, -2), Offset(1.5, -1), Offset(-1, 1), Offset(0.5, 2)]) {
        await pull.moveBy(jitter);
        await tester.pump(const Duration(milliseconds: 16));
      }
      for (var i = 0; i < 60; i++) {
        await pull.moveBy(Offset(i.isEven ? 0.4 : -0.4, 4));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();
      expect(tester.getTopLeft(find.text('Keuangan')).dy, titleTop, reason: 'hanya dompet yang bergerak, halaman diam');
      expect(tester.state<ScrollableState>(financeList).position.pixels, 0);
      if (_screenshots) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/${mode.id}_4b_keuangan_tarik.png'));
      }
      expect(find.text('Lepaskan untuk Dompet Saya'), findsOneWidget);
      expect(find.text('Dompet Saya'), findsNothing, reason: 'belum dilepas');
      await pull.up();
      await tester.pumpAndSettle();
      await shot('4b_keuangan_tombol_dompet');
      expect(find.text('Dompet Saya'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Dompet Saya')).dy, lessThan(tester.getTopLeft(find.textContaining('PROYEKSI')).dy),
          reason: 'tombol tampil di atas dompet');

      // Tarikan ke atas di atas kartu tetap menggulir halaman.
      await tester.drag(find.textContaining('PROYEKSI'), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.state<ScrollableState>(financeList).position.pixels, greaterThan(0));
      tester.state<ScrollableState>(financeList).position.jumpTo(0);
      await tester.pumpAndSettle();

      // Geser ke samping dari atas kartu tetap berpindah tab.
      await tester.drag(find.textContaining('PROYEKSI'), const Offset(300, 12));
      await tester.pumpAndSettle();
      final pages = (tester.widget(find.byType(PageView)) as PageView).controller!;
      expect(pages.page, 2, reason: 'geser kanan dari Keuangan membuka tab Target');
      await tester.tap(find.byTooltip('Keuangan'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Dompet Saya'));
      await shot('4e_dompet_saya');
      expect(find.byType(WalletScreen), findsOneWidget);
      expect(find.text('Saldo saat ini'), findsOneWidget);
      final walletList = find.descendant(of: find.byType(WalletScreen), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.textContaining('RATA-RATA PER KATEGORI'), 300, scrollable: walletList);
      await shot('4f_dompet_saya_rinci');
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Dompet Saya'), findsNothing, reason: 'tombol disembunyikan lagi setelah dipakai');
      showFinanceEntrySheet(navigatorKey.currentContext!, kind: FinanceEntryKind.expense, date: finance.today);
      await shot('4c_sheet_pengeluaran');
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      // Pengaturan dibuka dari tombol profil di app bar.
      await tester.tap(find.byTooltip('Pengaturan'));
      // Panel isi mengembang memenuhi layar: tangkap di tengah jalan.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      if (_screenshots) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/${mode.id}_4d_pengaturan_mengembang_a.png'));
      }
      await tester.pump(const Duration(milliseconds: 100));
      if (_screenshots) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/${mode.id}_4d_pengaturan_mengembang_b.png'));
      }
      await shot('4d_pengaturan');
      expect(find.byType(SettingsScreen), findsOneWidget);

      // Pengaturan → Keamanan → Autentikasi, dengan kunci untuk Agenda dan
      // Keuangan; kodenya dibuat langsung supaya tidak perlu diketik.
      final settingsScroll = find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.text('Autentikasi'), 200, scrollable: settingsScroll);
      await tester.runAsync(() async {
        await lock.setSecret(LockMethod.pin, '246810');
        await lock.setAreas({LockArea.agenda, LockArea.finance, LockArea.wallet});
        await lock.setScope(LockScope.selected);
        lock.lockNow();
      });
      await tester.pumpAndSettle();
      await shot('4g_pengaturan_keamanan');
      expect(find.text('Notifikasi'), findsOneWidget);
      expect(find.text('Setelan notifikasi'), findsOneWidget);
      expect(find.textContaining('build'), findsNothing, reason: 'versi tanpa keterangan build');
      await tester.tap(find.text('Setelan notifikasi'));
      await shot('4k_setelan_notifikasi');
      expect(find.text('Pengingat pengeluaran'), findsOneWidget);
      expect(find.text('Agenda'), findsWidgets);
      expect(find.text('Lonceng pagi'), findsOneWidget, reason: 'nada yang dipakai tampil di baris Nada dering');
      await tester.tap(find.text('Nada dering'));
      await shot('4n_sheet_nada');
      expect(find.text('Unggah file audio'), findsOneWidget);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pustaka nada dering'));
      await shot('4o_pustaka_nada');
      expect(find.text('Nada sistem · Dipakai'), findsNothing);
      expect(find.text('Diunggah · Dipakai'), findsOneWidget);
      expect(find.byTooltip('Hapus'), findsNWidgets(2), reason: 'nada bawaan tidak bisa dihapus');
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      navigatorKey.currentState!.push(MaterialPageRoute(builder: (_) => const AuthSettingsScreen()));
      await shot('4h_autentikasi');
      expect(find.text('Pilih bagian'), findsOneWidget);
      expect(find.text('Ubah metode'), findsOneWidget);
      await tester.ensureVisible(find.text('Ubah metode'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ubah metode'));
      await shot('4l_sheet_metode');
      expect(find.text('Pola'), findsOneWidget);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Agenda'));
      await shot('4i_agenda_terkunci');
      expect(find.text('Agenda terkunci'), findsOneWidget);
      await tester.tap(find.text('Buka'));
      await shot('4j_layar_kode');
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      // Metode pola: layar buka kunci menampilkan papan pola.
      await tester.runAsync(() async {
        await lock.setSecret(LockMethod.pattern, '0-4-8-5');
        lock.lockNow();
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buka'));
      await shot('4m_layar_pola');
      expect(find.byType(PatternPad), findsOneWidget);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      // Kembalikan tanpa kunci untuk layar-layar berikutnya.
      await tester.runAsync(() => lock.setScope(LockScope.none));
      await tester.tap(find.byTooltip('Pengaturan'));
      await tester.pumpAndSettle();

      // Toleransi terlambat bisa diubah dari Pengaturan dan langsung berlaku.
      final settingsList = find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first;
      await tester.tap(find.text('Toleransi terlambat'));
      await shot('5_sheet_toleransi');
      await tester.tap(find.text('45 mnt'));
      await tester.pumpAndSettle();
      expect(provider.toleranceMinutes, 45);
      expect(find.text('45 mnt'), findsOneWidget);
      await tester.runAsync(() => provider.setToleranceMinutes(ScheduleProvider.defaultToleranceMinutes));
      await tester.pumpAndSettle();

      // Pengaturan → Lainnya: Statistik dan Log pembatalan.
      await tester.scrollUntilVisible(find.text('Log pembatalan'), 200, scrollable: settingsList);
      await shot('6_pengaturan_lainnya');
      await tester.tap(find.text('Statistik'));
      await shot('7_statistik');
      expect(find.byType(StatsScreen), findsOneWidget);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log pembatalan'));
      await shot('8_log_pembatalan');
      expect(find.byType(CancellationLogScreen), findsOneWidget);
      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      final nav = navigatorKey.currentState!;
      final context = navigatorKey.currentContext!;

      // Pilih tema: terbuka di tema yang sedang dipakai, lalu satu geseran
      // ke halaman berikutnya (atau sebelumnya di halaman terakhir).
      nav.push(MaterialPageRoute(builder: (_) => const ThemePickerScreen()));
      await shot('9_pilih_tema');
      expect(find.text(mode.name), findsOneWidget);
      expect(find.text('Dipakai'), findsOneWidget);
      await tester.drag(find.byType(PageView), Offset(mode == AppThemes.all.last ? 300 : -300, 0));
      await shot('9a_pilih_tema_geser');
      nav.pop();

      showSkipReasonDialog(context, '${provider.activities.first.startTime} · ${provider.activities.first.title}');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lainnya'));
      await shot('10_sheet_batal');
      nav.pop();

      nav.push(MaterialPageRoute(builder: (_) => const NotificationFeedScreen()));
      await shot('11_notifikasi');
      nav.pop();

      nav.push(MaterialPageRoute(builder: (_) => const ManageTemplatesScreen()));
      await shot('12_kelola_template');
      nav.pop();

      nav.push(MaterialPageRoute(builder: (_) => TemplateEditorScreen(template: provider.templates.first)));
      await shot('13_edit_template');
      nav.pop();
      await tester.pumpAndSettle();

      // Hari libur: rentang mudik ke depan, satu tanggal bertemplate lain, lalu
      // hari ini libur karena sakit.
      final now = AppTime.now();
      DateTime inDays(int n) => DateTime(now.year, now.month, now.day + n);
      await tester.runAsync(() async {
        await provider.setDayOverride(from: inDays(3), to: inDays(6), kind: DayOverrideKind.off, note: 'Mudik');
        await provider.setDayOverride(from: inDays(9), to: inDays(9), kind: DayOverrideKind.template, templateId: provider.templates.first.id, note: 'Ujian');
      });
      nav.push(MaterialPageRoute(builder: (_) => const DayOverridesScreen()));
      await shot('14_hari_libur');
      expect(find.text('Mudik'), findsOneWidget);
      showDayOverrideSheet(navigatorKey.currentContext!);
      await shot('14a_sheet_hari_libur');
      nav.pop();
      await tester.pumpAndSettle();
      nav.pop();
      await tester.pumpAndSettle();
      await tester.runAsync(() => provider.setDayOverride(from: inDays(0), to: inDays(0), kind: DayOverrideKind.off, note: 'Sakit'));
      nav.popUntil((route) => route.isFirst);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Hari Ini'));
      await shot('1d_hari_ini_libur');
      expect(find.text('Hari ini libur · Sakit'), findsOneWidget);
      await tester.runAsync(() => provider.clearDayOverrides([for (final o in provider.dayOverrides) o.date]));
      await tester.pumpAndSettle();
      await settleDatabase();
    });
  }
}
