import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grou/theme/app_theme.dart';
import 'package:grou/widgets/liquid_nav_bar.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const _shots = bool.fromEnvironment('SCREENSHOTS');

const List<LiquidNavItem> _items = [
  (icon: LucideIcons.listTodo, tooltip: 'Hari Ini'),
  (icon: LucideIcons.calendarDays, tooltip: 'Agenda'),
  (icon: LucideIcons.target, tooltip: 'Target'),
  (icon: LucideIcons.wallet, tooltip: 'Keuangan'),
];

class _Harness extends StatefulWidget {
  const _Harness();
  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  final controller = PageController();
  final dragging = ValueNotifier(false);
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Scaffold(
      backgroundColor: c.ink,
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.depth != 0) return false;
          if (n is ScrollStartNotification && n.dragDetails != null) dragging.value = true;
          if (n is ScrollEndNotification) dragging.value = false;
          return false;
        },
        child: PageView(
          controller: controller,
          onPageChanged: (i) => setState(() => tab = i),
          children: [for (final it in _items) ColoredBox(color: c.bg, child: Center(child: Text(it.tooltip)))],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        child: LiquidNavBar(
          controller: controller,
          tab: tab,
          items: _items,
          dragging: dragging,
          onTap: (i) {
            setState(() => tab = i);
            controller.animateToPage(i, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
          },
        ),
      ),
    );
  }
}

/// Lebar pil yang tergambar: kotak berdekorasi paling atas di navbar.
double _pillWidth(WidgetTester tester) {
  final box = find.descendant(of: find.byType(LiquidNavBar), matching: find.byType(Container)).first;
  return tester.getSize(box).width;
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('packages/lucide_icons_flutter/Lucide')..addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'));
    await loader.load();
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(AppColors.sol), home: const _Harness()));
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (_shots) {
      await expectLater(find.byType(LiquidNavBar), matchesGoldenFile('screenshots/liquid_$name.png'));
    }
  }

  testWidgets('ketuk tab jauh: pil melar menutupi tab di antaranya, menipis, lalu kembali ke ukuran semula', (tester) async {
    await pump(tester);
    expect(_pillWidth(tester), LiquidNavBar.pillWidth);
    await shot(tester, '0_awal');

    await tester.tap(find.byTooltip('Target'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final stretched = _pillWidth(tester);
    expect(stretched, greaterThan(LiquidNavBar.pillWidth * 3), reason: 'melar dari Hari Ini sampai Target');
    final h = tester.getSize(find.descendant(of: find.byType(LiquidNavBar), matching: find.byType(Container)).first).height;
    expect(h, closeTo(LiquidNavBar.pillHeight * 0.86, 0.5), reason: 'menipis saat melar');
    await shot(tester, '1_melar');

    await tester.pump(const Duration(milliseconds: 120));
    await shot(tester, '2_menyusul');
    await tester.pump(const Duration(milliseconds: 150));
    await shot(tester, '3_memantul');

    await tester.pumpAndSettle();
    expect(_pillWidth(tester), closeTo(LiquidNavBar.pillWidth, 0.01));
    await shot(tester, '4_diam');
  });

  testWidgets('geser halaman dengan jari: pil mengikuti, tepi depan mendahului', (tester) async {
    await pump(tester);
    final gesture = await tester.startGesture(const Offset(300, 400));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(const Offset(-160, 0));
    await tester.pump();
    expect(_pillWidth(tester), greaterThan(LiquidNavBar.pillWidth + 20), reason: 'melar ke arah halaman berikutnya');
    await shot(tester, '5_geser');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_pillWidth(tester), closeTo(LiquidNavBar.pillWidth, 0.01));
  });

  testWidgets('animasi dimatikan: pil langsung pindah', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pump(tester);
    final before = tester.getTopLeft(find.descendant(of: find.byType(LiquidNavBar), matching: find.byType(Container)).first).dx;
    await tester.tap(find.byTooltip('Keuangan'));
    await tester.pump();
    final after = tester.getTopLeft(find.descendant(of: find.byType(LiquidNavBar), matching: find.byType(Container)).first).dx;
    expect(after, greaterThan(before + 200));
    expect(_pillWidth(tester), closeTo(LiquidNavBar.pillWidth, 0.01));
    await tester.pumpAndSettle();
  });
}
