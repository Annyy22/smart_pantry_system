import '../models/models.dart';
import '../../core/utils/unit_converter.dart';

class RecommendationEngine {
  String _ingredientKey(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) {
          if (part.endsWith('ies') && part.length > 4) {
            return '${part.substring(0, part.length - 3)}y';
          }
          if (part.endsWith('s') &&
              !part.endsWith('ss') &&
              !part.endsWith('us') &&
              !part.endsWith('is') &&
              part.length > 3) {
            return part.substring(0, part.length - 1);
          }
          return part;
        })
        .join(' ');
  }

  String _canonicalIngredient(String value) {
    final key = _ingredientKey(value);
    const aliases = <String, String>{
      'spring onion': 'scallion',
      'green onion': 'scallion',
      'coriander leaves': 'cilantro',
      'fresh coriander': 'cilantro',
      'capsicum': 'bell pepper',
      'bell peppers': 'bell pepper',
      'aubergine': 'eggplant',
      'courgette': 'zucchini',
      'chilli': 'chili',
      'chillies': 'chili',
      'prawn': 'shrimp',
      'prawns': 'shrimp',
      'garbanzo bean': 'chickpea',
      'garbanzo beans': 'chickpea',
      'chickpeas': 'chickpea',
      'plain flour': 'flour',
      'all purpose flour': 'flour',
      'caster sugar': 'sugar',
      'granulated sugar': 'sugar',
    };
    return aliases[key] ?? key;
  }

  Map<String, RecommendationInsight> rank({
    required List<Recipe> recipes,
    required List<PantryItem> pantry,
    required Profile profile,
    required List<HealthRecord> healthRecords,
    WeatherSnapshot? weather,
  }) {
    // Presence matching must not depend on whether a unit can be converted.
    final pantryNames = <String>{};
    final pantryItemsByName = <String, PantryItem>{};
    for (final item in pantry) {
      if (item.quantity <= 0) continue;
      final name = _canonicalIngredient(item.name);
      pantryNames.add(name);
      pantryItemsByName.putIfAbsent(name, () => item);
    }

    final allergies = profile.allergies
        .map((value) => value.trim().toLowerCase())
        .where((value) => value.isNotEmpty)
        .toSet();
    final restrictions = profile.dietaryRestrictions
        .map((value) => value.trim().toLowerCase())
        .toSet();
    if (profile.dietaryLifestyle.toLowerCase() == 'vegetarian') {
      restrictions.add('vegetarian');
    }

    HealthRecord? latestToday(String type) {
      final now = DateTime.now();
      for (final record in healthRecords) {
        final local = record.recordedAt.toLocal();
        if (record.type == type &&
            local.year == now.year &&
            local.month == now.month &&
            local.day == now.day) {
          return record;
        }
      }
      return null;
    }

    // Only use imported activity when Health Connect is enabled. Missing
    // measurements remain null; they must never be presented as zero.
    final todaySteps = profile.healthConnectEnabled
        ? latestToday('steps')?.value
        : null;
    final todayBurn = profile.healthConnectEnabled
        ? latestToday('calories_burned')?.value
        : null;
    final todaySleep = profile.healthConnectEnabled
        ? latestToday('sleep')?.value
        : null;
    final todayHeartRate = profile.healthConnectEnabled
        ? latestToday('heart_rate')?.value
        : null;

    final ranked = <String, RecommendationInsight>{};
    for (final recipe in recipes) {
      final allergens = recipe.allergenTags
          .map((value) => value.trim().toLowerCase())
          .toSet();
      final ingredientNames = recipe.ingredients
          .map((ingredient) => ingredient.name.trim().toLowerCase())
          .toList();
      // Treat either an explicit allergen tag or a matching ingredient name
      // as unsafe. A saved allergy must exclude the recipe, not merely lower
      // its recommendation score.
      bool matchesAllergy(String allergy, String value) {
        final terms = switch (allergy) {
          'peanuts' => ['peanut', 'groundnut'],
          'tree nuts' => ['almond', 'cashew', 'walnut', 'pistachio', 'hazelnut', 'pecan', 'macadamia', 'nut'],
          'shellfish' => ['shellfish', 'shrimp', 'prawn', 'crab', 'lobster', 'clam', 'mussel', 'oyster'],
          'eggs' => ['egg'],
          'milk' => ['milk', 'dairy', 'cheese', 'butter', 'cream', 'yogurt', 'yoghurt'],
          'soy' => ['soy', 'soya', 'tofu'],
          'wheat' => ['wheat', 'flour', 'bread', 'pasta', 'noodle'],
          'fish' => ['fish', 'salmon', 'tuna', 'cod', 'anchovy', 'sardine'],
          'sesame' => ['sesame', 'tahini'],
          _ => [allergy],
        };
        return terms.any(value.contains);
      }

      final hasAllergen = allergies.any((allergy) =>
          allergens.any((tag) => matchesAllergy(allergy, tag)) ||
          ingredientNames.any((name) => matchesAllergy(allergy, name)));
      if (hasAllergen) continue;

      final tags = recipe.dietaryTags
          .map((value) => value.trim().toLowerCase().replaceAll('_', '-'))
          .toSet();
      if (restrictions.contains('vegan') && !tags.contains('vegan')) continue;
      if (restrictions.contains('vegetarian') &&
          !tags.contains('vegetarian') &&
          !tags.contains('vegan')) {
        continue;
      }
      // For safety-related dietary restrictions, only show recipes explicitly
      // tagged as compliant. Untagged recipes cannot be assumed to be safe.
      const complianceTags = {
        'halal': {'halal'},
        'gluten-free': {'gluten-free', 'glutenfree'},
        'dairy-free': {'dairy-free', 'dairyfree'},
        'low-sodium': {'low-sodium', 'low-salt'},
      };
      var restrictionMismatch = false;
      for (final restriction in restrictions) {
        final requiredTags = complianceTags[restriction];
        if (requiredTags != null &&
            !requiredTags.any(tags.contains)) {
          restrictionMismatch = true;
          break;
        }
        if (requiredTags == null &&
            restriction != 'vegan' &&
            restriction != 'vegetarian') {
          final avoidPhrase = restriction
              .replaceFirst(RegExp(r'^(no|avoid|without)\s+'), '')
              .trim();
          if (avoidPhrase.isNotEmpty &&
              ingredientNames.any((name) => name.contains(avoidPhrase))) {
            restrictionMismatch = true;
            break;
          }
        }
      }
      if (restrictionMismatch) continue;

      var score = 0.0;
      final reasons = <String>[];
      var available = 0;
      var expiring = 0;
      final pantryMatches = <PantryIngredientMatch>[];
      for (final ingredient in recipe.ingredients) {
        final name = _canonicalIngredient(ingredient.name);
        String? matchedKey;
        if (pantryNames.contains(name)) {
          matchedKey = name;
        } else {
          for (final stored in pantryNames) {
            if (stored.startsWith('$name ') || name.startsWith('$stored ')) {
              matchedKey = stored;
              break;
            }
          }
        }
        if (matchedKey == null) continue;
        final pantryItem = pantryItemsByName[matchedKey];
        if (pantryItem == null) continue;
        available++;
        if (pantryItem.expiryStatus == ExpiryStatus.expiringSoon) expiring++;
        bool? quantitySufficient;
        if (ingredient.quantity > 0 &&
            UnitConverter.isCompatible(pantryItem.unit, ingredient.unit)) {
          quantitySufficient =
              UnitConverter.toBase(pantryItem.quantity, pantryItem.unit) >=
              UnitConverter.toBase(ingredient.quantity, ingredient.unit);
        }
        pantryMatches.add(PantryIngredientMatch(
          name: ingredient.name,
          pantryQuantity: pantryItem.quantity,
          pantryUnit: pantryItem.unit,
          recipeQuantity: ingredient.quantity,
          recipeUnit: ingredient.unit,
          quantitySufficient: quantitySufficient,
        ));
      }

      final required = recipe.ingredients.length;
      final match = required == 0 ? 0.0 : available / required;
      score += match * 50;
      if (required > 0) {
        reasons.add(
          '${(match * 100).round()}% pantry match ($available of $required ingredients)',
        );
      }
      if (expiring > 0) {
        score += 25 + (expiring - 1) * 5;
        reasons.add(
          'Uses $expiring ingredient${expiring == 1 ? '' : 's'} expiring soon',
        );
      }

      if (profile.preferredCuisines.any(
        (value) => value.toLowerCase() == recipe.cuisine?.toLowerCase(),
      )) {
        score += 8;
        reasons.add('Matches your preferred cuisine');
      }
      final recipeMealType = recipe.mealType
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[_-]+'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ');
      final matchesPreferredMealType = profile.preferredMealTypes.any(
        (value) => value
                .trim()
                .toLowerCase()
                .replaceAll(RegExp(r'[_-]+'), ' ')
                .replaceAll(RegExp(r'\s+'), ' ') ==
            recipeMealType,
      );
      if (matchesPreferredMealType) {
        score += 5;
        reasons.add('Matches your preferred meal type');
      }

      final totalMinutes = recipe.prepTime + recipe.cookTime;
      if (recipe.hasKnownTime && totalMinutes <= profile.maxPrepTime) {
        score += 8;
        reasons.add(
          'Fits your ${profile.maxPrepTime}-minute cooking preference',
        );
      } else if (recipe.hasKnownTime) {
        score -= 8;
      }

      final goals = <String>{
        ...profile.goals
            .map((value) => value.trim().toLowerCase().replaceAll('-', '_').replaceAll(' ', '_'))
            .where((value) => value.isNotEmpty),
        profile.healthGoal.trim().toLowerCase().replaceAll('-', '_').replaceAll(' ', '_'),
      };
      if (goals.contains('save_money') && available > 0) {
        score += match * 8;
        reasons.add('Matches your save-money goal using $available pantry ingredients');
      }
      if (goals.contains('learn_to_cook') &&
          (recipe.difficulty.toLowerCase() == 'easy' ||
              recipe.difficulty.toLowerCase() == 'beginner')) {
        score += 6;
        reasons.add('Beginner-friendly recipe for your learn-to-cook goal');
      }
      if (goals.contains('eat_healthier') &&
          ((recipe.calories != null && recipe.calories! <= 500) ||
              (recipe.protein ?? 0) >= 20 ||
              tags.contains('balanced') || tags.contains('high-fiber') || tags.contains('high-fibre'))) {
        score += 6;
        reasons.add('Matches your eat-healthier goal');
      }

      final spiceTags = tags;
      if (profile.spiceLevel == 'mild' &&
          spiceTags.any((tag) => {'mild', 'non-spicy', 'not-spicy'}.contains(tag))) {
        score += 3;
        reasons.add('Matches your mild-spice preference');
      } else if (profile.spiceLevel == 'hot' &&
          spiceTags.any((tag) => {'hot', 'spicy', 'very-spicy'}.contains(tag))) {
        score += 3;
        reasons.add('Matches your hot-spice preference');
      }
      if (profile.oilLevel == 'low' &&
          (tags.contains('low-oil') || tags.contains('low-fat'))) {
        score += 3;
        reasons.add('Matches your low-oil preference');
      }
      if (profile.saltLevel == 'low' &&
          (tags.contains('low-sodium') || tags.contains('low-salt'))) {
        score += 3;
        reasons.add('Matches your low-salt preference');
      }

      if ((goals.contains('build_muscle') || goals.contains('muscle_gain')) &&
          (recipe.protein ?? 0) >= 20) {
        score += 10;
        reasons.add('High-protein recipe supports your build-muscle goal');
      }
      if ((goals.contains('weight_loss') || goals.contains('lose_weight')) &&
          recipe.calories != null && recipe.calories! <= 500) {
        score += 8;
        reasons.add('Lower-calorie recipe supports your weight-loss goal');
      }
      if ((goals.contains('gain_weight') || goals.contains('weight_gain')) &&
          recipe.calories != null && recipe.calories! >= 500) {
        score += 8;
        reasons.add('Energy-dense recipe supports your weight-gain goal');
      }
      if (goals.contains('heart_health') &&
          (tags.contains('heart-healthy') || tags.contains('low-sodium') ||
              tags.contains('high-fiber') || tags.contains('omega-3'))) {
        score += 8;
        reasons.add('Matches your heart-health goal through recipe nutrition tags');
      }
      if (goals.contains('better_sleep') &&
          (tags.contains('sleep-friendly') || tags.contains('magnesium-rich') ||
              tags.contains('tryptophan-rich'))) {
        score += 8;
        reasons.add('Matches your better-sleep goal through recipe nutrition tags');
      }
      if (goals.contains('low_fat') &&
          (tags.contains('low-fat') || tags.contains('low-fat-diet'))) {
        score += 8;
        reasons.add('Matches your low-fat dietary goal');
      }
      if (goals.contains('energy') &&
          (tags.contains('energizing') || tags.contains('energy-support') ||
              tags.contains('complex-carbs'))) {
        score += 8;
        reasons.add('Matches your energy-support goal');
      }
      if (goals.contains('immunity') &&
          (tags.contains('immune-support') || tags.contains('immunity-support') ||
              tags.contains('vitamin-c-rich') || tags.contains('zinc-rich'))) {
        score += 8;
        reasons.add('Matches your immunity-support goal');
      }
      if (profile.healthGoal == 'weight_loss' &&
          recipe.calories != null &&
          recipe.calories! <= 500) {
        score += 10;
        reasons.add('Supports your lower-calorie goal');
      }
      if (profile.healthGoal == 'muscle_gain' && (recipe.protein ?? 0) >= 20) {
        score += 10;
        reasons.add('Provides higher protein for your goal');
      }
      if (profile.healthGoal == 'low_fat' &&
          (tags.contains('low-fat') || tags.contains('low-fat-diet'))) {
        score += 10;
        reasons.add('Matches your low-fat dietary goal');
      }
      // Use explicit recipe tags for goals that need specific nutrition evidence.
      const healthGoalTags = <String, Set<String>>{
        'heart_health': {'heart-healthy', 'heart-health', 'low-sodium', 'low-saturated-fat', 'high-fiber', 'omega-3'},
        'better_sleep': {'sleep-friendly', 'sleep-support', 'magnesium-rich', 'tryptophan-rich'},
        'energy': {'energizing', 'energy-support', 'complex-carbs'},
        'immunity': {'immune-support', 'immunity-support', 'vitamin-c-rich', 'zinc-rich'},
      };
      final goalTags = healthGoalTags[profile.healthGoal];
      if (goalTags != null && goalTags.any(tags.contains)) {
        score += 10;
        final goalLabel = switch (profile.healthGoal) {
          'heart_health' => 'heart-health goal',
          'better_sleep' => 'better-sleep goal',
          'energy' => 'energy-support goal',
          'immunity' => 'immunity-support goal',
          _ => 'health goal',
        };
        reasons.add('Matches your $goalLabel through explicit recipe tags');
      }

      if (todaySteps != null && todaySteps >= 8000 && (recipe.protein ?? 0) >= 20) {
        score += 6;
        reasons.add(
          'Higher-protein choice after ${todaySteps.round()} steps today',
        );
      }
      if (todaySteps != null && todaySteps >= 8000) {
        final recoveryText = [
          recipe.title,
          recipe.description,
          ...recipe.ingredients.map((item) => item.name),
          ...recipe.dietaryTags,
        ].join(' ').toLowerCase();
        if (RegExp(r'\b(banana|coconut water|orange|spinach|yogurt|yoghurt|juice|potassium|electrolyte)\b')
            .hasMatch(recoveryText)) {
          score += 4;
          reasons.add('Contains hydration or potassium-supporting ingredients after an active day');
        }
      }
      if (todayBurn != null && todayBurn >= 400 &&
          recipe.calories != null &&
          recipe.calories! > 600) {
        score += 4;
        reasons.add(
          'Helps replenish energy after ${todayBurn.round()} kcal burned today',
        );
      }
      if (todaySleep != null && todaySleep > 0 && todaySleep < 6 &&
          (tags.contains('energizing') || tags.contains('energy-support') ||
              tags.contains('complex-carbs') ||
              (recipe.calories != null && recipe.calories! >= 250))) {
        score += 5;
        reasons.add('Energy-supporting meal suggestion after ${todaySleep.toStringAsFixed(1)} h sleep');
      }
      if (todayHeartRate != null && todayHeartRate > 0) {
        // Display data availability without diagnosing from one reading.
        reasons.add('Today heart-rate data available (${todayHeartRate.round()} bpm)');
      }

      if (weather != null) {
        // Derive weather conditions from the live snapshot, then compare them
        // only with explicit recipe.weatherTags. Cooking time and meal type
        // must not be treated as evidence that a recipe suits the weather.
        final condition = weather.condition.trim().toLowerCase();
        final weatherCategories = <String>{};

        if (condition.contains('rain') ||
            condition.contains('drizzle') ||
            condition.contains('thunderstorm') ||
            condition.contains('shower')) {
          weatherCategories.add('rainy');
        }
        if (weather.temperatureC >= 28) weatherCategories.add('hot');
        if (weather.temperatureC <= 22) weatherCategories.add('cool');
        if (weather.humidityPercent >= 75) weatherCategories.add('humid');
        if (condition.contains('sun') || condition.contains('clear')) {
          weatherCategories.add('sunny');
        }
        if (condition.contains('cloud') || condition.contains('overcast')) {
          weatherCategories.add('cloudy');
        }
        if (condition.contains('wind')) weatherCategories.add('windy');

        final recipeWeatherTags = recipe.weatherTags
            .map((value) => value
                .trim()
                .toLowerCase()
                .replaceAll(RegExp(r'[_\s]+'), '-'))
            .where((value) => value.isNotEmpty)
            .toSet();

        const weatherTagAliases = <String, Set<String>>{
          'rainy': {'rainy', 'rain', 'rainy-weather', 'rain-weather'},
          'hot': {'hot', 'warm', 'hot-weather', 'warm-weather'},
          'cool': {'cool', 'cold', 'cool-weather', 'cold-weather'},
          'humid': {'humid', 'humidity', 'humid-weather', 'high-humidity'},
          'sunny': {'sunny', 'sun', 'sunny-weather', 'clear-weather'},
          'cloudy': {'cloudy', 'cloud', 'overcast', 'cloudy-weather'},
          'windy': {'windy', 'wind', 'windy-weather'},
        };

        final foodText = [
          recipe.title,
          recipe.description,
          ...recipe.ingredients.map((item) => item.name),
          ...recipe.dietaryTags,
        ].join(' ').toLowerCase();
        for (final category in weatherCategories) {
          final aliases = weatherTagAliases[category] ?? {category};
          var suitable = recipeWeatherTags.any(aliases.contains);
          if (!suitable && category == 'rainy') {
            suitable = RegExp(r'\b(soup|stew|porridge|congee|broth|tea)\b').hasMatch(foodText);
          } else if (!suitable && (category == 'hot' || category == 'sunny' || category == 'humid')) {
            suitable = RegExp(r'\b(salad|smoothie|juice|watermelon|cucumber|citrus|orange|pineapple|yogurt|yoghurt|mint)\b').hasMatch(foodText) ||
                tags.any((tag) => {'hydrating', 'refreshing', 'light-meal', 'light'}.contains(tag));
          } else if (!suitable && category == 'cool') {
            suitable = RegExp(r'\b(soup|stew|porridge|congee|curry|hotpot)\b').hasMatch(foodText);
          }
          if (suitable) {
            score += 8;
            final label = switch (category) {
              'rainy' => 'rainy weather',
              'hot' => 'hot weather (28°C or above)',
              'cool' => 'cool weather (22°C or below)',
              'humid' => 'humid weather (75% humidity or above)',
              'sunny' => 'sunny weather',
              'cloudy' => 'cloudy weather',
              'windy' => 'windy weather',
              _ => '$category weather',
            };
            reasons.add('Suitable for $label');
          }
        }
      }

      ranked[recipe.id] = RecommendationInsight(
        score: score.clamp(0, 100).toDouble(),
        reasons: reasons.isEmpty
            ? const ['Available recipe based on your current settings']
            : reasons,
        availableIngredientCount: available,
        requiredIngredientCount: required,
        pantryMatches: List.unmodifiable(pantryMatches),
      );
    }
    return ranked;
  }
}
