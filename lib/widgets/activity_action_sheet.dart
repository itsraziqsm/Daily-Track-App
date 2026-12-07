import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/activity.dart';
import '../models/agenda_item.dart';
import '../models/notification_prefs.dart';
import '../providers/agenda_provider.dart';
import '../providers/schedule_provider.dart';
import '../screens/notification_settings_screen.dart';
import '../theme/app_theme.dart';
import '../utils/app_time.dart';
import 'choice_row.dart';
import 'sheet_parts.dart';

/// Hasil popup kegiatan yang perlu ditangani pemanggil.
enum ActivityHoldResult { cancel }

/// Popup saat kartu kegiatan ditahan: Batalkan (lanjut ke alasan) atau
/// Ingatkan (pengingat n menit sebelum mulai, sekali atau tiap hari pilihan;
/// kegiatannya otomatis masuk Agenda sebagai agenda tertaut).
///
/// [cancelBlocked] berisi alasan bila kegiatan tidak bisa dibatalkan lagi.
Future<ActivityHoldResult?> showActivityHoldSheet(BuildContext context, Activity activity, {String? cancelBlocked}) {
  return showModalBottomSheet<ActivityHoldResult>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _ActivityHoldSheet(activity: activity, cancelBlocked: cancelBlocked),
  );
}

/// Ringkasan pengingat, mis. "10 mnt" atau "1 jam".
String reminderLeadLabel(int minutes) => minutes >= 60 && minutes % 60 == 0 ? '${minutes ~/ 60} jam' : '$minutes mnt';

/// Pengingat agenda tertaut yang berlaku hari ini untuk [activity], atau null.
AgendaItem? activeReminderToday(AgendaProvider agenda, Activity activity) {
  final item = agenda.reminderFor(activity.id);
  if (item == null || item.reminderMinutes == null) return null;
  final now = AppTime.now();
  final today = DateTime(now.year, now.month, now.day);
  if (!item.occursOn(today) || agenda.stateOn(item, today) != null) return null;
  return item;
}

class _ActivityHoldSheet extends StatefulWidget {
  final Activity activity;
  final String? cancelBlocked;

  const _ActivityHoldSheet({required this.activity, required this.cancelBlocked});

  @override
  State<_ActivityHoldSheet> createState() => _ActivityHoldSheetState();
}

class _ActivityHoldSheetState extends State<_ActivityHoldSheet> {
  static const presets = [5, 10, 15, 30, 60];
  static const maxMinutes = 720;
  static const dayNames = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  bool _editing = false;
  late int _minutes;
  late Set<int> _days;
  bool _custom = false;
  final _customText = TextEditingController();

  AgendaItem? get _existing => context.read<AgendaProvider>().reminderFor(widget.activity.id);

  @override
  void initState() {
    super.initState();
    final existing = _existing;
    _minutes = existing?.reminderMinutes ?? ScheduleProvider.reminderMinutesBefore;
    _days = existing != null && existing.repeat == AgendaRepeat.weekly ? existing.repeatDays.toSet() : <int>{};
    _custom = !presets.contains(_minutes);
    if (_custom) _customText.text = '$_minutes';
  }

  @override
  void dispose() {
    _customText.dispose();
    super.dispose();
  }

  /// Pengingat sekali yang waktunya hari ini sudah lewat tidak akan berbunyi.
  bool get _alreadyPassed {
    if (_days.isNotEmpty) return false;
    final now = AppTime.now();
    final nowMinutes = now.hour * 60 + now.minute;
    return widget.activity.startMinutes - _minutes <= nowMinutes;
  }

  bool get _minutesValid => _minutes >= 1 && _minutes <= maxMinutes;

  String get _repeatText {
    if (_days.isEmpty) return 'Sekali, hari ini saja.';
    if (_days.length == 7) return 'Tiap hari.';
    return 'Tiap ${(_days.toList()..sort()).map((d) => dayNames[d - 1]).join(', ')}.';
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final agenda = context.read<AgendaProvider>();
    await agenda.setActivityReminder(widget.activity, minutesBefore: _minutes, days: _days);
    navigator.pop();
    messenger.showSnackBar(SnackBar(
      content: Text('Pengingat ${reminderLeadLabel(_minutes)} sebelum ${widget.activity.title} disimpan dan masuk Agenda.'),
    ));
  }

