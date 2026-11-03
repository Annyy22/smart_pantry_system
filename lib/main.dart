import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/smart_pantry_repository.dart';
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
  // Construct the auth listener before runApp so a recovery deep-link event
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
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<AuthState>? _authSubscription;
  String? _pendingRoute;
  String? _activeRoute;

  @override
  void initState() {
    super.initState();
    final authRepository = context.read<AuthRepository>();
    _authSubscription = authRepository.authChanges.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        _navigateTo('/recovery');
      } else if (state.event == AuthChangeEvent.signedOut) {
        _navigateTo('/login');
      } else if (state.event == AuthChangeEvent.signedIn &&
          !authRepository.isPasswordRecoveryActive) {
        _navigateTo('/signed-in');
      }
    });
  }

  void _navigateTo(String route) {
    if (_activeRoute == route || _pendingRoute == route) return;
    _pendingRoute = route;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navigator = _navigatorKey.currentState;
      if (navigator == null) {
        setState(() {});
        return;
      }
      _activeRoute = route;
      navigator.pushNamedAndRemoveUntil(route, (_) => false);
      _pendingRoute = null;
    });
  }

  Route<void> _buildRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/recovery':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const PasswordRecoveryScreen(),
        );
      case '/signed-in':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const _SignedInGate(),
        );
      case '/login':
      default:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const AuthScreen(),
        );
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authRepository = context.read<AuthRepository>();
    final initialRoute = authRepository.isPasswordRecoveryActive
        ? '/recovery'
        : (Supabase.instance.client.auth.currentSession != null
            ? '/signed-in'
            : '/login');
    final route = _pendingRoute ?? _activeRoute ?? initialRoute;
    _activeRoute ??= route;

    return Navigator(
      key: _navigatorKey,
      initialRoute: route,
      onGenerateRoute: _buildRoute,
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
      final profile = await repo.getProfile();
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
                ..load(generate: false),
        ),
      ],
      child: const MainShell(),
    );
  }
}
