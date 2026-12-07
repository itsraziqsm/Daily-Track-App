import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/activity.dart';
import '../models/daily_log.dart';
import '../theme/app_theme.dart';
import 'animated_check_circle.dart';

/// Satu baris kegiatan dalam timeline vertikal, mengikuti tata letak desain
/// "Daily Track": kolom jam, garis+titik, dan kartu kegiatan.
class ActivityTile extends StatelessWidget {
  final Activity activity;
  final DailyLog? log;

  /// Jam sekarang berada di dalam rentang kegiatan ini.
  final bool isRunning;

  /// Catatannya final: sudah lewat masa toleransi, atau berstatus terlambat.
  final bool isLocked;

  /// Jam mulainya belum tiba — belum bisa ditandai selesai.
  final bool isUpcoming;
  final bool isLast;

  /// Jendela toleransi yang berlaku, untuk keterangan status terlambat.
  final int toleranceMinutes;
  final VoidCallback onCheck;
  final VoidCallback onCancel;

  /// Kartu ditahan: popup Batalkan / Ingatkan.
  final VoidCallback onHold;

  /// Keterangan pengingat yang berlaku hari ini, mis. "10 mnt"; null bila
  /// tidak ada.
  final String? reminderLabel;

  const ActivityTile({
    super.key,
    required this.activity,
    required this.log,
    required this.isRunning,
    required this.isLocked,
    required this.isUpcoming,
    required this.isLast,
    required this.toleranceMinutes,
    required this.onCheck,
    required this.onCancel,
    required this.onHold,
    this.reminderLabel,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDone = log?.status == LogStatus.done;
    final isLate = log?.status == LogStatus.late;
    final isCancelled = log?.status == LogStatus.cancelled;
    final hasStatus = log != null;

    final accent = isLate
        ? c.orange
        : isDone
            ? c.yellow
            : c.cancelledDot;
    final dotColor = isCancelled
        ? c.cancelledDot
        : isLate
            ? c.orange
            : isDone
                ? c.yellow
                : isRunning
                    ? c.orange
                    : c.cancelledDot;
    final dotHalo = isRunning && !hasStatus ? c.orange.withValues(alpha: 0.16) : c.card;

    final showActions = isRunning && !hasStatus;
    final cardBorder = showActions
        ? c.yellowBorder2
        : isCancelled
            ? c.lineSoft2
            : c.line;
    final cardBg = showActions
        ? c.cardWarm
        : isCancelled
            ? c.cardCancelled
            : c.card;

    // Hanya status terlambat dan dibatalkan yang memakai lingkaran statis;
    // "selesai" punya urutan animasinya sendiri.
    final statusBg = isLate ? accent : c.card;
    final statusInk = isLate ? Colors.white : c.iconFaint;
    final IconData? statusIcon = isLate
        ? LucideIcons.clock
        : isCancelled
            ? LucideIcons.x
            : null;

    final statusText = isLate
        ? 'Selesai di luar toleransi $toleranceMinutes mnt'
        : isDone
            ? 'Selesai tepat waktu'
            : isCancelled
                ? 'Dibatalkan'
                : showActions
                    ? 'Sedang berlangsung'
                    : activity.category;
    final metaText = isLocked ? '$statusText · terkunci' : statusText;
    final canCheck = !isLocked && !isUpcoming;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 50,
            child: Padding(
              padding: const EdgeInsets.only(top: 15, right: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    activity.startTime,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: hasStatus ? c.inkMuted : c.ink,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    activity.durationLabel,
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: c.inkMuted2),
                  ),
                ],
              ),
            ),
          ),
          Column(
            children: [
              const SizedBox(height: 16),
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOut,
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dotColor,
                  border: Border.all(color: dotHalo, width: 3),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(width: 2, color: c.line, constraints: const BoxConstraints(minHeight: 12)),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GestureDetector(
                // Tahan kartu untuk membatalkan atau memasang pengingat,
                // termasuk sebelum kegiatannya dimulai.
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  onHold();
                },
                child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: cardBorder, width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activity.title,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                  color: isCancelled ? c.inkMuted : c.ink,
                                  decoration: isCancelled ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      metaText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: AppFonts.subtitle,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: isLate ? c.orange : c.inkMuted,
                                      ),
                                    ),
                                  ),
                                  if (reminderLabel != null) ...[
                                    const SizedBox(width: 7),
                                    Icon(LucideIcons.bellRing, size: 11, color: c.orangeChipInk),
                                    const SizedBox(width: 3),
                                    Text(
                                      reminderLabel!,
                                      style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11, fontWeight: FontWeight.w700, color: c.orangeChipInk),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 11),
                        GestureDetector(
                          onTap: () {
                            if (!canCheck) {
                              _explainBlocked(context);
                              return;
                            }
                            HapticFeedback.selectionClick();
                            onCheck();
                          },
                          child: SizedBox(
                            width: 34,
                            height: 34,
                            // Jalur "belum ditandai ↔ selesai" memakai widget
                            // yang sama supaya urutan animasinya ikut berjalan
                            // saat statusnya berubah.
                            child: isLate || isCancelled
                                ? _StatusCircle(
                                    icon: statusIcon,
                                    background: statusBg,
                                    border: accent,
                                    iconColor: statusInk,
                                  )
                                : AnimatedCheckCircle(
                                    checked: isDone,
                                    accent: c.yellow,
                                    idleBorder: c.cancelledDot,
                                    background: c.card,
                                    checkColor: Colors.white,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    if (showActions) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Divider(height: 1, color: c.line),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: onCancel,
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: c.card,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: c.lineSoft, width: 1.5),
                                ),
                                child: Text(
                                  'Batalkan',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.inkMuted3),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                if (!canCheck) {
                                  _explainBlocked(context);
                                  return;
                                }
                                HapticFeedback.selectionClick();
                                onCheck();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: c.yellow,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: c.yellow, width: 1.5),
                                ),
                                child: Text(
                                  'Tandai selesai',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.onYellow),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (isCancelled && log?.reason != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: c.inset,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: c.inkMuted2),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                'Alasan: ${log!.reason}',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.inkMuted3),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Memberi tahu kenapa ketukan tidak berpengaruh, alih-alih diam saja.
  void _explainBlocked(BuildContext context) {
    final message = isLocked
        ? 'Catatan ini sudah final dan tidak bisa diubah.'
        : 'Kegiatan belum dimulai. Tahan kartu untuk membatalkan atau memasang pengingat.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Lingkaran status untuk terlambat dan dibatalkan — tanpa urutan animasi,
/// hanya ikonnya yang muncul dengan sedikit melambung.
class _StatusCircle extends StatelessWidget {
  final IconData? icon;
  final Color background;
  final Color border;
  final Color iconColor;

  const _StatusCircle({
    required this.icon,
    required this.background,
    required this.border,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: background,
        border: Border.all(color: border, width: 2),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: animation,
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: icon == null
            ? const SizedBox.shrink(key: ValueKey('kosong'))
            : Icon(icon, key: ValueKey(icon!.codePoint), size: 16, color: iconColor),
      ),
    );
  }
}
