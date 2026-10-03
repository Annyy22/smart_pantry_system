import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthRepository {
  AuthRepository(this._client);
  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;
  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;

  String? get currentEmail => _client.auth.currentUser?.email;

  /// Gmail treats addresses with a "+tag" suffix as the same mailbox.
  /// Normalize that alias before sending it to Supabase so one person cannot
  /// create separate Smart Pantry accounts with:
  ///   shinwen0002@gmail.com
  ///   shinwen0002+a@gmail.com
  String _canonicalEmail(String email) {
    final normalized = email.trim().toLowerCase();
    final at = normalized.lastIndexOf('@');
    if (at <= 0) return normalized;

    final local = normalized.substring(0, at);
    final domain = normalized.substring(at + 1);

    if (domain == 'gmail.com' || domain == 'googlemail.com') {
      final plus = local.indexOf('+');
      final baseLocal = plus >= 0 ? local.substring(0, plus) : local;
      return '$baseLocal@gmail.com';
    }

    return normalized;
  }

  String get _emailRedirectTo =>
      kIsWeb ? '${Uri.base.origin}/' : 'com.anny.smartpantry://login-callback/';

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
    // Supabase Auth creates auth.users, hashes the password and sends a
    // unique confirmation email. The database trigger creates the profile.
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

    // Re-authenticate before changing a sensitive credential (FN107).
    await _client.auth.signInWithPassword(
      email: email,
      password: currentPassword,
    );
    await updatePassword(newPassword);
  }

  Future<void> signOut() => _client.auth.signOut();
}
