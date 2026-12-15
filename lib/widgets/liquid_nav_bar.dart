import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Satu tab di [LiquidNavBar].
typedef LiquidNavItem = ({IconData icon, String tooltip});

/// Navbar ikon dengan pil aktif yang mengalir seperti setetes cairan:
///
/// - **Ketuk tab**: tepi depan pil berlari duluan sampai pil menutupi tab
///   asal dan tujuan sambil menipis, lalu tepi belakang menyusul dengan
///   pantulan kenyal kecil sebelum diam.
/// - **Geser halaman dengan jari**: pil mengikuti jari dengan gerak cairan
///   yang sama (tepi depan mendahului, menipis di tengah jalan), lalu bergoyang
///   pelan saat halaman berhenti.
/// - **Tekan tab lain**: pil condong sedikit ke arah tab itu (tegangan
///   permukaan); dilepas tanpa jadi pindah, pil kembali kenyal.
///
/// Ikon di bawah pil berganti warna tepat sebatas bentuk pil, termasuk saat
/// pil melar menutupi tab di antaranya. Ketukan beruntun menyambung dari
/// posisi pil saat itu. Bila animasi sistem dimatikan, pil langsung pindah.
class LiquidNavBar extends StatefulWidget {
  final PageController controller;

  /// Tab aktif.
  final int tab;
  final List<LiquidNavItem> items;
  final ValueChanged<int> onTap;

  /// True selama halaman digeser jari pengguna (bukan animasi ketukan).
  final ValueListenable<bool> dragging;

  const LiquidNavBar({super.key, required this.controller, required this.tab, required this.items, required this.onTap, required this.dragging});

  static const pillWidth = 64.0;
  static const pillHeight = 44.0;

  @override
  State<LiquidNavBar> createState() => _LiquidNavBarState();
}

/// Bentuk pil: tepi kiri, tepi kanan, dan skala tinggi.
class _Pill {
  final double left;
  final double right;
  final double scaleY;
  const _Pill(this.left, this.right, this.scaleY);

  static _Pill lerp(_Pill a, _Pill b, double t) =>
      _Pill(lerpDouble(a.left, b.left, t)!, lerpDouble(a.right, b.right, t)!, lerpDouble(a.scaleY, b.scaleY, t)!);
}

class _LiquidNavBarState extends State<LiquidNavBar> with SingleTickerProviderStateMixin {
  // Durasi mengikuti spesifikasi: melar 200 ms, menyusul 650 ms (tinggi
  // pulih dalam 500 ms).
  static const _stretch = 200;
  static const _catchUp = 650;
  static const _scaleBack = 500;
  static const _thin = 0.86;

  late final AnimationController _anim = AnimationController(vsync: this)..addListener(_tick);

  /// Fungsi bentuk pil terhadap waktu (ms) untuk animasi yang sedang jalan.
  _Pill Function(double ms)? _timeline;

  double _slot = 0;
  _Pill _pill = const _Pill(0, 0, 1);

  /// True selama jari menggeser halaman; pil mengikuti posisi halaman.
  bool _following = false;

