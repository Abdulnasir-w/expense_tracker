import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../storage/app_prefs.dart';
import 'drive_backup_service.dart';
import 'drive_config.dart';
import '../storage/receipt_store.dart';
import '../../features/accounts/domain/entities/account_entity.dart';
import '../../features/accounts/presentation/controllers/accounts_controller.dart';
import '../../features/budgets/domain/entities/budget_entity.dart';
import '../../features/budgets/presentation/controllers/budgets_controller.dart';
import '../../features/categories/domain/entities/category_entity.dart';
import '../../features/categories/presentation/controllers/categories_controller.dart';
import '../../features/profile/domain/user_profile.dart';
import '../../features/profile/presentation/controllers/profile_controller.dart';
import '../../features/recurring/domain/entities/recurring_rule_entity.dart';
import '../../features/recurring/presentation/controllers/recurring_controller.dart';
import '../../features/transactions/domain/entities/transaction_entity.dart';
import '../../features/transactions/presentation/controllers/transaction_controller.dart';

class BackupInfo {
  BackupInfo({
    required this.exportedAt,
    required this.transactions,
    required this.accounts,
    required this.categories,
    required this.budgets,
    required this.recurring,
    required this.receipts,
  });
  final DateTime? exportedAt;
  final int transactions;
  final int accounts;
  final int categories;
  final int budgets;
  final int recurring;
  final int receipts;
}

/// Creates and restores a single .zip file:
///   backup.json   all data
///   receipts/*    receipt photos
///
/// Restore MERGES by id: items in the backup overwrite items with the same id
/// and missing items are added. Nothing is deleted.
class BackupService {
  BackupService(this._ref);
  final Ref _ref;

  static const schemaVersion = 1;
  static const lastBackupKey = 'last_backup_at';

  DateTime? get lastBackupAt => DateTime.tryParse(
      (_ref.read(appPrefsProvider).box.get(lastBackupKey) as String?) ?? '');

  List<T> _need<T>(AsyncValue<List<T>> v, String what) {
    final value = v.value;
    if (value == null) {
      throw StateError('$what are still loading. Try again in a moment.');
    }
    return value;
  }

  // ───────────────────────── create ─────────────────────────

  Future<File> createBackup() async {
    final txs = _need(_ref.read(transactionControllerProvider), 'Transactions');
    final accounts = _need(_ref.read(accountsProvider), 'Accounts');
    final categories = _need(_ref.read(categoriesProvider), 'Categories');
    final budgets = _need(_ref.read(budgetsProvider), 'Budgets');
    final rules = _need(_ref.read(recurringProvider), 'Recurring rules');
    final profile = _ref.read(profileControllerProvider);
    final store = _ref.read(receiptStoreProvider);

    final archive = Archive();
    final receiptMap = <String, List<String>>{};
    final usedNames = <String>{};

    for (final t in txs) {
      final names = <String>[];
      for (final path in store.get(t.id)) {
        var name = p.basename(path);
        if (!usedNames.add(name)) name = '${t.id}_$name';
        final bytes = await File(path).readAsBytes();
        archive.addFile(ArchiveFile('receipts/$name', bytes.length, bytes));
        names.add(name);
      }
      if (names.isNotEmpty) receiptMap[t.id] = names;
    }

    final data = <String, dynamic>{
      'app': 'expense_tracker',
      'schemaVersion': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': profile?.toMap()?..remove('avatarPath'),
      'categories': categories.map(_categoryToJson).toList(),
      'accounts': accounts.map(_accountToJson).toList(),
      'budgets': budgets.map(_budgetToJson).toList(),
      'recurring': rules.map(_ruleToJson).toList(),
      'transactions': txs.map(_txToJson).toList(),
      'receipts': receiptMap,
      'goals': _ref.read(appPrefsProvider).box.get('goals') ?? const [],
    };

    final jsonBytes =
        utf8.encode(const JsonEncoder.withIndent('  ').convert(data));
    archive.addFile(ArchiveFile('backup.json', jsonBytes.length, jsonBytes));

    final out = ZipEncoder().encode(archive);
    if (out == null) throw StateError('Could not create the backup file.');

    final dir = await getTemporaryDirectory();
    final name =
        'expense_tracker_backup_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.zip';
    final file = File(p.join(dir.path, name));
    await file.writeAsBytes(out, flush: true);
    return file;
  }

