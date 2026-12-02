import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../storage/app_prefs.dart';
import 'drive_config.dart';

class DriveBackupFile {
  DriveBackupFile(this.id, this.name, this.createdTime, this.sizeBytes);
  final String id;
  final String name;
  final DateTime? createdTime;
  final int sizeBytes;
}

class DriveBackupException implements Exception {
  DriveBackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Stores backups in the app's private, hidden "appDataFolder" on the user's
/// own Google Drive. The scope `drive.appdata` can only see files this app
/// created, so it never touches the user's other Drive files.
class DriveBackupService {
  DriveBackupService(this._ref);
  final Ref _ref;

  static const _scopes = ['https://www.googleapis.com/auth/drive.appdata'];
  static const _emailKey = 'drive_email';

  bool _initialized = false;
  GoogleSignInAccount? _account;

  String? get connectedEmail =>
      _ref.read(appPrefsProvider).box.get(_emailKey) as String?;

  Future<void> _init() async {
    if (_initialized) return;
    await GoogleSignIn.instance
        .initialize(serverClientId: DriveConfig.webClientId);
    _initialized = true;
  }

  /// Opens the Google account picker. Returns the email.
  Future<String> signIn() async {
    if (!DriveConfig.isConfigured) {
      throw DriveBackupException('Google Drive is not set up yet.');
    }
    await _init();
    try {
      final account =
          await GoogleSignIn.instance.authenticate(scopeHint: _scopes);
      _account = account;
      await _token(); // asks for the Drive permission right away
      await _ref.read(appPrefsProvider).box.put(_emailKey, account.email);
      return account.email;
    } on DriveBackupException {
      rethrow;
    } catch (e) {
      throw DriveBackupException('Sign-in was cancelled or failed.');
    }
  }

  /// Reconnects without showing UI. False if the user must sign in again.
  Future<bool> trySilentSignIn() async {
    if (_account != null) return true;
    if (!DriveConfig.isConfigured || connectedEmail == null) return false;
    try {
      await _init();
      final future = GoogleSignIn.instance.attemptLightweightAuthentication();
      final acc = future == null ? null : await future;
      if (acc != null) {
        _account = acc;
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> signOut() async {
    try {
      await _init();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    _account = null;
    final box = _ref.read(appPrefsProvider).box;
    await box.delete(_emailKey);
    await box.put('drive_auto_backup', false);
  }

  Future<String> _token() async {
    if (_account == null && !await trySilentSignIn()) {
      throw DriveBackupException('Connect Google Drive first.');
    }
    final client = _account!.authorizationClient;
    var auth = await client.authorizationForScopes(_scopes);
    auth ??= await client.authorizeScopes(_scopes);
    return auth.accessToken;
  }

  Future<Map<String, String>> _headers() async =>
      {'Authorization': 'Bearer ${await _token()}'};

  void _check(http.Response r) {
    if (r.statusCode == 401) {
      _account = null;
      throw DriveBackupException('Google sign-in expired. Reconnect Drive.');
    }
    if (r.statusCode == 403) {
      throw DriveBackupException(
          'Drive access was denied. Make sure the Drive API is enabled for your project.');
    }
    if (r.statusCode >= 300) {
      throw DriveBackupException('Google Drive error (${r.statusCode}).');
    }
  }

  Future<List<DriveBackupFile>> list() async {
    final r = await http.get(
      Uri.https('www.googleapis.com', '/drive/v3/files', {
        'spaces': 'appDataFolder',
        'orderBy': 'createdTime desc',
        'pageSize': '20',
        'fields': 'files(id,name,createdTime,size)',
      }),
      headers: await _headers(),
    );
    _check(r);
    final files = (jsonDecode(r.body)['files'] as List?) ?? const [];
    return [
      for (final f in files)
        DriveBackupFile(
          f['id'] as String,
          f['name'] as String,
          DateTime.tryParse((f['createdTime'] as String?) ?? '')?.toLocal(),
          int.tryParse('${f['size'] ?? 0}') ?? 0,
        )
    ];
  }

  Future<void> upload(File file) async {
    final boundary = 'et_${DateTime.now().microsecondsSinceEpoch}';
    final meta = jsonEncode({
      'name': p.basename(file.path),
      'parents': ['appDataFolder'],
    });
    final body = BytesBuilder()
      ..add(utf8.encode(
          '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$meta\r\n'))
      ..add(utf8.encode('--$boundary\r\nContent-Type: application/zip\r\n\r\n'))
      ..add(await file.readAsBytes())
      ..add(utf8.encode('\r\n--$boundary--'));

    final r = await http.post(
      Uri.https('www.googleapis.com', '/upload/drive/v3/files',
          {'uploadType': 'multipart'}),
      headers: {
        ...await _headers(),
        'Content-Type': 'multipart/related; boundary=$boundary',
      },
      body: body.toBytes(),
    );
    _check(r);
  }

  Future<Uint8List> download(String fileId) async {
    final r = await http.get(
      Uri.https(
          'www.googleapis.com', '/drive/v3/files/$fileId', {'alt': 'media'}),
      headers: await _headers(),
    );
    _check(r);
    return r.bodyBytes;
  }

  /// Keeps only the newest [keep] backups on Drive.
  Future<void> prune({int keep = 5}) async {
    final files = await list();
    for (final f in files.skip(keep)) {
      await http.delete(
        Uri.https('www.googleapis.com', '/drive/v3/files/${f.id}'),
        headers: await _headers(),
      );
    }
  }
}

final driveBackupServiceProvider =
    Provider<DriveBackupService>((ref) => DriveBackupService(ref));
