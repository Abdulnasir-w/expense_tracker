import 'dart:io';

import 'package:expense_tracker/core/security/app_lock_controller.dart';
import 'package:expense_tracker/core/services/export_service.dart';
import 'package:expense_tracker/shared/widgets/form_kit.dart';
import 'package:expense_tracker/shared/widgets/screen_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

enum _Range { thisMonth, lastMonth, last3, thisYear, all, custom }

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  _Range _range = _Range.thisMonth;
  DateTimeRange? _custom;
  bool _pdf = false;
  bool _includeTransfers = true;
  bool _busy = false;

  ExportOptions get _options {
    final now = DateTime.now();
    switch (_range) {
      case _Range.thisMonth:
        return ExportOptions(
          from: DateTime(now.year, now.month, 1),
          includeTransfers: _includeTransfers,
          label: DateFormat('MMMM yyyy').format(now),
        );
      case _Range.lastMonth:
        final first = DateTime(now.year, now.month - 1, 1);
        return ExportOptions(
          from: first,
          to: DateTime(now.year, now.month, 0),
          includeTransfers: _includeTransfers,
          label: DateFormat('MMMM yyyy').format(first),
        );
      case _Range.last3:
        return ExportOptions(
          from: DateTime(now.year, now.month - 2, 1),
          includeTransfers: _includeTransfers,
          label: 'Last 3 months',
        );
      case _Range.thisYear:
        return ExportOptions(
          from: DateTime(now.year, 1, 1),
          includeTransfers: _includeTransfers,
          label: '${now.year}',
        );
      case _Range.all:
        return ExportOptions(
            includeTransfers: _includeTransfers, label: 'All time');
      case _Range.custom:
        final c = _custom;
        return ExportOptions(
          from: c?.start,
          to: c?.end,
          includeTransfers: _includeTransfers,
          label: c == null
              ? 'Custom range'
              : '${DateFormat('d MMM yyyy').format(c.start)} to ${DateFormat('d MMM yyyy').format(c.end)}',
        );
    }
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _custom,
    );
    if (picked != null) {
      setState(() {
        _custom = picked;
        _range = _Range.custom;
      });
    }
  }

  Future<File?> _build() async {
    final svc = ref.read(exportServiceProvider);
    final o = _options;
    if (svc.select(o).isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No transactions in that range')));
      return null;
    }
    setState(() => _busy = true);
    try {
      return _pdf ? await svc.exportPdf(o) : await svc.exportCsv(o);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    final file = await _build();
    if (file == null) return;
    ref.read(appLockProvider.notifier).skipNextLock();
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path)],
      subject: _pdf ? 'Expense report' : 'Expense data',
    ));
  }

  Future<void> _save() async {
    final file = await _build();
    if (file == null) return;
    ref.read(appLockProvider.notifier).skipNextLock();
    final saved = await FlutterFileDialog.saveFile(
      params: SaveFileDialogParams(
        sourceFilePath: file.path,
        mimeTypesFilter: [_pdf ? 'application/pdf' : 'text/csv'],
      ),
    );
    if (saved != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Saved to your phone')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final dark = cs.brightness == Brightness.dark;
    final count = ref.read(exportServiceProvider).select(_options).length;

    Widget formatCard(bool pdf, IconData icon, String title, String body) {
      final selected = _pdf == pdf;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _pdf = pdf),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: selected
                  ? cs.primaryContainer.withValues(alpha: 0.6)
                  : (dark ? cs.surfaceContainer : cs.surfaceContainerLowest),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? cs.primary : cs.outlineVariant,
                width: selected ? 1.8 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon,
                    color: selected ? cs.primary : cs.onSurfaceVariant,
                    size: 28),
                const SizedBox(height: 10),
                Text(title,
                    style:
                        tt.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(body,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ),
      );
    }

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: 'Export data',
              subtitle: 'Your data, your file',
              leading: HeaderAction(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () => Navigator.maybePop(context),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  const FormLabel('Period'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoicePill(
                          label: 'This month',
                          selected: _range == _Range.thisMonth,
                          onTap: () =>
                              setState(() => _range = _Range.thisMonth)),
                      ChoicePill(
                          label: 'Last month',
                          selected: _range == _Range.lastMonth,
                          onTap: () =>
                              setState(() => _range = _Range.lastMonth)),
                      ChoicePill(
                          label: 'Last 3 months',
                          selected: _range == _Range.last3,
                          onTap: () => setState(() => _range = _Range.last3)),
                      ChoicePill(
                          label: 'This year',
                          selected: _range == _Range.thisYear,
                          onTap: () =>
                              setState(() => _range = _Range.thisYear)),
                      ChoicePill(
                          label: 'All time',
                          selected: _range == _Range.all,
                          onTap: () => setState(() => _range = _Range.all)),
                      ChoicePill(
                        label: _range == _Range.custom && _custom != null
                            ? _options.label
                            : 'Custom…',
                        icon: Icons.date_range_rounded,
                        selected: _range == _Range.custom,
                        onTap: _pickCustom,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const FormLabel('Format'),
                  Row(
                    children: [
                      formatCard(false, Icons.table_chart_rounded, 'CSV',
                          'For Excel and Google Sheets'),
                      const SizedBox(width: 12),
                      formatCard(
                          true,
                          Icons.picture_as_pdf_rounded,
                          'PDF report',
                          'Summary and categories, ready to print'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Include transfers',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Moves between your own accounts'),
                    value: _includeTransfers,
                    onChanged: (v) => setState(() => _includeTransfers = v),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            size: 18, color: cs.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            count == 0
                                ? 'No transactions in this period.'
                                : '$count ${count == 1 ? 'transaction' : 'transactions'} will be exported.',
                            style: tt.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                  16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: OutlinedButton.icon(
                        onPressed: _busy || count == 0 ? null : _save,
                        icon: const Icon(Icons.save_alt_rounded),
                        label: const Text('Save'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: _busy || count == 0 ? null : _share,
                        icon: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.ios_share_rounded),
                        label: Text(_busy ? 'Preparing…' : 'Share'),
                      ),
                    ),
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
