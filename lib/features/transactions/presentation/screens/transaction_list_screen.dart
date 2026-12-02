import 'package:expense_tracker/features/transactions/presentation/widgets/day_header_row.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/empty_card.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/filter_bottom_sheet.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/month_chip.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/previous_month_section.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/summary_strip.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/swipe_background.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/transaction_tile.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/type_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/storage/receipt_store.dart';
import '../../../../core/theme/app_pallete.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../categories/presentation/controllers/categories_controller.dart';
import '../../../accounts/presentation/controllers/accounts_controller.dart';
import '../../domain/entities/transaction_entity.dart';
import '../controllers/transaction_controller.dart';
import '../controllers/transaction_filter.dart';
import '../controllers/filtered_transactions_controller.dart';
import 'transaction_detail_screen.dart';
import 'transaction_form_screen.dart';

class TransactionListScreen extends ConsumerStatefulWidget {
  const TransactionListScreen({super.key});

  @override
  ConsumerState<TransactionListScreen> createState() =>
      _TransactionListScreenState();
}

class _DayHeader {
  const _DayHeader(this.day, this.netMinor);
  final DateTime day;
  final int netMinor;
}

class _EmptyMarker {
  const _EmptyMarker();
}

class _TransactionListScreenState extends ConsumerState<TransactionListScreen> {
  bool _isSearchExpanded = false;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scroll = ScrollController();

  /// Month being viewed (first day). Opens on the current month every time.
  late DateTime _month = _firstOfMonth(DateTime.now());
  bool _allMonths = false;

  /// Rows removed by swipe; hidden immediately so the Dismissible is gone
  /// in the same frame.
  final Set<String> _hiddenIds = {};

  static DateTime _firstOfMonth(DateTime d) => DateTime(d.year, d.month);

  @override
  void dispose() {
    _searchController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _selectMonth(DateTime month) {
    setState(() {
      _allMonths = false;
      _month = _firstOfMonth(month);
    });
    if (_scroll.hasClients) {
      _scroll.animateTo(0,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  void _selectAll() {
    setState(() => _allMonths = true);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _openFilterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => const FilterBottomSheet(),
    );
  }

  void _openEditTransaction(TransactionEntity transaction) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => TransactionFormScreen(initialTransaction: transaction),
      ),
    );
  }

  void _deleteWithUndo(TransactionEntity transaction) {
    final controller = ref.read(transactionControllerProvider.notifier);
    final store = ref.read(receiptStoreProvider);
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _hiddenIds.add(transaction.id));
    Future.sync(() => controller.deleteTransaction(transaction.id))
        .whenComplete(() {
      if (mounted) setState(() => _hiddenIds.remove(transaction.id));
    });

