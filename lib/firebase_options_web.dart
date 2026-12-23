import 'package:firebase_core/firebase_core.dart';

/// Public Web Firebase configuration loaded via `--dart-define` flags so no
/// project-specific keys are committed to public source control.
///
/// Example build command:
/// ```bash
/// flutter build web --release \
///   --dart-define=FIREBASE_WEB_API_KEY=... \
///   --dart-define=FIREBASE_WEB_APP_ID=... \
///   --dart-define=FIREBASE_WEB_SENDER_ID=... \
///   --dart-define=FIREBASE_WEB_PROJECT_ID=... \
///   --dart-define=FIREBASE_WEB_AUTH_DOMAIN=... \
///   --dart-define=FIREBASE_WEB_STORAGE_BUCKET=...
/// ```
abstract final class FirebaseWebOptions {
  static const String _apiKey = String.fromEnvironment('FIREBASE_WEB_API_KEY');
  static const String _appId = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const String _senderId =
      String.fromEnvironment('FIREBASE_WEB_SENDER_ID');
  static const String _projectId =
      String.fromEnvironment('FIREBASE_WEB_PROJECT_ID');
  static const String _authDomain =
      String.fromEnvironment('FIREBASE_WEB_AUTH_DOMAIN');
  static const String _storageBucket =
      String.fromEnvironment('FIREBASE_WEB_STORAGE_BUCKET');

  static bool get isConfigured =>
      _apiKey.isNotEmpty && _appId.isNotEmpty && _projectId.isNotEmpty;

  static FirebaseOptions get web => const FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        messagingSenderId: _senderId,
        projectId: _projectId,
        authDomain: _authDomain,
        storageBucket: _storageBucket,
      );
}
