import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';

/// Baris pengaturan yang membuka halaman lain.
class LinkRow extends StatelessWidget {
  final String label;
  final String sub;
  final WidgetBuilder builder;

  /// Dijalankan sebelum layar dibuka; layar batal dibuka bila hasilnya false.
  final Future<bool> Function()? guard;

  const LinkRow({super.key, required this.label, required this.sub, required this.builder, this.guard});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return GestureDetector(
      onTap: () async {
        if (guard != null && !await guard!()) return;
        if (context.mounted) Navigator.of(context).push(MaterialPageRoute(builder: builder));
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: c.card,
          border: Border.all(color: c.line, width: 1.5),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: c.ink)),
                  const SizedBox(height: 3),
                  Text(sub, style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11.5, fontWeight: FontWeight.w600, color: c.inkMuted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(LucideIcons.chevronRight, size: 18, color: c.inkMuted2),
          ],
        ),
      ),
    );
  }
}

/// Baris aturan pelacakan. Tampil netral; menampilkan chevron dan merespons
/// ketukan hanya bila [onTap] diisi.
