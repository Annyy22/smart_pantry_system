import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthRepository {
  AuthRepository(this._client) {
    // Capture recovery events before the widget tree is mounted. Supabase
    // completes the initial deep-link exchange immediately after initialize.
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        _passwordRecoveryActive = true;
      } else if (state.event == AuthChangeEvent.signedOut) {
        _passwordRecoveryActive = false;
      }
    });
  }

  final SupabaseClient _client;
  late final StreamSubscription<AuthState> _authSubscription;
  bool _passwordRecoveryActive = false;

  bool get isPasswordRecoveryActive => _passwordRecoveryActive;

  void dispose() => _authSubscription.cancel();

  User? get currentUser => _client.auth.currentUser;
  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;

  String? get currentEmail => _client.auth.currentUser?.email;

  /// Optional production callback for Flutter Web builds.
  ///
  /// Example:
  /// --dart-define=SMART_PANTRY_WEB_AUTH_REDIRECT=https://your-domain.example/
  static const String _webAuthRedirect = String.fromEnvironment(
    'SMART_PANTRY_WEB_AUTH_REDIRECT',
  );

  /// This URI must match the Android intent-filter in AndroidManifest.xml.
  static const String _mobileAuthRedirect =
      'com.anny.smartpantry://login-callback/';

  /// Canonicalize email aliases before sending them to Supabase Auth.
  ///
  /// Smart Pantry treats "user+tag@example.com" as the same account as
  /// "user@example.com" for every email domain.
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

  String get _emailRedirectTo {
    // Native Android builds must return to the installed Smart Pantry app.
    if (!kIsWeb) return _mobileAuthRedirect;

    // Production web builds should supply their stable public URL at build
    // time. Never silently generate a localhost confirmation link in release.
    final configuredRedirect = _webAuthRedirect.trim();
    if (configuredRedirect.isNotEmpty) return configuredRedirect;

    final currentUri = Uri.base;
    final isLocalhost =
        currentUri.host == 'localhost' || currentUri.host == '127.0.0.1';

    if (kReleaseMode && isLocalhost) {
      throw StateError(
        'A production web authentication redirect is required. '
        'Build with --dart-define=SMART_PANTRY_WEB_AUTH_REDIRECT='
        'https://your-deployed-domain.example/',
      );
    }

    // Keep the current origin for local Flutter Web development. The browser
    // that started PKCE signup must also complete the callback.
    return currentUri.origin + '/';
  }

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

  /// Requests a password-recovery email.
  ///
  /// The hosted Supabase **Reset Password** template must render
  /// {{ .Token }} (and must not render {{ .ConfirmationURL }}) so this
  /// request delivers the six-digit recovery code entered by the app.
  /// A redirect URL is intentionally omitted: this flow verifies the code
  /// in-app with OtpType.recovery and does not use a recovery deep link.
  Future<void> sendPasswordReset(String email) => _client.auth
      .resetPasswordForEmail(_canonicalEmail(email));

  /// Verifies the recovery OTP and establishes the restricted password-recovery session.
  Future<void> verifyPasswordResetOtp(String email, String token) async {
    await _client.auth.verifyOTP(
      email: _canonicalEmail(email),
      token: token.trim(),
      type: OtpType.recovery,
    );
    _passwordRecoveryActive = true;
  }

  Future<void> updatePassword(String password) async {
    if (!_passwordRecoveryActive) {
      throw const AuthException(
        'Verify the six-digit recovery code from your email before updating your password.',
      );
    }
    await _client.auth.updateUser(UserAttributes(password: password));
  }

  Future<void> verifyCurrentPassword(String currentPassword) async {
    final email = currentEmail;
    if (email == null) {
      throw const AuthException('Please sign in again.');
    }
    await _client.auth.signInWithPassword(
      email: email,
      password: currentPassword,
    );
  }

  Future<void> setNewPassword(String newPassword) async {
    if (_client.auth.currentSession == null) {
      throw const AuthException('Your session has expired. Please sign in again.');
    }
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> signOut() => _client.auth.signOut();
}