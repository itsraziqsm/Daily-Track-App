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
  int _tab = 0;

  static const _tabIcons = [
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
    // Bingkai sewarna navbar mengelilingi seluruh layar; isi aplikasi (app
    // bar + halaman) berada di panel bersudut bulat di dalamnya.
    final frameDark = ThemeData.estimateBrightnessForColor(c.ink) == Brightness.dark;
    final content = Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        toolbarHeight: 48,
        actions: [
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
                    Icon(LucideIcons.bell, size: 21, color: c.ink),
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
            padding: const EdgeInsets.only(right: 14),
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
                  child: Icon(LucideIcons.circleUserRound, size: 22, color: c.ink),
                ),
              ),
            ),
          ),
        ],
      ),
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) => setState(() => _tab = index),
        children: const [
          _KeepAlive(child: HomeTab()),
          _KeepAlive(child: LockedArea(area: LockArea.agenda, child: AgendaTab())),
          _KeepAlive(child: LockedArea(area: LockArea.target, child: TargetTab())),
          _KeepAlive(child: LockedArea(area: LockArea.finance, child: FinanceTab())),
        ],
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(framePad, frameTopGap, framePad, 0),
            child: ClipRRect(borderRadius: BorderRadius.circular(frameRadius), child: content),
          ),
        ),
        bottomNavigationBar: _BottomNav(
          controller: _pageController,
          tab: _tab,
          items: _tabIcons,
          onTap: _goToTab,
        ),
      ),
    );
  }
}

/// Bar navigasi bawah di bingkai berwarna tinta tema, hanya ikon. Tab aktif ditandai pil terang yang ikut bergeser mengikuti
/// geseran halaman.
class _BottomNav extends StatelessWidget {
  final PageController controller;
  final int tab;
  final List<({IconData icon, String tooltip})> items;
  final ValueChanged<int> onTap;

  const _BottomNav({required this.controller, required this.tab, required this.items, required this.onTap});

  static const _pillWidth = 64.0;
  static const _pillHeight = 44.0;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final bottom = MediaQuery.of(context).viewPadding.bottom;
    final idle = c.bg.withValues(alpha: 0.62);
    // Duduk di bingkai di bawah panel isi, tanpa latar sendiri.
    return Padding(
      padding: EdgeInsets.fromLTRB(framePad, (frameNavHeight - _pillHeight) / 2, framePad, (frameNavHeight - _pillHeight) / 2 + bottom),
      child: SizedBox(
        height: _pillHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slot = constraints.maxWidth / items.length;
            return AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                // Posisi halaman yang kontinu, supaya pil ikut bergerak saat
                // halaman digeser dengan jari.
                final page = controller.hasClients && controller.position.hasContentDimensions ? controller.page ?? tab.toDouble() : tab.toDouble();
                return Stack(
                  children: [
                    Positioned(
                      left: slot * page + (slot - _pillWidth) / 2,
                      top: 0,
                      width: _pillWidth,
                      height: _pillHeight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(99)),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < items.length; i++)
                          Expanded(
                            child: Tooltip(
                              message: items[i].tooltip,
                              child: Semantics(
                                selected: tab == i,
                                button: true,
                                child: GestureDetector(
                                  onTap: () => onTap(i),
                                  behavior: HitTestBehavior.opaque,
                                  child: Center(
                                    child: Icon(
                                      items[i].icon,
                                      size: 22,
                                      color: Color.lerp(c.tabActive, idle, (page - i).abs().clamp(0.0, 1.0)),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            );
          },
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
