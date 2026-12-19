import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:grou_widget/grou_widget.dart';
import 'package:provider/provider.dart';

import '../models/finance.dart';

import '../providers/agenda_provider.dart';
import '../providers/finance_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/sound_provider.dart';
import '../providers/target_provider.dart';
import '../services/app_lock.dart';
import '../services/home_widget_sync.dart';
import '../theme/app_theme.dart';
import '../widgets/app_frame.dart';
import '../widgets/finance_sheets.dart';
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

  late final ScheduleProvider _schedule;
  late final AppLock _lock;

  @override
  void initState() {
    super.initState();
    _schedule = context.read<ScheduleProvider>();
    _lock = context.read<AppLock>();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _schedule.addListener(_syncWidget);
      _lock.addListener(_syncWidget);
      GrouWidget.setActionListener(_takeWidgetAction);
      await Future.wait([
        _schedule.load(),
        context.read<AgendaProvider>().load(),
        context.read<TargetProvider>().load(),
        context.read<FinanceProvider>().load(),
        context.read<SoundProvider>().load(),
      ]);
      // Aplikasi dibuka dari widget.
      await _takeWidgetAction();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tema berganti: warna widget ikut.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncWidget());
  }

  @override
  void dispose() {
    _schedule.removeListener(_syncWidget);
    _lock.removeListener(_syncWidget);
    GrouWidget.setActionListener(null);
    _pageController.dispose();
    _dragging.dispose();
    super.dispose();
  }

  /// Widget layar utama mengikuti jadwal, status hari ini, tema, dan kunci.
  void _syncWidget() {
    if (!mounted || _schedule.templates.isEmpty) return;
    HomeWidgetSync.instance.sync(
      schedule: _schedule,
      colors: AppColors.of(context),
      locked: _lock.enabled && _lock.scope == LockScope.all,
    );
  }

  /// Menjalankan aksi dari ketukan widget, bila ada.
  Future<void> _takeWidgetAction() async {
    final action = await GrouWidget.takeLaunchAction();
    if (action == null || !mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    switch (action) {
      case GrouWidget.openToday:
        _goToTab(0);
      case GrouWidget.quickExpense:
        await _quickExpense();
    }
  }

  /// Widget "Catat pengeluaran": tab Keuangan lalu formulir pengeluaran.
  /// Kunci tetap berlaku — layar kunci aplikasi dan kunci Keuangan dibuka
  /// dulu, sama seperti membuka tab itu dengan tangan.
  Future<void> _quickExpense() async {
    _goToTab(3);
    await WidgetsBinding.instance.endOfFrame;
    if (_lock.lockedAtLaunch) {
      final unlocked = Completer<void>();
      void listener() {
        if (!_lock.lockedAtLaunch && !unlocked.isCompleted) unlocked.complete();
      }

      _lock.addListener(listener);
      await unlocked.future;
      _lock.removeListener(listener);
    }
    if (!mounted || !await ensureUnlocked(context, LockArea.finance) || !mounted) return;
    final finance = context.read<FinanceProvider>();
    await showFinanceEntrySheet(context, kind: FinanceEntryKind.expense, date: finance.today);
  }

  void _goToTab(int index) {
    setState(() => _tab = index);
    if (!_pageController.hasClients) return;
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(framePad, frameTopGap, framePad, 0),
            child: ClipRRect(borderRadius: BorderRadius.circular(frameRadius), child: content),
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
