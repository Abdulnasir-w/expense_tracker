import 'package:expense_tracker/features/dashboard/presentation/widgets/account_card.dart';
import 'package:expense_tracker/features/dashboard/presentation/widgets/balance_card.dart';
import 'package:expense_tracker/features/dashboard/presentation/widgets/budget_card.dart';
import 'package:expense_tracker/features/dashboard/presentation/widgets/header.dart';
import 'package:expense_tracker/features/dashboard/presentation/widgets/quick_actions.dart';
import 'package:expense_tracker/features/dashboard/presentation/widgets/recent_tile.dart';
import 'package:expense_tracker/features/dashboard/presentation/widgets/section_header.dart';
import 'package:expense_tracker/features/dashboard/presentation/widgets/upcoming_bills.dart';
import 'package:expense_tracker/features/dashboard/presentation/widgets/week_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/storage/receipt_store.dart';
import '../../../../core/theme/app_category_icons.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/app_tour.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../accounts/presentation/controllers/accounts_controller.dart';
import '../../../categories/presentation/controllers/categories_controller.dart';
import '../../../profile/presentation/controllers/profile_controller.dart';
import '../../../recurring/domain/entities/recurring_rule_entity.dart';
import '../../../recurring/presentation/controllers/recurring_controller.dart';
import '../../../recurring/presentation/widgets/due_bills_sheet.dart';
import '../../../transactions/domain/entities/transaction_entity.dart';
import '../../../transactions/presentation/controllers/transaction_controller.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _hidden = false;

  @override
  Widget build(BuildContext context) {
    final balanceMinor = ref.watch(balanceProvider);
    final transactionsAsync = ref.watch(transactionControllerProvider);
    final accounts = ref.watch(activeAccountsProvider);
    final accountBalances = ref.watch(accountBalancesProvider);
    final categories = ref.watch(categoriesProvider).value ?? [];
    final categoryMap = {for (var c in categories) c.id: c};
    final profile = ref.watch(profileControllerProvider);
    final tourKeys = ref.watch(tourKeysProvider);
    final rules =
        ref.watch(recurringProvider).value ?? const <RecurringRuleEntity>[];

    final now = DateTime.now();
    final txs = transactionsAsync.value ?? const <TransactionEntity>[];
    final stats = HomeStats.from(txs, now);
    final budgetMinor = profile?.monthlyBudgetMinor ?? 0;

    return AppStatusBar(
      child: Scaffold(
        body: RefreshIndicator(
          edgeOffset: MediaQuery.paddingOf(context).top + 8,
          onRefresh: () async => ref.invalidate(transactionControllerProvider),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 150),
            children: [
              HomeHeader(
                fullName: profile?.name ?? '',
                displayName: profile?.displayName ?? 'Guest',
                avatarPath: profile?.avatarPath,
                onProfile: () => context.push(AppRoutes.profile),
              ),
              BalanceCard(
                key: tourKeys.balanceCard,
                balanceMinor: balanceMinor,
                monthIncome: stats.monthIncome,
                monthExpense: stats.monthExpense,
                hidden: _hidden,
                onToggle: () => setState(() => _hidden = !_hidden),
              ),
              const DueBillsBanner(),
              const QuickActions(),
              if (budgetMinor > 0)
                BudgetCard(
                  budgetMinor: budgetMinor,
                  spentMinor: stats.monthExpense,
                  hidden: _hidden,
                )
              else
                BudgetPrompt(onTap: () => context.push(AppRoutes.profile)),
              WeekCard(
                days: stats.last7,
                total: stats.last7Total,
                prevTotal: stats.prev7Total,
                hidden: _hidden,
              ),
              UpcomingBills(
                rules: rules,
                categoryMap: categoryMap,
                hidden: _hidden,
                onManage: () => context.push(AppRoutes.recurring),
              ),
              if (accounts.isNotEmpty) ...[
                SectionHeader(
                    title: 'Accounts', trailing: '${accounts.length}'),
                SizedBox(
                  height: 122,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: accounts.length,
                    itemBuilder: (context, index) {
                      final acc = accounts[index];
                      final balance =
                          accountBalances[acc.id] ?? acc.initialBalanceMinor;
                      return AccountCard(
                        name: acc.name,
                        icon: AppCategoryIcons.getIcon(acc.iconKey),
                        accent: Color(acc.colorValue),
                        balanceText: _hidden
                            ? '••••••'
                            : CurrencyFormatter.format(
                                balance, acc.currencyCode),
                        negative: balance < 0,
                      );
                    },
                  ),
                ),
              ],
              SectionHeader(
                title: 'Recent transactions',
                actionLabel: 'See all',
                onAction: () => context.go(AppRoutes.transactions),
              ),
              transactionsAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Error: $e'),
                ),
                data: (transactions) {
                  if (transactions.isEmpty) {
                    return EmptyRecent(
                      onAdd: () => context.push(AppRoutes.addExpense),
                    );
                  }
                  final recent = transactions.take(5).toList();
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < recent.length; i++) ...[
                          RecentTile(
                            transaction: recent[i],
                            hasReceipt: ref
                                .read(receiptStoreProvider)
                                .has(recent[i].id),
                            categoryName: recent[i].isTransfer
                                ? 'Transfer'
                                : (categoryMap[recent[i].categoryId]?.name ??
                                    'Category'),
                            categoryColor:
                                categoryMap[recent[i].categoryId]?.colorValue,
                            categoryIcon:
                                categoryMap[recent[i].categoryId]?.iconKey,
                            hidden: _hidden,
                          ),
                          if (i < recent.length - 1)
                            Divider(
                              height: 1,
                              indent: 72,
                              color:
                                  Theme.of(context).colorScheme.outlineVariant,
                            ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyRecent extends StatelessWidget {
  const EmptyRecent({super.key, required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.6),
                shape: BoxShape.circle,
              ),
              child:
                  Icon(Icons.receipt_long_rounded, size: 34, color: cs.primary),
            ),
            const SizedBox(height: 16),
            Text('No transactions yet',
                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'Log your first expense and it will show up here.',
              textAlign: TextAlign.center,
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add expense'),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeStats {
  HomeStats(this.monthIncome, this.monthExpense, this.last7, this.prev7Total);

  final int monthIncome;
  final int monthExpense;
  final List<int> last7; // index 6 = today
  final int prev7Total;

  int get last7Total => last7.fold(0, (a, b) => a + b);

  factory HomeStats.from(List<TransactionEntity> txs, DateTime now) {
    final today = DateTime.utc(now.year, now.month, now.day);
    var income = 0;
    var expense = 0;
    var prev = 0;
    final days = List<int>.filled(7, 0);

    for (final t in txs) {
      if (t.date.year == now.year && t.date.month == now.month) {
        if (t.isIncome) {
          income += t.amountMinor;
        } else if (t.isExpense) {
          expense += t.amountMinor;
        }
      }
      if (t.isExpense) {
        final d = DateTime.utc(t.date.year, t.date.month, t.date.day);
        final diff = today.difference(d).inDays;
        if (diff >= 0 && diff < 7) {
          days[6 - diff] += t.amountMinor;
        } else if (diff >= 7 && diff < 14) {
          prev += t.amountMinor;
        }
      }
    }
    return HomeStats(income, expense, days, prev);
  }
}
