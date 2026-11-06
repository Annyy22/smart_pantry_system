import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../viewmodels/viewmodels.dart';
import '../../data/repositories/auth_repository.dart';
import '../widgets/common_widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({this.onPasswordResetRequested, super.key});

  final ValueChanged<String>? onPasswordResetRequested;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isSignUp = false;
  bool _obscure = true;
  bool _canResendConfirmation = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final vm = context.read<AuthViewModel>();
    final ok = _isSignUp
        ? await vm.signUp(_name.text, _email.text, _password.text)
        : await vm.signIn(_email.text, _password.text);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _canResendConfirmation =
            vm.error?.toLowerCase().contains('confirm your email') == true;
      });
      showError(context, vm.error);
    } else if (!_isSignUp) {
      // AuthGate owns route changes and reacts to the Supabase signedIn event.
    } else if (_isSignUp) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account created. Check your email and confirm your email address before signing in.',
          ),
        ),
      );
      setState(() {
        _isSignUp = false;
        _password.clear();
      });
    }
  }

  Future<void> _resendConfirmation() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      showError(context, 'Enter your registered email address first.');
      return;
    }
    final vm = context.read<AuthViewModel>();
    final ok = await vm.resendConfirmation(email);
    if (!mounted) return;
    if (ok) {
      setState(() => _canResendConfirmation = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Confirmation email sent.')));
    } else {
      showError(context, vm.error);
    }
  }

  Future<void> _forgotPassword() async {
    final controller = TextEditingController(text: _email.text);
    final email = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          28,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 28,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BrandMark(compact: true),
            const SizedBox(height: 26),
            Text(
              'Forgot Password?',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter your registered email address. We will send you a one-time verification code.',
            ),
            const SizedBox(height: 20),
            TextField(
              controller: controller,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email address'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Send verification code'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (email == null || email.isEmpty || !mounted) return;
    final vm = context.read<AuthViewModel>();
    final ok = await vm.resetPassword(email);
    if (!mounted) return;
    if (ok) {
      widget.onPasswordResetRequested?.call(email);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verification code sent. Check your email.')),
      );
    } else {
      showError(context, vm.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AuthViewModel>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: BrandMark()),
                    const SizedBox(height: 14),
                    Text(_isSignUp ? 'Create your pantry' : 'Welcome back',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.ink)),
                    const SizedBox(height: 7),
                    Text(_isSignUp ? 'A little more personal. A lot more delicious.' : 'Your kitchen is ready when you are.',
                      textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 28),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: const Color(0xFFF0F1ED), borderRadius: BorderRadius.circular(30)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          _authTab('Login', !_isSignUp, () => setState(() { _isSignUp = false; _canResendConfirmation = false; })),
                          _authTab('Sign Up', _isSignUp, () => setState(() { _isSignUp = true; _canResendConfirmation = false; })),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 26),
                    if (_isSignUp) ...[
                      TextFormField(controller: _name, textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline)),
                        validator: (value) => (value?.trim().length ?? 0) < 2 ? 'Enter your name' : null),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.mail_outline)),
                      validator: (value) => (value?.contains('@') ?? false) ? null : 'Enter a valid email'),
                    const SizedBox(height: 14),
                    TextFormField(controller: _password, obscureText: _obscure, onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility))),
                      validator: (value) => (value?.length ?? 0) < 8 ? 'Use at least 8 characters' : null),
                    if (!_isSignUp)
                      Align(alignment: Alignment.centerRight,
                        child: TextButton(onPressed: vm.isLoading ? null : _forgotPassword, child: const Text('Forgot Password?')))
                    else
                      const SizedBox(height: 18),
                    const SizedBox(height: 6),
                    FilledButton(
                      onPressed: vm.isLoading ? null : _submit,
                      child: vm.isLoading
                        ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_isSignUp ? 'Create Account' : 'Sign In')),
                    if (!_isSignUp && _canResendConfirmation) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(onPressed: vm.isLoading ? null : _resendConfirmation,
                        icon: const Icon(Icons.mark_email_unread_outlined), label: const Text('Resend confirmation email')),
                    ],
                    if (_isSignUp) ...[
                      const SizedBox(height: 18),
                      const Text(
                        'Your food preferences can be personalized after creating your account.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _authTab(String label, bool selected, VoidCallback onTap) => InkWell(
    borderRadius: BorderRadius.circular(24), onTap: onTap,
    child: AnimatedContainer(duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 11),
      decoration: BoxDecoration(color: selected ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(24)),
      child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? AppColors.green : AppColors.muted))),
  );

}

