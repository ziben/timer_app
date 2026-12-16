import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/design_system/app_feedback.dart';
import '../../core/design_system/app_surfaces.dart';
import '../../core/design_system/lazy_indexed_stack.dart';
import '../../core/navigation/app_tab_controller.dart';
import '../../providers/theme_provider.dart';
import '../../providers/timer_provider.dart';
import '../../screens/about_screen.dart';
import '../../screens/records_screen.dart';
import '../../screens/statistics_screen.dart';
import '../../screens/timer_screen.dart';
import '../../theme/app_theme.dart';
import '../../widgets/liquid_glass.dart';

/// 自适应响应壳层：窄屏采用底部悬浮胶囊导航，宽屏采用侧边 NavigationRail + 居中流式布局。
class AdaptiveShell extends StatefulWidget {
  const AdaptiveShell({super.key});

  @override
  State<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends State<AdaptiveShell> {
  AppTabController? _fallbackController;

  final List<Widget> _screens = const [
    TimerScreen(),
    StatisticsScreen(),
    RecordsScreen(),
    AboutScreen(),
  ];

  @override
  void dispose() {
    _fallbackController?.dispose();
    super.dispose();
  }

  AppTabController _resolveTabController(BuildContext context) {
    try {
      return context.watch<AppTabController>();
    } catch (_) {
      return _fallbackController ??= AppTabController();
    }
  }

  TimerProvider? _readTimer(BuildContext context) {
    try {
      return context.read<TimerProvider>();
    } catch (_) {
      return null;
    }
  }

  ThemeProvider? _readTheme(BuildContext context) {
    try {
      return context.read<ThemeProvider>();
    } catch (_) {
      return null;
    }
  }

  bool _isTextInputFocused() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    return focusContext.widget is EditableText;
  }

  void _handlePrimaryShortcut(BuildContext context) {
    if (_isTextInputFocused()) return;
    final timer = _readTimer(context);
    if (timer == null) return;
    AppHaptics.selection();
    if (timer.isRunning) {
      timer.pauseTimer();
    } else if (timer.startTime == null) {
      timer.startTimer();
    } else {
      timer.resumeTimer();
    }
  }

  void _handleStopShortcut(BuildContext context) {
    if (_isTextInputFocused()) return;
    final timer = _readTimer(context);
    if (timer == null || timer.startTime == null) return;
    AppHaptics.light();
    timer.stopTimer();
  }

  @override
  Widget build(BuildContext context) {
    final tabController = _resolveTabController(context);
    final currentIndex = tabController.currentIndex;
    final isWide = MediaQuery.sizeOf(context).width >= 720;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): () =>
            _handlePrimaryShortcut(context),
        const SingleActivator(
          LogicalKeyboardKey.keyS,
          control: true,
          shift: true,
        ): () =>
            _handleStopShortcut(context),
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            tabController.setIndex(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            tabController.setIndex(1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            tabController.setIndex(2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
            tabController.setIndex(3),
      },
      child: Focus(
        autofocus: false,
        child: AmbientBackground(
          child: isWide
              ? _buildWideLayout(context, tabController, currentIndex)
              : _buildCompactLayout(context, tabController, currentIndex),
        ),
      ),
    );
  }

  Widget _buildCompactLayout(
    BuildContext context,
    AppTabController tabController,
    int currentIndex,
  ) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: LazyIndexedStack(index: currentIndex, children: _screens),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(24, 0, 24, 12),
        child: FrostedChromeBar(
          borderRadius: BorderRadius.circular(32),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          semanticLabel: '主导航',
          child: NavigationBar(
            height: 64,
            selectedIndex: currentIndex,
            onDestinationSelected: (index) {
              if (index == currentIndex) return;
              AppHaptics.selection();
              tabController.setIndex(index);
            },
            destinations: [
              NavigationDestination(
                icon: _TimerRunningBadge(
                  child: const Icon(Icons.timer_outlined),
                ),
                selectedIcon: _TimerRunningBadge(
                  child: const Icon(Icons.timer),
                ),
                label: '计时',
              ),
              const NavigationDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights),
                label: '统计',
              ),
              const NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: '记录',
              ),
              const NavigationDestination(
                icon: Icon(Icons.info_outline_rounded),
                selectedIcon: Icon(Icons.info_rounded),
                label: '关于',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWideLayout(
    BuildContext context,
    AppTabController tabController,
    int currentIndex,
  ) {
    final palette = context.palette;
    final themeProvider = _readTheme(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Row(
          children: [
            Container(
              width: 84,
              margin: const EdgeInsets.fromLTRB(14, 14, 0, 14),
              decoration: BoxDecoration(
                color: palette.surface.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: palette.line),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 18),
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: palette.accent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.timer_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: NavigationRail(
                      backgroundColor: Colors.transparent,
                      selectedIndex: currentIndex,
                      labelType: NavigationRailLabelType.all,
                      indicatorColor: palette.accentSoft,
                      onDestinationSelected: (index) {
                        if (index == currentIndex) return;
                        AppHaptics.selection();
                        tabController.setIndex(index);
                      },
                      destinations: [
                        NavigationRailDestination(
                          icon: _TimerRunningBadge(
                            child: const Icon(Icons.timer_outlined),
                          ),
                          selectedIcon: _TimerRunningBadge(
                            child: const Icon(Icons.timer),
                          ),
                          label: const Text('计时'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.insights_outlined),
                          selectedIcon: Icon(Icons.insights),
                          label: Text('统计'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.receipt_long_outlined),
                          selectedIcon: Icon(Icons.receipt_long),
                          label: Text('记录'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.info_outline_rounded),
                          selectedIcon: Icon(Icons.info_rounded),
                          label: Text('关于'),
                        ),
                      ],
                    ),
                  ),
                  if (themeProvider != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Selector<ThemeProvider, ThemeMode>(
                        selector: (_, p) => p.themeMode,
                        builder: (context, mode, _) {
                          final icon = switch (mode) {
                            ThemeMode.system => Icons.brightness_auto_rounded,
                            ThemeMode.light => Icons.light_mode_rounded,
                            ThemeMode.dark => Icons.dark_mode_rounded,
                          };
                          return IconButton(
                            tooltip: '切换主题',
                            onPressed: () {
                              AppHaptics.selection();
                              themeProvider.cycleThemeMode();
                            },
                            icon: Icon(icon, color: palette.muted),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: LazyIndexedStack(
                    index: currentIndex,
                    children: _screens,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimerRunningBadge extends StatelessWidget {
  const _TimerRunningBadge({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    try {
      return Selector<TimerProvider, bool>(
        selector: (_, p) => p.isRunning,
        builder: (_, isRunning, __) {
          if (!isRunning) return child;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              child,
              Positioned(
                right: -3,
                top: -2,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: palette.success,
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.surface, width: 1.5),
                  ),
                ),
              ),
            ],
          );
        },
      );
    } catch (_) {
      return child;
    }
  }
}
