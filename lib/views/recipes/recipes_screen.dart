import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import 'recipe_detail_screen.dart';

class RecipesScreen extends StatelessWidget {
  const RecipesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<RecipeViewModel>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
          child: Column(
            children: [
              if (vm.weather != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.cloud_outlined,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${vm.weather!.locationName}: ${vm.weather!.temperatureC.toStringAsFixed(0)}°C, ${vm.weather!.condition}',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              TextField(
                onChanged: vm.search,
                decoration: const InputDecoration(
                  hintText: 'Search recipes or cuisines',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final value in ['all', 'easy', 'medium', 'hard'])
                      Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ChoiceChip(
                          label: Text(value),
                          selected: vm.difficulty == value,
                          onSelected: (_) => vm.setDifficulty(value),
                        ),
                      ),
                    const SizedBox(width: 8),
                    for (final entry in const {
                      0: 'Any time',
                      30: '≤30 min',
                      60: '≤60 min',
                    }.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ChoiceChip(
                          label: Text(entry.value),
                          selected: vm.maxMinutes == entry.key,
                          onSelected: (_) => vm.setMaxMinutes(entry.key),
                        ),
                      ),
                    IconButton.filledTonal(
                      tooltip: 'Surprise me',
                      onPressed: vm.visibleRecipes.isEmpty
                          ? null
                          : () {
                              final recipe =
                                  vm.visibleRecipes[Random().nextInt(
                                    vm.visibleRecipes.length,
                                  )];
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      RecipeDetailScreen(recipe: recipe),
                                ),
                              );
                            },
                      icon: const Icon(Icons.casino_outlined),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: vm.isLoading && vm.recipes.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : vm.visibleRecipes.isEmpty
              ? const EmptyState(
                  icon: Icons.restaurant_menu,
                  title: 'No recipes available',
                  message: 'Apply the included starter-data migration to load the recipe catalogue.',
                )
              : RefreshIndicator(
                  onRefresh: vm.load,
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 420,
                          mainAxisExtent: 285,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                        ),
                    itemCount: vm.visibleRecipes.length,
                    itemBuilder: (context, index) => _RecipeTile(
                      recipe: vm.visibleRecipes[index],
                      insight: vm.insightFor(vm.visibleRecipes[index]),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _RecipeTile extends StatelessWidget {
  const _RecipeTile({required this.recipe, this.insight});
  final Recipe recipe;
  final RecommendationInsight? insight;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => RecipeDetailScreen(recipe: recipe)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 125,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF0B892), Color(0xFFFFECDD)],
              ),
            ),
            child: Stack(
              children: [
                const Center(
                  child: Icon(
                    Icons.ramen_dining,
                    size: 64,
                    color: AppColors.primary,
                  ),
                ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      recipe.mealType,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  recipe.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  recipe.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 9),
                if (insight != null)
                  Text(
                    '${insight!.score.toStringAsFixed(0)}% match • ${insight!.reasons.first}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.green,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                if (insight != null) const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    Text(' ${recipe.prepTime + recipe.cookTime} min'),
                    const SizedBox(width: 14),
                    const Icon(
                      Icons.signal_cellular_alt,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    Text(' ${recipe.difficulty}'),
                    if (recipe.calories != null) ...[
                      const Spacer(),
                      Text(
                        '${recipe.calories} kcal',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
