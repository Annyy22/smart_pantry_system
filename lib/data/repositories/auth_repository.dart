import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthRepository {
  AuthRepository(this._client);
  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;
  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;

  String? get currentEmail => _client.auth.currentUser?.email;

  String get _emailRedirectTo =>
      kIsWeb ? '${Uri.base.origin}/' : 'com.anny.smartpantry://login-callback/';

  Future<void> signIn(String email, String password) async {
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    // We use Supabase Auth but handle user profile creation manually
    // To prevent Supabase from sending emails, "Confirm Email" must be disabled 
    // in Supabase Dashboard > Auth > Settings > Email Provider.
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'display_name': displayName.trim(),
      },
    );
    
    final user = response.user;
    if (user != null) {
      await _client.from('profiles').upsert({
        'id': user.id,
        'display_name': displayName.trim(),
        'username': displayName.trim(),
      });
    }
  }

  Future<void> resendConfirmation(String email) async {
    await _client.auth.resend(
      type: OtpType.signup,
      email: email.trim(),
      emailRedirectTo: _emailRedirectTo,
    );
  }

  Future<void> sendPasswordReset(String email) => _client.auth
      .resetPasswordForEmail(email.trim(), redirectTo: _emailRedirectTo);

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
