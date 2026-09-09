import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../recipes/recipe_detail_screen.dart';
import '../widgets/common_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({required this.onNavigate, super.key});
  final ValueChanged<int> onNavigate;

  Future<void> _openRecipe(BuildContext context, Recipe recipe) {
    final recipeVm = context.read<RecipeViewModel>();
    final pantryVm = context.read<PantryViewModel>();
    final shoppingVm = context.read<ShoppingViewModel>();
    final cookingHistoryVm = context.read<CookingHistoryViewModel>();
    return Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: recipeVm),
            ChangeNotifierProvider.value(value: pantryVm),
            ChangeNotifierProvider.value(value: shoppingVm),
            ChangeNotifierProvider.value(value: cookingHistoryVm),
          ],
          child: RecipeDetailScreen(recipe: recipe),
        ),
      ),
    );
  }

  double _latest(List<HealthRecord> records, String type) {
    for (final record in records) {
      if (record.type == type) return record.value;
    }
    return 0;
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
    final recommendations = recipes.rankedRecipes.take(4).toList();
    final steps = _latest(health.records, 'steps');
    final calories = _latest(health.records, 'calories_burned');

    return RefreshIndicator(
      onRefresh: () => Future.wait([
        pantry.load(),
        recipes.load(),
        shopping.load(),
        health.load(),
      ]),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
        children: [
          Row(
            children: [
              if (recipes.weather != null) ...[
                const Icon(Icons.light_mode, color: AppColors.amber),
                const SizedBox(width: 6),
                Text(
                  '${recipes.weather!.condition}, '
                  '${recipes.weather!.temperatureC.toStringAsFixed(0)}°C',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ] else
                const Text(
                  'Welcome home',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              const Spacer(),
              Chip(
                avatar: const Icon(Icons.track_changes, size: 17),
                label: Text(
                  (profile?.healthGoal ?? 'maintenance')
                      .replaceAll('_', ' ')
                      .split(' ')
                      .map(
                        (word) => word.isEmpty
                            ? word
                            : '${word[0].toUpperCase()}${word.substring(1)}',
                      )
                      .join(' '),
                ),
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
                  label: 'Calories',
                  value: '${quantityLabel(calories)}/2,200',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: _HealthGoal(
                  icon: Icons.fitness_center,
                  label: 'Protein',
                  value: '--/120g',
                  color: AppColors.green,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HealthGoal(
                  icon: Icons.directions_walk,
                  label: 'Steps',
                  value: '${quantityLabel(steps)}/10,000',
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
            height: 128,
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
                      final hours = item.expiryDate?.difference(DateTime.now()).inHours;
                      final time = hours == null
                          ? 'Soon'
                          : hours < 24
                          ? '${hours.clamp(0, 23)} Hours'
                          : '${(hours / 24).ceil()} Day${hours >= 48 ? 's' : ''} Left';
                      return SizedBox(
                        width: 150,
                        child: Card(
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const CircleAvatar(
                                  backgroundColor: Color(0xFFFFE7C3),
                                  child: Icon(
                                    Icons.schedule,
                                    color: AppColors.amber,
                                  ),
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
                                Text(
                                  time,
                                  style: const TextStyle(
                                    color: AppColors.red,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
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
                  color: const Color(0xFFFFE7D6),
                  onTap: () => onNavigate(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAction(
                  icon: Icons.kitchen_outlined,
                  label: 'Ingredients',
                  color: const Color(0xFFE3F2E8),
                  onTap: () => onNavigate(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickAction(
                  icon: Icons.auto_fix_high,
                  label: 'Spin Meal',
                  color: const Color(0xFFFFF0C7),
                  onTap: () => onNavigate(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SectionTitle(
            'Daily Recommendations',
            action: TextButton(
              onPressed: () => onNavigate(2),
              child: const Text('See All ›'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 205,
            child: recommendations.isEmpty
                ? const Card(
                    child: Center(child: Text('No recommendations available.')),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: recommendations.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, index) => _RecipeCard(
                      recipe: recommendations[index],
                      onTap: () => _openRecipe(
                        context,
                        recommendations[index],
                      ),
                    ),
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
}

class _HealthGoal extends StatelessWidget {
  const _HealthGoal({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 7),
          Text(label, style: const TextStyle(fontSize: 11)),
          Text(
            value,
            maxLines: 1,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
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
    borderRadius: BorderRadius.circular(18),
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
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe, required this.onTap});
  final Recipe recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 170,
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
              child: recipe.imageUrl?.isNotEmpty == true
                  ? Image.network(
                      recipe.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const _RecipeFallback(),
                    )
                  : const _RecipeFallback(),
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
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 15,
                        color: AppColors.primary,
                      ),
                      Text(
                        ' ${recipe.prepTime + recipe.cookTime} mins',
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

class _RecipeFallback extends StatelessWidget {
  const _RecipeFallback();

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.peach,
    alignment: Alignment.center,
    child: const Icon(
      Icons.ramen_dining,
      size: 48,
      color: AppColors.primary,
    ),
  );
}
