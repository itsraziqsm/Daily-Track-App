import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/agenda_provider.dart';
import '../providers/finance_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/sound_provider.dart';
import '../providers/target_provider.dart';
import '../services/app_lock.dart';
import '../theme/app_theme.dart';
import '../widgets/app_frame.dart';
import '../widgets/liquid_nav_bar.dart';
import '../widgets/lock_screen.dart';
import 'agenda_tab.dart';
import 'finance_tab.dart';
import 'home_tab.dart';
import 'notification_feed_screen.dart';
import 'settings_screen.dart';
import 'target_tab.dart';

/// Shell utama aplikasi: app bar + 4 tab bawah, mengikuti struktur navigasi desain.
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  final _pageController = PageController();
  final _dragging = ValueNotifier(false);
  int _tab = 0;

  static const List<LiquidNavItem> _tabIcons = [
    (icon: LucideIcons.listTodo, tooltip: 'Hari Ini'),
    (icon: LucideIcons.calendarDays, tooltip: 'Agenda'),
    (icon: LucideIcons.target, tooltip: 'Target'),
    (icon: LucideIcons.wallet, tooltip: 'Keuangan'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ScheduleProvider>().load();
      context.read<AgendaProvider>().load();
      context.read<TargetProvider>().load();
      context.read<FinanceProvider>().load();
      context.read<SoundProvider>().load();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _dragging.dispose();
    super.dispose();
  }

  void _goToTab(int index) {
    setState(() => _tab = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    // Bingkai sewarna navbar mengelilingi seluruh layar; halaman berada di
    // panel bersudut bulat di dalamnya.
    final frameDark = ThemeData.estimateBrightnessForColor(c.ink) == Brightness.dark;
    // Tombol notifikasi dan pengaturan duduk di bingkai atas, di atas panel.
    final onFrame = c.bg;
    final topBar = SizedBox(
      height: frameTopBar,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationFeedScreen()),
              ),
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: 38,
                height: 38,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(LucideIcons.bell, size: 21, color: onFrame),
                    Positioned(
                      top: 7,
                      right: 7,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: c.orange),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Semua pengaturan dibuka dari sini.
          Padding(
            padding: const EdgeInsets.only(right: framePad + 14),
            child: Tooltip(
              message: 'Pengaturan',
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(LucideIcons.circleUserRound, size: 22, color: onFrame),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final content = Scaffold(
      backgroundColor: c.bg,
      body: NotificationListener<ScrollNotification>(
        // Hanya geseran halaman oleh jari (bukan animasi ketukan tab, bukan
        // daftar di dalam halaman) yang membuat pil mengikuti posisi halaman.
        onNotification: (n) {
          if (n.depth != 0 || n.metrics.axis != Axis.horizontal) return false;
          if (n is ScrollStartNotification && n.dragDetails != null) _dragging.value = true;
          if (n is ScrollEndNotification) _dragging.value = false;
          return false;
        },
        child: PageView(
          controller: _pageController,
          onPageChanged: (index) => setState(() => _tab = index),
          children: const [
            _KeepAlive(child: HomeTab()),
            _KeepAlive(child: LockedArea(area: LockArea.agenda, child: AgendaTab())),
            _KeepAlive(child: LockedArea(area: LockArea.target, child: TargetTab())),
            _KeepAlive(child: LockedArea(area: LockArea.finance, child: FinanceTab())),
          ],
        ),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Ikon status bar dan navigasi sistem menyesuaikan warna bingkai.
      value: (frameDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: c.ink,
        systemNavigationBarIconBrightness: frameDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: c.ink,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              topBar,
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: framePad),
                  child: ClipRRect(borderRadius: BorderRadius.circular(frameRadius), child: content),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: Padding(
          padding: EdgeInsets.fromLTRB(
            framePad,
            (frameNavHeight - LiquidNavBar.pillHeight) / 2,
            framePad,
            (frameNavHeight - LiquidNavBar.pillHeight) / 2 + MediaQuery.of(context).viewPadding.bottom,
          ),
          child: LiquidNavBar(
            controller: _pageController,
            tab: _tab,
            items: _tabIcons,
            onTap: _goToTab,
            dragging: _dragging,
          ),
        ),
      ),
    );
  }
}

/// Menjaga state tiap halaman (posisi gulir, bulan terpilih) saat digeser
/// keluar-masuk viewport PageView.
class _KeepAlive extends StatefulWidget {
  final Widget child;
  const _KeepAlive({required this.child});

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