    messenger.clearSnackBars();
    messenger
        .showSnackBar(
          SnackBar(
            content: Text('Deleted "${transaction.title}"'),
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'UNDO',
              onPressed: () => controller.addTransaction(transaction),
            ),
          ),
        )
        .closed
        .then((reason) {
      if (reason != SnackBarClosedReason.action) {
        store.removeAll(transaction.id);
      }
    });
  }

  /// Quick type filter: null = All, otherwise only that type.
  void _selectType(TransactionType? type) {
    final notifier = ref.read(transactionFilterProvider.notifier);
    final current = ref.read(transactionFilterProvider).types;
    for (final t in current.toList()) {
      if (t != type) notifier.toggleType(t);
    }
    if (type != null && !current.contains(type)) notifier.toggleType(type);
  }

  String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    if (d == today) return 'Today';
    if (d == yesterday) return 'Yesterday';
    return DateFormat(d.year == now.year ? 'EEEE, d MMM' : 'd MMM yyyy')
        .format(d);
  }

  String _monthChipLabel(DateTime m) {
    final now = DateTime.now();
    return DateFormat(m.year == now.year ? 'MMM' : 'MMM yyyy').format(m);
  }

  @override
  Widget build(BuildContext context) {
    final allTx = ref.watch(transactionControllerProvider).value ??
        const <TransactionEntity>[];
    final filteredAll = ref
        .watch(filteredTransactionsProvider)
        .where((t) => !_hiddenIds.contains(t.id))
        .toList();
    final filter = ref.watch(transactionFilterProvider);
    final categories = ref.watch(categoriesProvider).value ?? [];
    final accounts = ref.watch(accountsProvider).value ?? [];
    final categoryMap = {for (var c in categories) c.id: c};
    final accountMap = {for (var a in accounts) a.id: a};
    final cs = Theme.of(context).colorScheme;

    final now = DateTime.now();
    final currentMonth = _firstOfMonth(now);
    final searching = _searchController.text.trim().isNotEmpty;
    final viewingCurrent = !_allMonths && !searching && _month == currentMonth;

    // Month summaries from ALL transactions (independent of filters)
    final stats = <DateTime, MonthStat>{};
    for (final t in allTx) {
      final m = _firstOfMonth(t.date);
      final s = stats.putIfAbsent(m, () => MonthStat(m));
      s.count++;
      if (t.isIncome) {
        s.income += t.amountMinor;
      } else if (t.isExpense) {
        s.expense += t.amountMinor;
      }
    }
    final previousMonths = stats.values
        .where((s) => s.month.isBefore(currentMonth))
        .toList()
      ..sort((a, b) => b.month.compareTo(a.month));

    // Rows to show: the selected month (search looks through every month)
    final filtered = (_allMonths || searching)
        ? filteredAll
        : filteredAll
            .where((t) =>
                t.date.year == _month.year && t.date.month == _month.month)
            .toList();

    var income = 0;
    var expense = 0;
    final dayNet = <DateTime, int>{};
    for (final t in filtered) {
      final k = DateTime(t.date.year, t.date.month, t.date.day);
      if (t.isIncome) {
        income += t.amountMinor;
        dayNet[k] = (dayNet[k] ?? 0) + t.amountMinor;
      } else if (t.isExpense) {
        expense += t.amountMinor;
        dayNet[k] = (dayNet[k] ?? 0) - t.amountMinor;
      }
    }

    final grouped =
        filter.sort == SortOption.newest || filter.sort == SortOption.oldest;
    final items = <Object>[];
    if (filtered.isEmpty) items.add(const _EmptyMarker());
    DateTime? lastDay;
    for (final t in filtered) {
      final k = DateTime(t.date.year, t.date.month, t.date.day);
      if (grouped && k != lastDay) {
        items.add(_DayHeader(k, dayNet[k] ?? 0));
        lastDay = k;
      }
      items.add(t);
    }
    if (viewingCurrent && previousMonths.isNotEmpty) {
      items.add(PreviousMonths(
          previousMonths.take(6).toList(), previousMonths.length));
    }

    final hasChipFilters =
        filter.categoryIds.isNotEmpty || filter.accountIds.isNotEmpty;

    final subtitle = (_allMonths || searching)
        ? '${filtered.length} ${searching ? 'matching, all months' : 'in total'}'
        : '${DateFormat(_month.year == now.year ? 'MMMM' : 'MMMM yyyy').format(_month)} · ${filtered.length}';

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: 'Transactions',
              subtitle: subtitle,
              actions: [
                HeaderAction(
                  icon: _isSearchExpanded
                      ? Icons.close_rounded
                      : Icons.search_rounded,
                  tooltip: 'Search',
                  active: _isSearchExpanded,
                  onTap: () {
                    setState(() {
                      _isSearchExpanded = !_isSearchExpanded;
                      if (!_isSearchExpanded) {
                        _searchController.clear();
                        ref
                            .read(transactionFilterProvider.notifier)
                            .setQuery('');
                      }
                    });
                  },
                ),
                const SizedBox(width: 10),
                HeaderAction(
                  icon: Icons.tune_rounded,
                  tooltip: 'Filter and sort',
                  badgeCount: filter.activeCount,
                  active: filter.activeCount > 0,
                  onTap: _openFilterSheet,
                ),
              ],
            ),

            // Search field
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: _isSearchExpanded
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: TextField(
                        controller: _searchController,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search all months',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                        .read(
                                            transactionFilterProvider.notifier)
                                        .setQuery('');
                                    setState(() {});
                                  },
                                )
                              : null,
                        ),
                        onChanged: (val) {
                          ref
                              .read(transactionFilterProvider.notifier)
                              .setQuery(val);
                          setState(() {});
                        },
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),

            // Month chips
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                children: [
                  MonthChip(
                    label: 'This month',
                    selected: !_allMonths && _month == currentMonth,
                    onTap: () => _selectMonth(currentMonth),
                  ),
                  for (final s in previousMonths)
                    MonthChip(
                      label: _monthChipLabel(s.month),
                      selected: !_allMonths && _month == s.month,
                      onTap: () => _selectMonth(s.month),
                    ),
                  if (previousMonths.isNotEmpty)
                    MonthChip(
                      label: 'All',
                      icon: Icons.all_inclusive_rounded,
                      selected: _allMonths,
                      onTap: _selectAll,
                    ),
                ],
              ),
            ),

            // Summary strip
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: SummaryStrip(income: income, expense: expense),
            ),

            // Quick type chips
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  TypeChip(
                    label: 'All',
                    selected: filter.types.isEmpty,
                    onTap: () => _selectType(null),
                  ),
                  TypeChip(
                    label: 'Income',
                    icon: Icons.south_west_rounded,
                    selected: filter.types.contains(TransactionType.income),
                    color: context.palette.income,
                    container: context.palette.incomeContainer,
                    onTap: () => _selectType(TransactionType.income),
                  ),
                  TypeChip(
                    label: 'Expense',
                    icon: Icons.north_east_rounded,
                    selected: filter.types.contains(TransactionType.expense),
                    color: context.palette.expense,
                    container: context.palette.expenseContainer,
                    onTap: () => _selectType(TransactionType.expense),
                  ),
                  TypeChip(
                    label: 'Transfer',
                    icon: Icons.swap_horiz_rounded,
                    selected: filter.types.contains(TransactionType.transfer),
                    color: cs.primary,
                    container: cs.primaryContainer,
                    onTap: () => _selectType(TransactionType.transfer),
                  ),
                ],
              ),
            ),

            if (hasChipFilters)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.clear_all_rounded, size: 16),
                        label: const Text('Clear'),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(transactionFilterProvider.notifier).reset();
                          setState(() {});
                        },
                      ),
                      ...filter.categoryIds.map((cid) => Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: InputChip(
                              label: Text(categoryMap[cid]?.name ?? 'Category'),
                              onDeleted: () => ref
                                  .read(transactionFilterProvider.notifier)
                                  .toggleCategory(cid),
                            ),
                          )),
                      ...filter.accountIds.map((aid) => Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: InputChip(
                              label: Text(accountMap[aid]?.name ?? 'Account'),
                              onDeleted: () => ref
                                  .read(transactionFilterProvider.notifier)
                                  .toggleAccount(aid),
                            ),
                          )),
                    ],
                  ),
                ),
              ),

            // List
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.only(top: 4, bottom: 150),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];

                  if (item is _EmptyMarker) {
                    return EmptyCard(
                      filtered: !filter.isEmpty || searching,
                      monthLabel: DateFormat('MMMM').format(_month),
                      isCurrentMonth: viewingCurrent,
                      hasPrevious: previousMonths.isNotEmpty,
                      onAdd: () => context.push(AppRoutes.addExpense),
                      onClear: () {
                        _searchController.clear();
                        ref.read(transactionFilterProvider.notifier).reset();
                        setState(() {});
                      },
                    );
                  }

                  if (item is _DayHeader) {
                    return DayHeaderRow(
                      label: _dayLabel(item.day),
                      netMinor: item.netMinor,
                    );
                  }

                  if (item is PreviousMonths) {
                    return PreviousMonthsSection(
                      data: item,
                      onSelect: _selectMonth,
                      onShowAll: _selectAll,
                    );
                  }

                  final t = item as TransactionEntity;
                  final cat = categoryMap[t.categoryId];
                  final acc = accountMap[t.accountId];
                  final toAcc =
                      t.toAccountId != null ? accountMap[t.toAccountId] : null;

                  return Dismissible(
                    key: ValueKey(t.id),
                    background: const SwipeBackground(
                      alignment: Alignment.centerLeft,
                      icon: Icons.edit_rounded,
                      label: 'Edit',
                      isDelete: false,
                    ),
                    secondaryBackground: const SwipeBackground(
                      alignment: Alignment.centerRight,
                      icon: Icons.delete_outline_rounded,
                      label: 'Delete',
                      isDelete: true,
                    ),
                    confirmDismiss: (dir) async {
                      if (dir == DismissDirection.startToEnd) {
                        _openEditTransaction(t);
                        return false;
                      }
                      return true;
                    },
                    onDismissed: (_) => _deleteWithUndo(t),
                    child: TxnTile(
                      transaction: t,
                      categoryName: cat?.name ?? 'Category',
                      categoryColor: cat?.colorValue,
                      categoryIconKey: cat?.iconKey,
                      hasReceipt: ref.read(receiptStoreProvider).has(t.id),
                      accountLabel: t.isTransfer
                          ? '${acc?.name ?? 'Cash'} → ${toAcc?.name ?? 'Account'}'
                          : (acc?.name ?? 'Cash'),
                      onTap: () => openTransactionDetails(context, t),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
