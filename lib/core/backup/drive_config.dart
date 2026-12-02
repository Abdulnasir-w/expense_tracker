/// Google Drive backup needs a one-time setup in Google Cloud Console.
/// Paste the OAuth *Web application* client ID here (see the setup guide).
class DriveConfig {
  DriveConfig._();

  static const String webClientId =
      'YOUR_WEB_CLIENT_ID.apps.googleusercontent.com';

  static bool get isConfigured => !webClientId.startsWith('YOUR_');
}