  /// Call once the backup file has really been saved, shared or uploaded.
  Future<void> markBackedUp({bool drive = false}) async {
    final box = _ref.read(appPrefsProvider).box;
    final now = DateTime.now().toIso8601String();
    await box.put(lastBackupKey, now);
    if (drive) await box.put('last_drive_backup_at', now);
  }

  /// Weekly silent backup to Google Drive (only if connected and switched on).
  Future<void> runAutoBackup() async {
    try {
      final box = _ref.read(appPrefsProvider).box;
      if (box.get('drive_auto_backup') != true || !DriveConfig.isConfigured)
        return;
      final last =
          DateTime.tryParse((box.get('last_drive_backup_at') as String?) ?? '');
      if (last != null &&
          DateTime.now().difference(last) < const Duration(days: 7)) {
        return;
      }
      final drive = _ref.read(driveBackupServiceProvider);
      if (!await drive.trySilentSignIn()) return;
      final file = await createBackup();
      await drive.upload(file);
      await drive.prune();
      await markBackedUp(drive: true);
    } catch (_) {
      // Silent: a failed auto-backup must never bother the user.
    }
  }

  // ───────────────────────── inspect / restore ─────────────────────────

  Map<String, dynamic> _readJson(Uint8List bytes, Archive archive) {
    final entry = archive.findFile('backup.json');
    if (entry == null) {
      throw const FormatException('This is not an Expense Tracker backup.');
    }
    final data = jsonDecode(utf8.decode(entry.content as List<int>));
    if (data is! Map<String, dynamic> || data['app'] != 'expense_tracker') {
      throw const FormatException('This is not an Expense Tracker backup.');
    }
    final version = (data['schemaVersion'] as int?) ?? 1;
    if (version > schemaVersion) {
      throw const FormatException(
          'This backup was made by a newer version of the app. Update the app first.');
    }
    return data;
  }

  BackupInfo inspect(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final data = _readJson(bytes, archive);
    int n(String k) => (data[k] as List?)?.length ?? 0;
    return BackupInfo(
      exportedAt: DateTime.tryParse((data['exportedAt'] as String?) ?? ''),
      transactions: n('transactions'),
      accounts: n('accounts'),
      categories: n('categories'),
      budgets: n('budgets'),
      recurring: n('recurring'),
      receipts: archive.files
          .where((f) => f.isFile && f.name.startsWith('receipts/'))
          .length,
    );
  }

  Future<void> restore(
    Uint8List bytes, {
    void Function(double progress)? onProgress,
  }) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    final data = _readJson(bytes, archive);

