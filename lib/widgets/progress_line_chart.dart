import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../theme/app_theme.dart';
import '../utils/app_time.dart';
import '../utils/number_format.dart';

class ChartPoint {
  final DateTime date;
  final double value;
  const ChartPoint(this.date, this.value);
}

/// Seri yang siap digambar: rata-rata mingguan yang digambar sebagai kurva
/// mulus tanpa titik ([smooth]), lalu input minggu ini apa adanya ([detail]).
/// Selama riwayat belum lebih dari [smoothAfter], semua input jadi [detail].
class ChartSeries {
  /// Riwayat sepanjang ini atau lebih pendek tetap ditampilkan per input.
  static const smoothAfter = Duration(days: 14);

  final List<ChartPoint> smooth;
  final List<ChartPoint> detail;

  const ChartSeries(this.smooth, this.detail);

  /// Semua titik yang digambar, urut waktu.
  List<ChartPoint> get all => [...smooth, ...detail];

  /// Senin 00.00 dari minggu yang memuat [d].
  static DateTime weekStart(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));

  factory ChartSeries.of(List<ChartPoint> points, DateTime now) {
    final sorted = [...points]..sort((a, b) => a.date.compareTo(b.date));
    if (sorted.length < 2 || sorted.last.date.difference(sorted.first.date) <= smoothAfter) {
      return ChartSeries(const [], sorted);
    }
    final thisWeek = weekStart(now);
    final weeks = <DateTime, List<ChartPoint>>{};
    final detail = <ChartPoint>[];
    for (final p in sorted) {
      if (p.date.isBefore(thisWeek)) {
        weeks.putIfAbsent(weekStart(p.date), () => []).add(p);
      } else {
        detail.add(p);
      }
    }
    // Rata-rata nilai, diletakkan di rata-rata waktu inputnya: kurva lewat di
    // tempat datanya memang ada, bukan di tengah minggu yang mungkin kosong.
    // Minggu tanpa input tidak punya titik; kurvanya langsung menyambung.
    final smooth = [
      for (final group in weeks.values)
        ChartPoint(
          DateTime.fromMicrosecondsSinceEpoch(
            group.map((p) => p.date.microsecondsSinceEpoch).reduce((a, b) => a + b) ~/ group.length,
          ),
          group.map((p) => p.value).reduce((a, b) => a + b) / group.length,
        ),
    ];
    return ChartSeries(smooth, detail);
  }
}

/// Kurva Hermite monoton (Fritsch–Carlson) melalui titik-titik dengan x naik.
/// Tidak pernah melewati nilai titik di kedua ujung tiap ruas, jadi kurva
/// mulusnya tidak menciptakan puncak atau lembah yang tidak ada di data.
class MonotoneCurve {
  final List<double> xs;
  final List<double> ys;
  late final List<double> tangents = _tangents();

  MonotoneCurve(this.xs, this.ys) : assert(xs.length == ys.length);

  List<double> _tangents() {
    final n = xs.length;
    if (n < 2) return List.filled(n, 0);
    final d = [for (var i = 0; i < n - 1; i++) (ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i])];
    final m = List<double>.filled(n, 0);
    m[0] = d[0];
    m[n - 1] = d[n - 2];
    for (var i = 1; i < n - 1; i++) {
      m[i] = d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2;
    }
    for (var i = 0; i < n - 1; i++) {
      if (d[i] == 0) {
        m[i] = 0;
        m[i + 1] = 0;
        continue;
      }
      final a = m[i] / d[i], b = m[i + 1] / d[i];
      final h = a * a + b * b;
      if (h > 9) {
        final t = 3 / math.sqrt(h);
        m[i] = t * a * d[i];
        m[i + 1] = t * b * d[i];
      }
    }
    return m;
  }

  /// Nilai kurva di [x]; di luar rentang dijepit ke ujungnya.
  double at(double x) {
    if (x <= xs.first) return ys.first;
    if (x >= xs.last) return ys.last;
    var i = 0;
    while (x > xs[i + 1]) {
      i++;
    }
    final h = xs[i + 1] - xs[i];
    final t = (x - xs[i]) / h;
    final t2 = t * t, t3 = t2 * t;
    return (2 * t3 - 3 * t2 + 1) * ys[i] +
        (t3 - 2 * t2 + t) * h * tangents[i] +
        (-2 * t3 + 3 * t2) * ys[i + 1] +
        (t3 - t2) * h * tangents[i + 1];
  }
}

