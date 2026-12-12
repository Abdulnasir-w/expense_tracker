import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:expense_tracker/core/notification/alert.dart';
import 'package:expense_tracker/core/notification/notification_tap_handler.dart'
    hide notificationTapHandlerProvider;
import 'package:expense_tracker/core/router/app_routes.dart';
import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/backup/backup_service.dart';
import 'package:expense_tracker/core/router/notification_router.dart';
import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/widgets/home_widget_service.dart';
import 'package:expense_tracker/core/security/app_lock_controller.dart';
import 'package:expense_tracker/features/quick%20add/presentation/widgets/reciept_scanner.dart';
import 'package:home_widget/home_widget.dart';
import 'package:expense_tracker/features/recurring/presentation/widgets/due_bills_sheet.dart';
import 'package:expense_tracker/core/notification/reminder_coordinator.dart';
import 'package:expense_tracker/features/profile/presentation/controllers/profile_controller.dart';
import 'package:expense_tracker/features/recurring/presentation/controllers/recurring_controller.dart';
import 'package:expense_tracker/shared/widgets/app_tour.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';

class _NavSpec {
  const _NavSpec(this.label, this.icon, this.activeIcon, this.route);
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;
}

const _tabs = [
  _NavSpec('Home', FluentIcons.home_24_regular, FluentIcons.home_24_filled,
      AppRoutes.home),
  _NavSpec('Activity', Icons.receipt_long_outlined, Icons.receipt_long_rounded,
      AppRoutes.transactions),
  _NavSpec('Analytics', FluentIcons.data_pie_24_regular,
      FluentIcons.data_pie_24_filled, AppRoutes.statistics),
  _NavSpec('More', Icons.grid_view_outlined, Icons.grid_view_rounded,
      AppRoutes.more),
];

