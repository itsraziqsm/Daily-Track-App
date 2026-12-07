import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grou/theme/app_theme.dart';
import 'package:grou/widgets/progress_line_chart.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  // Kamis, 19 November 2026; minggu ini dimulai Senin 16 November.
  final now = DateTime(2026, 11, 19, 20);

  group('ChartSeries', () {
    test('riwayat dua minggu atau kurang tetap per input', () {
      final points = [
        ChartPoint(DateTime(2026, 11, 5), 80),
        ChartPoint(DateTime(2026, 11, 12), 79),
        ChartPoint(DateTime(2026, 11, 19), 78),
      ];
      final s = ChartSeries.of(points, now);
      expect(s.smooth, isEmpty);
      expect(s.detail.map((p) => p.value), [80, 79, 78]);
    });

    test('lebih dari dua minggu: minggu lalu dirata-rata, minggu ini detail', () {
      final points = [
        // Minggu 26 Okt: satu input.
        ChartPoint(DateTime(2026, 10, 28), 82),
        // Minggu 2 Nov: tiga input.
        ChartPoint(DateTime(2026, 11, 2), 81),
        ChartPoint(DateTime(2026, 11, 4), 80),
        ChartPoint(DateTime(2026, 11, 6), 79),
        // Minggu 9 Nov kosong; dilewati, tidak dikarang.
        // Minggu ini.
        ChartPoint(DateTime(2026, 11, 16), 78.5),
        ChartPoint(DateTime(2026, 11, 18), 78),
      ];
      final s = ChartSeries.of(points.reversed.toList(), now);
      expect(s.smooth.map((p) => p.value), [82, 80]);
      expect(s.smooth[1].date, DateTime(2026, 11, 4), reason: 'diletakkan di rata-rata waktu inputnya');
      expect(s.detail.map((p) => p.value), [78.5, 78]);
    });

    test('minggu dimulai Senin', () {
      expect(ChartSeries.weekStart(DateTime(2026, 11, 22, 23)), DateTime(2026, 11, 16));
      expect(ChartSeries.weekStart(DateTime(2026, 11, 16)), DateTime(2026, 11, 16));
    });
  });

  test('kurva monoton tidak melewati nilai di ujung tiap ruas', () {
    final curve = MonotoneCurve([0, 10, 20, 30, 40], [80, 79, 79.2, 76, 76]);
    for (var i = 0; i < 4; i++) {
      final lo = [curve.ys[i], curve.ys[i + 1]].reduce((a, b) => a < b ? a : b);
      final hi = [curve.ys[i], curve.ys[i + 1]].reduce((a, b) => a > b ? a : b);
      for (var x = curve.xs[i]; x <= curve.xs[i + 1]; x += 0.5) {
        expect(curve.at(x), inInclusiveRange(lo - 1e-9, hi + 1e-9), reason: 'x=$x');
      }
    }
    expect(curve.at(10), 79);
    expect(curve.at(35), 76, reason: 'ruas datar tetap datar');
  });

  test('membaca nilai: kurva memberi perkiraan, minggu ini nilai asli', () {
    final points = [
      ChartPoint(DateTime(2026, 10, 1), 84),
      for (var d = 2; d <= 30; d += 2) ChartPoint(DateTime(2026, 10, d), 84 - d / 6),
      ChartPoint(DateTime(2026, 11, 17), 78.4),
      ChartPoint(DateTime(2026, 11, 19), 78.1),
    ];
    final series = ChartSeries.of(points, now);
    const size = Size(360, 190);
    final early = readChartAt(series, 75, size, 80);
    expect(early.estimate, isTrue);
    expect(early.value, inInclusiveRange(78.1, 84));
    expect(early.date.isBefore(DateTime(2026, 11, 16)), isTrue);

    final last = readChartAt(series, 75, size, size.width - 10);
    expect(last.estimate, isFalse);
    expect(last.value, 78.1);
    expect(last.date, DateTime(2026, 11, 19));
  });

  testWidgets('geser di kurva menampilkan perkiraan, di minggu ini nilai asli', (tester) async {
    await initializeDateFormatting('id_ID', null);
    final points = [
      ChartPoint(DateTime(2026, 10, 1), 84),
      for (var d = 2; d <= 30; d += 2) ChartPoint(DateTime(2026, 10, d), 84 - d / 6),
      ChartPoint(DateTime(2026, 11, 17), 78.4),
      ChartPoint(DateTime(2026, 11, 19), 78.1),
    ];
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(AppColors.light),
      home: Scaffold(
        body: SizedBox(
          width: 360,
          child: ProgressLineChart(points: points, target: 75, unit: 'kg', now: now),
        ),
      ),
    ));
    final chart = find.byType(ProgressLineChart);
    final box = tester.getRect(chart);

    String? label() {
      final painter = tester.widget<CustomPaint>(find.descendant(of: chart, matching: find.byType(CustomPaint)).first);
      return (painter.painter as dynamic).seekX == null ? null : 'seek';
    }

    final gesture = await tester.startGesture(box.centerLeft + const Offset(80, 0));
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(label(), 'seek');
    await gesture.moveTo(box.centerRight - const Offset(18, 0));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await gesture.up();
    await tester.pump();
    expect(label(), isNull, reason: 'selesai menggeser, penanda hilang');
  });
}
