import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../services/proof_storage.dart';
import '../theme/app_theme.dart';
import 'toggle_row.dart';

/// State kolom "Sertakan bukti" di sebuah formulir. Gambar baru hanya
/// disimpan di memori (sudah direduksi) sampai formulirnya disimpan.
class ProofController extends ChangeNotifier {
  /// Nama file bukti yang sudah tersimpan sebelumnya.
  final String? existing;

  ProofController({this.existing}) : _enabled = existing != null;

  bool _enabled;
  Uint8List? _pending;
  bool _removed = false;
  bool _busy = false;
  String? _error;

  bool get enabled => _enabled;
  bool get busy => _busy;
  String? get error => _error;
  Uint8List? get pending => _pending;

  /// Bukti lama yang masih dipakai.
  String? get kept => _removed ? null : existing;
  bool get hasImage => _pending != null || kept != null;

  /// Formulir boleh disimpan: bukti mati, atau menyala dan gambarnya ada.
  bool get ready => !_busy && (!_enabled || hasImage);

  /// Gambar baru untuk catatan baru; null bila tanpa bukti.
  Uint8List? get newBytes => _enabled ? _pending : null;

  /// Perubahan terhadap bukti lama, untuk catatan yang disunting.
  ProofEdit get edit {
    if (!_enabled || !hasImage) return existing == null ? const ProofEdit.keep() : const ProofEdit.remove();
    if (_pending != null) return ProofEdit.replace(_pending!);
    return const ProofEdit.keep();
  }

  void toggle() {
    _enabled = !_enabled;
    _error = null;
    notifyListeners();
  }

  void clear() {
    _pending = null;
    _removed = true;
    notifyListeners();
  }

  Future<void> pick(ProofSource source) async {
    if (_busy) return;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final bytes = await ProofStorage.instance.pick(source);
      if (bytes != null) {
        _pending = bytes;
        _removed = true;
      }
    } on FormatException {
      _error = 'Gambar tidak bisa dibaca. Coba gambar lain.';
    } on PlatformException {
      _error = source == ProofSource.camera ? 'Kamera tidak bisa dibuka.' : 'Galeri tidak bisa dibuka.';
    } catch (_) {
      _error = 'Gambar gagal diproses. Coba lagi.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}

/// Sakelar "Sertakan bukti" beserta pemilih gambarnya.
class ProofField extends StatelessWidget {
  final ProofController controller;
  final String sub;

  const ProofField({super.key, required this.controller, this.sub = 'Foto struk atau bukti transfer, disimpan dalam ukuran kecil'});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ToggleRow(label: 'Sertakan bukti', sub: sub, value: controller.enabled, onTap: controller.toggle),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: controller.enabled ? _body(context, c) : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, AppColors c) {
    final sources = [
      _SourceButton(icon: LucideIcons.camera, label: 'Kamera', onTap: controller.busy ? null : () => controller.pick(ProofSource.camera)),
      _SourceButton(icon: LucideIcons.images, label: 'Galeri', onTap: controller.busy ? null : () => controller.pick(ProofSource.gallery)),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (controller.busy)
            Row(
              children: [
                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.orange)),
                const SizedBox(width: 10),
                Text('Mengecilkan gambar…', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.inkMuted3)),
              ],
            )
          else if (controller.hasImage)
            Row(
              children: [
                _Thumbnail(bytes: controller.pending, name: controller.kept),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...sources,
                      _SourceButton(icon: LucideIcons.trash2, label: 'Hapus', destructive: true, onTap: controller.clear),
                    ],
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(child: sources[0]),
                const SizedBox(width: 8),
                Expanded(child: sources[1]),
              ],
            ),
          if (controller.error != null) ...[
            const SizedBox(height: 8),
            Text(controller.error!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.warningInk)),
          ],
        ],
      ),
    );
  }
}

class _SourceButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool destructive;

  const _SourceButton({required this.icon, required this.label, required this.onTap, this.destructive = false});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final color = destructive ? c.warningInk : c.inkMuted3;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(border: Border.all(color: c.line, width: 1.5), borderRadius: BorderRadius.circular(13)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  final Uint8List? bytes;
  final String? name;
  const _Thumbnail({this.bytes, this.name});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Semantics(
      button: true,
      label: 'Lihat bukti',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => showProofViewer(context, bytes: bytes, name: name),
        child: Container(
          width: 76,
          height: 76,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: c.bg, border: Border.all(color: c.line, width: 1.5), borderRadius: BorderRadius.circular(13)),
          child: ProofImage(bytes: bytes, name: name, cacheWidth: 228),
        ),
      ),
    );
  }
}

/// Gambar bukti dari memori ([bytes]) atau dari file tersimpan ([name]).
class ProofImage extends StatelessWidget {
  final Uint8List? bytes;
  final String? name;
  final int? cacheWidth;
  final BoxFit fit;

  const ProofImage({super.key, this.bytes, this.name, this.cacheWidth, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    Widget broken(BuildContext context, Object _, StackTrace? __) =>
        Center(child: Icon(LucideIcons.imageOff, size: 22, color: AppColors.of(context).inkMuted2));
    if (bytes != null) return Image.memory(bytes!, fit: fit, cacheWidth: cacheWidth, gaplessPlayback: true, errorBuilder: broken);
    if (name == null) return const SizedBox.shrink();
    return FutureBuilder(
      future: ProofStorage.instance.file(name!),
      builder: (context, snap) {
        final file = snap.data;
        if (file == null) return snap.connectionState == ConnectionState.done ? broken(context, 0, null) : const SizedBox.shrink();
        return Image.file(file, fit: fit, cacheWidth: cacheWidth, gaplessPlayback: true, errorBuilder: broken);
      },
    );
  }
}

/// Ikon kecil "ada bukti" di baris daftar; diketuk untuk melihatnya.
class ProofBadge extends StatelessWidget {
  final String name;
  const ProofBadge({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Semantics(
      button: true,
      label: 'Lihat bukti',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => showProofViewer(context, name: name),
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(LucideIcons.paperclip, size: 15, color: c.inkMuted2),
        ),
      ),
    );
  }
}

/// Menampilkan bukti layar penuh, bisa dicubit untuk memperbesar.
Future<void> showProofViewer(BuildContext context, {Uint8List? bytes, String? name}) => Navigator.of(context).push(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => _ProofViewer(bytes: bytes, name: name)),
    );

class _ProofViewer extends StatelessWidget {
  final Uint8List? bytes;
  final String? name;
  const _ProofViewer({this.bytes, this.name});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        leading: IconButton(tooltip: 'Tutup', icon: const Icon(LucideIcons.x), onPressed: () => Navigator.of(context).pop()),
        title: const Text('Bukti', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: InteractiveViewer(
        maxScale: 5,
        child: SizedBox.expand(child: ProofImage(bytes: bytes, name: name, fit: BoxFit.contain)),
      ),
    );
  }
}