class AppShell extends ConsumerStatefulWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _menu = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    reverseDuration: const Duration(milliseconds: 200),
  );
  bool _open = false;

  bool _runningRecurring = false;
  bool _dueSheetOpen = false;
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<Uri?>? _widgetSub;

  @override
  void initState() {
    super.initState();
    // Create any recurring transactions that are due: on launch and every
    // time the app comes back to the foreground.
    _lifecycle = AppLifecycleListener(onResume: _runRecurring);
    // Taps on the home-screen widgets while the app is already running.
    _widgetSub = HomeWidget.widgetClicked.listen(_handleWidgetUri);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // App was cold-started from a home-screen widget: open its add screen
      // straight away (the launch Uri was read once, before the first frame).
      final launchUri = ref.read(appLockStoreProvider).takeLaunchUri();
      if (launchUri != null && mounted) {
        _handleWidgetUri(launchUri);
      } else {
        ref.read(appLockProvider.notifier).widgetLaunchHandled();
      }
      await _runRecurring();
      // App was cold-started by tapping a notification.
      final payload =
          ref.read(notificationServiceProvider).consumeLaunchPayload();
      if (payload != null && mounted) {
        routeNotification(payload, GoRouter.of(context), () async {
          await ref.read(recurringProvider.notifier).processDueRules();
        });
      }
    });
  }

  Future<void> _runRecurring() async {
    if (_runningRecurring || !mounted) return;
    _runningRecurring = true;
    try {
      final created =
          await ref.read(recurringProvider.notifier).processDueRules();
      if (created > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(created == 1
                ? '1 recurring transaction added'
                : '$created recurring transactions added'),
          ),
        );
      }
    } catch (_) {
      // Rules not loaded yet; the next resume will retry.
    }

    // Re-arm daily/weekly reminders and check budgets (new spending may have
    // been created above).
    await ref.read(alertsProvider).checkAll();
    await ref.read(reminderCoordinatorProvider).sync();
    _maybeShowDueSheet(); // ask about bills that are due
    ref
        .read(backupServiceProvider)
        .runAutoBackup(); // weekly, silent, only if enabled
    _runningRecurring = false;
  }

  /// Opens the "Did you pay these?" sheet once a day at most. If the user
  /// closes it without answering, the Home banner stays until they do.
  Future<void> _maybeShowDueSheet() async {
    if (!mounted || _dueSheetOpen) return;
    if (ref.read(dueBillsProvider).isEmpty) return;

    final box = ref.read(appPrefsProvider).box;
    final now = DateTime.now();
    final today = '${now.year}-${now.month}-${now.day}';
    if (box.get('due_sheet_dismissed') == today) return;

    _dueSheetOpen = true;
    await showDueBillsSheet(context);
    _dueSheetOpen = false;
    if (ref.read(dueBillsProvider).isNotEmpty) {
      await box.put('due_sheet_dismissed', today);
    }
  }

  @override
  void dispose() {
    _widgetSub?.cancel();
    _lifecycle.dispose();
    _menu.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.selectionClick();
    setState(() => _open = !_open);
    _open ? _menu.forward() : _menu.reverse();
  }

  void _close() {
    if (!_open) return;
    setState(() => _open = false);
    _menu.reverse();
  }

  void _openRoute(String route) {
    _close();
    if (route == '__scan') {
      scanReceiptFlow(context, ProviderScope.containerOf(context));
    } else {
      context.push(route);
    }
  }

  /// Widget buttons: expensetracker://add-expense | add-income | scan
  /// ("quick-add" is the old name and still works).
  DateTime? _lastWidgetAt;

  void _handleWidgetUri(Uri? uri) {
    if (uri == null || !mounted) return;
    // Ignore a duplicate delivery of the same tap.
    final now = DateTime.now();
    if (_lastWidgetAt != null &&
        now.difference(_lastWidgetAt!) < const Duration(milliseconds: 1500)) {
      return;
    }
    _lastWidgetAt = now;
    final container = ProviderScope.containerOf(context);
    switch (uri.host) {
      case 'add-expense':
        _openFromWidget(() => context.push(AppRoutes.addExpense));
      case 'add-income':
        _openFromWidget(() => context.push(AppRoutes.addIncome));
      case 'quick-add':
        final income = uri.queryParameters['type'] == 'income';
        _openFromWidget(() =>
            context.push(income ? AppRoutes.addIncome : AppRoutes.addExpense));
      case 'scan':
        _openFromWidget(() => scanReceiptFlow(context, container));
    }
  }

  /// Opens one add screen from a widget. With app lock on, only that screen
  /// is shown without a PIN; when it closes, the app locks and exits so the
  /// user is back on their home screen.
  Future<void> _openFromWidget(Future<dynamic> Function() open) async {
    final lock = ref.read(appLockProvider.notifier);
    final inCapture = lock.beginCapture();
    lock.captureOpened();

    // Open the add screen, then drop the launch cover once it has slid in.
    final closed = open();
    Future<void>.delayed(
        const Duration(milliseconds: 450), lock.widgetLaunchHandled);
    await closed;

    // Closed after a capture: leave without ever showing the PIN screen.
    if (inCapture) {
      lock.beginExit();
      await SystemNavigator.pop();
    }
  }

  int _indexFor(String location) {
    if (location.startsWith(AppRoutes.transactions)) return 1;
    if (location.startsWith(AppRoutes.statistics)) return 2;
    if (location.startsWith(AppRoutes.more)) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    final selected = _indexFor(location);
    final keys = ref.watch(tourKeysProvider);
    ref.watch(profileControllerProvider); // keeps the default currency in sync
    ref.watch(notificationTapHandlerProvider); // taps while the app is open
    ref.watch(homeWidgetSyncProvider); // keeps home-screen widgets current
    final cs = Theme.of(context).colorScheme;
    final pal = context.palette;
    final inset = MediaQuery.paddingOf(context).bottom;
    final navBottom = inset + 10;

    final actions = <_MenuAction>[
      _MenuAction(
        title: 'Scan receipt',
        subtitle: 'The camera reads the total',
        icon: Icons.document_scanner_rounded,
        fg: pal.warning,
        bg: pal.warning.withValues(alpha: 0.16),
        route: '__scan',
      ),
      _MenuAction(
        title: 'Add expense',
        subtitle: 'Money going out',
        icon: FluentIcons.arrow_up_24_regular,
        fg: pal.expense,
        bg: pal.expenseContainer,
        route: AppRoutes.addExpense,
      ),
      _MenuAction(
        title: 'Add income',
        subtitle: 'Money coming in',
        icon: FluentIcons.arrow_down_24_regular,
        fg: pal.income,
        bg: pal.incomeContainer,
        route: AppRoutes.addIncome,
      ),
      _MenuAction(
        title: 'Transfer',
        subtitle: 'Between your accounts',
        icon: Icons.swap_horiz_rounded,
        fg: cs.primary,
        bg: cs.primaryContainer,
        route: AppRoutes.addTransfer,
      ),
    ];

    return TourHost(
      child: PopScope(
        canPop: !_open,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(child: widget.child),

              // Scrim + action menu
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _menu,
                  builder: (context, _) {
                    if (_menu.isDismissed) return const SizedBox.shrink();
                    final t = _menu.value.clamp(0.0, 1.0);

                    double stagger(int order) {
                      final begin = 0.06 * order;
                      return Interval(
                        begin,
                        math.min(1.0, begin + 0.6),
                        curve: Curves.easeOutCubic,
                      ).transform(_menu.value);
                    }

                    return Stack(
                      children: [
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _close,
                            child: BackdropFilter(
                              filter: ImageFilter.blur(
                                  sigmaX: 5 * t, sigmaY: 5 * t),
                              child: Container(
                                color: Colors.black.withValues(alpha: 0.4 * t),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: navBottom + 92 + 10,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = actions.length - 1; i >= 0; i--)
                                Padding(
                                  padding: EdgeInsets.only(
                                      top: i == actions.length - 1 ? 0 : 10),
                                  child: Opacity(
                                    opacity: stagger(i).clamp(0.0, 1.0),
                                    child: Transform.translate(
                                      offset: Offset(0, (1 - stagger(i)) * 18),
                                      child: _MenuTile(
                                        action: actions[i],
                                        onTap: () =>
                                            _openRoute(actions[i].route),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // Floating navigation bar
              Positioned(
                left: 16,
                right: 16,
                bottom: navBottom,
                child: _FloatingNavBar(
                  selectedIndex: selected,
                  keys: keys,
                  menu: _menu,
                  onAdd: _toggle,
                  onSelect: (i) {
                    _close();
                    if (i != selected) context.go(_tabs[i].route);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── nav bar ─────────────────────────

class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onAdd,
    required this.menu,
    required this.keys,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final Animation<double> menu;
  final TourKeys keys;

  GlobalKey? _keyFor(int i) => switch (i) {
        1 => keys.navTransactions,
        2 => keys.navStatistics,
        3 => keys.navSettings,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final barColor = dark ? cs.surfaceContainerHigh : cs.surfaceContainerLowest;

    return SizedBox(
      height: 92,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 68,
            child: Container(
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: cs.outlineVariant.withValues(alpha: dark ? 0.6 : 1),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? 0.45 : 0.10),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < _tabs.length; i++) ...[
                    if (i == 2) const SizedBox(width: 84),
                    Expanded(
                      child: _NavItem(
                        key: _keyFor(i),
                        spec: _tabs[i],
                        selected: selectedIndex == i,
                        onTap: () => onSelect(i),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: _AddButton(
                key: keys.addButton,
                menu: menu,
                onTap: onAdd,
                ringColor: barColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final _NavSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 68,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 52,
                height: 30,
                decoration: BoxDecoration(
                  color: selected ? cs.primaryContainer : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  selected ? spec.activeIcon : spec.icon,
                  size: 22,
                  color: selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                spec.label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? cs.primary : cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({
    super.key,
    required this.menu,
    required this.onTap,
    required this.ringColor,
  });

  final Animation<double> menu;
  final VoidCallback onTap;
  final Color ringColor;

  @override
  Widget build(BuildContext context) {
    final pal = context.palette;
    return Semantics(
      button: true,
      label: 'Add transaction',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 68,
          height: 68,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ringColor,
            boxShadow: [
              BoxShadow(
                color: pal.heroGradient.last.withValues(alpha: 0.45),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: pal.heroGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: AnimatedBuilder(
                animation: menu,
                builder: (_, __) => Transform.rotate(
                  angle:
                      Curves.easeOutBack.transform(menu.value.clamp(0.0, 1.0)) *
                          (math.pi / 4),
                  child: Icon(Icons.add_rounded, size: 32, color: pal.onHero),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── action menu ─────────────────────────

class _MenuAction {
  const _MenuAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.fg,
    required this.bg,
    required this.route,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color fg;
  final Color bg;
  final String route;
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.action, required this.onTap});

  final _MenuAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final dark = cs.brightness == Brightness.dark;

    return SizedBox(
      width: 272,
      child: Material(
        color: dark ? cs.surfaceContainerHigh : cs.surfaceContainerLowest,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: action.bg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(action.icon, color: action.fg, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        action.title,
                        style: tt.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        action.subtitle,
                        style:
                            tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
