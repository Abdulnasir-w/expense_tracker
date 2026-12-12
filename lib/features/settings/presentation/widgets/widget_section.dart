import 'package:expense_tracker/core/security/app_lock_controller.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/core/widgets/home_widget_service.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/group.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

/// "Home screen" group for Settings: add the widgets and choose whether they
/// may show amounts.
class WidgetsSection extends ConsumerStatefulWidget {
  const WidgetsSection({super.key});

  @override
  ConsumerState<WidgetsSection> createState() => _WidgetsSectionState();
}

class _WidgetsSectionState extends ConsumerState<WidgetsSection> {
  late bool _show = ref.read(homeWidgetServiceProvider).showAmounts;

  Future<void> _pin(String androidName) async {
    try {
      final supported = await HomeWidget.isRequestPinWidgetSupported() ?? false;
      if (supported) {
        await HomeWidget.requestPinWidget(androidName: androidName);
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Add a widget'),
        content: const Text(
            'Touch and hold an empty spot on your home screen, tap Widgets, '
            'then choose Expense Tracker.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pal = context.palette;
    final lock = ref.watch(appLockProvider);
    return Group(
      title: 'Home screen',
      children: [
        Tile(
          icon: Icons.add_circle_rounded,
          color: cs.primary,
          title: 'Quick add widget',
          subtitle: 'Add an expense or scan a receipt in one tap',
          onTap: () => _pin(HomeWidgetService.quickAddWidget),
        ),
        Tile(
          icon: Icons.insights_rounded,
          color: pal.income,
          title: 'Spending widget',
          subtitle: 'This month, today and what is left',
          onTap: () => _pin(HomeWidgetService.summaryWidget),
        ),
        if (lock.enabled)
          Tile(
            icon: Icons.lock_open_rounded,
            color: cs.tertiary,
            title: 'Add from widgets without PIN',
            subtitle: 'Opens only the add screen. The app locks again after',
            trailing: Switch(
              value: ref.read(appLockProvider.notifier).widgetsSkipLock,
              onChanged: (v) async {
                await ref.read(appPrefsProvider).box.put('widget_skip_lock', v);
                if (mounted) setState(() {});
              },
            ),
          ),
        Tile(
          icon: Icons.visibility_rounded,
          color: pal.warning,
          title: 'Show amounts on widgets',
          subtitle: 'Anyone who sees your home screen can read them',
          trailing: Switch(
            value: _show,
            onChanged: (v) async {
              setState(() => _show = v);
              await ref.read(homeWidgetServiceProvider).setShowAmounts(v);
            },
          ),
        ),
      ],
    );
  }
}
