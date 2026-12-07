import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../services/app_lock.dart';
import '../theme/app_theme.dart';
import '../widgets/choice_row.dart';
import '../widgets/lock_screen.dart';
import '../widgets/section_parts.dart';
import '../widgets/sheet_parts.dart';

/// Halaman "Autentikasi" (Pengaturan → Keamanan): bagian mana yang dikunci,
/// kode, dan biometrik.
class AuthSettingsScreen extends StatefulWidget {
  const AuthSettingsScreen({super.key});

  @override
  State<AuthSettingsScreen> createState() => _AuthSettingsScreenState();
}

class _AuthSettingsScreenState extends State<AuthSettingsScreen> {
  bool? _biometricAvailable;

  @override
  void initState() {
    super.initState();
    context.read<AppLock>().biometrics.isAvailable().then((ok) {
      if (mounted) setState(() => _biometricAvailable = ok);
    });
  }

  /// Mengubah cakupan. Mengaktifkan kunci untuk pertama kali meminta metode
  /// dipilih dan kode/pola dibuat dulu; bila dibatalkan, cakupan tidak
  /// berubah.
  Future<void> _setScope(LockScope scope) async {
    final lock = context.read<AppLock>();
    if (scope != LockScope.none && !lock.hasSecret) {
      final method = await _pickMethod(lock.method);
      if (method == null || !mounted || !await showCreateSecretScreen(context, method)) return;
    }
    if (scope == LockScope.selected && lock.areas.isEmpty) await lock.setAreas(LockArea.values.toSet());
    await lock.setScope(scope);
  }

  Future<void> _toggleArea(LockArea area) async {
    final lock = context.read<AppLock>();
    final areas = {...lock.areas};
    areas.contains(area) ? areas.remove(area) : areas.add(area);
    await lock.setAreas(areas);
    // Tanpa satu bagian pun, "Pilih bagian" sama dengan tidak ada kunci.
    if (areas.isEmpty) await lock.setScope(LockScope.none);
  }

  /// Mengganti kode/pola dengan metode yang sama, atau dengan [method] lain.
  /// Kode/pola lama harus dimasukkan dulu.
  Future<void> _changeSecret([LockMethod? method]) async {
    final lock = context.read<AppLock>();
    final target = method ?? lock.method;
    if (lock.hasSecret && !await showUnlockScreen(context, reason: 'Masukkan ${lock.method.noun} lama dulu')) return;
    if (!mounted) return;
    await showCreateSecretScreen(
      context,
      target,
      title: switch (target) {
        LockMethod.pin => lock.hasSecret ? 'Kode baru' : 'Buat kode baru',
        LockMethod.pattern => lock.hasSecret ? 'Pola baru' : 'Buat pola baru',
      },
    );
  }

  Future<void> _changeMethod() async {
    final lock = context.read<AppLock>();
    final method = await _pickMethod(lock.method);
    if (method == null || (method == lock.method && lock.hasSecret)) return;
    await _changeSecret(method);
  }

  /// Sheet pilihan metode kunci; null bila ditutup.
  Future<LockMethod?> _pickMethod(LockMethod current) {
    return showModalBottomSheet<LockMethod>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => SheetScaffold(
        children: [
          const SheetTitle('Metode kunci', subtitle: 'Dipakai untuk membuka GroU; biometrik bisa ditambahkan di atasnya'),
          const SizedBox(height: 16),
          for (final m in LockMethod.values) ...[
            ChoiceRow(
              label: m.label,
              sub: m.description,
              icon: m == LockMethod.pin ? LucideIcons.rectangleEllipsis : LucideIcons.grip,
              selected: m == current,
              onTap: () => Navigator.of(context).pop(m),
            ),
            const SizedBox(height: 9),
          ],
        ],
      ),
    );
  }

  Future<void> _toggleBiometric(bool on) async {
    final lock = context.read<AppLock>();
    if (on && !await lock.biometrics.authenticate('Aktifkan biometrik untuk GroU')) return;
    await lock.setBiometric(on);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final lock = context.watch<AppLock>();
    final scope = lock.hasSecret ? lock.scope : LockScope.none;

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(
          'Autentikasi',
          style: TextStyle(fontFamily: AppFonts.title, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: c.ink),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 30),
        children: [
          const SectionLabel('KUNCI APLIKASI'),
          for (final s in LockScope.values) ...[
            ChoiceRow(
              label: s.label,
              sub: s.description,
              selected: scope == s,
              radio: true,
              onTap: () => _setScope(s),
            ),
            if (s == LockScope.selected && scope == LockScope.selected)
              Padding(
                padding: const EdgeInsets.only(left: 18, top: 2, bottom: 4),
                child: Column(
                  children: [
                    for (final a in LockArea.values)
                      ChoiceRow(
                        label: a.label,
                        selected: lock.areas.contains(a),
                        radio: false,
                        dense: true,
                        onTap: () => _toggleArea(a),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 14),
          const SectionLabel('METODE'),
          ChoiceRow(
            label: 'Ubah metode',
            sub: 'Sekarang: ${lock.method.label}',
            icon: lock.method == LockMethod.pin ? LucideIcons.rectangleEllipsis : LucideIcons.grip,
            onTap: _changeMethod,
          ),
          const SizedBox(height: 8),
          ChoiceRow(
            label: '${lock.hasSecret ? 'Ubah' : 'Buat'} ${lock.method.noun}',
            sub: '${lock.method.description} · selalu bisa dipakai, juga saat biometrik gagal',
            icon: LucideIcons.keyRound,
            onTap: _changeSecret,
          ),
          const SizedBox(height: 8),
          ChoiceRow(
            label: 'Biometrik',
            sub: switch (_biometricAvailable) {
              null => 'Memeriksa sensor…',
              false => 'Tidak tersedia: perangkat tanpa sensor, atau belum ada sidik jari/wajah terdaftar',
              true => lock.hasSecret ? 'Sidik jari atau wajah, dengan ${lock.method.noun} sebagai cadangan' : 'Buat kode atau pola dulu sebagai cadangan',
            },
            icon: LucideIcons.fingerprint,
            toggle: lock.biometricEnabled,
            onTap: _biometricAvailable == true && lock.hasSecret ? () => _toggleBiometric(!lock.biometricEnabled) : null,
          ),
          const SizedBox(height: 20),
          SectionHint(
            'Setelah dibuka, aplikasi tetap terbuka sampai ditinggal di latar belakang lebih dari '
            '${AppLock.relockAfter.inMinutes} menit. Kunci ini melindungi tampilan; datanya tetap tersimpan '
            'di perangkat tanpa enkripsi.',
          ),
        ],
      ),
    );
  }
}
