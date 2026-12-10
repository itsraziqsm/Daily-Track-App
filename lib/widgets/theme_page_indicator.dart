import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Indikator halaman layar Pilih tema untuk carousel tanpa ujung: pil kaca
/// berisi lima elemen, dua titik, garis halaman aktif di tengah, dua titik.
/// Garis selalu di tengah; titik dan garis bergeser mengikuti posisi
/// [controller] sehingga perpindahan halaman ikut beranimasi, termasuk saat
/// digeser dengan jari. Mengetuk titik pindah ke halaman itu.
class ThemePageIndicator extends StatelessWidget {
  /// Halaman carousel tanpa ujung; halaman ke-n adalah tema `n % count`.
  final PageController controller;
  final int count;

  /// Lebar terbesar yang tersedia (lebar layar dikurangi tepi).
  final double maxWidth;
  final Duration duration;

  /// Nama tiap halaman, untuk pembaca layar.
  final List<String> labels;

  /// Dipanggil dengan selisih halaman dari halaman aktif (-2 sampai 2).
  final ValueChanged<int> onTap;

  const ThemePageIndicator({
    super.key,
    required this.controller,
    required this.count,
    required this.maxWidth,
    required this.duration,
    required this.labels,
    required this.onTap,
  });

  /// Area sentuh maksimum tiap titik.
  static const _hit = 48.0;
  static const _activeWidth = 64.0;
  static const _activeHeight = 12.0;

  /// Jumlah titik di tiap sisi garis.
  static const _side = 2;

  /// Diameter titik menurut jaraknya dari tengah (boleh pecahan saat
  /// bergeser): 17 dp di sebelah garis, 14 dp di ujung, lalu mengecil.
  static double _dotSize(double t) => t <= 1 ? 17 : (17 - (t - 1) * 3).clamp(10.0, 17.0);

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    const ends = 8.0;
    const activeSlot = _activeWidth + 16;
    // Slot titik 48 dp, menyempit bila layar terlalu sempit untuk lima elemen.
    final slot = ((maxWidth - ends - activeSlot) / (2 * _side)).clamp(20.0, _hit);
    final width = activeSlot + 2 * _side * slot + ends;
    // Jarak pusat garis ke pusat titik pertama.
    final first = activeSlot / 2 + slot / 2;

    // Posisi horizontal elemen yang berjarak [d] halaman dari tengah.
    double xOf(double d) {
      final t = d.abs();
      final x = t <= 1 ? t * first : first + (t - 1) * slot;
      return d.sign * x;
    }

    return SizedBox(
      width: width,
      height: _hit,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: width,
            height: 40,
            decoration: BoxDecoration(
              color: c.ink.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.card, width: 1.5),
            ),
          ),
          Positioned.fill(
            child: ClipRect(
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  final page = _pageOf(controller);
                  final center = page.round();
                  return Stack(
                    children: [
                      for (var v = page.floor() - _side - 1; v <= page.ceil() + _side + 1; v++)
                        _item(c, v, v - page, v - center, slot, width / 2 + xOf(v - page)),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Posisi carousel sekarang, juga sebelum PageView terpasang.
  static double _pageOf(PageController controller) {
    if (controller.hasClients && controller.position.haveDimensions) return controller.page ?? 0;
    return controller.initialPage.toDouble();
  }

  Widget _item(AppColors c, int virtual, double d, int delta, double slot, double x) {
    final t = d.abs();
    // Elemen di luar dua titik tiap sisi memudar saat keluar/masuk jendela.
    final opacity = (1 - (t - _side) / 0.6).clamp(0.0, 1.0);
    if (opacity <= 0) return const SizedBox.shrink();
    final dot = _dotSize(t);
    // Garis menyusut jadi titik selama bergeser satu halaman.
    final k = math.min(t, 1.0);
    final w = _activeWidth + (dot - _activeWidth) * k;
    final h = _activeHeight + (dot - _activeHeight) * k;
    final hitWidth = delta == 0 ? _activeWidth + 16 : slot;

    return Positioned(
      left: x - hitWidth / 2,
      top: 0,
      width: hitWidth,
      height: _hit,
      child: Opacity(
        opacity: opacity,
        child: Semantics(
          button: true,
          selected: delta == 0,
          label: labels[virtual % count],
          child: GestureDetector(
            onTap: delta.abs() <= _side ? () => onTap(delta) : null,
            behavior: HitTestBehavior.opaque,
            child: Center(
              child: Container(
                width: w,
                height: h,
                decoration: BoxDecoration(
                  // Oranye bertahan lebih lama supaya di tengah geseran
                  // kedua pil tidak sama-sama pucat.
                  color: Color.lerp(c.orange, c.card, k * k),
                  borderRadius: BorderRadius.circular(9),
                  border: k < 1 ? Border.all(color: c.card.withValues(alpha: 1 - k), width: 1.5) : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