  /// Tab yang sedang ditekan (untuk condong), atau null.
  int? _leaning;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onPage);
    widget.dragging.addListener(_onDragging);
  }

  @override
  void didUpdateWidget(LiquidNavBar old) {
    super.didUpdateWidget(old);
    // Tab berganti bukan lewat ketukan atau geseran (yang sudah punya
    // animasinya sendiri): pil tetap mengalir ke tab baru.
    if (old.tab != widget.tab && !_following && !_animating && _slot > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _flowTo(widget.tab);
      });
    }
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onPage);
      widget.controller.addListener(_onPage);
    }
    if (old.dragging != widget.dragging) {
      old.dragging.removeListener(_onDragging);
      widget.dragging.addListener(_onDragging);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onPage);
    widget.dragging.removeListener(_onDragging);
    _anim.dispose();
    super.dispose();
  }

  bool get _reduceMotion => MediaQuery.of(context).disableAnimations;

  /// Kotak pil saat diam di tab [i].
  _Pill _box(int i) {
    final left = _slot * i + (_slot - LiquidNavBar.pillWidth) / 2;
    return _Pill(left, left + LiquidNavBar.pillWidth, 1);
  }

  /// Pil saat halaman berada di posisi kontinu [page]: tepi depan mendahului
  /// (cepat di awal), tepi belakang tertinggal (cepat di akhir), dan pil
  /// menipis paling tipis di tengah jalan.
  _Pill _atPage(double page) {
    final i = page.floor().clamp(0, widget.items.length - 1);
    final j = math.min(i + 1, widget.items.length - 1);
    final f = (page - i).clamp(0.0, 1.0);
    final a = _box(i), b = _box(j);
    final lead = Curves.easeOutCubic.transform(f);
    final trail = Curves.easeInCubic.transform(f);
    return _Pill(
      lerpDouble(a.left, b.left, trail)!,
      lerpDouble(a.right, b.right, lead)!,
      1 - (1 - _thin) * math.sin(math.pi * f),
    );
  }

  void _run(Duration duration, _Pill Function(double ms) timeline) {
    _anim.stop();
    if (_reduceMotion) {
      setState(() => _pill = timeline(duration.inMilliseconds.toDouble()));
      return;
    }
    _timeline = timeline;
    _anim
      ..duration = duration
      ..forward(from: 0);
  }

  void _tick() {
    final timeline = _timeline;
    if (timeline == null) return;
    setState(() => _pill = timeline(_anim.value * _anim.duration!.inMilliseconds));
    if (_anim.isCompleted) _timeline = null;
  }

  bool get _animating => _anim.isAnimating;

  /// Dari bentuk pil saat ini ke tab [to]: melar menutupi keduanya sambil
  /// menipis, lalu menyusul dengan pantulan kenyal.
  void _flowTo(int to) {
    final start = _pill;
    final end = _box(to);
    final stretched = _Pill(math.min(start.left, end.left), math.max(start.right, end.right), _thin);
    const stretchCurve = Curves.easeInQuad;
    const catchCurve = ElasticOutCurve(0.6);
    const scaleCurve = ElasticOutCurve(0.4);
    _run(const Duration(milliseconds: _stretch + _catchUp), (ms) {
      if (ms <= _stretch) return _Pill.lerp(start, stretched, stretchCurve.transform(ms / _stretch));
      final t = ms - _stretch;
      final x = catchCurve.transform((t / _catchUp).clamp(0.0, 1.0));
      final s = scaleCurve.transform((t / _scaleBack).clamp(0.0, 1.0));
      return _Pill(
        lerpDouble(stretched.left, end.left, x)!,
        lerpDouble(stretched.right, end.right, x)!,
        lerpDouble(_thin, 1, s)!,
      );
    });
  }

  /// Goyangan kecil saat halaman yang digeser berhenti di tab [tab].
  void _settle(int tab) {
    final start = _pill;
    final end = _box(tab);
    const curve = ElasticOutCurve(0.5);
    _run(const Duration(milliseconds: 600), (ms) {
      final t = curve.transform(ms / 600);
      return _Pill(
        lerpDouble(start.left, end.left, t)!,
        lerpDouble(start.right, end.right, t)!,
        lerpDouble(math.min(start.scaleY, 0.92), 1, t)!,
      );
    });
  }

  void _onPage() {
    if (!_following || !widget.controller.hasClients) return;
    final page = widget.controller.page;
    if (page != null) setState(() => _pill = _atPage(page));
  }

  void _onDragging() {
    if (widget.dragging.value) {
      _anim.stop();
      _timeline = null;
      _leaning = null;
      _following = true;
    } else if (_following) {
      _following = false;
      final page = widget.controller.hasClients ? widget.controller.page : null;
      _settle(page?.round() ?? widget.tab);
    }
  }

  void _lean(int i) {
    if (_animating || _following || i == widget.tab) return;
    _leaning = i;
    final box = _box(widget.tab);
    final dir = i > widget.tab ? 1.0 : -1.0;
    final target = _Pill(box.left + 5 * dir, box.right + 5 * dir + 6, 1);
    final start = _pill;
    _run(const Duration(milliseconds: 350), (ms) => _Pill.lerp(start, target, Curves.easeOutQuad.transform(ms / 350)));
  }

  void _unlean() {
    if (_leaning == null) return;
    _leaning = null;
    if (_following) return;
    final start = _pill;
    final end = _box(widget.tab);
    const curve = ElasticOutCurve(0.5);
    _run(const Duration(milliseconds: 600), (ms) => _Pill.lerp(start, end, curve.transform(ms / 600)));
  }

  void _tap(int i) {
    _leaning = null;
    if (i != widget.tab) _flowTo(i);
    widget.onTap(i);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final idle = c.bg.withValues(alpha: 0.62);
    return SizedBox(
      height: LiquidNavBar.pillHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slot = constraints.maxWidth / widget.items.length;
          if (slot != _slot) {
            // Ukuran berubah (pertama kali tampil, rotasi): pil langsung
            // ditempatkan tanpa animasi.
            _slot = slot;
            _anim.stop();
            _timeline = null;
            _pill = _box(widget.tab);
          }
          final h = LiquidNavBar.pillHeight * _pill.scaleY;
          final rect = Rect.fromLTRB(_pill.left, (LiquidNavBar.pillHeight - h) / 2, _pill.right, (LiquidNavBar.pillHeight + h) / 2);
          final shape = RRect.fromRectAndRadius(rect, Radius.circular(h / 2));

          Widget icons(Color color) => Row(
                children: [
                  for (final item in widget.items)
                    Expanded(child: Center(child: Icon(item.icon, size: 22, color: color))),
                ],
              );

          return Stack(
            children: [
              // Pil dengan kedalaman tipis seperti kaca: kilau di tepi atas,
              // bayangan di dalam bagian bawah, dan bayangan jatuh.
              Positioned.fromRect(
                rect: rect,
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(h / 2),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.45), offset: const Offset(0, 6), blurRadius: 14, spreadRadius: -6)],
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(h / 2),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0, 0.08, 0.6, 1],
                        colors: [
                          Colors.white.withValues(alpha: 0.22),
                          Colors.white.withValues(alpha: 0),
                          Colors.black.withValues(alpha: 0),
                          Colors.black.withValues(alpha: 0.14),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Ikon pudar di luar pil, ikon aktif tepat sebatas bentuk pil.
              IgnorePointer(child: icons(idle)),
              IgnorePointer(
                child: ClipRRect(clipper: _ShapeClipper(shape), child: icons(c.tabActive)),
              ),
              Row(
                children: [
                  for (var i = 0; i < widget.items.length; i++)
                    Expanded(
                      child: Tooltip(
                        message: widget.items[i].tooltip,
                        child: Semantics(
                          selected: widget.tab == i,
                          button: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapDown: (_) => _lean(i),
                            onTapCancel: _unlean,
                            onTap: () => _tap(i),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ShapeClipper extends CustomClipper<RRect> {
  final RRect shape;
  const _ShapeClipper(this.shape);

  @override
  RRect getClip(Size size) => shape;

  @override
  bool shouldReclip(_ShapeClipper old) => old.shape != shape;
}