  Future<void> _remove() async {
    final navigator = Navigator.of(context);
    await context.read<AgendaProvider>().removeActivityReminder(widget.activity.id);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: _editing ? _reminderForm(context) : _menu(context),
        ),
      ],
    );
  }

  Widget _menu(BuildContext context) {
    final a = widget.activity;
    final agenda = context.watch<AgendaProvider>();
    final existing = agenda.reminderFor(a.id);
    final blocked = widget.cancelBlocked;
    return Column(
      key: const ValueKey('menu'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetTitle(a.title, subtitle: '${a.startTime}–${a.endTime} · ${a.category}'),
        const SizedBox(height: 16),
        ChoiceRow(
          label: 'Batalkan',
          sub: blocked ?? 'Catat alasan kegiatan ini batal hari ini',
          icon: LucideIcons.circleX,
          onTap: blocked == null ? () => Navigator.of(context).pop(ActivityHoldResult.cancel) : null,
        ),
        const SizedBox(height: 9),
        ChoiceRow(
          label: 'Ingatkan',
          sub: existing?.reminderMinutes == null
              ? 'Pengingat sebelum mulai, otomatis masuk Agenda'
              : '${reminderLeadLabel(existing!.reminderMinutes!)} sebelum · ${existing.repeat == AgendaRepeat.none ? 'Sekali' : existing.repeatLabel}',
          icon: LucideIcons.bellRing,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _editing = true);
          },
        ),
      ],
    );
  }

  Widget _reminderForm(BuildContext context) {
    final c = AppColors.of(context);
    final schedule = context.watch<ScheduleProvider>();
    final agendaOn = schedule.notificationKinds[NotificationKind.agenda] ?? NotificationKind.agenda.defaultOn;
    final notifOff = !schedule.notificationsEnabled || !agendaOn;
    final existing = context.watch<AgendaProvider>().reminderFor(widget.activity.id);
    final canSave = _minutesValid && !_alreadyPassed;

    return Column(
      key: const ValueKey('form'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetTitle('Ingatkan', subtitle: '${widget.activity.title} · mulai ${widget.activity.startTime}'),
        const SizedBox(height: 16),
        if (notifOff) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            decoration: BoxDecoration(color: c.orangeChipBg, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    !schedule.notificationsEnabled
                        ? 'Notifikasi sedang mati. Pengingat tetap tersimpan, tapi baru berbunyi setelah dinyalakan.'
                        : 'Notifikasi agenda sedang mati. Pengingat tetap tersimpan, tapi baru berbunyi setelah dinyalakan.',
                    style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 12, fontWeight: FontWeight.w700, color: c.orangeChipInk, height: 1.35),
                  ),
                ),
                TextButton(
                  onPressed: () => NotificationSettingsScreen.toggle(context, () async {
                    if (!schedule.notificationsEnabled && !await schedule.setNotificationsEnabled(true)) return false;
                    final agendaNow = schedule.notificationKinds[NotificationKind.agenda] ?? true;
                    return agendaNow || await schedule.toggleNotification(NotificationKind.agenda);
                  }),
                  child: Text('Nyalakan', style: TextStyle(fontWeight: FontWeight.w800, color: c.orangeChipInk)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        const SheetLabel('BERAPA MENIT SEBELUMNYA'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in presets)
              SheetChip(
                label: reminderLeadLabel(m),
                selected: !_custom && _minutes == m,
                onTap: () => setState(() {
                  _custom = false;
                  _minutes = m;
                }),
              ),
            SheetChip(
              label: 'Lainnya',
              selected: _custom,
              onTap: () => setState(() {
                _custom = true;
                _minutes = int.tryParse(_customText.text) ?? _minutes;
                if (_customText.text.isEmpty) _customText.text = '$_minutes';
              }),
            ),
          ],
        ),
        if (_custom) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _customText,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink),
            decoration: sheetInputDecoration(c, '1–$maxMinutes', suffix: 'menit sebelum'),
            onChanged: (v) => setState(() => _minutes = int.tryParse(v) ?? 0),
          ),
        ],
        const SizedBox(height: 18),
        const SheetLabel('ULANGI DI HARI'),
        Row(
          children: [
            for (var d = 1; d <= 7; d++) ...[
              if (d > 1) const SizedBox(width: 6),
              Expanded(
                child: SheetChip(
                  label: dayNames[d - 1],
                  compact: true,
                  selected: _days.contains(d),
                  onTap: () => setState(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _alreadyPassed
              ? 'Waktu pengingat hari ini sudah lewat. Pilih hari supaya pengingatnya berulang.'
              : '$_repeatText Tanpa hari yang dipilih, pengingat hanya untuk hari ini.',
          style: TextStyle(
            fontFamily: AppFonts.subtitle,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: _alreadyPassed ? c.orangeChipInk : c.inkMuted,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 20),
        SheetPrimaryButton(
          label: existing == null ? 'Simpan pengingat' : 'Perbarui pengingat',
          disabledLabel: _minutesValid ? 'Waktunya sudah lewat' : 'Isi 1–$maxMinutes menit',
          onTap: canSave ? _save : null,
        ),
        if (existing != null) ...[
          const SizedBox(height: 10),
          SheetSecondaryButton(label: 'Hapus pengingat', destructive: true, onTap: _remove),
        ],
      ],
    );
  }
}
