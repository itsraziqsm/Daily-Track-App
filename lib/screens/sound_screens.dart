import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/notification_sound.dart';
import '../providers/sound_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/choice_row.dart';
import '../widgets/section_parts.dart';
import '../widgets/sheet_parts.dart';

/// Menambah nada lewat pemilih sistem atau unggahan; galat tampil sebagai
/// snackbar.
Future<void> addSound(BuildContext context, SoundSource source) async {
  final messenger = ScaffoldMessenger.of(context);
  final sounds = context.read<SoundProvider>();
  final error = await switch (source) {
    SoundSource.system => sounds.pickSystem(),
    SoundSource.upload => sounds.pickFile(),
  };
  if (error != null) messenger.showSnackBar(SnackBar(content: Text(error)));
}

/// Sheet "Nada dering": memilih nada bawaan, nada dari pustaka, atau
/// menambah nada baru.
Future<void> showSoundSheet(BuildContext context) async {
  final source = await showModalBottomSheet<SoundSource>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) {
      final sounds = sheetContext.watch<SoundProvider>();
      Widget choice(String? uri, String label, String sub, IconData icon) => Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: ChoiceRow(
              label: label,
              sub: sub,
              icon: icon,
              selected: sounds.activeUri == uri,
              onTap: () {
                sounds.select(uri);
                Navigator.of(sheetContext).pop();
              },
            ),
          );
      return SheetScaffold(
        children: [
          const SheetTitle('Nada dering', subtitle: 'Berlaku untuk semua notifikasi GroU'),
          const SizedBox(height: 16),
          choice(null, SoundProvider.defaultTitle, 'Nada notifikasi dari pengaturan ponsel', LucideIcons.smartphone),
          for (final s in sounds.library) choice(s.uri, s.title, s.source.label, s.source.icon),
          const SizedBox(height: 9),
          const SheetLabel('TAMBAH NADA'),
          for (final source in SoundSource.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: ChoiceRow(
                label: source.action,
                sub: source.actionHint,
                icon: source.icon,
                onTap: () => Navigator.of(sheetContext).pop(source),
              ),
            ),
        ],
      );
    },
  );
  if (source != null && context.mounted) await addSound(context, source);
}

extension SoundSourceInfo on SoundSource {
  String get label => switch (this) {
        SoundSource.system => 'Nada sistem',
        SoundSource.upload => 'Diunggah',
      };

  String get action => switch (this) {
        SoundSource.system => 'Pilih dari nada sistem',
        SoundSource.upload => 'Unggah file audio',
      };

  String get actionHint => switch (this) {
        SoundSource.system => 'Nada notifikasi yang sudah ada di ponsel',
        SoundSource.upload => 'MP3, OGG, WAV, atau M4A dari penyimpanan',
      };

  IconData get icon => switch (this) {
        SoundSource.system => LucideIcons.bellRing,
        SoundSource.upload => LucideIcons.music,
      };
}

/// Halaman "Pustaka nada dering": nada yang pernah diunggah atau dipilih.
/// Bisa diputar, dipakai, atau dihapus.
class SoundLibraryScreen extends StatefulWidget {
  const SoundLibraryScreen({super.key});

  @override
  State<SoundLibraryScreen> createState() => _SoundLibraryScreenState();
}

class _SoundLibraryScreenState extends State<SoundLibraryScreen> {
  late final SoundProvider _sounds;

  @override
  void initState() {
    super.initState();
    // Disimpan sekarang: context tidak boleh dipakai lagi di dispose().
    _sounds = context.read<SoundProvider>();
  }

  @override
  void dispose() {
    _sounds.stopPreview();
    super.dispose();
  }

  Future<void> _remove(NotificationSound sound) async {
    final sounds = context.read<SoundProvider>();
    final inUse = sounds.activeUri == sound.uri;
    final message = [
      if (sound.source == SoundSource.upload) 'Salinan file di folder Notifications/GroU ikut dihapus.',
      if (inUse) 'Nada ini sedang dipakai; notifikasi kembali memakai nada bawaan perangkat.',
      if (sound.source == SoundSource.system && !inUse) 'Nada sistemnya tetap ada di ponsel.',
    ].join(' ');
    final ok = await showConfirmDialog(
      context,
      title: 'Hapus "${sound.title}"?',
      message: message,
      actions: const {'delete': 'Hapus'},
    );
    if (ok == 'delete') await sounds.remove(sound);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final sounds = context.watch<SoundProvider>();
    final library = sounds.library;

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(
          'Pustaka nada dering',
          style: TextStyle(fontFamily: AppFonts.title, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: c.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 30),
        children: [
          Row(
            children: [
              for (final (i, source) in SoundSource.values.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _AddButton(
                    label: source == SoundSource.system ? 'Nada sistem' : 'Unggah file',
                    icon: source == SoundSource.system ? LucideIcons.bellRing : LucideIcons.upload,
                    onTap: () => addSound(context, source),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 22),
          SectionLabel('TERSIMPAN', trailing: library.isEmpty ? null : '${library.length} nada'),
          _SoundTile(
            title: SoundProvider.defaultTitle,
            sub: 'Nada notifikasi dari pengaturan ponsel',
            icon: LucideIcons.smartphone,
            active: sounds.activeUri == null,
            playing: sounds.previewing == '',
            onTap: () => sounds.select(null),
            onPlay: () => sounds.togglePreview(null),
          ),
          for (final s in library)
            _SoundTile(
              title: s.title,
              sub: s.source.label,
              icon: s.source.icon,
              active: sounds.activeUri == s.uri,
              playing: sounds.previewing == s.uri,
              onTap: () => sounds.select(s.uri),
              onPlay: () => sounds.togglePreview(s.uri),
              onDelete: () => _remove(s),
            ),
          const SizedBox(height: 6),
          SectionHint(
            library.isEmpty
                ? 'Nada yang kamu unggah atau pilih dari nada sistem akan tersimpan di sini, jadi mudah dipakai lagi.'
                : 'Ketuk nada untuk memakainya. File yang diunggah disalin ke folder Notifications/GroU di ponsel.',
          ),
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _AddButton({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: c.card,
          border: Border.all(color: c.line, width: 1.5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: c.ink),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.ink)),
          ],
        ),
      ),
    );
  }
}

class _SoundTile extends StatelessWidget {
  final String title;
  final String sub;
  final IconData icon;
  final bool active;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final VoidCallback? onDelete;

  const _SoundTile({
    required this.title,
    required this.sub,
    required this.icon,
    required this.active,
    required this.playing,
    required this.onTap,
    required this.onPlay,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
          decoration: BoxDecoration(
            color: active ? c.cardWarm : c.card,
            border: Border.all(color: active ? c.yellowBorder2 : c.line, width: 1.5),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Icon(icon, size: 19, color: c.inkMuted3),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: c.ink),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      active ? '$sub · Dipakai' : sub,
                      style: TextStyle(
                        fontFamily: AppFonts.subtitle,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: active ? c.orangeChipInk : c.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onPlay,
                tooltip: playing ? 'Hentikan' : 'Putar',
                icon: Icon(playing ? LucideIcons.square : LucideIcons.play, size: 18, color: c.ink),
              ),
              if (onDelete != null)
                IconButton(
                  onPressed: onDelete,
                  tooltip: 'Hapus',
                  icon: Icon(LucideIcons.trash2, size: 18, color: c.inkMuted),
                )
              else
                const SizedBox(width: 48),
            ],
          ),
        ),
      ),
    );
  }
}
