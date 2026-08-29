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

  @override
  Widget build(BuildContext context) {
    final pantry = context.watch<PantryViewModel>();
    final recipes = context.watch<RecipeViewModel>();
    final shopping = context.watch<ShoppingViewModel>();
    final profile = context.watch<ProfileViewModel>().profile;
    final expiring = pantry.items
        .where((item) => item.expiryStatus == ExpiryStatus.expiringSoon)
        .take(3)
        .toList();
    return RefreshIndicator(
      onRefresh: () =>
          Future.wait([pantry.load(), recipes.load(), shopping.load()]),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        children: [
          Text(
            'Good day, ${profile?.displayName.isNotEmpty == true ? profile!.displayName : 'Chef'}!',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Let’s make the most of what you have.',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 18),
          if (recipes.weather != null) ...[
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.peach,
                  child: Icon(Icons.cloud_outlined, color: AppColors.primary),
                ),
                title: Text(
                  '${recipes.weather!.temperatureC.toStringAsFixed(0)}°C • ${recipes.weather!.condition}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${recipes.weather!.locationName} • included in recipe ranking',
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.65,
            children: [
              _MetricCard(
                label: 'Pantry items',
                value: '${pantry.items.length}',
                icon: Icons.kitchen,
                color: AppColors.green,
                onTap: () => onNavigate(1),
              ),
              _MetricCard(
                label: 'Expiring soon',
                value: '${pantry.expiringCount}',
                icon: Icons.schedule,
                color: AppColors.amber,
                onTap: () => onNavigate(1),
              ),
              _MetricCard(
                label: 'Expired',
                value: '${pantry.expiredCount}',
                icon: Icons.warning_amber,
                color: AppColors.red,
                onTap: () => onNavigate(1),
              ),
              _MetricCard(
                label: 'To buy',
                value: '${shopping.remaining}',
                icon: Icons.shopping_basket,
                color: AppColors.primary,
                onTap: () => onNavigate(3),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SectionTitle(
            'Use these first',
            action: TextButton(
              onPressed: () => onNavigate(1),
              child: const Text('View pantry'),
            ),
          ),
          const SizedBox(height: 12),
          if (expiring.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Row(
                  children: [
                    Icon(Icons.eco, color: AppColors.green),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Nothing is expiring soon. Your pantry is looking healthy!',
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...expiring.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFFE7C3),
                      child: Icon(Icons.schedule, color: AppColors.amber),
                    ),
                    title: Text(
                      item.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${quantityLabel(item.quantity)} ${item.unit} • expires ${item.expiryDate == null ? 'soon' : _date(item.expiryDate!)}',
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 20),
          SectionTitle(
            'Recommended for you',
            action: TextButton(
              onPressed: () => onNavigate(2),
              child: const Text('Explore'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 190,
            child: recipes.rankedRecipes.isEmpty
                ? const Card(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: Text(
                          'Recipe catalogue is ready for the starter-data migration.',
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: recipes.rankedRecipes.take(6).length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final recipe = recipes.rankedRecipes[index];
                      return _RecipeCard(recipe: recipe);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  static String _date(DateTime date) =>
      '${date.day}/${date.month}/${date.year}';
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
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: .13),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe});
  final Recipe recipe;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 230,
    child: Card(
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
              height: 92,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFF4C5A8), Color(0xFFF9E8DA)],
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.ramen_dining,
                  size: 50,
                  color: AppColors.primary,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recipe.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '${recipe.prepTime + recipe.cookTime} min • ${recipe.difficulty}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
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
