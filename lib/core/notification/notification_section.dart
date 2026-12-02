import 'package:app_settings/app_settings.dart';
import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/features/settings/data/notification_setting_store.dart';
import 'package:expense_tracker/features/settings/presentation/controllers/notification_setting_controller.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/group.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String reminderLabel(int d) => switch (d) {
      0 => 'Only on the due day',
      1 => '1 day before',
      _ => '$d days before',
    };

/// Everything about notifications on the Settings screen:
/// permission status, per-feature switches, and test tools.
class NotificationsSection extends ConsumerStatefulWidget {
  const NotificationsSection({super.key});

  @override
  ConsumerState<NotificationsSection> createState() =>
      _NotificationsSectionState();
}

class _NotificationsSectionState extends ConsumerState<NotificationsSection> {
  late final AppLifecycleListener _life;
  bool? _allowed;
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    // Re-check when the user comes back from system settings.
    _life = AppLifecycleListener(onResume: _refresh);
    _refresh();
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final service = ref.read(notificationServiceProvider);
    final ok = await service.areEnabled();
    final n = await service.pendingCount();
    if (mounted) {
      setState(() {
        _allowed = ok;
        _pending = n;
      });
    }
  }

  /// Asks the OS; if it refuses (Android only asks twice) opens system settings.
  Future<bool> _ensurePermission() async {
    final service = ref.read(notificationServiceProvider);
    var ok = await service.requestPermission() && await service.areEnabled();
    if (!ok) {
      await AppSettings.openAppSettings(type: AppSettingsType.notification);
      ok = false;
    }
    await _refresh();
    return ok;
  }

  Future<void> _save(NotificationSettings next) async {
    await ref.read(notificationSettingsProvider.notifier).update(next);
    await _refresh();
  }

  Future<void> _toggle(
    NotificationSettings Function(NotificationSettings s) change,
    bool on,
  ) async {
    if (on && !await _ensurePermission()) return;
    await _save(change(ref.read(notificationSettingsProvider)));
  }

  Future<TimeOfDay?> _pickTime(int hour, int minute) => showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: hour, minute: minute),
      );

  Future<void> _pickEarly(NotificationSettings s) async {
    final picked = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Remind me before'),
        children: [
          for (final d in const [0, 1, 2, 3, 7])
            RadioListTile<int>(
              value: d,
              groupValue: s.reminderDaysBefore,
              title: Text(reminderLabel(d)),
              onChanged: (v) => Navigator.pop(c, v),
            ),
        ],
      ),
    );
    if (picked != null) await _save(s.copyWith(reminderDaysBefore: picked));
  }

  void _showHelp() {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Not receiving notifications?'),
        content: const SingleChildScrollView(
          child: Text(
            '1. Tap "Send a test notification". If it does not appear, '
            'notifications are blocked for this app. Allow them in system settings.\n\n'
            '2. Tap "Test in 10 seconds" and lock your phone. If that one '
            'is late or missing, your phone is stopping background alarms.\n\n'
            '3. Set battery usage for this app to "Unrestricted" or "No restrictions".\n\n'
            '4. On Xiaomi, Oppo, Vivo, Infinix, Tecno and Samsung phones, also turn on '
            '"Autostart" and remove the app from "sleeping apps".\n\n'
            '5. Reminders are scheduled when you open the app, so open it at least once '
            'after creating a bill.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(c);
              AppSettings.openAppSettings(
                  type: AppSettingsType.batteryOptimization);
            },
            child: const Text('Battery settings'),
          ),
          FilledButton(
              onPressed: () => Navigator.pop(c), child: const Text('Got it')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(notificationSettingsProvider);
    final cs = Theme.of(context).colorScheme;
    final pal = context.palette;
    final tt = Theme.of(context).textTheme;
    final service = ref.read(notificationServiceProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Permission banner
        if (_allowed == false)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            decoration: BoxDecoration(
              color: cs.errorContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(Icons.notifications_off_rounded,
                    color: cs.onErrorContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Notifications are blocked',
                          style: tt.titleSmall?.copyWith(
                              color: cs.onErrorContainer,
                              fontWeight: FontWeight.w800)),
                      Text('Turn them on to get reminders.',
                          style: tt.bodySmall
                              ?.copyWith(color: cs.onErrorContainer)),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _ensurePermission,
                  child: Text('Allow',
                      style: TextStyle(
                          color: cs.onErrorContainer,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),

        Group(
          title: 'Reminders',
          children: [
            Tile(
              icon: Icons.notifications_active_rounded,
              color: pal.warning,
              title: 'Bill reminders',
              subtitle: 'When a recurring bill or income is due',
              trailing: Switch(
                value: s.enabled,
                onChanged: (v) => _toggle((x) => x.copyWith(enabled: v), v),
              ),
            ),
            if (s.enabled) ...[
              Tile(
                icon: Icons.schedule_rounded,
                color: cs.primary,
                title: 'Bill reminder time',
                subtitle:
                    TimeOfDay(hour: s.hour, minute: s.minute).format(context),
                onTap: () async {
                  final t = await _pickTime(s.hour, s.minute);
                  if (t != null) {
                    await _save(s.copyWith(hour: t.hour, minute: t.minute));
                  }
                },
              ),
              Tile(
                icon: Icons.alarm_rounded,
                color: cs.tertiary,
                title: 'Early reminder',
                subtitle: reminderLabel(s.reminderDaysBefore),
                onTap: () => _pickEarly(s),
              ),
            ],
            Tile(
              icon: Icons.savings_rounded,
              color: pal.expense,
              title: 'Budget alerts',
              subtitle: 'When a category reaches 80% and 100% of its limit',
              trailing: Switch(
                value: s.budgetAlerts,
                onChanged: (v) =>
                    _toggle((x) => x.copyWith(budgetAlerts: v), v),
              ),
            ),
            Tile(
              icon: Icons.edit_calendar_rounded,
              color: pal.income,
              title: 'Daily check-in',
              subtitle:
                  'A nudge to log your spending. Skipped if you already did',
              trailing: Switch(
                value: s.dailyReminder,
                onChanged: (v) =>
                    _toggle((x) => x.copyWith(dailyReminder: v), v),
              ),
            ),
            if (s.dailyReminder)
              Tile(
                icon: Icons.access_time_rounded,
                color: cs.primary,
                title: 'Check-in time',
                subtitle: TimeOfDay(hour: s.dailyHour, minute: s.dailyMinute)
                    .format(context),
                onTap: () async {
                  final t = await _pickTime(s.dailyHour, s.dailyMinute);
                  if (t != null) {
                    await _save(
                        s.copyWith(dailyHour: t.hour, dailyMinute: t.minute));
                  }
                },
              ),
            Tile(
              icon: Icons.insights_rounded,
              color: cs.secondary,
              title: 'Weekly review',
              subtitle: 'Sunday at 7:00 PM',
              trailing: Switch(
                value: s.weeklyReview,
                onChanged: (v) =>
                    _toggle((x) => x.copyWith(weeklyReview: v), v),
              ),
            ),
            Tile(
              icon: Icons.account_balance_wallet_rounded,
              color: pal.expense,
              title: 'Low balance alerts',
              subtitle: 'Set the level on each account',
              trailing: Switch(
                value: s.lowBalanceAlerts,
                onChanged: (v) =>
                    _toggle((x) => x.copyWith(lowBalanceAlerts: v), v),
              ),
            ),
            Tile(
              icon: Icons.flag_rounded,
              color: cs.primary,
              title: 'Savings goal milestones',
              subtitle: 'At 25%, 50%, 75% and when you reach it',
              trailing: Switch(
                value: s.goalMilestones,
                onChanged: (v) =>
                    _toggle((x) => x.copyWith(goalMilestones: v), v),
              ),
            ),
            Tile(
              icon: Icons.cloud_upload_rounded,
              color: pal.warning,
              title: 'Backup reminder',
              subtitle: 'When your last backup is a month old',
              trailing: Switch(
                value: s.backupReminder,
                onChanged: (v) =>
                    _toggle((x) => x.copyWith(backupReminder: v), v),
              ),
            ),
          ],
        ),

        Group(
          title: 'Troubleshooting',
          children: [
            Tile(
              icon: Icons.send_rounded,
              color: cs.primary,
              title: 'Send a test notification',
              subtitle: 'Shows one right now',
              onTap: () async {
                if (!await _ensurePermission()) return;
                await service.showTest();
              },
            ),
            Tile(
              icon: Icons.timer_rounded,
              color: pal.warning,
              title: 'Test in 10 seconds',
              subtitle: 'Lock your phone and wait. Tests real scheduling',
              onTap: () async {
                if (!await _ensurePermission()) return;
                await service.scheduleTest(const Duration(seconds: 10));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Scheduled. Lock your phone now.')),
                  );
                }
                await _refresh();
              },
            ),
            Tile(
              icon: Icons.help_outline_rounded,
              color: cs.tertiary,
              title: 'Not receiving notifications?',
              subtitle: '$_pending scheduled right now',
              onTap: _showHelp,
            ),
          ],
        ),
      ],
    );
  }
}
