import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class RecommendationHelpButton extends StatelessWidget {
  const RecommendationHelpButton({super.key});

  @override
  Widget build(BuildContext context) => TextButton.icon(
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
                    title: 'Explicit weather-tag match',
                    description: 'A recipe receives +8 for each matching weather category when its saved weather tags match the current conditions: rainy (rain, drizzle or showers), hot (28°C or above), cool (22°C or below), humid (75% humidity or above), sunny, cloudy or windy.',
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Weather points are based on the recipe\'s explicit weather tags. A quick cooking time or the fact that a recipe is dinner does not automatically make it weather-suitable. Different matching categories can add together; for example, a recipe tagged for both hot and humid weather can receive +16 when both conditions are present. If a recipe has no matching weather tag, it receives no weather bonus.',
                    style: TextStyle(height: 1.4),
                  ),
                  SizedBox(height: 16),
                  Text('Recommendation icon guide',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                  SizedBox(height: 8),
                  _HelpBullet(text: '☀️ Weather: appears when a recipe has an explicit tag matching current conditions such as hot, sunny, rainy, cloudy or humid.'),
                  _HelpBullet(text: '❤️ Health goal: reflects your selected goal, including weight loss, muscle gain, heart health, better sleep, energy or immunity. These newer goals require relevant recipe nutrition or dietary tags.'),
                  _HelpBullet(text: '📊 Daily health: uses available same-day Health Connect data such as steps, calories burned and sleep. Missing measurements are not treated as zero. Hydration and stress are not currently collected.'),
                  _HelpBullet(text: '🥫 Pantry: shows how many required recipe ingredients are currently available in your pantry. Expiring-soon ingredients are explained separately.'),
                  _HelpBullet(text: '⚙️ Preferences: reflects saved cuisine, meal type, cooking time, spice, oil, salt and dietary preferences. Allergies and safety restrictions filter recipes out.'),
                  SizedBox(height: 16),
                  Text('Other recommendation factors',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                  SizedBox(height: 8),
                  _HelpBullet(text: 'Pantry ingredients: prioritises recipes you can make with ingredients you already have.'),
                  _HelpBullet(text: 'Expiry awareness: helps use ingredients that are nearing their expiry date.'),
                  _HelpBullet(text: 'Personal preferences: considers preferred cuisines, meal types and dietary choices.'),
                  _HelpBullet(text: 'Allergies and exclusions: filters out recipes that conflict with your saved restrictions.'),
                  _HelpBullet(text: 'Primary health goal: lower-calorie recipes can support Weight Loss; higher-protein recipes can support Gain Muscle; low-fat tags can support Lower Fat Intake. These are simple food filters, not medical assessments.'),
                  _HelpBullet(text: 'Save Time: uses your maximum cooking-time setting; matching recipes receive a bonus and recipes exceeding the limit receive a penalty.'),
                  _HelpBullet(text: 'Save Money: prioritises recipes that use more ingredients already in your pantry. This is a purchase-avoidance signal, NOT a calculated RM saving. Actual savings need ingredient price data.'),
                  _HelpBullet(text: 'Reduce Waste: gives priority to recipes that use ingredients nearing expiry.'),
                  _HelpBullet(text: 'Learn to Cook: gives a small preference to recipes marked Easy or Beginner.'),
                  _HelpBullet(text: 'Spice, oil and salt: only influence ranking when the recipe has explicit matching tags (such as mild, low-oil or low-sodium). Recipes without those tags cannot be reliably compared.'),
                  _HelpBullet(text: 'Health Connect: when enabled, available steps, calories burned and sleep can influence suggestions. Missing measurements are not treated as zero.'),
                  _HelpBullet(text: 'Heart rate is displayed in the Home health summary but is not currently used to change recipe scores.'),
                  SizedBox(height: 12),
                  Text(
                    'A recipe shows only the reasons that actually matched. Weather bonuses can stack when multiple rules match. Recipe scores are ranking aids, not a guarantee of nutritional suitability. Recommendations are general food suggestions, not medical advice.',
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
        icon: const Icon(Icons.help_outline, size: 18),
        label: const Text('How it works'),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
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