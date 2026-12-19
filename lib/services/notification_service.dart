import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/activity.dart';
import '../utils/app_time.dart';

/// Pengingat agenda yang sudah dihitung ke instan UTC.
class AgendaReminder {
  final String title;
  final String body;
  final DateTime at;

  const AgendaReminder({required this.title, required this.body, required this.at});
}

/// Notifikasi lokal terjadwal: pengingat tiap kegiatan, ringkasan pagi,
/// ringkasan malam, pengingat agenda, dan pengingat jatuh tempo tagihan.
///
/// Penjadwalan dilakukan dalam UTC. Jam jadwal dihitung pada zona waktu pilihan
/// pengguna lalu dikonversi ke instan UTC, sehingga pengingat tetap jatuh pada
/// jam yang benar meskipun zona waktu perangkat berbeda.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Menjadi false bila sisi native plugin tidak tersedia — misalnya setelah
  /// hot restart yang menambahkan plugin tanpa build ulang. Notifikasi adalah
  /// fitur sampingan, jadi kegagalannya tidak boleh menjatuhkan aplikasi.
  bool _available = true;

  static const _channelId = 'jadwal_harian';
  static const _channelName = 'GroU';
  static const _channelDescription = 'Pengingat kegiatan dan ringkasan harian';

  /// Di Android 8+ nada sebuah saluran tidak bisa diubah setelah dibuat,
  /// jadi tiap nada dering pilihan mendapat saluran sendiri.
  static const _soundChannelPrefix = 'grou_sound_';

  /// Rentang id agar tiap jenis notifikasi tidak saling menimpa.
  static const _activityIdBase = 1000;
  static const _morningId = 10;
  static const _nightId = 11;
  static const _agendaIdBase = 100000;
  static const _billIdBase = 200000;
  static const _spendingAlertId = 20;

  /// Alarm presis dipakai selama sistem mengizinkan. Pengingat "10 menit
  /// sebelum mulai" kehilangan gunanya kalau digeser Doze berjam-jam, jadi
  /// mode inexact hanya dipakai sebagai cadangan.
  bool _exactAlarms = true;

  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  /// False bila plugin gagal disiapkan; dipakai UI untuk memberi pesan yang tepat.
  bool get isAvailable => _available;

  Future<void> init() async {
    if (_ready || !_available || !isSupported) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } on MissingPluginException catch (e) {
      _available = false;
      debugPrint(
        'Notifikasi dimatikan: sisi native plugin belum terpasang. '
        'Hentikan aplikasi lalu jalankan ulang (bukan hot restart). $e',
      );
    } catch (e) {
      _available = false;
      debugPrint('Notifikasi dimatikan: gagal inisialisasi. $e');
    }
  }

  /// Meminta izin notifikasi ke sistem. Di Android 13+ ini memunculkan dialog
  /// POST_NOTIFICATIONS; di versi lama izinnya sudah melekat saat pemasangan.
  Future<bool> requestPermission() async {
    if (!isSupported) return false;
    await init();
    if (!_ready) return false;
    if (Platform.isAndroid) {
      final android =
          _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission() ?? false;
      // Alarm persis dibutuhkan agar pengingat jatuh tepat pada menitnya.
      await android?.requestExactAlarmsPermission();
      return granted;
    }
    final ios =
        _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
  }

  Future<bool> hasPermission() async {
    if (!isSupported) return false;
    await init();
    if (!_ready) return false;
    if (!Platform.isAndroid) return true;
    final android =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.areNotificationsEnabled() ?? false;
  }

  // Dua sumber jadwal disimpan terpisah, tapi selalu dijadwalkan ulang
  // bersama: menjadwal ulang berarti membatalkan semua, jadi menjadwalkan satu
  // sumber saja akan menghapus pengingat sumber lainnya.
  _ActivityReminders? _activityConfig;

  /// Sakelar utama dan sakelar agenda dari Pengaturan; ikut dikirim lewat
  /// [reschedule].
  bool _enabled = true;
  bool _agendaEnabled = true;
  bool _billsEnabled = true;
  List<AgendaReminder> _agendaReminders = const [];
  List<AgendaReminder> _billReminders = const [];
  Future<void> _pending = Future.value();

  /// Uri nada dering pilihan; null berarti nada bawaan perangkat.
  String? _soundUri;

  /// Mengganti nada dering lalu menjadwal ulang semua notifikasi, supaya
  /// yang sudah terjadwal ikut berbunyi dengan nada baru.
  Future<void> setSound(String? uri) {
    if (uri == _soundUri) return Future.value();
    _soundUri = uri;
    return _rescheduleAll();
  }

  /// Id saluran Android untuk [soundUri]; nada bawaan memakai saluran lama.
  @visibleForTesting
  static String channelIdFor(String? soundUri) {
    if (soundUri == null) return _channelId;
    // FNV-1a 32-bit: pendek dan stabil antar-sesi.
    var hash = 0x811c9dc5;
    for (final unit in soundUri.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return '$_soundChannelPrefix${hash.toRadixString(16).padLeft(8, '0')}';
  }

  /// Menghapus saluran nada lama supaya tidak menumpuk di pengaturan sistem.
  Future<void> _pruneSoundChannels() async {
    if (!Platform.isAndroid) return;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    try {
      final current = channelIdFor(_soundUri);
      for (final channel in await android.getNotificationChannels() ?? const <AndroidNotificationChannel>[]) {
        if (channel.id.startsWith(_soundChannelPrefix) && channel.id != current) {
          await android.deleteNotificationChannel(channel.id);
        }
      }
    } catch (e) {
      debugPrint('Gagal merapikan saluran notifikasi: $e');
    }
  }

  /// Menjadwal ulang pengingat kegiatan sesuai template hari ini dan
  /// preferensi. Dipanggil setiap kali template, zona waktu, atau toggle berubah.
  Future<void> reschedule({
    required bool enabled,
    required bool agenda,
    bool bills = true,
    required List<Activity> activities,
    String? morningBody,
    bool todayOnly = false,
    required bool eachActivity,
    required bool morningSummary,
    required bool nightSummary,
    required int minutesBefore,
  }) {
    _enabled = enabled;
    _agendaEnabled = agenda;
    _billsEnabled = bills;
    _activityConfig = _ActivityReminders(activities, eachActivity, morningSummary, nightSummary, minutesBefore, morningBody: morningBody, todayOnly: todayOnly);
    return _rescheduleAll();
  }

  /// Mengganti seluruh pengingat agenda. Dipanggil setiap kali agenda, status
  /// selesainya, atau zona waktu berubah.
  Future<void> setAgendaReminders(List<AgendaReminder> reminders) {
    _agendaReminders = reminders;
    return _rescheduleAll();
  }

  /// Mengganti seluruh pengingat jatuh tempo tagihan. Dipanggil setiap kali
  /// data keuangan dimuat ulang.
  Future<void> setBillReminders(List<AgendaReminder> reminders) {
    _billReminders = reminders;
    return _rescheduleAll();
  }

  // Panggilan berurutan, supaya dua penjadwalan ulang yang tumpang tindih tidak
  // saling membatalkan di tengah jalan. Di platform tanpa notifikasi (test,
  // desktop) antreannya dilewati sama sekali.
  Future<void> _rescheduleAll() {
    if (!isSupported) return Future.value();
    return _pending = _pending.then((_) => _scheduleEverything()).catchError((Object e) {
      debugPrint('Gagal menjadwalkan notifikasi: $e');
    });
  }

  Future<void> _scheduleEverything() async {
    await init();
    if (!_ready) return;
    _exactAlarms = true;
    await _plugin.cancelAll();
    await _pruneSoundChannels();
    if (!_enabled) return;

    final nowUtc = DateTime.now().toUtc();
    for (final (i, r) in _agendaEnabled ? _agendaReminders.indexed : const <(int, AgendaReminder)>[]) {
      if (!r.at.isAfter(nowUtc)) continue;
      await _schedule(
        id: _agendaIdBase + i,
        title: r.title,
        body: r.body,
        at: tz.TZDateTime.from(r.at, tz.UTC),
        repeatDaily: false,
      );
    }

    for (final (i, r) in _billsEnabled ? _billReminders.indexed : const <(int, AgendaReminder)>[]) {
      if (!r.at.isAfter(nowUtc)) continue;
      await _schedule(
        id: _billIdBase + i,
        title: r.title,
        body: r.body,
        at: tz.TZDateTime.from(r.at, tz.UTC),
        repeatDaily: false,
      );
    }

    final config = _activityConfig;
    if (config == null) return;
    final _ActivityReminders(:activities, :eachActivity, :morningSummary, :nightSummary, :minutesBefore, :morningBody, :todayOnly) = config;

    if (eachActivity) {
      for (final a in activities) {
        final at = a.startMinutes - minutesBefore;
        final id = _activityIdBase + a.id;
        final body = 'Mulai ${a.startTime} · $minutesBefore menit lagi';
        if (todayOnly) {
          // Hari ini atau besok punya pengecualian (libur/template khusus):
          // pengingat hanya untuk sisa hari ini, tidak berulang. Jadwal besok
          // disusun ulang saat aplikasi dibuka.
          final instant = _nextInstantUtc(at % (24 * 60));
          if (_isTodayInAppZone(instant, at)) {
            await _schedule(id: id, title: a.title, body: body, at: instant, repeatDaily: false);
          }
        } else {
          await _scheduleDaily(id: id, title: a.title, body: body, minutesOfDay: at);
        }
      }
    }

    if (morningSummary) {
      final body = morningBody ??
          (activities.isEmpty
              ? 'Belum ada kegiatan untuk hari ini.'
              : '${activities.length} kegiatan hari ini, mulai ${activities.first.startTime}.');
      if (todayOnly) {
        // Isinya hanya benar untuk satu pagi; pagi berikutnya disusun ulang.
        await _schedule(id: _morningId, title: 'Ringkasan pagi', body: body, at: _nextInstantUtc(6 * 60), repeatDaily: false);
      } else {
        await _scheduleDaily(id: _morningId, title: 'Ringkasan pagi', body: body, minutesOfDay: 6 * 60);
      }
    }

    if (nightSummary) {
      await _scheduleDaily(
        id: _nightId,
        title: 'Ringkasan malam',
        body: 'Cek rekap hari ini dan catat kegiatan yang batal.',
        minutesOfDay: 21 * 60 + 30,
      );
    }
  }

  /// Peringatan pengeluaran, tampil seketika.
  Future<void> showSpendingAlert(String title, String body) async {
    if (!isSupported) return;
    await init();
    if (!_ready) return;
    try {
      await _plugin.show(_spendingAlertId, title, body, _details);
    } catch (e) {
      debugPrint('Gagal menampilkan peringatan pengeluaran: $e');
    }
  }

  Future<void> cancelAll() async {
    if (!isSupported) return;
    await init();
    if (!_ready) return;
    await _plugin.cancelAll();
  }

  NotificationDetails get _details {
    final sound = _soundUri;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelIdFor(sound),
        sound == null ? _channelName : '$_channelName · nada pilihan',
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        sound: sound == null ? null : UriAndroidNotificationSound(sound),
        // Isi notifikasi (nama kegiatan/agenda, nominal pengeluaran) tidak
        // ditampilkan di layar kunci yang aman; yang terlihat hanya nama
        // aplikasi sampai HP dibuka.
        visibility: NotificationVisibility.private,
      ),
      iOS: const DarwinNotificationDetails(),
    );
  }

  Future<void> _scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int minutesOfDay,
  }) async {
    await _schedule(
      id: id,
      title: title,
      body: body,
      at: _nextInstantUtc(minutesOfDay % (24 * 60)),
      repeatDaily: true,
    );
  }

  /// Menjadwalkan satu notifikasi. Bila sistem menolak alarm presis, sisanya
  /// dijadwalkan dengan mode inexact alih-alih gagal seluruhnya.
  Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime at,
    required bool repeatDaily,
  }) async {
    Future<void> attempt(AndroidScheduleMode mode) => _plugin.zonedSchedule(
          id,
          title,
          body,
          at,
          _details,
          androidScheduleMode: mode,
          matchDateTimeComponents: repeatDaily ? DateTimeComponents.time : null,
        );

    if (!_exactAlarms) {
      await attempt(AndroidScheduleMode.inexactAllowWhileIdle);
      return;
    }
    try {
      await attempt(AndroidScheduleMode.exactAllowWhileIdle);
    } on PlatformException catch (e) {
      if (e.code != 'exact_alarms_not_permitted') rethrow;
      _exactAlarms = false;
      debugPrint('Alarm presis tidak diizinkan; beralih ke mode inexact.');
      await attempt(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }

  /// [instant] jatuh pada tanggal hari ini menurut zona aplikasi; menit
  /// negatif (pengingat sebelum tengah malam untuk kegiatan 00.05) dianggap
  /// milik kemarin, jadi tidak dijadwalkan.
  bool _isTodayInAppZone(tz.TZDateTime instant, int minutes) {
    if (minutes < 0) return false;
    final local = instant.toUtc().add(AppTime.zone.offset);
    final now = AppTime.now();
    return local.year == now.year && local.month == now.month && local.day == now.day;
  }

  /// Instan UTC berikutnya untuk [minutesOfDay] pada zona waktu aplikasi.
  tz.TZDateTime _nextInstantUtc(int minutesOfDay) {
    final offset = AppTime.zone.offset;
    final nowLocalZone = AppTime.now();
    var target = DateTime.utc(
      nowLocalZone.year,
      nowLocalZone.month,
      nowLocalZone.day,
      minutesOfDay ~/ 60,
      minutesOfDay % 60,
    ).subtract(offset);
    final nowUtc = DateTime.now().toUtc();
    if (!target.isAfter(nowUtc)) target = target.add(const Duration(days: 1));
    return tz.TZDateTime.from(target, tz.UTC);
  }
}

class _ActivityReminders {
  final List<Activity> activities;
  final bool eachActivity;
  final bool morningSummary;
  final bool nightSummary;
  final int minutesBefore;

  /// Isi ringkasan pagi berikutnya; null memakai [activities].
  final String? morningBody;

  /// Pengingat kegiatan hanya untuk sisa hari ini, tidak berulang harian.
  final bool todayOnly;

  const _ActivityReminders(this.activities, this.eachActivity, this.morningSummary, this.nightSummary, this.minutesBefore,
      {this.morningBody, this.todayOnly = false});
}
