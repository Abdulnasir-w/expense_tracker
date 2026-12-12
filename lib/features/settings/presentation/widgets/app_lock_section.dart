import 'package:expense_tracker/core/security/app_lock_controller.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/features/settings/presentation/screens/pin_setup_screen.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/group.dart';
import 'package:expense_tracker/features/settings/presentation/widgets/tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Security" group for the Settings screen.
class AppLockSection extends ConsumerStatefulWidget {
  const AppLockSection({super.key});

  @override
  ConsumerState<AppLockSection> createState() => _AppLockSectionState();
}

class _AppLockSectionState extends ConsumerState<AppLockSection> {
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    ref.read(appLockProvider.notifier).biometricsAvailable().then((v) {
      if (mounted) setState(() => _bioAvailable = v);
    });
  }

  void _open(PinMode mode) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(builder: (_) => PinSetupScreen(mode: mode)),
    );
  }

  String _timeoutLabel(int s) => switch (s) {
        0 => 'Immediately',
        30 => 'After 30 seconds',
        60 => 'After 1 minute',
        300 => 'After 5 minutes',
        _ => 'After $s seconds',
      };

  Future<void> _pickTimeout(int current) async {
    final picked = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Lock the app'),
        children: [
          for (final s in const [0, 30, 60, 300])
            RadioListTile<int>(
              value: s,
              groupValue: current,
              title: Text(_timeoutLabel(s)),
              onChanged: (v) => Navigator.pop(c, v),
            ),
        ],
      ),
    );
    if (picked != null) ref.read(appLockProvider.notifier).setTimeout(picked);
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    final ctrl = ref.read(appLockProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final pal = context.palette;

    return Group(
      title: 'Security',
      children: [
        Tile(
          icon: Icons.lock_rounded,
          color: cs.primary,
          title: 'App lock',
          subtitle: lock.enabled
              ? 'On. Ask for a PIN when you open the app'
              : 'Protect your finances with a PIN',
          trailing: Switch(
            value: lock.enabled,
            onChanged: (v) => _open(v ? PinMode.create : PinMode.disable),
          ),
        ),
        if (lock.enabled) ...[
          if (_bioAvailable)
            Tile(
              icon: Icons.fingerprint_rounded,
              color: pal.income,
              title: 'Unlock with biometrics',
              subtitle: 'Fingerprint or face, with your PIN as backup',
              trailing:
                  Switch(value: lock.biometric, onChanged: ctrl.setBiometric),
            ),
          Tile(
            icon: Icons.timer_rounded,
            color: pal.warning,
            title: 'Auto-lock',
            subtitle: _timeoutLabel(lock.timeoutSeconds),
            onTap: () => _pickTimeout(lock.timeoutSeconds),
          ),
          Tile(
            icon: Icons.visibility_off_rounded,
            color: cs.tertiary,
            title: 'Hide in recent apps',
            subtitle: 'Blank preview and no screenshots',
            trailing: Switch(
                value: lock.secureScreen, onChanged: ctrl.setSecureScreen),
          ),
          Tile(
            icon: Icons.password_rounded,
            color: cs.secondary,
            title: 'Change PIN',
            onTap: () => _open(PinMode.change),
          ),
        ],
      ],
    );
  }
}
