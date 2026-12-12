import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../storage/app_prefs.dart';
import 'app_lock_store.dart';

enum UnlockResult { ok, wrong, lockedOut }

class AppLockState {
  const AppLockState({
    this.enabled = false,
    this.locked = false,
    this.cover = false,
    this.biometric = false,
    this.timeoutSeconds = 60,
    this.secureScreen = false,
    this.lockedUntil,
    this.captureSession = false,
    this.widgetLaunchPending = false,
    this.exiting = false,
  });

  final bool enabled;
  final bool locked;

  /// Privacy cover shown while the app is in the background.
  final bool cover;
  final bool biometric;
  final int timeoutSeconds;
  final bool secureScreen;
  final DateTime? lockedUntil;

  /// True while the app was opened from a home-screen widget to add one
  /// entry. Only that add screen is shown; everything else stays locked.
  final bool captureSession;

  /// The app was started by a widget button and its add screen is not on
  /// screen yet. A plain cover hides the home screen until it is.
  final bool widgetLaunchPending;

  /// The add screen was closed after a widget start and the app is leaving.
  final bool exiting;

  AppLockState copyWith({
    bool? enabled,
    bool? locked,
    bool? cover,
    bool? biometric,
    int? timeoutSeconds,
    bool? secureScreen,
    DateTime? lockedUntil,
    bool? captureSession,
    bool? widgetLaunchPending,
    bool? exiting,
    bool clearLockedUntil = false,
  }) =>
      AppLockState(
        enabled: enabled ?? this.enabled,
        locked: locked ?? this.locked,
        cover: cover ?? this.cover,
        biometric: biometric ?? this.biometric,
        timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
        secureScreen: secureScreen ?? this.secureScreen,
        lockedUntil:
            clearLockedUntil ? null : (lockedUntil ?? this.lockedUntil),
        captureSession: captureSession ?? this.captureSession,
        widgetLaunchPending: widgetLaunchPending ?? this.widgetLaunchPending,
        exiting: exiting ?? this.exiting,
      );
}

/// Overridden in main() with `await AppLockStore.create()`.
final appLockStoreProvider = Provider<AppLockStore>((ref) =>
    throw UnimplementedError('Override appLockStoreProvider in main()'));

class AppLockController extends Notifier<AppLockState> {
  static const _channel = MethodChannel('expense_tracker/privacy');
  static const maxFreeAttempts = 5;

  DateTime? _pausedAt;
  DateTime? _skipUntil;
  bool _authBusy = false;

  AppLockStore get _store => ref.read(appLockStoreProvider);
  dynamic get _box => ref.read(appPrefsProvider).box;

