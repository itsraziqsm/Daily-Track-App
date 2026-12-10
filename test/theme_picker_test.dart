import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grou/providers/schedule_provider.dart';
import 'package:grou/screens/theme_picker_screen.dart';
import 'package:grou/theme/app_theme.dart';
import 'package:grou/theme/app_themes.dart';
import 'package:grou/widgets/theme_page_indicator.dart';
import 'package:grou/widgets/theme_preview_card.dart';
import 'package:provider/provider.dart';

/// Mencatat panggilan [setTheme] tanpa menyentuh database.
class _SpyProvider extends ScheduleProvider {
  _SpyProvider({super.themeId});

  final calls = <String>[];

  @override
  Future<void> setTheme(String id) async => calls.add(id);
}

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  late _SpyProvider provider;

  /// Layar Pengaturan tiruan dengan satu tombol yang membuka Pilih tema.
  Future<void> openPicker(WidgetTester tester, String themeId) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Dibuat di waktu nyata: penghitung waktu internal provider tidak boleh
    // tertinggal di waktu palsu test.
    await tester.runAsync(() async => provider = _SpyProvider(themeId: themeId));
    addTearDown(provider.dispose);
    final theme = AppThemes.byId(themeId)?.colors ?? AppColors.sol;
    await tester.pumpWidget(
      ChangeNotifierProvider<ScheduleProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: buildAppTheme(theme),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ThemePickerScreen())),
                child: const Text('buka'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
  }

  Color scaffoldBg(WidgetTester tester) {
    final scaffold = find.descendant(of: find.byType(ThemePickerScreen), matching: find.byType(Scaffold));
    return AppColors.of(tester.element(scaffold)).bg;
  }

  SystemUiOverlayStyle overlay(WidgetTester tester) => tester
      .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.descendant(of: find.byType(AppBar), matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>)),
      )
      .value;

  testWidgets('terbuka di halaman tema yang sedang dipakai', (tester) async {
    await openPicker(tester, 'soren');
    expect(find.text('Soren'), findsOneWidget);
    expect(find.text('Dipakai'), findsOneWidget);
    expect(scaffoldBg(tester), AppColors.soren.bg);
  });

  testWidgets('menggeser mengganti warna layar, status bar ikut', (tester) async {
    await openPicker(tester, 'sol');
    expect(scaffoldBg(tester), AppColors.sol.bg);
    expect(overlay(tester).statusBarIconBrightness, Brightness.dark);

    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Luna'), findsOneWidget);
    expect(scaffoldBg(tester), AppColors.luna.bg);
    expect(overlay(tester).statusBarIconBrightness, Brightness.light);
    expect(provider.calls, isEmpty, reason: 'menggeser tidak menyimpan');
  });

  testWidgets('"Pakai" menyimpan tema halaman yang tampil', (tester) async {
    await openPicker(tester, 'sol');
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pakai'));
    await tester.pumpAndSettle();
    expect(provider.calls, ['luna']);
    expect(find.byType(ThemePickerScreen), findsNothing);
  });

  testWidgets('"Pakai" pada tema yang sama hanya menutup layar', (tester) async {
    await openPicker(tester, 'parvata');
    await tester.tap(find.text('Pakai'));
    await tester.pumpAndSettle();
    expect(provider.calls, isEmpty);
    expect(find.byType(ThemePickerScreen), findsNothing);
  });

  testWidgets('panah kembali menutup tanpa menyimpan', (tester) async {
    await openPicker(tester, 'sol');
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(provider.calls, isEmpty);
    expect(find.byType(ThemePickerScreen), findsNothing);
  });

  testWidgets('mengetuk titik indikator pindah halaman', (tester) async {
    await openPicker(tester, AppThemes.system);
    expect(find.text('Sekarang: Sol'), findsOneWidget);
    // Dua titik di kanan garis: Ikuti perangkat → Sol → Luna.
    await tester.tap(find.bySemanticsLabel('Luna'));
    await tester.pumpAndSettle();
    expect(scaffoldBg(tester), AppColors.luna.bg);
    await tester.tap(find.text('Pakai'));
    await tester.pumpAndSettle();
    expect(provider.calls, ['luna']);
  });

  testWidgets('tanpa ujung: dari halaman pertama geser ke kiri ke tema terakhir', (tester) async {
    await openPicker(tester, AppThemes.system);
    await tester.drag(find.byType(PageView), const Offset(500, 0));
    await tester.pumpAndSettle();
    final last = AppThemes.all.last;
    expect(find.text(last.name), findsOneWidget);
    expect(scaffoldBg(tester), last.colors.bg);
    // Indikator hanya memuat lima elemen: dua titik, garis, dua titik.
    final dots = find.descendant(of: find.byType(ThemePageIndicator), matching: find.byType(GestureDetector));
    expect(dots, findsNWidgets(5));
  });

  test('ink di atas panel kartu kontras minimal 4,5 : 1 di semua tema', () {
    for (final t in AppThemes.all) {
      for (final panel in themePanelColors(t.colors)) {
        expect(_contrast(t.colors.ink, panel), greaterThanOrEqualTo(4.5), reason: t.id);
      }
    }
  });
}
