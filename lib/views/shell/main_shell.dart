import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../health/health_screen.dart';
import '../home/home_screen.dart';
import '../pantry/pantry_screen.dart';
import '../profile/me_screen.dart';
import '../recipes/recipes_screen.dart';
import '../shopping/shopping_screen.dart';
import '../widgets/common_widgets.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _index = 0;
  late final List<Widget> _screens;
  DateTime? _lastResumeRefresh;
  bool _refreshing = false;
  bool _refreshAgain = false;
  bool _recipeRefreshScheduled = false;
  ProfileViewModel? _observedProfileViewModel;
  String? _lastProfilePreferenceKey;

  String _profilePreferenceKey(Profile? profile) {
    if (profile == null) return '';
    return [
      profile.preferredCuisines,
      profile.preferredMealTypes,
      profile.allergies,
      profile.dietaryRestrictions,
      profile.dietaryLifestyle,
      profile.goals,
      profile.healthGoal,
      profile.spiceLevel,
      profile.oilLevel,
      profile.saltLevel,
      profile.maxPrepTime,
    ].join('|');
  }

  void _scheduleRecipeRefresh() {
    if (_recipeRefreshScheduled || !mounted) return;
    _recipeRefreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recipeRefreshScheduled = false;
      if (!mounted) return;
      unawaited(context.read<RecipeViewModel>().refreshRecommendations(
        refreshCatalogue: true,
        varySuggestions: true,
      ));
    });
  }

  void _onProfileChanged() {
    final key = _profilePreferenceKey(_observedProfileViewModel?.profile);
    if (key.isEmpty || key == _lastProfilePreferenceKey) return;
    _lastProfilePreferenceKey = key;
    _scheduleRecipeRefresh();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final profileVm = context.read<ProfileViewModel>();
    if (!identical(profileVm, _observedProfileViewModel)) {
      _observedProfileViewModel?.removeListener(_onProfileChanged);
      _observedProfileViewModel = profileVm;
      _lastProfilePreferenceKey = _profilePreferenceKey(profileVm.profile);
      profileVm.addListener(_onProfileChanged);
    }
  }

  void _navigate(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    if (index == 2) {
      // Defer provider updates until the tab/viewport transition has finished.
      _scheduleRecipeRefresh();
    }
  }

  Future<void> _refreshData({bool refreshCatalogue = false}) async {
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    final profile = context.read<ProfileViewModel>();
    final pantry = context.read<PantryViewModel>();
    final shopping = context.read<ShoppingViewModel>();
    final library = context.read<RecipeLibraryViewModel>();
    final recentHistory = context.read<RecentRecipeHistoryViewModel>();
    final history = context.read<CookingHistoryViewModel>();
    final health = context.read<HealthViewModel>();
    final recipes = context.read<RecipeViewModel>();
    final notifications = context.read<NotificationViewModel>();
    try {
      do {
        _refreshAgain = false;
        await Future.wait([
          if (!profile.isLoading) profile.load(),
          if (!pantry.isLoading) pantry.load(),
          if (!shopping.isLoading) shopping.load(),
          if (!library.isLoading) library.load(),
          if (!recentHistory.isLoading) recentHistory.load(),
          if (!history.isLoading) history.load(),
          if (!health.isLoading) health.load(),
          if (!notifications.isLoading) notifications.load(generate: true),
        ]);
        await recipes.refreshRecommendations(
          refreshCatalogue: refreshCatalogue,
          varySuggestions: true,
        );
      } while (_refreshAgain && mounted);
    } finally {
      _refreshing = false;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keep one stable widget instance for each tab for the lifetime of the
    // shell. Recreating this list in build() needlessly replaces every tab's
    // widget configuration whenever the selected tab changes.
    _screens = [
      HomeScreen(onNavigate: _navigate),
      const PantryScreen(),
      const RecipesScreen(),
      const HealthScreen(showAppBar: false),
      MeScreen(onBrowseRecipes: () => _navigate(2)),
    ];
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _observedProfileViewModel?.removeListener(_onProfileChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final now = DateTime.now();
    if (_lastResumeRefresh != null &&
        now.difference(_lastResumeRefresh!) < const Duration(seconds: 15)) {
      return;
    }
    _lastResumeRefresh = now;
    _refreshData();
  }

  Future<void> _showNotifications() async {
    final notifications = context.read<NotificationViewModel>();
    await notifications.load(generate: true);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ChangeNotifierProvider.value(
        value: notifications,
        child: const _NotificationSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _index == 3
            ? const Text('Health Dashboard')
            : const BrandMark(compact: true),
        actions: [
          Consumer<NotificationViewModel>(
            builder: (context, notifications, _) => IconButton(
              tooltip: 'Notifications',
              onPressed: _showNotifications,
              icon: notifications.unreadCount == 0
                  ? const Icon(Icons.notifications_outlined)
                  : Badge.count(
                      count: notifications.unreadCount,
                      child: const Icon(Icons.notifications_outlined),
                    ),
            ),
          ),
          IconButton(
            tooltip: 'Shopping list',
            onPressed: () {
              final shopping = context.read<ShoppingViewModel>();
              final pantry = context.read<PantryViewModel>();
              final recipes = context.read<RecipeViewModel>();
              final library = context.read<RecipeLibraryViewModel>();
              final history = context.read<CookingHistoryViewModel>();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MultiProvider(
                    providers: [
                      ChangeNotifierProvider.value(value: shopping),
                      ChangeNotifierProvider.value(value: pantry),
                      ChangeNotifierProvider.value(value: recipes),
                      ChangeNotifierProvider.value(value: library),
                      ChangeNotifierProvider.value(value: history),
                    ],
                    child: Scaffold(
                      appBar: AppBar(title: const Text('Shopping List')),
                      body: const ShoppingScreen(),
                    ),
                  ),
                ),
              );
            },
            icon: const Icon(Icons.shopping_cart_outlined),
          ),
        ],
      ),
      // Keep each tab mounted while switching. Replacing the entire keyed
      // subtree on every tap repeatedly deactivates inherited dependencies
      // and discards page state; IndexedStack avoids that teardown/rebuild path.
      body: IndexedStack(
        index: _index,
        children: _screens,
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.paper,
          border: Border(
            top: BorderSide(color: AppColors.ink, width: 1.35),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _navigate,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(Icons.kitchen_outlined),
              selectedIcon: Icon(Icons.kitchen),
              label: 'Pantry',
            ),
            const NavigationDestination(
              icon: Icon(Icons.restaurant_menu),
              label: 'Recipes',
            ),
            const NavigationDestination(
              icon: Icon(Icons.health_and_safety_outlined),
              selectedIcon: Icon(Icons.health_and_safety),
              label: 'Health',
            ),
            Consumer<ProfileViewModel>(
              builder: (context, vm, _) {
                final profile = vm.profile;
                final name = profile?.displayName.trim();
                final fallback = name == null || name.isEmpty
                    ? 'S'
                    : name[0].toUpperCase();
                final hasAvatar = profile?.avatarUrl?.trim().isNotEmpty == true;
                Widget avatar(double radius) => CircleAvatar(
                      radius: radius,
                      backgroundColor: AppColors.peach,
                      foregroundColor: AppColors.primary,
                      backgroundImage: hasAvatar
                          ? NetworkImage(profile!.avatarUrl!)
                          : null,
                      child: hasAvatar
                          ? null
                          : Text(
                              fallback,
                              style: TextStyle(
                                fontSize: radius * .75,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                    );
                return NavigationDestination(
                  icon: avatar(12),
                  selectedIcon: avatar(13),
                  label: 'Me',
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationSheet extends StatelessWidget {
  const _NotificationSheet();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<NotificationViewModel>();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .72,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 8, 10),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pantry notifications',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'Check for new alerts',
                  onPressed: vm.isLoading
                      ? null
                      : () => vm.load(generate: true),
                  icon: vm.isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                ),
                TextButton(
                  onPressed: vm.unreadCount == 0 ? null : vm.markAllRead,
                  child: const Text('Mark all read'),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: vm.notifications.isEmpty
                ? const EmptyState(
                    icon: Icons.notifications_none,
                    title: 'No notifications',
                    message: 'Tap refresh once to check expiry and low-stock alerts.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: vm.notifications.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final notification = vm.notifications[index];
                      return Card(
                        color: notification.isRead
                            ? null
                            : AppColors.peach.withValues(alpha: .45),
                        child: ListTile(
                          leading: Icon(
                            notification.type == 'expired'
                                ? Icons.warning_amber
                                : notification.type == 'low_stock'
                                ? Icons.inventory_2_outlined
                                : Icons.schedule,
                            color: notification.type == 'expired'
                                ? AppColors.red
                                : AppColors.primary,
                          ),
                          title: Text(
                            notification.title,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(notification.message),
                          onTap: notification.isRead
                              ? null
                              : () => vm.markRead(notification.id),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
