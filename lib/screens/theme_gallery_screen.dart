import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/schedule_provider.dart';
import '../theme/app_theme.dart';
import '../theme/app_themes.dart';
import '../widgets/theme_sheet.dart';

/// Halaman "Pilih tema lainnya": tema khas selain Sol dan Luna, dengan baris
/// yang sama seperti lembar Tema (pratinjau warna mini, nama, keterangan).
/// Mengetuk baris langsung memakai temanya.
class ThemeGalleryScreen extends StatelessWidget {
  const ThemeGalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final provider = context.watch<ScheduleProvider>();
    final themes = AppThemes.extras;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(
          'Tema lainnya',
          style: TextStyle(fontFamily: AppFonts.title, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: c.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 30),
        children: [
          Text(
            'Ketuk tema untuk memakainya. Sol, Luna, dan Ikuti perangkat ada di lembar Tema.',
            style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 12.5, fontWeight: FontWeight.w600, color: c.inkMuted, height: 1.35),
          ),
          const SizedBox(height: 16),
          for (final t in themes) ...[
            ThemeOptionRow(
              id: t.id,
              icon: t.icon,
              swatches: [t.colors],
              selected: provider.themeId == t.id,
              onTap: () => provider.setTheme(t.id),
            ),
            const SizedBox(height: 9),
          ],
        ],
      ),
    );
  }
}
