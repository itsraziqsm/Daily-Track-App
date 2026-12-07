import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grou/db/database_helper.dart';
import 'package:grou/models/notification_prefs.dart';
import 'package:grou/models/notification_sound.dart';
import 'package:grou/providers/sound_provider.dart';
import 'package:grou/services/notification_service.dart';
import 'package:grou_sound/grou_sound.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late SoundProvider sounds;
  late List<MethodCall> calls;
  late List<String?> applied;

  /// Jawaban berikutnya dari sisi native per method.
  late Map<String, Object? Function()> native;

  setUp(() async {
    DatabaseHelper.pathOverride = inMemoryDatabasePath;
    await DatabaseHelper.instance.resetForTest();
    calls = [];
    applied = [];
    native = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(GrouSound.channel, (call) async {
      calls.add(call);
      final answer = native[call.method];
      return answer == null ? (call.method == 'play' || call.method == 'delete') : answer();
    });
    sounds = SoundProvider()..applySound = (uri) async => applied.add(uri);
    await sounds.load();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(GrouSound.channel, null);
  });

  test('nada sistem yang dipilih masuk pustaka dan langsung dipakai', () async {
    native['pickSystem'] = () => {'uri': 'content://media/internal/audio/media/12', 'title': 'Ceria'};
    expect(await sounds.pickSystem(), isNull);

    expect(sounds.library.single.title, 'Ceria');
    expect(sounds.library.single.source, SoundSource.system);
    expect(sounds.activeUri, 'content://media/internal/audio/media/12');
    expect(sounds.activeTitle, 'Ceria');
    expect(applied.last, 'content://media/internal/audio/media/12');

    // Tersimpan: provider baru membaca hal yang sama.
    final again = SoundProvider()..applySound = (_) async {};
    await again.load();
    expect(again.activeTitle, 'Ceria');
    expect(again.library, hasLength(1));
  });

  test('memilih nada yang sama tidak menggandakan, hanya pindah ke atas', () async {
    native['pickFile'] = () => {'uri': 'content://media/external/audio/media/1', 'title': 'Satu'};
    await sounds.pickFile();
    native['pickFile'] = () => {'uri': 'content://media/external/audio/media/2', 'title': 'Dua'};
    await sounds.pickFile();
    native['pickFile'] = () => {'uri': 'content://media/external/audio/media/1', 'title': 'Satu'};
    await sounds.pickFile();

    expect(sounds.library.map((s) => s.title), ['Satu', 'Dua']);
    expect(sounds.activeTitle, 'Satu');
  });

  test('dibatalkan tidak mengubah apa pun; galat native jadi pesan', () async {
    native['pickFile'] = () => null;
    expect(await sounds.pickFile(), isNull);
    expect(sounds.library, isEmpty);

    native['pickFile'] = () => throw PlatformException(code: 'unsupported', message: 'Butuh Android 10');
    expect(await sounds.pickFile(), 'Butuh Android 10');
    expect(sounds.library, isEmpty);
    expect(sounds.activeUri, isNull);
  });

  test('menghapus nada yang dipakai kembali ke bawaan; salinan unggahan ikut dihapus', () async {
    native['pickFile'] = () => {'uri': 'content://media/external/audio/media/7', 'title': 'Lagu'};
    await sounds.pickFile();
    native['pickSystem'] = () => {'uri': 'content://media/internal/audio/media/3', 'title': 'Denting'};
    await sounds.pickSystem();

    // Nada sistem: hanya dilepas dari pustaka, berkas sistem tidak disentuh.
    await sounds.remove(sounds.library.firstWhere((s) => s.title == 'Denting'));
    expect(calls.where((c) => c.method == 'delete'), isEmpty);
    expect(sounds.activeUri, isNull);
    expect(sounds.activeTitle, SoundProvider.defaultTitle);
    expect(applied.last, isNull);

    await sounds.select('content://media/external/audio/media/7');
    await sounds.remove(sounds.library.single);
    expect(calls.where((c) => c.method == 'delete').single.arguments, {'uri': 'content://media/external/audio/media/7'});
    expect(sounds.library, isEmpty);
    expect(sounds.activeUri, isNull);
  });

  test('nada tersimpan yang tidak ada di pustaka diabaikan saat dimuat', () async {
    await DatabaseHelper.instance.setSetting(NotificationPrefs.soundKey, 'content://hilang');
    await DatabaseHelper.instance.setSetting(NotificationPrefs.soundLibraryKey, 'bukan json');
    await sounds.load();
    expect(sounds.activeUri, isNull);
    expect(sounds.library, isEmpty);
  });

  test('pratinjau: putar, lalu ketuk lagi untuk berhenti', () async {
    await sounds.togglePreview(null);
    expect(sounds.previewing, '');
    expect(calls.last.arguments, {'uri': null});
    await sounds.togglePreview(null);
    expect(sounds.previewing, isNull);
    expect(calls.last.method, 'stop');
  });

  test('saluran notifikasi: satu per nada, stabil, bawaan tetap saluran lama', () {
    expect(NotificationService.channelIdFor(null), 'jadwal_harian');
    final a = NotificationService.channelIdFor('content://media/external/audio/media/1');
    expect(a, startsWith('grou_sound_'));
    expect(NotificationService.channelIdFor('content://media/external/audio/media/1'), a);
    expect(NotificationService.channelIdFor('content://media/external/audio/media/2'), isNot(a));
  });
}
