import 'package:flutter_test/flutter_test.dart';
import 'package:grou/db/database_helper.dart';
import 'package:grou/providers/schedule_provider.dart';
import 'package:grou/theme/app_theme.dart';
import 'package:grou/theme/app_themes.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    DatabaseHelper.pathOverride = inMemoryDatabasePath;
    await DatabaseHelper.instance.resetForTest();
  });

  test('Sol dan Luna adalah palet lama terang dan gelap', () {
    expect(AppThemes.sol.colors, same(AppColors.sol));
    expect(AppThemes.luna.colors, same(AppColors.luna));
    expect(AppThemes.byId('sol'), AppThemes.sol);
    expect(AppThemes.byId(AppThemes.system), isNull);
    expect(AppThemes.byId('soren'), AppThemes.soren);
    expect(AppThemes.byId('parvata'), AppThemes.parvata);
    expect(AppThemes.byId('imperium'), AppThemes.imperium);
    expect(AppThemes.normalize('ocean'), 'soren', reason: 'Ocean Sandbar berganti nama jadi Soren');
    expect(AppThemes.normalize('pluto'), AppThemes.system, reason: 'tema tak dikenal kembali ke ikuti perangkat');
  });

  test('pilihan lama terang/gelap pindah ke Sol/Luna', () async {
    final db = DatabaseHelper.instance;
    expect(await ScheduleProvider.readThemeId(), AppThemes.system);
    await db.setSetting('themeMode', 'dark');
    expect(await ScheduleProvider.readThemeId(), 'luna');
    await db.setSetting('themeMode', 'light');
    expect(await ScheduleProvider.readThemeId(), 'sol');
    await db.setSetting('themeMode', 'system');
    expect(await ScheduleProvider.readThemeId(), AppThemes.system);
  });

  test('tema terpilih disimpan dan menang atas pilihan lama', () async {
    await DatabaseHelper.instance.setSetting('themeMode', 'light');
    final provider = ScheduleProvider();
    addTearDown(provider.dispose);
    await provider.setTheme('luna');
    expect(provider.themeId, 'luna');
    expect(await ScheduleProvider.readThemeId(), 'luna');
  });
}
