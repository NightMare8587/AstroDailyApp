import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The tokens the server gave us. The refresh token is a long-lived secret: it only ever lives in secure storage
/// (Keychain on iOS, encrypted preferences on Android), never in SharedPreferences.
class StoredSession {
  const StoredSession({required this.accessToken, required this.refreshToken, required this.accessExpiresAt, this.userJson});
  final String accessToken;
  final String refreshToken;
  final DateTime accessExpiresAt;
  final Map<String, dynamic>? userJson; // last known account, so the app can open offline

  StoredSession copyWith({String? accessToken, String? refreshToken, DateTime? accessExpiresAt, Map<String, dynamic>? userJson}) =>
      StoredSession(
        accessToken: accessToken ?? this.accessToken,
        refreshToken: refreshToken ?? this.refreshToken,
        accessExpiresAt: accessExpiresAt ?? this.accessExpiresAt,
        userJson: userJson ?? this.userJson,
      );

  Map<String, dynamic> toJson() => {
        'a': accessToken,
        'r': refreshToken,
        'e': accessExpiresAt.toUtc().toIso8601String(),
        'u': userJson,
      };

  static StoredSession? fromJson(Map<String, dynamic> j) {
    final a = j['a'], r = j['r'], e = j['e'];
    if (a is! String || r is! String || e is! String) return null;
    final at = DateTime.tryParse(e);
    if (at == null) return null;
    return StoredSession(accessToken: a, refreshToken: r, accessExpiresAt: at, userJson: j['u'] as Map<String, dynamic>?);
  }
}

abstract class TokenStore {
  Future<StoredSession?> read();
  Future<void> write(StoredSession session);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;
  static const _key = 'astrodaily_session';

  @override
  Future<StoredSession?> read() async {
    try {
      final raw = await _s.read(key: _key);
      if (raw == null) return null;
      return StoredSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null; // unreadable or damaged: treat as signed out
    }
  }

  @override
  Future<void> write(StoredSession session) => _s.write(key: _key, value: jsonEncode(session.toJson()));

  @override
  Future<void> clear() => _s.delete(key: _key);
}

class MemoryTokenStore implements TokenStore {
  StoredSession? value;
  @override
  Future<StoredSession?> read() async => value;
  @override
  Future<void> write(StoredSession session) async => value = session;
  @override
  Future<void> clear() async => value = null;
}
