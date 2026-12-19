import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/notification_prefs.dart';
import '../providers/finance_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/sound_provider.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/choice_row.dart';
import '../widgets/section_parts.dart';
import '../widgets/toggle_row.dart';
import 'sound_screens.dart';

/// Halaman "Setelan notifikasi" (Pengaturan → Pengingat): jenis-jenis
/// notifikasi yang berlaku selama sakelar Notifikasi utama menyala.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  /// Menyalakan/mematikan satu jenis; bila izin sistem ditolak, beri tahu.
  static Future<void> toggle(BuildContext context, Future<bool> Function() change) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await change()) return;
    final unavailable = !NotificationService.instance.isAvailable;
    messenger.showSnackBar(SnackBar(
      content: Text(
        unavailable
            ? 'Notifikasi belum aktif di build ini. Hentikan aplikasi lalu jalankan ulang.'
            : 'Izin notifikasi belum diberikan. Aktifkan lewat pengaturan sistem.',
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final provider = context.watch<ScheduleProvider>();
    final on = provider.notificationsEnabled;
    final kinds = provider.notificationKinds;
    final sounds = context.watch<SoundProvider>();
    final saved = sounds.library.length;

    Widget row(NotificationKind kind, String sub) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ToggleRow(
            label: kind.label,
            sub: sub,
            value: kinds[kind] ?? kind.defaultOn,
            enabled: on,
            onTap: () => toggle(context, () => provider.toggleNotification(kind)),
          ),
        );

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(
          'Setelan notifikasi',
          style: TextStyle(fontFamily: AppFonts.title, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: c.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 30),
        children: [
          if (!on) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              decoration: BoxDecoration(
                color: c.orangeChipBg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Notifikasi sedang mati, jadi tidak ada yang akan muncul.',
                      style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 12.5, fontWeight: FontWeight.w700, color: c.orangeChipInk),
                    ),
                  ),
                  TextButton(
                    onPressed: () => toggle(context, () => provider.setNotificationsEnabled(true)),
                    child: Text('Nyalakan', style: TextStyle(fontWeight: FontWeight.w800, color: c.orangeChipInk)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],
          const SectionLabel('NADA DERING'),
          ChoiceRow(
            label: 'Nada dering',
            sub: sounds.activeTitle,
            icon: LucideIcons.bellRing,
            onTap: () => showSoundSheet(context),
          ),
          const SizedBox(height: 10),
          ChoiceRow(
            label: 'Pustaka nada dering',
            sub: saved == 0 ? 'Belum ada nada tersimpan' : '$saved nada tersimpan · putar atau hapus',
            icon: LucideIcons.library,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SoundLibraryScreen())),
          ),
          const SizedBox(height: 22),
          const SectionLabel('KEGIATAN & AGENDA'),
          row(NotificationKind.each, 'Muncul ${ScheduleProvider.reminderMinutesBefore} menit sebelum jam mulai'),
          row(NotificationKind.agenda, 'Sesuai pengingat yang diatur di tiap agenda'),
          const SizedBox(height: 12),
          const SectionLabel('RINGKASAN HARIAN'),
          row(NotificationKind.morning, 'Setiap hari 06.00 · daftar kegiatan hari ini'),
          row(NotificationKind.night, 'Setiap hari 21.30 · rekap & pembatalan'),
          const SizedBox(height: 12),
          const SectionLabel('KEUANGAN'),
          row(
            NotificationKind.expense,
            'Sekali sebulan saat pengeluaran mencapai ${(FinanceProvider.spendingAlertShare * 100).round()}% dari pemasukan bulanan',
          ),
          row(
            NotificationKind.bill,
            'Tagihan & cicilan yang belum dibayar · H-2 dan hari H pukul ${FinanceProvider.billReminderHour.toString().padLeft(2, '0')}.00',
          ),
        ],
      ),
    );
  }
}
