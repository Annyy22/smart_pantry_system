import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../viewmodels/viewmodels.dart';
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
  DateTime? _lastResumeRefresh;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
    context.read<RecipeViewModel>().refreshRecommendations();
  }

  Future<void> _showNotifications() async {
    final notifications = context.read<NotificationViewModel>();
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

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(onNavigate: (index) => setState(() => _index = index)),
      const PantryScreen(),
      const RecipesScreen(),
      const ShoppingScreen(),
      const MeScreen(),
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
          Consumer<ProfileViewModel>(
            builder: (context, vm, _) {
              final profile = vm.profile;
              final name = profile?.displayName.trim();
              final fallback = name == null || name.isEmpty ? 'S' : name[0].toUpperCase();
              return Padding(
                padding: const EdgeInsets.only(left: 2, right: 10),
                child: Tooltip(
                  message: 'Me',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _index = 4),
                    child: CircleAvatar(
                      radius: 17,
                      backgroundColor: AppColors.peach,
                      foregroundColor: AppColors.primary,
                      backgroundImage: profile?.avatarUrl?.trim().isNotEmpty == true
                          ? NetworkImage(profile!.avatarUrl!)
                          : null,
                      child: profile?.avatarUrl?.trim().isNotEmpty == true
                          ? null
                          : Text(
                              fallback,
                              style: const TextStyle(fontWeight: FontWeight.w900),
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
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
