import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class RecommendationHelpButton extends StatelessWidget {
  const RecommendationHelpButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'How recommendations work',
        visualDensity: VisualDensity.compact,
        onPressed: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppColors.paper,
            title: const Row(
              children: [
                Icon(Icons.help_outline, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(child: Text('How recipe recommendations work')),
              ],
            ),
            content: const SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'The system calculates a recommendation score to help decide which suitable recipes to show first. These points are internal ranking bonuses, not marks or rewards.',
                    style: TextStyle(height: 1.4),
                  ),
                  SizedBox(height: 16),
                  Text('Weather-based bonuses',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                  SizedBox(height: 8),
                  _HelpRule(
                    points: '+8',
                    title: 'Weather tag match',
                    description: 'Added when a recipe has tags matching current conditions, such as rainy, hot, humid or cool weather.',
                  ),
                  _HelpRule(
                    points: '+4',
                    title: 'Hot weather and quick cooking',
                    description: 'Added when the temperature is 28°C or higher and the recipe takes 30 minutes or less.',
                  ),
                  _HelpRule(
                    points: '+4',
                    title: 'Rainy or cool-weather dinner',
                    description: 'Added when a dinner recipe is tagged as suitable for rainy or cool conditions.',
                  ),
                  SizedBox(height: 8),
                  Text(
                    'A recipe can receive more than one bonus when it meets multiple rules. For example, a quick dinner with matching rainy-weather tags may receive +8, +4 and +4. Each rule only applies when its conditions are met.',
                    style: TextStyle(height: 1.4),
                  ),
                  SizedBox(height: 16),
                  Text('Other recommendation factors',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                  SizedBox(height: 8),
                  _HelpBullet(text: 'Pantry ingredients: prioritises recipes you can make with ingredients you already have.'),
                  _HelpBullet(text: 'Expiry awareness: helps use ingredients that are nearing their expiry date.'),
                  _HelpBullet(text: 'Personal preferences: considers preferred cuisines, meal types and dietary choices.'),
                  _HelpBullet(text: 'Allergies and exclusions: filters out recipes that conflict with your saved restrictions.'),
                  _HelpBullet(text: 'Health context: when Health Connect is enabled, available activity, calories and sleep data may influence suggestions. Your health goal is also considered.'),
                  SizedBox(height: 12),
                  Text(
                    'Weather is only a supporting signal. A rainy day does not automatically mean soup. Missing weather or health data is not treated as a positive match. Recommendations are general food suggestions, not medical advice.',
                    style: TextStyle(height: 1.4, color: AppColors.muted, fontSize: 12),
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
        icon: const Icon(Icons.help_outline, color: AppColors.primary),
      );
}

class _HelpRule extends StatelessWidget {
  const _HelpRule({required this.points, required this.title, required this.description});
  final String points;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.ink.withValues(alpha: .18)),
              ),
              child: Text(points, style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(description, style: const TextStyle(height: 1.35)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _HelpBullet extends StatelessWidget {
  const _HelpBullet({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('•  '),
            Expanded(child: Text(text, style: const TextStyle(height: 1.35))),
          ],
        ),
      );
}