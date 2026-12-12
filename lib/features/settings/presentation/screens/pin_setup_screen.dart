import 'package:expense_tracker/core/security/app_lock_controller.dart';
import 'package:expense_tracker/core/security/lock_gate.dart';
import 'package:expense_tracker/shared/widgets/screen_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PinMode { create, change, disable }

/// One screen for the three PIN flows:
///  - create:  enter a new PIN, then confirm it
///  - change:  enter the current PIN, then a new one, then confirm
///  - disable: enter the current PIN to switch the lock off
class PinSetupScreen extends ConsumerStatefulWidget {
  const PinSetupScreen({super.key, required this.mode});
  final PinMode mode;

  @override
  ConsumerState<PinSetupScreen> createState() => _PinSetupScreenState();
}

enum _Stage { current, create, confirm }

class _PinSetupScreenState extends ConsumerState<PinSetupScreen> {
  late _Stage _stage =
      widget.mode == PinMode.create ? _Stage.create : _Stage.current;
  String _buffer = '';
  String _first = '';
  int _length = 4;
  bool _error = false;
  String _message = '';
  bool _busy = false;

  int get _targetLength {
    if (_stage == _Stage.current)
      return ref.read(appLockProvider.notifier).pinLength;
    return _length;
  }

  String get _title => switch (_stage) {
        _Stage.current => widget.mode == PinMode.disable
            ? 'Enter your PIN to turn off the lock'
            : 'Enter your current PIN',
        _Stage.create => 'Choose a new PIN',
        _Stage.confirm => 'Confirm your PIN',
      };

  void _digit(String d) {
    if (_busy || _buffer.length >= _targetLength) return;
    setState(() {
      _buffer += d;
      _error = false;
      _message = '';
    });
    if (_buffer.length == _targetLength) _complete();
  }

  Future<void> _complete() async {
    final ctrl = ref.read(appLockProvider.notifier);
    final entered = _buffer;

    switch (_stage) {
      case _Stage.current:
        if (!ctrl.checkPin(entered)) {
          setState(() {
            _error = true;
            _buffer = '';
            _message = 'Wrong PIN. Try again.';
          });
          return;
        }
        if (widget.mode == PinMode.disable) {
          setState(() => _busy = true);
          await ctrl.disable();
          if (mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('App lock is off')));
          }
          return;
        }
        setState(() {
          _stage = _Stage.create;
          _buffer = '';
        });

      case _Stage.create:
        setState(() {
          _first = entered;
          _buffer = '';
          _stage = _Stage.confirm;
        });

      case _Stage.confirm:
        if (entered != _first) {
          setState(() {
            _error = true;
            _buffer = '';
            _first = '';
            _stage = _Stage.create;
            _message = 'The PINs did not match. Start again.';
          });
          return;
        }
        setState(() => _busy = true);
        if (widget.mode == PinMode.create) {
          await ctrl.enable(entered);
        } else {
          await ctrl.changePin(entered);
        }
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(widget.mode == PinMode.create
                  ? 'App lock is on'
                  : 'PIN changed')));
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: switch (widget.mode) {
                PinMode.create => 'Set up app lock',
                PinMode.change => 'Change PIN',
                PinMode.disable => 'Turn off app lock',
              },
              leading: HeaderAction(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () => Navigator.maybePop(context),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    const SizedBox(height: 24),
                    Text(_title,
                        textAlign: TextAlign.center,
                        style: tt.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 22),
                    PinDots(
                        length: _targetLength,
                        filled: _buffer.length,
                        error: _error),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 22,
                      child: Text(_message,
                          style: tt.bodySmall?.copyWith(
                              color: cs.error, fontWeight: FontWeight.w700)),
                    ),
                    if (_stage == _Stage.create &&
                        widget.mode != PinMode.disable) ...[
                      const SizedBox(height: 8),
                      SegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 4, label: Text('4 digits')),
                          ButtonSegment(value: 6, label: Text('6 digits')),
                        ],
                        selected: {_length},
                        onSelectionChanged: (v) => setState(() {
                          _length = v.first;
                          _buffer = '';
                        }),
                      ),
                    ],
                    const SizedBox(height: 20),
                    PinPad(
                      enabled: !_busy,
                      onDigit: _digit,
                      onBackspace: () {
                        if (_buffer.isNotEmpty) {
                          setState(() => _buffer =
                              _buffer.substring(0, _buffer.length - 1));
                        }
                      },
                    ),
                    if (_stage == _Stage.create &&
                        widget.mode == PinMode.create)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 18, 8, 24),
                        child: Text(
                          'There is no way to recover a forgotten PIN, because your data stays on this phone. '
                          'Make a backup so you can restore it if you ever have to reset.',
                          textAlign: TextAlign.center,
                          style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant, height: 1.5),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
