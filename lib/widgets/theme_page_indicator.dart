import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Indikator halaman layar Pilih tema: pil kaca berisi satu pil panjang
/// untuk halaman aktif dan titik untuk halaman lain, makin kecil makin jauh
/// dari halaman aktif. Mengetuk titik pindah ke halaman itu.
class ThemePageIndicator extends StatelessWidget {
  final int count;
  final int index;

  /// Lebar pil kaca yang diinginkan; melebar bila titik-titiknya butuh lebih.
  final double width;

  /// Lebar terbesar yang tersedia (lebar layar dikurangi tepi).
  final double maxWidth;
  final Duration duration;

  /// Nama tiap halaman, untuk pembaca layar.
  final List<String> labels;
  final ValueChanged<int> onTap;

  const ThemePageIndicator({
    super.key,
    required this.count,
    required this.index,
    required this.width,
    required this.maxWidth,
    required this.duration,
    required this.labels,
    required this.onTap,
  });

  /// Area sentuh minimum tiap titik.
  static const _hit = 48.0;
  static const _activeWidth = 64.0;

  static double _dotSize(int distance) => switch (distance) {
        1 => 17,
        2 => 14,
        _ => 10,
      };

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    // Slot tiap titik 48 dp; bila tema makin banyak dan tidak muat di
    // [maxWidth], slotnya menyempit (tinggi area sentuh tetap 48 dp).
    const ends = 8.0;
    const activeSlot = _activeWidth + 16;
    final slot = count <= 1 ? _hit : ((maxWidth - ends - activeSlot) / (count - 1)).clamp(20.0, _hit);
    final needed = (count - 1) * slot + activeSlot + ends;
    return SizedBox(
      height: _hit,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: duration,
            width: width.clamp(needed, maxWidth < needed ? needed : maxWidth),
            height: 40,
            decoration: BoxDecoration(
              color: c.ink.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.card, width: 1.5),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++) _item(c, i, slot),
            ],
          ),
        ],
      ),
    );
  }

  Widget _item(AppColors c, int i, double slot) {
    final active = i == index;
    final dot = _dotSize((i - index).abs());
    return Semantics(
      button: true,
      selected: active,
      label: labels[i],
      child: GestureDetector(
        onTap: () => onTap(i),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          width: active ? _activeWidth + 16 : slot,
          height: _hit,
          alignment: Alignment.center,
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            width: active ? _activeWidth : dot,
            height: active ? 12 : dot,
            decoration: BoxDecoration(
              color: active ? c.orange : c.card,
              borderRadius: BorderRadius.circular(9),
              border: active ? Border.all(color: c.card, width: 1.5) : null,
            ),
          ),
        ),
      ),
    );
  }
}
