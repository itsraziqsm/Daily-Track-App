import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Tanda di dalam lingkaran status.
enum StatusMark {
  /// Selesai tepat waktu: centang.
  check,

  /// Selesai di luar toleransi: tanda seru.
  late,

  /// Dibatalkan: silang.
  cancelled,
}

/// Warna satu tanda: cincin sapuan, isian lingkaran, dan goresan tandanya.
class StatusMarkStyle {
  final Color ring;
  final Color fill;
  final Color ink;

  const StatusMarkStyle({required this.ring, required this.fill, required this.ink});
}

/// Lingkaran status beranimasi untuk selesai, terlambat, dan dibatalkan,
/// dengan urutan yang sama: cincin menyapu melingkar, lingkaran terisi dengan
/// sedikit melambung, lalu tandanya digambar goresan demi goresan (centang;
/// garis seru lalu titiknya; dua garis silang).
///
/// Irama dan proporsinya diambil dari aset animasi Checkmark_Icon.mp4
/// (sapuan ±59% durasi, isi ±12%, tanda ±29%, dengan isi dan tanda sedikit
/// bertumpuk). Digambar sebagai vektor, bukan diputar sebagai video, supaya
/// latarnya transparan, tajam di ukuran kecil, dan mengikuti warna palet.
class AnimatedStatusCircle extends StatefulWidget {
  /// Tanda tujuan; null berarti belum ditandai. Dari null ke tanda memainkan
  /// urutan maju, kembali ke null memutarnya mundur lebih cepat, dan berganti
  /// tanda langsung memainkan tanda baru dari awal.
  final StatusMark? mark;

  final StatusMarkStyle Function(StatusMark mark) styleOf;

  /// Warna cincin saat belum ditandai.
  final Color idleBorder;

  /// Isi lingkaran sebelum terisi, supaya tetap terbaca di kartu berwarna.
  final Color background;
  final double size;

  const AnimatedStatusCircle({
    super.key,
    required this.mark,
    required this.styleOf,
    required this.idleBorder,
    required this.background,
    this.size = 34,
  });

  @override
  State<AnimatedStatusCircle> createState() => _AnimatedStatusCircleState();
}

class _AnimatedStatusCircleState extends State<AnimatedStatusCircle> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
    reverseDuration: const Duration(milliseconds: 240),
    // Mulai di posisi akhir bila sudah bertanda, supaya membuka aplikasi atau
    // menggulung daftar tidak memutar ulang animasinya.
    value: widget.mark == null ? 0 : 1,
  );

  /// Tanda yang sedang digambar; tetap terisi selama animasi mundur.
  late StatusMark _shown = widget.mark ?? StatusMark.check;

  @override
  void didUpdateWidget(AnimatedStatusCircle oldWidget) {
    super.didUpdateWidget(oldWidget);
    final mark = widget.mark;
    if (mark == oldWidget.mark) return;
    if (mark == null) {
      _controller.reverse();
    } else if (oldWidget.mark == null) {
      _shown = mark;
      _controller.forward();
    } else {
      _shown = mark;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => CustomPaint(
        size: Size.square(widget.size),
        painter: _StatusPainter(
          progress: _controller.value,
          mark: _shown,
          style: widget.styleOf(_shown),
          idleBorder: widget.idleBorder,
          background: widget.background,
        ),
      ),
    );
  }
}

/// Lingkaran centang beranimasi; [AnimatedStatusCircle] dengan tanda centang
/// saja.
class AnimatedCheckCircle extends StatelessWidget {
  /// Status tujuan. Berubah ke true memainkan urutan maju, ke false memutarnya
  /// mundur lebih cepat.
  final bool checked;

  /// Warna cincin sapuan dan isian.
  final Color accent;

  /// Warna cincin saat belum ditandai.
  final Color idleBorder;

  /// Isi lingkaran sebelum tercentang, supaya tetap terbaca di kartu berwarna.
  final Color background;
  final Color checkColor;
  final double size;

  const AnimatedCheckCircle({
    super.key,
    required this.checked,
    required this.accent,
    required this.idleBorder,
    required this.background,
    required this.checkColor,
    this.size = 34,
  });

  @override
  Widget build(BuildContext context) => AnimatedStatusCircle(
        mark: checked ? StatusMark.check : null,
        styleOf: (_) => StatusMarkStyle(ring: accent, fill: accent, ink: checkColor),
        idleBorder: idleBorder,
        background: background,
        size: size,
      );
}

class _StatusPainter extends CustomPainter {
  final double progress;
  final StatusMark mark;
  final StatusMarkStyle style;
  final Color idleBorder;
  final Color background;

  _StatusPainter({
    required this.progress,
    required this.mark,
    required this.style,
    required this.idleBorder,
    required this.background,
  });

  // Batas fase, sebagai pecahan dari total durasi.
  static const _sweepEnd = 0.59;
  static const _fillStart = 0.59;
  static const _fillEnd = 0.71;
  static const _markStart = 0.66;

  double _phase(double from, double to) => ((progress - from) / (to - from)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final ringWidth = size.width * 0.06;
    final radius = (size.width - ringWidth) / 2;

    canvas.drawCircle(center, radius, Paint()..color = background);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth
        ..color = idleBorder,
    );

    final sweep = Curves.easeInOutCubic.transform(_phase(0, _sweepEnd));
    if (sweep > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringWidth
          ..strokeCap = StrokeCap.round
          ..color = style.ring,
      );
    }

    final fill = Curves.easeOutBack.transform(_phase(_fillStart, _fillEnd)).clamp(0.0, 1.0);
    if (fill > 0) {
      canvas.drawCircle(center, radius * fill, Paint()..color = style.fill);
    }

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = style.ink;
    Offset p(double x, double y) => Offset(size.width * x, size.height * y);

    void drawPartial(Path path, double t) {
      if (t <= 0) return;
      final metric = path.computeMetrics().first;
      canvas.drawPath(metric.extractPath(0, metric.length * t), stroke);
    }

    Path line(Offset a, Offset b) => Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);

    switch (mark) {
      case StatusMark.check:
        final path = Path()
          ..moveTo(size.width * 0.28, size.height * 0.52)
          ..lineTo(size.width * 0.43, size.height * 0.67)
          ..lineTo(size.width * 0.73, size.height * 0.35);
        drawPartial(path, Curves.easeOutCubic.transform(_phase(_markStart, 1)));
      case StatusMark.late:
        // Garis seru digambar dari atas ke bawah, lalu titiknya melambung masuk.
        drawPartial(line(p(0.5, 0.27), p(0.5, 0.56)), Curves.easeOutCubic.transform(_phase(_markStart, 0.88)));
        final dot = Curves.easeOutBack.transform(_phase(0.86, 1)).clamp(0.0, 1.2);
        if (dot > 0) {
          canvas.drawCircle(p(0.5, 0.73), size.width * 0.055 * dot, Paint()..color = style.ink);
        }
      case StatusMark.cancelled:
        // Dua goresan silang berurutan.
        drawPartial(line(p(0.36, 0.36), p(0.64, 0.64)), Curves.easeOutCubic.transform(_phase(_markStart, 0.83)));
        drawPartial(line(p(0.64, 0.36), p(0.36, 0.64)), Curves.easeOutCubic.transform(_phase(0.83, 1)));
    }
  }

  @override
  bool shouldRepaint(covariant _StatusPainter old) =>
      old.progress != progress ||
      old.mark != mark ||
      old.style.ring != style.ring ||
      old.style.fill != style.fill ||
      old.style.ink != style.ink ||
      old.idleBorder != idleBorder ||
      old.background != background;
}
