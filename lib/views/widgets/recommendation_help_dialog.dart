import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class RecommendationHelpButton extends StatelessWidget {
  const RecommendationHelpButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Recommendation icon meanings',
        visualDensity: VisualDensity.compact,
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
                    icon: Icons.cloud_outlined,
                    title: 'Weather',
                    description: 'The recipe has weather tags that match the current weather, such as rainy, hot, cool, humid or sunny.',
                  ),
                  _IconMeaning(
                    icon: Icons.fitness_center,
                    title: 'Gain Muscle',
                    description: 'The recipe meets the higher-protein condition for your Gain Muscle health goal.',
                  ),
                  _IconMeaning(
                    icon: Icons.favorite_outline,
                    title: 'Health Goal',
                    description: 'The recipe matches a supported health goal, such as heart health, better sleep, energy or immunity.',
                  ),
                  _IconMeaning(
                    icon: Icons.monitor_heart_outlined,
                    title: 'Daily Health',
                    description: 'The recipe matches available activity, calories-burned or sleep information from Health Connect.',
                  ),
                  _IconMeaning(
                    icon: Icons.kitchen_outlined,
                    title: 'Pantry Match',
                    description: 'The number beside this icon shows how many recipe ingredients you already have, regardless of the quantity needed by the recipe.',
                  ),
                  _IconMeaning(
                    icon: Icons.tune,
                    title: 'Preferences',
                    description: 'The recipe matches your saved cuisine, meal type, cooking time, spice, oil, salt or other profile preferences.',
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
        icon: const Icon(Icons.help_outline, size: 19),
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