  @override
  AppLockState build() {
    final box = _box;
    final enabled = _store.hasPin;
    final secure = box.get('lock_secure') == true;
    if (secure) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _applySecure(true));
    }
    // Started from a widget button? Then no PIN screen: only the add screen
    // will be shown, and a cover hides the home screen until it is ready.
    final launch = _store.launchUri;
    final fromWidget = launch != null && _captureHosts.contains(launch.host);
    final capture = enabled && fromWidget && widgetsSkipLock;
    if (fromWidget) {
      _pendingTimer = Timer(const Duration(seconds: 8), widgetLaunchHandled);
      ref.onDispose(() => _pendingTimer?.cancel());
    }
    if (capture) {
      _captureTimer = Timer(const Duration(seconds: 20), endCapture);
      ref.onDispose(() => _captureTimer?.cancel());
    }

    return AppLockState(
      enabled: enabled,
      locked: enabled, // a cold start always asks for the PIN
      biometric: box.get('lock_biometric') == true,
      timeoutSeconds: (box.get('lock_timeout') as int?) ?? 60,
      secureScreen: secure,
      lockedUntil: DateTime.tryParse((box.get('lock_until') as String?) ?? ''),
      captureSession: capture,
      widgetLaunchPending: fromWidget,
    );
  }

  static const _captureHosts = {
    'add-expense',
    'add-income',
    'scan',
    'quick-add'
  };

  int get pinLength => _store.pinLength;

  int get attemptsLeft =>
      math.max(0, maxFreeAttempts - ((_box.get('lock_failed') as int?) ?? 0));

  // ───────────────────────── unlocking ─────────────────────────

  UnlockResult tryPin(String pin) {
    final now = DateTime.now();
    final until = state.lockedUntil;
    if (until != null && until.isAfter(now)) return UnlockResult.lockedOut;

    if (_store.verify(pin)) {
      _box.put('lock_failed', 0);
      _box.delete('lock_until');
      state = state.copyWith(locked: false, clearLockedUntil: true);
      return UnlockResult.ok;
    }

    final failed = ((_box.get('lock_failed') as int?) ?? 0) + 1;
    _box.put('lock_failed', failed);
    if (failed >= maxFreeAttempts) {
      final secs = switch (failed) { 5 => 30, 6 => 60, 7 => 300, _ => 900 };
      final u = now.add(Duration(seconds: secs));
      _box.put('lock_until', u.toIso8601String());
      state = state.copyWith(lockedUntil: u);
      return UnlockResult.lockedOut;
    }
    return UnlockResult.wrong;
  }

  /// For Settings (already unlocked): check the current PIN without counting
  /// toward lockout.
  bool checkPin(String pin) => _store.verify(pin);

  Future<bool> biometricsAvailable() async {
    try {
      final dynamic auth = LocalAuthentication();
      final can = (await auth.canCheckBiometrics) as bool;
      final supported = (await auth.isDeviceSupported()) as bool;
      return can && supported;
    } catch (_) {
      return false;
    }
  }

  Future<bool> unlockWithBiometrics() async {
    if (!state.enabled || !state.biometric || _authBusy) return false;
    if (state.captureSession || state.exiting || state.widgetLaunchPending)
      return false;
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed)
      return false; // app not in foreground
    _authBusy = true;
    try {
      // Called dynamically so it compiles on both local_auth 2.x and 3.x.
      final dynamic auth = LocalAuthentication();
      final ok = (await auth.authenticate(
          localizedReason: 'Unlock Expense Tracker')) as bool;
      if (ok) {
        _box.put('lock_failed', 0);
        _box.delete('lock_until');
        state = state.copyWith(locked: false, clearLockedUntil: true);
      }
      return ok;
    } catch (e) {
      debugPrint('Biometric unlock failed: $e');
      return false;
    } finally {
      _authBusy = false;
      _pausedAt = null;
    }
  }

  // ───────────────────────── settings ─────────────────────────

  Future<void> enable(String pin) async {
    await _store.setPin(pin);
    final bio = await biometricsAvailable();
    _box.put('lock_biometric', bio);
    _box.put('lock_failed', 0);
    state = state.copyWith(enabled: true, locked: false, biometric: bio);
  }

  Future<void> changePin(String pin) => _store.setPin(pin);

  Future<void> disable() async {
    await _store.clear();
    _box.put('lock_biometric', false);
    _box.put('lock_secure', false);
    _box.put('lock_failed', 0);
    _box.delete('lock_until');
    await _applySecure(false);
    state = const AppLockState();
  }

  void setBiometric(bool on) {
    _box.put('lock_biometric', on);
    state = state.copyWith(biometric: on);
  }

  void setTimeout(int seconds) {
    _box.put('lock_timeout', seconds);
    state = state.copyWith(timeoutSeconds: seconds);
  }

  Future<void> setSecureScreen(bool on) async {
    _box.put('lock_secure', on);
    await _applySecure(on);
    state = state.copyWith(secureScreen: on);
  }

  Future<void> _applySecure(bool on) async {
    try {
      await _channel.invokeMethod('setSecure', on);
    } catch (_) {
      // Not available on this platform.
    }
  }

  // ───────────────────────── lifecycle ─────────────────────────

  void lockNow() {
    if (state.enabled) state = state.copyWith(locked: true);
  }

  /// Call right before opening the camera, a file picker or the share sheet,
  /// so coming back does not ask for the PIN again.
  void skipNextLock([Duration d = const Duration(minutes: 3)]) {
    _skipUntil = DateTime.now().add(d);
  }

  // ───────────────────── add-from-widget (no PIN) ─────────────────────

  Timer? _captureTimer;
  Timer? _pendingTimer;
  Timer? _exitTimer;

  /// Whether widgets may open the add screen without asking for the PIN.
  bool get widgetsSkipLock => _box.get('widget_skip_lock') != false;

  /// Starts a capture session. Returns true if one is active afterwards.
  /// The lock screen is hidden only while the add screen is open; when it
  /// closes, [endCapture] puts the lock back.
  bool beginCapture() {
    if (state.captureSession) return true;
    if (!state.enabled || !widgetsSkipLock) return false;

    // The tap can arrive just before the app resumes. If the auto-lock time
    // has already passed, the app is about to lock, so count it as locked.
    final paused = _pausedAt;
    final aboutToLock = !state.locked &&
        paused != null &&
        DateTime.now().difference(paused).inSeconds >= state.timeoutSeconds;
    if (!state.locked && !aboutToLock)
      return false; // already unlocked: no capture

    state = state.copyWith(captureSession: true, locked: true);
    // Safety net: if the add screen never opens, relock after 15 seconds.
    _captureTimer?.cancel();
    _captureTimer = Timer(const Duration(seconds: 15), endCapture);
    return true;
  }

  /// The add screen is on screen: remove the launch cover.
  void widgetLaunchHandled() {
    _pendingTimer?.cancel();
    if (state.widgetLaunchPending)
      state = state.copyWith(widgetLaunchPending: false);
  }

  /// The add screen was closed after a capture: show a plain cover (no PIN
  /// screen, no fingerprint prompt) while the app closes itself.
  void beginExit() {
    _captureTimer?.cancel();
    state = state.copyWith(captureSession: false, exiting: true);
    // If the app somehow stays open, fall back to the normal lock screen.
    _exitTimer?.cancel();
    _exitTimer = Timer(const Duration(milliseconds: 2500), () {
      state = state.copyWith(exiting: false);
    });
  }

  /// The add screen is on screen: stop the safety timer.
  void captureOpened() => _captureTimer?.cancel();

  void endCapture() {
    _captureTimer?.cancel();
    if (state.captureSession) state = state.copyWith(captureSession: false);
  }

  void onBackgrounded() {
    if (!state.enabled || _authBusy) return;
    final skipping = _skipUntil != null && DateTime.now().isBefore(_skipUntil!);
    // Leaving the app mid-capture (not to the camera or scanner) relocks it.
    if (state.captureSession && !skipping) endCapture();
    _pausedAt ??= DateTime.now();
    if (!state.cover && !state.locked) state = state.copyWith(cover: true);
  }

  void onResumed() {
    if (!state.enabled) return;
    final paused = _pausedAt;
    _pausedAt = null;
    var locked = state.locked;
    final skipping = _skipUntil != null && DateTime.now().isBefore(_skipUntil!);
    if (!locked &&
        paused != null &&
        !skipping &&
        DateTime.now().difference(paused).inSeconds >= state.timeoutSeconds) {
      locked = true;
    }
    state = state.copyWith(cover: false, locked: locked);
  }
}

final appLockProvider =
    NotifierProvider<AppLockController, AppLockState>(AppLockController.new);
