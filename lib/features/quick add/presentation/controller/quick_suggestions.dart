import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../categories/domain/entities/category_entity.dart';
import '../../../categories/presentation/controllers/categories_controller.dart';
import '../../../transactions/domain/entities/transaction_entity.dart';
import '../../../transactions/presentation/controllers/transaction_controller.dart';

/// Something the user logs again and again ("Coffee", "Bus pass"): one tap
/// refills the title, category, account and the usual amount.
class QuickSuggestion {
  const QuickSuggestion({
    required this.title,
    required this.categoryId,
    required this.accountId,
    required this.amountMinor,
    required this.count,
  });
  final String title;
  final String categoryId;
  final String accountId;
  final int amountMinor;
  final int count;
}

/// Learned from the user's own history (last 180 days). Nothing leaves the phone.
final quickSuggestionsProvider =
    Provider.family<List<QuickSuggestion>, bool>((ref, income) {
  final txs = ref.watch(transactionControllerProvider).value ?? const [];
  final since = DateTime.now().subtract(const Duration(days: 180));

  final latest = <String, TransactionEntity>{};
  final counts = <String, int>{};
  for (final t in txs) {
    if (t.isTransfer || t.date.isBefore(since)) continue;
    if (income ? !t.isIncome : !t.isExpense) continue;
    final key = t.title.trim().toLowerCase();
    if (key.isEmpty) continue;
    counts[key] = (counts[key] ?? 0) + 1;
    final prev = latest[key];
    if (prev == null || t.date.isAfter(prev.date)) latest[key] = t;
  }

  final keys = latest.keys.toList()
    ..sort((a, b) {
      final c = counts[b]!.compareTo(counts[a]!);
      return c != 0 ? c : latest[b]!.date.compareTo(latest[a]!.date);
    });

  return [
    for (final k in keys.take(8))
      QuickSuggestion(
        title: latest[k]!.title.trim(),
        categoryId: latest[k]!.categoryId,
        accountId: latest[k]!.accountId,
        amountMinor: latest[k]!.amountMinor,
        count: counts[k]!,
      ),
  ];
});

/// How often each category was used recently, to put the usual ones first.
final categoryUsageProvider = Provider<Map<String, int>>((ref) {
  final txs = ref.watch(transactionControllerProvider).value ?? const [];
  final since = DateTime.now().subtract(const Duration(days: 90));
  final out = <String, int>{};
  for (final t in txs) {
    if (t.isTransfer || t.date.isBefore(since)) continue;
    out[t.categoryId] = (out[t.categoryId] ?? 0) + 1;
  }
  return out;
});

/// Picks a category for a merchant name: first from what the user chose
/// before for the same name, then from common words (cafe, fuel, pharmacy...).
class CategorySuggester {
  CategorySuggester(this._ref);
  final Ref _ref;

  static const _hints = <(List<String>, List<String>)>[
    (
      ['restaurant', 'cafe', 'coffee', 'pizza', 'burger', 'grill', 'bakery', 'bistro', 'diner', 'kitchen', 'mcdonald', 'kfc', 'subway', 'starbucks', 'food', 'supermarket', 'grocer', 'market', 'mart', 'bakkerij', 'boulangerie'],
      ['food', 'dining', 'grocer', 'restaurant', 'meal'],
    ),
    (
      ['fuel', 'petrol', 'gas station', 'shell', 'bp ', 'total energies', 'taxi', 'uber', 'lyft', 'parking', 'toll', 'metro', 'railway', 'airline', 'tankstelle'],
      ['transport', 'fuel', 'travel', 'car', 'taxi'],
    ),
    (
      ['pharmacy', 'chemist', 'clinic', 'hospital', 'dental', 'medical', 'apotheke', 'pharmacie', 'farmacia'],
      ['health', 'medical', 'pharmacy', 'care'],
    ),
    (
      ['electric', 'water board', 'internet', 'broadband', 'telecom', 'mobile', 'utility', 'energy', 'gas bill'],
      ['bill', 'utilit', 'internet', 'phone'],
    ),
    (
      ['cinema', 'movie', 'netflix', 'spotify', 'game', 'theatre', 'concert'],
      ['entertain', 'fun', 'leisure', 'subscription'],
    ),
    (
      ['store', 'shop', 'boutique', 'fashion', 'clothing', 'apparel', 'electronics', 'ikea', 'zara', 'h&m', 'amazon'],
      ['shopping', 'cloth', 'general'],
    ),
    (
      ['school', 'college', 'university', 'books', 'tuition', 'academy'],
      ['education', 'school', 'learn'],
    ),
  ];

  String? suggest({String? title, bool income = false}) {
    final name = title?.trim().toLowerCase();
    if (name == null || name.isEmpty) return null;

    // 1. What the user chose last time for the same name
    final txs = _ref.read(transactionControllerProvider).value ?? const [];
    final tally = <String, int>{};
    for (final t in txs) {
      if (t.isTransfer || t.title.trim().toLowerCase() != name) continue;
      if (income ? !t.isIncome : !t.isExpense) continue;
      tally[t.categoryId] = (tally[t.categoryId] ?? 0) + 1;
    }
    if (tally.isNotEmpty) {
      return (tally.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
    }

    // 2. Common words, matched against the user's own category names
    final cats = (_ref.read(categoriesProvider).value ?? const [])
        .where((c) => income
            ? (c.type == CategoryType.income || c.type == CategoryType.both)
            : (c.type == CategoryType.expense || c.type == CategoryType.both))
        .toList();
    for (final hint in _hints) {
      if (!hint.$1.any(name.contains)) continue;
      for (final c in cats) {
        final n = c.name.toLowerCase();
        if (hint.$2.any(n.contains)) return c.id;
      }
    }
    return null;
  }
}

final categorySuggesterProvider =
    Provider<CategorySuggester>((ref) => CategorySuggester(ref));