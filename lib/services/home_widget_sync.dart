import 'dart:convert';

import 'package:grou_widget/grou_widget.dart';

import '../models/daily_log.dart';
import '../providers/schedule_provider.dart';
import '../theme/app_theme.dart';
import '../utils/app_time.dart';

/// Berapa hari jadwal yang dikirim ke widget, termasuk hari ini. Widget tetap
/// benar selama itu walau aplikasi tidak dibuka.
const widgetDays = 7;

/// Data widget layar utama: jadwal [widgetDays] hari mulai hari ini (status
/// hanya untuk hari ini), offset zona aplikasi, dan warna tema. Widget
/// mengikuti bingkai aplikasi: latar warna tinta, teks warna latar.
///
/// Bila seluruh aplikasi dikunci ([locked]), judul kegiatan tidak dikirim.
Map<String, Object?> buildWidgetPayload({
  required ScheduleProvider schedule,
  required AppColors colors,
  required bool locked,
}) {
  final now = AppTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return {
    'v': 1,
    'tz': AppTime.zone.offset.inMinutes,
    'locked': locked,
    'colors': {
      'bg': colors.ink.toARGB32(),
      'fg': colors.bg.toARGB32(),
      'accent': colors.orange.toARGB32(),
      'onAccent': colors.onOrange.toARGB32(),
    },
    'days': [
      for (var i = 0; i < widgetDays; i++)
        () {
          final day = DateTime(today.year, today.month, today.day + i);
          final o = schedule.overrideFor(day);
          final off = o?.isOff ?? false;
          final acts = locked || off ? const [] : (schedule.templateForDate(day)?.activities ?? const []);
          return {
            'date': AppTime.dateKey(day),
            'off': off,
            'note': locked ? null : o?.note,
            'acts': [
              for (final a in acts)
                {
                  't': a.title,
                  's': a.startMinutes,
                  'e': a.endMinutes,
                  'st': i == 0 ? schedule.todayLogs[a.id]?.status.value : null,
                },
            ],
          };
        }(),
    ],
  };
}

/// Mengirim data widget hanya bila isinya berubah — penyedia jadwal memberi
/// tahu setiap 30 detik meski tidak ada yang berubah.
class HomeWidgetSync {
  HomeWidgetSync._();
  static final HomeWidgetSync instance = HomeWidgetSync._();

  String? _last;

  Future<void> sync({required ScheduleProvider schedule, required AppColors colors, required bool locked}) async {
    final json = jsonEncode(buildWidgetPayload(schedule: schedule, colors: colors, locked: locked));
    if (json == _last) return;
    _last = json;
    await GrouWidget.update(json);
  }
}
