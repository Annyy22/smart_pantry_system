import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class RecommendationHelpButton extends StatelessWidget {
  const RecommendationHelpButton({super.key});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          visualDensity: VisualDensity.compact,
          // The app-wide OutlinedButton theme uses Size.fromHeight(), whose
          // width is infinity. This button sits inside a Row, so give it a
          // finite minimum width and let the Row allocate the available space.
          minimumSize: const Size(0, 38),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          side: BorderSide(color: AppColors.primary.withOpacity(.35)),
        ),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppColors.paper,
            title: const Row(
              children: [
                Icon(Icons.help_outline, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(child: Text('Recipe icon guide')),
              ],
            ),
            content: const SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _IconMeaning(
                    icon: Icons.kitchen_outlined,
                    title: 'Pantry Match',
                    description: 'Shows how many recipe ingredients you already have, regardless of whether the pantry quantity is enough. Ingredient labels show pantry quantity versus recipe quantity.',
                  ),
                  _IconMeaning(
                    icon: Icons.warning_amber_rounded,
                    title: 'Expiring Soon',
                    description: 'The recipe uses one or more ingredients close to their expiry date.',
                  ),
                  _IconMeaning(
                    icon: Icons.umbrella_outlined,
                    title: 'Rainy Weather',
                    description: 'The recipe has suitable tags or food characteristics for rainy weather.',
                  ),
                  _IconMeaning(
                    icon: Icons.wb_sunny_outlined,
                    title: 'Hot / Sunny / Humid Weather',
                    description: 'The recipe matches current hot, sunny or humid conditions, such as a light or hydrating meal.',
                  ),
                  _IconMeaning(
                    icon: Icons.cloud_outlined,
                    title: 'Cool / Cloudy / Windy Weather',
                    description: 'The recipe matches current cool, cloudy or windy conditions.',
                  ),
                  _IconMeaning(
                    icon: Icons.fitness_center,
                    title: 'Build Muscle',
                    description: 'The recipe meets the higher-protein evidence used for your muscle-building goal.',
                  ),
                  _IconMeaning(
                    icon: Icons.savings_outlined,
                    title: 'Save Money',
                    description: 'The recipe uses ingredients already in your pantry, helping reduce extra purchases.',
                  ),
                  _IconMeaning(
                    icon: Icons.school_outlined,
                    title: 'Learn to Cook',
                    description: 'The recipe is marked easy or beginner-friendly.',
                  ),
                  _IconMeaning(
                    icon: Icons.energy_savings_leaf_outlined,
                    title: 'Weight Gain',
                    description: 'Highlights an energy-dense recipe when its available calorie information fits your weight-gain goal.',
                  ),
                  _IconMeaning(
                    icon: Icons.monitor_weight_outlined,
                    title: 'Weight Goal',
                    description: 'Recipe nutrition information supports the selected weight-loss or weight-gain goal.',
                  ),
                  _IconMeaning(
                    icon: Icons.favorite_outline,
                    title: 'Health Goal',
                    description: 'Recipe nutrition information or explicit tags match supported health goals.',
                  ),
                  _IconMeaning(
                    icon: Icons.directions_walk,
                    title: 'Daily Activity',
                    description: 'Uses available step-count and activity-calorie records from today to identify suitable recovery or energy-supporting recipes.',
                  ),
                  _IconMeaning(
                    icon: Icons.local_drink_outlined,
                    title: 'Hydration / Recovery',
                    description: 'The recipe includes hydration- or potassium-supporting foods that may complement an active day.',
                  ),
                  _IconMeaning(
                    icon: Icons.bedtime_outlined,
                    title: 'Sleep',
                    description: 'Uses available sleep duration to highlight suitable energy-supporting food choices. It is not medical advice.',
                  ),
                  _IconMeaning(
                    icon: Icons.monitor_heart_outlined,
                    title: 'Heart-rate Data',
                    description: 'Indicates that a heart-rate record is available today. A single reading is not used to diagnose a health condition.',
                  ),
                  _IconMeaning(
                    icon: Icons.tune,
                    title: 'Preferences',
                    description: 'Matches saved cuisine, meal type, cooking time, spice, oil or salt preferences.',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Got it'),
              ),
            ],
          ),
        ),
        icon: const Icon(Icons.help_outline, size: 17),
        label: const Text('How it works', style: TextStyle(fontWeight: FontWeight.w800)),
      );
}

class _IconMeaning extends StatelessWidget {
  const _IconMeaning({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.peach.withValues(alpha: .35),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.primary, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 2),
                  Text(description, style: const TextStyle(fontSize: 12, height: 1.35)),
                ],
              ),
            ),
          ],
        ),
      );
}
