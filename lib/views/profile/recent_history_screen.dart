import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../recipes/recipe_detail_screen.dart';
import '../widgets/common_widgets.dart';
import '../widgets/recipe_image.dart';

class RecentHistoryScreen extends StatelessWidget {
  const RecentHistoryScreen({super.key});

  Future<void> _openRecipe(
    BuildContext context,
    RecipeViewHistoryEntry entry,
  ) async {
    final recentVm = context.read<RecentRecipeHistoryViewModel>();
    final recipe = await recentVm.loadRecipe(entry.recipeId);
    if (!context.mounted) return;

    if (recipe == null) {
      showError(
        context,
        recentVm.error ?? 'Could not load this recipe. Please try again.',
      );
      return;
    }

    unawaited(recentVm.record(recipe.id));

    final recipeVm = context.read<RecipeViewModel>();
    final libraryVm = context.read<RecipeLibraryViewModel>();
    final pantryVm = context.read<PantryViewModel>();
    final shoppingVm = context.read<ShoppingViewModel>();
    final cookingVm = context.read<CookingHistoryViewModel>();

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: recipeVm),
            ChangeNotifierProvider.value(value: libraryVm),
            ChangeNotifierProvider.value(value: pantryVm),
            ChangeNotifierProvider.value(value: shoppingVm),
            ChangeNotifierProvider.value(value: cookingVm),
          ],
          child: RecipeDetailScreen(recipe: recipe),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<RecentRecipeHistoryViewModel>();
    final entries = vm.entries;

    return Scaffold(
      appBar: AppBar(title: const Text('Recent History')),
      body: RefreshIndicator(
        onRefresh: vm.load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Recently viewed recipes',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'View history is available for up to 30 days.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final days in const [7, 14, 30])
                          ChoiceChip(
                            label: Text('$days days'),
                            selected: vm.days == days,
                            onSelected: vm.isLoading
                                ? null
                                : (_) => unawaited(vm.setDays(days)),
                          ),
                      ],
                    ),
                    if (vm.isLoading) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(minHeight: 2),
                    ],
                  ],
                ),
              ),
            ),
            if (entries.isEmpty && !vm.isLoading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.history_toggle_off,
                  title: 'No recent recipes',
                  message:
                      'Recipes you open will appear here and remain available for up to 30 days.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                sliver: SliverList.separated(
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return Card(
                      color: AppColors.paper,
                      elevation: 0,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(
                          color: AppColors.ink,
                          width: 1.4,
                        ),
                      ),
                      child: InkWell(
                        onTap: vm.isLoading
                            ? null
                            : () => _openRecipe(context, entry),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: RecipeImage(
                                  title: entry.recipeTitle,
                                  imageUrl: entry.recipeImageUrl,
                                  width: 76,
                                  height: 76,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.recipeTitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      DateFormat('d MMM yyyy • h:mm a')
                                          .format(entry.viewedAt.toLocal()),
                                      style: const TextStyle(
                                        color: AppColors.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
