import 'package:flutter/material.dart';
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
    expect(AppThemes.byId('abyssus'), AppThemes.abyssus);
    expect(AppColors.abyssus.isDark, isTrue);
    expect(AppThemes.byId('grundorf'), AppThemes.grundorf);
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

  test('token progres/sukses opsional: tema lama tetap memakai warna lamanya', () {
    for (final c in [AppColors.sol, AppColors.luna, AppColors.soren, AppColors.parvata]) {
      expect(c.progress, c.yellow);
      expect(c.progressTrack, c.track);
      expect(c.success, c.yellow);
      expect(c.successBg, c.yellowChipBg);
      expect(c.successInk, c.yellowInk);
      expect(c.progressOr(c.orange), c.orange);
      expect(c.progressTrackOr(c.lineSoft2), c.lineSoft2);
      expect(c.successInkOr(c.yellowInk2), c.yellowInk2);
    }
    for (final c in [AppColors.sol, AppColors.luna, AppColors.soren, AppColors.parvata, AppColors.imperium, AppColors.abyssus]) {
      expect(c.tabActive, c.orange);
      expect(c.targetFill, c.orange);
    }
    expect(AppColors.grundorf.tabActive, const Color(0xFF1A837E));
    expect(AppColors.grundorf.targetFill, const Color(0xFF2E8643));
    const imp = AppColors.imperium;
    expect(imp.progress, const Color(0xFF7D7B3A), reason: 'zaitun');
    expect(imp.progressOr(imp.orange), const Color(0xFF7D7B3A));
    expect(imp.success, const Color(0xFF3E7D4F));
    // Peralihan dua tema tanpa token tetap tanpa token.
    final mid = AppColors.sol.lerp(AppColors.luna, 0.5);
    expect(mid.progressOr(mid.orange), mid.orange);
  });
}
