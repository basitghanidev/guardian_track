import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_sync_service.dart';

/// Graceful Firebase Auth wrapper so Firestore rules can require `request.auth != null`
/// and bind family devices to authenticated UIDs.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  User? get currentUser {
    if (!FirebaseSyncService.isInitialized) return null;
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  String? get currentUid => currentUser?.uid;

  /// Ensures a signed-in Firebase user session exists (anonymous by default for
  /// frictionless family pairing; ready to upgrade to Email/Google auth).
  Future<String?> ensureSignedIn() async {
    if (!FirebaseSyncService.isInitialized) return null;
    try {
      final auth = FirebaseAuth.instance;
      final existing = auth.currentUser;
      if (existing != null) return existing.uid;
      final credential = await auth.signInAnonymously();
      return credential.user?.uid;
    } catch (_) {
      return null;
    }
  }
}
