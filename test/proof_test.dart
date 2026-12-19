import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grou/db/database_helper.dart';
import 'package:grou/models/finance.dart';
import 'package:grou/providers/finance_provider.dart';
import 'package:grou/services/proof_storage.dart';
import 'package:grou/theme/app_theme.dart';
import 'package:grou/widgets/proof_field.dart';
import 'package:image/image.dart' as img;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Gambar uji: [w]×[h] berwarna, opsional transparan dan ber-EXIF.
Uint8List _png(int w, int h, {bool alpha = false}) {
  final image = img.Image(width: w, height: h, numChannels: alpha ? 4 : 3);
  img.fill(image, color: alpha ? img.ColorRgba8(200, 40, 40, 0) : img.ColorRgb8(30, 120, 200));
  return img.encodePng(image);
}

bool _contains(Uint8List haystack, String needle) => latin1.decode(haystack, allowInvalid: true).contains(needle);

void main() {
  group('reduksi gambar', () {
    test('gambar besar dikecilkan ke 1600 px dan jadi JPEG', () {
      final out = reduceProofImage(_png(4000, 3000));
      final decoded = img.decodeJpg(out)!;
      expect(decoded.width, 1600);
      expect(decoded.height, 1200);
      expect(out[0] == 0xFF && out[1] == 0xD8, isTrue, reason: 'penanda awal JPEG');
    });

    test('gambar potret: sisi tinggi yang dibatasi', () {
      final decoded = img.decodeJpg(reduceProofImage(_png(1000, 5000)))!;
      expect(decoded.height, 1600);
      expect(decoded.width, 320);
    });

    test('gambar kecil tidak diperbesar', () {
      final decoded = img.decodeJpg(reduceProofImage(_png(300, 200)))!;
      expect((decoded.width, decoded.height), (300, 200));
    });

    test('transparansi diratakan di atas putih', () {
      final decoded = img.decodeJpg(reduceProofImage(_png(50, 50, alpha: true)))!;
      final px = decoded.getPixel(25, 25);
      expect(px.r, greaterThan(245));
      expect(px.g, greaterThan(245));
      expect(px.b, greaterThan(245));
    });

    test('EXIF dibuang, orientasi kamera diterapkan dulu', () {
      final photo = img.Image(width: 80, height: 40);
      img.fill(photo, color: img.ColorRgb8(10, 200, 10));
      photo.exif.imageIfd['Make'] = 'MerekRahasia';
      photo.exif.imageIfd.orientation = 6; // diputar 90° searah jarum jam
      final src = img.encodeJpg(photo);
      expect(_contains(src, 'MerekRahasia'), isTrue, reason: 'sumber memang ber-EXIF');

      final out = reduceProofImage(src);
      expect(_contains(out, 'MerekRahasia'), isFalse);
      expect(_contains(out, 'Exif'), isFalse);
      final decoded = img.decodeJpg(out)!;
      expect((decoded.width, decoded.height), (40, 80), reason: 'orientasi dibakar ke piksel');
    });

    test('animasi hanya bingkai pertama; format asing ditolak', () {
      final anim = img.Image(width: 20, height: 20, numChannels: 3);
      img.fill(anim, color: img.ColorRgb8(255, 0, 0));
      final second = img.Image(width: 20, height: 20, numChannels: 3);
      img.fill(second, color: img.ColorRgb8(0, 0, 255));
      anim.addFrame(second);
      final decoded = img.decodeJpg(reduceProofImage(img.encodeGif(anim)))!;
      expect(decoded.numFrames, 1);
      expect(decoded.getPixel(10, 10).r, greaterThan(200));

      expect(() => reduceProofImage(Uint8List.fromList(utf8.encode('bukan gambar'))), throwsFormatException);
    });

    test('nama file bukti tidak bisa keluar dari folder', () {
      expect(ProofStorage.isValidName('1700000000_ab12cd34.jpg'), isTrue);
      expect(ProofStorage.isValidName('../jadwal_harian.db'), isFalse);
      expect(ProofStorage.isValidName('a/b.jpg'), isFalse);
      expect(ProofStorage.isValidName('x.png'), isFalse);
    });
  });

  group('FinanceProvider + bukti', () {
    late FinanceProvider finance;
    late Directory dir;
    final now = DateTime(2026, 9, 15);
    final proofA = reduceProofImage(_png(64, 64));
    final proofB = reduceProofImage(_png(32, 32));

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('grou_proof');
      ProofStorage.instance.dirOverride = dir;
      DatabaseHelper.pathOverride = inMemoryDatabasePath;
      await DatabaseHelper.instance.resetForTest();
      finance = FinanceProvider()..clock = () => now;
      await finance.load();
    });

    tearDown(() async {
      ProofStorage.instance.dirOverride = null;
      await dir.delete(recursive: true);
    });

    List<String> files() => dir.listSync().map((f) => f.uri.pathSegments.last).toList();

    test('pengeluaran dengan bukti: simpan, ganti, hapus bukti, hapus catatan', () async {
      final e = await finance.addEntry(FinanceEntry(kind: FinanceEntryKind.expense, date: now, amount: 25000, category: 'Makan & minum'), proof: proofA);
      final first = finance.entriesIn(finance.currentMonth).single.proof!;
      expect(e.proof, first);
      expect(files(), [first]);
      expect(await File('${dir.path}/$first').readAsBytes(), proofA);

      await finance.updateEntry(e, proof: ProofEdit.replace(proofB));
      final second = finance.entriesIn(finance.currentMonth).single.proof!;
      expect(second, isNot(first));
      expect(files(), [second], reason: 'file lama ikut dihapus');

      await finance.updateEntry(e.withProof(null), proof: const ProofEdit.keep());
      expect(finance.entriesIn(finance.currentMonth).single.proof, second, reason: 'keep mempertahankan bukti lama');

      await finance.updateEntry(e, proof: const ProofEdit.remove());
      expect(finance.entriesIn(finance.currentMonth).single.proof, isNull);
      expect(files(), isEmpty);

      await finance.updateEntry(e, proof: ProofEdit.replace(proofA));
      await finance.deleteEntry(e);
      expect(files(), isEmpty, reason: 'menghapus catatan ikut menghapus buktinya');
    });

    test('bayar utang dengan bukti', () async {
      final debt = await finance.saveDebt(Debt(title: 'Utang ke Budi', total: 500000, createdAt: now));
      await finance.payDebt(debt, 100000, proof: proofA);
      await finance.payDebt(debt, 50000);
      final payments = finance.paymentsOf(debt);
      expect(payments.where((p) => p.proof != null), hasLength(1));
      expect(files(), hasLength(1));
    });

    test('bukti bayar cicilan terikat per bulan', () async {
      await finance.saveRecurring(const RecurringExpense(title: 'Motor', category: 'Cicilan & utang', amount: 900000, from: Month(2026, 7), installment: true));
      final motor = finance.recurring.single;
      final sep = finance.currentMonth;

      await finance.setPaid(motor, sep, paid: true, proof: ProofEdit.replace(proofA));
      final name = finance.paymentProof(motor, sep);
      expect(name, isNotNull);
      expect(finance.paymentProof(motor, sep.plus(-1)), isNull, reason: 'bulan lain tidak ikut');

      await finance.setPaid(motor, sep, paid: true, proof: ProofEdit.replace(proofB));
      expect(finance.paymentProof(motor, sep), isNot(name));
      expect(files(), hasLength(1));

      await finance.setPaid(motor, sep, paid: true, proof: const ProofEdit.remove());
      expect(finance.paymentProof(motor, sep), isNull);
      expect(finance.isPaid(motor, sep), isTrue, reason: 'buktinya hilang, tanda dibayar tetap');
      expect(files(), isEmpty);

      await finance.setPaid(motor, sep, paid: true, proof: ProofEdit.replace(proofB));
      await finance.setPaid(motor, sep, paid: false);
      expect(finance.isPaid(motor, sep), isFalse);
      expect(files(), isEmpty, reason: 'mencabut tanda dibayar menghapus buktinya');

      await finance.setPaid(motor, sep, paid: true, proof: ProofEdit.replace(proofA));
      await finance.deleteRecurring(motor);
      expect(files(), isEmpty, reason: 'menghapus cicilan ikut menghapus buktinya');
      expect(await DatabaseHelper.instance.recurringPayments(), isEmpty);
    });

    test('migrasi v9 → v11 menambah kolom bukti tanpa mengubah data', () async {
      final tmp = await Directory.systemTemp.createTemp('grou_mig10');
      final path = '${tmp.path}/v9.db';
      final old = await databaseFactory.openDatabase(path, options: OpenDatabaseOptions(
        version: 9,
        onCreate: (db, _) async {
          await db.execute('CREATE TABLE finance_entries (id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT NOT NULL, date TEXT NOT NULL, amount REAL NOT NULL, category TEXT, note TEXT, debtId INTEGER)');
          await db.execute('CREATE TABLE recurring_expenses (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, category TEXT NOT NULL, amount REAL NOT NULL, fromMonth TEXT NOT NULL, untilMonth TEXT, installment INTEGER NOT NULL DEFAULT 0)');
        },
      ));
      await old.insert('finance_entries', {'kind': 'expense', 'date': '2026-09-03', 'amount': 50000, 'category': 'Hiburan'});
      await old.close();

      DatabaseHelper.pathOverride = path;
      await DatabaseHelper.instance.resetForTest();
      final entry = (await DatabaseHelper.instance.financeEntries()).single;
      expect(entry.amount, 50000);
      expect(entry.proof, isNull);
      expect(await DatabaseHelper.instance.recurringPayments(), isEmpty);
      DatabaseHelper.pathOverride = inMemoryDatabasePath;
      await DatabaseHelper.instance.resetForTest();
      await tmp.delete(recursive: true);
    });
  });

  group('kolom Sertakan bukti', () {
    final reduced = reduceProofImage(_png(64, 64));

    setUp(() {
      ProofStorage.instance.reduceInIsolate = false;
      ProofStorage.instance.picker = (_) async => _png(64, 64);
    });

    Future<ProofController> pump(WidgetTester tester, {String? existing}) async {
      final controller = ProofController(existing: existing);
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(AppColors.sol),
        home: Scaffold(body: SingleChildScrollView(child: ProofField(controller: controller))),
      ));
      return controller;
    }

    testWidgets('mati secara bawaan; menyala menampilkan Kamera dan Galeri', (tester) async {
      final p = await pump(tester);
      expect(p.enabled, isFalse);
      expect(p.ready, isTrue);
      expect(find.text('Kamera'), findsNothing);

      await tester.tap(find.text('Sertakan bukti'));
      await tester.pumpAndSettle();
      expect(find.text('Kamera'), findsOneWidget);
      expect(find.text('Galeri'), findsOneWidget);
      expect(p.ready, isFalse, reason: 'menyala tapi belum ada gambar');
    });

    testWidgets('memilih dari galeri: gambar direduksi, siap disimpan, bisa dihapus', (tester) async {
      final p = await pump(tester);
      await tester.tap(find.text('Sertakan bukti'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galeri'));
      await tester.pumpAndSettle();

      expect(p.ready, isTrue);
      expect(p.newBytes, reduced, reason: 'yang disimpan adalah hasil reduksi');
      expect(find.bySemanticsLabel('Lihat bukti'), findsOneWidget);

      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      expect(p.hasImage, isFalse);
      expect(p.ready, isFalse);

      await tester.tap(find.text('Sertakan bukti'));
      await tester.pumpAndSettle();
      expect(p.ready, isTrue);
      expect(p.newBytes, isNull, reason: 'dimatikan berarti tanpa bukti');
    });

    testWidgets('bukti lama: mematikan sakelar menghapusnya saat disimpan', (tester) async {
      final p = await pump(tester, existing: '1700000000_ab12cd34.jpg');
      expect(p.enabled, isTrue);
      expect(p.edit.isKeep, isTrue);
      await tester.tap(find.text('Sertakan bukti'));
      await tester.pumpAndSettle();
      expect(p.edit.remove, isTrue);
    });

    testWidgets('gambar yang tidak bisa dibaca memberi pesan', (tester) async {
      ProofStorage.instance.picker = (_) async => Uint8List.fromList(utf8.encode('rusak'));
      final p = await pump(tester);
      await tester.tap(find.text('Sertakan bukti'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kamera'));
      await tester.pumpAndSettle();
      expect(p.hasImage, isFalse);
      expect(find.text('Gambar tidak bisa dibaca. Coba gambar lain.'), findsOneWidget);
    });
  });
}
