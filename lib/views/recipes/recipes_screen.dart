import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import 'recipe_detail_screen.dart';

Widget _withRecipeProviders(BuildContext context, Widget child) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(
        value: context.read<RecipeViewModel>(),
      ),
      ChangeNotifierProvider.value(
        value: context.read<PantryViewModel>(),
      ),
      ChangeNotifierProvider.value(
        value: context.read<ShoppingViewModel>(),
      ),
    ],
    child: child,
  );
}

Future<void> _openRecipeDetails(BuildContext context, Recipe recipe) {
  return Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => _withRecipeProviders(
        context,
        RecipeDetailScreen(recipe: recipe),
      ),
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
              const Text('Categories', style: TextStyle(fontWeight: FontWeight.w800)),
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
              const Text('Cooking time', style: TextStyle(fontWeight: FontWeight.w800)),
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
              const Text('Difficulty', style: TextStyle(fontWeight: FontWeight.w800)),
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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Recipe Discovery', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
                    Text('Personalized for your pantry', style: TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
              if (vm.weather != null)
                Chip(
                  avatar: const Icon(Icons.wb_sunny_outlined, size: 18),
                  label: Text('${vm.weather!.temperatureC.toStringAsFixed(0)}°C'),
                ),
            ],
          ),
        ),
        Padding(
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
                  isLabelVisible: _category != 'All' || vm.maxMinutes != 0 || vm.difficulty != 'all',
                  child: const Icon(Icons.tune),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: vm.isLoading && vm.recipes.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : vm.error != null && vm.recipes.isEmpty
                  ? _RecipeError(message: vm.error!, onRetry: vm.load)
                  : RefreshIndicator(
                      onRefresh: vm.load,
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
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
                                                    _SurpriseRecipeScreen(
                                                      recipes: recipes,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _DiscoveryAction(
                                      icon: Icons.kitchen_outlined,
                                      title: 'Cook by Ingredient',
                                      subtitle: 'Use what you have',
                                      color: const Color(0xFFE3F2E8),
                                      onTap: vm.recipes.isEmpty
                                          ? null
                                          : () => Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => _withRecipeProviders(
                                                    context,
                                                    CookByIngredientScreen(
                                                      recipes: vm.recipes,
                                                    ),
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
                                        Text('Recommended for You', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                                        Text('Weather and pantry-aware picks', style: TextStyle(color: AppColors.muted, fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                  Text('${recipes.length} recipes', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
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
                                  mainAxisExtent: 300,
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
                    ),
        ),
      ],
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
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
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

  @override
  Widget build(BuildContext context) {
    final reason = insight == null || insight!.reasons.isEmpty
        ? null
        : insight!.reasons.first;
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
                  _RecipeImage(url: recipe.imageUrl),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black.withOpacity(.48)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 10,
                    child: Chip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: Colors.white,
                      label: Text(recipe.mealType, style: const TextStyle(fontSize: 11)),
                    ),
                  ),
                  const Positioned(
                    right: 10,
                    top: 10,
                    child: CircleAvatar(
                      radius: 17,
                      backgroundColor: Colors.white,
                      child: Icon(Icons.favorite_border, size: 19, color: AppColors.primary),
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
                  Text(recipe.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                  const SizedBox(height: 5),
                  Text(
                    recipe.description.isEmpty ? (reason ?? 'A recipe selected for your pantry') : recipe.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 9),
                  if (insight != null && insight!.score > 0)
                    Text(
                      '${insight!.score.toStringAsFixed(0)}% match • ${reason ?? 'Recommended'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w700, fontSize: 11),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.schedule, size: 16, color: AppColors.primary),
                      Text(' ${recipe.prepTime + recipe.cookTime} min'),
                      const SizedBox(width: 12),
                      const Icon(Icons.signal_cellular_alt, size: 16, color: AppColors.primary),
                      Text(' ${recipe.difficulty}'),
                      if (recipe.calories != null) ...[
                        const Spacer(),
                        Text('${recipe.calories} kcal', style: const TextStyle(fontSize: 12)),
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

class _RecipeImage extends StatelessWidget {
  const _RecipeImage({this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.trim().isEmpty) return const _ImageFallback();
    return Image.network(
      url!,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const _ImageFallback(),
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const _ImageFallback(showProgress: true),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback({this.showProgress = false});

  final bool showProgress;

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFFFFECDD),
        alignment: Alignment.center,
        child: showProgress
            ? const CircularProgressIndicator()
            : const Icon(Icons.ramen_dining, size: 64, color: AppColors.primary),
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
              const Icon(Icons.cloud_off_outlined, size: 54, color: AppColors.primary),
              const SizedBox(height: 12),
              const Text('Recipes could not be loaded', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 18),
              FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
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

  void _reveal() {
    setState(() => _revealed = widget.recipes[Random().nextInt(widget.recipes.length)]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cook by Ingredients')),
        body: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              const Text("What's Under the Cover?", style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              const Text('Tap the cover to reveal a traditional food pick.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 28),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(32),
                  onTap: _reveal,
                  child: Ink(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(32),
                      gradient: const LinearGradient(colors: [Color(0xFFF08B4B), Color(0xFFD95E38)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    ),
                    child: _revealed == null
                        ? const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.room_service_outlined, size: 120, color: Colors.white),
                              SizedBox(height: 18),
                              Text('Tap to Reveal', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                            ],
                          )
                        : Column(
                            children: [
                              Expanded(child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(32)), child: _RecipeImage(url: _revealed!.imageUrl))),
                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(_revealed!.title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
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
                  label: Text(_revealed == null ? 'Shake to Spin' : 'Spin Again'),
                ),
              ),
              if (_revealed != null)
                TextButton(
                  onPressed: () =>
                      _openRecipeDetails(context, _revealed!),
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

  List<String> get _ingredients {
    final names = <String>{
      for (final recipe in widget.recipes)
        for (final ingredient in recipe.ingredients)
          if (ingredient.name.trim().isNotEmpty) ingredient.name.trim(),
    }.toList()
      ..sort();
    return names.take(60).toList();
  }

  List<Recipe> get _matches {
    if (_selected.isEmpty) return widget.recipes;
    return widget.recipes.where((recipe) {
      final names = recipe.ingredients.map((item) => item.name.toLowerCase()).toSet();
      return _selected.every((item) => names.contains(item.toLowerCase()));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final ingredients = _ingredients;
    return Scaffold(
      appBar: AppBar(title: const Text('Cook by Ingredient')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Text('What do you have?', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text('Select ingredients from your pantry to find matching recipes.', style: TextStyle(color: AppColors.muted)),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ingredients.isEmpty
                ? const EmptyState(
                    icon: Icons.kitchen_outlined,
                    title: 'Ingredient catalogue unavailable',
                    message: 'Sign in and allow recipe ingredient read access, then refresh.',
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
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
                          onTap: () => setState(() {
                            selected ? _selected.remove(ingredient) : _selected.add(ingredient);
                          }),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(selected ? Icons.check_circle : Icons.eco_outlined, color: selected ? AppColors.green : AppColors.primary),
                                const SizedBox(height: 7),
                                Text(ingredient, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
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
                  onPressed: _matches.isEmpty
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => _withRecipeProviders(
                                context,
                                _IngredientResultsScreen(recipes: _matches),
                              ),
                            ),
                          ),
                  child: Text('See ${_matches.length} Recipes Found'),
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
        appBar: AppBar(title: Text('${recipes.length} matching recipes')),
        body: GridView.builder(
          padding: const EdgeInsets.all(18),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 420,
            mainAxisExtent: 300,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          itemCount: recipes.length,
          itemBuilder: (context, index) => _RecipeTile(recipe: recipes[index]),
        ),
      );
}
