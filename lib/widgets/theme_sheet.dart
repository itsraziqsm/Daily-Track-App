import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';
import '../theme/app_themes.dart';
import 'sheet_parts.dart';
import '../screens/theme_gallery_screen.dart';

/// Nama pilihan tema untuk ditampilkan, termasuk "Ikuti perangkat".
String themeLabel(String id) => AppThemes.byId(id)?.name ?? 'Ikuti perangkat';

String themeDescription(String id) => AppThemes.byId(id)?.description ?? 'Sol saat perangkat terang, Luna saat gelap';

/// Modal pemilih tema: Ikuti perangkat, Sol, dan Luna, ditambah tema khas
/// yang sedang dipakai bila ada. Tombol "Pilih tema lainnya" membuka
/// [ThemeGalleryScreen]. Mengembalikan id tema terpilih, atau null bila
/// ditutup tanpa memilih (atau pindah ke halaman tema lainnya).
Future<String?> showThemeSheet(BuildContext context, String current) async {
  final picked = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) {
      final custom = AppThemes.extras.where((t) => t.id == current).firstOrNull;
      return SheetScaffold(
        children: [
          const SheetTitle('Tema', subtitle: 'Tiap tema punya warnanya sendiri'),
          const SizedBox(height: 16),
          ThemeOptionRow(
            id: AppThemes.system,
            icon: LucideIcons.smartphone,
            swatches: const [AppColors.sol, AppColors.luna],
            selected: current == AppThemes.system,
          ),
          for (final t in [...AppThemes.defaults, if (custom != null) custom]) ...[
            const SizedBox(height: 9),
            ThemeOptionRow(id: t.id, icon: t.icon, swatches: [t.colors], selected: current == t.id),
          ],
          const SizedBox(height: 14),
          SheetSecondaryButton(label: 'Pilih tema lainnya', onTap: () => Navigator.of(context).pop(_more)),
        ],
      );
    },
  );
  if (picked != _more) return picked;
  if (context.mounted) {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ThemeGalleryScreen()));
  }
  return null;
}

const _more = '_more';

/// Baris pilihan tema: pratinjau warna, nama, keterangan, dan tanda pilih.
/// Tanpa [onTap], mengetuknya menutup lembar dengan id tema ini.
class ThemeOptionRow extends StatelessWidget {
  final String id;
  final IconData icon;
  final List<AppColors> swatches;
  final bool selected;

  final VoidCallback? onTap;

  const ThemeOptionRow({super.key, required this.id, required this.icon, required this.swatches, required this.selected, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap ?? () => Navigator.of(context).pop(id),
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? c.rowBg : c.card,
            border: Border.all(color: selected ? c.ink : c.line, width: 1.5),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              for (final s in swatches) ...[
                ThemeSwatch(colors: s),
                if (s != swatches.last) const SizedBox(width: 4),
              ],
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 14, color: selected ? c.ink : c.inkMuted2),
                        const SizedBox(width: 6),
                        Text(themeLabel(id), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: c.ink)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      themeDescription(id),
                      style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11.5, fontWeight: FontWeight.w600, color: c.inkMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? c.ink : c.lineSoft, width: 2)),
                child: selected ? Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: c.ink)) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pratinjau mini sebuah tema: latar, kartu, dan kedua aksennya.
class ThemeSwatch extends StatelessWidget {
  final AppColors colors;
  const ThemeSwatch({super.key, required this.colors});

  @override
  Widget build(BuildContext context) {
    final p = colors;
    return Container(
      width: 40,
      height: 48,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.line, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(4)),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: FractionallySizedBox(
                    widthFactor: 0.7,
                    child: Container(height: 3, decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(2))),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: Container(height: 7, decoration: BoxDecoration(color: p.orange, borderRadius: BorderRadius.circular(3)))),
              const SizedBox(width: 3),
              Expanded(child: Container(height: 7, decoration: BoxDecoration(color: p.yellow, borderRadius: BorderRadius.circular(3)))),
            ],
          ),
        ],
      ),
    );
  }
}
