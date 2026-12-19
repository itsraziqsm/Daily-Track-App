import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Jembatan ke widget layar utama Android (lihat `GrouWidgetPlugin.kt`).
///
/// Aplikasi mengirim jadwal beberapa hari ke depan sebagai JSON lewat
/// [update]; sisi native menghitung sendiri kegiatan yang sedang/akan
/// berjalan dari jam perangkat, jadi widget tetap benar walau aplikasi tidak
/// dibuka seharian. Ketukan widget membuka aplikasi dengan sebuah aksi yang
/// diambil lewat [takeLaunchAction].
class GrouWidget {
  GrouWidget._();

  static const channel = MethodChannel('grou/widget');

  /// Aksi dari widget: buka tab Hari Ini.
  static const openToday = 'open_today';

  /// Aksi dari widget: catat pengeluaran.
  static const quickExpense = 'quick_expense';

  static bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Menyimpan data widget lalu menggambar ulang semua widget yang terpasang.
  static Future<void> update(String json) async {
    if (!_supported) return;
    try {
      await channel.invokeMethod<void>('update', {'data': json});
    } on MissingPluginException {
      // Build lama tanpa plugin ini: widget memang belum ada.
    } on PlatformException catch (e) {
      debugPrint('Widget gagal diperbarui: $e');
    }
  }

  /// Aksi yang membuka aplikasi dari widget, sekali ambil; null bila tidak
  /// ada.
  static Future<String?> takeLaunchAction() async {
    if (!_supported) return null;
    try {
      return await channel.invokeMethod<String>('takeLaunchAction');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Dipanggil setiap kali widget diketuk saat aplikasi sudah berjalan.
  /// Penangan sebaiknya memanggil [takeLaunchAction] untuk mengambil aksinya.
  static void setActionListener(VoidCallback? listener) {
    if (!_supported) return;
    channel.setMethodCallHandler(listener == null
        ? null
        : (call) async {
            if (call.method == 'actionAvailable') listener();
          });
  }
}
