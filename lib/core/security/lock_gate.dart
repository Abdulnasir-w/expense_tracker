import 'dart:async';
import 'dart:math' as math;

import 'package:expense_tracker/core/services/erase_data_service.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_lock_controller.dart';

/// Put this around the whole app in `MaterialApp.router(builder: ...)`:
///
///   builder: (context, child) => LockGate(child: child ?? const SizedBox.shrink()),
///
/// It shows the PIN screen on top of everything while the app is locked, and
/// a plain privacy cover while the app is in the background.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate> {
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    final lock = ref.read(appLockProvider.notifier);
    _life = AppLifecycleListener(
      onInactive: lock.onBackgrounded,
      onHide: lock.onBackgrounded,
      onPause: lock.onBackgrounded,
      onResume: lock.onResumed,
      onShow: lock.onResumed,
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appLockProvider);
    return Stack(
      children: [
        widget.child,
        if (s.exiting || s.widgetLaunchPending)
          const Positioned.fill(child: _PrivacyCover())
        else if (s.enabled && s.locked && !s.captureSession)
          const Positioned.fill(child: LockScreen())
        else if (s.enabled && s.cover)
          const Positioned.fill(child: _PrivacyCover()),
      ],
    );
  }
}

class _PrivacyCover extends StatelessWidget {
  const _PrivacyCover();

  @override
  Widget build(BuildContext context) {
    final pal = context.palette;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: pal.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(Icons.account_balance_wallet_rounded,
            size: 72, color: pal.onHero.withValues(alpha: 0.9)),
      ),
    );
  }
}

// ───────────────────────── PIN widgets (shared) ─────────────────────────

class PinDots extends StatelessWidget {
  const PinDots(
      {super.key,
      required this.length,
      required this.filled,
      this.error = false});
  final int length;
  final int filled;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.symmetric(horizontal: 9),
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled
                  ? (error ? cs.error : cs.primary)
                  : Colors.transparent,
              border: Border.all(
                color:
                    error ? cs.error : (i < filled ? cs.primary : cs.outline),
                width: 2,
              ),
            ),
          ),
      ],
    );
  }
}

