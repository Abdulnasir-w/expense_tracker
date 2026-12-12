/// Google Drive backup needs a one-time setup in Google Cloud Console.
/// Paste the OAuth *Web application* client ID here (see the setup guide).
class DriveConfig {
  DriveConfig._();

  static const String webClientId =
      "474774664080-u4m53an710cq3r993atj62vlit9lspgh.apps.googleusercontent.com";
  //Android Client Id  '474774664080-1lum0u81gk5vslfkb67h3bt5n6jf2icn.apps.googleusercontent.com';

  static bool get isConfigured => !webClientId.startsWith('YOUR_');
}
