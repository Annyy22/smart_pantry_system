import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../recipes/recipe_detail_screen.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ingredient_thumbnail.dart';
import '../widgets/recipe_image.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({required this.onNavigate, super.key});
  final ValueChanged<int> onNavigate;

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
    if (difference.inHours < 1)
      return '${difference.inMinutes.clamp(0, 59)} min left';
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
    final shopping = context.watch<ShoppingViewModel>();
    final health = context.watch<HealthViewModel>();
    final profile = context.watch<ProfileViewModel>().profile;
    final expiring = pantry.items
        .where((item) => item.expiryStatus == ExpiryStatus.expiringSoon)
        .take(3)
        .toList();
    final recommendations = recipes.homeRecommendations;
    final steps = health.latestToday('steps');
    final calories = health.latestToday('calories_burned');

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
          if (recipes.weather != null)
            _WeatherSummary(weather: recipes.weather!)
          else
            Row(
              children: [
                const Text(
                  'Welcome home',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                Chip(
                  avatar: const Icon(Icons.track_changes, size: 17),
                  label: Text(_title(profile?.healthGoal ?? 'maintenance')),
                ),
              ],
            ),
          const SizedBox(height: 18),
          const SectionTitle('Daily Health Goals'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _HealthGoal(
                  icon: Icons.local_fire_department,
                  label: 'Daily Burn',
                  value: '${quantityLabel(calories?.value ?? 0)} kcal',
                  subtitle: calories == null
                      ? 'No data today'
                      : 'Updated ${DateFormat('h:mm a').format(calories.recordedAt.toLocal())}',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: _HealthGoal(
                  icon: Icons.fitness_center,
                  label: 'Protein',
                  value: '--/120 g',
                  subtitle: 'Daily target',
                  color: AppColors.green,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HealthGoal(
                  icon: Icons.directions_walk,
                  label: 'Steps',
                  value: '${quantityLabel(steps?.value ?? 0)}/10,000',
                  subtitle: steps == null
                      ? 'No data today'
                      : 'Updated ${DateFormat('h:mm a').format(steps.recordedAt.toLocal())}',
                  color: AppColors.amber,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SectionTitle(
            'Expiring Soon',
            action: TextButton(
              onPressed: () => onNavigate(1),
              child: const Text('See All ›'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 180,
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
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: expiring.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final item = expiring[index];
                      final expiry = item.expiryDate?.toLocal();
                      return SizedBox(
                        width: 175,
                        child: Card(
                          clipBehavior: Clip.antiAlias,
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
                                      borderRadius: 16,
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
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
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
                                if (expiry != null)
                                  Text(
                                    _remaining(expiry),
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
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: _QuickAction(
                  icon: Icons.center_focus_strong,
                  label: 'AI Scan',
                  color: AppColors.peach,
                  onTap: () => onNavigate(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAction(
                  icon: Icons.kitchen_outlined,
                  label: 'Ingredients',
                  color: AppColors.mint,
                  onTap: () => onNavigate(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAction(
                  icon: Icons.auto_fix_high,
                  label: 'Spin Meal',
                  color: AppColors.cream,
                  onTap: () => onNavigate(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SectionTitle(
            'Recommended for You',
            action: TextButton(
              onPressed: () => onNavigate(2),
              child: const Text('See All ›'),
            ),
          ),
          const SizedBox(height: 4),
          if (recipes.lastRecommendationRefresh != null)
            Text(
              'Based on your pantry, health goal and today\'s activity • Recalculated ${DateFormat('d MMM, h:mm a').format(recipes.lastRecommendationRefresh!.toLocal())}',
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          const SizedBox(height: 8),
          SizedBox(
            height: 235,
            child: recommendations.isEmpty
                ? const Card(
                    child: Center(child: Text('No recommendations available.')),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: recommendations.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final recipe = recommendations[index];
                      return _RecipeCard(
                        recipe: recipe,
                        reason: recipes.insightFor(recipe)?.reasons.firstOrNull,
                        onTap: () => _openRecipe(context, recipe),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () => onNavigate(2),
            child: const Text('View more recipes >>'),
          ),
        ],
      ),
    );
  }

  static String _title(String value) => value
      .replaceAll('_', ' ')
      .split(' ')
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}

class _WeatherSummary extends StatelessWidget {
  const _WeatherSummary({required this.weather});
  final WeatherSnapshot weather;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.ink, width: 1.8),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F43251F),
              blurRadius: 0,
              offset: Offset(3, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AppColors.cream,
              foregroundColor: AppColors.amber,
              child: Icon(Icons.light_mode),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${weather.locationName} • ${weather.condition}, ${weather.temperatureC.toStringAsFixed(0)}°C',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Weather updated ${DateFormat('d MMM yyyy • h:mm a').format(weather.recordedAt.toLocal())}',
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _HealthGoal extends StatelessWidget {
  const _HealthGoal({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
  });
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.paper,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.ink, width: 1.6),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F43251F),
              blurRadius: 0,
              offset: Offset(3, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          child: Column(
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 7),
              Text(label, style: const TextStyle(fontSize: 11)),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted, fontSize: 9),
              ),
            ],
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

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe, required this.onTap, this.reason});
  final Recipe recipe;
  final VoidCallback onTap;
  final String? reason;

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
                  padding: const EdgeInsets.all(11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      if (reason != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          reason!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.green,
                            fontWeight: FontWeight.w600,
                            fontSize: 10,
                          ),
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
                          Text(
                            ' ${recipe.timeLabel}',
                            style: const TextStyle(fontSize: 12),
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


