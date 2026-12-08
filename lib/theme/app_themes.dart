import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'app_theme.dart';

/// Satu tema khas yang bisa dipilih di Pengaturan → Tampilan.
@immutable
class AppThemeOption {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final AppColors colors;

  const AppThemeOption({required this.id, required this.name, required this.description, required this.icon, required this.colors});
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
  );

  static const luna = AppThemeOption(
    id: 'luna',
    name: 'Luna',
    description: 'Cokelat gelap yang nyaman untuk malam hari',
    icon: LucideIcons.moon,
    colors: AppColors.luna,
  );

  static const soren = AppThemeOption(
    id: 'soren',
    name: 'Soren',
    description: 'Pasir pantai dengan air biru kehijauan, seperti Raja Ampat',
    icon: LucideIcons.waves,
    colors: AppColors.soren,
  );

  static const parvata = AppThemeOption(
    id: 'parvata',
    name: 'Parvata',
    description: 'Biru kabut dengan pucuk willow, seperti pegunungan',
    icon: LucideIcons.mountain,
    colors: AppColors.parvata,
  );

  static const all = [sol, luna, soren, parvata];

  /// Tema bawaan yang tampil langsung di lembar Tema.
  static const defaults = [sol, luna];

  /// Tema khas lainnya, dipilih dari halaman "Pilih tema lainnya".
  static List<AppThemeOption> get extras => all.where((t) => !defaults.contains(t)).toList();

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
