import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase.dart';

class AuthRepository {
  AuthRepository(this._client);
  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;
  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;

  String? get currentEmail => _client.auth.currentUser?.email;

  /// Canonicalize email aliases before sending them to Supabase Auth.
  ///
  /// Smart Pantry treats "user+tag@example.com" as the same account as
  /// "user@example.com" for every email domain. This keeps registration,
  /// login, verification resend and password reset consistent.
  String _canonicalEmail(String email) {
    final normalized = email.trim().toLowerCase();
    final at = normalized.lastIndexOf('@');
    if (at <= 0) return normalized;

    final local = normalized.substring(0, at);
    final domain = normalized.substring(at + 1);

    final plus = local.indexOf('+');
    if (plus >= 0) {
      return local.substring(0, plus) + '@' + domain;
    }

    return normalized;
  }

  String get _emailRedirectTo =>
      kIsWeb ? Uri.base.origin + '/' : 'com.anny.smartpantry://login-callback/';

  Future<void> signIn(String email, String password) async {
    await _client.auth.signInWithPassword(
      email: _canonicalEmail(email),
      password: password,
    );
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    await _client.auth.signUp(
      email: _canonicalEmail(email),
      password: password,
      emailRedirectTo: _emailRedirectTo,
      data: {
        'display_name': displayName.trim(),
      },
    );
  }

  Future<void> resendConfirmation(String email) async {
    await _client.auth.resend(
      type: OtpType.signup,
      email: _canonicalEmail(email),
      emailRedirectTo: _emailRedirectTo,
    );
  }

  Future<void> sendPasswordReset(String email) => _client.auth
      .resetPasswordForEmail(_canonicalEmail(email), redirectTo: _emailRedirectTo);

  Future<void> updatePassword(String password) async {
    await _client.auth.updateUser(UserAttributes(password: password));
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final email = currentEmail;
    if (email == null) {
      throw const AuthException('Please sign in again.');
    }

    await _client.auth.signInWithPassword(
      email: email,
      password: currentPassword,
    );
    await updatePassword(newPassword);
  }

  Future<void> signOut() => _client.auth.signOut();
}