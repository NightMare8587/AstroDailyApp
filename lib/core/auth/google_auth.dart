import 'package:google_sign_in/google_sign_in.dart';

import '../config.dart';

class GoogleAuthFailure implements Exception {
  GoogleAuthFailure(this.message);
  final String message;
  @override
  String toString() => 'GoogleAuthFailure($message)';
}

/// What the app needs from Google: an ID token for our backend. A fake replaces this in tests.
abstract class GoogleAuth {
  /// Shows Google's account picker. Returns the ID token, or null when the person cancelled.
  Future<String?> idToken();
  Future<void> signOut();
}

class GoogleSignInAuth implements GoogleAuth {
  GoogleSignInAuth({String? serverClientId}) : _serverClientId = serverClientId ?? AppConfig.googleServerClientId;
  final String _serverClientId;
  Future<void>? _init;

  Future<void> _ensureInitialized() => _init ??= GoogleSignIn.instance.initialize(serverClientId: _serverClientId);

  @override
  Future<String?> idToken() async {
    try {
      await _ensureInitialized();
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) throw GoogleAuthFailure('Google gave no ID token');
      return token;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) return null;
      throw GoogleAuthFailure(e.code.name);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // signing out of Google is best effort: our own session is cleared regardless
    }
  }
}
