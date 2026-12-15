import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'providers/agenda_provider.dart';
import 'providers/finance_provider.dart';
import 'providers/schedule_provider.dart';
import 'providers/sound_provider.dart';
import 'providers/target_provider.dart';
import 'screens/shell_screen.dart';
import 'services/app_lock.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'theme/app_themes.dart';
import 'widgets/app_frame.dart';
import 'widgets/launch_splash.dart';
import 'widgets/lock_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  await NotificationService.instance.init();
  final themeId = await ScheduleProvider.readThemeId();
  // Dibaca sebelum frame pertama, supaya isi yang dikunci tidak sempat tampil.
  final lock = AppLock();
  await lock.load();
  runApp(GroUApp(themeId: themeId, lock: lock));
}

class GroUApp extends StatelessWidget {
  final String themeId;
  final AppLock? lock;
  const GroUApp({super.key, this.themeId = AppThemes.system, this.lock});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => lock ?? AppLock()),
        ChangeNotifierProvider(create: (_) => ScheduleProvider(themeId: themeId)),
        ChangeNotifierProvider(create: (_) => FinanceProvider()),
        ChangeNotifierProvider(create: (_) => SoundProvider()),
        // Pengingat agenda dihitung pada zona waktu aplikasi, jadi ikut
        // dijadwal ulang saat zona di Pengaturan berubah.
        ChangeNotifierProxyProvider<ScheduleProvider, AgendaProvider>(
          create: (_) => AgendaProvider(),
          update: (_, schedule, agenda) => agenda!
            ..onTimeZone(schedule.timeZone)
            // Agenda dari "Ingatkan" ikut judul dan jam kegiatannya.
            ..onActivities(schedule.templates.expand((t) => t.activities)),
        ),
        // Target streak dihitung dari log harian, target finansial dari
        // saldo tabungan.
        ChangeNotifierProxyProvider2<ScheduleProvider, FinanceProvider, TargetProvider>(
          create: (_) => TargetProvider(),
          update: (_, schedule, finance, targets) => targets!
            ..schedule = schedule
            ..finance = finance,
        ),
      ],
      child: Selector<ScheduleProvider, String>(
        selector: (_, provider) => provider.themeId,
        builder: (context, themeId, home) => MaterialApp(
          title: 'GroU',
          debugShowCheckedModeBanner: false,
          // Tema terpilih dipakai di kedua slot; "ikuti perangkat" memakai
          // Sol saat terang dan Luna saat gelap.
          theme: buildAppTheme((AppThemes.byId(themeId) ?? AppThemes.sol).colors),
          darkTheme: buildAppTheme((AppThemes.byId(themeId) ?? AppThemes.luna).colors),
          themeMode: ThemeMode.system,
          locale: const Locale('id', 'ID'),
          supportedLocales: const [Locale('id', 'ID')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Di atas Navigator, supaya layar kunci juga menutup halaman yang
          // sedang dibuka.
          builder: (context, child) => AppLockOverlay(child: child!),
          navigatorObservers: [FrameRouteObserver.instance],
          home: home,
        ),
        child: const LaunchSplash(child: ShellScreen()),
      ),
    );
  }
}
