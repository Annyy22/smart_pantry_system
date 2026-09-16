import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../health/health_screen.dart';
import '../recipes/recipe_detail_screen.dart';
import '../widgets/common_widgets.dart';
import 'cooking_history_screen.dart';
import 'profile_screen.dart';

class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  Future<void> _openHealth(BuildContext context) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: context.read<HealthViewModel>()),
            ChangeNotifierProvider.value(value: context.read<ProfileViewModel>()),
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

  Future<void> _openProfileSettings(BuildContext context) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: context.read<ProfileViewModel>()),
            ChangeNotifierProvider.value(value: context.read<HealthViewModel>()),
            ChangeNotifierProvider.value(
              value: context.read<CookingHistoryViewModel>(),
            ),
          ],
          child: const ProfileScreen(),
        ),
      ),
    );
  }

  Future<void> _openMenu(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Profile & Settings',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              subtitle: Text('Manage your Smart Pantry account and preferences'),
            ),
            ListTile(
              leading: const Icon(Icons.manage_accounts_outlined),
              title: const Text('Edit Profile & Preferences'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(sheetContext);
                _openProfileSettings(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.favorite_outline),
              title: const Text('Health Connect & History'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(sheetContext);
                _openHealth(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Cooking History'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(sheetContext);
                _openHistory(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('Refresh Profile & Library'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await Future.wait([
                  context.read<ProfileViewModel>().load(),
                  context.read<RecipeLibraryViewModel>().load(),
                  context.read<CookingHistoryViewModel>().load(),
                ]);
              },
            ),
            const Divider(),
            ListTile(
              iconColor: AppColors.red,
              textColor: AppColors.red,
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: () {
                Navigator.pop(sheetContext);
                context.read<AuthViewModel>().signOut();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRecipe(BuildContext context, Recipe recipe) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: context.read<RecipeViewModel>()),
            ChangeNotifierProvider.value(value: context.read<PantryViewModel>()),
            ChangeNotifierProvider.value(value: context.read<ShoppingViewModel>()),
            ChangeNotifierProvider.value(
              value: context.read<CookingHistoryViewModel>(),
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
            : FilledButton(onPressed: profileVm.load, child: const Text('Load profile')),
      );
    }

    final liked = recipeVm.recipes
        .where((recipe) => library.likedRecipeIds.contains(recipe.id))
        .toList();
    final saved = recipeVm.recipes
        .where((recipe) => library.savedRecipeIds.contains(recipe.id))
        .toList();
    final name = profile.displayName.trim().isEmpty
        ? 'Smart Pantry User'
        : profile.displayName.trim();

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 10),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Me',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  tooltip: 'Profile settings',
                  onPressed: () => _openMenu(context),
                  icon: const Icon(Icons.menu),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 45,
                  backgroundColor: AppColors.peach,
                  foregroundColor: AppColors.primary,
                  backgroundImage: profile.avatarUrl?.trim().isNotEmpty == true
                      ? NetworkImage(profile.avatarUrl!)
                      : null,
                  child: profile.avatarUrl?.trim().isNotEmpty == true
                      ? null
                      : Text(
                          name.substring(0, 1).toUpperCase(),
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                ),
                const SizedBox(height: 12),
                Text(
                  name,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  'Goal: ${profile.healthGoal.replaceAll('_', ' ')}',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _CountStat(value: liked.length, label: 'Liked'),
                    const SizedBox(width: 34),
                    _CountStat(value: saved.length, label: 'Saved'),
                    const SizedBox(width: 34),
                    _CountStat(value: history.entries.length, label: 'Cooked'),
                  ],
                ),
                const SizedBox(height: 14),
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
          const SizedBox(height: 10),
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.favorite), text: 'Liked'),
              Tab(icon: Icon(Icons.bookmark), text: 'Saved'),
              Tab(icon: Icon(Icons.restaurant_menu), text: 'History'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _RecipeLibraryGrid(
                  recipes: liked,
                  emptyIcon: Icons.favorite_border,
                  emptyTitle: 'No liked recipes yet',
                  emptyMessage: 'Tap the heart on a recipe to keep it here.',
                  onOpen: (recipe) => _openRecipe(context, recipe),
                ),
                _RecipeLibraryGrid(
                  recipes: saved,
                  emptyIcon: Icons.bookmark_border,
                  emptyTitle: 'No saved recipes yet',
                  emptyMessage: 'Save recipes you want to cook later.',
                  onOpen: (recipe) => _openRecipe(context, recipe),
                ),
                history.entries.isEmpty
                    ? const EmptyState(
                        icon: Icons.history,
                        title: 'No cooking history',
                        message: 'Recipes you confirm as cooked will appear here.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
                        itemCount: history.entries.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final entry = history.entries[index];
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppColors.peach,
                                backgroundImage:
                                    entry.recipeImageUrl?.trim().isNotEmpty == true
                                    ? NetworkImage(entry.recipeImageUrl!)
                                    : null,
                                child: entry.recipeImageUrl?.trim().isNotEmpty == true
                                    ? null
                                    : const Icon(
                                        Icons.restaurant,
                                        color: AppColors.primary,
                                      ),
                              ),
                              title: Text(
                                entry.recipeTitle,
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              subtitle: Text(
                                '${entry.selectedServings.toInt()} serving${entry.selectedServings == 1 ? '' : 's'} • ${DateFormat('d MMM yyyy, h:mm a').format(entry.confirmedAt.toLocal())}',
                              ),
                            ),
                          );
                        },
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
      Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
    ],
  );
}

class _RecipeLibraryGrid extends StatelessWidget {
  const _RecipeLibraryGrid({
    required this.recipes,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.onOpen,
  });

  final List<Recipe> recipes;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;
  final ValueChanged<Recipe> onOpen;

  @override
  Widget build(BuildContext context) {
    if (recipes.isEmpty) {
      return EmptyState(
        icon: emptyIcon,
        title: emptyTitle,
        message: emptyMessage,
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        childAspectRatio: .76,
      ),
      itemCount: recipes.length,
      itemBuilder: (context, index) {
        final recipe = recipes[index];
        return InkWell(
          onTap: () => onOpen(recipe),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox.expand(
                    child: recipe.imageUrl?.trim().isNotEmpty == true
                        ? Image.network(
                            recipe.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const _FallbackImage(),
                          )
                        : const _FallbackImage(),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                recipe.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FallbackImage extends StatelessWidget {
  const _FallbackImage();

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.peach,
    alignment: Alignment.center,
    child: const Icon(Icons.ramen_dining, color: AppColors.primary, size: 36),
  );
}
