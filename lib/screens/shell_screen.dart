import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/agenda_provider.dart';
import '../providers/finance_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/sound_provider.dart';
import '../providers/target_provider.dart';
import '../services/app_lock.dart';
import '../theme/app_theme.dart';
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
    return Scaffold(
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
      bottomNavigationBar: Container(
        height: 64,
        decoration: BoxDecoration(
          color: c.card,
          border: Border(top: BorderSide(color: c.line)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              for (var i = 0; i < _tabIcons.length; i++)
                Expanded(
                  child: Tooltip(
                    message: _tabIcons[i].tooltip,
                    child: GestureDetector(
                      onTap: () => _goToTab(i),
                      behavior: HitTestBehavior.opaque,
                      child: Center(
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutBack,
                          scale: _tab == i ? 1.08 : 1,
                          child: Icon(
                            _tabIcons[i].icon,
                            size: 24,
                            color: _tab == i ? c.tabActive : c.navIdle,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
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
