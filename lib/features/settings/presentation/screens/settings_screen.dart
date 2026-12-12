import 'package:expense_tracker/core/constants/currency_options.dart';
import 'package:expense_tracker/core/notification/notification_section.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/profile/domain/user_profile.dart';
import 'package:expense_tracker/features/profile/presentation/controllers/profile_controller.dart';
import 'package:expense_tracker/features/profile/presentation/widgets/profile_form_widget.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/app_lock_section.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/currency_switcher.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/group.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/theme_option.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/widget_section.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/tile.dart';
import 'package:expense_tracker/shared/widgets/screen_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/theme_controller.dart';

/// Preferences only: appearance, currency, notifications and privacy.
/// Everything else (profile, accounts, budgets, backup...) lives on More.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _changeCurrency(
      BuildContext context, WidgetRef ref, String current) async {
    final picked = await pickCurrency(context, current);
    if (picked == null || picked == current || !context.mounted) return;

    final option = currencyByCode(picked);
    final choice = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
            'Use ${option.name} (${CurrencyFormatter.symbolFor(picked)})?'),
        content: const Text(
          'Where should the new currency apply?\n\n'
          '• Everywhere: relabels your accounts, transactions and recurring rules. '
          'Amounts are not converted, only the symbol changes.\n\n'
          '• New entries only: existing records keep their old currency.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, 'new'),
              child: const Text('New entries only')),
          FilledButton(
              onPressed: () => Navigator.pop(c, 'all'),
              child: const Text('Everywhere')),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;

    final profile = ref.read(profileControllerProvider) ?? const UserProfile();
    await ref
        .read(profileControllerProvider.notifier)
        .save(profile.copyWith(currencyCode: picked));

    if (choice == 'all' && context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const PopScope(
          canPop: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
      await switchAllCurrency(ref, picked);
      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Currency set to ${option.name}')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final profile = ref.watch(profileControllerProvider);
    final currencyCode = profile?.currencyCode ?? CurrencyFormatter.defaultCode;
    final cs = Theme.of(context).colorScheme;
    final pal = context.palette;

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: 'Settings',
              subtitle: 'Make the app yours',
              leading: HeaderAction(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () => Navigator.maybePop(context),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 40),
                children: [
                  Group(
                    title: 'Appearance',
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: ThemeOption(
                                icon: Icons.auto_mode_rounded,
                                label: 'System',
                                selected: themeMode == ThemeMode.system,
                                onTap: () => ref
                                    .read(themeModeProvider.notifier)
                                    .setThemeMode(ThemeMode.system),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ThemeOption(
                                icon: Icons.light_mode_rounded,
                                label: 'Light',
                                selected: themeMode == ThemeMode.light,
                                onTap: () => ref
                                    .read(themeModeProvider.notifier)
                                    .setThemeMode(ThemeMode.light),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ThemeOption(
                                icon: Icons.dark_mode_rounded,
                                label: 'Dark',
                                selected: themeMode == ThemeMode.dark,
                                onTap: () => ref
                                    .read(themeModeProvider.notifier)
                                    .setThemeMode(ThemeMode.dark),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  Group(
                    title: 'Preferences',
                    children: [
                      Tile(
                        icon: Icons.currency_exchange_rounded,
                        color: pal.income,
                        title: 'Currency',
                        subtitle:
                            '${currencyByCode(currencyCode).name} (${CurrencyFormatter.symbolFor(currencyCode)})',
                        onTap: () =>
                            _changeCurrency(context, ref, currencyCode),
                      ),
                    ],
                  ),

                  const AppLockSection(),
                  const WidgetsSection(),

                  // Switches, times and test tools for every reminder type
                  const NotificationsSection(),

                  Group(
                    title: 'Privacy & about',
                    children: [
                      Tile(
                        icon: Icons.privacy_tip_rounded,
                        color: pal.income,
                        title: 'Privacy policy',
                        subtitle: 'Your data stays on your phone',
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (c) => AlertDialog(
                              title: const Text('Data privacy'),
                              content: const Text(
                                'Expense Tracker keeps your records on this device. '
                                'We do not run any server and never see your data.\n\n'
                                'Data only leaves your phone if you choose to: when you back up '
                                'to your own Google Drive, or share a backup file yourself.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(c),
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      Tile(
                        icon: Icons.info_rounded,
                        color: cs.tertiary,
                        title: 'Version',
                        trailing: Text(
                          '1.0.0+1',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