/// Grafik garis satu seri untuk riwayat target angka, dengan garis target.
///
/// Riwayat lebih dari dua minggu diratakan per minggu menjadi kurva mulus
/// tanpa titik; minggu ini tetap per input dengan titiknya, menyambung dalam
/// satu garis. Geser di grafik untuk membaca nilainya: di bagian kurva nilai
/// mengikuti kurva (perkiraan, ditandai ≈), di minggu ini menempel ke input
/// terdekat. Satu seri, jadi tanpa legenda; daftar catatan di bawah grafik
/// tetap memuat semua input asli.
class ProgressLineChart extends StatefulWidget {
  final List<ChartPoint> points;
  final double target;
  final String? unit;
  final double height;

  /// Penentu minggu ini; diganti di test.
  final DateTime? now;

  const ProgressLineChart({super.key, required this.points, required this.target, this.unit, this.height = 190, this.now});

  @override
  State<ProgressLineChart> createState() => _ProgressLineChartState();
}

class _ProgressLineChartState extends State<ProgressLineChart> {
  /// Posisi horizontal jari, atau null bila tidak sedang membaca nilai.
  double? _seekX;

  late ChartSeries _series;

  @override
  void initState() {
    super.initState();
    _series = _build();
  }

  @override
  void didUpdateWidget(ProgressLineChart old) {
    super.didUpdateWidget(old);
    if (old.points != widget.points || old.now != widget.now) _series = _build();
  }

  ChartSeries _build() => ChartSeries.of(widget.points, widget.now ?? AppTime.now());

  void _seek(Offset local) => setState(() => _seekX = local.dx);

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, widget.height);
        return GestureDetector(
          // Seluruh area grafik menjadi sasaran sentuh, jadi tidak perlu tepat
          // mengenai garisnya.
          onTapDown: (d) => _seek(d.localPosition),
          onHorizontalDragStart: (d) => _seek(d.localPosition),
          onHorizontalDragUpdate: (d) => _seek(d.localPosition),
          onHorizontalDragEnd: (_) => setState(() => _seekX = null),
          onHorizontalDragCancel: () => setState(() => _seekX = null),
          child: CustomPaint(
            size: size,
            painter: _ChartPainter(
              series: _series,
              target: widget.target,
              unit: widget.unit,
              seekX: _seekX,
              colors: c,
              textScaler: MediaQuery.textScalerOf(context),
            ),
          ),
        );
      },
    );
  }
}

/// Pemetaan data ke piksel, dipakai bersama oleh painter dan deteksi sentuh.
class _ChartLayout {
  static const left = 40.0;
  static const right = 16.0;
  static const top = 14.0;
  static const bottom = 24.0;

  final DateTime first;
  final DateTime last;
  final double min;
  final double max;

  /// Jarak antar garis bantu: 1, 2, atau 5 kali pangkat sepuluh, supaya
  /// labelnya angka bulat seperti 72, 74, 76.
  final double step;
  final Size size;

  factory _ChartLayout(List<ChartPoint> points, double target, Size size) {
    final values = [...points.map((p) => p.value), target];
    var lo = values.reduce(math.min), hi = values.reduce(math.max);
    if (hi == lo) {
      lo -= 1;
      hi += 1;
    }
    final step = _niceStep((hi - lo) / 4);
    final dates = points.map((p) => p.date).toList()..sort();
    var end = dates.last;
    if (!end.isAfter(dates.first)) end = dates.first.add(const Duration(days: 1));
    return _ChartLayout._(dates.first, end, (lo / step).floor() * step, (hi / step).ceil() * step, step, size);
  }

  _ChartLayout._(this.first, this.last, this.min, this.max, this.step, this.size);

  static double _niceStep(double raw) {
    final magnitude = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final n = raw / magnitude;
    return (n <= 1 ? 1 : n <= 2 ? 2 : n <= 5 ? 5 : 10) * magnitude;
  }

  double get plotWidth => size.width - left - right;
  double get plotHeight => size.height - top - bottom;

  double x(DateTime d) {
    final span = last.difference(first).inMinutes;
    return left + plotWidth * (d.difference(first).inMinutes / span);
  }

  double y(double v) => top + plotHeight * (1 - (v - min) / (max - min));

  /// Kebalikan [y] dan [x], untuk membaca nilai di sepanjang kurva.
  double value(double y) => min + (max - min) * (1 - (y - top) / plotHeight);

  DateTime date(double x) =>
      first.add(Duration(minutes: ((x - left) / plotWidth * last.difference(first).inMinutes).round()));
}

/// Nilai yang dibaca di satu posisi geser.
class ChartReading {
  final Offset at;
  final double value;
  final DateTime date;

  /// True bila dibaca dari kurva rata-rata, bukan input asli.
  final bool estimate;

  const ChartReading(this.at, this.value, this.date, {required this.estimate});
}

/// Titik dan kurva dalam piksel, dipakai bersama oleh painter dan test.
class _Geometry {
  final ChartSeries series;
  final _ChartLayout l;
  late final List<Offset> detail = [for (final p in series.detail) _at(p)];