class PinPad extends StatelessWidget {
  const PinPad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.onBiometric,
    this.enabled = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onBiometric;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget digit(String d) => _Key(
        onTap: enabled ? () => onDigit(d) : null,
        child: Text(d,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600)));

    Widget row(List<Widget> k) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: k),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([digit('1'), digit('2'), digit('3')]),
        row([digit('4'), digit('5'), digit('6')]),
        row([digit('7'), digit('8'), digit('9')]),
        row([
          onBiometric != null
              ? _Key(
                  onTap: enabled ? onBiometric : null,
                  plain: true,
                  child: const Icon(Icons.fingerprint_rounded, size: 32),
                )
              : const _Key(plain: true, child: SizedBox.shrink()),
          digit('0'),
          _Key(
            onTap: enabled ? onBackspace : null,
            plain: true,
            child: const Icon(Icons.backspace_outlined, size: 26),
          ),
        ]),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.child, this.onTap, this.plain = false});
  final Widget child;
  final VoidCallback? onTap;
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: plain ? Colors.transparent : cs.surfaceContainerHigh,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 72,
            height: 72,
            child: Center(
              child: DefaultTextStyle.merge(
                style:
                    TextStyle(color: onTap == null ? cs.outline : cs.onSurface),
                child: IconTheme.merge(
                  data: IconThemeData(
                      color: onTap == null ? cs.outline : cs.onSurface),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── lock screen ─────────────────────────

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen>
    with SingleTickerProviderStateMixin {
  String _entered = '';
  String _message = '';
  bool _error = false;
  bool _forgot = false;
  bool _erasing = false;
  Timer? _ticker;

  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  AppLifecycleListener? _life;
  bool _prompting = false;

  bool get _foreground =>
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  /// Android refuses to show the fingerprint dialog while the app is not in
  /// the foreground ("Called after onSaveInstanceState"). So only ask when the
  /// app is fully resumed, and ask again when it comes back.
  Future<void> _promptBiometric() async {
    if (!mounted || _prompting || !_foreground) return;
    _prompting = true;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (mounted && _foreground) {
      await ref.read(appLockProvider.notifier).unlockWithBiometrics();
    }
    _prompting = false;
  }

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: _promptBiometric);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startTicker();
      _promptBiometric();
    });
  }

  @override
  void dispose() {
    _life?.dispose();
    _ticker?.cancel();
    _shake.dispose();
    super.dispose();
  }

  Duration? get _remaining {
    final until = ref.read(appLockProvider).lockedUntil;
    if (until == null) return null;
    final d = until.difference(DateTime.now());
    return d.isNegative ? null : d;
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining == null && _message.startsWith('Too many')) {
        setState(() => _message = '');
      } else if (_remaining != null) {
        setState(() {});
      }
    });
  }

  void _digit(String d) {
    final len = ref.read(appLockProvider.notifier).pinLength;
    if (_entered.length >= len || _remaining != null) return;
    setState(() {
      _entered += d;
      _error = false;
      _message = '';
    });
    if (_entered.length == len) _submit();
  }

  void _submit() {
    final ctrl = ref.read(appLockProvider.notifier);
    final result = ctrl.tryPin(_entered);
    if (result == UnlockResult.ok) return; // the gate hides this screen
    _shake.forward(from: 0);
    setState(() {
      _error = true;
      _entered = '';
      _message = result == UnlockResult.lockedOut
          ? 'Too many attempts.'
          : 'Wrong PIN. ${ctrl.attemptsLeft} ${ctrl.attemptsLeft == 1 ? 'try' : 'tries'} left.';
    });
    if (result == UnlockResult.lockedOut) _startTicker();
  }

  Future<void> _eraseAll() async {
    setState(() => _erasing = true);
    await ref.read(eraseDataServiceProvider).eraseAndExit();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final lock = ref.watch(appLockProvider);
    final len = ref.read(appLockProvider.notifier).pinLength;
    final remaining = _remaining;

    return Material(
      color: cs.surface,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: _forgot
                ? _forgotPanel(context)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: pal.heroGradient,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Icon(Icons.lock_rounded,
                            color: pal.onHero, size: 34),
                      ),
                      const SizedBox(height: 18),
                      Text('Expense Tracker',
                          style: tt.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text('Enter your PIN to continue',
                          style: tt.bodyMedium
                              ?.copyWith(color: cs.onSurfaceVariant)),
                      const SizedBox(height: 28),
                      AnimatedBuilder(
                        animation: _shake,
                        builder: (_, child) => Transform.translate(
                          offset: Offset(
                              math.sin(_shake.value * math.pi * 6) *
                                  10 *
                                  (1 - _shake.value),
                              0),
                          child: child,
                        ),
                        child: PinDots(
                            length: len,
                            filled: _entered.length,
                            error: _error),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 22,
                        child: Text(
                          remaining != null
                              ? 'Try again in ${remaining.inMinutes > 0 ? '${remaining.inMinutes}m ' : ''}${remaining.inSeconds % 60}s'
                              : _message,
                          style: tt.bodySmall?.copyWith(
                              color: cs.error, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(height: 14),
                      PinPad(
                        enabled: remaining == null,
                        onDigit: _digit,
                        onBackspace: () {
                          if (_entered.isNotEmpty) {
                            setState(() => _entered =
                                _entered.substring(0, _entered.length - 1));
                          }
                        },
                        onBiometric: lock.biometric
                            ? () => ref
                                .read(appLockProvider.notifier)
                                .unlockWithBiometrics()
                            : null,
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () => setState(() => _forgot = true),
                        child: const Text('Forgot PIN?'),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _forgotPanel(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.warning_amber_rounded, size: 52, color: cs.error),
        const SizedBox(height: 16),
        Text('Forgot your PIN?',
            style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Text(
          'Your data is stored only on this phone, so we cannot reset the PIN for you.\n\n'
          'You can erase everything and start fresh. If you saved a backup (Google Drive or a file), you can restore it afterwards.',
          textAlign: TextAlign.center,
          style:
              tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant, height: 1.5),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: cs.error,
              foregroundColor: cs.onError,
            ),
            onPressed: _erasing ? null : _eraseAll,
            child: _erasing
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white))
                : const Text('Erase everything and start over'),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _erasing ? null : () => setState(() => _forgot = false),
          child: const Text('Back to PIN'),
        ),
      ],
    );
  }
}
