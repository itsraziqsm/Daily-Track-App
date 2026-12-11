import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grou/db/database_helper.dart';
import 'package:grou/services/app_lock.dart';
import 'package:grou/theme/app_theme.dart';
import 'package:grou/widgets/lock_screen.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeBiometrics extends BiometricAuth {
  bool available;
  bool succeeds;
  int prompts = 0;
  FakeBiometrics({this.available = true, this.succeeds = true});

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return succeeds;
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    // Layar kunci diuji di waktu palsu, tempat isolate tidak berjalan; putaran
    // dikecilkan supaya tes tetap cepat. Vektor uji di bawah tidak terpengaruh.
    AppLock.hashInIsolate = false;
    AppLock.hashIterations = 1000;
    DatabaseHelper.pathOverride = inMemoryDatabasePath;
    await DatabaseHelper.instance.resetForTest();
  });

  group('hash kode', () {
    String hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

    test('PBKDF2-HMAC-SHA256 cocok dengan vektor uji RFC 7914', () {
      final p = utf8.encode('password');
      final salt = utf8.encode('salt');
      expect(hex(AppLock.pbkdf2(p, salt, 1)), '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
      expect(hex(AppLock.pbkdf2(p, salt, 2)), 'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43');
    });

    test('kode baru disimpan dengan PBKDF2, bukan SHA-256 satu putaran', () async {
      final lock = AppLock();
      await lock.load();
      await lock.setSecret(LockMethod.pin, '482910');
      final hash = (await DatabaseHelper.instance.getSetting('auth.pinHash'))!;
      expect(hash, startsWith('pbkdf2-sha256\$${AppLock.hashIterations}\$'));
      expect(lock.usesStrongHash, isTrue);
    });

    test('percobaan bersamaan tidak melewati batas salah', () async {
      final lock = AppLock();
      await lock.load();
      await lock.setSecret(LockMethod.pin, '111111');
      final results = await Future.wait([for (var i = 0; i < 10; i++) lock.verify('111111')]);
      expect(results.where((ok) => ok), hasLength(1), reason: 'hanya satu yang benar-benar dicocokkan');
    });

    test('hash lama tetap diterima lalu diganti ke PBKDF2 saat kode benar', () async {
      final db = DatabaseHelper.instance;
      const salt = 'c2FsdHNhbHRzYWx0c2FsdA==';
      await db.setSetting('auth.method', 'pin');
      await db.setSetting('auth.pinSalt', salt);
      await db.setSetting('auth.pinHash', sha256.convert(utf8.encode('$salt:135790')).toString());
      final lock = AppLock();
      await lock.load();
      expect(lock.usesStrongHash, isFalse);
      expect(await lock.verify('000000'), isFalse);
      expect(lock.usesStrongHash, isFalse, reason: 'kode salah tidak mengubah hash');
      expect(await lock.verify('135790'), isTrue);
      expect(lock.usesStrongHash, isTrue);
      expect(await db.getSetting('auth.pinHash'), startsWith('pbkdf2-sha256\$'));

      final reloaded = AppLock();
      await reloaded.load();
      expect(await reloaded.verify('135790'), isTrue);
    });
  });

  group('AppLock', () {
    test('bawaan tidak mengunci apa pun', () async {
      final lock = AppLock();
      await lock.load();
      expect(lock.scope, LockScope.none);
      expect(lock.enabled, isFalse);
      expect(lock.lockedAtLaunch, isFalse);
      for (final a in LockArea.values) {
        expect(lock.requiresAuth(a), isFalse);
      }
    });

    test('cakupan: semua vs bagian terpilih', () async {
      final lock = AppLock();
      await lock.load();
      await lock.setSecret(LockMethod.pin, '123456');
      await lock.setAreas({LockArea.finance, LockArea.wallet});
      await lock.setScope(LockScope.selected);
      lock.lockNow();

      expect(lock.requiresAuth(LockArea.finance), isTrue);
      expect(lock.requiresAuth(LockArea.wallet), isTrue);
      expect(lock.requiresAuth(LockArea.agenda), isFalse);
      expect(lock.lockedAtLaunch, isFalse, reason: 'hanya cakupan Semua yang menutup seluruh aplikasi');

      await lock.setScope(LockScope.all);
      expect(lock.lockedAtLaunch, isTrue);
      expect(lock.requiresAuth(LockArea.agenda), isTrue);

      await lock.verify('123456');
      expect(lock.lockedAtLaunch, isFalse);
      expect(lock.requiresAuth(LockArea.finance), isFalse, reason: 'sekali dibuka, terbuka untuk sesi ini');
    });

    test('kode disimpan sebagai hash bergaram dan tetap berlaku setelah dimuat ulang', () async {
      final lock = AppLock();
      await lock.load();
      await lock.setSecret(LockMethod.pin, '482910');
      final db = DatabaseHelper.instance;
      final hash = await db.getSetting('auth.pinHash');
      expect(hash, isNot(contains('482910')));
      expect(await db.getSetting('auth.pinSalt'), isNotEmpty);

      final reloaded = AppLock();
      await reloaded.load();
      expect(await reloaded.verify('000000'), isFalse);
      expect(await reloaded.verify('482910'), isTrue);
    });

    test('pola: tersimpan sebagai hash dan metodenya ikut dimuat ulang', () async {
      final lock = AppLock();
      await lock.load();
      await lock.setSecret(LockMethod.pattern, '0-4-8-5');
      expect(lock.method, LockMethod.pattern);
      expect(await DatabaseHelper.instance.getSetting('auth.pinHash'), isNot(contains('0-4-8')));

      final reloaded = AppLock();
      await reloaded.load();
      expect(reloaded.method, LockMethod.pattern);
      expect(await reloaded.verify('0-4-8'), isFalse);
      expect(await reloaded.verify('8-4-0-5'), isFalse, reason: 'urutan menentukan');
      expect(await reloaded.verify('0-4-8-5'), isTrue);

      // Mengganti ke PIN menggantikan pola sepenuhnya.
      await reloaded.setSecret(LockMethod.pin, '135790');
      expect(reloaded.method, LockMethod.pin);
      expect(await reloaded.verify('0-4-8-5'), isFalse);
      expect(await reloaded.verify('135790'), isTrue);
    });

    test('lima kali salah mengunci kode sementara, makin lama tiap kesalahan berikutnya', () async {
      var now = DateTime(2026, 11, 15, 10);
      final lock = AppLock()..clock = () => now;
      await lock.load();
      await lock.setSecret(LockMethod.pin, '111111');

      for (var i = 0; i < 4; i++) {
        expect(await lock.verify('999999'), isFalse);
      }
      expect(lock.attemptsLeft, 1);
      expect(lock.lockoutRemaining, isNull);

      expect(await lock.verify('999999'), isFalse);
      expect(lock.lockoutRemaining, AppLock.lockoutStep);
      expect(await lock.verify('111111'), isFalse, reason: 'kode benar pun ditolak selama dikunci');

      now = now.add(const Duration(seconds: 31));
      expect(await lock.verify('999999'), isFalse);
      expect(lock.lockoutRemaining, AppLock.lockoutStep * 2);

      now = now.add(const Duration(minutes: 2));
      expect(await lock.verify('111111'), isTrue);
      expect(lock.attemptsLeft, AppLock.maxAttempts, reason: 'hitungan salah direset');
    });

    test('terkunci lagi hanya bila ditinggal lebih dari batas waktu', () async {
      var now = DateTime(2026, 11, 15, 10);
      final lock = AppLock()..clock = () => now;
      await lock.load();
      await lock.setSecret(LockMethod.pin, '111111');
      await lock.setScope(LockScope.all);
      expect(lock.isUnlocked, isTrue);

      lock.onBackgrounded();
      now = now.add(const Duration(seconds: 30));
      lock.onResumed();
      expect(lock.isUnlocked, isTrue);

      lock.onBackgrounded();
      now = now.add(AppLock.relockAfter);
      lock.onResumed();
      expect(lock.isUnlocked, isFalse);
    });

    test('biometrik hanya dipakai bila diaktifkan', () async {
      final bio = FakeBiometrics();
      final lock = AppLock(biometrics: bio);
      await lock.load();
      await lock.setSecret(LockMethod.pin, '111111');
      await lock.setScope(LockScope.all);
      lock.lockNow();

      expect(await lock.unlockWithBiometrics('uji'), isFalse);
      expect(bio.prompts, 0);

      await lock.setBiometric(true);
      bio.succeeds = false;
      expect(await lock.unlockWithBiometrics('uji'), isFalse);
      expect(lock.isUnlocked, isFalse);
      bio.succeeds = true;
      expect(await lock.unlockWithBiometrics('uji'), isTrue);
      expect(lock.isUnlocked, isTrue);
    });
  });

  group('layar kunci', () {
    Future<AppLock> lockWith(WidgetTester tester, LockScope scope, {Set<LockArea> areas = const {}, BiometricAuth? bio}) async {
      late AppLock lock;
      await tester.runAsync(() async {
        lock = AppLock(biometrics: bio ?? FakeBiometrics(available: false));
        await lock.load();
        await lock.setSecret(LockMethod.pin, '246810');
        await lock.setAreas(areas);
        await lock.setScope(scope);
        lock.lockNow();
      });
      return lock;
    }

    Future<void> typePin(WidgetTester tester, String pin) async {
      for (final d in pin.split('')) {
        await tester.tap(find.text(d).last);
        await tester.pump();
      }
      // Kode diperiksa sesaat setelah digit terakhir; pemeriksaannya membaca
      // database, jadi perlu waktu nyata.
      await tester.pump(const Duration(milliseconds: 150));
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    Widget app(AppLock lock, Widget home) => ChangeNotifierProvider.value(
          value: lock,
          child: MaterialApp(theme: buildAppTheme(AppColors.sol), builder: (context, child) => AppLockOverlay(child: child!), home: home),
        );

    testWidgets('cakupan Semua menutup aplikasi sampai kode benar', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final lock = await lockWith(tester, LockScope.all);
      await tester.pumpWidget(app(lock, const Scaffold(body: Text('isi aplikasi'))));

      expect(find.text('GroU terkunci'), findsOneWidget);
      expect(find.text('isi aplikasi').hitTestable(), findsNothing, reason: 'isi tidak bisa disentuh selama terkunci');

      await typePin(tester, '111111');
      expect(find.textContaining('Kode salah'), findsOneWidget);
      expect(find.text('GroU terkunci'), findsOneWidget);

      await typePin(tester, '246810');
      expect(find.text('GroU terkunci'), findsNothing);
      expect(find.text('isi aplikasi').hitTestable(), findsOneWidget);
    });

    testWidgets('biometrik ditawarkan otomatis dan membuka kunci', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final bio = FakeBiometrics();
      final lock = await lockWith(tester, LockScope.all, bio: bio);
      await tester.runAsync(() => lock.setBiometric(true));
      await tester.pumpWidget(app(lock, const Scaffold(body: Text('isi aplikasi'))));
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(bio.prompts, 1);
      expect(find.text('GroU terkunci'), findsNothing);
    });

    testWidgets('bagian terpilih: hanya bagian itu yang tertutup, lalu dibuka dengan kode', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final lock = await lockWith(tester, LockScope.selected, areas: {LockArea.agenda});
      await tester.pumpWidget(app(
        lock,
        const Scaffold(
          body: Column(children: [
            Expanded(child: LockedArea(area: LockArea.agenda, child: Text('isi agenda'))),
            Expanded(child: LockedArea(area: LockArea.target, child: Text('isi target'))),
          ]),
        ),
      ));

      expect(find.text('GroU terkunci'), findsNothing);
      expect(find.text('Agenda terkunci'), findsOneWidget);
      expect(find.text('isi target'), findsOneWidget, reason: 'Target tidak dipilih');

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      await typePin(tester, '246810');
      expect(find.text('isi agenda'), findsOneWidget);
    });

    /// Menggambar pola dengan menggeser jari melewati titik-titik [dots].
    Future<void> drawPattern(WidgetTester tester, List<int> dots) async {
      final pad = tester.getTopLeft(find.descendant(of: find.byType(PatternPad), matching: find.byType(CustomPaint)).first);
      const step = PatternPad.size / 3;
      Offset at(int i) => pad + Offset(step * (i % 3) + step / 2, step * (i ~/ 3) + step / 2);
      final g = await tester.startGesture(at(dots.first));
      for (final d in dots.skip(1)) {
        final from = at(dots[dots.indexOf(d) - 1]);
        for (var k = 1; k <= 6; k++) {
          await g.moveTo(Offset.lerp(from, at(d), k / 6)!);
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
      await g.up();
      await tester.pump(const Duration(milliseconds: 250));
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    testWidgets('pola: membuka kunci; terlalu pendek atau salah ditolak', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      late AppLock lock;
      await tester.runAsync(() async {
        lock = AppLock(biometrics: FakeBiometrics(available: false));
        await lock.load();
        // Z: 0-1-2, lalu diagonal 2-4-6, lalu 6-7-8.
        await lock.setSecret(LockMethod.pattern, '0-1-2-4-6-7-8');
        await lock.setScope(LockScope.all);
        lock.lockNow();
      });
      await tester.pumpWidget(app(lock, const Scaffold(body: Text('isi aplikasi'))));
      expect(find.text('Gambar pola untuk membuka'), findsOneWidget);

      await drawPattern(tester, [0, 1, 2]);
      expect(find.textContaining('minimal ${AppLock.minPatternDots} titik'), findsOneWidget);

      await drawPattern(tester, [0, 3, 6, 7]);
      expect(find.textContaining('Pola salah'), findsOneWidget);
      expect(find.text('GroU terkunci'), findsOneWidget);

      // 2 → 6 melompati 4; titik tengahnya ikut tersambung otomatis.
      await drawPattern(tester, [0, 1, 2, 6, 7, 8]);
      expect(find.text('GroU terkunci'), findsNothing);
    });

    testWidgets('membuat pola: harus digambar sama dua kali', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      late AppLock lock;
      await tester.runAsync(() async {
        lock = AppLock();
        await lock.load();
      });
      bool? created;
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: lock,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.sol),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(onPressed: () async => created = await showCreateSecretScreen(context, LockMethod.pattern), child: const Text('mulai')),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('mulai'));
      await tester.pumpAndSettle();

      await drawPattern(tester, [0, 4, 8, 5]);
      expect(find.text('Gambar ulang pola'), findsOneWidget);
      await drawPattern(tester, [0, 4, 8, 7]);
      expect(find.textContaining('tidak sama'), findsOneWidget);

      await drawPattern(tester, [0, 4, 8, 5]);
      await drawPattern(tester, [0, 4, 8, 5]);
      expect(created, isTrue);
      expect(lock.method, LockMethod.pattern);
      expect(await tester.runAsync(() => lock.verify('0-4-8-5')), isTrue);
    });

    testWidgets('membuat kode: harus diketik sama dua kali', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      late AppLock lock;
      await tester.runAsync(() async {
        lock = AppLock();
        await lock.load();
      });
      bool? created;
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: lock,
        child: MaterialApp(
          theme: buildAppTheme(AppColors.sol),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(onPressed: () async => created = await showCreateSecretScreen(context, LockMethod.pin), child: const Text('mulai')),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('mulai'));
      await tester.pumpAndSettle();

      await typePin(tester, '135790');
      expect(find.text('Ketik ulang kode'), findsOneWidget);
      await typePin(tester, '135799');
      expect(find.textContaining('tidak sama'), findsOneWidget);
      expect(lock.hasSecret, isFalse);

      await typePin(tester, '135790');
      await typePin(tester, '135790');
      expect(created, isTrue);
      expect(lock.hasSecret, isTrue);
      expect(await tester.runAsync(() => lock.verify('135790')), isTrue);
    });
  });
}
