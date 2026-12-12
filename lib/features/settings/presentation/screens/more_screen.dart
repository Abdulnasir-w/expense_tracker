import 'package:expense_tracker/core/backup/backup_service.dart';
import 'package:expense_tracker/features/export/presentation/screens/export_screen.dart';
import 'package:expense_tracker/features/settings/presentation/screens/erase_data_screen.dart';
import 'package:expense_tracker/core/router/app_routes.dart';
import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/features/profile/presentation/controllers/profile_controller.dart';
import 'package:expense_tracker/features/profile/presentation/widgets/profile_form_widget.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/group.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/tile.dart';
import 'package:expense_tracker/shared/widgets/app_tour.dart';
import 'package:expense_tracker/shared/widgets/screen_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Fourth tab. A tidy hub for everything that is not a daily action:
/// profile, planning tools, backup, settings and help.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  String _backupSubtitle(BackupService service) {
    final last = service.lastBackupAt;
    if (last == null) return 'Not backed up yet. Tap to protect your data';
    final days = DateTime.now().difference(last).inDays;
    if (days == 0) return 'Backed up today';
    return 'Last backup $days ${days == 1 ? 'day' : 'days'} ago';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileControllerProvider);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;

    final backup = ref.read(backupServiceProvider);
    final lastBackup = backup.lastBackupAt;
    final backupStale =
        lastBackup == null || DateTime.now().difference(lastBackup).inDays > 30;

    return AppStatusBar(
      child: Scaffold(
        body: ListView(
          padding: const EdgeInsets.only(bottom: 150),
          children: [
            const ScreenHeader(
                title: 'More', subtitle: 'Everything else in one place'),

            // Profile
            Container(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: pal.heroGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: pal.heroGradient.last.withValues(alpha: 0.28),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(26),
                  onTap: () => context.push(AppRoutes.profile),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                              color: pal.onHero, shape: BoxShape.circle),
                          child: ProfileAvatar(
                            name: profile?.name ?? '',
                            path: profile?.avatarPath,
                            radius: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile?.displayName ?? 'My profile',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.titleMedium?.copyWith(
                                  color: pal.onHero,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                profile?.email.isNotEmpty == true
                                    ? profile!.email
                                    : 'View and edit your profile',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.bodySmall?.copyWith(
                                  color: pal.onHero.withValues(alpha: 0.8),
                                ),
                              ),
                              if (profile != null &&
                                  profile.completion < 1.0) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: LinearProgressIndicator(
                                        value: profile.completion,
                                        minHeight: 6,
                                        borderRadius: BorderRadius.circular(3),
                                        color: pal.onHero,
                                        backgroundColor:
                                            pal.onHero.withValues(alpha: 0.25),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '${(profile.completion * 100).round()}%',
                                      style: tt.labelMedium?.copyWith(
                                        color: pal.onHero,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.chevron_right_rounded, color: pal.onHero),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            Group(
              title: 'Manage & plan',
              children: [
                Tile(
                  icon: Icons.account_balance_wallet_rounded,
                  color: cs.primary,
                  title: 'Accounts & wallets',
                  subtitle: 'Cash, bank and card balances',
                  onTap: () => context.push(AppRoutes.accounts),
                ),
                Tile(
                  icon: Icons.category_rounded,
                  color: cs.tertiary,
                  title: 'Categories',
                  subtitle: 'Customize income and expense categories',
                  onTap: () => context.push(AppRoutes.categories),
                ),
                Tile(
                  icon: Icons.savings_rounded,
                  color: pal.warning,
                  title: 'Budgets',
                  subtitle: 'Set limits and track overspending',
                  onTap: () => context.push(AppRoutes.budgets),
                ),
                Tile(
                  icon: Icons.flag_rounded,
                  color: cs.secondary,
                  title: 'Savings goals',
                  subtitle: 'Save towards a target and track it',
                  onTap: () => context.push(AppRoutes.goals),
                ),
                Tile(
                  icon: Icons.event_repeat_rounded,
                  color: pal.income,
                  title: 'Recurring & subscriptions',
                  subtitle: 'Bills, rent and salary that repeat',
                  onTap: () => context.push(AppRoutes.recurring),
                ),
              ],
            ),

            Group(
              title: 'Your data',
              children: [
                Tile(
                  icon: backupStale
                      ? Icons.cloud_off_rounded
                      : Icons.cloud_done_rounded,
                  color: backupStale ? pal.expense : pal.income,
                  title: 'Backup & restore',
                  subtitle: _backupSubtitle(backup),
                  onTap: () => context.push(AppRoutes.backup),
                ),
                Tile(
                  icon: Icons.table_view_rounded,
                  color: cs.primary,
                  title: 'Export data',
                  subtitle: 'CSV for spreadsheets or a PDF report',
                  onTap: () => Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(builder: (_) => const ExportScreen()),
                  ),
                ),
                Tile(
                  icon: Icons.delete_forever_rounded,
                  color: cs.error,
                  title: 'Erase all data',
                  subtitle: 'Delete everything stored on this phone',
                  onTap: () => Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute(builder: (_) => const EraseDataScreen()),
                  ),
                ),
              ],
            ),

            Group(
              title: 'App',
              children: [
                Tile(
                  icon: Icons.settings_rounded,
                  color: cs.primary,
                  title: 'Settings',
                  subtitle: 'Theme, currency and notifications',
                  onTap: () => context.push(AppRoutes.settings),
                ),
                Tile(
                  icon: Icons.explore_rounded,
                  color: cs.secondary,
                  title: 'Replay app tour',
                  subtitle: 'A quick walkthrough of the main screens',
                  onTap: () async {
                    await ref.read(appPrefsProvider).resetTour();
                    ref.read(tourRequestProvider.notifier).request();
                    if (context.mounted) context.go(AppRoutes.home);
                  },
                ),
                Tile(
                  icon: Icons.school_rounded,
                  color: pal.warning,
                  title: 'Replay welcome & onboarding',
                  subtitle: 'See the intro slides again',
                  onTap: () async {
                    await ref.read(appPrefsProvider).resetOnboarding();
                    if (context.mounted) context.go(AppRoutes.welcome);
                  },
                ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Center(
                child: Text(
                  'Expense Tracker · 1.0.0',
                  style: tt.bodySmall?.copyWith(color: cs.outline),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
