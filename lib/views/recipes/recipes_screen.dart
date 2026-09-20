import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ingredient_thumbnail.dart';
import '../widgets/recipe_image.dart';
import 'recipe_detail_screen.dart';

Widget _withRecipeProviders(BuildContext context, Widget child) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: context.read<RecipeViewModel>()),
      ChangeNotifierProvider.value(
        value: context.read<RecipeLibraryViewModel>(),
      ),
      ChangeNotifierProvider.value(value: context.read<PantryViewModel>()),
      ChangeNotifierProvider.value(value: context.read<ShoppingViewModel>()),
      ChangeNotifierProvider.value(
        value: context.read<CookingHistoryViewModel>(),
      ),
    ],
    child: child,
  );
}

Future<void> _openRecipeDetails(BuildContext context, Recipe recipe) {
  unawaited(
    context.read<RecentRecipeHistoryViewModel>().record(recipe.id),
  );
  final page =
      _withRecipeProviders(context, RecipeDetailScreen(recipe: recipe));
  return Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => page,
    ),
  );
}

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  String _category = 'All';

  List<Recipe> _filtered(RecipeViewModel vm) {
    if (_category == 'All') return vm.visibleRecipes;
    final filter = _category.toLowerCase();
    return vm.visibleRecipes.where((recipe) {
      final searchable = [
        recipe.title,
        recipe.mealType,
        recipe.cuisine ?? '',
        ...recipe.dietaryTags,
      ].join(' ').toLowerCase();
      return searchable.contains(filter);
    }).toList();
  }

  Future<void> _refresh() async {
    final recipeVm = context.read<RecipeViewModel>();
    await Future.wait([
      recipeVm.refreshRecommendations(refreshCatalogue: true),
      context.read<RecipeLibraryViewModel>().load(),
    ]);
  }

  Future<void> _showFilters(RecipeViewModel vm) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Filter Recipes',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 20),
              const Text(
                'Categories',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final value in const [
                    'All',
                    'Vegetarian',
                    'Beef',
                    'Chicken',
                    'Meal',
                    'Rice',
                    'Soup',
                    'Dry',
                  ])
                    ChoiceChip(
                      label: Text(value),
                      selected: _category == value,
                      onSelected: (_) {
                        setState(() => _category = value);
                        setSheetState(() {});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Cooking time',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const {
                    0: 'Any time',
                    15: 'Under 15 min',
                    30: '15–30 min',
                    60: '30–60 min',
                  }.entries)
                    ChoiceChip(
                      label: Text(entry.value),
                      selected: vm.maxMinutes == entry.key,
                      onSelected: (_) {
                        vm.setMaxMinutes(entry.key);
                        setSheetState(() {});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Difficulty',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final value in const ['all', 'easy', 'medium', 'hard'])
                    ChoiceChip(
                      label: Text(value == 'all' ? 'Any' : value),
                      selected: vm.difficulty == value,
                      onSelected: (_) {
                        vm.setDifficulty(value);
                        setSheetState(() {});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Show recipes'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<RecipeViewModel>();
    final recipes = _filtered(vm);
    final hasFilters =
        _category != 'All' || vm.maxMinutes != 0 || vm.difficulty != 'all';

    if (vm.isLoading && vm.recipes.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vm.error != null && vm.recipes.isEmpty) {
      return _RecipeError(message: vm.error!, onRetry: vm.load);
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Recipe Discovery',
                              style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'Recalculated from your pantry, health and weather',
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      if (vm.isRefreshingRecommendations)
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                    ],
                  ),
                  if (vm.weather != null) ...[
                    const SizedBox(height: 12),
                    _WeatherRecommendationCard(weather: vm.weather!),
                  ],
                  if (vm.lastRecommendationRefresh != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Recommendations refreshed ${DateFormat('d MMM yyyy, h:mm a').format(vm.lastRecommendationRefresh!.toLocal())}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
              child: TextField(
                onChanged: vm.search,
                decoration: InputDecoration(
                  hintText: 'Search recipes, cuisines, ingredients',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Recipe filters',
                    onPressed: () => _showFilters(vm),
                    icon: Badge(
                      isLabelVisible: hasFilters,
                      child: const Icon(Icons.tune),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: _DiscoveryAction(
                      icon: Icons.casino_outlined,
                      title: 'Surprise Recipes',
                      subtitle: 'Reveal a dish',
                      color: const Color(0xFFFFE7D6),
                      onTap: recipes.isEmpty
                          ? null
                          : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => _withRecipeProviders(
                                    context,
                                    _SurpriseRecipeScreen(recipes: recipes),
                                  ),
                                ),
                              ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DiscoveryAction(
                      icon: Icons.kitchen_outlined,
                      title: 'Cook by Ingredients',
                      subtitle: 'Use what you have',
                      color: const Color(0xFFE3F2E8),
                      onTap: vm.recipes.isEmpty
                          ? null
                          : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => _withRecipeProviders(
                                    context,
                                    CookByIngredientScreen(recipes: vm.recipes),
                                  ),
                                ),
                              ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recommended for You',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Pull down anytime to recalculate the ranking',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${recipes.length} recipes',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (recipes.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.restaurant_menu,
                title: 'No matching recipes',
                message: 'Try clearing a filter or using another search.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 420,
                  mainAxisExtent: 320,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _RecipeTile(
                    recipe: recipes[index],
                    insight: vm.insightFor(recipes[index]),
                  ),
                  childCount: recipes.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeatherRecommendationCard extends StatelessWidget {
  const _WeatherRecommendationCard({required this.weather});
  final WeatherSnapshot weather;

  @override
  Widget build(BuildContext context) {
    final local = weather.recordedAt.toLocal();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3DE),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Colors.white,
            foregroundColor: AppColors.amber,
            child: Icon(Icons.wb_sunny_outlined),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${weather.locationName} • ${weather.condition} • ${weather.temperatureC.toStringAsFixed(0)}°C',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  'Weather updated ${DateFormat('d MMM yyyy • h:mm a').format(local)} • Humidity ${weather.humidityPercent.toStringAsFixed(0)}%',
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoveryAction extends StatelessWidget {
  const _DiscoveryAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        color: color,
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                  child: Icon(icon),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _RecipeTile extends StatelessWidget {
  const _RecipeTile({required this.recipe, this.insight});
  final Recipe recipe;
  final RecommendationInsight? insight;

  Future<void> _toggleLike(BuildContext context) async {
    final vm = context.read<RecipeLibraryViewModel>();
    final ok = await vm.toggleLiked(recipe.id);
    if (!context.mounted || ok) return;
    showError(context, vm.error);
  }

  Future<void> _toggleSave(BuildContext context) async {
    final vm = context.read<RecipeLibraryViewModel>();
    final ok = await vm.toggleSaved(recipe.id);
    if (!context.mounted || ok) return;
    showError(context, vm.error);
  }

  Future<void> _shareRecipe() => SharePlus.instance.share(
        ShareParams(
          subject: recipe.title,
          text: [
            recipe.title,
            if (recipe.description.trim().isNotEmpty)
              recipe.description.trim(),
            'Time: ${recipe.timeLabel}',
            'Difficulty: ${recipe.difficulty}',
            '',
            'Shared from Smart Pantry',
          ].join('\n'),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final library = context.watch<RecipeLibraryViewModel>();
    final reason = insight == null || insight!.reasons.isEmpty
        ? null
        : insight!.reasons.first;
    final secondReason = insight != null && insight!.reasons.length > 1
        ? insight!.reasons[1]
        : null;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openRecipeDetails(context, recipe),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 145,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RecipeImage(
                    title: recipe.title,
                    imageUrl: recipe.imageUrl,
                    ingredientNames:
                        recipe.ingredients.map((ingredient) => ingredient.name),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(.48),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 10,
                    child: Chip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: Colors.white,
                      label: Text(
                        recipe.mealType,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Row(
                      children: [
                        _RecipeActionButton(
                          tooltip: 'Share recipe',
                          icon: Icons.share_outlined,
                          onPressed: _shareRecipe,
                        ),
                        const SizedBox(width: 5),
                        _RecipeActionButton(
                          tooltip: library.isSaved(recipe.id)
                              ? 'Remove saved recipe'
                              : 'Save recipe',
                          icon: library.isSaved(recipe.id)
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                          onPressed: () => _toggleSave(context),
                        ),
                        const SizedBox(width: 5),
                        _RecipeActionButton(
                          tooltip: library.isLiked(recipe.id)
                              ? 'Unlike recipe'
                              : 'Like recipe',
                          icon: library.isLiked(recipe.id)
                              ? Icons.favorite
                              : Icons.favorite_border,
                          onPressed: () => _toggleLike(context),
                        ),
                      ],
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
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (insight != null && insight!.score > 0) ...[
                    Text(
                      '${insight!.score.toStringAsFixed(0)}% match • ${reason ?? 'Recommended'}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.green,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                    if (secondReason != null)
                      Text(
                        secondReason,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10,
                        ),
                      ),
                  ] else
                    Text(
                      recipe.description.isEmpty
                          ? 'A recipe selected for your pantry'
                          : recipe.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      Flexible(
                        child: Text(' ${recipe.timeLabel}', maxLines: 2),
                      ),
                      const SizedBox(width: 12),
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
}

class _RecipeActionButton extends StatelessWidget {
  const _RecipeActionButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
          onPressed: onPressed,
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: Icon(
              icon,
              key: ValueKey(icon),
              size: 19,
              color: AppColors.primary,
            ),
          ),
        ),
      );
}

class _RecipeError extends StatelessWidget {
  const _RecipeError({required this.message, required this.onRetry});
  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 54,
                color: AppColors.primary,
              ),
              const SizedBox(height: 12),
              const Text(
                'Recipes could not be loaded',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
}

class _SurpriseRecipeScreen extends StatefulWidget {
  const _SurpriseRecipeScreen({required this.recipes});
  final List<Recipe> recipes;

  @override
  State<_SurpriseRecipeScreen> createState() => _SurpriseRecipeScreenState();
}

class _SurpriseRecipeScreenState extends State<_SurpriseRecipeScreen> {
  Recipe? _revealed;

  void _reveal() => setState(
        () =>
            _revealed = widget.recipes[Random().nextInt(widget.recipes.length)],
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Surprise Recipe')),
        body: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              const Text(
                "What's Under the Cover?",
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tap the cover to reveal a recipe.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 28),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(32),
                  onTap: _reveal,
                  child: Ink(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(32),
                      gradient: const LinearGradient(
                        colors: [Color(0xFFF08B4B), Color(0xFFD95E38)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: _revealed == null
                        ? const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.room_service_outlined,
                                size: 120,
                                color: Colors.white,
                              ),
                              SizedBox(height: 18),
                              Text(
                                'Tap to Reveal',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(32),
                                  ),
                                  child: RecipeImage(
                                    title: _revealed!.title,
                                    imageUrl: _revealed!.imageUrl,
                                    ingredientNames: _revealed!.ingredients
                                        .map((ingredient) => ingredient.name),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(
                                  _revealed!.title,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _reveal,
                  icon: const Icon(Icons.casino_outlined),
                  label:
                      Text(_revealed == null ? 'Reveal Recipe' : 'Try Another'),
                ),
              ),
              if (_revealed != null)
                TextButton(
                  onPressed: () => _openRecipeDetails(context, _revealed!),
                  child: const Text('View recipe'),
                ),
            ],
          ),
        ),
      );
}

class CookByIngredientScreen extends StatefulWidget {
  const CookByIngredientScreen({super.key, required this.recipes});
  final List<Recipe> recipes;

  @override
  State<CookByIngredientScreen> createState() => _CookByIngredientScreenState();
}

class _CookByIngredientScreenState extends State<CookByIngredientScreen> {
  final Set<String> _selected = {};
  String _query = '';

  List<String> get _ingredients {
    final names = <String>{
      for (final recipe in widget.recipes)
        for (final ingredient in recipe.ingredients)
          if (ingredient.name.trim().isNotEmpty) ingredient.name.trim(),
    }.toList()
      ..sort();
    if (_query.trim().isEmpty) return names;
    final query = _query.trim().toLowerCase();
    return names.where((name) => name.toLowerCase().contains(query)).toList();
  }

  List<Recipe> get _matches {
    if (_selected.isEmpty) return const [];
    return widget.recipes.where((recipe) {
      final names = recipe.ingredients
          .map((item) => item.name.trim().toLowerCase())
          .toSet();
      return _selected.every(
        (item) => names.contains(item.trim().toLowerCase()),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final ingredients = _ingredients;
    final matches = _matches;
    return Scaffold(
      appBar: AppBar(title: const Text('Cook by Ingredients')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Text(
              'Choose your ingredients',
              style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Select one or more ingredients you have. Recipes must contain every selected ingredient.',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search ingredients',
              ),
            ),
          ),
          if (_selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_selected.length} ingredient${_selected.length == 1 ? '' : 's'} selected • ${matches.length} recipe${matches.length == 1 ? '' : 's'} found',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(_selected.clear),
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ingredients.isEmpty
                ? EmptyState(
                    icon: Icons.search_off,
                    title: _query.isEmpty
                        ? 'Ingredient catalogue unavailable'
                        : 'No ingredient found',
                    message: _query.isEmpty
                        ? 'Recipe ingredients are not available yet.'
                        : 'Try another ingredient name.',
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 180,
                      mainAxisExtent: 96,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                    ),
                    itemCount: ingredients.length,
                    itemBuilder: (context, index) {
                      final ingredient = ingredients[index];
                      final selected = _selected.contains(ingredient);
                      return Card(
                        color: selected ? const Color(0xFFE3F2E8) : null,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => setState(
                            () => selected
                                ? _selected.remove(ingredient)
                                : _selected.add(ingredient),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    IngredientThumbnail(
                                      name: ingredient,
                                      size: 58,
                                      borderRadius: 18,
                                    ),
                                    if (selected)
                                      const Positioned(
                                        right: -5,
                                        top: -5,
                                        child: CircleAvatar(
                                          radius: 10,
                                          backgroundColor: AppColors.green,
                                          foregroundColor: Colors.white,
                                          child: Icon(Icons.check, size: 13),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    ingredient,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: selected
                                          ? AppColors.green
                                          : null,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _selected.isEmpty || matches.isEmpty
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => _withRecipeProviders(
                                context,
                                _IngredientResultsScreen(recipes: matches),
                              ),
                            ),
                          ),
                  child: Text(
                    _selected.isEmpty
                        ? 'Select ingredients first'
                        : matches.isEmpty
                            ? 'No matching recipes'
                            : 'View ${matches.length} matching recipe${matches.length == 1 ? '' : 's'}',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IngredientResultsScreen extends StatelessWidget {
  const _IngredientResultsScreen({required this.recipes});
  final List<Recipe> recipes;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(
            '${recipes.length} matching recipe${recipes.length == 1 ? '' : 's'}',
          ),
        ),
        body: GridView.builder(
          padding: const EdgeInsets.all(18),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 420,
            mainAxisExtent: 320,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          itemCount: recipes.length,
          itemBuilder: (context, index) => _RecipeTile(recipe: recipes[index]),
        ),
      );
}
