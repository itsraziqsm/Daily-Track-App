import 'dart:async';

import 'package:flutter/material.dart' show ChangeNotifier;

import '../theme/app_themes.dart';
import '../db/database_helper.dart';
import '../models/activity.dart';
import '../models/daily_log.dart';
import '../models/day_override.dart';
import '../models/notification_prefs.dart';
import '../models/template.dart';
import '../services/notification_service.dart';
import '../utils/app_time.dart';

class ScheduleProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  final NotificationService _notifications = NotificationService.instance;

  /// Kegiatan yang dicentang lebih dari [toleranceMinutes] setelah rentang
  /// waktunya usai dihitung terlambat. Bisa diubah di Pengaturan.
  static const int defaultToleranceMinutes = 35;
  static const toleranceOptions = [0, 10, 15, 20, 30, 35, 45, 60, 90, 120];

  /// Pengingat kegiatan muncul sekian menit sebelum jam mulai.
  static const int reminderMinutesBefore = 10;

  static const _timeZoneKey = 'timeZone';
  static const _themeKey = 'theme';
  static const _legacyThemeModeKey = 'themeMode';
  static const _toleranceKey = 'toleranceMinutes';

  /// Jendela kegiatan aktif bergeser mengikuti jam, jadi tampilan perlu
  /// menyegarkan diri tanpa interaksi pengguna.
  Timer? _ticker;

  /// [themeId] dibaca sebelum aplikasi digambar (lihat [readThemeId]),
  /// supaya layar pertama tidak berkedip dari satu tema ke tema lain.
  ScheduleProvider({String themeId = AppThemes.system}) : _themeId = AppThemes.normalize(themeId) {
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) => notifyListeners());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  List<Template> _templates = [];
  Map<int, int> _dayAssignments = {};
  Map<int, DailyLog> _todayLogs = {};
  List<DailyLog> _allLogs = [];
  Map<int, Activity> _activityIndex = {};
  Map<String, DayOverride> _overrides = {};

  /// Sakelar utama notifikasi; mati berarti tidak ada notifikasi apa pun.
  bool notificationsEnabled = true;

  /// Jenis-jenis notifikasi, berlaku selama [notificationsEnabled] menyala.
  final Map<NotificationKind, bool> notificationKinds = {
    for (final k in NotificationKind.values) k: k.defaultOn,
  };
  bool notificationsAllowed = false;

  List<Template> get templates => _templates;
  Map<int, int> get dayAssignments => _dayAssignments;

  String get todayKey => AppTime.dateKey(AppTime.now());
  AppTimeZone get timeZone => AppTime.zone;

  /// Template yang berlaku hari ini: template khusus tanggal bila ada,
  /// selain itu menurut penugasan hari. Null pada hari libur.
  Template? get activeTemplate => templateForDate(AppTime.now());

  /// Pengecualian (libur/template lain) yang berlaku pada [day].
  DayOverride? overrideFor(DateTime day) => _overrides[AppTime.dateKey(day)];

  /// Semua pengecualian, urut tanggal.
  List<DayOverride> get dayOverrides => _overrides.values.toList()..sort((a, b) => a.date.compareTo(b.date));

  /// [day] ditandai libur: tidak ada kegiatan yang dihitung.
  bool isOffDay(DateTime day) => overrideFor(day)?.isOff ?? false;

  /// Hari ini libur.
  bool get isOffToday => isOffDay(AppTime.now());

  /// Template yang berlaku pada tanggal [day]; null bila libur.
  Template? templateForDate(DateTime day) {
    final o = overrideFor(day);
    if (o != null && o.isOff) return null;
    if (o != null && o.templateId != null) {
      for (final t in _templates) {
        if (t.id == o.templateId) return t;
      }
    }
    return templateForWeekday(day.weekday);
  }

  Template? templateForWeekday(int weekday) {
    if (_templates.isEmpty) return null;
    final id = _dayAssignments[weekday];
    for (final t in _templates) {
      if (t.id == id) return t;
    }
    return _templates.first;
  }

  /// Hari-hari yang memakai template tertentu.
  List<int> weekdaysUsing(int templateId) {
    final days = _dayAssignments.entries.where((e) => e.value == templateId).map((e) => e.key).toList();
    days.sort();
    return days;
  }

  List<Activity> get activities => activeTemplate?.activities ?? const [];

  Map<int, DailyLog> get todayLogs => _todayLogs;
  List<DailyLog> get allLogs => _allLogs;
  List<DailyLog> get cancelledLogs =>
      _allLogs.where((l) => l.status == LogStatus.cancelled).toList();

  // Hanya log kegiatan yang aktif hari ini: saat libur atau ganti template,
  // log lama milik kegiatan lain tidak ikut terhitung.
  Iterable<DailyLog> get _activeTodayLogs {
    final ids = {for (final a in activities) a.id};
    return _todayLogs.values.where((l) => ids.contains(l.activityId));
  }

  int get doneCount =>
      _activeTodayLogs.where((l) => l.status != LogStatus.cancelled).length;
  int get lateCount =>
      _activeTodayLogs.where((l) => l.status == LogStatus.late).length;
  int get onTimeCount =>
      _activeTodayLogs.where((l) => l.status == LogStatus.done).length;
  int get totalCount => activities.length;

  Future<void> load() async {
    AppTime.zone = AppTimeZoneInfo.fromName(await _db.getSetting(_timeZoneKey));
    _toleranceMinutes = int.tryParse(await _db.getSetting(_toleranceKey) ?? '') ?? defaultToleranceMinutes;
    notificationsEnabled = NotificationPrefs.read(await _db.getSetting(NotificationPrefs.enabledKey), true);
    for (final k in NotificationKind.values) {
      notificationKinds[k] = NotificationPrefs.read(await _db.getSetting(NotificationPrefs.keyOf(k)), k.defaultOn);
    }
    _templates = await _db.allTemplates();
    _dayAssignments = await _db.dayAssignments();
    _overrides = {for (final o in await _db.dayOverrides()) o.date: o};
    _activityIndex = {
      for (final t in _templates)
        for (final a in t.activities) a.id: a,
    };
    final logs = await _db.logsForDate(todayKey);
    _todayLogs = {for (final l in logs) l.activityId: l};
    _allLogs = await _db.allLogs();
    notificationsAllowed = await _notifications.hasPermission();
    notifyListeners();
    await _syncNotifications();
  }

  // ---- Zona waktu ----

  /// Mengganti zona waktu: tersimpan, lalu log hari ini dimuat ulang karena
  /// batas "hari ini" bisa ikut bergeser.
  Future<void> setTimeZone(AppTimeZone zone) async {
    if (zone == AppTime.zone) return;
    AppTime.zone = zone;
    await _db.setSetting(_timeZoneKey, zone.name);
    await load();
  }

  // ---- Toleransi terlambat ----

  int _toleranceMinutes = defaultToleranceMinutes;
  int get toleranceMinutes => _toleranceMinutes;

  /// Hanya memengaruhi centang berikutnya dan batas kunci; status yang sudah
  /// tercatat (selesai/terlambat) tidak dihitung ulang.
  Future<void> setToleranceMinutes(int minutes) async {
    if (minutes == _toleranceMinutes) return;
    _toleranceMinutes = minutes;
    notifyListeners();
    await _db.setSetting(_toleranceKey, '$minutes');
  }

  // ---- Tampilan ----

  /// Id tema terpilih ([AppThemes.all]), atau [AppThemes.system] untuk
  /// mengikuti perangkat (Sol saat terang, Luna saat gelap).
  String _themeId;
  String get themeId => _themeId;

  static Future<String> readThemeId() async {
    final db = DatabaseHelper.instance;
    final saved = await db.getSetting(_themeKey);
    if (saved != null) return AppThemes.normalize(saved);
    // Pilihan terang/gelap dari versi sebelumnya menjadi Sol/Luna.
    return AppThemes.fromLegacyMode(await db.getSetting(_legacyThemeModeKey));
  }

  Future<void> setTheme(String id) async {
    id = AppThemes.normalize(id);
    if (id == _themeId) return;
    _themeId = id;
    notifyListeners();
    await _db.setSetting(_themeKey, id);
  }

  // ---- Template ----

  Future<void> saveTemplate({int? id, required String name, required List<Activity> activities}) async {
    final sorted = [...activities]..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    if (id == null) {
      await _db.createTemplate(name, sorted);
    } else {
      await _db.updateTemplate(id, name, sorted);
    }
    await load();
  }

  Future<void> deleteTemplate(int templateId) async {
    if (_templates.length <= 1) return;
    final fallback = _templates.firstWhere((t) => t.id != templateId);
    await _db.deleteTemplate(templateId, fallback.id);
    await load();
  }

  Future<void> assignDay(int weekday, int templateId) async {
    await _db.assignDay(weekday, templateId);
    await load();
  }

  // ---- Hari libur & pengecualian ----

  /// Paling banyak sekian hari dalam satu kali simpan.
  static const maxOverrideDays = 62;

  /// Menandai rentang [from]–[to] (inklusif) sebagai libur, atau memakai
  /// [templateId] khusus tanggal-tanggal itu. Menimpa pengecualian lama di
  /// tanggal yang sama. Log yang sudah tercatat tidak dihapus.
  Future<void> setDayOverride({
    required DateTime from,
    required DateTime to,
    required DayOverrideKind kind,
    int? templateId,
    String? note,
  }) async {
    final start = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day);
    final trimmed = note?.trim();
    final rows = <DayOverride>[
      for (var d = start; !d.isAfter(end) && d.difference(start).inDays < maxOverrideDays; d = DateTime(d.year, d.month, d.day + 1))
        DayOverride(
          date: AppTime.dateKey(d),
          kind: kind,
          templateId: kind == DayOverrideKind.template ? templateId : null,
          note: trimmed == null || trimmed.isEmpty ? null : trimmed,
        ),
    ];
    await _db.saveDayOverrides(rows);
    await load();
  }

  /// Menghapus pengecualian pada tanggal-tanggal [dates] ("yyyy-MM-dd").
  Future<void> clearDayOverrides(List<String> dates) async {
    await _db.deleteDayOverrides(dates);
    await load();
  }

  // ---- Notifikasi ----

  /// Saat menyalakan, izin sistem diminta lebih dulu; kalau ditolak,
  /// sakelarnya tidak jadi menyala.
  Future<bool> _ensurePermission() async {
    final granted = await _notifications.requestPermission();
    notificationsAllowed = granted;
    if (!granted) notifyListeners();
    return granted;
  }

  /// Sakelar utama notifikasi.
  Future<bool> setNotificationsEnabled(bool on) async {
    if (on && !await _ensurePermission()) return false;
    notificationsEnabled = on;
    await _db.setSetting(NotificationPrefs.enabledKey, '$on');
    notifyListeners();
    await _syncNotifications();
    return true;
  }

  /// Menyalakan/mematikan satu jenis notifikasi.
  Future<bool> toggleNotification(NotificationKind kind) async {
    final turningOn = !(notificationKinds[kind] ?? false);
    if (turningOn && notificationsEnabled && !await _ensurePermission()) return false;
    notificationKinds[kind] = turningOn;
    await _db.setSetting(NotificationPrefs.keyOf(kind), '$turningOn');
    notifyListeners();
    await _syncNotifications();
    return true;
  }

  Future<void> _syncNotifications() async {
    await _notifications.reschedule(
      enabled: notificationsEnabled,
      agenda: notificationKinds[NotificationKind.agenda] ?? true,
      bills: notificationKinds[NotificationKind.bill] ?? true,
      activities: activities,
      morningBody: _nextMorningBody,
      todayOnly: _tomorrowDiffers,
      eachActivity: notificationKinds[NotificationKind.each] ?? false,
      morningSummary: notificationKinds[NotificationKind.morning] ?? false,
      nightSummary: notificationKinds[NotificationKind.night] ?? false,
      minutesBefore: reminderMinutesBefore,
    );
    notificationsAllowed = await _notifications.hasPermission();
    notifyListeners();
  }

  /// Besok memakai jadwal lain karena pengecualian (libur atau template
  /// khusus), jadi pengingat kegiatan hari ini tidak boleh berulang besok.
  bool get _tomorrowDiffers {
    final now = AppTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return overrideFor(tomorrow) != null || overrideFor(now) != null;
  }

  /// Isi ringkasan pagi (06.00) berikutnya: pagi ini bila belum lewat,
  /// selain itu besok.
  String get _nextMorningBody {
    final now = AppTime.now();
    final day = DateTime(now.year, now.month, now.day + (AppTime.minutesOfDay() < 6 * 60 ? 0 : 1));
    final o = overrideFor(day);
    if (o != null && o.isOff) return o.note == null ? 'Hari ini libur. Selamat beristirahat.' : 'Hari ini libur · ${o.note}. Selamat beristirahat.';
    final acts = templateForDate(day)?.activities ?? const <Activity>[];
    if (acts.isEmpty) return 'Belum ada kegiatan untuk hari ini.';
    return '${acts.length} kegiatan hari ini, mulai ${acts.first.startTime}.';
  }

  // ---- Status kegiatan ----

  /// Kegiatan sedang berlangsung: jam sekarang (menurut zona aktif) berada di
  /// dalam rentang mulai–selesai. Hanya kegiatan inilah yang menampilkan aksi.
  bool isRunning(Activity activity) {
    final now = AppTime.minutesOfDay();
    final start = activity.startMinutes;
    final end = activity.endMinutes;
    if (end > start) return now >= start && now < end;
    // Rentang melewati tengah malam, mis. Tidur 22.00–04.30.
    return now >= start || now < end;
  }

  /// Menit berlalu sejak rentang kegiatan usai. Negatif berarti rentangnya
  /// belum selesai (atau belum dimulai) hari ini.
  int minutesSinceEnd(Activity activity) => AppTime.minutesOfDay() - activity.endMinutes;

  /// Rentang kegiatan sudah usai lebih dari jendela toleransi. Kegiatan yang
  /// masih berlangsung tidak pernah termasuk — ini sekaligus menjaga kegiatan
  /// lintas tengah malam, yang jam usainya secara angka berada di belakang jam
  /// sekarang.
  bool isPastGrace(Activity activity) =>
      !isRunning(activity) && minutesSinceEnd(activity) > toleranceMinutes;

  /// Kegiatan yang jam mulainya belum tiba. Belum bisa ditandai selesai —
  /// tapi masih boleh dibatalkan lebih awal.
  bool isUpcoming(Activity activity) {
    if (isRunning(activity)) return false;
    // Rentang lintas tengah malam yang tidak sedang berjalan berarti instansnya
    // sudah usai pagi tadi, jadi tidak pernah dianggap "belum dimulai".
    if (activity.endMinutes <= activity.startMinutes) return false;
    return AppTime.minutesOfDay() < activity.startMinutes;
  }

  /// Catatan yang sudah final dan tidak bisa diubah lagi: sudah lewat masa
  /// toleransi, atau berstatus terlambat. Tanpa aturan kedua, mencabut centang
  /// lalu menandai ulang akan menghapus keterlambatannya.
  bool isLocked(Activity activity) {
    final log = _todayLogs[activity.id];
    if (log == null) return false;
    return log.status == LogStatus.late || isPastGrace(activity);
  }

  /// Tandai kegiatan: otomatis "selesai" atau "terlambat" berdasarkan jendela toleransi.
  Future<void> toggle(Activity activity) async {
    if (isLocked(activity) || isUpcoming(activity)) return;
    final existing = _todayLogs[activity.id];
    if (existing != null) {
      await _db.deleteLogForActivityOnDate(activity.id, todayKey);
      _todayLogs.remove(activity.id);
      _allLogs.removeWhere((l) => l.activityId == activity.id && l.date == todayKey);
      notifyListeners();
      return;
    }
    final log = DailyLog(
      activityId: activity.id,
      date: todayKey,
      status: isPastGrace(activity) ? LogStatus.late : LogStatus.done,
      timestamp: AppTime.now(),
    );
    await _db.upsertLog(log);
    _todayLogs[activity.id] = log;
    _allLogs.insert(0, log);
    notifyListeners();
  }

  Future<void> markCancelled(Activity activity, String reason) async {
    if (isLocked(activity)) return;
    final log = DailyLog(
      activityId: activity.id,
      date: todayKey,
      status: LogStatus.cancelled,
      reason: reason,
      timestamp: AppTime.now(),
    );
    await _db.upsertLog(log);
    _todayLogs[activity.id] = log;
    _allLogs.insert(0, log);
    notifyListeners();
  }

  /// Mencari kegiatan lintas template — log lama tetap bisa ditampilkan
  /// meskipun templatenya sudah diganti.
  Activity? activityById(int id) => _activityIndex[id];

  // ---- Statistik & kalender ----

  Map<String, List<DailyLog>> get logsByDate {
    final map = <String, List<DailyLog>>{};
    for (final l in _allLogs) {
      map.putIfAbsent(l.date, () => []).add(l);
    }
    return map;
  }

  /// Hari "sempurna": semua kegiatan tercatat pada hari itu selesai tepat waktu (tanpa terlambat/batal).
  bool _isPerfectDay(List<DailyLog> logs, int expected) {
    if (logs.isEmpty || expected == 0) return false;
    return logs.every((l) => l.status == LogStatus.done) && logs.length >= expected;
  }

  int _expectedCountFor(DateTime day) => templateForDate(day)?.activities.length ?? 0;

  /// Hari sebelum [day]. Memakai komponen tanggal supaya tidak tergeser jam.
  static DateTime _prev(DateTime day) => DateTime(day.year, day.month, day.day - 1);

  /// Jumlah hari sempurna berturut-turut, dihitung mundur dari kemarin. Hari
  /// libur dilewati: tidak menambah streak, tapi juga tidak memutusnya.
  int get perfectStreak {
    final byDate = logsByDate;
    var streak = 0;
    final now = AppTime.now();
    var day = _prev(DateTime(now.year, now.month, now.day));
    var guard = 0;
    while (guard++ < 3660) {
      if (isOffDay(day)) {
        day = _prev(day);
        continue;
      }
      final logs = byDate[AppTime.dateKey(day)];
      if (logs == null || !_isPerfectDay(logs, _expectedCountFor(day))) break;
      streak++;
      day = _prev(day);
    }
    return streak;
  }

  /// Hari "lengkap" untuk target streak: semua kegiatan hari itu tercatat
  /// selesai — terlambat tetap dihitung — dan tidak ada yang dibatalkan.
  /// Lebih longgar dari hari sempurna di atas.
  bool isCompletedDay(DateTime day, [Map<String, List<DailyLog>>? byDate]) {
    final logs = (byDate ?? logsByDate)[AppTime.dateKey(day)];
    final expected = _expectedCountFor(day);
    if (logs == null || expected == 0) return false;
    return logs.every((l) => l.status != LogStatus.cancelled) && logs.length >= expected;
  }

  /// Hari lengkap berturut-turut sampai hari ini. Hari ini ikut dihitung bila
  /// sudah lengkap; bila belum, streak berakhir kemarin dan belum dianggap
  /// putus karena harinya masih berjalan.
  ///
  /// Hari libur dilewati: tidak menambah streak, tapi juga tidak memutusnya.
  int get completedStreak {
    final byDate = logsByDate;
    final now = AppTime.now();
    var day = DateTime(now.year, now.month, now.day);
    if (!isOffDay(day) && !isCompletedDay(day, byDate)) day = _prev(day);
    var streak = 0;
    var guard = 0;
    while (guard++ < 3660) {
      if (isOffDay(day)) {
        day = _prev(day);
        continue;
      }
      if (!isCompletedDay(day, byDate)) break;
      streak++;
      day = _prev(day);
    }
    return streak;
  }

  /// Streak hari lengkap terpanjang sepanjang riwayat log; hari libur
  /// dilewati tanpa memutus.
  int get bestCompletedStreak {
    final byDate = logsByDate;
    if (byDate.isEmpty) return 0;
    final first = DateTime.parse((byDate.keys.toList()..sort()).first);
    final now = AppTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var best = 0, run = 0;
    for (var day = first; !day.isAfter(today); day = DateTime(day.year, day.month, day.day + 1)) {
      if (isOffDay(day)) continue;
      run = isCompletedDay(day, byDate) ? run + 1 : 0;
      if (run > best) best = run;
    }
    return best;
  }

  /// Persentase kegiatan selesai (termasuk terlambat) untuk 7 hari terakhir
  /// termasuk hari ini. Hari libur bernilai 0 dan dilewati
  /// [weekDisciplinePct]; cek dengan [isOffDay].
  List<MapEntry<DateTime, double>> get last7DaysCompletion {
    final byDate = logsByDate;
    final out = <MapEntry<DateTime, double>>[];
    for (var i = 6; i >= 0; i--) {
      final now = AppTime.now();
      final day = DateTime(now.year, now.month, now.day - i);
      final logs = byDate[AppTime.dateKey(day)] ?? [];
      final expected = _expectedCountFor(day);
      final completed = logs.where((l) => l.status != LogStatus.cancelled).length;
      out.add(MapEntry(day, expected == 0 ? 0.0 : completed / expected));
    }
    return out;
  }

  /// Rata-rata 7 hari terakhir tanpa hari libur, supaya libur tidak
  /// menurunkan angkanya.
  double get weekDisciplinePct {
    final days = last7DaysCompletion.where((e) => !isOffDay(e.key)).toList();
    if (days.isEmpty) return 0;
    return days.fold<double>(0, (a, b) => a + b.value) / days.length;
  }

  String? get mostCancelledActivityTitle {
    final cancelled = cancelledLogs;
    if (cancelled.isEmpty) return null;
    final counts = <int, int>{};
    for (final l in cancelled) {
      counts[l.activityId] = (counts[l.activityId] ?? 0) + 1;
    }
    final topId = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    return activityById(topId)?.title;
  }

  List<MapEntry<String, int>> get reasonRanking {
    final counts = <String, int>{};
    for (final l in cancelledLogs) {
      final r = l.reason ?? 'Lainnya';
      counts[r] = (counts[r] ?? 0) + 1;
    }
    return counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  String? get mostCommonReason => reasonRanking.isEmpty ? null : reasonRanking.first.key;
}
