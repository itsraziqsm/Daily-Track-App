import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'app_theme.dart';
import 'theme_objects.dart';

/// Nama pilihan tema untuk ditampilkan, termasuk "Ikuti perangkat".
String themeLabel(String id) => AppThemes.byId(id)?.name ?? 'Ikuti perangkat';

/// Satu tema khas yang bisa dipilih di Pengaturan → Tampilan.
@immutable
class AppThemeOption {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final AppColors colors;

  /// Objek latar di layar Pilih tema, di belakang kartu pratinjau. Null
  /// berarti lingkaran polos ([circleObject]).
  final ThemeObjectPainter? object;

  const AppThemeOption({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.colors,
    this.object,
  });

  /// Pelukis objek latar tema ini.
  ThemeObjectPainter get objectPainter => object ?? circleObject;
}

/// Daftar tema. Tidak ada lagi mode terang/gelap: tiap tema punya warnanya
/// sendiri. Pilihan [system] memakai [sol] saat perangkat terang dan [luna]
/// saat perangkat gelap.
class AppThemes {
  AppThemes._();

  /// Id pilihan "ikuti perangkat".
  static const system = 'system';

  static const sol = AppThemeOption(
    id: 'sol',
    name: 'Sol',
    description: 'Krem terang dengan aksen kuning dan oranye',
    icon: LucideIcons.sun,
    colors: AppColors.sol,
    object: solObject,
  );

  static const luna = AppThemeOption(
    id: 'luna',
    name: 'Luna',
    description: 'Cokelat gelap yang nyaman untuk malam hari',
    icon: LucideIcons.moon,
    colors: AppColors.luna,
    object: lunaObject,
  );

  static const soren = AppThemeOption(
    id: 'soren',
    name: 'Soren',
    description: 'Pasir pantai dengan air biru kehijauan, seperti Raja Ampat',
    icon: LucideIcons.waves,
    colors: AppColors.soren,
    object: sorenObject,
  );

  static const parvata = AppThemeOption(
    id: 'parvata',
    name: 'Parvata',
    description: 'Biru kabut dengan pucuk willow, seperti pegunungan',
    icon: LucideIcons.mountain,
    colors: AppColors.parvata,
    object: parvataObject,
  );

  static const imperium = AppThemeOption(
    id: 'imperium',
    name: 'Imperium',
    description: 'Terakota Forum di atas marmer Atrium',
    icon: LucideIcons.landmark,
    colors: AppColors.imperium,
    object: imperiumObject,
  );

  static const abyssus = AppThemeOption(
    id: 'abyssus',
    name: 'Abyssus',
    description: 'Biru-hijau palung Mariana dengan seafoam lembut',
    icon: LucideIcons.anchor,
    colors: AppColors.abyssus,
    object: abyssusObject,
  );

  static const grundorf = AppThemeOption(
    id: 'grundorf',
    name: 'Gründorf',
    description: 'Padang hijau di bawah langit biru muda',
    icon: LucideIcons.trees,
    colors: AppColors.grundorf,
    object: grundorfObject,
  );

  static const all = [sol, luna, soren, parvata, imperium, abyssus, grundorf];

  /// Tema dengan [id]; null untuk [system] atau id yang tidak dikenal.
  static AppThemeOption? byId(String id) => all.where((t) => t.id == id).firstOrNull;

  /// Nama lama tema yang sudah diganti.
  static const _renamed = {'ocean': 'soren'};

  /// Id yang valid: tema yang dikenal (nama lama ikut dipetakan), atau
  /// [system].
  static String normalize(String? id) {
    id = _renamed[id] ?? id;
    return id != null && byId(id) != null ? id : system;
  }

  /// Membaca pilihan lama "themeMode" (light/dark/system) dari versi
  /// sebelum tema khas.
  static String fromLegacyMode(String? mode) => switch (mode) {
        'light' => sol.id,
        'dark' => luna.id,
        _ => system,
      };
}
