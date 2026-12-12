import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:home_widget/home_widget.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the PIN as a salted, iterated hash in the Android Keystore-backed
/// secure storage. The PIN itself is never stored.
class AppLockStore {
  AppLockStore._(
    this._storage,
    this._hash,
    this._salt,
    this._length,
    this._launchUri,
  );

  static const _kHash = 'app_lock_hash';
  static const _kSalt = 'app_lock_salt';
  static const _kLen = 'app_lock_len';

  final FlutterSecureStorage _storage;
  String? _hash;
  String? _salt;
  int _length;
  Uri? _launchUri;

  /// The widget button that started the app (e.g. expensetracker://add-expense),
  /// or null. Returned once, then cleared, so a screen is never opened twice.
  Uri? takeLaunchUri() {
    final u = _launchUri;
    _launchUri = null;
    return u;
  }

  /// Peek without consuming.
  Uri? get launchUri => _launchUri;

  /// Call once in main() before runApp so the lock is known at first frame.
  static Future<AppLockStore> create() async {
    const storage = FlutterSecureStorage();

    // Was the app started by a home-screen widget button? Known before the
    // first frame, so no PIN screen or home screen flashes up first.
    Uri? launch;
    try {
      launch = await HomeWidget.initiallyLaunchedFromHomeWidget();
    } catch (_) {}

    try {
      final hash = await storage.read(key: _kHash);
      final salt = await storage.read(key: _kSalt);
      final len = int.tryParse(await storage.read(key: _kLen) ?? '') ?? 4;
      return AppLockStore._(storage, hash, salt, len, launch);
    } catch (_) {
      // Keystore unreadable (e.g. after a device restore): behave as "no PIN".
      return AppLockStore._(storage, null, null, 4, launch);
    }
  }

  bool get hasPin => _hash != null && _salt != null;
  int get pinLength => _length;

  static String _derive(String pin, String salt) {
    List<int> bytes = utf8.encode('$salt:$pin');
    for (var i = 0; i < 20000; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return base64Encode(bytes);
  }

  Future<void> setPin(String pin) async {
    final rnd = Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => rnd.nextInt(256)));
    final hash = _derive(pin, salt);
    await _storage.write(key: _kSalt, value: salt);
    await _storage.write(key: _kHash, value: hash);
    await _storage.write(key: _kLen, value: '${pin.length}');
    _salt = salt;
    _hash = hash;
    _length = pin.length;
  }

  bool verify(String pin) {
    if (!hasPin) return false;
    final a = _derive(pin, _salt!);
    final b = _hash!;
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  Future<void> clear() async {
    await _storage.delete(key: _kHash);
    await _storage.delete(key: _kSalt);
    await _storage.delete(key: _kLen);
    _hash = null;
    _salt = null;
  }
}
