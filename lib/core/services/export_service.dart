import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../storage/receipt_store.dart';
import '../../features/accounts/presentation/controllers/accounts_controller.dart';
import '../../features/categories/presentation/controllers/categories_controller.dart';
import '../../features/transactions/domain/entities/transaction_entity.dart';
import '../../features/transactions/presentation/controllers/transaction_controller.dart';

class ExportOptions {
  const ExportOptions(
      {this.from,
      this.to,
      this.includeTransfers = true,
      this.label = 'All time'});
  final DateTime? from; // inclusive
  final DateTime? to; // inclusive
  final bool includeTransfers;
  final String label;
}

/// Creates a spreadsheet-friendly CSV or a printable PDF report.
/// Both are neutral on purpose (ISO dates, "." decimals, currency codes) so
/// they open correctly in Excel and Google Sheets in any country.
class ExportService {
  ExportService(this._ref);
  final Ref _ref;

  List<TransactionEntity> select(ExportOptions o) {
    final all = _ref.read(transactionControllerProvider).value ?? const [];
    final from = o.from == null
        ? null
        : DateTime(o.from!.year, o.from!.month, o.from!.day);
    final to = o.to == null
        ? null
        : DateTime(o.to!.year, o.to!.month, o.to!.day, 23, 59, 59);
    return all.where((t) {
      if (!o.includeTransfers && t.isTransfer) return false;
      if (from != null && t.date.isBefore(from)) return false;
      if (to != null && t.date.isAfter(to)) return false;
      return true;
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  Map<String, String> get _categoryNames => {
        for (final c in _ref.read(categoriesProvider).value ?? const [])
          c.id: c.name
      };
  Map<String, String> get _accountNames => {
        for (final a in _ref.read(accountsProvider).value ?? const [])
          a.id: a.name
      };

  String _stamp() => DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
  String _iso(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  String _major(int minor) => (minor / 100).toStringAsFixed(2);

  // ───────────────────────── CSV ─────────────────────────

  String _cell(String v) {
    final needsQuotes = v.contains(',') ||
        v.contains('"') ||
        v.contains('\n') ||
        v.contains('\r');
    final escaped = v.replaceAll('"', '""');
    return needsQuotes ? '"$escaped"' : escaped;
  }

  Future<File> exportCsv(ExportOptions o) async {
    final txs = select(o);
    final cats = _categoryNames;
    final accs = _accountNames;
    final receipts = _ref.read(receiptStoreProvider);

    final rows = <List<String>>[
      [
        'Date',
        'Type',
        'Title',
        'Category',
        'Account',
        'To account',
        'Amount',
        'Currency',
        'Signed amount',
        'Note',
        'Has receipt',
      ],
      for (final t in txs)
        [
          _iso(t.date),
          t.isIncome ? 'Income' : (t.isTransfer ? 'Transfer' : 'Expense'),
          t.title,
          t.isTransfer ? '' : (cats[t.categoryId] ?? ''),
          accs[t.accountId] ?? '',
          t.toAccountId != null ? (accs[t.toAccountId] ?? '') : '',
          _major(t.amountMinor),
          t.currencyCode,
          // Expenses negative, income positive; transfers left blank so
          // moving money between your own accounts never changes a total.
          t.isTransfer
              ? ''
              : _major(t.isExpense ? -t.amountMinor : t.amountMinor),
          t.note ?? '',
          receipts.has(t.id) ? 'Yes' : 'No',
        ],
    ];

    final text = rows.map((r) => r.map(_cell).join(',')).join('\r\n');
    final dir = await getTemporaryDirectory();
    final file =
        File(p.join(dir.path, 'expense_tracker_export_${_stamp()}.csv'));
    // BOM so Excel reads UTF-8 (accents, Urdu, € ...) correctly.
    await file
        .writeAsBytes([0xEF, 0xBB, 0xBF, ...utf8.encode(text)], flush: true);
    return file;
  }

  // ───────────────────────── PDF ─────────────────────────

  Future<pw.Font?> _font(String asset) async {
    try {
      return pw.Font.ttf(await rootBundle.load(asset));
    } catch (_) {
      return null;
    }
  }

  String _plain(int minor, String code, NumberFormat nf) =>
      '$code ${minor < 0 ? '-' : ''}${nf.format(minor.abs() / 100)}';

  PdfPageFormat get _pageFormat {
    final c = PlatformDispatcher.instance.locale.countryCode;
    return (c == 'US' || c == 'CA' || c == 'MX')
        ? PdfPageFormat.letter
        : PdfPageFormat.a4;
  }

  Future<File> exportPdf(ExportOptions o) async {
    final txs = select(o);
    final cats = _categoryNames;
    final accs = _accountNames;
    final locale = PlatformDispatcher.instance.locale.toString();
    NumberFormat nf;
    try {
      nf = NumberFormat('#,##0.00', locale);
    } catch (_) {
      nf = NumberFormat('#,##0.00');
    }

    // Totals per currency, so mixed-currency data is never added together.
    final income = <String, int>{};
    final expense = <String, int>{};
    final byCategory =
        <String, Map<String, int>>{}; // currency -> category -> minor
    for (final t in txs) {
      if (t.isIncome) {
        income[t.currencyCode] = (income[t.currencyCode] ?? 0) + t.amountMinor;
      } else if (t.isExpense) {
        expense[t.currencyCode] =
            (expense[t.currencyCode] ?? 0) + t.amountMinor;
        final m = byCategory.putIfAbsent(t.currencyCode, () => {});
        final name = cats[t.categoryId] ?? 'Other';
        m[name] = (m[name] ?? 0) + t.amountMinor;
      }
    }
    final currencies = {...income.keys, ...expense.keys}.toList()..sort();

    final regular = await _font('fonts/Roboto-Regular.ttf');
    final bold = await _font('fonts/Roboto-Bold.ttf');
    final theme = (regular != null && bold != null)
        ? pw.ThemeData.withFont(base: regular, bold: bold)
        : pw.ThemeData.base();

    final doc = pw.Document(title: 'Expense report', author: 'Expense Tracker');
    const accent = PdfColor.fromInt(0xFF2F6BEA);
    const grey = PdfColor.fromInt(0xFF64748B);

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: _pageFormat,
          margin: const pw.EdgeInsets.all(32),
          theme: theme,
        ),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: grey)),
        ),
        build: (ctx) => [
          pw.Text('Expense report',
              style: pw.TextStyle(
                  fontSize: 24, fontWeight: pw.FontWeight.bold, color: accent)),
          pw.SizedBox(height: 4),
          pw.Text(
              '${o.label}  ·  ${txs.length} transactions  ·  created ${_iso(DateTime.now())}',
              style: const pw.TextStyle(fontSize: 10, color: grey)),
          pw.SizedBox(height: 18),

          // Summary per currency
          for (final c in currencies)
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  _stat('Income ($c)', _plain(income[c] ?? 0, c, nf)),
                  _stat('Expenses ($c)', _plain(expense[c] ?? 0, c, nf)),
                  _stat('Net ($c)',
                      _plain((income[c] ?? 0) - (expense[c] ?? 0), c, nf)),
                ],
              ),
            ),

          // Spending by category
          for (final c in currencies)
            if ((byCategory[c] ?? {}).isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Text('Spending by category ($c)',
                  style: pw.TextStyle(
                      fontSize: 13, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headerStyle:
                    pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                cellStyle: const pw.TextStyle(fontSize: 9),
                headerDecoration:
                    const pw.BoxDecoration(color: PdfColors.grey200),
                cellAlignments: {
                  1: pw.Alignment.centerRight,
                  2: pw.Alignment.centerRight
                },
                headers: ['Category', 'Amount', 'Share'],
                data: [
                  for (final e
                      in (byCategory[c]!.entries.toList()
                        ..sort((a, b) => b.value.compareTo(a.value))))
                    [
                      e.key,
                      _plain(e.value, c, nf),
                      '${((e.value / (expense[c] ?? 1)) * 100).toStringAsFixed(1)}%',
                    ],
                ],
              ),
            ],

          pw.SizedBox(height: 18),
          pw.Text('Transactions',
              style:
                  pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle:
                pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellAlignments: {4: pw.Alignment.centerRight},
            columnWidths: {
              0: const pw.FixedColumnWidth(58),
              1: const pw.FlexColumnWidth(3),
              2: const pw.FlexColumnWidth(2),
              3: const pw.FlexColumnWidth(2),
              4: const pw.FlexColumnWidth(2.2),
            },
            headers: ['Date', 'Title', 'Category', 'Account', 'Amount'],
            data: [
              for (final t in txs)
                [
                  _iso(t.date),
                  t.title,
                  t.isTransfer ? 'Transfer' : (cats[t.categoryId] ?? ''),
                  t.isTransfer
                      ? '${accs[t.accountId] ?? ''} > ${accs[t.toAccountId] ?? ''}'
                      : (accs[t.accountId] ?? ''),
                  _plain(t.isExpense ? -t.amountMinor : t.amountMinor,
                      t.currencyCode, nf),
                ],
            ],
          ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final file =
        File(p.join(dir.path, 'expense_tracker_report_${_stamp()}.pdf'));
    await file.writeAsBytes(await doc.save(), flush: true);
    return file;
  }

  pw.Widget _stat(String label, String value) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label,
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          pw.SizedBox(height: 2),
          pw.Text(value,
              style:
                  pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        ],
      );
}

final exportServiceProvider =
    Provider<ExportService>((ref) => ExportService(ref));
