import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:grou_sound/grou_sound.dart';

import '../db/database_helper.dart';
import '../models/notification_prefs.dart';
import '../models/notification_sound.dart';
import '../services/notification_service.dart';

/// Nada dering notifikasi: nada yang dipakai dan pustakanya (nada yang
/// pernah diunggah atau dipilih dari nada sistem).
class SoundProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;

  /// Berapa lama ikon pratinjau dianggap "sedang diputar".
  static const previewLength = Duration(seconds: 6);

  /// Penerima uri nada yang dipakai; diganti di test.
  @visibleForTesting
  Future<void> Function(String? uri) applySound = NotificationService.instance.setSound;

  List<NotificationSound> _library = [];
  String? _activeUri;
  bool _loaded = false;

  /// Uri yang sedang dipratinjau; '' untuk nada bawaan, null bila tidak ada.
  String? previewing;
  Timer? _previewTimer;

  List<NotificationSound> get library => List.unmodifiable(_library);

  /// Uri nada yang dipakai; null berarti nada bawaan perangkat.
  String? get activeUri => _activeUri;

  NotificationSound? get active => _library.where((s) => s.uri == _activeUri).firstOrNull;

  String get activeTitle => active?.title ?? defaultTitle;

  static const defaultTitle = 'Bawaan perangkat';

  Future<void> load() async {
    _library = NotificationSound.decodeList(await _db.getSetting(NotificationPrefs.soundLibraryKey));
    final stored = await _db.getSetting(NotificationPrefs.soundKey);
    // Nada yang dipakai selalu ada di pustaka; bila tidak, kembali ke bawaan.
    _activeUri = _library.any((s) => s.uri == stored) ? stored : null;
    _loaded = true;
    notifyListeners();
    await applySound(_activeUri);
  }

  Future<void> _ensureLoaded() async {
    if (!_loaded) await load();
  }

  /// Memakai nada dari pustaka; null berarti nada bawaan perangkat.
  Future<void> select(String? uri) async {
    await _ensureLoaded();
    if (uri != null && !_library.any((s) => s.uri == uri)) return;
    _activeUri = uri;
    notifyListeners();
    await _db.setSetting(NotificationPrefs.soundKey, uri ?? '');
    await applySound(uri);
  }

  /// Pemilih nada sistem. Nada yang dipilih masuk pustaka dan langsung
  /// dipakai. Mengembalikan pesan galat, atau null bila berhasil/dibatalkan.
  Future<String?> pickSystem() => _pick(() => GrouSound.pickSystem(current: _activeUri), SoundSource.system);

  /// Mengunggah file audio; sama seperti [pickSystem].
  Future<String?> pickFile() => _pick(GrouSound.pickFile, SoundSource.upload);

  Future<String?> _pick(Future<PickedSound?> Function() picker, SoundSource source) async {
    await _ensureLoaded();
    await stopPreview();
    final PickedSound? picked;
    try {
      picked = await picker();
    } on PlatformException catch (e) {
      return e.message ?? 'Nada dering tidak bisa dipilih.';
    } on MissingPluginException {
      return 'Nada dering belum tersedia di build ini. Hentikan aplikasi lalu jalankan ulang.';
    }
    if (picked == null) return null;
    final uri = picked.uri;
    // Nada yang sama dipindah ke paling atas, tidak digandakan.
    _library = [
      NotificationSound(uri: uri, title: picked.title, source: source),
      ..._library.where((s) => s.uri != uri),
    ];
    await _saveLibrary();
    await select(uri);
    return null;
  }

  /// Melepas nada dari pustaka. Salinan file yang diunggah ikut dihapus.
  /// Bila nada itu sedang dipakai, kembali ke nada bawaan.
  Future<void> remove(NotificationSound sound) async {
    await _ensureLoaded();
    if (previewing == sound.uri) await stopPreview();
    _library = _library.where((s) => s.uri != sound.uri).toList();
    await _saveLibrary();
    if (_activeUri == sound.uri) {
      await select(null);
    } else {
      notifyListeners();
    }
    if (sound.source == SoundSource.upload) {
      try {
        await GrouSound.delete(sound.uri);
      } on PlatformException catch (e) {
        debugPrint('Salinan nada dering tidak terhapus: $e');
      } on MissingPluginException {
        // Build tanpa plugin; tidak ada salinan yang perlu dihapus.
      }
    }
  }

  /// Memutar atau menghentikan pratinjau; [uri] null untuk nada bawaan.
  Future<void> togglePreview(String? uri) async {
    final key = uri ?? '';
    if (previewing == key) return stopPreview();
    _previewTimer?.cancel();
    var played = false;
    try {
      played = await GrouSound.play(uri);
    } on PlatformException catch (e) {
      debugPrint('Pratinjau gagal: $e');
    } on MissingPluginException {
      // Tidak ada pratinjau di build tanpa plugin.
    }
    previewing = played ? key : null;
    if (played) _previewTimer = Timer(previewLength, _previewEnded);
    notifyListeners();
  }

  void _previewEnded() {
    previewing = null;
    notifyListeners();
  }

  Future<void> stopPreview() async {
    _previewTimer?.cancel();
    final was = previewing;
    previewing = null;
    if (was != null) notifyListeners();
    try {
      await GrouSound.stop();
    } on PlatformException catch (_) {
      // Tidak ada yang perlu dihentikan.
    } on MissingPluginException {
      // Build tanpa plugin.
    }
  }

  Future<void> _saveLibrary() =>
      _db.setSetting(NotificationPrefs.soundLibraryKey, NotificationSound.encodeList(_library));

  @override
  void dispose() {
    _previewTimer?.cancel();
    super.dispose();
  }
}
