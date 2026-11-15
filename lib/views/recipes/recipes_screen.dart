import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/recipe_sanitizer.dart';
import '../../data/models/models.dart';
import '../../data/repositories/smart_pantry_repository.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import '../widgets/recipe_image.dart';
import '../widgets/recommendation_help_dialog.dart';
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
      ChangeNotifierProvider.value(
        value: context.read<RecentRecipeHistoryViewModel>(),
      ),
    ],
    child: child,
  );
}

Future<void> openSurpriseRecipe(BuildContext context) async {
  final recipeVm = context.read<RecipeViewModel>();
  var available = recipeVm.visibleRecipes;
  if (available.isEmpty) available = recipeVm.homeRecommendations;
  if (available.isEmpty) {
    await recipeVm.refreshRecommendations(
      refreshCatalogue: true,
      varySuggestions: true,
    );
    available = recipeVm.visibleRecipes;
    if (available.isEmpty) available = recipeVm.homeRecommendations;
  }
  if (!context.mounted) return;
  if (available.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No recipes are available to surprise you yet.')),
    );
    return;
  }
  final page = _withRecipeProviders(
    context,
    _SurpriseRecipeScreen(recipes: available),
  );
  await Navigator.push<void>(
    context,
    MaterialPageRoute<void>(builder: (_) => page),
  );
}

