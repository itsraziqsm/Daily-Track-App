import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// Bingkai halaman utama dan transisi "masuk ke aplikasi": subpage yang dibuka
// dari halaman utama muncul tepat di panel isi lalu mengembang memenuhi
// layar; saat ditutup ia menyusut kembali ke panel.

/// Tebal bingkai di kiri dan kanan layar.
const framePad = 6.0;

/// Tinggi bingkai atas di bawah status bar, tempat tombol notifikasi dan
/// pengaturan.
const frameTopBar = 48.0;

/// Sudut bawah panel isi.
const frameRadius = 28.0;

/// Sudut atas panel isi, lebih kecil supaya rapi di bawah tombol bingkai atas.
const frameTopRadius = 14.0;

/// Bentuk sudut panel isi.
const frameBorderRadius = BorderRadius.vertical(top: Radius.circular(frameTopRadius), bottom: Radius.circular(frameRadius));

/// Tinggi isi navbar di bingkai bawah (pil 44 + jarak 8 atas-bawah), di luar
/// ruang gestur sistem.
const frameNavHeight = 60.0;

/// Letak panel isi halaman utama di layar.
Rect framePanelRect(MediaQueryData mq) {
  final size = mq.size;
  final pad = mq.viewPadding;
  return Rect.fromLTRB(framePad, pad.top + frameTopBar, size.width - framePad, size.height - frameNavHeight - pad.bottom);
}

/// Mencatat halaman mana yang dibuka langsung dari halaman utama (rute
/// pertama), supaya hanya halaman itu yang mengembang dari panel.
class FrameRouteObserver extends NavigatorObserver {
  static final instance = FrameRouteObserver._();
  FrameRouteObserver._();

  final _fromHome = Expando<bool>();

  bool isFromHome(Route<dynamic> route) => _fromHome[route] ?? false;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null && previousRoute.isFirst) _fromHome[route] = true;
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute != null && oldRoute != null && isFromHome(oldRoute)) _fromHome[newRoute] = true;
  }
}

/// Transisi halaman aplikasi:
/// - dari halaman utama: panel isi mengembang memenuhi layar, isi memudar
///   masuk; kebalikannya saat kembali;
/// - halaman di atas subpage: memudar sambil sedikit membesar.
///
/// Tanpa geser samping, jadi kesannya masuk ke dalam, bukan berpindah.
class FramePageTransitionsBuilder extends PageTransitionsBuilder {
  const FramePageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 380);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 320);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.of(context).disableAnimations) return child;
    if (FrameRouteObserver.instance.isFromHome(route) && !route.fullscreenDialog) {
      return _ExpandFromPanel(animation: animation, child: child);
    }
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(curved), child: child),
    );
  }
}

class _ExpandFromPanel extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;

  const _ExpandFromPanel({required this.animation, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final mq = MediaQuery.of(context);
    final panel = framePanelRect(mq);
    final full = Offset.zero & mq.size;
    final grow = CurvedAnimation(parent: animation, curve: Curves.easeInOutCubicEmphasized, reverseCurve: Curves.easeInOutCubic.flipped);
    // Isi baru tampil setelah panel cukup lebar, dan hilang lebih dulu saat
    // kembali, supaya yang terlihat bergerak adalah panelnya.
    final fade = CurvedAnimation(parent: animation, curve: const Interval(0.3, 0.8, curve: Curves.easeOut), reverseCurve: const Interval(0.45, 1, curve: Curves.easeIn));
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = grow.value;
        final rect = Rect.lerp(panel, full, t)!;
        final top = Radius.circular(lerpDouble(frameTopRadius, 0, t)!);
        final bottom = Radius.circular(lerpDouble(frameRadius, 0, t)!);
        return ClipPath(
          clipper: _RRectClipper(RRect.fromRectAndCorners(rect, topLeft: top, topRight: top, bottomLeft: bottom, bottomRight: bottom)),
          child: ColoredBox(
            color: c.bg,
            child: Opacity(opacity: fade.value, child: child),
          ),
        );
      },
    );
  }
}

class _RRectClipper extends CustomClipper<Path> {
  final RRect rrect;
  const _RRectClipper(this.rrect);

  @override
  Path getClip(Size size) => Path()..addRRect(rrect);

  @override
  bool shouldReclip(_RRectClipper old) => old.rrect != rrect;
}