  /// Simpul kurva mulus: rata-rata mingguan sampai input pertama minggu ini,
  /// supaya keduanya satu garis yang menyambung.
  late final List<Offset> knots = [
    for (final p in series.smooth) _at(p),
    if (series.smooth.isNotEmpty && detail.isNotEmpty) detail.first,
  ];
  late final MonotoneCurve? curve =
      knots.length > 1 ? MonotoneCurve([for (final k in knots) k.dx], [for (final k in knots) k.dy]) : null;

  /// Kurva mulus lewat semua titik yang digambar (rata-rata mingguan lalu
  /// input minggu ini), untuk tinggi batang. Titik dengan x sama digabung.
  late final MonotoneCurve? fullCurve = () {
    final pts = <Offset>[];
    for (final o in [...knots, ...detail]) {
      if (pts.isNotEmpty && (o.dx - pts.last.dx).abs() < 0.5) {
        pts[pts.length - 1] = o;
      } else {
        pts.add(o);
      }
    }
    return pts.length > 1 ? MonotoneCurve([for (final o in pts) o.dx], [for (final o in pts) o.dy]) : null;
  }();

  _Geometry(this.series, this.l);

  Offset _at(ChartPoint p) => Offset(l.x(p.date), l.y(p.value));

  /// Di bagian kurva nilainya mengikuti kurva; di minggu ini menempel ke
  /// input terdekat.
  ChartReading readAt(double seek) {
    final curve = this.curve;
    if (curve != null && seek < knots.last.dx) {
      final x = seek.clamp(knots.first.dx, knots.last.dx);
      final y = curve.at(x);
      return ChartReading(Offset(x, y), l.value(y), l.date(x), estimate: true);
    }
    if (detail.isEmpty) {
      final p = series.smooth.last;
      return ChartReading(knots.last, p.value, p.date, estimate: true);
    }
    var best = 0;
    for (var i = 1; i < detail.length; i++) {
      if ((detail[i].dx - seek).abs() < (detail[best].dx - seek).abs()) best = i;
    }
    final p = series.detail[best];
    return ChartReading(detail[best], p.value, p.date, estimate: false);
  }
}

/// Membaca nilai grafik di posisi [seekX] untuk ukuran [size].
@visibleForTesting
ChartReading readChartAt(ChartSeries series, double target, Size size, double seekX) =>
    _Geometry(series, _ChartLayout(series.all, target, size)).readAt(seekX);

class _ChartPainter extends CustomPainter {
  final ChartSeries series;
  final double target;
  final String? unit;
  final double? seekX;
  final AppColors colors;
  final TextScaler textScaler;

  _ChartPainter({
    required this.series,
    required this.target,
    required this.unit,
    required this.seekX,
    required this.colors,
    required this.textScaler,
  });

