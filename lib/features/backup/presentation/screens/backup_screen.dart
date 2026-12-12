import 'dart:typed_data';

import 'package:expense_tracker/core/backup/backup_service.dart';
import 'package:expense_tracker/core/backup/drive_backup_service.dart';
import 'package:expense_tracker/core/backup/drive_config.dart';
import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/security/app_lock_controller.dart';
import 'package:expense_tracker/core/notification/reminder_coordinator.dart';
import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/features/settings/presentation/controllers/notification_setting_controller.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/group.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/tile.dart';
import 'package:expense_tracker/shared/widgets/screen_header.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  // Rebuild trigger after prefs-backed values change.
  int _tick = 0;
  void _refresh() => setState(() => _tick++);

  BackupService get _backup => ref.read(backupServiceProvider);
  DriveBackupService get _drive => ref.read(driveBackupServiceProvider);

  // ───────────────────────── helpers ─────────────────────────

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Runs [task] behind a spinner dialog and reports errors in a snackbar.
  Future<T?> _busy<T>(String message, Future<T> Function() task) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 3)),
              const SizedBox(width: 18),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      ),
    );
    try {
      return await task();
    } on DriveBackupException catch (e) {
      _snack(e.message);
    } on FormatException catch (e) {
      _snack(e.message);
    } on StateError catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Something went wrong: $e');
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
    return null;
  }

  Future<void> _afterBackup({bool drive = false}) async {
    await _backup.markBackedUp(drive: drive);
    await ref.read(reminderCoordinatorProvider).sync(); // push the reminder out
    _refresh();
  }

  // ───────────────────────── this phone / share ─────────────────────────

  Future<void> _saveToPhone() async {
    ref.read(appLockProvider.notifier).skipNextLock();
    final file = await _busy('Creating backup…', _backup.createBackup);
    if (file == null) return;
    final saved = await FlutterFileDialog.saveFile(
      params: SaveFileDialogParams(
        sourceFilePath: file.path,
        mimeTypesFilter: const ['application/zip'],
      ),
    );
    if (saved != null) {
      await _afterBackup();
      _snack('Backup saved to your phone');
    }
  }

  Future<void> _share() async {
    ref.read(appLockProvider.notifier).skipNextLock();
    final file = await _busy('Creating backup…', _backup.createBackup);
    if (file == null) return;
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path)],
      subject: 'Expense Tracker backup',
      text: 'My Expense Tracker backup',
    ));
    await _afterBackup();
  }

  // ───────────────────────── Google Drive ─────────────────────────

  Future<void> _connectDrive() async {
    ref.read(appLockProvider.notifier).skipNextLock();
    final email = await _busy('Connecting…', _drive.signIn);
    if (email != null) {
      _refresh();
      _snack('Connected as $email');
    }
  }

  Future<void> _disconnectDrive() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Disconnect Google Drive?'),
        content: const Text(
            'Existing backups stay in your Drive. Automatic backups will stop.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Disconnect')),
        ],
      ),
    );
    if (ok != true) return;
    await _drive.signOut();
    _refresh();
  }

  Future<void> _backupToDrive() async {
    final done = await _busy('Backing up to Google Drive…', () async {
      final file = await _backup.createBackup();
      await _drive.upload(file);
      await _drive.prune();
      return true;
    });
    if (done == true) {
      await _afterBackup(drive: true);
      _snack('Backed up to Google Drive');
    }
  }

  Future<void> _restoreFromDrive() async {
    final files = await _busy('Looking for backups…', _drive.list);
    if (files == null || !mounted) return;
    if (files.isEmpty) {
      _snack('No backups found on Google Drive');
      return;
    }
    final picked = await showModalBottomSheet<DriveBackupFile>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Choose a backup',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
            ),
            for (final f in files)
              ListTile(
                leading: const Icon(Icons.cloud_done_rounded),
                title: Text(f.createdTime != null
                    ? DateFormat('d MMM yyyy, h:mm a').format(f.createdTime!)
                    : f.name),
                subtitle: Text('${(f.sizeBytes / 1024).toStringAsFixed(0)} KB'),
                onTap: () => Navigator.pop(ctx, f),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null) return;
    final bytes = await _busy('Downloading…', () => _drive.download(picked.id));
    if (bytes != null) await _confirmAndRestore(bytes);
  }

  // ───────────────────────── restore from file ─────────────────────────

  Future<void> _restoreFromFile() async {
    ref.read(appLockProvider.notifier).skipNextLock();
    final x = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
        label: 'Backup',
        extensions: ['zip'],
        mimeTypes: ['application/zip', 'application/x-zip-compressed'],
        uniformTypeIdentifiers: ['public.zip-archive'],
      ),
    ]);
    if (x == null) return;
    final bytes = await _busy('Reading file…', x.readAsBytes);
    if (bytes != null) await _confirmAndRestore(bytes);
  }

  Future<void> _confirmAndRestore(Uint8List bytes) async {
    BackupInfo info;
    try {
      info = _backup.inspect(bytes);
    } on FormatException catch (e) {
      _snack(e.message);
      return;
    } catch (_) {
      _snack('That file could not be read as a backup.');
      return;
    }
    if (!mounted) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Restore this backup?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (info.exportedAt != null)
              Text(
                  'Made on ${DateFormat('d MMM yyyy, h:mm a').format(info.exportedAt!)}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Text('${info.transactions} transactions\n'
                '${info.accounts} accounts\n'
                '${info.categories} categories\n'
                '${info.budgets} budgets\n'
                '${info.recurring} recurring rules\n'
                '${info.receipts} receipt photos'),
            const SizedBox(height: 12),
            Text(
              'Items with the same ID are replaced by the backup version. '
              'Nothing on this phone is deleted.',
              style: Theme.of(c).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Restore')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final progress = ValueNotifier<double>(0);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Restoring…'),
          content: ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (_, v, __) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: v == 0 ? null : v),
                const SizedBox(height: 10),
                Text('${(v * 100).round()}%'),
              ],
            ),
          ),
        ),
      ),
    );
    try {
      await _backup.restore(bytes, onProgress: (v) => progress.value = v);
      await ref.read(reminderCoordinatorProvider).sync();
      _snack('Backup restored');
    } catch (e) {
      _snack('Restore failed: $e');
    } finally {
      progress.dispose();
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      _refresh();
    }
  }

  // ───────────────────────── Drive setup help ─────────────────────────

  void _showSetupHelp() {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Set up Google Drive'),
        content: const SingleChildScrollView(
          child: Text(
            'Google Drive backup needs a one-time setup by the developer:\n\n'
            '1. In Google Cloud Console, create a project and enable "Google Drive API".\n'
            '2. Set up the OAuth consent screen and add the scope .../auth/drive.appdata.\n'
            '3. Create an OAuth client of type Android (package name + SHA-1) and one of type Web.\n'
            '4. Paste the Web client ID into lib/core/backup/drive_config.dart.\n\n'
            'Until then you can still save to your phone or share the backup to Drive from the share sheet.',
          ),
        ),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(c), child: const Text('OK')),
        ],
      ),
    );
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    // _tick makes this rebuild after prefs-backed values change.
    // ignore: unused_local_variable
    final t = _tick;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final box = ref.watch(appPrefsProvider).box;
    final settings = ref.watch(notificationSettingsProvider);

    final last = _backup.lastBackupAt;
    final days = last == null ? null : DateTime.now().difference(last).inDays;
    final stale = last == null || days! > 30;

    final heroTitle = last == null
        ? 'No backup yet'
        : (days == 0
            ? 'Backed up today'
            : 'Backed up $days ${days == 1 ? 'day' : 'days'} ago');
    final heroBody = last == null
        ? 'Your data lives only on this phone. If you lose it or reset it, everything is gone.'
        : DateFormat('d MMM yyyy, h:mm a').format(last);

    final email = _drive.connectedEmail;
    final autoOn = box.get('drive_auto_backup') == true;

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: 'Backup & restore',
              subtitle: 'Keep your data safe',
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
                  // Status hero
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: stale
                            ? [const Color(0xFFB45309), const Color(0xFF92400E)]
                            : pal.heroGradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: pal.onHero.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            stale
                                ? Icons.cloud_off_rounded
                                : Icons.cloud_done_rounded,
                            color: pal.onHero,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(heroTitle,
                                  style: tt.titleMedium?.copyWith(
                                      color: pal.onHero,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 2),
                              Text(heroBody,
                                  style: tt.bodySmall?.copyWith(
                                      color:
                                          pal.onHero.withValues(alpha: 0.85))),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Google Drive
                  Group(
                    title: 'Google Drive',
                    children: [
                      if (!DriveConfig.isConfigured)
                        Tile(
                          icon: Icons.cloud_rounded,
                          color: cs.tertiary,
                          title: 'Google Drive',
                          subtitle: 'Needs a one-time setup. Tap to see how',
                          onTap: _showSetupHelp,
                        )
                      else if (email == null)
                        Tile(
                          icon: Icons.cloud_rounded,
                          color: cs.primary,
                          title: 'Connect Google Drive',
                          subtitle: 'Keep a private copy in your own Drive',
                          onTap: _connectDrive,
                        )
                      else ...[
                        Tile(
                          icon: Icons.account_circle_rounded,
                          color: pal.income,
                          title: 'Connected',
                          subtitle: email,
                          trailing: TextButton(
                              onPressed: _disconnectDrive,
                              child: const Text('Disconnect')),
                        ),
                        Tile(
                          icon: Icons.cloud_upload_rounded,
                          color: cs.primary,
                          title: 'Back up to Drive now',
                          subtitle:
                              'Saves in a hidden app folder. Keeps the last 5',
                          onTap: _backupToDrive,
                        ),
                        Tile(
                          icon: Icons.cloud_download_rounded,
                          color: cs.secondary,
                          title: 'Restore from Drive',
                          subtitle: 'Pick one of your saved backups',
                          onTap: _restoreFromDrive,
                        ),
                        Tile(
                          icon: Icons.autorenew_rounded,
                          color: pal.warning,
                          title: 'Automatic weekly backup',
                          subtitle: 'Runs quietly when you open the app',
                          trailing: Switch(
                            value: autoOn,
                            onChanged: (v) async {
                              await box.put('drive_auto_backup', v);
                              if (v) _backup.runAutoBackup();
                              _refresh();
                            },
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Phone / share
                  Group(
                    title: 'This phone',
                    children: [
                      Tile(
                        icon: Icons.save_alt_rounded,
                        color: cs.primary,
                        title: 'Save to phone',
                        subtitle:
                            'Choose a folder, like Downloads or a USB drive',
                        onTap: _saveToPhone,
                      ),
                      Tile(
                        icon: Icons.ios_share_rounded,
                        color: cs.tertiary,
                        title: 'Share backup',
                        subtitle:
                            'Send to Drive, WhatsApp, email or another app',
                        onTap: _share,
                      ),
                    ],
                  ),

                  Group(
                    title: 'Restore',
                    children: [
                      Tile(
                        icon: Icons.restore_rounded,
                        color: cs.secondary,
                        title: 'Restore from a backup file',
                        subtitle: 'Pick a .zip file you saved earlier',
                        onTap: _restoreFromFile,
                      ),
                    ],
                  ),

                  Group(
                    title: 'Reminder',
                    children: [
                      Tile(
                        icon: Icons.notifications_active_rounded,
                        color: pal.warning,
                        title: 'Monthly backup reminder',
                        subtitle:
                            'A nudge when your last backup is a month old',
                        trailing: Switch(
                          value: settings.backupReminder,
                          onChanged: (v) async {
                            if (v) {
                              await ref
                                  .read(notificationServiceProvider)
                                  .requestPermission();
                            }
                            await ref
                                .read(notificationSettingsProvider.notifier)
                                .update(settings.copyWith(backupReminder: v));
                          },
                        ),
                      ),
                    ],
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                    child: Text(
                      'A backup is one .zip file with your transactions, accounts, '
                      'categories, budgets, recurring rules, savings goals and receipt photos. '
                      'Restoring merges it into this phone and never deletes anything. '
                      'Your profile photo is not included.',
                      style: tt.bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant, height: 1.5),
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
