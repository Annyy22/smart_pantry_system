import '../models/models.dart';

class RecommendationEngine {
  Map<String, RecommendationInsight> rank({
    required List<Recipe> recipes,
    required List<PantryItem> pantry,
    required Profile profile,
    required List<HealthRecord> healthRecords,
    WeatherSnapshot? weather,
  }) {
    final pantryByName = {
      for (final item in pantry.where((item) => item.quantity > 0))
        item.name.trim().toLowerCase(): item,
    };
    final allergies = profile.allergies
        .map((value) => value.trim().toLowerCase())
        .where((value) => value.isNotEmpty)
        .toSet();
    final restrictions = profile.dietaryRestrictions
        .map((value) => value.trim().toLowerCase())
        .toSet();

    final ranked = <String, RecommendationInsight>{};
    for (final recipe in recipes) {
      final allergens = recipe.allergenTags
          .map((value) => value.toLowerCase())
          .toSet();
      if (allergies.any(allergens.contains)) continue;

      final tags = recipe.dietaryTags
          .map((value) => value.toLowerCase())
          .toSet();
      if (restrictions.contains('vegan') && !tags.contains('vegan')) continue;
      if (restrictions.contains('vegetarian') &&
          !tags.contains('vegetarian') &&
          !tags.contains('vegan')) {
        continue;
      }

      var score = 0.0;
      final reasons = <String>[];
      var available = 0;
      var expiring = 0;
      for (final ingredient in recipe.ingredients) {
        final item = pantryByName[ingredient.name.trim().toLowerCase()];
        if (item == null) continue;
        available++;
        if (item.expiryStatus == ExpiryStatus.expiringSoon) expiring++;
      }

      final required = recipe.ingredients.length;
      final match = required == 0 ? 0.0 : available / required;
      score += match * 50;
      if (available > 0) {
        reasons.add('$available of $required ingredients available');
      }
      if (expiring > 0) {
        score += 25 + (expiring - 1) * 5;
        reasons.add(
          'Uses $expiring expiring ingredient${expiring == 1 ? '' : 's'}',
        );
      }

      if (profile.preferredCuisines.any(
        (value) => value.toLowerCase() == recipe.cuisine?.toLowerCase(),
      )) {
        score += 8;
        reasons.add('Matches your preferred cuisine');
      }
      if (profile.preferredMealTypes.contains(recipe.mealType)) score += 5;

      final totalMinutes = recipe.prepTime + recipe.cookTime;
      if (totalMinutes <= profile.maxPrepTime) {
        score += 8;
        reasons.add('Fits your preparation-time preference');
      } else {
        score -= 8;
      }

      if (profile.healthGoal == 'weight_loss' &&
          recipe.calories != null &&
          recipe.calories! <= 500) {
        score += 10;
        reasons.add('Supports a lower-calorie goal');
      }
      if (profile.healthGoal == 'muscle_gain' && (recipe.protein ?? 0) >= 20) {
        score += 10;
        reasons.add('Provides higher protein');
      }

      final recentSteps = healthRecords
          .where((record) => record.type == 'steps')
          .map((record) => record.value)
          .fold<double>(0, (best, value) => value > best ? value : best);
      if (recentSteps >= 8000 && (recipe.protein ?? 0) >= 20) {
        score += 6;
        reasons.add('Protein support for an active day');
      }

      if (weather != null) {
        final weatherWords = {
          weather.condition.toLowerCase(),
          weather.temperatureC >= 28 ? 'hot' : 'cool',
          weather.condition.contains('rain') ? 'rainy' : '',
        };
        if (recipe.weatherTags
            .map((value) => value.toLowerCase())
            .any(weatherWords.contains)) {
          score += 8;
          reasons.add('Suitable for current weather');
        } else if (weather.temperatureC >= 28 && totalMinutes <= 30) {
          score += 4;
          reasons.add('A quicker choice for warm weather');
        } else if ((weather.condition.toLowerCase().contains('rain') ||
                weather.temperatureC < 24) &&
            recipe.mealType == 'dinner') {
          score += 4;
          reasons.add('Comforting for the current weather');
        }
      }

      ranked[recipe.id] = RecommendationInsight(
        score: score.clamp(0, 100).toDouble(),
        reasons: reasons.isEmpty
            ? const ['Available recipe based on your current settings']
            : reasons,
        availableIngredientCount: available,
        requiredIngredientCount: required,
      );
    }
    return ranked;
  }
}
