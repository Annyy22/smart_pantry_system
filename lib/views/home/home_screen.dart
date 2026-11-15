import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../recipes/recipe_detail_screen.dart';
import '../recipes/recipes_screen.dart';
import '../shopping/shopping_screen.dart';
import '../pantry/pantry_screen.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ingredient_thumbnail.dart';
import '../widgets/recipe_image.dart';
import '../widgets/recommendation_help_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.onNavigate, super.key});
  final ValueChanged<int> onNavigate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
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

  void _refreshWhenPreferencesChange(String key, RecipeViewModel recipes) {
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
      if (mounted) {
        await recipes.refreshRecommendations(
          refreshCatalogue: true,
          varySuggestions: true,
        );
      }
    });
  }

  Future<void> _openRecipe(BuildContext context, Recipe recipe) {
    final recipeVm = context.read<RecipeViewModel>();
    final libraryVm = context.read<RecipeLibraryViewModel>();
    final pantryVm = context.read<PantryViewModel>();
    final shoppingVm = context.read<ShoppingViewModel>();
    final cookingHistoryVm = context.read<CookingHistoryViewModel>();
    return Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: recipeVm),
            ChangeNotifierProvider.value(value: libraryVm),
            ChangeNotifierProvider.value(value: pantryVm),
            ChangeNotifierProvider.value(value: shoppingVm),
            ChangeNotifierProvider.value(value: cookingHistoryVm),
          ],
          child: RecipeDetailScreen(recipe: recipe),
        ),
      ),
    );
  }

  String _remaining(DateTime expiry) {
    final difference = expiry.difference(DateTime.now());
    if (difference.isNegative) return 'Expired';
    if (difference.inHours < 1) {
      return '${difference.inMinutes.clamp(0, 59)} min left';
    }
    if (difference.inHours < 24) return '${difference.inHours} h left';
    final days = difference.inDays;
    final hours = difference.inHours.remainder(24);
    return hours == 0
        ? '$days day${days == 1 ? '' : 's'} left'
        : '$days d $hours h left';
  }

  @override
  Widget build(BuildContext context) {
    final pantry = context.watch<PantryViewModel>();
    final recipes = context.watch<RecipeViewModel>();
    final profile = context.watch<ProfileViewModel>().profile;
    _refreshWhenPreferencesChange(_profilePreferenceKey(profile), recipes);
    final shopping = context.watch<ShoppingViewModel>();
    final health = context.watch<HealthViewModel>();
    final expiringCount = pantry.items
        .where((item) => item.expiryStatus == ExpiryStatus.expiringSoon)
        .length;
    final expiring = pantry.items
        .where((item) => item.expiryStatus == ExpiryStatus.expiringSoon)
        .toList()
      ..sort((a, b) {
        final aExpiry = a.expiryDate ?? DateTime(9999);
        final bExpiry = b.expiryDate ?? DateTime(9999);
        return aExpiry.compareTo(bExpiry);
      });
    final recommendations = recipes.homeRecommendations;
    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([pantry.load(), shopping.load(), health.load()]);
        await recipes.refreshRecommendations(
            refreshCatalogue: true, varySuggestions: true);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: _QuickAction(
                  icon: Icons.document_scanner_outlined,
                  label: 'Scan Pantry',
                  color: AppColors.peach,
                  onTap: () {
                    // The scan route is outside MainShell's feature-provider
                    // subtree. Re-expose the existing view models to this route.
                    final profileVm = context.read<ProfileViewModel>();
                    final pantryVm = context.read<PantryViewModel>();
                    final recipeVm = context.read<RecipeViewModel>();
                    Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => MultiProvider(
                          providers: [
                            ChangeNotifierProvider<ProfileViewModel>.value(
                              value: profileVm,
                            ),
                            ChangeNotifierProvider<PantryViewModel>.value(
                              value: pantryVm,
                            ),
                            ChangeNotifierProvider<RecipeViewModel>.value(
                              value: recipeVm,
                            ),
                          ],
                          child: const PantryScreen(
                            autoStartScan: true,
                            scanOnly: true,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAction(
                  icon: Icons.kitchen_outlined,
                  label: 'Ingredients',
                  color: AppColors.mint,
                  onTap: () => widget.onNavigate(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAction(
                  icon: Icons.auto_fix_high,
                  label: 'Spin Meal',
                  color: AppColors.cream,
                  onTap: () => openSurpriseRecipe(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Expiring Soon',
                  value: expiringCount,
                  icon: Icons.schedule,
                  color: AppColors.amber,
                  onTap: () => widget.onNavigate(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricCard(
                  label: 'Item Tracker',
                  value: pantry.items.length,
                  icon: Icons.kitchen_outlined,
                  color: AppColors.green,
                  onTap: () => widget.onNavigate(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricCard(
                  label: 'Shopping List',
                  value: shopping.remaining,
                  icon: Icons.shopping_basket_outlined,
                  color: AppColors.primary,
                  onTap: () {
                    final shoppingVm = context.read<ShoppingViewModel>();
                    final pantryVm = context.read<PantryViewModel>();
                    final recipeVm = context.read<RecipeViewModel>();
                    final libraryVm = context.read<RecipeLibraryViewModel>();
                    final historyVm = context.read<CookingHistoryViewModel>();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MultiProvider(
                          providers: [
                            ChangeNotifierProvider.value(value: shoppingVm),
                            ChangeNotifierProvider.value(value: pantryVm),
                            ChangeNotifierProvider.value(value: recipeVm),
                            ChangeNotifierProvider.value(value: libraryVm),
                            ChangeNotifierProvider.value(value: historyVm),
                          ],
                          child: Scaffold(
                            appBar: AppBar(title: const Text('Shopping List')),
                            body: const ShoppingScreen(),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SectionTitle(
            'Expiring Soon',
            action: TextButton(
              onPressed: () => widget.onNavigate(1),
              child: const Text('See All ›'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 190,
            child: expiring.isEmpty
                ? const Card(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: Text(
                          'Nothing is expiring soon. Your pantry is looking healthy!',
                        ),
                      ),
                    ),
                  )
                : _ExpiringSoonCarousel(
                    items: expiring,
                    remainingLabel: _remaining,
                  ),
          ),
          const SizedBox(height: 22),
          const SizedBox(height: 24),          SectionTitle(
            'Recommended for You',
            action: TextButton(
              onPressed: () => widget.onNavigate(2),
              child: const Text('See All ›'),
            ),
          ),
          const SizedBox(height: 4),
          if (recipes.lastRecommendationRefresh != null)
            Text(
              'Recalculated ${DateFormat('d MMM, h:mm a').format(recipes.lastRecommendationRefresh!.toLocal())}',
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          const SizedBox(height: 8),
          const SizedBox(height: 10),
          SizedBox(
            height: 235,
            child: recommendations.isEmpty
                ? Card(
                    child: Center(
                      child: recipes.isLoading ||
                              recipes.isRefreshingRecommendations
                          ? const Padding(
                              padding: EdgeInsets.all(18),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(),
                                  SizedBox(height: 10),
                                  Text(
                                    'Finding recipes for your pantry, preferences and weather...',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          : const Padding(
                              padding: EdgeInsets.all(18),
                              child: Text(
                                'No recommendations are available yet. Open Recipe Discovery or pull down to try again.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                    ),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: recommendations.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final recipe = recommendations[index];
                      return _RecipeCard(
                        key: ValueKey<String>(recipe.id),
                        recipe: recipe,
                        insight: recipes.insightFor(recipe),
                        onTap: () => _openRecipe(context, recipe),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () => widget.onNavigate(2),
            child: const Text('View more recipes >>'),
          ),
        ],
      ),
    );
  }

}


class _ExpiringSoonCarousel extends StatefulWidget {
  const _ExpiringSoonCarousel({
    required this.items,
    required this.remainingLabel,
  });

  final List<PantryItem> items;
  final String Function(DateTime expiry) remainingLabel;

  @override
  State<_ExpiringSoonCarousel> createState() => _ExpiringSoonCarouselState();
}

class _ExpiringSoonCarouselState extends State<_ExpiringSoonCarousel> {
  final ScrollController _scrollController = ScrollController();
  bool _canScrollLeft = false;
  bool _canScrollRight = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrollArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollArrows());
  }

  @override
  void didUpdateWidget(covariant _ExpiringSoonCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollArrows());
  }

  void _updateScrollArrows() {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    final canLeft = position.pixels > 2;
    final canRight = position.pixels < position.maxScrollExtent - 2;
    if (canLeft != _canScrollLeft || canRight != _canScrollRight) {
      setState(() {
        _canScrollLeft = canLeft;
        _canScrollRight = canRight;
      });
    }
  }

  void _scrollBy(double direction) {
    if (!_scrollController.hasClients) return;
    final target = (_scrollController.offset +
            direction * MediaQuery.sizeOf(context).width * 0.68)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_updateScrollArrows)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_canScrollLeft)
          _ExpiryScrollArrow(
            icon: Icons.chevron_left,
            tooltip: 'Scroll left',
            onPressed: () => _scrollBy(-1),
          ),
        Expanded(
          child: ListView.separated(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            itemCount: widget.items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final item = widget.items[index];
              final expiry = item.expiryDate?.toLocal();
              return SizedBox(
                width: 175,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.paper,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.ink.withValues(alpha: .28),
                      width: 1.2,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            IngredientThumbnail(
                              name: item.name,
                              size: 58,
                              borderRadius: 14,
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.schedule,
                              color: AppColors.amber,
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          expiry == null
                              ? 'Expiry date unavailable'
                              : 'Expires ${DateFormat('d MMM yyyy, h:mm a').format(expiry)}',
                          maxLines: 2,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 10,
                          ),
                        ),
                        Text(
                          'Qty: ${item.quantity} ${item.unit}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (expiry != null)
                          Text(
                            widget.remainingLabel(expiry),
                            style: const TextStyle(
                              color: AppColors.red,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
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
        if (_canScrollRight)
          _ExpiryScrollArrow(
            icon: Icons.chevron_right,
            tooltip: 'Scroll right',
            onPressed: () => _scrollBy(1),
          ),
      ],
    );
  }
}

class _ExpiryScrollArrow extends StatelessWidget {
  const _ExpiryScrollArrow({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Center(
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          visualDensity: VisualDensity.compact,
          style: IconButton.styleFrom(
            backgroundColor: AppColors.paper,
            foregroundColor: AppColors.primary,
            side: BorderSide(color: AppColors.ink.withValues(alpha: .2)),
          ),
          icon: Icon(icon, size: 26),
        ),
      );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 96),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.ink.withValues(alpha: .12)),
            ),
            child: Column(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(height: 5),
                Text('$value', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
                const SizedBox(height: 3),
                Text(label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.ink, width: 1.6),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
            child: Column(
              children: [
                Icon(icon, color: AppColors.primary),
                const SizedBox(height: 7),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
}

class _RecommendationContextCard extends StatelessWidget {
  const _RecommendationContextCard({
    required this.weather,
    required this.health,
    required this.healthConnectEnabled,
    required this.healthGoal,
  });

  final WeatherSnapshot? weather;
  final HealthViewModel health;
  final bool healthConnectEnabled;
  final String healthGoal;

  String _metric(HealthRecord? record, String suffix) {
    if (record == null) return 'No data';
    final value = record.value;
    final shown = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
    return '$shown $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final steps = health.latestToday('steps');
    final calories = health.latestToday('calories_burned');
    final sleep = health.latestToday('sleep');
    final heartRate = health.latestToday('heart_rate');
    final hasHealthData = steps != null || calories != null || sleep != null || heartRate != null;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.lightbulb_outline, size: 18, color: AppColors.primary),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text(
                    'Why these recipes are recommended',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
                const RecommendationHelpButton(),
              ],
            ),
            const SizedBox(height: 9),
            if (weather != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.wb_cloudy_outlined, size: 17, color: AppColors.primary),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Weather • ${weather!.locationName}: ${weather!.condition}, ${weather!.temperatureC.toStringAsFixed(0)}°C, ${weather!.humidityPercent.toStringAsFixed(0)}% humidity. Weather can influence recipe suggestions.',
                      style: const TextStyle(fontSize: 11, height: 1.35),
                    ),
                  ),
                ],
              )
            else
              const Text(
                'Weather • Current weather is unavailable, so weather is not influencing this refresh.',
                style: TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.favorite_border, size: 17, color: AppColors.primary),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    healthConnectEnabled
                        ? hasHealthData
                            ? 'Health Connect • Steps: ${_metric(steps, 'steps')}; burned: ${_metric(calories, 'kcal')}; sleep: ${_metric(sleep, 'h')}; heart rate: ${_metric(heartRate, 'bpm')}. Rules: 8,000+ steps plus 20g+ protein adds 6; 400+ kcal burned plus a 600+ kcal recipe adds 4; under 6 hours sleep plus an energizing tag adds 5. Heart rate is displayed but does not change recipe scores. Your ${healthGoal.replaceAll('_', ' ')} goal is also considered.'
                            : 'Health Connect is connected, but no measurements are available for today yet. Missing values are not treated as zero. Your health goal (${healthGoal.replaceAll('_', ' ')}) is still considered.'
                        : 'Health Connect is disconnected. Activity, calories and sleep are not used. Your health goal (${healthGoal.replaceAll('_', ' ')}) still guides recipe suggestions.',
                    style: const TextStyle(fontSize: 11, height: 1.35),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({super.key, required this.recipe, required this.onTap, this.insight});
  final Recipe recipe;
  final VoidCallback onTap;
  final RecommendationInsight? insight;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 190,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 115,
                  width: double.infinity,
                  child: RecipeImage(
                    title: recipe.title,
                    imageUrl: recipe.imageUrl,
                    ingredientNames:
                        recipe.ingredients.map((ingredient) => ingredient.name),
                    width: double.infinity,
                    height: 115,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(11, 11, 11, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      if (insight != null) ...[
                        const SizedBox(height: 5),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.kitchen_outlined, size: 13, color: AppColors.green),
                            const SizedBox(width: 4),
                            Text(
                              '${insight!.availableIngredientCount}/${insight!.requiredIngredientCount}',
                              style: const TextStyle(
                                color: AppColors.green,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule,
                            size: 15,
                            color: AppColors.primary,
                          ),
                          Expanded(
                            child: Text(
                              ' ${recipe.timeLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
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


