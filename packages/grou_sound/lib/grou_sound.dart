import 'package:flutter/services.dart';

/// Nada yang dipilih atau diunggah: `uri` yang bisa dibaca sistem notifikasi
/// dan judul untuk ditampilkan.
typedef PickedSound = ({String uri, String title});

/// Jembatan ke sisi Android plugin (lihat `GrouSoundPlugin.kt`).
class GrouSound {
  GrouSound._();

  static const channel = MethodChannel('grou/sound');

  /// Pemilih nada dering bawaan sistem. Null bila dibatalkan.
  static Future<PickedSound?> pickSystem({String? current}) =>
      _pick('pickSystem', {'current': current});

  /// Memilih file audio lalu menyalinnya ke folder Notifications/GroU.
  /// Null bila dibatalkan; melempar [PlatformException] bila gagal.
  static Future<PickedSound?> pickFile() => _pick('pickFile', const {});

  /// Menghapus salinan yang dibuat [pickFile]. False bila berkasnya sudah
  /// tidak ada atau bukan milik aplikasi ini lagi.
  static Future<bool> delete(String uri) async =>
      await channel.invokeMethod<bool>('delete', {'uri': uri}) ?? false;

  /// Memutar pratinjau; [uri] null berarti nada notifikasi bawaan perangkat.
  static Future<bool> play(String? uri) async =>
      await channel.invokeMethod<bool>('play', {'uri': uri}) ?? false;

  static Future<void> stop() => channel.invokeMethod<void>('stop');

  static Future<PickedSound?> _pick(String method, Map<String, Object?> args) async {
    final res = await channel.invokeMapMethod<String, Object?>(method, args);
    if (res == null) return null;
    return (uri: res['uri'] as String, title: res['title'] as String);
  }
}
