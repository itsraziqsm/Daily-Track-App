import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/schedule_provider.dart';
import '../theme/app_theme.dart';
import '../theme/app_themes.dart';

/// Halaman "Pilih tema lainnya": tema khas selain Sol dan Luna, masing-masing
/// dengan kartu pratinjau yang digambar memakai warna tema itu sendiri.
/// Mengetuk kartu langsung memakai temanya.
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
            'Ketuk kartu untuk memakai temanya. Sol, Luna, dan Ikuti perangkat ada di lembar Tema.',
            style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 12.5, fontWeight: FontWeight.w600, color: c.inkMuted, height: 1.35),
          ),
          const SizedBox(height: 16),
          for (final t in themes) ...[
            ThemePreviewCard(
              theme: t,
              selected: provider.themeId == t.id,
              onTap: () => provider.setTheme(t.id),
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

/// Kartu satu tema: tiruan kecil layar Hari Ini dalam warna tema itu, lalu
/// nama dan keterangannya.
class ThemePreviewCard extends StatelessWidget {
  final AppThemeOption theme;
  final bool selected;
  final VoidCallback onTap;

  const ThemePreviewCard({super.key, required this.theme, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final p = theme.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Tema ${theme.name}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? c.ink : Colors.transparent, width: 2),
          ),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: p.bg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.line, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  child: _MiniScreen(p: p),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                  decoration: BoxDecoration(color: p.card, border: Border(top: BorderSide(color: p.line, width: 1.5))),
                  child: Row(
                    children: [
                      Icon(theme.icon, size: 17, color: p.ink),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(theme.name, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, letterSpacing: -0.2, color: p.ink)),
                            const SizedBox(height: 2),
                            Text(
                              theme.description,
                              style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11.5, fontWeight: FontWeight.w600, color: p.inkMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (selected)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: p.orange, borderRadius: BorderRadius.circular(99)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.check, size: 12, color: p.onOrange),
                              const SizedBox(width: 4),
                              Text('Dipakai', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.onOrange)),
                            ],
                          ),
                        )
                      else
                        Text('Pakai', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.orangeChipInk)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiruan layar Hari Ini: kartu progres, dua tugas (selesai dan terlambat),
/// dan tombol utama — cukup untuk melihat semua peran warna tema.
class _MiniScreen extends StatelessWidget {
  final AppColors p;
  const _MiniScreen({required this.p});

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, Color color, {double h = 6}) =>
        Container(width: w, height: h, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)));
    Widget task(String title, IconData icon, Color fill, Color ink, String sub, Color subColor) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.line)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.ink)),
                    Text(sub, style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 10, fontWeight: FontWeight.w600, color: subColor)),
                  ],
                ),
              ),
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
                child: Icon(icon, size: 13, color: ink),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Hari Ini', style: TextStyle(fontFamily: AppFonts.title, fontSize: 17, fontWeight: FontWeight.w800, color: p.ink))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: p.yellowChipBg, borderRadius: BorderRadius.circular(99), border: Border.all(color: p.yellowChipBorder)),
              child: Text('5 hari', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: p.yellowInk)),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Container(
          padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
          decoration: BoxDecoration(color: p.yellowBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.yellowBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PROGRES', style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: p.yellowInk3)),
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, box) => Stack(
                  children: [
                    bar(box.maxWidth, p.track),
                    bar(box.maxWidth * 0.62, p.warning),
                    bar(box.maxWidth * 0.5, p.yellow),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        task('Olahraga pagi', LucideIcons.check, p.yellow, Colors.white, 'Selesai tepat waktu', p.inkMuted),
        const SizedBox(height: 6),
        task('Membaca', LucideIcons.clock, p.warning, Colors.white, 'Selesai terlambat', p.warningInk),
        const SizedBox(height: 9),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: p.orange, borderRadius: BorderRadius.circular(11)),
          child: Text('Simpan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.onOrange)),
        ),
      ],
    );
  }
}
