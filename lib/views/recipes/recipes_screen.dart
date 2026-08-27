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
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: Column(children: [
          TextField(
            onChanged: vm.search,
            decoration: const InputDecoration(
              hintText: 'Search recipes or cuisines',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            for (final value in ['all', 'easy', 'medium', 'hard'])
              Padding(
                padding: const EdgeInsets.only(right: 7),
                child: ChoiceChip(
                  label: Text(value),
                  selected: vm.difficulty == value,
                  onSelected: (_) => vm.setDifficulty(value),
                ),
              ),
            const Spacer(),
            IconButton.filledTonal(
              tooltip: 'Surprise me',
              onPressed: vm.recipes.isEmpty
                  ? null
                  : () {
                      final recipe = vm.recipes[Random().nextInt(vm.recipes.length)];
                      Navigator.push(context,
                          MaterialPageRoute(builder: (_) => RecipeDetailScreen(recipe: recipe)));
                    },
              icon: const Icon(Icons.casino_outlined),
            ),
          ]),
        ]),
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
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 420,
                        mainAxisExtent: 245,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                      ),
                      itemCount: vm.visibleRecipes.length,
                      itemBuilder: (context, index) => _RecipeTile(recipe: vm.visibleRecipes[index]),
                    ),
                  ),
      ),
    ]);
  }
}

class _RecipeTile extends StatelessWidget {
  const _RecipeTile({required this.recipe});
  final Recipe recipe;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => RecipeDetailScreen(recipe: recipe))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              height: 125,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF0B892), Color(0xFFFFECDD)],
                ),
              ),
              child: Stack(children: [
                const Center(child: Icon(Icons.ramen_dining, size: 64, color: AppColors.primary)),
                Positioned(
                  left: 12,
                  top: 12,
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(recipe.mealType, style: const TextStyle(fontSize: 11)),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(recipe.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                const SizedBox(height: 6),
                Text(recipe.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                const SizedBox(height: 9),
                Row(children: [
                  const Icon(Icons.schedule, size: 16, color: AppColors.primary),
                  Text(' ${recipe.prepTime + recipe.cookTime} min'),
                  const SizedBox(width: 14),
                  const Icon(Icons.signal_cellular_alt, size: 16, color: AppColors.primary),
                  Text(' ${recipe.difficulty}'),
                  if (recipe.calories != null) ...[
                    const Spacer(),
                    Text('${recipe.calories} kcal', style: const TextStyle(fontSize: 12)),
                  ],
                ]),
              ]),
            ),
          ]),
        ),
      );
}