void _openRecipeDetails(BuildContext context, Recipe recipe) {
  // Capture the existing view models before pushing the route. Navigate
  // synchronously from the tap callback instead of scheduling a second
  // callback against a SliverGrid element that may already be rebuilding.
  final recipeVm = context.read<RecipeViewModel>();
  final libraryVm = context.read<RecipeLibraryViewModel>();
  final pantryVm = context.read<PantryViewModel>();
  final shoppingVm = context.read<ShoppingViewModel>();
  final cookingHistoryVm = context.read<CookingHistoryViewModel>();
  final recentHistoryVm = context.read<RecentRecipeHistoryViewModel>();

  Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: recipeVm),
          ChangeNotifierProvider.value(value: libraryVm),
          ChangeNotifierProvider.value(value: pantryVm),
          ChangeNotifierProvider.value(value: shoppingVm),
          ChangeNotifierProvider.value(value: cookingHistoryVm),
          ChangeNotifierProvider.value(value: recentHistoryVm),
        ],
        child: RecipeDetailScreen(recipe: recipe),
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
  bool _isScanningIngredient = false;
  String? _lastProfilePreferenceKey;
  bool _preferenceRefreshScheduled = false;

  String _profilePreferenceKey(Profile? profile) {
    if (profile == null) return '';
    return [
      profile.preferredCuisines,
      profile.preferredMealTypes,
      profile.allergies,
      profile.dietaryRestrictions,
      profile.dietaryLifestyle,
      profile.goals,
      profile.healthGoal,
      profile.spiceLevel,
      profile.oilLevel,
      profile.saltLevel,
      profile.maxPrepTime,
    ].join('|');
  }

  void _refreshWhenPreferencesChange(String key) {
    if (key.isEmpty) return;
    if (_lastProfilePreferenceKey == null) {
      _lastProfilePreferenceKey = key;
      return;
    }
    if (_lastProfilePreferenceKey == key || _preferenceRefreshScheduled) return;
    _lastProfilePreferenceKey = key;
    _preferenceRefreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _preferenceRefreshScheduled = false;
      if (mounted) await _refresh();
    });
  }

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
      recipeVm.refreshRecommendations(
        refreshCatalogue: true,
        varySuggestions: true,
      ),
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
                  for (final entry in const [
                    (label: 'Any time', min: 0, max: 0),
                    (label: '15–30 min', min: 15, max: 30),
                    (label: '31–60 min', min: 31, max: 60),
                    (label: '61–90 min', min: 61, max: 90),
                    (label: '90+ min', min: 91, max: 999999),
                  ])
                    ChoiceChip(
                      label: Text(entry.label),
                      selected: vm.maxMinutes == entry.max,
                      onSelected: (_) {
                        vm.setTimeRange(entry.min, entry.max);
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

  Future<void> _scanIngredient() async {
    if (_isScanningIngredient) return;
    final picker = ImagePicker();
    final photo = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (photo == null) return;

    setState(() => _isScanningIngredient = true);
    try {
      final bytes = await photo.readAsBytes();
      final mimeType = photo.mimeType ?? 'image/jpeg';
      final repository = context.read<SmartPantryRepository>();
      final detected = await repository.recognizeIngredient(bytes, mimeType);
      if (!mounted) return;

      final cleaned = detected
          .map((value) => value.name.trim())
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList();
      if (cleaned.isEmpty) throw Exception('No ingredient was recognised.');

      final selected = await showDialog<List<String>>(
        context: context,
        builder: (dialogContext) {
          final selectedItems = <String>{cleaned.first};
          return StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: const Text('Ingredients Identified'),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    const Text('Select the ingredient(s) you want to cook with.'),
                    const SizedBox(height: 10),
                    for (final ingredient in cleaned)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: selectedItems.contains(ingredient),
                        title: Text(ingredient),
                        onChanged: (checked) {
                          setDialogState(() {
                            if (checked == true) {
                              selectedItems.add(ingredient);
                            } else {
                              selectedItems.remove(ingredient);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: selectedItems.isEmpty
                      ? null
                      : () => Navigator.pop(dialogContext, selectedItems.toList()),
                  child: const Text('Find Recipes'),
                ),
              ],
            ),
          );
        },
      );
      if (!mounted || selected == null || selected.isEmpty) return;

      final ingredientRecipes =
          await repository.searchCookByIngredients(selected);
      final recipes = context
          .read<RecipeViewModel>()
          .filterByPreferredMealTypes(ingredientRecipes);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _withRecipeProviders(
            context,
            _IngredientResultsScreen(
              recipes: recipes,
              hasMealTypePreference: context
                  .read<RecipeViewModel>()
                  .hasPreferredMealTypes,
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      showError(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isScanningIngredient = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<RecipeViewModel>();
    final profile = context.watch<ProfileViewModel>().profile;
    _refreshWhenPreferencesChange(_profilePreferenceKey(profile));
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
                  // Keep the help entry beside the page title so it is easy to find.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Expanded(
                        child: Text(
                          'Recipe Discovery',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const RecommendationHelpButton(),
                      if (vm.isRefreshingRecommendations) ...[
                        const SizedBox(width: 8),
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Expanded(
                        child: Text(
                          'Pantry, health and weather recommendations',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (vm.weather != null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _WeatherDiscoveryBadge(weather: vm.weather!),
                    ),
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
                  suffixIconConstraints: const BoxConstraints(minWidth: 104),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Identify ingredient with camera',
                        onPressed: _isScanningIngredient ? null : _scanIngredient,
                        icon: _isScanningIngredient
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.camera_alt_outlined),
                      ),
                      IconButton(
                        tooltip: 'Recipe filters',
                        onPressed: () => _showFilters(vm),
                        icon: Badge(
                          isLabelVisible: hasFilters,
                          child: const Icon(Icons.tune),
                        ),
                      ),
                    ],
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
                      color: AppColors.peach,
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
                      color: AppColors.mint,
                      onTap: vm.recipes.isEmpty
                          ? null
                          : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => _withRecipeProviders(
                                    context,
                                    const CookByIngredientScreen(),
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
                          'Pull down to refresh recommendations',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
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
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 36),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 500,
                  mainAxisExtent: 380,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _RecipeTile(
                    key: ValueKey<String>(recipes[index].id),
                    recipe: recipes[index],
                    insight: vm.insightFor(recipes[index]),
                  ),
                  // Recommendation refreshes can reorder the grid. Preserve
                  // each recipe tile by its stable database ID so Flutter
                  // does not attach an old element to a different recipe.
                  findChildIndexCallback: (key) {
                    if (key is! ValueKey<String>) return null;
                    final index = recipes.indexWhere(
                      (recipe) => recipe.id == key.value,
                    );
                    return index < 0 ? null : index;
                  },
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
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.ink, width: 1.8),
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
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 104,
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.ink, width: 1.4),
            boxShadow: const [
              BoxShadow(
                color: AppColors.peach,
                offset: Offset(3, 3),
                blurRadius: 0,
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: AppColors.cream,
                    foregroundColor: AppColors.primary,
                    child: Icon(icon, size: 20),
                  ),
                  const SizedBox(height: 7),
                  Expanded(
                    child: Center(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        softWrap: true,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          height: 1.12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _RecipeTile extends StatelessWidget {
  const _RecipeTile({super.key, required this.recipe, this.insight});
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
    return Card(
      color: AppColors.paper,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.ink, width: 1.6),
      ),
      child: InkWell(
        onTap: () => _openRecipeDetails(context, recipe),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 165,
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
                      backgroundColor: AppColors.cream,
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
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    RecipeSanitizer.toEnglish(recipe.title, fallback: recipe.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 3),
                  if (insight == null || insight!.score <= 0)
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
                  if (insight != null)
                    _RecommendationContextChips(insight: insight!),
                  const SizedBox(height: 3),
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

class _RecommendationContextChips extends StatelessWidget {
  const _RecommendationContextChips({required this.insight});

  final RecommendationInsight insight;

  Widget _indicator(IconData icon, String tooltip, Color color) => Tooltip(
        message: tooltip,
        child: Container(
          width: 29,
          height: 29,
          decoration: BoxDecoration(
            color: color.withOpacity(.10),
            shape: BoxShape.circle,
            border: Border.all(color: color.withOpacity(.35)),
          ),
          child: Icon(icon, size: 15, color: color),
        ),
      );

  Widget _quantityIndicator(PantryIngredientMatch match) {
    final pantryAmount = '${quantityLabel(match.pantryQuantity)} ${match.pantryUnit}'.trim();
    final recipeAmount = '${quantityLabel(match.recipeQuantity)} ${match.recipeUnit}'.trim();
    final status = match.quantitySufficient == null
        ? 'Quantity comparison unavailable for different units'
        : match.quantitySufficient!
            ? 'Enough in pantry'
            : 'More needed';
    return Tooltip(
      message: '${match.name}: pantry $pantryAmount; recipe needs $recipeAmount. $status.',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.ink.withOpacity(.14)),
        ),
        child: Text(
          '${match.name}: $pantryAmount / $recipeAmount',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _pantryIndicator() => Tooltip(
        message: 'Pantry ingredients matched',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.green.withOpacity(.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.green.withOpacity(.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.kitchen_outlined, size: 14, color: AppColors.green),
              const SizedBox(width: 4),
              Text(
                '${insight.availableIngredientCount}/${insight.requiredIngredientCount}',
                style: const TextStyle(
                  color: AppColors.green,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final reasons = insight.reasons.map((value) => value.toLowerCase()).toList();
    bool hasAny(List<String> phrases) =>
        reasons.any((reason) => phrases.any(reason.contains));
    final indicators = <Widget>[
      _pantryIndicator(),
      if (hasAny(['expiring soon']))
        _indicator(Icons.warning_amber_rounded, 'Uses pantry ingredients that are expiring soon', AppColors.amber),
      ...insight.pantryMatches.take(2).map(_quantityIndicator),
      if (hasAny(['rainy weather']))
        _indicator(Icons.umbrella_outlined, 'Rainy-day food match', AppColors.primary),
      if (hasAny(['hot weather', 'sunny weather', 'humid weather']))
        _indicator(Icons.wb_sunny_outlined, 'Hot / sunny weather match', AppColors.amber),
      if (hasAny(['cool weather', 'cloudy weather', 'windy weather']))
        _indicator(Icons.cloud_outlined, 'Cool / cloudy weather match', AppColors.primary),
      if (hasAny(['muscle', 'higher-protein', 'higher protein', 'high protein', 'protein for your goal', 'build-muscle']))
        _indicator(Icons.fitness_center, 'Muscle gain / protein goal', AppColors.red),
      if (hasAny(['save-money']))
        _indicator(Icons.savings_outlined, 'Save-money goal: uses ingredients already in your pantry', AppColors.green),
      if (hasAny(['learn-to-cook']))
        _indicator(Icons.school_outlined, 'Beginner-friendly recipe for your learn-to-cook goal', AppColors.primary),
      if (hasAny(['weight-loss', 'lower-calorie goal']))
        _indicator(Icons.monitor_weight_outlined, 'Lower-calorie option for your weight goal', AppColors.primary),
      if (hasAny(['weight-gain']))
        _indicator(Icons.energy_savings_leaf_outlined, 'Energy-dense option for your weight goal', AppColors.amber),
      if (hasAny(['health goal', 'lower-calorie', 'heart-health', 'better-sleep', 'energy-support', 'immunity-support', 'eat-healthier', 'low-fat dietary goal']))
        _indicator(Icons.favorite_outline, 'Health goal match', AppColors.red),
      if (hasAny(['steps today', 'kcal burned']))
        _indicator(Icons.directions_walk, 'Today’s activity and energy use', AppColors.amber),
      if (hasAny(['hydration or potassium-supporting']))
        _indicator(Icons.local_drink_outlined, 'Hydration / recovery food match', AppColors.green),
      if (hasAny(['sleep']))
        _indicator(Icons.bedtime_outlined, 'Sleep-aware food suggestion', AppColors.primary),
      if (hasAny(['heart-rate data']))
        _indicator(Icons.monitor_heart_outlined, 'Heart-rate data synced today (not a medical assessment)', AppColors.red),
      if (hasAny(['preferred cuisine', 'preferred meal type', 'cooking preference', 'spice preference', 'oil preference', 'salt preference']))
        _indicator(Icons.tune, 'Profile preference match', AppColors.primary),
    ];
    if (indicators.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 7, bottom: 5),
      child: Wrap(spacing: 6, runSpacing: 5, children: indicators),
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
        color: AppColors.cream,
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
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: AppColors.ink, width: 1.8),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1F43251F),
                          blurRadius: 0,
                          offset: Offset(4, 5),
                        ),
                      ],
                    ),
                    child: _revealed == null
                        ? const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.room_service_outlined,
                                size: 120,
                                color: AppColors.ink,
                              ),
                              SizedBox(height: 18),
                              Text(
                                'Tap to Reveal',
                                style: TextStyle(
                                  color: AppColors.ink,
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
                                    top: Radius.circular(30),
                                  ),
                                  child: RecipeImage(
                                    title: _revealed!.title,
                                    imageUrl: _revealed!.imageUrl,
                                    ingredientNames: _revealed!.ingredients
                                        .map((ingredient) => ingredient.name),
                                  ),
                                ),
                              ),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(20),
                                decoration: const BoxDecoration(
                                  color: AppColors.cream,
                                  borderRadius: BorderRadius.vertical(
                                    bottom: Radius.circular(30),
                                  ),
                                ),
                                child: Text(
                                  _revealed!.title,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.ink,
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
  const CookByIngredientScreen({super.key});

  @override
  State<CookByIngredientScreen> createState() => _CookByIngredientScreenState();
}

class _CookByIngredientScreenState extends State<CookByIngredientScreen> {
  final Set<String> _selected = {};
  bool _isSearching = false;
  String? _error;

  static const Map<String, List<String>> _groups = {
    'Vegetables': [
      'Tomato',
      'Broccoli',
      'Carrot',
      'Cabbage',
      'Spinach',
      'Onion',
      'Garlic',
      'Ginger',
      'Potato',
      'Sweet Potato',
      'Radish',
      'Mushroom',
      'Cucumber',
      'Bell Pepper',
      'Eggplant',
      'Corn',
      'Lettuce',
      'Bok Choy',
    ],
    'Meat & Protein': [
      'Chicken',
      'Beef',
      'Pork',
      'Lamb',
      'Duck',
      'Egg',
      'Tofu',
    ],
    'Seafood': [
      'Fish',
      'Prawn',
      'Crab',
      'Squid',
    ],
    'Staples': [
      'Rice',
      'Noodles',
      'Pasta',
      'Bread',
      'Flour',
    ],
    'Fruits': [
      'Apple',
      'Banana',
      'Orange',
      'Lemon',
      'Lime',
      'Mango',
      'Avocado',
    ],
    'Dairy': [
      'Milk',
      'Yogurt',
      'Cheese',
      'Butter',
    ],
  };

  static const Map<String, String> _emoji = {
    'Tomato': '🍅',
    'Broccoli': '🥦',
    'Carrot': '🥕',
    'Cabbage': '🥬',
    'Spinach': '🥬',
    'Onion': '🧅',
    'Garlic': '🧄',
    'Ginger': '🫚',
    'Potato': '🥔',
    'Sweet Potato': '🍠',
    'Radish': '🥕',
    'Mushroom': '🍄',
    'Cucumber': '🥒',
    'Bell Pepper': '🫑',
    'Eggplant': '🍆',
    'Corn': '🌽',
    'Lettuce': '🥬',
    'Bok Choy': '🥬',
    'Chicken': '🐔',
    'Beef': '🐮',
    'Pork': '🐷',
    'Lamb': '🐑',
    'Duck': '🦆',
    'Egg': '🥚',
    'Tofu': '🍲',
    'Fish': '🐟',
    'Prawn': '🦐',
    'Crab': '🦀',
    'Squid': '🦑',
    'Rice': '🍚',
    'Noodles': '🍜',
    'Pasta': '🍝',
    'Bread': '🍞',
    'Flour': '🌾',
    'Apple': '🍎',
    'Banana': '🍌',
    'Orange': '🍊',
    'Lemon': '🍋',
    'Lime': '🍋',
    'Mango': '🥭',
    'Avocado': '🥑',
    'Milk': '🥛',
    'Yogurt': '🥣',
    'Cheese': '🧀',
    'Butter': '🧈',
  };

  Future<void> _search() async {
    if (_selected.isEmpty || _isSearching) return;

    setState(() {
      _isSearching = true;
      _error = null;
    });

    try {
      final recipes = await context
          .read<SmartPantryRepository>()
          .searchCookByIngredients(_selected.toList());

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _withRecipeProviders(
            context,
            _IngredientResultsScreen(recipes: recipes),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  void _toggle(String ingredient) {
    setState(() {
      if (!_selected.add(ingredient)) {
        _selected.remove(ingredient);
      }
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cook by Ingredients'),
        actions: [
          if (_selected.isNotEmpty)
            TextButton(
              onPressed: _isSearching ? null : () => setState(_selected.clear),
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
            'Select the ingredients you have. We will search for recipes only when you tap Search.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 22),
          for (final entry in _groups.entries) ...[
            _IngredientTagSection(
              title: entry.key,
              ingredients: entry.value,
              selected: _selected,
              emojiFor: (name) => _emoji[name] ?? '🥗',
              onTap: _toggle,
            ),
            const SizedBox(height: 18),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.red),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 8, 18, 14),
        child: FilledButton.icon(
          onPressed: _selected.isEmpty || _isSearching ? null : _search,
          icon: _isSearching
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.search),
          label: Text(_isSearching ? 'Searching...' : 'Search Recipes'),
        ),
      ),
    );
  }
}

class _IngredientTagSection extends StatelessWidget {
  const _IngredientTagSection({
    required this.title,
    required this.ingredients,
    required this.selected,
    required this.emojiFor,
    required this.onTap,
  });

  final String title;
  final List<String> ingredients;
  final Set<String> selected;
  final String Function(String) emojiFor;
  final ValueChanged<String> onTap;

  Color _baseColor() => AppColors.ink;

  Color _softColor() => AppColors.cream;

  @override
  Widget build(BuildContext context) {
    final base = _baseColor();
    final soft = _softColor();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final ingredient in ingredients)
              _IngredientTag(
                label: ingredient,
                emoji: emojiFor(ingredient),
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
        color: selected ? const Color(0xFFDDF2E3) : AppColors.cream,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: selected ? const Color(0xFF23864B) : AppColors.ink,
            width: selected ? 1.8 : 1.2,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                      color: selected ? const Color(0xFF176B3A) : AppColors.ink,
                      fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 5),
                  const Icon(
                    Icons.check_circle,
                    size: 16,
                    color: Color(0xFF176B3A),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
}

class _IngredientResultsScreen extends StatelessWidget {
  const _IngredientResultsScreen({
    required this.recipes,
    this.hasMealTypePreference = false,
  });
  final List<Recipe> recipes;
  final bool hasMealTypePreference;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Recipes'),
        ),
        body: recipes.isEmpty
            ? EmptyState(
                icon: Icons.search_off,
                title: hasMealTypePreference
                    ? 'No recipes match your preferred meal types'
                    : 'No recipes found',
                message: hasMealTypePreference
                    ? 'Try changing your preferred meal types in your profile, or select different ingredients.'
                    : 'Try selecting fewer ingredients and search again.',
              )
            : GridView.builder(
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 20),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 500,
                  mainAxisExtent: 310,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                itemCount: recipes.length,
                itemBuilder: (context, index) => _RecipeTile(
                  recipe: recipes[index],
                ),
              ),
      );
}
