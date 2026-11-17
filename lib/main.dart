import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/smart_pantry_repository.dart';
import 'data/services/local_notification_service.dart';
import 'viewmodels/viewmodels.dart';
import 'views/auth/auth_screen.dart';
import 'views/profile/profile_setup_screen.dart';
import 'views/shell/main_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    // supabase_flutter 2.9.1 names this parameter `anonKey`, but it also
    // accepts Supabase's newer `sb_publishable_...` client keys.
    anonKey: SupabaseConfig.publishableKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
    ),
  );
  try {
    await LocalNotificationService.initialize();
  } catch (error) {
    debugPrint('Local notifications could not be initialized: $error');
  }
  // Construct the auth listener before runApp so a recovery verification event
  // cannot be lost while AuthGate is being mounted.
  final authRepository = AuthRepository(Supabase.instance.client);
  runApp(SmartPantryApp(authRepository: authRepository));
}

class SmartPantryApp extends StatelessWidget {
  const SmartPantryApp({required this.authRepository, super.key});

  final AuthRepository authRepository;

  @override
  Widget build(BuildContext context) {
    final client = Supabase.instance.client;

    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: authRepository),
        Provider(create: (_) => SmartPantryRepository(client)),
        ChangeNotifierProvider(
          create: (context) => AuthViewModel(context.read<AuthRepository>()),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Smart Pantry',
        theme: AppTheme.light,
        home: const AuthGate(),
      ),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _authSubscription;
  bool _showRecovery = false;
  bool _showSignedIn = false;
  String? _recoveryEmail;

  @override
  void initState() {
    super.initState();
    final authRepository = context.read<AuthRepository>();
    _showRecovery = authRepository.isPasswordRecoveryActive;
    _showSignedIn = ! _showRecovery &&
        Supabase.instance.client.auth.currentSession != null;

    _authSubscription = authRepository.authChanges.listen((state) {
      if (!mounted) return;

      if (state.event == AuthChangeEvent.passwordRecovery) {
        _setDestination(recovery: true, signedIn: false);
      } else if (state.event == AuthChangeEvent.signedOut) {
        _setDestination(recovery: false, signedIn: false);
      } else if (state.event == AuthChangeEvent.signedIn &&
          !authRepository.isPasswordRecoveryActive) {
        _setDestination(recovery: false, signedIn: true);
      }
    });
  }

  void _setDestination({
    required bool recovery,
    required bool signedIn,
    String? recoveryEmail,
  }) {
    if (!mounted) return;
    // Rebuild even when the recovery screen is already visible: OTP
    // verification changes the status shown on the password form.
    setState(() {
      _showRecovery = recovery;
      _showSignedIn = signedIn;
      if (recoveryEmail != null) _recoveryEmail = recoveryEmail;
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showSignedIn) return const _SignedInGate();

    // Keep login and recovery forms in a stable widget subtree while the
    // Supabase deep-link event changes the visible form. This avoids tearing
    // down inherited dependencies during the password-recovery handoff.
    return IndexedStack(
      index: _showRecovery ? 1 : 0,
      children: [
        AuthScreen(
          onPasswordResetRequested: (email) => _setDestination(
            recovery: true,
            signedIn: false,
            recoveryEmail: email,
          ),
        ),
        PasswordRecoveryScreen(email: _recoveryEmail ?? ''),
      ],
    );
  }
}

class _SignedInGate extends StatefulWidget {
  const _SignedInGate();

  @override
  State<_SignedInGate> createState() => _SignedInGateState();
}

class _SignedInGateState extends State<_SignedInGate> {
  Future<bool>? _onboardingComplete;

  Future<bool> _checkOnboarding() async {
    final repo = context.read<SmartPantryRepository>();
    try {
      // Always read the signed-in user's profile from Supabase. The
      // repository is app-scoped and may otherwise hold a profile cached
      // from a previous account session.
      final profile = await repo.getProfile(forceRefresh: true);
      return profile.onboardingCompleted;
    } catch (_) {
      return repo.isOnboardingComplete();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _onboardingComplete ??= _checkOnboarding();
  }

  void _reloadOnboardingState() {
    setState(() {
      _onboardingComplete = _checkOnboarding();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _onboardingComplete,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Unable to load your profile: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        if (snapshot.data != true) {
          return ChangeNotifierProvider(
            create: (context) =>
                ProfileViewModel(context.read<SmartPantryRepository>())
                  ..load(),
            child: ProfileSetupScreen(
              onCompleted: _reloadOnboardingState,
            ),
          );
        }

        return const _FeatureProviders();
      },
    );
  }
}

class _FeatureProviders extends StatelessWidget {
  const _FeatureProviders();

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (context) =>
              ProfileViewModel(context.read<SmartPantryRepository>())..load(),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              PantryViewModel(context.read<SmartPantryRepository>())..load(),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              ShoppingViewModel(context.read<SmartPantryRepository>())..load(),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              RecipeViewModel(context.read<SmartPantryRepository>())..load(),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              RecipeLibraryViewModel(context.read<SmartPantryRepository>())
                ..load(),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              RecentRecipeHistoryViewModel(
                context.read<SmartPantryRepository>(),
              )..load(),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              CookingHistoryViewModel(context.read<SmartPantryRepository>())
                ..load(),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              HealthViewModel(context.read<SmartPantryRepository>())..load(),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              NotificationViewModel(context.read<SmartPantryRepository>())
                ..load(generate: true),
        ),
      ],
      child: const MainShell(),
    );
  }
}
