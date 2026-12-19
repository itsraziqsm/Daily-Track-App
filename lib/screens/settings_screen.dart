import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../providers/schedule_provider.dart';
import '../services/app_lock.dart';
import '../theme/app_theme.dart';
import '../theme/app_themes.dart';
import '../utils/app_time.dart';
import '../widgets/link_row.dart';
import '../widgets/lock_screen.dart';
import '../widgets/timezone_sheet.dart';
import '../widgets/toggle_row.dart';
import '../widgets/tolerance_sheet.dart';
import 'auth_settings_screen.dart';
import 'cancellation_log_screen.dart';
import 'day_overrides_screen.dart';
import 'manage_templates_screen.dart';
import 'notification_settings_screen.dart';
import 'stats_screen.dart';
import 'theme_picker_screen.dart';

/// Layar "Pengaturan", dibuka dari tombol profil di app bar — template yang
/// aktif hari ini, pintu masuk ke Kelola Template, tampilan, aturan
/// pelacakan, pengingat, dan menu lainnya.
/// Ringkasan baris "Hari libur & pengecualian".
String _overridesSub(ScheduleProvider provider) {
  final today = AppTime.dateKey(AppTime.now());
  final upcoming = provider.dayOverrides.where((o) => o.date.compareTo(today) >= 0).toList();
  if (upcoming.isEmpty) return 'Sakit, cuti, mudik, atau template lain untuk tanggal tertentu';
  final off = upcoming.where((o) => o.isOff).length;
  final other = upcoming.length - off;
  return [if (off > 0) '$off hari libur', if (other > 0) '$other hari template khusus'].join(' · ') + ' ke depan';
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final provider = context.watch<ScheduleProvider>();
    final active = provider.activeTemplate;
    final todayOverride = provider.overrideFor(AppTime.now());
    final cancelled = provider.cancelledLogs.length;
    final lock = context.watch<AppLock>();

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(
          'Pengaturan',
          style: TextStyle(fontFamily: AppFonts.title, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: c.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 30),
        children: [
          Text('TEMPLATE KEGIATAN', style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: c.inkMuted)),
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: c.yellowBg,
              border: Border.all(color: c.yellow, width: 1.5),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: c.orange),
                  child: Icon(LucideIcons.check, size: 12, color: c.onOrange),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        provider.isOffToday ? 'Hari ini libur' : (active?.name ?? 'Belum ada template'),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: c.yellowInk),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        provider.isOffToday
                            ? '${todayOverride?.note ?? 'Libur'} · kegiatan tidak dihitung'
                            : active == null
                            ? 'Buat satu lewat Kelola Template'
                            : '${todayOverride != null ? 'Khusus hari ini' : 'Aktif hari ini'} · ${active.activities.length} kegiatan · ${active.rangeLabel}',
                        style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11.5, fontWeight: FontWeight.w600, color: c.yellowInk2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          LinkRow(
            label: 'Kelola Template',
            sub: '${provider.templates.length} template · atur kegiatan dan hari pemakaiannya',
            builder: (_) => const ManageTemplatesScreen(),
          ),
          const SizedBox(height: 9),
          LinkRow(
            label: 'Hari libur & pengecualian',
            sub: _overridesSub(provider),
            builder: (_) => const DayOverridesScreen(),
          ),
          const SizedBox(height: 26),
          Text('TAMPILAN', style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: c.inkMuted)),
          const SizedBox(height: 11),
          _RuleRow(
            label: 'Tema',
            sub: 'Warna aplikasi',
            value: themeLabel(provider.themeId),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ThemePickerScreen())),
          ),
          const SizedBox(height: 26),
          Text('ATURAN PELACAKAN', style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: c.inkMuted)),
          const SizedBox(height: 11),
          _RuleRow(
            label: 'Toleransi terlambat',
            sub: 'Dicentang lebih dari ini setelah rentang usai dihitung terlambat',
            value: toleranceLabel(provider.toleranceMinutes),
            onTap: () async {
              final picked = await showToleranceSheet(context, provider.toleranceMinutes);
              if (picked != null) await provider.setToleranceMinutes(picked);
            },
          ),
          const SizedBox(height: 9),
          _RuleRow(
            label: 'Zona waktu',
            sub: 'Semua jadwal mengikuti ${provider.timeZone.label}',
            value: provider.timeZone.code,
            onTap: () async {
              final picked = await showTimeZoneSheet(context, provider.timeZone);
              if (picked != null) await provider.setTimeZone(picked);
            },
          ),
          const SizedBox(height: 26),
          Text('PENGINGAT', style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: c.inkMuted)),
          const SizedBox(height: 11),
          ToggleRow(
            label: 'Notifikasi',
            sub: provider.notificationsEnabled
                ? 'Aktif · ${provider.notificationKinds.values.where((v) => v).length} jenis menyala'
                : 'Mati · tidak ada notifikasi yang muncul',
            value: provider.notificationsEnabled,
            onTap: () => NotificationSettingsScreen.toggle(context, () => provider.setNotificationsEnabled(!provider.notificationsEnabled)),
          ),
          const SizedBox(height: 9),
          LinkRow(
            label: 'Setelan notifikasi',
            sub: 'Kegiatan, agenda, ringkasan harian, pengeluaran',
            builder: (_) => const NotificationSettingsScreen(),
          ),
          const SizedBox(height: 26),
          Text('KEAMANAN', style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: c.inkMuted)),
          const SizedBox(height: 11),
          LinkRow(
            label: 'Autentikasi',
            sub: switch (lock.enabled ? lock.scope : LockScope.none) {
              LockScope.none => 'Tidak aktif · kunci dengan PIN, pola, atau biometrik',
              LockScope.all => 'Semua dikunci${lock.biometricEnabled ? ' · biometrik aktif' : ''}',
              LockScope.selected => '${[for (final a in LockArea.values) if (lock.areas.contains(a)) a.label].join(', ')}${lock.biometricEnabled ? ' · biometrik aktif' : ''}',
            },
            // Saat kunci aktif, pengaturannya sendiri ikut dilindungi supaya
            // tidak bisa dimatikan orang lain.
            guard: () => lock.enabled ? showUnlockScreen(context, reason: 'Buka pengaturan autentikasi') : Future.value(true),
            builder: (_) => const AuthSettingsScreen(),
          ),
          const SizedBox(height: 26),
          Text('LAINNYA', style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: c.inkMuted)),
          const SizedBox(height: 11),
          LinkRow(
            label: 'Statistik',
            sub: 'Disiplin mingguan, grafik per hari, alasan tersering',
            builder: (_) => const StatsScreen(),
          ),
          const SizedBox(height: 9),
          LinkRow(
            label: 'Log pembatalan',
            sub: cancelled == 0 ? 'Belum ada kegiatan yang dibatalkan' : '$cancelled kegiatan dibatalkan · per hari',
            builder: (_) => const CancellationLogScreen(),
          ),
          const SizedBox(height: 28),
          Center(
            child: Text(
              'GroU $appVersion',
              style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11.5, fontWeight: FontWeight.w600, color: c.inkMuted2),
            ),
          ),
        ],
      ),
    );
  }

}

/// Baris yang membuka layar lain.

class _RuleRow extends StatelessWidget {
  final String label;
  final String sub;
  final String value;
  final VoidCallback? onTap;

  const _RuleRow({required this.label, required this.sub, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          border: Border.all(color: c.line, width: 1.5),
          borderRadius: BorderRadius.circular(18),
          color: c.card,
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
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: c.rowBg,
                border: Border.all(color: c.line),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(value, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: c.ink)),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Icon(LucideIcons.chevronRight, size: 18, color: c.inkMuted2),
            ],
          ],
        ),
      ),
    );
  }
}
