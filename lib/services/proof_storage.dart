import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Sisi terpanjang gambar bukti setelah direduksi, dalam piksel. Cukup untuk
/// membaca tulisan kecil di struk.
const proofMaxSide = 1600;

/// Kualitas JPEG gambar bukti (0–100).
const proofQuality = 70;

/// Batas ukuran file mentah yang mau diproses, supaya file raksasa tidak
/// menghabiskan memori saat didekode.
const proofMaxInputBytes = 40 * 1024 * 1024;

/// Mereduksi gambar bukti sebelum disimpan: diputar sesuai orientasi
/// kamera, sisi terpanjang dikecilkan ke [maxSide], transparansi diratakan di
/// atas putih, lalu disimpan ulang sebagai JPEG [quality].
///
/// Hasilnya tidak membawa metadata EXIF sama sekali (lokasi GPS, merek HP,
/// waktu pemotretan). Animasi (GIF/WebP) hanya diambil bingkai pertamanya.
/// Melempar [FormatException] bila formatnya tidak dikenali.
Uint8List reduceProofImage(Uint8List bytes, {int maxSide = proofMaxSide, int quality = proofQuality}) {
  if (bytes.length > proofMaxInputBytes) throw const FormatException('Gambar terlalu besar');
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Format gambar tidak dikenali');
  var image = img.bakeOrientation(img.Image.from(decoded, noAnimation: true));
  final longest = max(image.width, image.height);
  if (longest > maxSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: maxSide, interpolation: img.Interpolation.average)
        : img.copyResize(image, height: maxSide, interpolation: img.Interpolation.average);
  }
  // Kanvas baru tanpa EXIF; JPEG tidak punya kanal alfa.
  final out = img.Image(width: image.width, height: image.height, numChannels: 3);
  img.fill(out, color: img.ColorRgb8(255, 255, 255));
  img.compositeImage(out, image);
  return img.encodeJpg(out, quality: quality);
}

/// Asal gambar bukti.
enum ProofSource { camera, gallery }

/// Penyimpanan gambar bukti transaksi di folder privat aplikasi. Database
/// hanya menyimpan nama filenya.
class ProofStorage {
  ProofStorage._();
  static final instance = ProofStorage._();

  /// Folder pengganti untuk test.
  @visibleForTesting
  Directory? dirOverride;

  /// Pengambil gambar; diganti di test.
  @visibleForTesting
  Future<Uint8List?> Function(ProofSource source) picker = _pickWithImagePicker;

  /// Reduksi di isolate terpisah supaya UI tidak tersendat; dimatikan di
  /// widget test karena isolate tidak berjalan di waktu palsu.
  @visibleForTesting
  bool reduceInIsolate = true;

  Directory? _dir;

  Future<Directory> get _folder async {
    final override = dirOverride;
    if (override != null) return override;
    return _dir ??= await Directory(p.join((await getApplicationSupportDirectory()).path, 'proofs')).create(recursive: true);
  }

  /// Nama file yang sah: hanya buatan [save], tanpa garis miring, jadi tidak
  /// bisa menunjuk ke luar folder bukti.
  static bool isValidName(String name) => RegExp(r'^[A-Za-z0-9_-]{1,64}\.jpg$').hasMatch(name);

  /// Mengambil gambar dari kamera (aplikasi kamera bawaan HP) atau galeri,
  /// lalu mereduksinya. Null bila dibatalkan.
  Future<Uint8List?> pick(ProofSource source) async {
    final raw = await picker(source);
    if (raw == null) return null;
    if (reduceInIsolate) return compute(reduceProofImage, raw);
    return reduceProofImage(raw);
  }

  static Future<Uint8List?> _pickWithImagePicker(ProofSource source) async {
    // Reduksi pertama dilakukan di sisi native: format yang tidak dikenal
    // pustaka Dart (mis. HEIC) ikut diubah ke JPEG di sini.
    final file = await ImagePicker().pickImage(
      source: source == ProofSource.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: proofMaxSide.toDouble(),
      maxHeight: proofMaxSide.toDouble(),
      imageQuality: 90,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    // Salinan sementara dari image_picker tidak dibutuhkan lagi.
    try {
      await File(file.path).delete();
    } catch (_) {}
    return bytes;
  }

  /// Menyimpan gambar yang sudah direduksi; mengembalikan nama filenya.
  Future<String> save(Uint8List reduced) async {
    final dir = await _folder;
    final rand = Random.secure();
    final name = '${DateTime.now().millisecondsSinceEpoch}_${List.generate(8, (_) => rand.nextInt(16).toRadixString(16)).join()}.jpg';
    await File(p.join(dir.path, name)).writeAsBytes(reduced, flush: true);
    return name;
  }

  /// File bukti [name]; null bila namanya tidak sah.
  Future<File?> file(String name) async {
    if (!isValidName(name)) return null;
    return File(p.join((await _folder).path, name));
  }

  /// Menghapus file bukti; diam saja bila sudah tidak ada.
  Future<void> delete(String? name) async {
    if (name == null) return;
    final f = await file(name);
    try {
      if (f != null && await f.exists()) await f.delete();
    } catch (_) {}
  }
}

/// Perubahan bukti saat menyimpan formulir.
class ProofEdit {
  /// Gambar baru yang sudah direduksi; null bila tidak diganti.
  final Uint8List? bytes;
  final bool remove;

  const ProofEdit.keep()
      : bytes = null,
        remove = false;
  const ProofEdit.remove()
      : bytes = null,
        remove = true;
  const ProofEdit.replace(Uint8List this.bytes) : remove = false;

  bool get isKeep => bytes == null && !remove;
}
