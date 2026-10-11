import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../health/health_screen.dart';
import '../recipes/recipe_detail_screen.dart';
import '../widgets/common_widgets.dart';
import '../widgets/recipe_image.dart';
import 'cooking_history_screen.dart';
import 'profile_screen.dart';
import 'recent_history_screen.dart';

class MeScreen extends StatelessWidget {
  const MeScreen({required this.onBrowseRecipes, super.key});
  final VoidCallback onBrowseRecipes;

  Future<void> _openHealth(BuildContext context) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
              value: context.read<HealthViewModel>(),
            ),
            ChangeNotifierProvider.value(
              value: context.read<ProfileViewModel>(),
            ),
          ],
          child: const HealthScreen(),
        ),
      ),
    );
  }

  Future<void> _openHistory(BuildContext context) async {
    final vm = context.read<CookingHistoryViewModel>();
    await vm.load();
    if (!context.mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: vm,
          child: const CookingHistoryScreen(),
        ),
      ),
    );
  }

  Future<void> _openRecentHistory(BuildContext context) async {
    final recentVm = context.read<RecentRecipeHistoryViewModel>();
    await recentVm.load();
    if (!context.mounted) return;

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: recentVm),
            ChangeNotifierProvider.value(
              value: context.read<RecipeViewModel>(),
            ),
            ChangeNotifierProvider.value(
              value: context.read<RecipeLibraryViewModel>(),
            ),
            ChangeNotifierProvider.value(
              value: context.read<PantryViewModel>(),
            ),
            ChangeNotifierProvider.value(
              value: context.read<ShoppingViewModel>(),
            ),
            ChangeNotifierProvider.value(
              value: context.read<CookingHistoryViewModel>(),
            ),
          ],
          child: const RecentHistoryScreen(),
        ),
      ),
    );
  }

  Future<void> _openProfileSettings(BuildContext context) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
              value: context.read<ProfileViewModel>(),
            ),
            ChangeNotifierProvider.value(
              value: context.read<HealthViewModel>(),
            ),
            ChangeNotifierProvider.value(
              value: context.read<CookingHistoryViewModel>(),
            ),
          ],
          child: const ProfileScreen(),
        ),
      ),
    );
    if (context.mounted) {
      await context.read<ProfileViewModel>().load();
    }
  }

  Future<void> _openRecipe(BuildContext context, Recipe recipe) async {
    unawaited(
      context.read<RecentRecipeHistoryViewModel>().record(recipe.id),
    );
    final recipeVm = context.read<RecipeViewModel>();
    final libraryVm = context.read<RecipeLibraryViewModel>();
    final pantryVm = context.read<PantryViewModel>();
    final shoppingVm = context.read<ShoppingViewModel>();
    final historyVm = context.read<CookingHistoryViewModel>();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
              value: recipeVm,
            ),
            ChangeNotifierProvider.value(value: libraryVm),
            ChangeNotifierProvider.value(
              value: pantryVm,
            ),
            ChangeNotifierProvider.value(
              value: shoppingVm,
            ),
            ChangeNotifierProvider.value(
              value: historyVm,
            ),
          ],
          child: RecipeDetailScreen(recipe: recipe),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profileVm = context.watch<ProfileViewModel>();
    final profile = profileVm.profile;
    final recipeVm = context.watch<RecipeViewModel>();
    final library = context.watch<RecipeLibraryViewModel>();
    final history = context.watch<CookingHistoryViewModel>();

    if (profile == null) {
      return Center(
        child: profileVm.isLoading
            ? const CircularProgressIndicator()
            : FilledButton(
                onPressed: profileVm.load,
                child: const Text('Load profile'),
              ),
      );
    }

    final liked = library.newestFirst(recipeVm.recipes
        .where((recipe) => library.likedRecipeIds.contains(recipe.id)));
    final saved = library.newestFirst(recipeVm.recipes
        .where((recipe) => library.savedRecipeIds.contains(recipe.id)));
    final historyEntries = [...history.entries]
      ..sort((a, b) => b.confirmedAt.compareTo(a.confirmedAt));
    final name = profile.displayName.trim().isEmpty
        ? 'Smart Pantry User'
        : profile.displayName.trim();

    return Scaffold(
      endDrawer: _ProfileSettingsDrawer(
        onEditProfile: () => _openProfileSettings(context),
        onHealth: () => _openHealth(context),
        onRecent: () => _openRecentHistory(context),
        onCookingHistory: () => _openHistory(context),
        onLogout: () => context.read<AuthViewModel>().signOut(),
      ),
      body: DefaultTabController(
      length: 3,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Me',
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      Builder(
                        builder: (drawerContext) => IconButton(
                          tooltip: 'Profile & Settings',
                          onPressed: () =>
                              Scaffold.of(drawerContext).openEndDrawer(),
                          icon: const Icon(Icons.menu),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.peach,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.ink, width: 1.6),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.peach,
                          offset: Offset(3, 3),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 42,
                      backgroundColor: AppColors.cream,
                      backgroundImage: profile.avatarUrl?.isNotEmpty == true
                          ? NetworkImage(profile.avatarUrl!)
                          : null,
                      child: profile.avatarUrl?.isNotEmpty == true
                          ? null
                          : Text(
                              name[0].toUpperCase(),
                              style: const TextStyle(fontSize: 30),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Builder(
                    builder: (tabContext) => Row(
                      children: [
                        for (final stat in [
                          (library.likedRecipeIds.length, 'Liked', 0),
                          (library.savedRecipeIds.length, 'Saved', 1),
                          (history.entries.length, 'Cooked', 2),
                        ])
                          Expanded(
                            child: InkWell(
                              onTap: () => DefaultTabController.of(tabContext)
                                  .animateTo(stat.$3),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                child:
                                    _CountStat(value: stat.$1, label: stat.$2),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _openProfileSettings(context),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit profile'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(pinned: true, delegate: _LibraryTabs()),
        ],
        body: TabBarView(
          children: [
            _RecipeLibraryGrid(
              storageKey: 'me-liked-grid',
              recipes: liked,
              emptyTitle: 'Your liked recipes',
              emptyMessage: 'Find a recipe and tap its heart to add it here.',
              onBrowse: onBrowseRecipes,
              onOpen: (recipe) => _openRecipe(context, recipe),
            ),
            _RecipeLibraryGrid(
              storageKey: 'me-saved-grid',
              recipes: saved,
              emptyTitle: 'Your saved recipes',
              emptyMessage:
                  'Find a recipe and tap its bookmark to save it here.',
              onBrowse: onBrowseRecipes,
              onOpen: (recipe) => _openRecipe(context, recipe),
            ),
            GridView.builder(
              key: const PageStorageKey<String>('me-history-grid'),
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 200,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: .65,
              ),
              itemCount: historyEntries.length +
                  (historyEntries.length <= 5 ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == historyEntries.length) {
                  return _AddRecipeTile(
                    key: const ValueKey<String>('me-history-add'),
                    title: 'Cook something new',
                    message: 'Completed recipes appear here.',
                    onTap: onBrowseRecipes,
                  );
                }
                final entry = historyEntries[index];
                return _PortraitRecipeTile(
                  title: entry.recipeTitle,
                  imageUrl: entry.recipeImageUrl,
                  subtitle: DateFormat('d MMM yyyy')
                      .format(entry.confirmedAt.toLocal()),
                  onTap: () async {
                    try {
                      final recipe = await recipeVm.loadDetails(entry.recipeId);
                      if (!context.mounted) return;
                      if (recipe != null) {
                        _openRecipe(context, recipe);
                      } else {
                        showError(context, recipeVm.error);
                      }
                    } catch (_) {
                      if (context.mounted) {
                        showError(
                          context,
                          'Could not load this recipe. Please try again.',
                        );
                      }
                    }
                  },
                );
              },
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _ProfileSettingsDrawer extends StatelessWidget {
  const _ProfileSettingsDrawer({
    required this.onEditProfile,
    required this.onHealth,
    required this.onRecent,
    required this.onCookingHistory,
    required this.onLogout,
  });

  final VoidCallback onEditProfile;
  final VoidCallback onHealth;
  final VoidCallback onRecent;
  final VoidCallback onCookingHistory;
  final VoidCallback onLogout;

  void _closeThen(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) => action());
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Drawer(
      width: width > 430 ? 360 : width * .88,
      backgroundColor: AppColors.cream,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
              decoration: const BoxDecoration(
                color: AppColors.peach,
                border: Border(
                  bottom: BorderSide(color: AppColors.ink, width: 1.5),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Profile & Settings',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Manage your Smart Pantry account and activity',
                          style: TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppColors.line),
                    ),
                    tileColor: AppColors.paper,
                    leading: const Icon(Icons.manage_accounts_outlined),
                    title: const Text('Edit Profile & Preferences'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _closeThen(context, onEditProfile),
                  ),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppColors.line),
                    ),
                    tileColor: AppColors.paper,
                    leading: const Icon(Icons.favorite_outline),
                    title: const Text('Health Connect & History'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _closeThen(context, onHealth),
                  ),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppColors.line),
                    ),
                    tileColor: AppColors.paper,
                    leading: const Icon(Icons.schedule_outlined),
                    title: const Text('Recent History'),
                    subtitle: const Text('Recipes viewed in the last 30 days'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _closeThen(context, onRecent),
                  ),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppColors.line),
                    ),
                    tileColor: AppColors.paper,
                    leading: const Icon(Icons.history),
                    title: const Text('Cooking History'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _closeThen(context, onCookingHistory),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.red, width: 1.2),
              ),
              iconColor: AppColors.red,
              textColor: AppColors.red,
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: () => _closeThen(context, onLogout),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _LibraryTabs extends SliverPersistentHeaderDelegate {
  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) =>
      ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: const TabBar(
          tabs: [
            Tab(text: 'Liked'),
            Tab(text: 'Saved'),
            Tab(text: 'Cooked'),
          ],
        ),
      );
  @override
  bool shouldRebuild(covariant _LibraryTabs oldDelegate) => false;
}

class _CountStat extends StatelessWidget {
  const _CountStat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            '$value',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          Text(label,
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      );
}

class _RecipeLibraryGrid extends StatelessWidget {
  const _RecipeLibraryGrid({
    required this.storageKey,
    required this.recipes,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.onOpen,
    required this.onBrowse,
  });
  final String storageKey;
  final List<Recipe> recipes;
  final String emptyTitle;
  final String emptyMessage;
  final ValueChanged<Recipe> onOpen;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => GridView.builder(
        key: PageStorageKey<String>(storageKey),
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: .65,
        ),
        itemCount: recipes.length + (recipes.length <= 5 ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == recipes.length) {
            return _AddRecipeTile(
              key: ValueKey<String>('$storageKey-add'),
              title: emptyTitle,
              message: emptyMessage,
              onTap: onBrowse,
            );
          }
          final recipe = recipes[index];
          return _PortraitRecipeTile(
            title: recipe.title,
            imageUrl: recipe.imageUrl,
            subtitle: recipe.timeLabel,
            onTap: () => onOpen(recipe),
          );
        },
      );
}

class _AddRecipeTile extends StatelessWidget {
  const _AddRecipeTile({
    required this.title,
    super.key,
    required this.message,
    required this.onTap,
  });
  final String title;
  final String message;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
        color: AppColors.cream,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.add_circle_outline,
                      size: 42,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _PortraitRecipeTile extends StatelessWidget {
  const _PortraitRecipeTile({
    required this.title,
    required this.onTap,
    this.imageUrl,
    this.subtitle,
  });
  final String title;
  final String? imageUrl;
  final String? subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RecipeImage(
                title: title,
                imageUrl: imageUrl,
                width: double.infinity,
                height: double.infinity,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, AppColors.ink.withValues(alpha: .92)],
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