class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({required this.email, super.key});

  final String email;

  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  final _key = GlobalKey<FormState>();
  final _otp = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _obscure = true;
  bool _obscureConfirmation = true;

  @override
  void dispose() {
    _otp.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _verifyCode() async {
    if (_otp.text.trim().length != 6) {
      showError(context, 'Enter the 6-digit code sent to your email.');
      return;
    }
    final vm = context.read<AuthViewModel>();
    final ok = await vm.verifyPasswordResetOtp(
      widget.email,
      _otp.text.trim(),
    );
    if (!mounted) return;
    if (ok) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email verified. You can now set a new password.')),
      );
    } else {
      showError(context, vm.error);
    }
  }

  Future<void> _resendCode() async {
    final vm = context.read<AuthViewModel>();
    final ok = await vm.resetPassword(widget.email);
    if (!mounted) return;
    if (ok) {
      _otp.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A new verification code has been sent.')),
      );
    } else {
      showError(context, vm.error);
    }
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    if (!context.read<AuthRepository>().isPasswordRecoveryActive) {
      showError(context, 'Verify your email code before updating your password.');
      return;
    }
    final vm = context.read<AuthViewModel>();
    final ok = await vm.updateRecoveredPassword(_password.text);
    if (!mounted) return;
    if (ok) {
      await Supabase.instance.client.auth.signOut();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated. Please sign in with your new password.')),
      );
    } else {
      showError(context, vm.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AuthViewModel>();
    final verified = context.watch<AuthRepository>().isPasswordRecoveryActive;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: verified
                      ? Form(
                          key: _key,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const BrandMark(),
                              const SizedBox(height: 24),
                              Text(
                                'Create a new password',
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Your email is verified. Enter and confirm your new password.',
                                style: TextStyle(color: AppColors.muted),
                              ),
                              const SizedBox(height: 20),
                              TextFormField(
                                controller: _password,
                                obscureText: _obscure,
                                keyboardType: TextInputType.visiblePassword,
                                textInputAction: TextInputAction.next,
                                enableSuggestions: false,
                                autocorrect: false,
                                decoration: InputDecoration(
                                  labelText: 'New password',
                                  suffixIcon: IconButton(
                                    onPressed: () => setState(() => _obscure = !_obscure),
                                    icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                                  ),
                                ),
                                validator: (value) => (value?.length ?? 0) < 8
                                    ? 'Use at least 8 characters'
                                    : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _confirmation,
                                obscureText: _obscureConfirmation,
                                keyboardType: TextInputType.visiblePassword,
                                textInputAction: TextInputAction.done,
                                enableSuggestions: false,
                                autocorrect: false,
                                decoration: InputDecoration(
                                  labelText: 'Confirm new password',
                                  suffixIcon: IconButton(
                                    onPressed: () => setState(() => _obscureConfirmation = !_obscureConfirmation),
                                    icon: Icon(_obscureConfirmation ? Icons.visibility_off : Icons.visibility),
                                  ),
                                ),
                                validator: (value) => value != _password.text
                                    ? 'Passwords do not match'
                                    : null,
                              ),
                              const SizedBox(height: 20),
                              FilledButton(
                                onPressed: vm.isLoading ? null : _save,
                                child: Text(vm.isLoading ? 'Updating…' : 'Update password'),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const BrandMark(),
                            const SizedBox(height: 24),
                            Text(
                              'Verify your email',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Enter the 6-digit code sent to ${widget.email}.',
                              style: const TextStyle(color: AppColors.muted),
                            ),
                            const SizedBox(height: 20),
                            TextField(
                              controller: _otp,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              textInputAction: TextInputAction.done,
                              decoration: const InputDecoration(
                                labelText: 'Email verification code',
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: vm.isLoading ? null : _verifyCode,
                              child: Text(vm.isLoading ? 'Verifying…' : 'Verify code'),
                            ),
                            TextButton(
                              onPressed: vm.isLoading ? null : _resendCode,
                              child: const Text('Resend code'),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