  TextPainter _text(String s, double size, Color color, {FontWeight weight = FontWeight.w600}) => TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: size, fontWeight: weight, color: color)),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();

  static const _barWidth = 2.2;
  static const _barPitch = 5.0;

  /// Warna nilai [v]: jauh dari target → warna peringatan, setengah jalan →
  /// kuning, tercapai (atau lewat) → warna sukses tema. Arah target (naik
  /// atau turun) diambil dari nilai awal.
  Color _tone(double v) {
    final c = colors;
    final startValue = series.all.first.value;
    final span = target - startValue;
    final p = span == 0 ? 1.0 : ((v - startValue) / span).clamp(0.0, 1.0);
    return p < 0.5 ? Color.lerp(c.warning, c.yellow, p * 2)! : Color.lerp(c.yellow, c.success, (p - 0.5) * 2)!;
  }

  String _label(double v) => unit == null ? formatNumber(v) : '${formatNumber(v)} $unit';

  @override
  void paint(Canvas canvas, Size size) {
    final points = series.all;
    if (points.isEmpty) return;
    final c = colors;
    final l = _ChartLayout(points, target, size);

    // Garis bantu: tipis, solid, satu langkah dari permukaan.
    final grid = Paint()
      ..color = c.line
      ..strokeWidth = 1;
    for (var v = l.min; v <= l.max + l.step / 2; v += l.step) {
      final y = l.y(v);
      canvas.drawLine(Offset(_ChartLayout.left, y), Offset(size.width - _ChartLayout.right, y), grid);
      final t = _text(formatNumber(double.parse(v.toStringAsFixed(6))), 10, c.inkMuted2);
      t.paint(canvas, Offset(_ChartLayout.left - 8 - t.width, y - t.height / 2));
    }

    // Label sumbu waktu: hanya tanggal pertama dan terakhir.
    final fmt = DateFormat('d MMM', 'id_ID');
    final firstLabel = _text(fmt.format(points.first.date), 10, c.inkMuted2);
    firstLabel.paint(canvas, Offset(_ChartLayout.left, size.height - firstLabel.height));
    if (points.length > 1) {
      final lastLabel = _text(fmt.format(points.last.date), 10, c.inkMuted2);
      lastLabel.paint(canvas, Offset(size.width - _ChartLayout.right - lastLabel.width, size.height - lastLabel.height));
    }

    final g = _Geometry(series, l);
    final detail = g.detail;
    final knots = g.knots;

    final start = knots.isNotEmpty ? knots.first : detail.first;
    final end = detail.isNotEmpty ? detail.last : knots.last;

    // Batang-batang tipis dari dasar sampai kurva, warnanya mengikuti
    // seberapa dekat nilai di titik itu ke target, memudar ke bawah.
    final full = g.fullCurve;
    if (full != null) {
      final baseline = l.y(l.min);
      final count = math.max(2, ((end.dx - start.dx) / _barPitch).floor() + 1);
      final pitch = (end.dx - start.dx) / (count - 1);
      for (var i = 0; i < count; i++) {
        final x = start.dx + pitch * i;
        final y = math.min(full.at(x), baseline - _barWidth);
        final tone = _tone(l.value(y));
        canvas.drawLine(
          Offset(x, y),
          Offset(x, baseline),
          Paint()
            ..strokeWidth = _barWidth
            ..strokeCap = StrokeCap.round
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tone, tone.withValues(alpha: 0.22)],
            ).createShader(Rect.fromLTRB(x - 1, y, x + 1, baseline)),
        );
      }
    }

    // Garis target dengan labelnya, di atas batang supaya tetap terbaca.
    final ty = l.y(target);
    canvas.drawLine(
      Offset(_ChartLayout.left, ty),
      Offset(size.width - _ChartLayout.right, ty),
      Paint()
        ..color = c.ink.withValues(alpha: 0.55)
        ..strokeWidth = 1.2,
    );
    final targetText = _text('Target ${_label(target)}', 10, c.inkMuted, weight: FontWeight.w700);
    final aboveTarget = ty - targetText.height - 3 > _ChartLayout.top;
    targetText.paint(canvas, Offset(_ChartLayout.left + 4, aboveTarget ? ty - targetText.height - 3 : ty + 3));

    // Titik hanya untuk input minggu ini (atau semua input bila belum
    // diratakan): r 4 dengan cincin 2px warna permukaan.
    for (final o in detail) {
      canvas.drawCircle(o, 6, Paint()..color = c.card);
      canvas.drawCircle(o, 4, Paint()..color = _tone(l.value(o.dy)));
    }

    // Label selektif: hanya nilai terakhir, kecuali sedang membaca nilai.
    final seek = seekX;
    if (seek == null) {
      final t = _text(_label(points.last.value), 11, c.ink, weight: FontWeight.w700);
      final dx = (end.dx - t.width / 2).clamp(0.0, size.width - t.width);
      final dy = end.dy - t.height - 8 < 0 ? end.dy + 8 : end.dy - t.height - 8;
      t.paint(canvas, Offset(dx, dy));
      return;
    }

    final reading = g.readAt(seek);
    final o = reading.at;
    // Perkiraan cukup satu desimal; dua desimal memberi kesan presisi palsu.
    final value = reading.estimate ? '≈ ${_label((reading.value * 10).round() / 10)}' : _label(reading.value);
    final date = reading.date;

    canvas.drawLine(
      Offset(o.dx, _ChartLayout.top),
      Offset(o.dx, size.height - _ChartLayout.bottom),
      Paint()
        ..color = c.inkMuted2
        ..strokeWidth = 1,
    );
    canvas.drawCircle(o, 7, Paint()..color = c.card);
    canvas.drawCircle(o, 5, Paint()..color = _tone(reading.value));

    final valueText = _text(value, 12, c.ink, weight: FontWeight.w800);
    final dateText = _text(DateFormat('d MMM yyyy', 'id_ID').format(date), 10, c.inkMuted);
    final w = math.max(valueText.width, dateText.width) + 16;
    final h = valueText.height + dateText.height + 12;
    var bx = o.dx - w / 2;
    bx = bx.clamp(0.0, size.width - w);
    final by = o.dy - h - 12 < 0 ? o.dy + 12 : o.dy - h - 12;
    final box = RRect.fromRectAndRadius(Rect.fromLTWH(bx, by, w, h), const Radius.circular(9));
    canvas.drawRRect(box, Paint()..color = c.card);
    canvas.drawRRect(
      box,
      Paint()
        ..color = c.lineSoft
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    valueText.paint(canvas, Offset(bx + 8, by + 6));
    dateText.paint(canvas, Offset(bx + 8, by + 6 + valueText.height));
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) =>
      old.series != series || old.target != target || old.seekX != seekX || old.colors != colors || old.unit != unit;
}
