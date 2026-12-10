import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';
import 'target_card.dart';

/// Warna atas dan bawah panel kartu pratinjau: oranye tipis di atas chip
/// oranye. `ink` di atasnya diuji minimal 4,5 : 1 untuk semua tema.
List<Color> themePanelColors(AppColors c) => [
      Color.lerp(c.orangeChipBg, c.orange, 0.18)!,
      Color.lerp(c.orangeChipBg, c.orange, 0.25)!,
    ];

/// Kartu pratinjau satu tema di layar Pilih tema: panel berwarna dengan
/// lembar kartu di dalamnya (kerangka abstrak: pil, blok progres, dua
/// tombol), lalu nama dan keterangan tema di bawahnya.
///
/// Semua ukuran mengikuti desain selebar 400 dp, dikali [scale]; ukuran
/// huruf tidak ikut diskalakan.
class ThemePreviewCard extends StatelessWidget {
  final AppColors colors;
  final String name;
  final String description;

  /// Tema ini yang sedang dipakai; menampilkan chip "Dipakai".
  final bool inUse;
  final double scale;

  const ThemePreviewCard({
    super.key,
    required this.colors,
    required this.name,
    required this.description,
    required this.inUse,
    this.scale = 1,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    final s = scale;
    final radius = BorderRadius.circular(31 * s);
    const sheetInset = 2.0;
    final sheetHeight = 285 * s;

    return Container(
      width: 270 * s,
      constraints: BoxConstraints(minHeight: 364 * s),
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: themePanelColors(c)),
        boxShadow: [BoxShadow(color: c.shadow.withValues(alpha: 0.14), blurRadius: 22, offset: const Offset(0, 8))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Lembar kartu.
          Container(
            margin: const EdgeInsets.fromLTRB(sheetInset, sheetInset, sheetInset, 0),
            height: sheetHeight,
            padding: EdgeInsets.fromLTRB(19 * s, 20 * s, 19 * s, 0),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: radius,
              boxShadow: [BoxShadow(color: c.shadow.withValues(alpha: 0.18), blurRadius: 3 * s, offset: Offset(0, 3 * s))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(alignment: Alignment.centerRight, child: _block(112 * s, 25 * s, 8 * s, c.yellowChipBorder)),
                SizedBox(height: 33 * s),
                _block(null, 87 * s, 10 * s, targetFillColor(c)),
                SizedBox(height: 15 * s),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _block(112 * s, 50 * s, 9 * s, c.orange),
                    _block(100 * s, 50 * s, 9 * s, c.cancelledDot2),
                  ],
                ),
              ],
            ),
          ),
          // Nama dan keterangan, di tengah sisa panel.
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: (364 - sheetInset) * s - sheetHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 2,
                    children: [
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: AppFonts.title, fontSize: 28, fontWeight: FontWeight.w700, height: 1.15, color: c.ink),
                      ),
                      if (inUse) _InUseChip(colors: c),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.3, color: c.inkMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _block(double? width, double height, double radius, Color color) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
      );
}

/// Chip kecil "Dipakai" di samping nama tema yang sedang aktif.
class _InUseChip extends StatelessWidget {
  final AppColors colors;
  const _InUseChip({required this.colors});

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 4, 9, 4),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.check, size: 12, color: c.ink),
          const SizedBox(width: 4),
          Text('Dipakai', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.ink)),
        ],
      ),
    );
  }
}
