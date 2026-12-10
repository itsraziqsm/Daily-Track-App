import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/schedule_provider.dart';
import '../theme/app_theme.dart';
import '../theme/app_themes.dart';
import '../theme/theme_objects.dart';
import '../widgets/theme_page_indicator.dart';
import '../widgets/theme_preview_card.dart';

/// Gradasi latar layar Pilih tema, dari atas ke bawah. Masih keputusan visual
/// yang perlu dinilai di perangkat, jadi dikumpulkan di satu tempat.
List<Color> themePickerBackground(AppColors c) => [c.bg, c.yellowChipBg];

/// Lebar acuan desain; ukuran kartu dan objek diskalakan darinya.
const _designWidth = 400.0;

/// Tinggi acuan desain (rasio layar 1 : 2,166).
const _designHeight = 866.0;

/// Satu halaman carousel: id yang disimpan, nama, keterangan, dan palet
/// pratinjaunya.
class _Page {
  final String id;
  final String name;
  final String description;
  final AppColors colors;
  final ThemeObjectPainter object;

  const _Page({required this.id, required this.name, required this.description, required this.colors, required this.object});
}

/// Layar penuh pemilih tema: satu tema per halaman, dan seluruh layar ikut
/// berganti warna saat digeser. Tema baru disimpan hanya lewat "Pakai";
/// panah kembali menutup layar tanpa mengubah apa pun.
class ThemePickerScreen extends StatefulWidget {
  const ThemePickerScreen({super.key});

  @override
  State<ThemePickerScreen> createState() => _ThemePickerScreenState();
}

class _ThemePickerScreenState extends State<ThemePickerScreen> {
  late final String _current;
  late final PageController _controller;

  /// Indeks tema yang tampil di [_pages].
  late int _index;

  /// Carousel tanpa ujung: halaman ke-n menampilkan tema `n % jumlah`.
  /// Dimulai jauh dari nol supaya bisa digeser ke kiri tanpa batas.
  static const _loops = 1000;

  @override
  void initState() {
    super.initState();
    _current = context.read<ScheduleProvider>().themeId;
    final ids = [AppThemes.system, for (final t in AppThemes.all) t.id];
    _index = math.max(0, ids.indexOf(_current));
    _controller = PageController(initialPage: _loops * ids.length + _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Halaman "Ikuti perangkat" memakai Sol atau Luna sesuai kecerahan
  /// perangkat saat ini, lalu semua tema.
  List<_Page> _pages(BuildContext context) {
    final device = MediaQuery.platformBrightnessOf(context) == Brightness.dark ? AppThemes.luna : AppThemes.sol;
    return [
      _Page(
        id: AppThemes.system,
        name: themeLabel(AppThemes.system),
        description: 'Sekarang: ${device.name}',
        colors: device.colors,
        object: device.objectPainter,
      ),
      for (final t in AppThemes.all) _Page(id: t.id, name: t.name, description: t.description, colors: t.colors, object: t.objectPainter),
    ];
  }

  Future<void> _apply(String id) async {
    final navigator = Navigator.of(context);
    if (id != _current) await context.read<ScheduleProvider>().setTheme(id);
    navigator.pop();
  }

  /// Pindah [delta] halaman dari halaman yang sedang tampil.
  void _goBy(int delta, bool reduceMotion) {
    if (delta == 0) return;
    final target = (_controller.page ?? _controller.initialPage.toDouble()).round() + delta;
    if (reduceMotion) {
      _controller.jumpToPage(target);
    } else {
      _controller.animateToPage(target, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = _pages(context);
    final page = pages[_index];
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : const Duration(milliseconds: 250);

    return AnimatedTheme(
      data: buildAppTheme(page.colors),
      duration: duration,
      child: Builder(
        builder: (context) {
          final c = AppColors.of(context);
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: themePickerBackground(c),
              ),
            ),
            child: Scaffold(
              backgroundColor: Colors.transparent,
              extendBodyBehindAppBar: true,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                leading: IconButton(
                  tooltip: 'Kembali',
                  icon: Icon(LucideIcons.arrowLeft, size: 22, color: c.ink),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                title: Text(
                  'Pilih tema',
                  style: TextStyle(fontFamily: AppFonts.title, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: c.ink),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: _ApplyButton(onTap: () => _apply(page.id)),
                  ),
                ],
              ),
              body: LayoutBuilder(
                builder: (context, box) {
                  final size = box.biggest;
                  final scale = math.min(size.width / _designWidth, size.height / _designHeight);
                  final bottomInset = MediaQuery.paddingOf(context).bottom;
                  return Stack(
                    children: [
                      // Objek tema di belakang kartu; berganti dengan pudar
                      // saat tema berpindah.
                      Positioned.fill(
                        child: AnimatedSwitcher(
                          duration: duration,
                          child: CustomPaint(
                            key: ValueKey(page.id),
                            painter: page.object(c),
                            size: size,
                          ),
                        ),
                      ),
                      PageView.builder(
                        controller: _controller,
                        onPageChanged: (i) => setState(() => _index = i % pages.length),
                        itemBuilder: (context, i) {
                          final p = pages[i % pages.length];
                          return Stack(
                            children: [
                              Positioned(
                                top: size.height * 0.29,
                                left: 0,
                                right: 0,
                                child: Center(
                                  child: ThemePreviewCard(
                                    colors: p.colors,
                                    name: p.name,
                                    description: p.description,
                                    inUse: p.id == _current,
                                    scale: scale,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: bottomInset + 32,
                        child: Center(
                          child: ThemePageIndicator(
                            controller: _controller,
                            count: pages.length,
                            maxWidth: size.width - 32,
                            duration: duration,
                            labels: [for (final p in pages) p.name],
                            onTap: (d) => _goBy(d, reduceMotion),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Tombol "Pakai" di app bar: kaca tipis dengan garis tepi warna kartu.
class _ApplyButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ApplyButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        // Area sentuh setinggi 48 dp; tombolnya sendiri 36 dp.
        child: Container(
          height: 48,
          alignment: Alignment.center,
          child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.ink.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.card, width: 1.5),
          ),
          child: Text('Pakai', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink)),
          ),
        ),
      ),
    );
  }
}
