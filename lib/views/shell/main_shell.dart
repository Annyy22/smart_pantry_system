import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../viewmodels/viewmodels.dart';
import '../health/health_screen.dart';
import '../home/home_screen.dart';
import '../pantry/pantry_screen.dart';
import '../profile/cooking_history_screen.dart';
import '../profile/profile_screen.dart';
import '../recipes/recipes_screen.dart';
import '../shopping/shopping_screen.dart';
import '../widgets/common_widgets.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  Future<void> _showNotifications() async {
    final notifications = context.read<NotificationViewModel>();
    // Opening the sheet only reads the existing notifications. It does not
    // regenerate expiry notifications every time the bell is tapped.
    await notifications.load(generate: false);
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

  Future<void> _openCookingHistory() async {
    final history = context.read<CookingHistoryViewModel>();
    await history.load();
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: history,
          child: const CookingHistoryScreen(),
        ),
      ),
    );
  }

  Future<void> _openHealthSync() async {
    final health = context.read<HealthViewModel>();
    final profile = context.read<ProfileViewModel>();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: health),
            ChangeNotifierProvider.value(value: profile),
          ],
          child: const HealthScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(onNavigate: (index) => setState(() => _index = index)),
      const PantryScreen(),
      const RecipesScreen(),
      const ShoppingScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const BrandMark(compact: true),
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
            onPressed: () => setState(() => _index = 3),
            icon: const Icon(Icons.shopping_cart_outlined),
          ),
          const SizedBox(width: 6),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Consumer<ProfileViewModel>(
                builder: (context, vm, _) {
                  final profile = vm.profile;
                  final name = profile?.displayName.trim();
                  final displayName =
                      name == null || name.isEmpty ? 'Smart Pantry User' : name;
                  return Container(
                    width: double.infinity,
                    color: AppColors.primary,
                    padding: const EdgeInsets.fromLTRB(20, 24, 12, 22),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primary,
                          backgroundImage: profile?.avatarUrl == null
                              ? null
                              : NetworkImage(profile!.avatarUrl!),
                          child: profile?.avatarUrl == null
                              ? Text(
                                  displayName[0].toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Text(
                                'Home Cook Enthusiast',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit profile',
                          color: Colors.white,
                          onPressed: () {
                            Navigator.pop(context);
                            setState(() => _index = 4);
                          },
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Freshness Alerts'),
                onTap: () {
                  Navigator.pop(context);
                  _showNotifications();
                },
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Cooking History'),
                onTap: () {
                  Navigator.pop(context);
                  _openCookingHistory();
                },
              ),
              ListTile(
                leading: const Icon(Icons.health_and_safety_outlined),
                title: const Text('Health Sync'),
                onTap: () {
                  Navigator.pop(context);
                  _openHealthSync();
                },
              ),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Settings'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _index = 4);
                },
              ),
              const Spacer(),
              const Divider(height: 1),
              ListTile(
                textColor: AppColors.red,
                iconColor: AppColors.red,
                leading: const Icon(Icons.logout),
                title: const Text('Logout'),
                onTap: () => context.read<AuthViewModel>().signOut(),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.kitchen_outlined),
            selectedIcon: Icon(Icons.kitchen),
            label: 'Pantry',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu),
            label: 'Recipes',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_basket_outlined),
            selectedIcon: Icon(Icons.shopping_basket),
            label: 'List',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Me',
          ),
        ],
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