    List<Map<String, dynamic>> list(String k) =>
        ((data[k] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();

    final cats = list('categories');
    final accs = list('accounts');
    final buds = list('budgets');
    final txs = list('transactions');
    final rules = list('recurring');
    final total =
        cats.length + accs.length + buds.length + txs.length + rules.length;
    var done = 0;
    void tick() {
      done++;
      if (total > 0) onProgress?.call(done / total);
    }

    // 1. receipt photos back onto disk
    final docs = await getApplicationDocumentsDirectory();
    final receiptDir = Directory(p.join(docs.path, 'receipts'));
    if (!await receiptDir.exists()) await receiptDir.create(recursive: true);
    final restoredPath = <String, String>{};
    for (final f in archive.files) {
      if (!f.isFile || !f.name.startsWith('receipts/')) continue;
      final name = p.basename(f.name);
      final dest = p.join(receiptDir.path, name);
      if (!await File(dest).exists()) {
        await File(dest).writeAsBytes(f.content as List<int>, flush: true);
      }
      restoredPath[name] = dest;
    }

    // 2. categories & accounts first (everything else points at them)
    final catCtrl = _ref.read(categoriesProvider.notifier);
    final haveCats = _need(_ref.read(categoriesProvider), 'Categories')
        .map((c) => c.id)
        .toSet();
    for (final j in cats) {
      final c = _categoryFromJson(j);
      haveCats.contains(c.id)
          ? await catCtrl.updateCategory(c)
          : await catCtrl.addCategory(c);
      tick();
    }

    final accCtrl = _ref.read(accountsProvider.notifier);
    final haveAccs =
        _need(_ref.read(accountsProvider), 'Accounts').map((a) => a.id).toSet();
    for (final j in accs) {
      final a = _accountFromJson(j);
      haveAccs.contains(a.id)
          ? await accCtrl.updateAccount(a)
          : await accCtrl.addAccount(a);
      tick();
    }

    final budCtrl = _ref.read(budgetsProvider.notifier);
    for (final j in buds) {
      await budCtrl.setBudget(_budgetFromJson(j));
      tick();
    }

    // 3. transactions
    final txCtrl = _ref.read(transactionControllerProvider.notifier);
    final haveTx =
        _need(_ref.read(transactionControllerProvider), 'Transactions')
            .map((t) => t.id)
            .toSet();
    for (final j in txs) {
      final t = _txFromJson(j);
      haveTx.contains(t.id)
          ? await txCtrl.updateTransaction(t)
          : await txCtrl.addTransaction(t);
      tick();
    }

    // 4. recurring rules
    final ruleCtrl = _ref.read(recurringProvider.notifier);
    final haveRules = _need(_ref.read(recurringProvider), 'Recurring rules')
        .map((r) => r.id)
        .toSet();
    for (final j in rules) {
      final r = _ruleFromJson(j);
      haveRules.contains(r.id)
          ? await ruleCtrl.updateRule(r)
          : await ruleCtrl.addRule(r);
      tick();
    }

    // 5. receipt links, goals, profile
    final store = _ref.read(receiptStoreProvider);
    final receipts = (data['receipts'] as Map?) ?? const {};
    for (final e in receipts.entries) {
      final paths = [
        for (final n in (e.value as List))
          if (restoredPath[n as String] != null) restoredPath[n]!
      ];
      if (paths.isNotEmpty) await store.set(e.key as String, paths);
    }

    final box = _ref.read(appPrefsProvider).box;
    if (data['goals'] is List && (data['goals'] as List).isNotEmpty) {
      await box.put('goals', data['goals']);
    }

    final profileMap = data['profile'];
    final current = _ref.read(profileControllerProvider);
    if (profileMap is Map && (current == null || current.name.trim().isEmpty)) {
      await _ref
          .read(profileControllerProvider.notifier)
          .save(UserProfile.fromMap(Map<String, dynamic>.from(profileMap)));
    }
  }

  // ───────────────────────── (de)serialisation ─────────────────────────

  T _enum<T extends Enum>(List<T> values, Object? name, T fallback) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  DateTime _date(Object? v) =>
      DateTime.tryParse((v as String?) ?? '') ?? DateTime.now();

  Map<String, dynamic> _txToJson(TransactionEntity t) => {
        'id': t.id,
        'type': t.type.name,
        'amountMinor': t.amountMinor,
        'currencyCode': t.currencyCode,
        'categoryId': t.categoryId,
        'accountId': t.accountId,
        'toAccountId': t.toAccountId,
        'date': t.date.toIso8601String(),
        'title': t.title,
        'note': t.note,
        'recurringRuleId': t.recurringRuleId,
        'createdAt': t.createdAt.toIso8601String(),
        'updatedAt': t.updatedAt.toIso8601String(),
      };

  TransactionEntity _txFromJson(Map<String, dynamic> j) => TransactionEntity(
        id: j['id'] as String,
        type: _enum(TransactionType.values, j['type'], TransactionType.expense),
        amountMinor: j['amountMinor'] as int,
        currencyCode: (j['currencyCode'] as String?) ?? 'USD',
        categoryId: j['categoryId'] as String,
        accountId: j['accountId'] as String,
        toAccountId: j['toAccountId'] as String?,
        date: _date(j['date']),
        title: (j['title'] as String?) ?? '',
        note: j['note'] as String?,
        recurringRuleId: j['recurringRuleId'] as String?,
        createdAt: _date(j['createdAt']),
        updatedAt: _date(j['updatedAt']),
      );

  Map<String, dynamic> _categoryToJson(CategoryEntity c) => {
        'id': c.id,
        'name': c.name,
        'iconKey': c.iconKey,
        'colorValue': c.colorValue,
        'type': c.type.name,
        'isArchived': c.isArchived,
        'sortOrder': c.sortOrder,
      };

  CategoryEntity _categoryFromJson(Map<String, dynamic> j) => CategoryEntity(
        id: j['id'] as String,
        name: j['name'] as String,
        iconKey: (j['iconKey'] as String?) ?? 'category',
        colorValue: j['colorValue'] as int,
        type: _enum(CategoryType.values, j['type'], CategoryType.expense),
        isArchived: (j['isArchived'] as bool?) ?? false,
        sortOrder: (j['sortOrder'] as int?) ?? 0,
      );

  Map<String, dynamic> _accountToJson(AccountEntity a) => {
        'id': a.id,
        'name': a.name,
        'type': a.type.name,
        'currencyCode': a.currencyCode,
        'initialBalanceMinor': a.initialBalanceMinor,
        'colorValue': a.colorValue,
        'iconKey': a.iconKey,
        'isArchived': a.isArchived,
      };

  AccountEntity _accountFromJson(Map<String, dynamic> j) => AccountEntity(
        id: j['id'] as String,
        name: j['name'] as String,
        type: _enum(AccountType.values, j['type'], AccountType.cash),
        currencyCode: (j['currencyCode'] as String?) ?? 'USD',
        initialBalanceMinor: (j['initialBalanceMinor'] as int?) ?? 0,
        colorValue: j['colorValue'] as int,
        iconKey: (j['iconKey'] as String?) ?? 'cash',
        isArchived: (j['isArchived'] as bool?) ?? false,
      );

  Map<String, dynamic> _budgetToJson(BudgetEntity b) => {
        'id': b.id,
        'categoryId': b.categoryId,
        'limitMinor': b.limitMinor,
        'period': b.period.name,
      };

  BudgetEntity _budgetFromJson(Map<String, dynamic> j) => BudgetEntity(
        id: j['id'] as String,
        categoryId: j['categoryId'] as String?,
        limitMinor: j['limitMinor'] as int,
        period: _enum(BudgetPeriod.values, j['period'], BudgetPeriod.monthly),
      );

  Map<String, dynamic> _ruleToJson(RecurringRuleEntity r) => {
        'id': r.id,
        'type': r.type,
        'amountMinor': r.amountMinor,
        'currencyCode': r.currencyCode,
        'categoryId': r.categoryId,
        'accountId': r.accountId,
        'toAccountId': r.toAccountId,
        'title': r.title,
        'note': r.note,
        'frequency': r.frequency.name,
        'interval': r.interval,
        'startDate': r.startDate.toIso8601String(),
        'endDate': r.endDate?.toIso8601String(),
        'nextDueDate': r.nextDueDate.toIso8601String(),
        'isActive': r.isActive,
        'autoAdd': r.autoAdd,
      };

  RecurringRuleEntity _ruleFromJson(Map<String, dynamic> j) =>
      RecurringRuleEntity(
        id: j['id'] as String,
        type: (j['type'] as String?) ?? 'expense',
        amountMinor: j['amountMinor'] as int,
        currencyCode: (j['currencyCode'] as String?) ?? 'USD',
        categoryId: j['categoryId'] as String,
        accountId: j['accountId'] as String,
        toAccountId: j['toAccountId'] as String?,
        title: (j['title'] as String?) ?? '',
        note: j['note'] as String?,
        frequency: _enum(RecurringFrequency.values, j['frequency'],
            RecurringFrequency.monthly),
        interval: (j['interval'] as int?) ?? 1,
        startDate: _date(j['startDate']),
        endDate: j['endDate'] != null ? _date(j['endDate']) : null,
        nextDueDate: _date(j['nextDueDate']),
        isActive: (j['isActive'] as bool?) ?? true,
        autoAdd: (j['autoAdd'] as bool?) ?? true,
      );
}

final backupServiceProvider =
    Provider<BackupService>((ref) => BackupService(ref));
