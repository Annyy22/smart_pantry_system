import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../viewmodels/viewmodels.dart';
import '../health/health_screen.dart';
import '../home/home_screen.dart';
import '../pantry/pantry_screen.dart';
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

  static const _titles = [
    'Home',
    'My Pantry',
    'Cook & Explore',
    'Shopping List',
    'My Profile',
  ];

  Future<void> _refreshCurrent() async {
    switch (_index) {
      case 0:
        await Future.wait([
          context.read<PantryViewModel>().load(),
          context.read<RecipeViewModel>().load(),
          context.read<ShoppingViewModel>().load(),
          context.read<NotificationViewModel>().load(),
          // Auto-sync health on home refresh if enabled
          context.read<HealthViewModel>().sync(),
        ]);
        return;
      case 1:
        await context.read<PantryViewModel>().load();
        return;
      case 2:
        await context.read<RecipeViewModel>().load();
        return;
      case 3:
        await context.read<ShoppingViewModel>().load();
        return;
      case 4:
        await context.read<ProfileViewModel>().load();
        return;
    }
  }

  Future<void> _showNotifications() async {
    await context.read<NotificationViewModel>().load();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _NotificationSheet(),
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BrandMark(compact: true),
            Text(
              _titles[_index],
              style: const TextStyle(fontSize: 11, color: AppColors.muted),
            ),
          ],
        ),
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
            onPressed: _refreshCurrent,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 6),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 20, 24, 12),
                child: Align(alignment: Alignment.centerLeft, child: BrandMark()),
              ),
              Consumer<ProfileViewModel>(
                builder: (context, vm, _) {
                  final profile = vm.profile;
                  final name = profile?.displayName.trim();
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFFFECDD),
                      foregroundColor: AppColors.primary,
                      backgroundImage: profile?.avatarUrl == null
                          ? null
                          : NetworkImage(profile!.avatarUrl!),
                      child: profile?.avatarUrl == null
                          ? Text(
                              (name == null || name.isEmpty ? 'S' : name[0])
                                  .toUpperCase(),
                              style: const TextStyle(fontWeight: FontWeight.w900),
                            )
                          : null,
                    ),
                    title: Text(
                      name == null || name.isEmpty ? 'Smart Pantry User' : name,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    subtitle: const Text('Home Cook Enthusiast'),
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _index = 4);
                    },
                  );
                },
              ),
              const Divider(),
              ...List.generate(_titles.length, (index) {
                final icons = [
                  Icons.home_outlined,
                  Icons.kitchen_outlined,
                  Icons.restaurant_menu,
                  Icons.shopping_basket_outlined,
                  Icons.person_outline,
                ];
                return ListTile(
                  selected: _index == index,
                  leading: Icon(icons[index]),
                  title: Text(_titles[index]),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _index = index);
                  },
                );
              }),
              ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Freshness Alerts'),
                onTap: () {
                  Navigator.pop(context);
                  _showNotifications();
                },
              ),
              ListTile(
                leading: const Icon(Icons.favorite_outline),
                title: const Text('Health Sync'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const HealthScreen()),
                  );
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
              ListTile(
                textColor: AppColors.red,
                iconColor: AppColors.red,
                leading: const Icon(Icons.logout),
                title: const Text('Log out'),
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
            label: 'Shop',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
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
            padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pantry notifications',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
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
                    message: 'Expiry and low-stock alerts will appear here.',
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
