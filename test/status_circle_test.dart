// Animasi lingkaran status. Dengan --dart-define=SCREENSHOTS=true, tiap fase
// disimpan ke test/screenshots/ untuk diperiksa mata.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grou/theme/app_theme.dart';
import 'package:grou/widgets/animated_check_circle.dart';

const _screenshots = bool.fromEnvironment('SCREENSHOTS');

void main() {
  testWidgets('selesai, terlambat, dan dibatalkan beranimasi dengan urutan yang sama', (tester) async {
    final mark = ValueNotifier<StatusMark?>(null);
    const c = AppColors.light;
    StatusMarkStyle styleOf(StatusMark m) => switch (m) {
          StatusMark.check => StatusMarkStyle(ring: c.yellow, fill: c.yellow, ink: Colors.white),
          StatusMark.late => StatusMarkStyle(ring: c.orange, fill: c.orange, ink: Colors.white),
          StatusMark.cancelled => StatusMarkStyle(ring: c.iconFaint, fill: c.card, ink: c.iconFaint),
        };

    Widget circle(StatusMark target) => ValueListenableBuilder<StatusMark?>(
          valueListenable: mark,
          builder: (_, m, __) => AnimatedStatusCircle(
            mark: m == null ? null : target,
            styleOf: styleOf,
            idleBorder: c.cancelledDot,
            background: c.card,
            size: 68,
          ),
        );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: c.card,
        body: Center(
          child: RepaintBoundary(
            key: const Key('strip'),
            child: Container(
              color: c.card,
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final m in StatusMark.values) Padding(padding: const EdgeInsets.all(8), child: circle(m)),
                ],
              ),
            ),
          ),
        ),
      ),
    ));

    mark.value = StatusMark.check;
    var elapsed = 0;
    for (final ms in const [0, 200, 400, 480, 560, 640, 700]) {
      await tester.pump(Duration(milliseconds: ms - elapsed));
      elapsed = ms;
      expect(tester.takeException(), isNull);
      if (_screenshots) {
        await expectLater(find.byKey(const Key('strip')), matchesGoldenFile('screenshots/status_$ms.png'));
      }
    }
    await tester.pumpAndSettle();

    // Kembali ke belum ditandai: diputar mundur tanpa galat.
    mark.value = null;
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
