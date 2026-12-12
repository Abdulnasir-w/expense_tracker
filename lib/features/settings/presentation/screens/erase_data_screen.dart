import 'package:expense_tracker/core/services/erase_data_service.dart';
import 'package:expense_tracker/shared/widgets/screen_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:expense_tracker/core/router/app_routes.dart';

/// Permanently deletes all data on this phone, after a clear warning and a
/// typed confirmation.
class EraseDataScreen extends ConsumerStatefulWidget {
  const EraseDataScreen({super.key});

  @override
  ConsumerState<EraseDataScreen> createState() => _EraseDataScreenState();
}

class _EraseDataScreenState extends ConsumerState<EraseDataScreen> {
  final _controller = TextEditingController();
  bool _busy = false;

  bool get _confirmed => _controller.text.trim().toUpperCase() == 'ERASE';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _erase() async {
    setState(() => _busy = true);
    await ref.read(eraseDataServiceProvider).eraseAndExit();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    Widget bullet(String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.remove_rounded, size: 18, color: cs.error),
              const SizedBox(width: 8),
              Expanded(child: Text(text, style: tt.bodyMedium)),
            ],
          ),
        );

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: 'Erase all data',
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
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cs.errorContainer.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            color: cs.error, size: 28),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'This permanently deletes everything stored by this app on this phone. It cannot be undone.',
                            style: tt.bodyMedium?.copyWith(
                                color: cs.onErrorContainer,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('What will be deleted',
                      style:
                          tt.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  bullet(
                      'All transactions, accounts, categories, budgets and goals'),
                  bullet('Recurring bills and all reminders'),
                  bullet('Receipt photos and your profile'),
                  bullet('Your settings and your PIN'),
                  const SizedBox(height: 16),
                  Text('What is kept',
                      style:
                          tt.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    'Backups you already saved in Google Drive or exported files stay where they are, and you can restore from them later.',
                    style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () => context.push(AppRoutes.backup),
                    icon: const Icon(Icons.cloud_upload_rounded),
                    label: const Text('Make a backup first'),
                  ),
                  const SizedBox(height: 24),
                  Text('Type ERASE to confirm',
                      style:
                          tt.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _controller,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(hintText: 'ERASE'),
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
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: cs.error,
                    foregroundColor: cs.onError,
                  ),
                  onPressed: (_confirmed && !_busy) ? _erase : null,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.delete_forever_rounded),
                  label: Text(_busy ? 'Erasing…' : 'Erase everything'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
