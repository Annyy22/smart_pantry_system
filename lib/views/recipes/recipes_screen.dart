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
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                              'Pantry, health and weather recommendations',
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                      if (vm.weather != null) ...[
                        const SizedBox(width: 8),
                        _WeatherDiscoveryBadge(weather: vm.weather!),
                      ],
                      if (vm.isRefreshingRecommendations) ...[
                        const SizedBox(width: 8),
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child:
                                CircularProgressIndicator(strokeWidth: 2.4),
                          ),
                        ),
                      ],
                    ],
                  ),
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

class _WeatherDiscoveryBadge extends StatelessWidget {
  const _WeatherDiscoveryBadge({required this.weather});
  final WeatherSnapshot weather;

  IconData get _icon {
    final condition = weather.condition.toLowerCase();
    if (condition.contains('rain') || condition.contains('drizzle')) {
      return Icons.water_drop_outlined;
    }
    if (condition.contains('cloud')) return Icons.cloud_outlined;
    if (condition.contains('storm') || condition.contains('thunder')) {
      return Icons.thunderstorm_outlined;
    }
    return Icons.wb_sunny_outlined;
  }

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 126),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3DE),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon, size: 20, color: AppColors.amber),
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${weather.temperatureC.toStringAsFixed(0)}°C · ${weather.condition}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    weather.locationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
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

  bool _containsAny(String value, List<String> words) {
    final name = value.toLowerCase();
    return words.any((word) => name.contains(word));
  }

  bool _isStaple(String value) => _containsAny(value, const [
        'rice',
        'noodle',
        'pasta',
        'bread',
        'flour',
        'potato',
        'sweet potato',
        'corn',
        'oat',
        'cereal',
        'tortilla',
        'couscous',
        'quinoa',
        'vermicelli',
        'ramen',
        'mee',
        'spaghetti',
        'macaroni',
      ]);

  bool _isProtein(String value) => _containsAny(value, const [
        'chicken',
        'beef',
        'pork',
        'lamb',
        'mutton',
        'turkey',
        'duck',
        'bacon',
        'sausage',
        'ham',
        'fish',
        'salmon',
        'tuna',
        'prawn',
        'shrimp',
        'crab',
        'squid',
        'mussel',
        'clam',
        'anchov',
        'sardine',
        'egg',
        'tofu',
        'tempeh',
        'lentil',
        'chickpea',
        'edamame',
        'bean',
        'milk',
        'cheese',
        'yogurt',
        'yoghurt',
      ]);

  bool _isSeasoning(String value) => _containsAny(value, const [
        'salt',
        'sugar',
        'soy sauce',
        'oyster sauce',
        'vinegar',
        'oil',
        'pepper',
        'stock',
        'broth',
        'honey',
        'sauce',
        'seasoning',
        'spice',
        'powder',
      ]);

  List<String> get _allIngredientNames {
    final names = <String>{
      for (final recipe in widget.recipes)
        for (final ingredient in recipe.ingredients)
          if (ingredient.name.trim().isNotEmpty) ingredient.name.trim(),
    }.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names;
  }

  List<String> get _vegetables => _allIngredientNames
      .where(
        (name) => !_isStaple(name) && !_isProtein(name) && !_isSeasoning(name),
      )
      .toList();

  List<String> get _proteins =>
      _allIngredientNames.where(_isProtein).toList();

  List<String> get _staples =>
      _allIngredientNames.where(_isStaple).toList();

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

  String _emojiFor(String ingredient, _IngredientTagType type) {
    final name = ingredient.toLowerCase();
    if (name.contains('tomato')) return '🍅';
    if (name.contains('carrot')) return '🥕';
    if (name.contains('onion')) return '🧅';
    if (name.contains('garlic')) return '🧄';
    if (name.contains('broccoli')) return '🥦';
    if (name.contains('mushroom')) return '🍄';
    if (name.contains('eggplant') || name.contains('aubergine')) return '🍆';
    if (name.contains('cucumber')) return '🥒';
    if (name.contains('lettuce') ||
        name.contains('cabbage') ||
        name.contains('spinach') ||
        name.contains('bok choy') ||
        name.contains('pak choy')) {
      return '🥬';
    }
    if (name.contains('potato')) return '🥔';
    if (name.contains('corn')) return '🌽';
    if (name.contains('chicken')) return '🐔';
    if (name.contains('beef')) return '🐮';
    if (name.contains('pork')) return '🐷';
    if (name.contains('lamb') || name.contains('mutton')) return '🐑';
    if (name.contains('fish') ||
        name.contains('salmon') ||
        name.contains('tuna') ||
        name.contains('sardine')) {
      return '🐟';
    }
    if (name.contains('prawn') || name.contains('shrimp')) return '🦐';
    if (name.contains('crab')) return '🦀';
    if (name.contains('egg')) return '🥚';
    if (name.contains('tofu')) return '🍲';
    if (name.contains('rice')) return '🍚';
    if (name.contains('noodle') ||
        name.contains('ramen') ||
        name.contains('vermicelli') ||
        name.contains('mee')) {
      return '🍜';
    }
    if (name.contains('pasta') ||
        name.contains('spaghetti') ||
        name.contains('macaroni')) {
      return '🍝';
    }
    if (name.contains('bread')) return '🍞';
    if (name.contains('apple')) return '🍎';
    if (name.contains('banana')) return '🍌';
    if (name.contains('orange')) return '🍊';
    if (name.contains('lemon') || name.contains('lime')) return '🍋';
    if (name.contains('mango')) return '🥭';
    if (name.contains('avocado')) return '🥑';
    return switch (type) {
      _IngredientTagType.vegetable => '🥬',
      _IngredientTagType.protein => '🥩',
      _IngredientTagType.staple => '🍚',
    };
  }

  void _toggle(String ingredient) {
    setState(() {
      if (!_selected.add(ingredient)) {
        _selected.remove(ingredient);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cook by Ingredients'),
        actions: [
          if (_selected.isNotEmpty)
            TextButton(
              onPressed: () => setState(_selected.clear),
              child: const Text('Clear'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 120),
        children: [
          const Text(
            '🥘 Choose Your Ingredients',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tap the ingredients you already have.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 22),
          _IngredientTagSection(
            title: '🥬 Vegetables',
            ingredients: _vegetables,
            selected: _selected,
            type: _IngredientTagType.vegetable,
            emojiFor: _emojiFor,
            onTap: _toggle,
          ),
          const SizedBox(height: 18),
          _IngredientTagSection(
            title: '🥩 Meat & Protein',
            ingredients: _proteins,
            selected: _selected,
            type: _IngredientTagType.protein,
            emojiFor: _emojiFor,
            onTap: _toggle,
          ),
          const SizedBox(height: 18),
          _IngredientTagSection(
            title: '🍚 Staple Foods (optional)',
            ingredients: _staples,
            selected: _selected,
            type: _IngredientTagType.staple,
            emojiFor: _emojiFor,
            onTap: _toggle,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 8, 18, 14),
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
                ? 'Choose ingredients'
                : matches.isEmpty
                    ? 'No matching recipes'
                    : 'Show ${matches.length} matching recipe${matches.length == 1 ? '' : 's'}',
          ),
        ),
      ),
    );
  }
}

enum _IngredientTagType { vegetable, protein, staple }

class _IngredientTagSection extends StatelessWidget {
  const _IngredientTagSection({
    required this.title,
    required this.ingredients,
    required this.selected,
    required this.type,
    required this.emojiFor,
    required this.onTap,
  });

  final String title;
  final List<String> ingredients;
  final Set<String> selected;
  final _IngredientTagType type;
  final String Function(String, _IngredientTagType) emojiFor;
  final ValueChanged<String> onTap;

  Color _baseColor() => switch (type) {
        _IngredientTagType.vegetable => const Color(0xFF2E7D32),
        _IngredientTagType.protein => const Color(0xFFC44747),
        _IngredientTagType.staple => const Color(0xFFB98600),
      };

  Color _softColor() => switch (type) {
        _IngredientTagType.vegetable => const Color(0xFFE6F4E8),
        _IngredientTagType.protein => const Color(0xFFFFE9E9),
        _IngredientTagType.staple => const Color(0xFFFFF3C7),
      };

  @override
  Widget build(BuildContext context) {
    if (ingredients.isEmpty) return const SizedBox.shrink();
    final base = _baseColor();
    final soft = _softColor();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final ingredient in ingredients)
              _IngredientTag(
                label: ingredient,
                emoji: emojiFor(ingredient, type),
                selected: selected.contains(ingredient),
                baseColor: base,
                softColor: soft,
                onTap: () => onTap(ingredient),
              ),
          ],
        ),
      ],
    );
  }
}

class _IngredientTag extends StatelessWidget {
  const _IngredientTag({
    required this.label,
    required this.emoji,
    required this.selected,
    required this.baseColor,
    required this.softColor,
    required this.onTap,
  });

  final String label;
  final String emoji;
  final bool selected;
  final Color baseColor;
  final Color softColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? baseColor : softColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(
            color: selected ? baseColor : baseColor.withValues(alpha: .35),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(emoji),
                const SizedBox(width: 5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? Colors.white : baseColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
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
